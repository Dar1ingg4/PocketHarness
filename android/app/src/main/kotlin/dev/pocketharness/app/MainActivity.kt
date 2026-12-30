package dev.pocketharness.app

import android.Manifest
import android.app.Activity
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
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
    private val hostChannelName = "dev.pocketharness.app/host"
    private val recordAudioRequestCode = 28522
    private val notificationPermissionRequestCode = 28523
    private val deviceAuthRequestCode = 28524
    private val screenCaptureRequestCode = 28525
    private var pendingRecordAudioResult: MethodChannel.Result? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var pendingAuthResult: MethodChannel.Result? = null
    private var pendingScreenResult: MethodChannel.Result? = null
    private var notificationsChannel: MethodChannel? = null
    private var platformChannel: MethodChannel? = null
    @Volatile
    private var platformListening = false
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var lastNetworkType: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        appContext = applicationContext
        PhNotificationBridge.ensureChannels(applicationContext)
        super.onCreate(savedInstanceState)
        listenNetwork()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // A tap on a notification that cold-started the app: keep it until Dart
        // asks for pending actions.
        PhNotificationBridge.queueFromIntent(intent)
        setupNotificationsChannel(flutterEngine)
        setupHostChannel(flutterEngine)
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

        val platform = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, platformChannelName)
        platformChannel = platform
        platform.setMethodCallHandler { call, result ->
            when (call.method) {
                "speechDiagnose" -> result.success(speechDiagnose())
                "requestRecordAudio" -> requestRecordAudio(result)
                "openAppSettings" -> result.success(openAppDetails(call.argument<String>("package")))
                "openVoiceInputSettings" -> result.success(openVoiceInputSettings())
                "listen" -> {
                    // Cold-start launches are taken by Dart via consumeLaunch() /
                    // consumeShare(): notifying here would fire before HomeScreen
                    // subscribes and lose the launch.
                    platformListening = true
                    lastNetworkType = currentNetworkType()
                    result.success(true)
                }
                "networkType" -> result.success(currentNetworkType())
                "clipboardImage" -> result.success(clipboardImage())
                "consumeShare" -> result.success(PhShareBridge.consume())
                "consumeLaunch" -> result.success(PhQuickAccess.consumeLaunch(this))
                "updateQuickAccess" -> {
                    val status = call.arguments as? Map<String, Any?>
                    if (status == null) {
                        result.success(false)
                    } else {
                        runOnUiThread {
                            try {
                                PhQuickAccess.update(this, status)
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }
                }
                "authenticate" -> requestDeviceAuth(
                    call.argument<String>("title") ?: "Unlock PocketHarness",
                    call.argument<String>("subtitle") ?: "",
                    result
                )
                "isDeviceSecure" -> result.success(isDeviceSecure())
                "shareDocument" -> {
                    val name = call.argument<String>("name") ?: "export.txt"
                    val text = call.argument<String>("text") ?: ""
                    val mime = call.argument<String>("mime") ?: "text/plain"
                    try {
                        val dir = File(cacheDir, "exports").apply { mkdirs() }
                        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_").ifBlank { "export.txt" }
                        val file = File(dir, safe)
                        file.writeText(text, Charsets.UTF_8)
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = mime
                            putExtra(Intent.EXTRA_STREAM, uri)
                            putExtra(Intent.EXTRA_SUBJECT, safe)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(intent, safe))
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
        handleIncoming(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncoming(intent)
    }

    /** Routes a launch intent: notification actions, shortcuts, widget/tile, share targets. */
    private fun handleIncoming(intent: Intent?) {
        if (intent == null) return
        PhNotificationBridge.queueFromIntent(intent)
        PhQuickAccess.queueFromIntent(intent)
        try {
            if (intent.action == "dev.pocketharness.app.SHORTCUT") {
                val data = intent.data?.toString() ?: ""
                val action = data.substringAfter("pocketharness://shortcut/", "").trim('/').ifBlank { "new_chat" }
                PhQuickAccess.queueLaunch(action, "", "")
            }
        } catch (_: Exception) {
        }
        if (PhShareBridge.capture(this, intent)) {
            // Do not capture the same share again on a configuration change.
            try {
                intent.action = null
                intent.removeExtra(Intent.EXTRA_STREAM)
                intent.removeExtra(Intent.EXTRA_TEXT)
                intent.removeExtra(Intent.EXTRA_SUBJECT)
            } catch (_: Exception) {
            }
            notifyShare()
        }
        notifyLaunchIfPending()
    }

    private fun notifyLaunchIfPending() {
        if (!platformListening) return
        val launch = PhQuickAccess.consumeLaunch(this) ?: return
        platformChannel?.invokeMethod("onLaunch", HashMap(launch))
    }

    private fun notifyShare() {
        if (!platformListening) return
        // Consumed: a warm-app share arrives as an event; a cold-start one
        // stays pending until Dart calls consumeShare().
        val share = PhShareBridge.consume() ?: return
        @Suppress("UNCHECKED_CAST")
        platformChannel?.invokeMethod("onShare", share as Map<String, Any?>)
    }

    override fun onDestroy() {
        if (notificationsChannel != null && PhNotificationBridge.methodChannel === notificationsChannel) {
            PhNotificationBridge.methodChannel = null
        }
        notificationsChannel = null
        PhNotificationBridge.dartListening = false
        platformListening = false
        platformChannel = null
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            networkCallback?.let { cm?.unregisterNetworkCallback(it) }
        } catch (_: Exception) {
        }
        networkCallback = null
        // The Flutter engine dies with the activity, so the SSE stream is gone:
        // never leave a stale "Connected" foreground notification behind.
        PhConnectionService.stop(this)
        // Host mode: without the Flutter engine nobody consumes the screen.
        PhoneHostScreenService.stop(this)
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == deviceAuthRequestCode) {
            pendingAuthResult?.success(resultCode == Activity.RESULT_OK)
            pendingAuthResult = null
        } else if (requestCode == screenCaptureRequestCode) {
            val res = pendingScreenResult
            pendingScreenResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                res?.success(PhoneHostScreenService.start(this, resultCode, data))
            } else {
                res?.success(false)
            }
        }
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

    // ---- Host mode channel (phone as host for the PC agent) ------------------

    @Suppress("UNCHECKED_CAST")
    private fun setupHostChannel(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hostChannelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(PhoneHost.status(this))
                "requestScreen" -> requestScreenCapture(result)
                "stopScreen" -> {
                    PhoneHostScreenService.stop(this)
                    result.success(true)
                }
                "openAccessibilitySettings" -> result.success(openAccessibilitySettings())
                "openAppInfo" -> result.success(openAppInfoSettings())
                "command" -> {
                    val method = call.argument<String>("method") ?: ""
                    val params = (call.argument<Map<String, Any?>>("params") ?: emptyMap())
                    PhoneHost.execute(this, method, params) { res, err ->
                        if (err != null) result.error(err.code, err.message ?: err.code, null)
                        else result.success(res)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestScreenCapture(result: MethodChannel.Result) {
        if (PhoneHostScreenService.isActive()) {
            result.success(true)
            return
        }
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as? MediaProjectionManager
        if (manager == null) {
            result.success(false)
            return
        }
        if (pendingScreenResult != null) {
            pendingScreenResult?.success(false)
            pendingScreenResult = null
        }
        pendingScreenResult = result
        try {
            startActivityForResult(manager.createScreenCaptureIntent(), screenCaptureRequestCode)
        } catch (e: Exception) {
            pendingScreenResult = null
            result.success(false)
        }
    }

    private fun openAccessibilitySettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    // Android 13+ blocks the accessibility switch for apps installed from an
    // APK until the user allows restricted settings: App info -> ⋮ -> Allow.
    private fun openAppInfoSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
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

    // ---- Network changes (Wi-Fi <-> LTE) ------------------------------------

    /** Reports the current network kind: wifi / mobile / other / none. */
    private fun currentNetworkType(): String {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return "unknown"
        try {
            // Prefer Wi-Fi when the phone is on Wi-Fi even if Tailscale's VPN is active.
            for (n in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(n) ?: continue
                if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                    (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) || caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET))
                ) {
                    return "wifi"
                }
            }
        } catch (_: Exception) {
        }
        val active = cm.activeNetwork ?: return "none"
        val caps = cm.getNetworkCapabilities(active) ?: return "none"
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) || caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "mobile"
            else -> "other"
        }
    }

    private fun listenNetwork() {
        if (networkCallback != null || Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                sendNetworkChange()
            }

            override fun onLost(network: Network) {
                sendNetworkChange()
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                sendNetworkChange()
            }
        }
        try {
            cm.registerDefaultNetworkCallback(cb)
            networkCallback = cb
        } catch (_: Exception) {
        }
    }

    private fun sendNetworkChange() {
        val type = currentNetworkType()
        if (type == lastNetworkType) return
        lastNetworkType = type
        if (!platformListening) return
        runOnUiThread { platformChannel?.invokeMethod("onNetworkChanged", mapOf("type" to type)) }
    }

    // ---- Clipboard image ------------------------------------------------------

    /** Copies an image from the clipboard into the app cache; null when there is none. */
    private fun clipboardImage(): Map<String, Any?>? {
        return try {
            val cm = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return null
            val clip = cm.primaryClip ?: return null
            val desc = clip.description
            val uri: Uri? = if (clip.itemCount > 0) clip.getItemAt(0).uri else null
            if (uri != null) {
                var mime = ""
                try {
                    mime = contentResolver.getType(uri) ?: ""
                } catch (_: Exception) {
                }
                if (mime.isEmpty()) {
                    try {
                        if (desc != null && desc.mimeTypeCount > 0) mime = desc.getMimeType(0) ?: ""
                    } catch (_: Exception) {
                    }
                }
                if (mime.startsWith("image/")) {
                    return PhShareBridge.copyUri(this, uri, mime, "clipboard")
                }
            }
            if (clip.itemCount > 0) {
                val intent = clip.getItemAt(0).intent
                if (intent != null && intent.type?.startsWith("image/") == true) {
                    @Suppress("DEPRECATION")
                    val stream = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                    val target = intent.data ?: stream
                    if (target != null) {
                        return PhShareBridge.copyUri(this, target, intent.type ?: "image/png", "clipboard")
                    }
                }
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    // ---- App lock (screen lock: fingerprint / face / PIN) -----------------------

    private fun isDeviceSecure(): Boolean {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) km.isDeviceSecure else {
            @Suppress("DEPRECATION")
            km.isKeyguardSecure
        }
    }

    private fun requestDeviceAuth(title: String, subtitle: String, result: MethodChannel.Result) {
        if (!isDeviceSecure()) {
            // No lock screen on the phone: there is nothing to ask, let the user in.
            result.success(true)
            return
        }
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val intent = km?.createConfirmDeviceCredentialIntent(title, subtitle)
        if (intent == null) {
            result.success(false)
            return
        }
        if (pendingAuthResult != null) {
            pendingAuthResult?.success(false)
            pendingAuthResult = null
        }
        pendingAuthResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, deviceAuthRequestCode)
        } catch (_: Exception) {
            pendingAuthResult = null
            result.success(false)
        }
    }

    companion object {
        /** Application context for launching the activity from a notification action. */
        @Volatile
        var appContext: Context? = null
    }
}
