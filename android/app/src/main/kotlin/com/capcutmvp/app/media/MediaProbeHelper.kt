package com.capcutmvp.app.media

import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever

/**
 * Lightweight metadata prober. Reads dimensions & duration without decoding frames into RAM.
 */
object MediaProbeHelper {
    fun probe(path: String, type: String): Map<String, Any> {
        if (type == "image") {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, opts)
            return mapOf(
                "durationMs" to 3000,
                "width" to (if (opts.outWidth > 0) opts.outWidth else 1080),
                "height" to (if (opts.outHeight > 0) opts.outHeight else 1920)
            )
        }

        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 5000L
            val width = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 1080
            val height = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 1920
            mapOf(
                "durationMs" to durationMs,
                "width" to width,
                "height" to height
            )
        } catch (_: Exception) {
            mapOf("durationMs" to 5000, "width" to 1080, "height" to 1920)
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }
}
