package dev.pocketharness.app

import android.Manifest
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Process
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts Flutter and two small platform channels:
 *  - "installer": where to store the downloaded APK, whether Android allows
 *    installing packages from this app, opening the "Install unknown apps"
 *    settings and starting the system package installer for the APK;
 *  - "platform": voice-dictation diagnostics (microphone permission + app-op,
 *    which speech recognition service is active and whether it holds its own
 *    microphone permission), requesting the microphone and opening the
 *    matching settings pages;
 *  - "notifications": local alerts (agent finished / approval needed),
 *    the foreground service that keeps the connection alive in background,
 *    and the pending notification actions (taps / buttons).
 */
class MainActivity : FlutterActivity() {
    private val channelName = "dev.pocketharness.app/installer"
    private val platformChannelName = "dev.pocketharness.app/platform"
    private val notificationsChannelName = "dev.pocketharness.app/notifications"
    private val recordAudioRequestCode = 28522
    private val notificationPermissionRequestCode = 28523
    private var pendingRecordAudioResult: MethodChannel.Result? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var notificationsChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        appContext = applicationContext
        PhNotificationBridge.ensureChannels(applicationContext)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // A tap on a notification that cold-started the app: keep it until Dart
        // asks for pending actions.
        PhNotificationBridge.queueFromIntent(intent)
        setupNotificationsChannel(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "downloadsDir" -> {
                    val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
                    if (!dir.exists()) dir.mkdirs()
                    result.success(dir.absolutePath)
                }
                "canInstall" -> result.success(canInstall())
                "openInstallSettings" -> {
                    val ok = try {
                        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        true
                    } catch (e: Exception) {
                        false
                    }
                    result.success(ok)
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) {
                        result.error("bad_args", "path is required", null)
                        return@setMethodCallHandler
                    }
                    val file = File(path)
                    if (!file.exists() || !file.isFile) {
                        result.error("not_found", "APK file not found", null)
                        return@setMethodCallHandler
                    }
                    if (!canInstall()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("install_failed", e.message ?: "Could not start the package installer", null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, platformChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "speechDiagnose" -> result.success(speechDiagnose())
                "requestRecordAudio" -> requestRecordAudio(result)
                "openAppSettings" -> result.success(openAppDetails(call.argument<String>("package")))
                "openVoiceInputSettings" -> result.success(openVoiceInputSettings())
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        PhNotificationBridge.queueFromIntent(intent)
    }

    override fun onDestroy() {
        if (notificationsChannel != null && PhNotificationBridge.methodChannel === notificationsChannel) {
            PhNotificationBridge.methodChannel = null
        }
        notificationsChannel = null
        PhNotificationBridge.dartListening = false
        // The Flutter engine dies with the activity, so the SSE stream is gone:
        // never leave a stale "Connected" foreground notification behind.
        PhConnectionService.stop(this)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == recordAudioRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingRecordAudioResult?.success(granted)
            pendingRecordAudioResult = null
        } else if (requestCode == notificationPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        }
    }

    // ---- Notifications channel ------------------------------------------------

    @Suppress("UNCHECKED_CAST")
    private fun setupNotificationsChannel(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notificationsChannelName)
        notificationsChannel = channel
        PhNotificationBridge.methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> result.success(PhNotificationBridge.hasPermission(this))
                "requestPermission" -> requestNotificationPermission(result)
                "openSettings" -> result.success(openNotificationSettings())
                "setActionHandler" -> {
                    PhNotificationBridge.dartListening = true
                    result.success(true)
                }
                "consumePending" -> result.success(PhNotificationBridge.consumePending())
                "show" -> {
                    val id = call.argument<Int>("id")
                    if (id == null) {
                        result.error("bad_args", "id is required", null)
                        return@setMethodCallHandler
                    }
                    val title = call.argument<String>("title") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    val bigText = call.argument<String>("bigText")
                    val actions = call.argument<List<Map<String, Any?>>>("actions") ?: emptyList()
                    val payload = PhNotificationBridge.toStringMap(call.argument<Map<String, Any?>>("payload"))
                    val ongoing = call.argument<Boolean>("ongoing") ?: false
                    val autoCancel = call.argument<Boolean>("autoCancel") ?: true
                    val silent = call.argument<Boolean>("silentUpdate") ?: false
                    result.success(
                        PhNotificationBridge.showAlert(
                            this, id, title, body, bigText, actions, payload, ongoing, autoCancel, silent
                        )
                    )
                }
                "cancel" -> {
                    val id = call.argument<Int>("id")
                    if (id != null) PhNotificationBridge.cancelAlert(this, id)
                    result.success(true)
                }
                "cancelAllAlerts" -> {
                    PhNotificationBridge.cancelAllAlerts(this)
                    result.success(true)
                }
                "startService" -> {
                    val title = call.argument<String>("title") ?: "PocketHarness"
                    val body = call.argument<String>("body") ?: ""
                    result.success(PhConnectionService.start(this, title, body))
                }
                "updateService" -> {
                    val title = call.argument<String>("title") ?: "PocketHarness"
                    val body = call.argument<String>("body") ?: ""
                    PhConnectionService.update(this, title, body)
                    result.success(PhConnectionService.running)
                }
                "stopService" -> {
                    PhConnectionService.stop(this)
                    result.success(true)
                }
                "serviceRunning" -> result.success(PhConnectionService.running)
                else -> result.notImplemented()
            }
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || PhNotificationBridge.hasPermission(this)) {
            result.success(true)
            return
        }
        if (pendingNotificationPermissionResult != null) {
            pendingNotificationPermissionResult?.success(false)
            pendingNotificationPermissionResult = null
        }
        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequestCode
        )
    }

    private fun openNotificationSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (e: Exception) {
            openAppDetails(null)
        }
    }

    private fun canInstall(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) packageManager.canRequestPackageInstalls() else true

    // ---- Voice dictation diagnostics ----------------------------------------

    private fun hasRecordAudio(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun requestRecordAudio(result: MethodChannel.Result) {
        if (hasRecordAudio()) {
            result.success(true)
            return
        }
        if (pendingRecordAudioResult != null) {
            pendingRecordAudioResult?.success(false)
            pendingRecordAudioResult = null
        }
        pendingRecordAudioResult = result
        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), recordAudioRequestCode)
    }

    /** AppOps mode of android:record_audio for this app: allowed / ignored / errored / foreground / default / unknown. */
    private fun micAppOpMode(): String {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return "unknown"
        val mode = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_RECORD_AUDIO, Process.myUid(), packageName)
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(AppOpsManager.OPSTR_RECORD_AUDIO, Process.myUid(), packageName)
            }
        } catch (e: Exception) {
            return "unknown"
        }
        return when (mode) {
            AppOpsManager.MODE_ALLOWED -> "allowed"
            AppOpsManager.MODE_IGNORED -> "ignored"
            AppOpsManager.MODE_ERRORED -> "errored"
            AppOpsManager.MODE_FOREGROUND -> "foreground"
            AppOpsManager.MODE_DEFAULT -> "default"
            else -> "unknown"
        }
    }

    /**
     * What the voice-input error means on this device. SpeechRecognizer throws
     * ERROR_INSUFFICIENT_PERMISSIONS ("error_permission") when the recognition
     * service's own permission check for the caller fails: our microphone
     * permission or app-op is off, the recognizer app has no microphone
     * permission of its own, or PocketHarness itself was picked as the default
     * recognition service.
     */
    private fun speechDiagnose(): Map<String, Any?> {
        val component = try {
            Settings.Secure.getString(contentResolver, "voice_recognition_service")
        } catch (e: Exception) {
            null
        }
        var pkg: String? = component?.substringBefore('/')?.takeIf { it.isNotBlank() }
        if (pkg == null) {
            // No explicit default: the system binds to the first service that
            // handles RecognitionService — report that package.
            try {
                val list = packageManager.queryIntentServices(Intent("android.speech.RecognitionService"), 0)
                pkg = list.firstOrNull()?.serviceInfo?.packageName
            } catch (e: Exception) {
                pkg = null
            }
        }
        var label: String? = null
        var recognizerRecordAudio: Boolean? = null
        var recognizerExists = false
        if (pkg != null) {
            try {
                val ai = packageManager.getApplicationInfo(pkg, 0)
                recognizerExists = true
                label = packageManager.getApplicationLabel(ai).toString()
                recognizerRecordAudio = packageManager.checkPermission(Manifest.permission.RECORD_AUDIO, pkg) == PackageManager.PERMISSION_GRANTED
            } catch (e: Exception) {
                recognizerExists = false
            }
        }
        return mapOf(
            "recordAudio" to hasRecordAudio(),
            "micAppOp" to micAppOpMode(),
            "recognizerComponent" to component,
            "recognizerPackage" to pkg,
            "recognizerLabel" to label,
            "recognizerExists" to recognizerExists,
            "recognizerRecordAudio" to recognizerRecordAudio,
            "ownPackage" to packageName,
        )
    }

    private fun openAppDetails(pkg: String?): Boolean {
        val target = if (pkg.isNullOrBlank()) packageName else pkg
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$target"))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            try {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    private fun openVoiceInputSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_VOICE_INPUT_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            try {
                val intent = Intent(Settings.ACTION_SETTINGS)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    companion object {
        /** Application context for launching the activity from a notification action. */
        @Volatile
        var appContext: Context? = null
    }
}
