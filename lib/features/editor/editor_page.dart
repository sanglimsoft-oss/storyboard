import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import '../export/export_page.dart';
import '../playback/playback_page.dart';
import '../sheet/sheet_page.dart';
import 'canvas_view.dart';
import 'editor_controller.dart';
import 'frame_strip.dart';
import 'tool_panel.dart';

class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, required this.session});

  final BoardSession session;

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () =>
          ref.read(editorProvider(widget.session).notifier).flush(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final provider = editorProvider(session);
    // Keeps the editor alive while this page is in the tree.
    ref.watch(provider.select((s) => s.saveFailed));
    ref.listen(provider.select((s) => s.saveFailed), (_, failed) {
      if (!failed) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Could not save. Check the free space on this device.',
              '저장하지 못했습니다. 기기의 남은 공간을 확인하세요.',
            ),
          ),
        ),
      );
    });
    final (frames, fps) = ref.watch(
      provider.select((s) => (s.board.frames.length, s.board.fps)),
    );
    final seconds = (frames / fps).toStringAsFixed(1);
    void play() => _push(PlaybackPage(session: session));
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ref.read(provider.notifier).flush();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(session.name, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: context.tr('Storyboard sheet', '스토리보드 한 장 보기'),
              icon: const Icon(Icons.grid_view),
              onPressed: () => _push(SheetPage(session: session)),
            ),
            IconButton(
              tooltip: context.tr('Export', '내보내기'),
              icon: const Icon(Icons.ios_share),
              onPressed: () => _push(ExportPage(session: session)),
            ),
          ],
        ),
        bottomNavigationBar: ActionDock(
          action: ActionDot(
            icon: Icons.play_arrow,
            tooltip: context.tr('Play', '재생'),
            onPressed: play,
          ),
          title: context.tr('Play', '재생'),
          caption: context.tr(
            'Frames: $frames · $seconds s',
            '프레임 $frames장 · $seconds초',
          ),
          onTap: play,
        ),
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >= 840 &&
                  constraints.maxWidth > constraints.maxHeight;
              return Column(
                children: [
                  FrameStrip(session: session),
                  Expanded(
                    child: Row(
                      children: [
                        ToolRail(session: session),
                        Expanded(
                          child: ColoredBox(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            child: ClipRect(
                              child: CanvasView(session: session),
                            ),
                          ),
                        ),
                        if (wide) SidePanel(session: session),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
