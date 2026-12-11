package com.capcutmvp.app.media

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.view.TextureRegistry
import org.json.JSONObject
import java.io.File

/**
 * Hardware-accelerated preview player using AndroidX Media3 ExoPlayer.
 * Renders frames directly onto a Flutter SurfaceTexture (zero-copy GPU path).
 */
@OptIn(UnstableApi::class)
class PreviewPlayerEngine(
    private val context: Context,
    private val textureRegistry: TextureRegistry,
    private val emitEvent: (Map<String, Any>) -> Unit
) {
    private var textureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var surface: Surface? = null
    private var player: ExoPlayer? = null
    private var segmentStartOffsetsMs: List<Long> = emptyList()
    private var segmentSpeeds: List<Float> = emptyList()

    private val handler = Handler(Looper.getMainLooper())
    private val positionTicker = object : Runnable {
        override fun run() {
            val p = player ?: return
            if (p.isPlaying) {
                emitEvent(
                    mapOf(
                        "type" to "position",
                        "positionMs" to currentTimelinePositionMs(p)
                    )
                )
                handler.postDelayed(this, 33L) // ~30fps UI playhead sync
            }
        }
    }

    fun createTexture(): Long {
        release()
        val entry = textureRegistry.createSurfaceTexture()
        textureEntry = entry
        surface = Surface(entry.surfaceTexture())

        val exo = ExoPlayer.Builder(context).build().apply {
            setVideoSurface(surface)
            addListener(object : Player.Listener {
                override fun onIsPlayingChanged(isPlaying: Boolean) {
                    emitEvent(mapOf("type" to "state", "isPlaying" to isPlaying))
                    if (isPlaying) {
                        handler.removeCallbacks(positionTicker)
                        handler.post(positionTicker)
                    } else {
                        handler.removeCallbacks(positionTicker)
                    }
                }

                override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                    val idx = currentMediaItemIndex
                    val speed = segmentSpeeds.getOrElse(idx) { 1.0f }
                    playbackParameters = PlaybackParameters(speed)
                }
            })
        }
        player = exo
        return entry.id()
    }

    fun loadDraftJson(draftJson: String) {
        val exo = player ?: return
        if (draftJson.isBlank()) return

        val root = JSONObject(draftJson)
        val materials = root.optJSONObject("materials") ?: JSONObject()
        val mainTrack = root.optJSONArray("mainTrack") ?: return

        val items = mutableListOf<MediaItem>()
        val offsets = mutableListOf<Long>()
        val speeds = mutableListOf<Float>()
        var cursorMs = 0L

        for (i in 0 until mainTrack.length()) {
            val seg = mainTrack.getJSONObject(i)
            val materialId = seg.getString("materialId")
            val mat = materials.optJSONObject(materialId) ?: continue
            val path = mat.getString("path")
            val type = mat.optString("type", "video")

            val sourceStartMs = seg.optLong("sourceStartMs", 0L)
            val sourceEndMs = seg.optLong("sourceEndMs", 3000L)
            val speed = seg.optDouble("speed", 1.0).toFloat().coerceIn(0.25f, 4.0f)

            val uri = if (path.startsWith("content://") || path.startsWith("file://")) {
                Uri.parse(path)
            } else {
                Uri.fromFile(File(path))
            }

            val builder = MediaItem.Builder().setUri(uri)
            if (type == "image") {
                builder.setImageDurationMs((sourceEndMs - sourceStartMs).coerceAtLeast(200L))
            } else {
                builder.setClippingConfiguration(
                    MediaItem.ClippingConfiguration.Builder()
                        .setStartPositionMs(sourceStartMs)
                        .setEndPositionMs(sourceEndMs)
                        .build()
                )
            }

            items.add(builder.build())
            offsets.add(cursorMs)
            speeds.add(speed)
            val effDur = ((sourceEndMs - sourceStartMs) / speed).toLong().coerceAtLeast(100L)
            cursorMs += effDur
        }

        segmentStartOffsetsMs = offsets
        segmentSpeeds = speeds

        exo.setMediaItems(items, true)
        if (speeds.isNotEmpty()) {
            exo.playbackParameters = PlaybackParameters(speeds.first())
        }
        exo.prepare()
    }

    fun play() {
        player?.play()
    }

    fun pause() {
        player?.pause()
    }

    fun seekTo(timelinePositionMs: Long) {
        val exo = player ?: return
        if (segmentStartOffsetsMs.isEmpty()) return

        var targetIndex = 0
        for (i in segmentStartOffsetsMs.indices) {
            if (timelinePositionMs >= segmentStartOffsetsMs[i]) {
                targetIndex = i
            } else {
                break
            }
        }
        val offsetWithinSegment = (timelinePositionMs - segmentStartOffsetsMs[targetIndex]).coerceAtLeast(0L)
        val speed = segmentSpeeds.getOrElse(targetIndex) { 1.0f }
        val sourcePositionMs = (offsetWithinSegment * speed).toLong()
        exo.seekTo(targetIndex, sourcePositionMs)
    }

    private fun currentTimelinePositionMs(exo: ExoPlayer): Long {
        val idx = exo.currentMediaItemIndex
        val base = segmentStartOffsetsMs.getOrElse(idx) { 0L }
        val speed = segmentSpeeds.getOrElse(idx) { 1.0f }
        return base + (exo.currentPosition / speed).toLong()
    }

    fun release() {
        handler.removeCallbacks(positionTicker)
        player?.release()
        player = null
        surface?.release()
        surface = null
        textureEntry?.release()
        textureEntry = null
    }
}
