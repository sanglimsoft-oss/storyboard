import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../render/frame_thumbnail.dart';
import '../editor/editor_controller.dart';
import '../editor/tool_panel.dart';
import '../export/export_page.dart';

/// All frames in a grid with their notes.
class SheetPage extends ConsumerWidget {
  const SheetPage({super.key, required this.session});

  final BoardSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(editorProvider(session).select((s) => s.board));
    final size = Size(board.width.toDouble(), board.height.toDouble());
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Storyboard', '스토리보드')),
        actions: [
          IconButton(
            tooltip: context.tr('Export sheet', '시트 내보내기'),
            icon: const Icon(Icons.ios_share),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ExportPage(session: session, format: ExportFormat.sheet),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = (constraints.maxWidth / 280).floor().clamp(2, 5);
            final width = (constraints.maxWidth - 12 * (columns + 1)) / columns;
            final memo = MediaQuery.textScalerOf(context).scale(18) * 3 + 24;
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: width * size.height / size.width + memo,
              ),
              itemCount: board.frames.length,
              itemBuilder: (context, i) {
                final note = board.frames[i].note;
                return InkWell(
                  onTap: () => editNote(context, ref, session, i),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: FrameThumbnail(
                          boardId: session.id,
                          size: size,
                          frame: board.frames[i],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          '${i + 1}. ${note.isEmpty ? context.tr('Add a note', '메모 추가') : note}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
