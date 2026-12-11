import 'package:uuid/uuid.dart';
import '../models/media_models.dart';

/// Pure non-destructive NLE timeline operations.
class NleOperations {
  static const _uuid = Uuid();
  static const int minSegmentDurationMs = 200;

  /// Splits the segment on the Main Track containing [playheadMs] into two segments
  /// referencing the same underlying [MediaMaterial].
  static ProjectDraft? splitAtPlayhead(ProjectDraft draft, int playheadMs) {
    var cursor = 0;
    for (var i = 0; i < draft.mainTrack.length; i++) {
      final seg = draft.mainTrack[i];
      final segEnd = cursor + seg.effectiveDurationMs;
      if (playheadMs > cursor + minSegmentDurationMs &&
          playheadMs < segEnd - minSegmentDurationMs) {
        final offsetEffectiveMs = playheadMs - cursor;
        final offsetSourceMs = (offsetEffectiveMs * seg.speed).round();
        final splitSourceMs = seg.sourceStartMs + offsetSourceMs;

        final left = seg.copyWith(
          sourceEndMs: splitSourceMs,
          transitionOut: TransitionType.none,
        );
        final right = seg.copyWith(
          id: _uuid.v4(),
          sourceStartMs: splitSourceMs,
        );

        final updatedTrack = List<TimelineSegment>.from(draft.mainTrack)
          ..removeAt(i)
          ..insertAll(i, [left, right]);

        return draft.copyWith(mainTrack: updatedTrack);
      }
      cursor = segEnd;
    }
    return null;
  }

  /// Trims [segmentId] to new source bounds [newSourceStartMs]..[newSourceEndMs].
  static ProjectDraft trimSegment(
    ProjectDraft draft,
    String segmentId, {
    required int newSourceStartMs,
    required int newSourceEndMs,
  }) {
    final updatedTrack = draft.mainTrack.map((seg) {
      if (seg.id != segmentId) return seg;
      final material = draft.materials[seg.materialId];
      final maxEnd = material?.type == MediaType.image
          ? 60000
          : (material?.durationMs ?? newSourceEndMs);
      final clampedStart =
          newSourceStartMs.clamp(0, maxEnd - minSegmentDurationMs);
      final clampedEnd =
          newSourceEndMs.clamp(clampedStart + minSegmentDurationMs, maxEnd);
      return seg.copyWith(
        sourceStartMs: clampedStart,
        sourceEndMs: clampedEnd,
      );
    }).toList();

    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Updates playback speed of [segmentId] within 0.25x .. 4.0x.
  static ProjectDraft setSegmentSpeed(
    ProjectDraft draft,
    String segmentId,
    double speed,
  ) {
    final safeSpeed = speed.clamp(0.25, 4.0);
    final updatedTrack = draft.mainTrack
        .map((seg) => seg.id == segmentId ? seg.copyWith(speed: safeSpeed) : seg)
        .toList();
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Deletes a segment from the Main Track (magnetic timeline closes the gap).
  static ProjectDraft deleteSegment(ProjectDraft draft, String segmentId) {
    final updatedTrack =
        draft.mainTrack.where((seg) => seg.id != segmentId).toList();
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Reorders a segment on the Main Track from [oldIndex] to [newIndex].
  static ProjectDraft reorderSegment(
    ProjectDraft draft,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex < 0 ||
        oldIndex >= draft.mainTrack.length ||
        newIndex < 0 ||
        newIndex >= draft.mainTrack.length) {
      return draft;
    }
    final updatedTrack = List<TimelineSegment>.from(draft.mainTrack);
    final item = updatedTrack.removeAt(oldIndex);
    updatedTrack.insert(newIndex, item);
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Applies a color filter preset to [segmentId].
  static ProjectDraft setSegmentFilter(
    ProjectDraft draft,
    String segmentId,
    FilterPreset filter,
  ) {
    final updatedTrack = draft.mainTrack
        .map((seg) => seg.id == segmentId ? seg.copyWith(filter: filter) : seg)
        .toList();
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Updates brightness/contrast/saturation/exposure for [segmentId].
  static ProjectDraft setSegmentAdjustment(
    ProjectDraft draft,
    String segmentId,
    ColorAdjustment adjustment,
  ) {
    final updatedTrack = draft.mainTrack
        .map((seg) =>
            seg.id == segmentId ? seg.copyWith(adjustment: adjustment) : seg)
        .toList();
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Sets outgoing transition after [segmentId].
  static ProjectDraft setSegmentTransition(
    ProjectDraft draft,
    String segmentId,
    TransitionType transition,
  ) {
    final updatedTrack = draft.mainTrack
        .map((seg) => seg.id == segmentId
            ? seg.copyWith(transitionOut: transition)
            : seg)
        .toList();
    return draft.copyWith(mainTrack: updatedTrack);
  }

  /// Adds a text overlay at [timelineStartMs].
  static ProjectDraft addTextOverlay(
    ProjectDraft draft, {
    required String text,
    required int timelineStartMs,
    int durationMs = 3000,
    int colorValue = 0xFFFFFFFF,
  }) {
    final seg = TextOverlaySegment(
      id: _uuid.v4(),
      text: text,
      timelineStartMs: timelineStartMs,
      durationMs: durationMs,
      colorValue: colorValue,
    );
    return draft.copyWith(textTrack: [...draft.textTrack, seg]);
  }
}

/// Bounded Undo/Redo stack storing immutable [ProjectDraft] snapshots.
class EditHistoryManager {
  EditHistoryManager(ProjectDraft initial, {this.maxDepth = 50})
      : _current = initial;

  final int maxDepth;
  final List<ProjectDraft> _undoStack = [];
  final List<ProjectDraft> _redoStack = [];
  ProjectDraft _current;

  ProjectDraft get current => _current;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  ProjectDraft commit(ProjectDraft next) {
    _undoStack.add(_current);
    if (_undoStack.length > maxDepth) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _current = next;
    return _current;
  }

  ProjectDraft? undo() {
    if (!canUndo) return null;
    _redoStack.add(_current);
    _current = _undoStack.removeLast();
    return _current;
  }

  ProjectDraft? redo() {
    if (!canRedo) return null;
    _undoStack.add(_current);
    _current = _redoStack.removeLast();
    return _current;
  }
}
