package dev.pocketharness.app

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.DisplayMetrics
import android.view.WindowManager
import java.io.InputStream
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** A command failed in a way the PC should see (code + human message). */
class HostException(val code: String, message: String) : Exception(message)

/**
 * Dispatcher for the "phone as host" commands the PC sends over the gateway
 * WebSocket. MainActivity exposes it on the "dev.pocketharness.app/host"
 * MethodChannel:
 *
 *   status                    -> {screen, accessibility, width, height, shell}
 *   requestScreen / stopScreen / openAccessibilitySettings
 *   command {method, params}  -> screenshot, ui_dump, tap, tap_text,
 *                                long_press, swipe, type, key, shell, open_app
 *
 * Only commands that arrive through the authenticated gateway connection are
 * executed; there is no other entry point.
 */
object PhoneHost {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val worker = Executors.newCachedThreadPool()

    private const val MAX_STDOUT = 128 * 1024
    private const val MAX_STDERR = 64 * 1024

    // ---- status -----------------------------------------------------------

    @Suppress("DEPRECATION")
    fun screenSize(context: Context): Pair<Int, Int> {
        val wm = context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
        if (wm != null) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val bounds = wm.currentWindowMetrics.bounds
                    if (bounds.width() > 0 && bounds.height() > 0) {
                        return Pair(bounds.width(), bounds.height())
                    }
                } else {
                    val dm = DisplayMetrics()
                    wm.defaultDisplay.getRealMetrics(dm)
                    if (dm.widthPixels > 0 && dm.heightPixels > 0) {
                        return Pair(dm.widthPixels, dm.heightPixels)
                    }
                }
            } catch (_: Exception) {
            }
        }
        val dm = context.resources.displayMetrics
        return Pair(dm.widthPixels, dm.heightPixels)
    }

    fun status(context: Context): Map<String, Any?> {
        val (w, h) = screenSize(context)
        return mapOf(
            "screen" to PhoneHostScreenService.isActive(),
            "accessibility" to PhoneHostAccessibilityService.isEnabled(context),
            "width" to w,
            "height" to h,
            "shell" to true,
            "openApp" to true,
            "model" to (Build.MODEL ?: ""),
            "android" to (Build.VERSION.RELEASE ?: ""),
        )
    }

    private fun num(params: Map<String, Any?>, key: String): Double {
        val v = params[key]
        when (v) {
            is Number -> return v.toDouble()
            is String -> v.toDoubleOrNull()?.let { return it }
        }
        throw HostException("bad_request", "Missing or invalid number \"$key\"")
    }

    private fun clampInt(params: Map<String, Any?>, key: String, def: Int, min: Int, max: Int): Int {
        val v = params[key] as? Number ?: return def
        return v.toInt().coerceIn(min, max)
    }

    private fun requireAccessibility(): PhoneHostAccessibilityService =
        PhoneHostAccessibilityService.instance
            ?: throw HostException(
                "accessibility_not_enabled",
                "Accessibility is turned off on the phone. Open PocketHarness → Phone host → Accessibility and enable PocketHarness."
            )

    // ---- command entry point ---------------------------------------------

    fun execute(
        context: Context,
        method: String,
        params: Map<String, Any?>,
        reply: (Map<String, Any?>?, HostException?) -> Unit
    ) {
        val app = context.applicationContext
        val done = AtomicBoolean(false)
        val finish: (Map<String, Any?>?, HostException?) -> Unit = { res, err ->
            if (done.compareAndSet(false, true)) {
                mainHandler.post { reply(res, err) }
            }
        }
        try {
            when (method) {
                "status" -> finish(status(app), null)
                "screenshot" -> worker.execute {
                    try {
                        val quality = clampInt(params, "quality", 70, 40, 90)
                        val res = PhoneHostScreenService.capture(quality, 3500)
                        if (res != null) finish(res, null)
                        else finish(
                            null,
                            HostException(
                                "screen_not_available",
                                "Screen capture is off on the phone. Open PocketHarness → Phone host → Screen and allow it."
                            )
                        )
                    } catch (e: Exception) {
                        finish(null, HostException("screenshot_failed", e.message ?: "Could not capture the screen"))
                    }
                }
                "ui_dump" -> worker.execute {
                    try {
                        val svc = PhoneHostAccessibilityService.instance
                        if (svc == null) {
                            finish(null, HostException("accessibility_not_enabled", "Accessibility is turned off on the phone"))
                        } else {
                            val limit = clampInt(params, "limit", 200, 1, 400)
                            finish(svc.uiDump(limit), null)
                        }
                    } catch (e: Exception) {
                        finish(null, HostException("command_failed", e.message ?: "Could not read the screen"))
                    }
                }
                "tap" -> {
                    val svc = requireAccessibility()
                    val (w, h) = screenSize(app)
                    val x = num(params, "x").coerceIn(0.0, (w - 1).toDouble()).toFloat()
                    val y = num(params, "y").coerceIn(0.0, (h - 1).toDouble()).toFloat()
                    svc.tap(x, y) { ok ->
                        finish(if (ok) mapOf("ok" to true, "x" to x.toInt(), "y" to y.toInt()) else null,
                            if (ok) null else HostException("command_failed", "Android rejected the tap gesture"))
                    }
                }
                "swipe" -> {
                    val svc = requireAccessibility()
                    val (w, h) = screenSize(app)
                    val x1 = num(params, "x1").coerceIn(0.0, (w - 1).toDouble()).toFloat()
                    val y1 = num(params, "y1").coerceIn(0.0, (h - 1).toDouble()).toFloat()
                    val x2 = num(params, "x2").coerceIn(0.0, (w - 1).toDouble()).toFloat()
                    val y2 = num(params, "y2").coerceIn(0.0, (h - 1).toDouble()).toFloat()
                    val duration = clampInt(params, "durationMs", 300, 50, 5000).toLong()
                    svc.swipes(x1, y1, x2, y2, duration) { ok ->
                        finish(if (ok) mapOf("ok" to true) else null,
                            if (ok) null else HostException("command_failed", "Android rejected the swipe gesture"))
                    }
                }
                "long_press" -> {
                    val svc = requireAccessibility()
                    val (w, h) = screenSize(app)
                    val x = num(params, "x").coerceIn(0.0, (w - 1).toDouble()).toFloat()
                    val y = num(params, "y").coerceIn(0.0, (h - 1).toDouble()).toFloat()
                    val duration = clampInt(params, "durationMs", 600, 200, 5000).toLong()
                    svc.longPress(x, y, duration) { ok ->
                        finish(if (ok) mapOf("ok" to true) else null,
                            if (ok) null else HostException("command_failed", "Android rejected the long-press gesture"))
                    }
                }
                "type" -> {
                    val svc = requireAccessibility()
                    val text = (params["text"] as? String) ?: ""
                    if (text.length > 5000) throw HostException("bad_request", "Text is too long (max 5000 characters)")
                    val ok = svc.typeText(text)
                    if (ok) finish(mapOf("ok" to true, "length" to text.length), null)
                    else finish(null, HostException("no_focus", "No editable text field is focused on the phone. Tap the field first."))
                }
                "key" -> {
                    val svc = requireAccessibility()
                    val key = ((params["key"] as? String) ?: "").trim().lowercase()
                    val known = listOf("back", "home", "recents", "recent", "notifications", "notification", "quick_settings", "quicksettings", "quicksettingspanel")
                    if (!known.contains(key)) throw HostException("bad_request", "Unknown key: $key")
                    val ok = svc.pressKey(key)
                    if (ok) finish(mapOf("ok" to true, "key" to key), null)
                    else finish(null, HostException("not_supported", "Android did not accept the \"$key\" key on this version"))
                }
                "tap_text" -> {
                    val svc = requireAccessibility()
                    val query = (params["text"] as? String)?.trim() ?: ""
                    if (query.isEmpty()) throw HostException("bad_request", "Argument \"text\" is required")
                    if (query.length > 200) throw HostException("bad_request", "Text to search is too long")
                    val index = (params["index"] as? Number)?.toInt()?.coerceAtLeast(0) ?: 0
                    svc.tapText(query, index) { res, code, message ->
                        if (res != null) finish(res, null)
                        else finish(null, HostException(code ?: "command_failed", message ?: "Could not tap the element"))
                    }
                }
                "shell" -> worker.execute {
                    try {
                        val command = (params["command"] as? String) ?: ""
                        if (command.isBlank()) {
                            finish(null, HostException("bad_request", "Argument \"command\" is required"))
                        } else if (command.length > 8000) {
                            finish(null, HostException("bad_request", "Command is too long"))
                        } else {
                            val timeout = clampInt(params, "timeoutMs", 20000, 500, 110000)
                            finish(runShell(command, timeout), null)
                        }
                    } catch (e: Exception) {
                        finish(null, HostException("shell_failed", e.message ?: "Could not run the command"))
                    }
                }
                "open_app" -> {
                    val pkg = (params["package"] as? String)?.trim() ?: ""
                    if (pkg.isEmpty()) throw HostException("bad_request", "Argument \"package\" is required")
                    val intent = app.packageManager.getLaunchIntentForPackage(pkg)
                        ?: throw HostException("app_not_found", "No launchable app with package \"$pkg\" is installed")
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    app.startActivity(intent)
                    finish(mapOf("ok" to true, "package" to pkg), null)
                }
                else -> finish(null, HostException("not_supported", "Unknown host command: $method"))
            }
        } catch (e: HostException) {
            finish(null, e)
        } catch (e: Exception) {
            finish(null, HostException("command_failed", e.message ?: "Command failed"))
        }
    }

    // ---- shell (app sandbox) ----------------------------------------------

    private fun drain(input: InputStream, sink: StringBuilder, limit: Int) {
        try {
            val buf = ByteArray(8192)
            var total = 0
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                if (total < limit) {
                    val take = minOf(n, limit - total)
                    sink.append(String(buf, 0, take, Charsets.UTF_8))
                    total += take
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun runShell(command: String, timeoutMs: Int): Map<String, Any?> {
        val process = ProcessBuilder("sh", "-c", command)
            .redirectErrorStream(false)
            .start()
        val out = StringBuilder()
        val err = StringBuilder()
        val outThread = Thread { drain(process.inputStream, out, MAX_STDOUT) }.apply {
            isDaemon = true
            start()
        }
        val errThread = Thread { drain(process.errorStream, err, MAX_STDERR) }.apply {
            isDaemon = true
            start()
        }
        var timedOut = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (!process.waitFor(timeoutMs.toLong(), TimeUnit.MILLISECONDS)) {
                timedOut = true
                process.destroyForcibly()
            }
        } else {
            val deadline = System.currentTimeMillis() + timeoutMs
            while (true) {
                try {
                    process.exitValue()
                    break
                } catch (_: IllegalThreadStateException) {
                    if (System.currentTimeMillis() >= deadline) {
                        timedOut = true
                        process.destroyForcibly()
                        break
                    }
                    Thread.sleep(50)
                }
            }
        }
        try { outThread.join(400) } catch (_: InterruptedException) {}
        try { errThread.join(400) } catch (_: InterruptedException) {}
        val exit = try { process.exitValue() } catch (_: Exception) { -1 }
        return mapOf(
            "exitCode" to exit,
            "stdout" to out.toString(),
            "stderr" to err.toString(),
            "timedOut" to timedOut,
        )
    }
}
