import 'dart:convert';

enum MediaType { video, image, audio }

enum AspectRatioPreset {
  r9x16('9:16', 9 / 16),
  r16x9('16:9', 16 / 9),
  r1x1('1:1', 1.0),
  r4x5('4:5', 4 / 5);

  const AspectRatioPreset(this.label, this.ratio);
  final String label;
  final double ratio;
}

enum TransitionType {
  none('Không'),
  crossDissolve('Mờ dần'),
  fadeToBlack('Tối dần'),
  slideLeft('Trượt trái'),
  zoomIn('Phóng to');

  const TransitionType(this.label);
  final String label;
}

enum FilterPreset {
  none('Gốc'),
  warm('Ấm áp'),
  cool('Lạnh'),
  vintage('Cổ điển'),
  bw('Đen trắng'),
  vivid('Rực rỡ'),
  cinematic('Điện ảnh'),
  fade('Phim mờ');

  const FilterPreset(this.label);
  final String label;
}

class ColorAdjustment {
  const ColorAdjustment({
    this.brightness = 0.0,
    this.contrast = 0.0,
    this.saturation = 0.0,
    this.exposure = 0.0,
    this.sharpen = 0.0,
  });

  final double brightness; // -1.0 .. 1.0
  final double contrast; // -1.0 .. 1.0
  final double saturation; // -1.0 .. 1.0
  final double exposure; // -1.0 .. 1.0
  final double sharpen; // 0.0 .. 1.0

  bool get isDefault =>
      brightness == 0.0 &&
      contrast == 0.0 &&
      saturation == 0.0 &&
      exposure == 0.0 &&
      sharpen == 0.0;

  ColorAdjustment copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? exposure,
    double? sharpen,
  }) {
    return ColorAdjustment(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      exposure: exposure ?? this.exposure,
      sharpen: sharpen ?? this.sharpen,
    );
  }

  Map<String, dynamic> toJson() => {
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'exposure': exposure,
        'sharpen': sharpen,
      };

  factory ColorAdjustment.fromJson(Map<String, dynamic> json) {
    return ColorAdjustment(
      brightness: (json['brightness'] as num?)?.toDouble() ?? 0.0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 0.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 0.0,
      exposure: (json['exposure'] as num?)?.toDouble() ?? 0.0,
      sharpen: (json['sharpen'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CropRect {
  const CropRect({
    this.left = 0.0,
    this.top = 0.0,
    this.right = 1.0,
    this.bottom = 1.0,
    this.rotationDegrees = 0,
    this.flipHorizontal = false,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final int rotationDegrees;
  final bool flipHorizontal;

  CropRect copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
    int? rotationDegrees,
    bool? flipHorizontal,
  }) {
    return CropRect(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
      rotationDegrees: rotationDegrees ?? this.rotationDegrees,
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
    );
  }

  Map<String, dynamic> toJson() => {
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
        'rotationDegrees': rotationDegrees,
        'flipHorizontal': flipHorizontal,
      };

  factory CropRect.fromJson(Map<String, dynamic> json) {
    return CropRect(
      left: (json['left'] as num?)?.toDouble() ?? 0.0,
      top: (json['top'] as num?)?.toDouble() ?? 0.0,
      right: (json['right'] as num?)?.toDouble() ?? 1.0,
      bottom: (json['bottom'] as num?)?.toDouble() ?? 1.0,
      rotationDegrees: (json['rotationDegrees'] as num?)?.toInt() ?? 0,
      flipHorizontal: json['flipHorizontal'] as bool? ?? false,
    );
  }
}

/// Immutable source media reference (mirrors CapCut's lvve::MutableMaterial).
/// Source files on disk are never mutated during editing.
class MediaMaterial {
  const MediaMaterial({
    required this.id,
    required this.path,
    required this.type,
    required this.durationMs,
    this.width = 1080,
    this.height = 1920,
    this.displayName = '',
  });

  final String id;
  final String path;
  final MediaType type;
  final int durationMs;
  final int width;
  final int height;
  final String displayName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'type': type.name,
        'durationMs': durationMs,
        'width': width,
        'height': height,
        'displayName': displayName,
      };

  factory MediaMaterial.fromJson(Map<String, dynamic> json) {
    return MediaMaterial(
      id: json['id'] as String,
      path: json['path'] as String,
      type: MediaType.values.byName(json['type'] as String),
      durationMs: (json['durationMs'] as num).toInt(),
      width: (json['width'] as num?)?.toInt() ?? 1080,
      height: (json['height'] as num?)?.toInt() ?? 1920,
      displayName: json['displayName'] as String? ?? '',
    );
  }
}

/// Non-destructive clip instance placed on the Main Track (mirrors lvve::SegmentVideo).
class TimelineSegment {
  const TimelineSegment({
    required this.id,
    required this.materialId,
    required this.sourceStartMs,
    required this.sourceEndMs,
    this.speed = 1.0,
    this.volume = 1.0,
    this.muted = false,
    this.filter = FilterPreset.none,
    this.adjustment = const ColorAdjustment(),
    this.crop = const CropRect(),
    this.transitionOut = TransitionType.none,
    this.transitionDurationMs = 500,
  });

  final String id;
  final String materialId;
  final int sourceStartMs;
  final int sourceEndMs;
  final double speed; // 0.25 .. 4.0
  final double volume; // 0.0 .. 2.0
  final bool muted;
  final FilterPreset filter;
  final ColorAdjustment adjustment;
  final CropRect crop;
  final TransitionType transitionOut;
  final int transitionDurationMs;

  int get sourceDurationMs => (sourceEndMs - sourceStartMs).clamp(0, 1 << 30);

  int get effectiveDurationMs {
    final safeSpeed = speed.clamp(0.25, 4.0);
    return (sourceDurationMs / safeSpeed).round().clamp(100, 1 << 30);
  }

  TimelineSegment copyWith({
    String? id,
    String? materialId,
    int? sourceStartMs,
    int? sourceEndMs,
    double? speed,
    double? volume,
    bool? muted,
    FilterPreset? filter,
    ColorAdjustment? adjustment,
    CropRect? crop,
    TransitionType? transitionOut,
    int? transitionDurationMs,
  }) {
    return TimelineSegment(
      id: id ?? this.id,
      materialId: materialId ?? this.materialId,
      sourceStartMs: sourceStartMs ?? this.sourceStartMs,
      sourceEndMs: sourceEndMs ?? this.sourceEndMs,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      filter: filter ?? this.filter,
      adjustment: adjustment ?? this.adjustment,
      crop: crop ?? this.crop,
      transitionOut: transitionOut ?? this.transitionOut,
      transitionDurationMs: transitionDurationMs ?? this.transitionDurationMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'materialId': materialId,
        'sourceStartMs': sourceStartMs,
        'sourceEndMs': sourceEndMs,
        'speed': speed,
        'volume': volume,
        'muted': muted,
        'filter': filter.name,
        'adjustment': adjustment.toJson(),
        'crop': crop.toJson(),
        'transitionOut': transitionOut.name,
        'transitionDurationMs': transitionDurationMs,
      };

  factory TimelineSegment.fromJson(Map<String, dynamic> json) {
    return TimelineSegment(
      id: json['id'] as String,
      materialId: json['materialId'] as String,
      sourceStartMs: (json['sourceStartMs'] as num).toInt(),
      sourceEndMs: (json['sourceEndMs'] as num).toInt(),
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      muted: json['muted'] as bool? ?? false,
      filter: FilterPreset.values.byName(json['filter'] as String? ?? 'none'),
      adjustment: json['adjustment'] != null
          ? ColorAdjustment.fromJson(json['adjustment'] as Map<String, dynamic>)
          : const ColorAdjustment(),
      crop: json['crop'] != null
          ? CropRect.fromJson(json['crop'] as Map<String, dynamic>)
          : const CropRect(),
      transitionOut: TransitionType.values
          .byName(json['transitionOut'] as String? ?? 'none'),
      transitionDurationMs:
          (json['transitionDurationMs'] as num?)?.toInt() ?? 500,
    );
  }
}

class AudioTrackSegment {
  const AudioTrackSegment({
    required this.id,
    required this.materialId,
    required this.timelineStartMs,
    required this.sourceStartMs,
    required this.sourceEndMs,
    this.volume = 1.0,
  });

  final String id;
  final String materialId;
  final int timelineStartMs;
  final int sourceStartMs;
  final int sourceEndMs;
  final double volume;

  int get durationMs => (sourceEndMs - sourceStartMs).clamp(0, 1 << 30);

  AudioTrackSegment copyWith({
    int? timelineStartMs,
    int? sourceStartMs,
    int? sourceEndMs,
    double? volume,
  }) {
    return AudioTrackSegment(
      id: id,
      materialId: materialId,
      timelineStartMs: timelineStartMs ?? this.timelineStartMs,
      sourceStartMs: sourceStartMs ?? this.sourceStartMs,
      sourceEndMs: sourceEndMs ?? this.sourceEndMs,
      volume: volume ?? this.volume,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'materialId': materialId,
        'timelineStartMs': timelineStartMs,
        'sourceStartMs': sourceStartMs,
        'sourceEndMs': sourceEndMs,
        'volume': volume,
      };

  factory AudioTrackSegment.fromJson(Map<String, dynamic> json) {
    return AudioTrackSegment(
      id: json['id'] as String,
      materialId: json['materialId'] as String,
      timelineStartMs: (json['timelineStartMs'] as num).toInt(),
      sourceStartMs: (json['sourceStartMs'] as num).toInt(),
      sourceEndMs: (json['sourceEndMs'] as num).toInt(),
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class TextOverlaySegment {
  const TextOverlaySegment({
    required this.id,
    required this.text,
    required this.timelineStartMs,
    required this.durationMs,
    this.posX = 0.5,
    this.posY = 0.5,
    this.scale = 1.0,
    this.rotationDeg = 0.0,
    this.colorValue = 0xFFFFFFFF,
    this.fontSize = 28.0,
  });

  final String id;
  final String text;
  final int timelineStartMs;
  final int durationMs;
  final double posX; // normalized 0.0 .. 1.0
  final double posY; // normalized 0.0 .. 1.0
  final double scale;
  final double rotationDeg;
  final int colorValue;
  final double fontSize;

  int get timelineEndMs => timelineStartMs + durationMs;

  TextOverlaySegment copyWith({
    String? text,
    int? timelineStartMs,
    int? durationMs,
    double? posX,
    double? posY,
    double? scale,
    double? rotationDeg,
    int? colorValue,
    double? fontSize,
  }) {
    return TextOverlaySegment(
      id: id,
      text: text ?? this.text,
      timelineStartMs: timelineStartMs ?? this.timelineStartMs,
      durationMs: durationMs ?? this.durationMs,
      posX: posX ?? this.posX,
      posY: posY ?? this.posY,
      scale: scale ?? this.scale,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      colorValue: colorValue ?? this.colorValue,
      fontSize: fontSize ?? this.fontSize,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'timelineStartMs': timelineStartMs,
        'durationMs': durationMs,
        'posX': posX,
        'posY': posY,
        'scale': scale,
        'rotationDeg': rotationDeg,
        'colorValue': colorValue,
        'fontSize': fontSize,
      };

  factory TextOverlaySegment.fromJson(Map<String, dynamic> json) {
    return TextOverlaySegment(
      id: json['id'] as String,
      text: json['text'] as String,
      timelineStartMs: (json['timelineStartMs'] as num).toInt(),
      durationMs: (json['durationMs'] as num).toInt(),
      posX: (json['posX'] as num?)?.toDouble() ?? 0.5,
      posY: (json['posY'] as num?)?.toDouble() ?? 0.5,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      rotationDeg: (json['rotationDeg'] as num?)?.toDouble() ?? 0.0,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 28.0,
    );
  }
}

class ExportConfig {
  const ExportConfig({
    required this.width,
    required this.height,
    required this.fps,
    required this.bitrateBps,
  });

  final int width;
  final int height;
  final int fps;
  final int bitrateBps;

  static const hd720p30 = ExportConfig(
    width: 720,
    height: 1280,
    fps: 30,
    bitrateBps: 5000000,
  );

  static const fhd1080p30 = ExportConfig(
    width: 1080,
    height: 1920,
    fps: 30,
    bitrateBps: 10000000,
  );

  static const fhd1080p60 = ExportConfig(
    width: 1080,
    height: 1920,
    fps: 60,
    bitrateBps: 16000000,
  );

  double estimateSizeMb(int durationMs) {
    final seconds = durationMs / 1000.0;
    return (bitrateBps * seconds) / (8.0 * 1024 * 1024);
  }

  Map<String, dynamic> toJson() => {
        'width': width,
        'height': height,
        'fps': fps,
        'bitrateBps': bitrateBps,
      };
}

/// Complete non-destructive project draft (mirrors CapCut's lvve::Draft).
class ProjectDraft {
  const ProjectDraft({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.aspectRatio = AspectRatioPreset.r9x16,
    this.materials = const {},
    this.mainTrack = const [],
    this.audioTrack = const [],
    this.textTrack = const [],
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final AspectRatioPreset aspectRatio;
  final Map<String, MediaMaterial> materials;
  final List<TimelineSegment> mainTrack;
  final List<AudioTrackSegment> audioTrack;
  final List<TextOverlaySegment> textTrack;

  int get totalDurationMs {
    var total = 0;
    for (final seg in mainTrack) {
      total += seg.effectiveDurationMs;
    }
    return total;
  }

  /// Returns the timeline start offset (in ms) of the segment at [index].
  int segmentStartMsAt(int index) {
    var cursor = 0;
    for (var i = 0; i < index && i < mainTrack.length; i++) {
      cursor += mainTrack[i].effectiveDurationMs;
    }
    return cursor;
  }

  ProjectDraft copyWith({
    String? name,
    DateTime? updatedAt,
    AspectRatioPreset? aspectRatio,
    Map<String, MediaMaterial>? materials,
    List<TimelineSegment>? mainTrack,
    List<AudioTrackSegment>? audioTrack,
    List<TextOverlaySegment>? textTrack,
  }) {
    return ProjectDraft(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      aspectRatio: aspectRatio ?? this.aspectRatio,
      materials: materials ?? this.materials,
      mainTrack: mainTrack ?? this.mainTrack,
      audioTrack: audioTrack ?? this.audioTrack,
      textTrack: textTrack ?? this.textTrack,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'aspectRatio': aspectRatio.name,
        'materials': materials.map((k, v) => MapEntry(k, v.toJson())),
        'mainTrack': mainTrack.map((e) => e.toJson()).toList(),
        'audioTrack': audioTrack.map((e) => e.toJson()).toList(),
        'textTrack': textTrack.map((e) => e.toJson()).toList(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory ProjectDraft.fromJson(Map<String, dynamic> json) {
    final rawMaterials = json['materials'] as Map<String, dynamic>? ?? {};
    return ProjectDraft(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      aspectRatio: AspectRatioPreset.values
          .byName(json['aspectRatio'] as String? ?? 'r9x16'),
      materials: rawMaterials.map(
        (k, v) => MapEntry(k, MediaMaterial.fromJson(v as Map<String, dynamic>)),
      ),
      mainTrack: (json['mainTrack'] as List<dynamic>? ?? [])
          .map((e) => TimelineSegment.fromJson(e as Map<String, dynamic>))
          .toList(),
      audioTrack: (json['audioTrack'] as List<dynamic>? ?? [])
          .map((e) => AudioTrackSegment.fromJson(e as Map<String, dynamic>))
          .toList(),
      textTrack: (json['textTrack'] as List<dynamic>? ?? [])
          .map((e) => TextOverlaySegment.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  factory ProjectDraft.fromJsonString(String raw) =>
      ProjectDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
