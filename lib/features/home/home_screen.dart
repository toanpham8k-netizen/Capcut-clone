import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/media_models.dart';
import '../editor/editor_screen.dart';
import '../editor/state/editor_controller.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _uuid = Uuid();
  List<ProjectDraft> _drafts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  Future<void> _loadDrafts() async {
    final repo = ref.read(draftRepositoryProvider);
    final list = await repo.listDrafts();
    if (!mounted) return;
    setState(() {
      _drafts = list;
      _loading = false;
    });
  }

  Future<void> _createProjectFromPicker() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.media,
      allowMultiple: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final bridge = ref.read(mediaEngineBridgeProvider);
    final materials = <String, MediaMaterial>{};
    final segments = <TimelineSegment>[];

    for (final file in picked.files) {
      final path = file.path;
      if (path == null) continue;
      final lower = path.toLowerCase();
      final isImage = lower.endsWith('.jpg') ||
          lower.endsWith('.jpeg') ||
          lower.endsWith('.png') ||
          lower.endsWith('.webp') ||
          lower.endsWith('.heic');
      final type = isImage ? MediaType.image : MediaType.video;
      final info = await bridge.probeMedia(path, type);

      final matId = _uuid.v4();
      materials[matId] = MediaMaterial(
        id: matId,
        path: path,
        type: type,
        durationMs: info.durationMs,
        width: info.width,
        height: info.height,
        displayName: file.name,
      );
      segments.add(
        TimelineSegment(
          id: _uuid.v4(),
          materialId: matId,
          sourceStartMs: 0,
          sourceEndMs: info.durationMs,
        ),
      );
    }

    if (segments.isEmpty) return;

    final now = DateTime.now();
    final draft = ProjectDraft(
      id: _uuid.v4(),
      name: 'Dự án ${now.day}/${now.month} ${now.hour}:${now.minute.toString().padLeft(2, '0')}',
      createdAt: now,
      updatedAt: now,
      materials: materials,
      mainTrack: segments,
    );

    await ref.read(draftRepositoryProvider).saveDraft(draft);
    await _openEditor(draft);
  }

  Future<void> _createDemoDraft() async {
    final now = DateTime.now();
    final m1 = _uuid.v4();
    final m2 = _uuid.v4();
    final draft = ProjectDraft(
      id: _uuid.v4(),
      name: 'Bản nháp mẫu (Demo)',
      createdAt: now,
      updatedAt: now,
      materials: {
        m1: MediaMaterial(
          id: m1,
          path: 'demo://clip_intro.mp4',
          type: MediaType.video,
          durationMs: 6000,
          displayName: 'Intro Clip (6s)',
        ),
        m2: MediaMaterial(
          id: m2,
          path: 'demo://photo_cover.jpg',
          type: MediaType.image,
          durationMs: 3000,
          displayName: 'Cover Photo (3s)',
        ),
      },
      mainTrack: [
        TimelineSegment(
          id: _uuid.v4(),
          materialId: m1,
          sourceStartMs: 0,
          sourceEndMs: 6000,
          transitionOut: TransitionType.crossDissolve,
        ),
        TimelineSegment(
          id: _uuid.v4(),
          materialId: m2,
          sourceStartMs: 0,
          sourceEndMs: 3000,
        ),
      ],
      textTrack: [
        TextOverlaySegment(
          id: _uuid.v4(),
          text: 'CapCut MVP Demo',
          timelineStartMs: 500,
          durationMs: 3500,
        ),
      ],
    );
    await ref.read(draftRepositoryProvider).saveDraft(draft);
    await _openEditor(draft);
  }

  Future<void> _openEditor(ProjectDraft draft) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(initialDraft: draft),
      ),
    );
    await _loadDrafts();
  }

  String _formatDuration(int ms) {
    final totalSec = (ms / 1000).floor();
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'CapCut MVP',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _createProjectFromPicker,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00E5FF), Color(0xFF7C4DFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_circle_outline, size: 36, color: Colors.black),
                    SizedBox(height: 8),
                    Text(
                      'Dự án mới',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    Text(
                      'Chọn nhiều Video & Ảnh từ máy',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _createDemoDraft,
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Mở bản nháp mẫu (Test Timeline & Undo/Redo)'),
            ),
            const SizedBox(height: 24),
            const Text(
              'Dự án gần đây',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _drafts.isEmpty
                      ? const Center(
                          child: Text(
                            'Chưa có dự án nào.\nBấm "Dự án mới" để bắt đầu chỉnh sửa.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white54),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _drafts.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final draft = _drafts[index];
                            return ListTile(
                              tileColor: const Color(0xFF18181F),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.white10,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.movie_outlined),
                              ),
                              title: Text(draft.name),
                              subtitle: Text(
                                '${draft.mainTrack.length} clip • ${_formatDuration(draft.totalDurationMs)} • ${draft.aspectRatio.label}',
                                style: const TextStyle(color: Colors.white60),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.white54),
                                onPressed: () async {
                                  await ref
                                      .read(draftRepositoryProvider)
                                      .deleteDraft(draft.id);
                                  await _loadDrafts();
                                },
                              ),
                              onTap: () => _openEditor(draft),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
