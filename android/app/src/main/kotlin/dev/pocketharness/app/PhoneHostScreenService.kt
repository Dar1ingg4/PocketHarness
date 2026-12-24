package dev.pocketharness.app

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.ByteArrayOutputStream
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/**
 * Foreground service that mirrors the phone screen for the PC agent while the
 * phone acts as a host.
 *
 * Android requires an explicit user consent (MediaProjection) every time the
 * projection starts; MainActivity obtains it and starts this service with the
 * result. The service keeps the newest frame as a Bitmap and compresses it to
 * JPEG on demand (HostNative screenshot command), so the PC gets the screen
 * as it is right now without re-opening the consent dialog for every frame.
 *
 * The ongoing notification ("Screen is available to your PC") has a Stop
 * action; swiping the app away or stopping hosting also ends the projection.
 */
class PhoneHostScreenService : Service() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val frameLock = ReentrantLock()
    private val frameSignal = frameLock.newCondition()

    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var frameThread: HandlerThread? = null
    private var frameHandler: Handler? = null

    @Volatile
    private var projecting = false

    @Volatile
    private var lastBitmap: Bitmap? = null

    @Volatile
    private var lastWidth = 0

    @Volatile
    private var lastHeight = 0

    private var lastFrameAt = 0L
    private var screenWidth = 0
    private var screenHeight = 0
    private var screenDensity = 0

    private val projectionCallback = object : MediaProjection.Callback() {
        override fun onStop() {
            // The user revoked screen sharing from the system UI.
            mainHandler.post {
                releaseProjection()
                stopSelf()
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action == ACTION_STOP) {
            stopProjection()
            return START_NOT_STICKY
        }
        if (intent.action != ACTION_START) {
            stopSelf()
            return START_NOT_STICKY
        }
        // The foreground notification must be up before getMediaProjection()
        // on Android 14+, and within a few seconds of startForegroundService().
        val started = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, buildNotification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
            } else {
                startForeground(NOTIFICATION_ID, buildNotification())
            }
            true
        } catch (e: Exception) {
            false
        }
        if (!started) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (projecting) return START_NOT_STICKY
        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
        val data: Intent? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(EXTRA_DATA, Intent::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(EXTRA_DATA)
        }
        if (resultCode != Activity.RESULT_OK || data == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        startProjection(resultCode, data)
        return START_NOT_STICKY
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        // Rotation / fold: rebuild the virtual display at the new size.
        if (projecting) {
            frameHandler?.post { recreateDisplay() }
        }
    }

    override fun onDestroy() {
        releaseProjection()
        if (instance === this) instance = null
        super.onDestroy()
    }

    private fun startProjection(resultCode: Int, data: Intent) {
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as? MediaProjectionManager
        if (manager == null) {
            stopSelf()
            return
        }
        val projection = try {
            manager.getMediaProjection(resultCode, data)
        } catch (e: Exception) {
            null
        }
        if (projection == null) {
            stopSelf()
            return
        }
        mediaProjection = projection
        val thread = HandlerThread("ph-host-screen").also { it.start() }
        frameThread = thread
        val handler = Handler(thread.looper)
        frameHandler = handler
        try {
            projection.registerCallback(projectionCallback, handler)
        } catch (_: Exception) {
        }
        val (w, h) = PhoneHost.screenSize(this)
        screenWidth = w
        screenHeight = h
        screenDensity = resources.displayMetrics.densityDpi
        // Mark projecting before the first frame can arrive: a static screen may
        // deliver only one frame right after createVirtualDisplay().
        projecting = true
        if (!createDisplay()) {
            projecting = false
            releaseProjection()
            stopSelf()
            return
        }
    }

    private fun createDisplay(): Boolean {
        val projection = mediaProjection ?: return false
        val w = screenWidth
        val h = screenHeight
        if (w <= 0 || h <= 0) return false
        return try {
            val reader = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 2)
            reader.setOnImageAvailableListener({ r -> onFrame(r) }, frameHandler)
            val display = projection.createVirtualDisplay(
                "PocketHarnessHost",
                w, h, screenDensity,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                reader.surface, null, frameHandler
            )
            imageReader = reader
            virtualDisplay = display
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun recreateDisplay() {
        try { virtualDisplay?.release() } catch (_: Exception) {}
        virtualDisplay = null
        try { imageReader?.close() } catch (_: Exception) {}
        imageReader = null
        val (w, h) = PhoneHost.screenSize(this)
        if (w > 0 && h > 0) {
            screenWidth = w
            screenHeight = h
        }
        frameLock.withLock {
            lastBitmap?.recycle()
            lastBitmap = null
            lastWidth = 0
            lastHeight = 0
        }
        createDisplay()
    }

    private fun onFrame(reader: ImageReader) {
        if (!projecting) {
            try { reader.acquireLatestImage()?.close() } catch (_: Exception) {}
            return
        }
        val now = SystemClock.elapsedRealtime()
        // Throttle: screen changes can arrive at display refresh rate; 8 fps is
        // plenty for screenshots and keeps the CPU cool.
        if (now - lastFrameAt < 120) {
            try { reader.acquireLatestImage()?.close() } catch (_: Exception) {}
            return
        }
        var image: Image? = null
        try {
            image = reader.acquireLatestImage() ?: return
            val w = image.width
            val h = image.height
            if (w <= 0 || h <= 0) return
            val plane = image.planes[0]
            val buffer = plane.buffer
            val pixelStride = plane.pixelStride
            val rowStride = plane.rowStride
            if (pixelStride <= 0) return
            val rowPadding = rowStride - pixelStride * w
            val paddedWidth = w + rowPadding / pixelStride
            val padded = Bitmap.createBitmap(paddedWidth, h, Bitmap.Config.ARGB_8888)
            buffer.rewind()
            padded.copyPixelsFromBuffer(buffer)
            val frame = if (paddedWidth == w) padded else Bitmap.createBitmap(padded, 0, 0, w, h)
            if (frame !== padded) padded.recycle()
            frameLock.withLock {
                lastBitmap?.recycle()
                lastBitmap = frame
                lastWidth = w
                lastHeight = h
                lastFrameAt = now
                frameSignal.signalAll()
            }
        } catch (_: Exception) {
            // A dropped frame is fine: the next one replaces it.
        } finally {
            try { image?.close() } catch (_: Exception) {}
        }
    }

    /**
     * Compresses the newest frame to JPEG. Blocks up to [waitMs] for the first
     * frame after the projection started (call it from a worker thread).
     */
    private fun captureJpeg(quality: Int, waitMs: Long): Map<String, Any?>? {
        val deadline = SystemClock.elapsedRealtime() + waitMs
        return frameLock.withLock {
            while (lastBitmap == null) {
                val left = deadline - SystemClock.elapsedRealtime()
                if (left <= 0) break
                try {
                    frameSignal.awaitNanos(left * 1_000_000L)
                } catch (_: InterruptedException) {
                    break
                }
            }
            val bitmap = lastBitmap
            if (bitmap == null) {
                null
            } else {
                // Compress inside the lock so onFrame does not recycle the
                // bitmap while it is being encoded.
                val out = ByteArrayOutputStream(256 * 1024)
                val ok = try {
                    bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
                } catch (_: Exception) {
                    false
                }
                if (!ok) {
                    null
                } else {
                    mapOf(
                        "image" to out.toByteArray(),
                        "mime" to "image/jpeg",
                        "width" to lastWidth,
                        "height" to lastHeight
                    )
                }
            }
        }
    }

    private fun releaseProjection() {
        projecting = false
        try { virtualDisplay?.release() } catch (_: Exception) {}
        virtualDisplay = null
        try { imageReader?.close() } catch (_: Exception) {}
        imageReader = null
        val projection = mediaProjection
        mediaProjection = null
        if (projection != null) {
            try { projection.unregisterCallback(projectionCallback) } catch (_: Exception) {}
            try { projection.stop() } catch (_: Exception) {}
        }
        frameLock.withLock {
            lastBitmap?.recycle()
            lastBitmap = null
            lastWidth = 0
            lastHeight = 0
        }
        frameHandler = null
        val thread = frameThread
        frameThread = null
        try { thread?.quitSafely() } catch (_: Exception) {}
    }

    private fun stopProjection() {
        releaseProjection()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) stopForeground(STOP_FOREGROUND_REMOVE)
            else @Suppress("DEPRECATION") stopForeground(true)
        } catch (_: Exception) {
        }
        stopSelf()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (nm.getNotificationChannel(CHANNEL_ID) == null) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                getString(R.string.notif_channel_host_screen),
                NotificationManager.IMPORTANCE_LOW
            )
            ch.description = getString(R.string.notif_channel_host_screen_desc)
            nm.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val contentPi = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = Intent(this, PhoneHostScreenService::class.java).apply { action = ACTION_STOP }
        val stopPi = PendingIntent.getService(
            this, 1, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_ph_stat)
            .setColor(0xFF2B7FFF.toInt())
            .setContentTitle(getString(R.string.notif_host_screen_title))
            .setContentText(getString(R.string.notif_host_screen_text))
            .setStyle(NotificationCompat.BigTextStyle().bigText(getString(R.string.notif_host_screen_text)))
            .setOngoing(true)
            .setSilent(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(contentPi)
            .addAction(0, getString(R.string.notif_host_screen_stop), stopPi)
            .build()
    }

    companion object {
        const val ACTION_START = "dev.pocketharness.app.host.SCREEN_START"
        const val ACTION_STOP = "dev.pocketharness.app.host.SCREEN_STOP"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"
        private const val CHANNEL_ID = "ph_host_screen"
        private const val NOTIFICATION_ID = 28531

        @Volatile
        private var instance: PhoneHostScreenService? = null

        /** True while the screen projection service is running. */
        fun isActive(): Boolean = instance?.projecting == true

        /** JPEG of the newest frame, waiting up to [waitMs] for the first one; null when not sharing. */
        fun capture(quality: Int, waitMs: Long): Map<String, Any?>? {
            val svc = instance ?: return null
            if (!svc.projecting) return null
            return svc.captureJpeg(quality, waitMs)
        }

        fun start(context: Context, resultCode: Int, data: Intent): Boolean {
            val intent = Intent(context, PhoneHostScreenService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_RESULT_CODE, resultCode)
                putExtra(EXTRA_DATA, data)
            }
            return try {
                ContextCompat.startForegroundService(context, intent)
                true
            } catch (e: Exception) {
                false
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, PhoneHostScreenService::class.java))
            } catch (_: Exception) {
            }
        }
    }
}
