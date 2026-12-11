import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/commands/edit_history.dart';
import '../../../core/models/media_models.dart';
import '../../../core/storage/draft_repository.dart';
import '../../../engine/media_engine_bridge.dart';

final draftRepositoryProvider = Provider<DraftRepository>((ref) {
  return DraftRepository();
});

final mediaEngineBridgeProvider = Provider<MediaEngineBridge>((ref) {
  return MediaEngineBridge();
});

class EditorState {
  const EditorState({
    required this.draft,
    this.playheadMs = 0,
    this.isPlaying = false,
    this.selectedSegmentId,
    this.textureId,
    this.pixelsPerSecond = 64.0,
    this.canUndo = false,
    this.canRedo = false,
    this.isExporting = false,
    this.exportProgress = 0.0,
    this.lastExportPath,
    this.errorMessage,
  });

  final ProjectDraft draft;
  final int playheadMs;
  final bool isPlaying;
  final String? selectedSegmentId;
  final int? textureId;
  final double pixelsPerSecond;
  final bool canUndo;
  final bool canRedo;
  final bool isExporting;
  final double exportProgress;
  final String? lastExportPath;
  final String? errorMessage;

  TimelineSegment? get selectedSegment {
    if (selectedSegmentId == null) return null;
    for (final seg in draft.mainTrack) {
      if (seg.id == selectedSegmentId) return seg;
    }
    return null;
  }

  EditorState copyWith({
    ProjectDraft? draft,
    int? playheadMs,
    bool? isPlaying,
    String? selectedSegmentId,
    bool clearSelection = false,
    int? textureId,
    double? pixelsPerSecond,
    bool? canUndo,
    bool? canRedo,
    bool? isExporting,
    double? exportProgress,
    String? lastExportPath,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EditorState(
      draft: draft ?? this.draft,
      playheadMs: playheadMs ?? this.playheadMs,
      isPlaying: isPlaying ?? this.isPlaying,
      selectedSegmentId:
          clearSelection ? null : (selectedSegmentId ?? this.selectedSegmentId),
      textureId: textureId ?? this.textureId,
      pixelsPerSecond: pixelsPerSecond ?? this.pixelsPerSecond,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isExporting: isExporting ?? this.isExporting,
      exportProgress: exportProgress ?? this.exportProgress,
      lastExportPath: lastExportPath ?? this.lastExportPath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class EditorController extends StateNotifier<EditorState> {
  EditorController({
    required ProjectDraft initialDraft,
    required this.bridge,
    required this.repository,
  })  : _history = EditHistoryManager(initialDraft),
        super(EditorState(draft: initialDraft)) {
    _initEngine();
  }

  final MediaEngineBridge bridge;
  final DraftRepository repository;
  final EditHistoryManager _history;
  StreamSubscription<MediaEngineEvent>? _eventSub;

  Future<void> _initEngine() async {
    _eventSub = bridge.events.listen(_handleNativeEvent);
    final textureId = await bridge.createPreviewTexture();
    if (!mounted) return;
    state = state.copyWith(textureId: textureId);
    await bridge.loadDraft(state.draft);
  }

  void _handleNativeEvent(MediaEngineEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case 'position':
        if (event.positionMs != null) {
          state = state.copyWith(
            playheadMs: event.positionMs!.clamp(0, state.draft.totalDurationMs),
          );
        }
        break;
      case 'state':
        if (event.isPlaying != null) {
          state = state.copyWith(isPlaying: event.isPlaying);
        }
        break;
      case 'export_progress':
        state = state.copyWith(
          isExporting: true,
          exportProgress: (event.exportProgress ?? 0.0).clamp(0.0, 1.0),
        );
        break;
      case 'export_done':
        state = state.copyWith(
          isExporting: false,
          exportProgress: 1.0,
          lastExportPath: event.outputPath,
        );
        break;
      case 'export_error':
        state = state.copyWith(
          isExporting: false,
          errorMessage: event.error ?? 'Export thất bại',
        );
        break;
    }
  }

  Future<void> _commitDraft(ProjectDraft next) async {
    _history.commit(next);
    final clampedPlayhead = state.playheadMs.clamp(0, next.totalDurationMs);
    state = state.copyWith(
      draft: next,
      playheadMs: clampedPlayhead,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
      clearError: true,
    );
    await bridge.loadDraft(next);
    await repository.saveDraft(next);
  }

  Future<void> togglePlay() async {
    if (state.isPlaying) {
      await bridge.pause();
      state = state.copyWith(isPlaying: false);
    } else {
      await bridge.play();
      state = state.copyWith(isPlaying: true);
    }
  }

  Future<void> seekTo(int positionMs) async {
    final clamped = positionMs.clamp(0, state.draft.totalDurationMs);
    state = state.copyWith(playheadMs: clamped);
    await bridge.seekTo(clamped);
  }

  void selectSegment(String? segmentId) {
    if (segmentId == null || segmentId == state.selectedSegmentId) {
      state = state.copyWith(clearSelection: true);
    } else {
      state = state.copyWith(selectedSegmentId: segmentId);
    }
  }

  void setZoom(double pixelsPerSecond) {
    state = state.copyWith(
      pixelsPerSecond: pixelsPerSecond.clamp(24.0, 200.0),
    );
  }

  Future<void> setAspectRatio(AspectRatioPreset ratio) async {
    await _commitDraft(state.draft.copyWith(aspectRatio: ratio));
  }

  Future<void> splitAtPlayhead() async {
    final updated = NleOperations.splitAtPlayhead(state.draft, state.playheadMs);
    if (updated != null) {
      await _commitDraft(updated);
    }
  }

  Future<void> setSelectedSpeed(double speed) async {
    final id = state.selectedSegmentId;
    if (id == null) return;
    await _commitDraft(NleOperations.setSegmentSpeed(state.draft, id, speed));
  }

  Future<void> setSelectedFilter(FilterPreset filter) async {
    final id = state.selectedSegmentId;
    if (id == null) return;
    await _commitDraft(NleOperations.setSegmentFilter(state.draft, id, filter));
  }

  Future<void> setSelectedTransition(TransitionType transition) async {
    final id = state.selectedSegmentId;
    if (id == null) return;
    await _commitDraft(
      NleOperations.setSegmentTransition(state.draft, id, transition),
    );
  }

  Future<void> deleteSelected() async {
    final id = state.selectedSegmentId;
    if (id == null) return;
    final updated = NleOperations.deleteSegment(state.draft, id);
    state = state.copyWith(clearSelection: true);
    await _commitDraft(updated);
  }

  Future<void> addTextAtPlayhead(String text) async {
    if (text.trim().isEmpty) return;
    final updated = NleOperations.addTextOverlay(
      state.draft,
      text: text.trim(),
      timelineStartMs: state.playheadMs,
    );
    await _commitDraft(updated);
  }

  Future<void> undo() async {
    final prev = _history.undo();
    if (prev == null) return;
    state = state.copyWith(
      draft: prev,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
      playheadMs: state.playheadMs.clamp(0, prev.totalDurationMs),
    );
    await bridge.loadDraft(prev);
  }

  Future<void> redo() async {
    final next = _history.redo();
    if (next == null) return;
    state = state.copyWith(
      draft: next,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
      playheadMs: state.playheadMs.clamp(0, next.totalDurationMs),
    );
    await bridge.loadDraft(next);
  }

  Future<void> startExport(ExportConfig config) async {
    final dir = await getApplicationDocumentsDirectory();
    final outPath =
        '${dir.path}/capcut_mvp_export_${DateTime.now().millisecondsSinceEpoch}.mp4';
    state = state.copyWith(
      isExporting: true,
      exportProgress: 0.0,
      clearError: true,
    );
    await bridge.startExport(
      draft: state.draft,
      config: config,
      outputPath: outPath,
    );
  }

  Future<void> cancelExport() async {
    await bridge.cancelExport();
    state = state.copyWith(isExporting: false, exportProgress: 0.0);
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    bridge.releasePreview();
    super.dispose();
  }
}

final editorControllerProvider = StateNotifierProvider.autoDispose
    .family<EditorController, EditorState, ProjectDraft>(
  (ref, initialDraft) => EditorController(
    initialDraft: initialDraft,
    bridge: ref.read(mediaEngineBridgeProvider),
    repository: ref.read(draftRepositoryProvider),
  ),
);
