package dev.pocketharness.app

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.content.ComponentName
import android.content.Context
import android.graphics.Path
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Accessibility service used only while the phone acts as a host for the PC
 * agent (PocketHarness role "Use this phone from my PC").
 *
 * It gives the paired PC three things, and nothing else:
 *   - gestures: tap, swipe, long press (dispatchGesture);
 *   - reading the screen layout (rootInActiveWindow tree: text, ids, bounds);
 *   - text input into the focused field and the system keys
 *     (back / home / recents / notifications / quick settings).
 *
 * Every call comes from HostNative.command(), i.e. from a command the PC sent
 * over the authenticated WebSocket. The user can stop everything at any time
 * by turning the service off in Android settings or by stopping hosting in
 * the app.
 */
class PhoneHostAccessibilityService : AccessibilityService() {
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // No event listening is needed: the PC pulls the screen tree on demand.
    }

    override fun onInterrupt() {}

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        if (instance === this) instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    // ---- gestures ---------------------------------------------------------

    private fun runGesture(gesture: GestureDescription, onDone: (Boolean) -> Unit) {
        val dispatched = try {
            dispatchGesture(gesture, object : GestureResultCallback() {
                override fun onCompleted(gestureDescription: GestureDescription?) {
                    onDone(true)
                }

                override fun onCancelled(gestureDescription: GestureDescription?) {
                    onDone(false)
                }
            }, mainHandler)
        } catch (e: Exception) {
            false
        }
        if (!dispatched) onDone(false)
    }

    fun tap(x: Float, y: Float, onDone: (Boolean) -> Unit) {
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0, 60)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        runGesture(gesture, onDone)
    }

    fun swipes(x1: Float, y1: Float, x2: Float, y2: Float, durationMs: Long, onDone: (Boolean) -> Unit) {
        val path = Path().apply {
            moveTo(x1, y1)
            lineTo(x2, y2)
        }
        val stroke = GestureDescription.StrokeDescription(path, 0, durationMs.coerceIn(50, 5000))
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        runGesture(gesture, onDone)
    }

    fun longPress(x: Float, y: Float, durationMs: Long, onDone: (Boolean) -> Unit) {
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0, durationMs.coerceIn(200, 5000))
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        runGesture(gesture, onDone)
    }

    // ---- screen tree ------------------------------------------------------

    private fun nodeMap(node: AccessibilityNodeInfo): Map<String, Any?> {
        val rect = Rect()
        node.getBoundsInScreen(rect)
        val text = node.text?.toString() ?: ""
        val desc = node.contentDescription?.toString() ?: ""
        val out = LinkedHashMap<String, Any?>()
        if (text.isNotEmpty()) out["text"] = text
        if (desc.isNotEmpty()) out["desc"] = desc
        out["id"] = node.viewIdResourceName ?: ""
        out["cls"] = node.className?.toString() ?: ""
        out["bounds"] = listOf(rect.left, rect.top, rect.right, rect.bottom)
        if (node.isClickable) out["clickable"] = true
        if (node.isFocusable) out["focusable"] = true
        if (node.isFocused) out["focused"] = true
        if (node.isEditable) out["editable"] = true
        if (node.isScrollable) out["scrollable"] = true
        if (node.isChecked) out["checked"] = true
        if (node.isSelected) out["selected"] = true
        if (!node.isEnabled) out["enabled"] = false
        return out
    }

    /** Breadth-first dump of the active window's accessibility tree. */
    fun uiDump(limit: Int): Map<String, Any?> {
        val root = try { rootInActiveWindow } catch (e: Exception) { null }
            ?: return mapOf("nodes" to emptyList<Map<String, Any?>>(), "truncated" to false, "package" to "")
        val nodes = ArrayList<Map<String, Any?>>()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var truncated = false
        while (queue.isNotEmpty()) {
            val node = queue.removeFirst()
            if (nodes.size >= limit) { truncated = true; break }
            if (!node.isVisibleToUser) {
                // Invisible containers can still hold visible children (e.g. recycled lists),
                // so keep walking but do not report the container itself.
                enqueueChildren(node, queue)
                continue
            }
            nodes.add(nodeMap(node))
            enqueueChildren(node, queue)
        }
        return mapOf(
            "nodes" to nodes,
            "truncated" to truncated,
            "package" to (root.packageName?.toString() ?: ""),
            "count" to nodes.size,
        )
    }

    private fun enqueueChildren(node: AccessibilityNodeInfo, queue: ArrayDeque<AccessibilityNodeInfo>) {
        val count = try { node.childCount } catch (e: Exception) { 0 }
        for (i in 0 until count) {
            val child = try { node.getChild(i) } catch (e: Exception) { null }
            if (child != null) queue.add(child)
        }
    }

    // ---- text + keys ------------------------------------------------------

    private fun findEditable(root: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        val focused = try { root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) } catch (e: Exception) { null }
        if (focused != null && focused.isEditable) return focused
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var firstEditable: AccessibilityNodeInfo? = null
        var visited = 0
        while (queue.isNotEmpty() && visited < 600) {
            val node = queue.removeFirst()
            visited++
            if (node.isEditable) {
                if (node.isFocused) return node
                if (firstEditable == null) firstEditable = node
            }
            val count = try { node.childCount } catch (e: Exception) { 0 }
            for (i in 0 until count) {
                val child = try { node.getChild(i) } catch (e: Exception) { null }
                if (child != null) queue.add(child)
            }
        }
        return firstEditable
    }

    fun typeText(text: String): Boolean {
        val root = try { rootInActiveWindow } catch (e: Exception) { null } ?: return false
        val node = findEditable(root) ?: return false
        val args = Bundle()
        args.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        return try {
            node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        } catch (e: Exception) {
            false
        }
    }

    /** Returns the global action constant for [key], or -1 when unknown/unsupported. */
    private fun globalActionFor(key: String): Int {
        return when (key.trim().lowercase()) {
            "back" -> GLOBAL_ACTION_BACK
            "home" -> GLOBAL_ACTION_HOME
            "recents", "recent" -> GLOBAL_ACTION_RECENTS
            "notifications", "notification" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) GLOBAL_ACTION_NOTIFICATIONS else -1
            "quick_settings", "quicksettings", "quicksettingspanel" ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) GLOBAL_ACTION_QUICK_SETTINGS else -1
            else -> -1
        }
    }

    fun pressKey(key: String): Boolean {
        val action = globalActionFor(key)
        if (action < 0) return false
        return try { performGlobalAction(action) } catch (e: Exception) { false }
    }

    // ---- tap by text ------------------------------------------------------

    private class Match(val node: AccessibilityNodeInfo, val text: String, val exact: Boolean, val order: Int)

    private fun findMatches(root: AccessibilityNodeInfo, query: String): List<Match> {
        val needle = query.trim().lowercase()
        if (needle.isEmpty()) return emptyList()
        val out = ArrayList<Match>()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var order = 0
        var visited = 0
        while (queue.isNotEmpty() && visited < 800) {
            val node = queue.removeFirst()
            visited++
            val text = node.text?.toString() ?: ""
            val desc = node.contentDescription?.toString() ?: ""
            val t = text.lowercase()
            val d = desc.lowercase()
            val exact = t == needle || d == needle
            if (exact || t.contains(needle) || d.contains(needle)) {
                val label = if (t.contains(needle)) text else desc
                out.add(Match(node, label, exact, order++))
            }
            val count = try { node.childCount } catch (e: Exception) { 0 }
            for (i in 0 until count) {
                val child = try { node.getChild(i) } catch (e: Exception) { null }
                if (child != null) queue.add(child)
            }
        }
        // Exact matches first, then the traversal order.
        return out.sortedWith(compareBy({ if (it.exact) 0 else 1 }, { it.order }))
    }

    private fun clickableAncestor(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        var cur: AccessibilityNodeInfo? = node
        var depth = 0
        while (cur != null && depth < 8) {
            if (cur.isClickable) return cur
            cur = try { cur.parent } catch (e: Exception) { null }
            depth++
        }
        return null
    }

    /**
     * Taps the [index]-th element whose text/description contains [query].
     * Prefers clicking a clickable node; falls back to a gesture tap at its centre.
     */
    fun tapText(query: String, index: Int, onDone: (Map<String, Any?>?, String?, String?) -> Unit) {
        val root = try { rootInActiveWindow } catch (e: Exception) { null }
        if (root == null) {
            onDone(null, "no_window", "No active window on the phone")
            return
        }
        val matches = findMatches(root, query)
        if (matches.isEmpty()) {
            onDone(null, "not_found", "No UI element with text \"$query\"")
            return
        }
        val idx = index.coerceIn(0, matches.size - 1)
        val match = matches[idx]
        val rect = Rect()
        match.node.getBoundsInScreen(rect)
        val bounds = listOf(rect.left, rect.top, rect.right, rect.bottom)
        val clickable = clickableAncestor(match.node)
        if (clickable != null) {
            val clicked = try { clickable.performAction(AccessibilityNodeInfo.ACTION_CLICK) } catch (e: Exception) { false }
            if (clicked) {
                onDone(mapOf("ok" to true, "text" to match.text, "bounds" to bounds, "via" to "click"), null, null)
                return
            }
        }
        val cx = (rect.left + rect.right) / 2f
        val cy = (rect.top + rect.bottom) / 2f
        tap(cx, cy) { ok ->
            if (ok) {
                onDone(mapOf("ok" to true, "text" to match.text, "bounds" to bounds, "via" to "gesture"), null, null)
            } else {
                onDone(null, "command_failed", "Android rejected the tap gesture")
            }
        }
    }

    companion object {
        @Volatile
        var instance: PhoneHostAccessibilityService? = null
            private set

        private fun component(context: Context) =
            ComponentName(context.packageName, PhoneHostAccessibilityService::class.java.name)

        /** True when the user enabled PocketHarness' accessibility service in Android settings. */
        fun isEnabled(context: Context): Boolean {
            if (instance != null) return true
            return try {
                val enabled = Settings.Secure.getString(context.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
                val flat = component(context).flattenToString()
                val short = component(context).flattenToShortString()
                enabled.split(':').any { it.equals(flat, ignoreCase = true) || it.equals(short, ignoreCase = true) }
            } catch (e: Exception) {
                false
            }
        }
    }
}
