package dev.pocketharness.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Quick access: home-screen widget, Quick Settings tile and app shortcuts.
 *
 * Dart pushes a small status snapshot here (working / approvals / done + the
 * most relevant chat); the widget and tile render it and open that chat when
 * tapped. Launch actions (widget, tile, shortcut) are queued here until Dart
 * asks for them.
 */
object PhQuickAccess {
    const val PREFS = "ph_quick_access"
    const val LAUNCH_PREFS = "ph_quick_launch"
    const val KEY_STATUS = "status"
    const val KEY_LAUNCH = "launch"

    fun update(context: Context, status: Map<String, Any?>) {
        val o = JSONObject()
        for ((k, v) in status) {
            if (v != null) o.put(k, v)
        }
        o.put("updatedAt", System.currentTimeMillis())
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_STATUS, o.toString()).apply()
        pushWidgets(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                TileService.requestListeningState(context, ComponentName(context, PhTileService::class.java))
            }
        } catch (_: Exception) {
        }
    }

    fun status(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_STATUS, null)
        return try {
            if (raw.isNullOrEmpty()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    fun queueLaunch(action: String, projectId: String, sessionId: String) {
        if (action.isBlank() && projectId.isBlank() && sessionId.isBlank()) return
        val o = JSONObject()
        o.put("action", action)
        o.put("projectId", projectId)
        o.put("sessionId", sessionId)
        val ctx = MainActivity.appContext ?: return
        ctx.getSharedPreferences(LAUNCH_PREFS, Context.MODE_PRIVATE).edit().putString(KEY_LAUNCH, o.toString()).apply()
    }

    fun queueFromIntent(intent: Intent?) {
        if (intent == null) return
        val action = intent.getStringExtra("ph_action") ?: ""
        val projectId = intent.getStringExtra("ph_project") ?: ""
        val sessionId = intent.getStringExtra("ph_session") ?: ""
        intent.removeExtra("ph_action")
        intent.removeExtra("ph_project")
        intent.removeExtra("ph_session")
        queueLaunch(action, projectId, sessionId)
    }

    fun consumeLaunch(context: Context): Map<String, String>? {
        val prefs = context.getSharedPreferences(LAUNCH_PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_LAUNCH, null) ?: return null
        prefs.edit().remove(KEY_LAUNCH).apply()
        return try {
            val o = JSONObject(raw)
            mapOf(
                "action" to o.optString("action", ""),
                "projectId" to o.optString("projectId", ""),
                "sessionId" to o.optString("sessionId", "")
            )
        } catch (_: Exception) {
            null
        }
    }

    fun openAppIntent(context: Context): Intent {
        val st = status(context)
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val projectId = st.optString("projectId", "")
            val sessionId = st.optString("sessionId", "")
            if (projectId.isNotEmpty() && sessionId.isNotEmpty()) {
                putExtra("ph_action", "open_session")
                putExtra("ph_project", projectId)
                putExtra("ph_session", sessionId)
            }
        }
        return intent
    }

    fun pushWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val ids = manager.getAppWidgetIds(ComponentName(context, PhWidgetProvider::class.java))
        for (id in ids) updateWidget(context, manager, id)
    }

    fun updateWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val st = status(context)
        val working = st.optInt("working", 0)
        val approvals = st.optInt("approvals", 0)
        val done = st.optInt("done", 0)
        val title = st.optString("title", "").ifBlank { "PocketHarness" }
        val views = RemoteViews(context.packageName, R.layout.ph_widget)
        views.setTextViewText(R.id.ph_widget_title, title)
        val parts = ArrayList<String>()
        parts.add("Working $working")
        parts.add("Approval $approvals")
        parts.add("Done $done")
        views.setTextViewText(R.id.ph_widget_counts, parts.joinToString("  ·  "))
        views.setTextViewText(
            R.id.ph_widget_hint,
            if (approvals > 0) "Tap to answer" else if (working > 0) "Tap to open chat" else "PocketHarness"
        )
        val pi = PendingIntent.getActivity(
            context,
            7001,
            openAppIntent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.ph_widget_root, pi)
        manager.updateAppWidget(widgetId, views)
    }
}

class PhWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) PhQuickAccess.updateWidget(context, appWidgetManager, id)
    }

    override fun onEnabled(context: Context) {
        PhQuickAccess.pushWidgets(context)
    }
}

class PhTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        val st = PhQuickAccess.status(this)
        val working = st.optInt("working", 0)
        val approvals = st.optInt("approvals", 0)
        val done = st.optInt("done", 0)
        val tile = qsTile ?: return
        tile.label = "PocketHarness"
        tile.state = if (working > 0 || approvals > 0) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (approvals > 0) "$approvals approval" else if (working > 0) "$working working" else "$done done"
        }
        try {
            tile.icon = Icon.createWithResource(this, R.drawable.ic_ph_stat)
        } catch (_: Exception) {
        }
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val intent = PhQuickAccess.openAppIntent(this)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val pi = PendingIntent.getActivity(
                    this,
                    7002,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                startActivityAndCollapse(pi)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(intent)
            }
        } catch (_: Exception) {
        }
    }
}
