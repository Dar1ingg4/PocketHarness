package dev.pocketharness.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.FileOutputStream

/**
 * Receives ACTION_SEND / ACTION_SEND_MULTIPLE from other apps: text and/or
 * files (images, documents) are copied into the app cache and kept until Dart
 * asks for them ("Share to PocketHarness").
 */
object PhShareBridge {
    private const val MAX_BYTES = 25 * 1024 * 1024
    @Volatile
    private var pending: Map<String, Any?>? = null

    fun consume(): Map<String, Any?>? {
        val p = pending
        pending = null
        return p
    }

    fun peek(): Map<String, Any?>? = pending

    fun capture(context: Context, intent: Intent?): Boolean {
        if (intent == null) return false
        val action = intent.action ?: return false
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return false
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString() ?: ""
        val subject = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)?.toString() ?: ""
        val uris = ArrayList<Uri>()
        if (action == Intent.ACTION_SEND) {
            @Suppress("DEPRECATION")
            (intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))?.let { uris.add(it) }
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.addAll(it) }
        }
        try {
            val clip = intent.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    val uri = clip.getItemAt(i).uri
                    if (uri != null && !uris.contains(uri)) uris.add(uri)
                }
            }
        } catch (_: Exception) {
        }
        if (text.isBlank() && subject.isBlank() && uris.isEmpty()) return false
        val mime = intent.type ?: ""
        val files = ArrayList<Map<String, Any?>>()
        var index = 0
        for (uri in uris) {
            val copied = copyUri(context, uri, mime, "shared_${System.currentTimeMillis()}_${index++}")
            if (copied != null) files.add(copied)
        }
        pending = mapOf(
            "text" to text,
            "subject" to subject,
            "mime" to mime,
            "files" to files
        )
        return true
    }

    /** Copies a content:// (or file://) URI into the cache, bounded to 25 MB. */
    fun copyUri(context: Context, uri: Uri, fallbackMime: String, baseName: String): Map<String, Any?>? {
        var name = ""
        var mime = fallbackMime
        try {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (i >= 0) name = c.getString(i) ?: ""
                }
            }
            val type = context.contentResolver.getType(uri)
            if (!type.isNullOrBlank()) mime = type
        } catch (_: Exception) {
        }
        if (name.isBlank()) name = uri.lastPathSegment?.substringAfterLast('/') ?: baseName
        val ext = extensionFor(mime, name)
        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_").take(80).ifBlank { baseName }
        val outName = if (safe.contains('.')) safe else "$safe$ext"
        val dir = File(context.cacheDir, "ph_share").apply { mkdirs() }
        val outFile = File(dir, "${System.currentTimeMillis()}_$outName")
        return try {
            val input = context.contentResolver.openInputStream(uri) ?: return null
            input.use { inp ->
                FileOutputStream(outFile).use { out ->
                    val buf = ByteArray(64 * 1024)
                    var total = 0
                    while (true) {
                        val n = inp.read(buf)
                        if (n <= 0) break
                        total += n
                        if (total > MAX_BYTES) {
                            outFile.delete()
                            return null
                        }
                        out.write(buf, 0, n)
                    }
                }
            }
            mapOf(
                "path" to outFile.absolutePath,
                "name" to name,
                "mime" to mime.ifBlank { "application/octet-stream" },
                "size" to outFile.length()
            )
        } catch (_: Exception) {
            outFile.delete()
            null
        }
    }

    private fun extensionFor(mime: String, name: String): String {
        val dot = name.lastIndexOf('.')
        if (dot > 0 && dot >= name.length - 6) return name.substring(dot)
        return when {
            mime.startsWith("image/png") -> ".png"
            mime.startsWith("image/jpeg") -> ".jpg"
            mime.startsWith("image/webp") -> ".webp"
            mime.startsWith("image/gif") -> ".gif"
            mime.startsWith("image/") -> ".img"
            mime == "application/pdf" -> ".pdf"
            mime.startsWith("text/") -> ".txt"
            else -> ".bin"
        }
    }
}
