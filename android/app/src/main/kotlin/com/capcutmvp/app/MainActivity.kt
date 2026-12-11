package com.capcutmvp.app

import com.capcutmvp.app.media.ExportTransformer
import com.capcutmvp.app.media.MediaProbeHelper
import com.capcutmvp.app.media.PreviewPlayerEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.capcutmvp.app/media_engine"
        private const val EVENT_CHANNEL = "com.capcutmvp.app/media_events"
    }

    private var eventSink: EventChannel.EventSink? = null
    private lateinit var previewEngine: PreviewPlayerEngine
    private lateinit var exportTransformer: ExportTransformer

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        previewEngine = PreviewPlayerEngine(
            context = this,
            textureRegistry = flutterEngine.renderer,
            emitEvent = { payload -> runOnUiThread { eventSink?.success(payload) } }
        )

        exportTransformer = ExportTransformer(
            context = this,
            emitEvent = { payload -> runOnUiThread { eventSink?.success(payload) } }
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "createPreviewTexture" -> {
                        val textureId = previewEngine.createTexture()
                        result.success(textureId)
                    }

                    "loadDraft" -> {
                        val draftJson = call.argument<String>("draftJson") ?: ""
                        previewEngine.loadDraftJson(draftJson)
                        result.success(null)
                    }

                    "play" -> {
                        previewEngine.play()
                        result.success(null)
                    }

                    "pause" -> {
                        previewEngine.pause()
                        result.success(null)
                    }

                    "seekTo" -> {
                        val posMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                        previewEngine.seekTo(posMs)
                        result.success(null)
                    }

                    "releasePreview" -> {
                        previewEngine.release()
                        result.success(null)
                    }

                    "probeMedia" -> {
                        val path = call.argument<String>("path") ?: ""
                        val type = call.argument<String>("type") ?: "video"
                        val info = MediaProbeHelper.probe(path, type)
                        result.success(info)
                    }

                    "startExport" -> {
                        val draftJson = call.argument<String>("draftJson") ?: ""
                        val outputPath = call.argument<String>("outputPath") ?: ""
                        exportTransformer.startExport(draftJson, outputPath)
                        result.success(null)
                    }

                    "cancelExport" -> {
                        exportTransformer.cancelExport()
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        if (::previewEngine.isInitialized) {
            previewEngine.release()
        }
        if (::exportTransformer.isInitialized) {
            exportTransformer.cancelExport()
        }
        super.onDestroy()
    }
}
