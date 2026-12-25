import 'package:flutter/material.dart';

import '../../core/l10n.dart';

typedef NewBoard = ({String name, int width, int height});

class NewBoardDialog extends StatefulWidget {
  const NewBoardDialog({super.key, required this.suggestedName});

  final String suggestedName;

  @override
  State<NewBoardDialog> createState() => _NewBoardDialogState();
}

class _NewBoardDialogState extends State<NewBoardDialog> {
  static const _sizes = [
    ('16:9', 1280, 720),
    ('4:3', 1024, 768),
    ('1:1', 1080, 1080),
    ('9:16', 720, 1280),
  ];

  late final _name = TextEditingController(text: widget.suggestedName);
  int _size = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.tr('New board', '새 보드')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          maxLength: 60,
          decoration: InputDecoration(labelText: context.tr('Name', '이름')),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final (i, (label, _, _)) in _sizes.indexed)
              ChoiceChip(
                label: Text(label),
                selected: i == _size,
                onSelected: (_) => setState(() => _size = i),
              ),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('Cancel', '취소')),
      ),
      FilledButton(
        onPressed: () {
          final name = _name.text.trim();
          final (_, width, height) = _sizes[_size];
          Navigator.of(context).pop<NewBoard>((
            name: name.isEmpty ? widget.suggestedName : name,
            width: width,
            height: height,
          ));
        },
        child: Text(context.tr('Create', '만들기')),
      ),
    ],
  );
}
