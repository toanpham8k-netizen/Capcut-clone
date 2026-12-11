import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import 'state/editor_controller.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.initialDraft});

  final ProjectDraft initialDraft;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  final ScrollController _timelineScroll = ScrollController();

  @override
  void dispose() {
    _timelineScroll.dispose();
    super.dispose();
  }

  String _formatMs(int ms) {
    final totalSec = (ms / 1000).floor();
    final min = (totalSec ~/ 60).toString().padLeft(2, '0');
    final sec = (totalSec % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  void _showAddTextDialog(EditorController controller) {
    final textCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18181F),
        title: const Text('Thêm chữ (Text Overlay)'),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Nhập nội dung hiển thị trên video...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              controller.addTextAtPlayhead(textCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  void _showSpeedSheet(EditorController controller, TimelineSegment segment) {
    final presets = [0.5, 0.75, 1.0, 1.5, 2.0, 3.0];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF18181F),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tốc độ phát (${segment.speed.toStringAsFixed(2)}x)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: presets.map((spd) {
                final active = (segment.speed - spd).abs() < 0.01;
                return ChoiceChip(
                  label: Text('${spd}x'),
                  selected: active,
                  onSelected: (_) {
                    controller.setSelectedSpeed(spd);
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterSheet(EditorController controller, TimelineSegment segment) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF18181F),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bộ lọc màu (Filter Preset)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: FilterPreset.values.map((f) {
                return ChoiceChip(
                  label: Text(f.label),
                  selected: segment.filter == f,
                  onSelected: (_) {
                    controller.setSelectedFilter(f);
                    Navigator.pop(ctx);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showExportSheet(EditorController controller, EditorState state) {
    var selected = ExportConfig.fhd1080p30;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF18181F),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final sizeMb =
              selected.estimateSizeMb(state.draft.totalDurationMs).toStringAsFixed(1);
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Cấu hình Xuất Video (Export)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('720p • 30fps'),
                      selected: selected == ExportConfig.hd720p30,
                      onSelected: (_) =>
                          setModalState(() => selected = ExportConfig.hd720p30),
                    ),
                    ChoiceChip(
                      label: const Text('1080p • 30fps'),
                      selected: selected == ExportConfig.fhd1080p30,
                      onSelected: (_) =>
                          setModalState(() => selected = ExportConfig.fhd1080p30),
                    ),
                    ChoiceChip(
                      label: const Text('1080p • 60fps'),
                      selected: selected == ExportConfig.fhd1080p60,
                      onSelected: (_) =>
                          setModalState(() => selected = ExportConfig.fhd1080p60),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Dung lượng ước tính: ~$sizeMb MB',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    controller.startExport(selected);
                  },
                  icon: const Icon(Icons.download_done),
                  label: const Text('Xuất file MP4 (Hardware)'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = editorControllerProvider(widget.initialDraft);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    final activeTexts = state.draft.textTrack
        .where((t) =>
            state.playheadMs >= t.timelineStartMs &&
            state.playheadMs <= t.timelineEndMs)
        .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar (~7%)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  DropdownButton<AspectRatioPreset>(
                    value: state.draft.aspectRatio,
                    dropdownColor: const Color(0xFF18181F),
                    underline: const SizedBox.shrink(),
                    items: AspectRatioPreset.values
                        .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r.label),
                            ))
                        .toList(),
                    onChanged: (r) {
                      if (r != null) controller.setAspectRatio(r);
                    },
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: state.isExporting
                        ? null
                        : () => _showExportSheet(controller, state),
                    child: const Text('Xuất'),
                  ),
                ],
              ),
            ),

            if (state.isExporting)
              LinearProgressIndicator(value: state.exportProgress),

            // 2. Preview Viewport (~42%)
            Expanded(
              flex: 42,
              child: Center(
                child: AspectRatio(
                  aspectRatio: state.draft.aspectRatio.ratio,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (state.textureId != null)
                          Texture(textureId: state.textureId!)
                        else
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.movie_creation_outlined,
                                    size: 40, color: Colors.white38),
                                const SizedBox(height: 8),
                                Text(
                                  'Preview Canvas (${state.draft.aspectRatio.label})',
                                  style: const TextStyle(color: Colors.white54),
                                ),
                              ],
                            ),
                          ),
                        ...activeTexts.map(
                          (t) => Align(
                            alignment: Alignment(
                              (t.posX * 2) - 1,
                              (t.posY * 2) - 1,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                t.text,
                                style: TextStyle(
                                  color: Color(t.colorValue),
                                  fontSize: t.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. Playback Controls Bar (~6%)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Text(
                    '${_formatMs(state.playheadMs)} / ${_formatMs(state.draft.totalDurationMs)}',
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      state.isPlaying ? Icons.pause_circle : Icons.play_circle,
                      size: 32,
                      color: const Color(0xFF00E5FF),
                    ),
                    onPressed: controller.togglePlay,
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.undo, size: 20),
                    onPressed: state.canUndo ? controller.undo : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.redo, size: 20),
                    onPressed: state.canRedo ? controller.redo : null,
                  ),
                ],
              ),
            ),

            // 4. Multi-track Timeline (~33%)
            Expanded(
              flex: 33,
              child: Container(
                color: const Color(0xFF14141A),
                child: Stack(
                  children: [
                    NotificationListener<ScrollNotification>(
                      onNotification: (notif) {
                        if (notif is ScrollUpdateNotification &&
                            !state.isPlaying) {
                          final ms = (_timelineScroll.offset /
                                  state.pixelsPerSecond *
                                  1000)
                              .round();
                          controller.seekTo(ms);
                        }
                        return false;
                      },
                      child: SingleChildScrollView(
                        controller: _timelineScroll,
                        scrollDirection: Axis.horizontal,
                        child: Builder(
                          builder: (context) {
                            final halfWidth =
                                MediaQuery.of(context).size.width / 2;
                            return Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: halfWidth,
                                vertical: 16,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Main Video/Image Track
                                  Row(
                                    children: state.draft.mainTrack.map((seg) {
                                      final mat =
                                          state.draft.materials[seg.materialId];
                                      final width = (seg.effectiveDurationMs /
                                              1000.0 *
                                              state.pixelsPerSecond)
                                          .clamp(48.0, 2000.0);
                                      final selected =
                                          state.selectedSegmentId == seg.id;
                                      return GestureDetector(
                                        onTap: () =>
                                            controller.selectSegment(seg.id),
                                        child: Container(
                                          width: width,
                                          height: 54,
                                          margin: const EdgeInsets.only(right: 2),
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: mat?.type == MediaType.image
                                                ? const Color(0xFF2B2340)
                                                : const Color(0xFF1E3240),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: selected
                                                  ? const Color(0xFF00E5FF)
                                                  : Colors.white24,
                                              width: selected ? 2 : 1,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                mat?.displayName ?? 'Clip',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 11),
                                              ),
                                              Text(
                                                '${(seg.effectiveDurationMs / 1000).toStringAsFixed(1)}s • ${seg.speed}x',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.white60,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 10),
                                  // Text Overlay Track preview
                                  if (state.draft.textTrack.isNotEmpty)
                                    Row(
                                      children: state.draft.textTrack.map((t) {
                                        final w = (t.durationMs /
                                                1000.0 *
                                                state.pixelsPerSecond)
                                            .clamp(44.0, 600.0);
                                        return Container(
                                          width: w,
                                          height: 26,
                                          margin:
                                              const EdgeInsets.only(right: 6),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8),
                                          alignment: Alignment.centerLeft,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF5A3E1B),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'T: ${t.text}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                const TextStyle(fontSize: 11),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    // Fixed Center Playhead
                    const Align(
                      alignment: Alignment.center,
                      child: VerticalDivider(
                        color: Colors.white,
                        thickness: 2,
                        width: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Contextual Bottom Toolbar (~12%)
            Container(
              height: 68,
              color: const Color(0xFF18181F),
              child: state.selectedSegment != null
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ToolbarButton(
                          icon: Icons.content_cut,
                          label: 'Tách',
                          onTap: controller.splitAtPlayhead,
                        ),
                        _ToolbarButton(
                          icon: Icons.speed,
                          label: 'Tốc độ',
                          onTap: () => _showSpeedSheet(
                              controller, state.selectedSegment!),
                        ),
                        _ToolbarButton(
                          icon: Icons.auto_awesome,
                          label: 'Bộ lọc',
                          onTap: () => _showFilterSheet(
                              controller, state.selectedSegment!),
                        ),
                        _ToolbarButton(
                          icon: Icons.delete_outline,
                          label: 'Xóa',
                          onTap: controller.deleteSelected,
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ToolbarButton(
                          icon: Icons.content_cut,
                          label: 'Tách',
                          onTap: controller.splitAtPlayhead,
                        ),
                        _ToolbarButton(
                          icon: Icons.text_fields,
                          label: 'Văn bản',
                          onTap: () => _showAddTextDialog(controller),
                        ),
                        _ToolbarButton(
                          icon: Icons.zoom_in,
                          label: 'Phóng to',
                          onTap: () =>
                              controller.setZoom(state.pixelsPerSecond + 20),
                        ),
                        _ToolbarButton(
                          icon: Icons.zoom_out,
                          label: 'Thu nhỏ',
                          onTap: () =>
                              controller.setZoom(state.pixelsPerSecond - 20),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
