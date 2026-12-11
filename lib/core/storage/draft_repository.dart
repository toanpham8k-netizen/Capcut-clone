import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/media_models.dart';

/// Persists non-destructive [ProjectDraft] JSON documents locally.
class DraftRepository {
  Future<Directory> _draftsDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/capcut_mvp_drafts');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<ProjectDraft>> listDrafts() async {
    final dir = await _draftsDir();
    final drafts = <ProjectDraft>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          final content = await entity.readAsString();
          drafts.add(ProjectDraft.fromJsonString(content));
        } catch (_) {
          // Skip corrupted draft files gracefully.
        }
      }
    }
    drafts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return drafts;
  }

  Future<void> saveDraft(ProjectDraft draft) async {
    final dir = await _draftsDir();
    final file = File('${dir.path}/${draft.id}.json');
    await file.writeAsString(draft.toJsonString());
  }

  Future<void> deleteDraft(String draftId) async {
    final dir = await _draftsDir();
    final file = File('${dir.path}/$draftId.json');
    if (await file.exists()) {
      await file.delete();
    }
  }
}
