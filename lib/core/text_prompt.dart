import 'package:flutter/material.dart';

import 'l10n.dart';

/// Asks for a line or a few lines of text; returns null when cancelled.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  int maxLines = 1,
}) => showDialog<String>(
  context: context,
  builder: (_) => _Prompt(title: title, initial: initial, maxLines: maxLines),
);

class _Prompt extends StatefulWidget {
  const _Prompt({
    required this.title,
    required this.initial,
    required this.maxLines,
  });

  final String title;
  final String initial;
  final int maxLines;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      minLines: 1,
      maxLines: widget.maxLines,
      maxLength: widget.maxLines == 1 ? 60 : 300,
      onSubmitted: (value) => Navigator.of(context).pop(value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('Cancel', '취소')),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_text.text),
        child: Text(context.tr('OK', '확인')),
      ),
    ],
  );
}
