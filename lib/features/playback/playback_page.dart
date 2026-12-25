import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:storyboard_core/storyboard_core.dart';

import '../../core/l10n.dart';
import '../../render/background_cache.dart';
import '../../render/frame_painter.dart';
import '../editor/editor_controller.dart';

class PlaybackPage extends ConsumerStatefulWidget {
  const PlaybackPage({super.key, required this.session});

  final BoardSession session;

  @override
  ConsumerState<PlaybackPage> createState() => _PlaybackPageState();
}

class _PlaybackPageState extends ConsumerState<PlaybackPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _index = ValueNotifier(0);
  final _backgrounds = <String, ui.Image>{};
  PlaybackMode _mode = PlaybackMode.loop;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  // Pictures are decoded first so playback does not stall on them.
  Future<void> _prepare() async {
    // Leaves initState before anything calls setState.
    await null;
    if (!mounted) return;
    final session = widget.session;
    final cache = ref.read(backgroundCacheProvider);
    for (final frame in ref.read(editorProvider(session)).board.frames) {
      final name = frame.background;
      if (name == null || _backgrounds.containsKey(name)) continue;
      final path = session.store.imagePath(session.id, name);
      final image = path == null ? null : await cache.load(path);
      if (image != null) _backgrounds[name] = image;
    }
    if (mounted) _play();
  }

  void _tick(Duration elapsed) {
    final board = ref.read(editorProvider(widget.session)).board;
    _index.value = frameAt(
      elapsed,
      frameCount: board.frames.length,
      fps: board.fps,
      mode: _mode,
    );
  }

  void _play() {
    _ticker.stop();
    _ticker.start();
    setState(() => _playing = true);
  }

  void _toggle() {
    if (!_playing) return _play();
    _ticker.stop();
    setState(() => _playing = false);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _index.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = editorProvider(widget.session);
    final board = ref.watch(provider.select((s) => s.board));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Playback', '재생'))),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: _playing ? Icons.pause : Icons.play_arrow,
          tooltip: _playing
              ? context.tr('Pause', '일시정지')
              : context.tr('Play', '재생'),
          onPressed: _toggle,
        ),
        title: context.tr(
          'Frames: ${board.frames.length}',
          '프레임 ${board.frames.length}장',
        ),
        caption: context.tr(
          '${(board.frames.length / board.fps).toStringAsFixed(1)} s a round',
          '한 번에 ${(board.frames.length / board.fps).toStringAsFixed(1)}초',
        ),
        onTap: _toggle,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: board.width / board.height,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _PlaybackPainter(board, _backgrounds, _index),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 30,
                      divisions: 29,
                      value: board.fps.clamp(1, 30).toDouble(),
                      label: '${board.fps} fps',
                      onChanged: (v) {
                        ref.read(provider.notifier).setFps(v.round());
                        if (_playing) _play();
                      },
                    ),
                  ),
                  Text('${board.fps} fps'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SegmentedButton<PlaybackMode>(
                segments: [
                  ButtonSegment(
                    value: PlaybackMode.loop,
                    label: Text(context.tr('Loop', '반복')),
                  ),
                  ButtonSegment(
                    value: PlaybackMode.pingPong,
                    label: Text(context.tr('Back and forth', '왕복')),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (value) {
                  setState(() => _mode = value.first);
                  if (_playing) _play();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaybackPainter extends CustomPainter {
  _PlaybackPainter(this.board, this.backgrounds, this.index)
    : super(repaint: index);

  final Board board;
  final Map<String, ui.Image> backgrounds;
  final ValueNotifier<int> index;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = board.frames[index.value.clamp(0, board.frames.length - 1)];
    canvas.scale(size.width / board.width, size.height / board.height);
    paintFrame(
      canvas,
      Size(board.width.toDouble(), board.height.toDouble()),
      frame,
      background: backgrounds[frame.background],
    );
  }

  @override
  bool shouldRepaint(_PlaybackPainter old) => true;
}
