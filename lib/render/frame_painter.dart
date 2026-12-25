import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:storyboard_core/storyboard_core.dart';

/// Draws one pen or eraser line in board units.
///
/// Eraser lines clear pixels, so call this inside a layer of its own.
void drawStroke(
  Canvas canvas,
  List<StrokePoint> points,
  double width,
  int color,
  bool eraser,
) {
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
  final segments = catmullRomToBezier(points);
  Path pathOf(CubicSegment s, [Path? into]) =>
      (into ?? (Path()..moveTo(s.start.x, s.start.y)))..cubicTo(
        s.control1.x,
        s.control1.y,
        s.control2.x,
        s.control2.y,
        s.end.x,
        s.end.y,
      );
  if (points.every((p) => p.pressure == points.first.pressure)) {
    Path? path;
    for (final s in segments) {
      path = pathOf(s, path);
    }
    paint.strokeWidth = width * points.first.pressure;
    canvas.drawPath(path!, paint);
  } else {
    for (final s in segments) {
      paint.strokeWidth = width * (s.start.pressure + s.end.pressure) / 2;
      canvas.drawPath(pathOf(s), paint);
    }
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
