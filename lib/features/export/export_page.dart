import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../editor/editor_controller.dart';
import 'exporter.dart';

enum ExportFormat { gif, sheet }

class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({
    super.key,
    required this.session,
    this.format = ExportFormat.gif,
  });

  final BoardSession session;
  final ExportFormat format;

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  late ExportFormat _format = widget.format;
  int _longSide = 720;
  bool _pingPong = false;
  int _columns = 2;
  double? _progress;

  Future<void> _export(BuildContext buttonContext) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Export failed.', '내보내지 못했습니다.');
    final box = buttonContext.findRenderObject()! as RenderBox;
    // iPad anchors the share sheet to this rectangle.
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final exporter = ref.read(exporterProvider);
    final board = ref.read(editorProvider(widget.session)).board;
    void report(double value) {
      if (mounted) setState(() => _progress = value);
    }

    report(0);
    try {
      final paths = _format == ExportFormat.gif
          ? await exporter.gif(
              widget.session,
              board,
              longSide: _longSide,
              pingPong: _pingPong,
              onProgress: report,
            )
          : await exporter.sheet(
              widget.session,
              board,
              columns: _columns,
              onProgress: report,
            );
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final path in paths) XFile(path)],
          sharePositionOrigin: origin,
        ),
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the editor alive and follows the board.
    final board = ref.watch(
      editorProvider(widget.session).select((s) => s.board),
    );
    final busy = _progress != null;
    final (width, height) = gifSize(board, _longSide);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Export', '내보내기'))),
      bottomNavigationBar: ActionDock(
        // The share sheet points at this button on a tablet.
        action: Builder(
          builder: (context) => ActionDot(
            icon: Icons.ios_share,
            tooltip: context.tr('Export and share', '만들어서 공유'),
            onPressed: busy ? null : () => _export(context),
          ),
        ),
        title: context.tr('Export and share', '만들어서 공유'),
        caption: _format == ExportFormat.gif
            ? 'GIF'
            : context.tr('Sheet PNG', '시트 PNG'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<ExportFormat>(
              segments: [
                const ButtonSegment(
                  value: ExportFormat.gif,
                  label: Text('GIF'),
                ),
                ButtonSegment(
                  value: ExportFormat.sheet,
                  label: Text(context.tr('Sheet PNG', '시트 PNG')),
                ),
              ],
              selected: {_format},
              onSelectionChanged: busy
                  ? null
                  : (v) => setState(() => _format = v.first),
            ),
            const SizedBox(height: 24),
            if (_format == ExportFormat.gif) ...[
              Text(context.tr('Size', '크기')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (side, label) in [
                    (480, context.tr('Small', '작게')),
                    (720, context.tr('Medium', '보통')),
                    (1080, context.tr('Large', '크게')),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: side == _longSide,
                      onSelected: busy
                          ? null
                          : (_) => setState(() => _longSide = side),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('$width × $height · ${board.fps} fps'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Back and forth', '왕복 재생')),
                value: _pingPong,
                onChanged: busy ? null : (v) => setState(() => _pingPong = v),
              ),
            ] else ...[
              Text(context.tr('Columns', '열 수')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final columns in [2, 3])
                    ChoiceChip(
                      label: Text('$columns'),
                      selected: columns == _columns,
                      onSelected: busy
                          ? null
                          : (_) => setState(() => _columns = columns),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            if (busy) ...[
              LinearProgressIndicator(value: _progress),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}
