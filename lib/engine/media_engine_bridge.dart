import 'dart:async';
import 'package:flutter/services.dart';
import '../core/models/media_models.dart';

class ProbedMediaInfo {
  const ProbedMediaInfo({
    required this.durationMs,
    required this.width,
    required this.height,
  });

  final int durationMs;
  final int width;
  final int height;
}

class MediaEngineEvent {
  const MediaEngineEvent({
    required this.type,
    this.positionMs,
    this.isPlaying,
    this.exportProgress,
    this.outputPath,
    this.error,
  });

  final String type; // position | state | export_progress | export_done | export_error
  final int? positionMs;
  final bool? isPlaying;
  final double? exportProgress;
  final String? outputPath;
  final String? error;

  factory MediaEngineEvent.fromMap(Map<dynamic, dynamic> map) {
    return MediaEngineEvent(
      type: map['type'] as String? ?? 'unknown',
      positionMs: (map['positionMs'] as num?)?.toInt(),
      isPlaying: map['isPlaying'] as bool?,
      exportProgress: (map['progress'] as num?)?.toDouble(),
      outputPath: map['outputPath'] as String?,
      error: map['error'] as String?,
    );
  }
}

/// Platform bridge connecting Flutter UI to Android Media3 / iOS AVFoundation.
class MediaEngineBridge {
  static const _methodChannel = MethodChannel('com.capcutmvp.app/media_engine');
  static const _eventChannel = EventChannel('com.capcutmvp.app/media_events');

  Stream<MediaEngineEvent>? _eventStream;

  Stream<MediaEngineEvent> get events {
    _eventStream ??= _eventChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return MediaEngineEvent.fromMap(event);
      }
      return const MediaEngineEvent(type: 'unknown');
    });
    return _eventStream!;
  }

  Future<int?> createPreviewTexture() async {
    try {
      return await _methodChannel.invokeMethod<int>('createPreviewTexture');
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> loadDraft(ProjectDraft draft) async {
    try {
      await _methodChannel.invokeMethod<void>('loadDraft', {
        'draftJson': draft.toJsonString(),
      });
    } on MissingPluginException {
      // Safe fallback when running widget tests without native host.
    }
  }

  Future<void> play() async {
    try {
      await _methodChannel.invokeMethod<void>('play');
    } on MissingPluginException {
      // No-op in test environment.
    }
  }

  Future<void> pause() async {
    try {
      await _methodChannel.invokeMethod<void>('pause');
    } on MissingPluginException {
      // No-op in test environment.
    }
  }

  Future<void> seekTo(int positionMs) async {
    try {
      await _methodChannel.invokeMethod<void>('seekTo', {
        'positionMs': positionMs,
      });
    } on MissingPluginException {
      // No-op in test environment.
    }
  }

  Future<void> releasePreview() async {
    try {
      await _methodChannel.invokeMethod<void>('releasePreview');
    } on MissingPluginException {
      // No-op in test environment.
    }
  }

  Future<ProbedMediaInfo> probeMedia(String path, MediaType type) async {
    try {
      final result = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'probeMedia',
        {'path': path, 'type': type.name},
      );
      if (result != null) {
        return ProbedMediaInfo(
          durationMs: (result['durationMs'] as num?)?.toInt() ??
              (type == MediaType.image ? 3000 : 5000),
          width: (result['width'] as num?)?.toInt() ?? 1080,
          height: (result['height'] as num?)?.toInt() ?? 1920,
        );
      }
    } on MissingPluginException {
      // Fallback defaults for non-native tests.
    }
    return ProbedMediaInfo(
      durationMs: type == MediaType.image ? 3000 : 5000,
      width: 1080,
      height: 1920,
    );
  }

  Future<void> startExport({
    required ProjectDraft draft,
    required ExportConfig config,
    required String outputPath,
  }) async {
    await _methodChannel.invokeMethod<void>('startExport', {
      'draftJson': draft.toJsonString(),
      'config': config.toJson(),
      'outputPath': outputPath,
    });
  }

  Future<void> cancelExport() async {
    try {
      await _methodChannel.invokeMethod<void>('cancelExport');
    } on MissingPluginException {
      // No-op.
    }
  }
}
