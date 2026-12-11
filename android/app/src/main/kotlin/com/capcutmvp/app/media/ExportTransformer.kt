package com.capcutmvp.app.media

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import org.json.JSONObject
import java.io.File

/**
 * Hardware-accelerated offline MP4 exporter powered by AndroidX Media3 Transformer.
 */
@OptIn(UnstableApi::class)
class ExportTransformer(
    private val context: Context,
    private val emitEvent: (Map<String, Any>) -> Unit
) {
    private var transformer: Transformer? = null
    private val handler = Handler(Looper.getMainLooper())
    private val progressHolder = ProgressHolder()

    private val progressPoller = object : Runnable {
        override fun run() {
            val t = transformer ?: return
            val state = t.getProgress(progressHolder)
            if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                emitEvent(
                    mapOf(
                        "type" to "export_progress",
                        "progress" to (progressHolder.progress / 100.0)
                    )
                )
            }
            if (state != Transformer.PROGRESS_STATE_NOT_STARTED) {
                handler.postDelayed(this, 200L)
            }
        }
    }

    fun startExport(draftJson: String, outputPath: String) {
        cancelExport()

        val root = JSONObject(draftJson)
        val materials = root.optJSONObject("materials") ?: JSONObject()
        val mainTrack = root.optJSONArray("mainTrack") ?: return

        val editedItems = mutableListOf<EditedMediaItem>()
        for (i in 0 until mainTrack.length()) {
            val seg = mainTrack.getJSONObject(i)
            val materialId = seg.getString("materialId")
            val mat = materials.optJSONObject(materialId) ?: continue
            val path = mat.getString("path")
            val type = mat.optString("type", "video")
            val sourceStartMs = seg.optLong("sourceStartMs", 0L)
            val sourceEndMs = seg.optLong("sourceEndMs", 3000L)
            val muted = seg.optBoolean("muted", false)

            val uri = if (path.startsWith("content://") || path.startsWith("file://")) {
                Uri.parse(path)
            } else {
                Uri.fromFile(File(path))
            }

            val mediaItemBuilder = MediaItem.Builder().setUri(uri)
            if (type != "image") {
                mediaItemBuilder.setClippingConfiguration(
                    MediaItem.ClippingConfiguration.Builder()
                        .setStartPositionMs(sourceStartMs)
                        .setEndPositionMs(sourceEndMs)
                        .build()
                )
            }

            val editedBuilder = EditedMediaItem.Builder(mediaItemBuilder.build())
                .setRemoveAudio(muted)
            if (type == "image") {
                val durUs = (sourceEndMs - sourceStartMs).coerceAtLeast(200L) * 1000L
                editedBuilder.setDurationUs(durUs).setFrameRate(30)
            }
            editedItems.add(editedBuilder.build())
        }

        if (editedItems.isEmpty()) {
            emitEvent(mapOf("type" to "export_error", "error" to "Timeline is empty"))
            return
        }

        val sequence = EditedMediaItemSequence.Builder(editedItems).build()
        val composition = Composition.Builder(listOf(sequence)).build()

        val outFile = File(outputPath)
        outFile.parentFile?.mkdirs()
        if (outFile.exists()) outFile.delete()

        val t = Transformer.Builder(context)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    handler.removeCallbacks(progressPoller)
                    emitEvent(mapOf("type" to "export_done", "outputPath" to outputPath))
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException
                ) {
                    handler.removeCallbacks(progressPoller)
                    emitEvent(
                        mapOf(
                            "type" to "export_error",
                            "error" to (exportException.message ?: "Export failed")
                        )
                    )
                }
            })
            .build()

        transformer = t
        t.start(composition, outputPath)
        handler.post(progressPoller)
    }

    fun cancelExport() {
        handler.removeCallbacks(progressPoller)
        transformer?.cancel()
        transformer = null
    }
}
