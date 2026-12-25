import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../render/frame_thumbnail.dart';
import 'editor_controller.dart';

/// Frames in order with add, duplicate, move and delete controls.
class FrameStrip extends ConsumerStatefulWidget {
  const FrameStrip({super.key, required this.session});

  final BoardSession session;

  @override
  ConsumerState<FrameStrip> createState() => _FrameStripState();
}

class _FrameStripState extends ConsumerState<FrameStrip> {
  static const _height = 60.0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal(int index, double extent) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final start = index * extent;
      final position = _scroll.position;
      if (start >= position.pixels &&
          start + extent <= position.pixels + position.viewportDimension) {
        return;
      }
      _scroll.jumpTo(
        (start - (position.viewportDimension - extent) / 2).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = editorProvider(widget.session);
    // Tool, colour and width changes leave the strip as it is.
    ref.watch(provider.select((s) => (s.board, s.index)));
    final state = ref.read(provider);
    final editor = ref.read(provider.notifier);
    final size = Size(
      state.board.width.toDouble(),
      state.board.height.toDouble(),
    );
    final extent = _height * size.width / size.height + 8;
    ref.listen(provider.select((s) => s.index), (_, index) {
      _reveal(index, extent);
    });
    final scheme = Theme.of(context).colorScheme;
    final count = state.board.frames.length;
    Widget action(IconData icon, String tip, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tip,
          icon: Icon(icon),
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
        );
    return Material(
      color: scheme.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${state.index + 1} / $count',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              action(
                Icons.chevron_left,
                context.tr('Move earlier', '앞으로 옮기기'),
                state.index > 0
                    ? () => editor.moveFrame(state.index, state.index - 1)
                    : null,
              ),
              action(
                Icons.chevron_right,
                context.tr('Move later', '뒤로 옮기기'),
                state.index < count - 1
                    ? () => editor.moveFrame(state.index, state.index + 1)
                    : null,
              ),
              action(
                Icons.add,
                context.tr('Add frame', '프레임 추가'),
                editor.addFrame,
              ),
              action(
                Icons.copy_outlined,
                context.tr('Duplicate frame', '프레임 복제'),
                editor.duplicateFrame,
              ),
              action(
                Icons.delete_outline,
                context.tr('Delete frame', '프레임 삭제'),
                count > 1 ? editor.deleteFrame : null,
              ),
            ],
          ),
          SizedBox(
            height: _height + 8,
            child: ReorderableListView.builder(
              scrollController: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemExtent: extent,
              itemCount: count,
              onReorderItem: editor.moveFrame,
              itemBuilder: (context, i) => Semantics(
                key: ValueKey('frame-$i'),
                button: true,
                selected: i == state.index,
                label: context.tr('Frame ${i + 1}', '프레임 ${i + 1}'),
                child: GestureDetector(
                  onTap: () => editor.select(i),
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                    decoration: BoxDecoration(
                      border: Border.all(
                        width: 2,
                        color: i == state.index
                            ? scheme.primary
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: FrameThumbnail(
                      boardId: widget.session.id,
                      size: size,
                      frame: state.board.frames[i],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
