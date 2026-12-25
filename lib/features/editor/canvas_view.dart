import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storyboard_core/storyboard_core.dart';

import '../../render/background_cache.dart';
import '../../render/frame_painter.dart';
import 'editor_controller.dart';

/// The drawing surface. One pointer draws; a pencil wins over fingers.
class CanvasView extends ConsumerStatefulWidget {
  const CanvasView({super.key, required this.session});

  final BoardSession session;

  @override
  ConsumerState<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends ConsumerState<CanvasView> {
  final _points = <StrokePoint>[];
  final _liveCache = LiveStrokeCache();
  final _repaint = ValueNotifier(0);
  int? _pointer;
  Frame? _frame;
  bool _stylusSeen = false;

  @override
  void dispose() {
    _repaint.dispose();
    super.dispose();
  }

  StrokePoint _point(PointerEvent e, Rect paper, double scale) {
    var pressure = 1.0;
    if (e.kind == PointerDeviceKind.stylus && e.pressureMax > e.pressureMin) {
      final value =
          (e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin);
      pressure = (0.3 + value).clamp(0.3, 1.0);
    }
    return StrokePoint(
      (e.localPosition.dx - paper.left) / scale,
      (e.localPosition.dy - paper.top) / scale,
      pressure,
    );
  }

  void _end({required bool keep}) {
    if (_pointer == null) return;
    _pointer = null;
    final editor = ref.read(editorProvider(widget.session));
    if (keep && identical(editor.frame, _frame) && _points.isNotEmpty) {
      ref
          .read(editorProvider(widget.session).notifier)
          .addStroke(
            Stroke(
              // Simplifying looks at positions only and would flatten
              // the pressure of a pencil line.
              points: _points.every((p) => p.pressure == _points.first.pressure)
                  ? simplifyPoints(_points, 0.5)
                  : _points,
              width: editor.width,
              color: editor.color,
              eraser: editor.tool == Tool.eraser,
            ),
          );
    }
    _points.clear();
    _repaint.value++;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider(widget.session));
    final cache = ref.watch(backgroundCacheProvider);
    final board = Size(
      state.board.width.toDouble(),
      state.board.height.toDouble(),
    );
    final name = state.frame.background;
    final path = name == null
        ? null
        : widget.session.store.imagePath(widget.session.id, name);
    final onion = [
      if (state.onion)
        for (final layer in onionSkin(
          frameCount: state.board.frames.length,
          current: state.index,
          before: 2,
          after: 1,
          nearOpacity: 0.3,
        ))
          (state.board.frames[layer.frameIndex], layer),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = math.max(
          0.001,
          math.min(
            (constraints.maxWidth - 16) / board.width,
            (constraints.maxHeight - 16) / board.height,
          ),
        );
        final paper = Rect.fromCenter(
          center: constraints.biggest.center(Offset.zero),
          width: board.width * scale,
          height: board.height * scale,
        );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            final stylus =
                e.kind == PointerDeviceKind.stylus ||
                e.kind == PointerDeviceKind.invertedStylus;
            if (stylus && !_stylusSeen) {
              _stylusSeen = true;
              _end(keep: false);
            }
            if (_pointer != null || (_stylusSeen && !stylus)) return;
            if (!paper.contains(e.localPosition)) return;
            _pointer = e.pointer;
            // Read now: the last stroke may not have rebuilt this widget yet.
            _frame = ref.read(editorProvider(widget.session)).frame;
            _liveCache.reset();
            _points
              ..clear()
              ..add(_point(e, paper, scale));
            _repaint.value++;
          },
          onPointerMove: (e) {
            if (e.pointer != _pointer) return;
            _points.add(_point(e, paper, scale));
            _repaint.value++;
          },
          onPointerUp: (e) {
            if (e.pointer == _pointer) _end(keep: true);
          },
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _end(keep: false);
          },
          child: ListenableBuilder(
            listenable: cache,
            builder: (context, _) => RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _CanvasPainter(
                  state: state,
                  board: board,
                  paper: paper,
                  background: cache.peek(path),
                  onion: onion,
                  points: _points,
                  cache: _liveCache,
                  repaint: _repaint,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({
    required this.state,
    required this.board,
    required this.paper,
    required this.background,
    required this.onion,
    required this.points,
    required this.cache,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final EditorState state;
  final Size board;
  final Rect paper;
  final ui.Image? background;
  final List<(Frame, OnionLayer)> onion;
  final List<StrokePoint> points;
  final LiveStrokeCache cache;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(paper.left, paper.top);
    canvas.scale(paper.width / board.width);
    paintFrame(
      canvas,
      board,
      state.frame,
      background: background,
      onion: onion,
      live: (canvas) => drawStroke(
        canvas,
        points,
        state.width,
        state.color,
        state.tool == Tool.eraser,
        cache,
      ),
    );
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => true;
}
