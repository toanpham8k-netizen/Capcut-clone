import 'package:capcut_mvp/core/commands/edit_history.dart';
import 'package:capcut_mvp/core/models/media_models.dart';
import 'package:flutter_test/flutter_test.dart';

ProjectDraft _sampleDraft() {
  final now = DateTime.utc(2026, 12, 11);
  return ProjectDraft(
    id: 'draft-1',
    name: 'Test Draft',
    createdAt: now,
    updatedAt: now,
    materials: const {
      'mat-1': MediaMaterial(
        id: 'mat-1',
        path: '/storage/clip1.mp4',
        type: MediaType.video,
        durationMs: 10000,
        displayName: 'clip1.mp4',
      ),
    },
    mainTrack: const [
      TimelineSegment(
        id: 'seg-1',
        materialId: 'mat-1',
        sourceStartMs: 0,
        sourceEndMs: 10000,
      ),
    ],
  );
}

void main() {
  group('NLE Draft Model & Operations', () {
    test('JSON round-trip preserves draft structure', () {
      final draft = _sampleDraft();
      final decoded = ProjectDraft.fromJsonString(draft.toJsonString());

      expect(decoded.id, draft.id);
      expect(decoded.mainTrack.length, 1);
      expect(decoded.totalDurationMs, 10000);
      expect(decoded.materials['mat-1']?.path, '/storage/clip1.mp4');
    });

    test('splitAtPlayhead divides segment without duplicating material', () {
      final draft = _sampleDraft();
      final split = NleOperations.splitAtPlayhead(draft, 4000);

      expect(split, isNotNull);
      expect(split!.mainTrack.length, 2);
      expect(split.mainTrack[0].materialId, 'mat-1');
      expect(split.mainTrack[1].materialId, 'mat-1');
      expect(split.mainTrack[0].effectiveDurationMs, 4000);
      expect(split.mainTrack[1].effectiveDurationMs, 6000);
      expect(split.totalDurationMs, 10000);
    });

    test('setSegmentSpeed 2.0x halves effective duration', () {
      final draft = _sampleDraft();
      final faster = NleOperations.setSegmentSpeed(draft, 'seg-1', 2.0);

      expect(faster.mainTrack.first.speed, 2.0);
      expect(faster.totalDurationMs, 5000);
    });

    test('EditHistoryManager supports undo and redo', () {
      final draft = _sampleDraft();
      final history = EditHistoryManager(draft);

      expect(history.canUndo, isFalse);
      final faster = NleOperations.setSegmentSpeed(draft, 'seg-1', 2.0);
      history.commit(faster);
      expect(history.canUndo, isTrue);
      expect(history.current.totalDurationMs, 5000);

      final undone = history.undo();
      expect(undone?.totalDurationMs, 10000);
      expect(history.canRedo, isTrue);

      final redone = history.redo();
      expect(redone?.totalDurationMs, 5000);
    });
  });
}
