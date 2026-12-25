import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:storyboard_core/storyboard_core.dart';

import '../../render/background_cache.dart';
import '../../render/frame_painter.dart';
import '../editor/editor_controller.dart';
import 'gif_worker.dart';

/// Pixel size of a GIF whose long side is at most [longSide].
(int, int) gifSize(Board board, int longSide) {
  final scale = math.min(1.0, longSide / math.max(board.width, board.height));
  return ((board.width * scale).round(), (board.height * scale).round());
}

/// Frame delays in hundredths of a second that add up to the exact speed.
List<int> gifDelays(int count, int fps) => [
  for (var i = 0; i < count; i++)
    ((i + 1) * 100 / fps).round() - (i * 100 / fps).round(),
];

class Exporter {
  Exporter(this.cache);

  final BackgroundCache cache;

  Future<ui.Image?> _background(BoardSession session, Frame frame) async {
    final name = frame.background;
    if (name == null) return null;
    final path = session.store.imagePath(session.id, name);
    final image = path == null ? null : await cache.load(path);
    // An export without the photo would be wrong, so it fails instead.
    if (image == null) throw Exception('missing background $name');
    return image;
  }

  Future<File> _file(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    return File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
  }

  Future<List<String>> gif(
    BoardSession session,
    Board board, {
    required int longSide,
    required bool pingPong,
    required void Function(double) onProgress,
  }) async {
    final count = board.frames.length;
    final order = [
      for (var i = 0; i < count; i++) i,
      if (pingPong)
        for (var i = count - 2; i > 0; i--) i,
    ];
    final (width, height) = gifSize(board, longSide);
    final size = Size(board.width.toDouble(), board.height.toDouble());
    final delays = gifDelays(order.length, board.fps);
    final worker = await GifWorker.start();
    try {
      for (var i = 0; i < order.length; i++) {
        final frame = board.frames[order[i]];
        final image = await renderFrame(
          size,
          frame,
          width,
          height,
          background: await _background(session, frame),
        );
        final data = await image.toByteData();
        image.dispose();
        await worker.add(data!.buffer.asUint8List(), width, height, delays[i]);
        onProgress((i + 1) / (order.length + 1));
      }
      final file = await _file('flipbook.gif', await worker.finish());
      return [file.path];
    } finally {
      worker.close();
    }
  }

  /// One PNG per page of a portrait sheet with pictures and notes.
  Future<List<String>> sheet(
    BoardSession session,
    Board board, {
    required int columns,
    required void Function(double) onProgress,
  }) async {
    const paper = Size(1240, 1754);
    final size = Size(board.width.toDouble(), board.height.toDouble());
    final rows = columns == 2
        ? (board.width >= board.height ? 3 : 2)
        : (board.width >= board.height ? 5 : 3);
    final pages = layoutSheets(
      frameCount: board.frames.length,
      paperWidth: paper.width,
      paperHeight: paper.height,
      frameAspect: size.width / size.height,
      margin: 60,
      gap: 32,
      memoHeight: 90,
      columns: columns,
      rows: rows,
    );
    final paths = <String>[];
    for (var page = 0; page < pages.length; page++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & paper, Paint()..color = Colors.white);
      for (final cell in pages[page]) {
        final frame = board.frames[cell.frameIndex];
        final box = cell.picture;
        canvas.save();
        canvas.translate(box.x, box.y);
        canvas.scale(box.width / size.width);
        paintFrame(
          canvas,
          size,
          frame,
          background: await _background(session, frame),
        );
        canvas.restore();
        canvas.drawRect(
          Rect.fromLTWH(box.x, box.y, box.width, box.height),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.black54,
        );
        final text = TextPainter(
          text: TextSpan(
            text: '${cell.frameIndex + 1}. ${frame.note}',
            style: const TextStyle(color: Colors.black, fontSize: 22),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 3,
          ellipsis: '…',
        )..layout(maxWidth: cell.memo.width);
        text.paint(canvas, Offset(cell.memo.x, cell.memo.y + 8));
        text.dispose();
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        paper.width.toInt(),
        paper.height.toInt(),
      );
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = await _file(
        'storyboard_${page + 1}.png',
        data!.buffer.asUint8List(),
      );
      paths.add(file.path);
      onProgress((page + 1) / pages.length);
    }
    return paths;
  }
}

final exporterProvider = Provider<Exporter>(
  (ref) => Exporter(ref.watch(backgroundCacheProvider)),
);
