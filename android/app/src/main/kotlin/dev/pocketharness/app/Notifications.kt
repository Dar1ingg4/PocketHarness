package dev.pocketharness.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Notification plumbing for PocketHarness:
 *  - two channels: "alerts" (agent finished / needs approval / error, high
 *    importance) and "service" (the ongoing background-connection notification);
 *  - [PhConnectionService]: a foreground service that keeps the Flutter engine
 *    (and with it the SSE stream) alive while the app is in the background;
 *  - [NotificationActionReceiver]: handles Open / Approve / Deny / Stop buttons
 *    without opening the app and forwards them to Dart, or queues them for the
 *    next app start when the Flutter engine is not running.
 *
 * Every notification payload is a flat JSON object of strings. Keys added by
 * native: "action" (open | button id) and "notifId".
 */
object PhNotificationBridge {
    const val CHANNEL_ALERTS = "ph_alerts"
    const val CHANNEL_SERVICE = "ph_service"
    const val SERVICE_NOTIFICATION_ID = 8787
    const val DISCONNECTED_NOTIFICATION_ID = 8788
    const val TEST_NOTIFICATION_ID = 8789
    const val EXTRA_ACTION_JSON = "ph_action_json"
    const val REPLY_KEY = "ph_reply"

    private val main = Handler(Looper.getMainLooper())
    private val postedAlerts = LinkedHashSet<Int>()
    private val pendingActions = ArrayList<Map<String, String>>()

    /** Set while a Flutter engine is attached (MainActivity is alive). */
    @Volatile
    var methodChannel: MethodChannel? = null

    /** Dart installed its action handler; before that actions are queued. */
    @Volatile
    var dartListening: Boolean = false

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (nm.getNotificationChannel(CHANNEL_ALERTS) == null) {
            val ch = NotificationChannel(
                CHANNEL_ALERTS,
                context.getString(R.string.notif_channel_alerts),
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = context.getString(R.string.notif_channel_alerts_desc)
                enableVibration(true)
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            }
            nm.createNotificationChannel(ch)
        }
        if (nm.getNotificationChannel(CHANNEL_SERVICE) == null) {
            val ch = NotificationChannel(
                CHANNEL_SERVICE,
                context.getString(R.string.notif_channel_service),
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = context.getString(R.string.notif_channel_service_desc)
                setShowBadge(false)
            }
            nm.createNotificationChannel(ch)
        }
    }

    fun hasPermission(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    fun parseJsonAction(raw: String): Map<String, String>? = try {
        val o = JSONObject(raw)
        val out = HashMap<String, String>()
        val keys = o.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            val v = o.opt(k)
            if (v != null && v != JSONObject.NULL) out[k] = v.toString()
        }
        out
    } catch (_: Exception) {
        null
    }

    /** Delivers a notification action to Dart, or queues it for the next start. */
    fun dispatch(action: Map<String, String>) {
        val ch = methodChannel
        if (ch != null && dartListening) {
            main.post { ch.invokeMethod("onNotificationAction", HashMap(action)) }
            return
        }
        synchronized(pendingActions) { pendingActions.add(action) }
        if (ch == null) launchAppWithAction(action)
    }

    /** Picks up an action that arrived as an Intent extra (cold start / onNewIntent). */
    fun queueFromIntent(intent: Intent?) {
        val raw = intent?.getStringExtra(EXTRA_ACTION_JSON) ?: return
        intent.removeExtra(EXTRA_ACTION_JSON)
        val map = parseJsonAction(raw) ?: return
        val ch = methodChannel
        if (ch != null && dartListening) {
            main.post { ch.invokeMethod("onNotificationAction", HashMap(map)) }
        } else {
            synchronized(pendingActions) { pendingActions.add(map) }
        }
    }

    fun consumePending(): List<Map<String, String>> {
        synchronized(pendingActions) {
            val out = ArrayList<Map<String, String>>(pendingActions)
            pendingActions.clear()
            return out
        }
    }

    private fun launchAppWithAction(action: Map<String, String>) {
        val ctx = MainActivity.appContext ?: return
        val intent = Intent(ctx, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(EXTRA_ACTION_JSON, JSONObject(action as Map<*, *>).toString())
        }
        try {
            ctx.startActivity(intent)
        } catch (_: Exception) {
        }
    }

    @Suppress("UNCHECKED_CAST")
    fun toStringMap(m: Map<String, Any?>?): Map<String, String> {
        val out = HashMap<String, String>()
        if (m != null) {
            for ((k, v) in m) {
                if (v != null) out[k] = v.toString()
            }
        }
        return out
    }

    private fun piFlags(): Int =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun actionIntent(context: Context, data: Map<String, String>): Intent =
        Intent(context, NotificationActionReceiver::class.java).apply {
            putExtra(EXTRA_ACTION_JSON, JSONObject(data).toString())
        }

    fun showAlert(
        context: Context,
        id: Int,
        title: String,
        body: String,
        bigText: String?,
        actions: List<Map<String, Any?>>,
        payload: Map<String, String>,
        ongoing: Boolean,
        autoCancel: Boolean,
        silent: Boolean,
    ): Boolean {
        ensureChannels(context)
        if (!hasPermission(context)) return false

        val openData = LinkedHashMap<String, String>(payload)
        openData["action"] = "open"
        openData["notifId"] = id.toString()
        val contentIntent = PendingIntent.getActivity(
            context,
            id,
            Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                putExtra(EXTRA_ACTION_JSON, JSONObject(openData).toString())
            },
            piFlags()
        )

        val hideOnLock = try {
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getBoolean("flutter.hide_notification_text_v1", false)
        } catch (_: Exception) {
            false
        }
        val builder = NotificationCompat.Builder(context, CHANNEL_ALERTS)
            .setSmallIcon(R.drawable.ic_ph_stat)
            .setColor(0xFF2B7FFF.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText((bigText ?: body).ifBlank { title }))
            .setAutoCancel(autoCancel)
            .setOngoing(ongoing)
            .setOnlyAlertOnce(silent)
            .setShowWhen(!silent)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(if (hideOnLock) NotificationCompat.VISIBILITY_SECRET else NotificationCompat.VISIBILITY_PRIVATE)
            .setContentIntent(contentIntent)

        actions.forEachIndexed { index, a ->
            val label = (a["label"] as? String) ?: return@forEachIndexed
            val actionId = (a["id"] as? String) ?: return@forEachIndexed
            val data = LinkedHashMap<String, String>(payload)
            val extra = a["payload"]
            if (extra is Map<*, *>) {
                for ((k, v) in extra) {
                    if (k != null && v != null) data[k.toString()] = v.toString()
                }
            }
            data["action"] = actionId
            data["notifId"] = id.toString()
            val pi = PendingIntent.getBroadcast(
                context,
                id * 31 + index + 1,
                actionIntent(context, data),
                piFlags()
            )
            val actionBuilder = NotificationCompat.Action.Builder(0, label, pi)
            if (a["reply"] == true) {
                val remoteInput = RemoteInput.Builder(REPLY_KEY).setLabel(label).build()
                actionBuilder.addRemoteInput(remoteInput)
                actionBuilder.setAllowGeneratedReplies(true)
            }
            builder.addAction(actionBuilder.build())
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
            return false
        }
        postedAlerts.add(id)
        return true
    }

    fun cancelAlert(context: Context, id: Int) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        try {
            nm.cancel(id)
        } catch (_: Exception) {
        }
        postedAlerts.remove(id)
    }

    /**
     * Cancels every alert notification of this app (including ones left over
     * by a previous process) but never the foreground-service notification.
     */
    fun cancelAllAlerts(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                for (n in nm.activeNotifications) {
                    if (n.id != SERVICE_NOTIFICATION_ID && n.packageName == context.packageName) {
                        nm.cancel(n.id)
                    }
                }
            }
        } catch (_: Exception) {
        }
        for (id in postedAlerts) {
            if (id != SERVICE_NOTIFICATION_ID) {
                try {
                    nm.cancel(id)
                } catch (_: Exception) {
                }
            }
        }
        postedAlerts.clear()
    }
}

/** Handles taps on notification action buttons (Open / choices / Stop). */
class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val raw = intent.getStringExtra(PhNotificationBridge.EXTRA_ACTION_JSON) ?: return
        val parsed = PhNotificationBridge.parseJsonAction(raw) ?: return
        val action = LinkedHashMap<String, String>(parsed)
        // Inline reply typed straight in the notification (approval answer).
        try {
            val reply = RemoteInput.getResultsFromIntent(intent)?.getCharSequence(PhNotificationBridge.REPLY_KEY)?.toString()
            if (!reply.isNullOrBlank()) action["replyText"] = reply
        } catch (_: Exception) {
        }
        val id = action["notifId"]?.toIntOrNull()
        // Button presses dismiss their alert right away; the content tap is
        // auto-cancelled by the system.
        if (id != null && action["action"] != "open") {
            PhNotificationBridge.cancelAlert(context, id)
        }
        PhNotificationBridge.dispatch(action)
    }
}

/**
 * Keeps the process (and the Dart isolate with its SSE stream) alive while the
 * app is in the background. Shows a low-importance ongoing notification with
 * the current connection state. The service is started and stopped by Dart.
 */
class PhConnectionService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        PhNotificationBridge.ensureChannels(this)
        running = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: getString(R.string.notif_service_title)
        val body = intent?.getStringExtra(EXTRA_BODY) ?: ""
        val notification = buildNotification(this, title, body)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    PhNotificationBridge.SERVICE_NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(PhNotificationBridge.SERVICE_NOTIFICATION_ID, notification)
            }
        } catch (_: Exception) {
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopForegroundCompat()
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        running = false
        super.onDestroy()
    }

    private fun stopForegroundCompat() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
    }

    companion object {
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_BODY = "body"

        @Volatile
        var running: Boolean = false
            private set

        fun start(context: Context, title: String, body: String): Boolean {
            val intent = Intent(context, PhConnectionService::class.java).apply {
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
            }
            return try {
                ContextCompat.startForegroundService(context, intent)
                true
            } catch (_: Exception) {
                // ForegroundServiceStartNotAllowedException (Android 12+) or a
                // missing permission: notifications simply stay without FGS.
                false
            }
        }

        fun update(context: Context, title: String, body: String) {
            if (!running) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            try {
                nm.notify(
                    PhNotificationBridge.SERVICE_NOTIFICATION_ID,
                    buildNotification(context, title, body)
                )
            } catch (_: Exception) {
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, PhConnectionService::class.java))
            } catch (_: Exception) {
            }
            running = false
        }

        private fun buildNotification(context: Context, title: String, body: String): Notification {
            PhNotificationBridge.ensureChannels(context)
            val openIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            val pi = PendingIntent.getActivity(
                context,
                0,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            return NotificationCompat.Builder(context, PhNotificationBridge.CHANNEL_SERVICE)
                .setSmallIcon(R.drawable.ic_ph_stat)
                .setColor(0xFF2B7FFF.toInt())
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setOngoing(true)
                .setSilent(true)
                .setShowWhen(false)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setCategory(NotificationCompat.CATEGORY_SERVICE)
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setContentIntent(pi)
                .build()
        }
    }
}
