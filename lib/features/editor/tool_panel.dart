import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n.dart';
import '../../core/text_prompt.dart';
import 'editor_controller.dart';

const palette = <int>[
  0xFF1B1B1F, 0xFF5F6368, 0xFFB0B3B8, 0xFFFFFFFF, //
  0xFFB3261E, 0xFFD96C2C, 0xFFE0A81E, 0xFF5B7F3A,
  0xFF2E7D6B, 0xFF1D5FA8, 0xFF3F3D99, 0xFF7B4B94,
  0xFFB4527A, 0xFF7A5237, 0xFFF1C7A5, 0xFF8FB8DE,
];

/// Returns the path of a picture chosen with the system picker.
final photoPickerProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
    );
    return file?.path;
  },
);

class ColorPalette extends StatelessWidget {
  const ColorPalette({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, color) in palette.indexed)
          Semantics(
            button: true,
            selected: color == selected,
            label: context.tr('Color ${i + 1}', '색 ${i + 1}'),
            child: InkResponse(
              key: ValueKey('color-$i'),
              onTap: () => onSelected(color),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(color),
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: color == selected ? 4 : 1,
                    color: color == selected ? scheme.primary : scheme.outline,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class WidthSlider extends ConsumerWidget {
  const WidthSlider({super.key, required this.session});

  final BoardSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorProvider(session));
    final eraser = state.tool == Tool.eraser;
    final label = eraser
        ? context.tr('Eraser size', '지우개 굵기')
        : context.tr('Pen size', '펜 굵기');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label  ${state.width.round()}'),
        Slider(
          min: 2,
          max: 120,
          value: state.width,
          onChanged: ref.read(editorProvider(session).notifier).setWidth,
        ),
      ],
    );
  }
}

Future<void> _sheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SizedBox(width: double.infinity, child: builder(context)),
        ),
      ),
    );

Future<void> editNote(
  BuildContext context,
  WidgetRef ref,
  BoardSession session,
  int index,
) async {
  final provider = editorProvider(session);
  final editor = ref.read(provider.notifier);
  final note = await promptText(
    context,
    title: context.tr('Frame ${index + 1} note', '프레임 ${index + 1} 메모'),
    initial: ref.read(provider).board.frames[index].note,
    maxLines: 5,
  );
  if (note != null) editor.setNote(index, note.trim());
}

/// Imports a photo as the background of the current frame.
Future<void> pickBackground(
  BuildContext context,
  WidgetRef ref,
  BoardSession session,
) async {
  final provider = editorProvider(session);
  final editor = ref.read(provider.notifier);
  final index = ref.read(provider).index;
  final messenger = ScaffoldMessenger.of(context);
  final failed = context.tr('Could not add the photo.', '사진을 넣지 못했습니다.');
  try {
    final path = await ref.read(photoPickerProvider)();
    if (path == null) return;
    final name = await session.store.importImage(session.id, path);
    if (!context.mounted) return;
    editor.setBackground(index, name);
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

/// Tools that stay on screen at the left of the canvas.
class ToolRail extends ConsumerWidget {
  const ToolRail({super.key, required this.session});

  final BoardSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = editorProvider(session);
    final state = ref.watch(provider);
    final editor = ref.read(provider.notifier);
    Widget tool(
      IconData icon,
      String tip,
      VoidCallback? onPressed, {
      bool selected = false,
      Color? color,
    }) => IconButton(
      tooltip: tip,
      isSelected: selected,
      style: selected
          ? IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            )
          : null,
      icon: Icon(icon, color: color),
      onPressed: onPressed,
    );
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SizedBox(
        width: 56,
        child: SingleChildScrollView(
          child: Column(
            children: [
              tool(
                Icons.edit,
                context.tr('Pen', '펜'),
                () => editor.setTool(Tool.pen),
                selected: state.tool == Tool.pen,
              ),
              tool(
                Icons.auto_fix_normal,
                context.tr('Eraser', '지우개'),
                () => editor.setTool(Tool.eraser),
                selected: state.tool == Tool.eraser,
              ),
              tool(
                Icons.circle,
                context.tr('Color', '색'),
                () => _sheet(
                  context,
                  (context) => ColorPalette(
                    selected: state.color,
                    onSelected: (color) {
                      editor.setColor(color);
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                color: Color(state.color),
              ),
              tool(
                Icons.line_weight,
                context.tr('Size', '굵기'),
                () => _sheet(context, (_) => WidthSlider(session: session)),
              ),
              tool(
                Icons.undo,
                context.tr('Undo', '실행 취소'),
                state.canUndo ? editor.undo : null,
              ),
              tool(
                Icons.redo,
                context.tr('Redo', '다시 실행'),
                state.canRedo ? editor.redo : null,
              ),
              tool(
                Icons.layers_outlined,
                context.tr('Onion skin', '이전 프레임 비쳐 보기'),
                editor.toggleOnion,
                selected: state.onion,
              ),
              tool(
                Icons.add_photo_alternate_outlined,
                context.tr('Background photo', '배경 사진'),
                () => pickBackground(context, ref, session),
              ),
              if (state.frame.background != null)
                tool(
                  Icons.hide_image_outlined,
                  context.tr('Remove photo', '사진 빼기'),
                  () => editor.setBackground(state.index, null),
                ),
              tool(
                Icons.sticky_note_2_outlined,
                context.tr('Note', '메모'),
                () => editNote(context, ref, session, state.index),
                selected: state.frame.note.isNotEmpty,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Always-visible color, size and note panel for wide screens.
class SidePanel extends ConsumerWidget {
  const SidePanel({super.key, required this.session});

  final BoardSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = editorProvider(session);
    final state = ref.watch(provider);
    return SizedBox(
      width: 260,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ColorPalette(
            selected: state.color,
            onSelected: ref.read(provider.notifier).setColor,
          ),
          const SizedBox(height: 16),
          WidthSlider(session: session),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('Note', '메모')),
            subtitle: Text(
              state.frame.note.isEmpty
                  ? context.tr('Tap to write', '눌러서 적기')
                  : state.frame.note,
            ),
            onTap: () => editNote(context, ref, session, state.index),
          ),
        ],
      ),
    );
  }
}
