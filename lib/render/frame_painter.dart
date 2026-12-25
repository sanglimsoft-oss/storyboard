import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:storyboard_core/storyboard_core.dart';

/// Keeps the finished part of the line being drawn, so a new point converts
/// only its end. A segment is finished once the point after it exists.
class LiveStrokeCache {
  Path _joined = Path();
  int _joinedCount = 0;
  final _segments = <Path>[];

  /// Forgets the line; call when another one starts.
  void reset() {
    _joined = Path();
    _joinedCount = 0;
    _segments.clear();
  }
}

/// Segment [i] of the curve through [points], from its neighbours only.
CubicSegment _segmentAt(List<StrokePoint> points, int i) {
  final from = i == 0 ? 0 : i - 1;
  final to = i + 3 < points.length ? i + 3 : points.length;
  return catmullRomToBezier(points.sublist(from, to))[i - from];
}

/// Draws one pen or eraser line in board units.
///
/// Eraser lines clear pixels, so call this inside a layer of its own.
void drawStroke(
  Canvas canvas,
  List<StrokePoint> points,
  double width,
  int color,
  bool eraser, [
  LiveStrokeCache? cache,
]) {
  if (points.isEmpty) return;
  final paint = Paint()
    ..color = eraser ? const Color(0xFF000000) : Color(color)
    ..blendMode = eraser ? BlendMode.clear : BlendMode.srcOver
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  if (points.length == 1) {
    canvas.drawCircle(
      Offset(points.first.x, points.first.y),
      width * points.first.pressure / 2,
      paint..style = PaintingStyle.fill,
    );
    return;
  }
  Path pathOf(CubicSegment s, [Path? into]) =>
      (into ?? (Path()..moveTo(s.start.x, s.start.y)))..cubicTo(
        s.control1.x,
        s.control1.y,
        s.control2.x,
        s.control2.y,
        s.end.x,
        s.end.y,
      );
  final count = points.length - 1;
  double widthOf(int i) =>
      width * (points[i].pressure + points[i + 1].pressure) / 2;
  if (points.every((p) => p.pressure == points.first.pressure)) {
    paint.strokeWidth = width * points.first.pressure;
    if (cache == null) {
      Path? path;
      for (final s in catmullRomToBezier(points)) {
        path = pathOf(s, path);
      }
      canvas.drawPath(path!, paint);
      return;
    }
    for (; cache._joinedCount < count - 1; cache._joinedCount++) {
      final s = _segmentAt(points, cache._joinedCount);
      if (cache._joinedCount == 0) {
        cache._joined = pathOf(s);
      } else {
        pathOf(s, cache._joined);
      }
    }
    final last = _segmentAt(points, count - 1);
    canvas.drawPath(
      pathOf(last, count == 1 ? null : Path.from(cache._joined)),
      paint,
    );
  } else if (cache == null) {
    for (final s in catmullRomToBezier(points)) {
      paint.strokeWidth = width * (s.start.pressure + s.end.pressure) / 2;
      canvas.drawPath(pathOf(s), paint);
    }
  } else {
    while (cache._segments.length < count - 1) {
      cache._segments.add(pathOf(_segmentAt(points, cache._segments.length)));
    }
    for (var i = 0; i < count - 1; i++) {
      paint.strokeWidth = widthOf(i);
      canvas.drawPath(cache._segments[i], paint);
    }
    paint.strokeWidth = widthOf(count - 1);
    canvas.drawPath(pathOf(_segmentAt(points, count - 1)), paint);
  }
}

final _inkCache = Expando<ui.Picture>();

ui.Picture _ink(Frame frame) => _inkCache[frame] ??= () {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final s in frame.strokes) {
    drawStroke(canvas, s.points, s.width, s.color, s.eraser);
  }
  return recorder.endRecording();
}();

/// Paints a whole frame in board units: paper, picture, onion skin and ink.
void paintFrame(
  Canvas canvas,
  Size board,
  Frame frame, {
  ui.Image? background,
  List<(Frame, OnionLayer)> onion = const [],
  void Function(Canvas)? live,
}) {
  final rect = Offset.zero & board;
  canvas.save();
  canvas.clipRect(rect);
  canvas.drawRect(rect, Paint()..color = Colors.white);
  if (background != null) {
    paintImage(
      canvas: canvas,
      rect: rect,
      image: background,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
  for (final (neighbor, layer) in onion) {
    // Earlier frames are tinted red and later ones blue.
    final tint = layer.offset < 0
        ? const Color(0xFFB3261E)
        : const Color(0xFF1D5FA8);
    canvas.saveLayer(
      rect,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, layer.opacity)
        ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn),
    );
    canvas.drawPicture(_ink(neighbor));
    canvas.restore();
  }
  canvas.saveLayer(rect, Paint());
  canvas.drawPicture(_ink(frame));
  live?.call(canvas);
  canvas.restore();
  canvas.restore();
}

/// Renders a frame to a bitmap [width] by [height] pixels.
Future<ui.Image> renderFrame(
  Size board,
  Frame frame,
  int width,
  int height, {
  ui.Image? background,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(width / board.width, height / board.height);
  paintFrame(canvas, board, frame, background: background);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
}
