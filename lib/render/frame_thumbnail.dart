import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storyboard_core/storyboard_core.dart';

import '../data/board_store.dart';
import 'background_cache.dart';
import 'frame_painter.dart';

/// A small, self-updating picture of one frame.
class FrameThumbnail extends ConsumerWidget {
  const FrameThumbnail({
    super.key,
    required this.boardId,
    required this.size,
    required this.frame,
  });

  final String boardId;
  final Size size;
  final Frame frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(backgroundCacheProvider);
    final store = ref.watch(boardStoreProvider).value;
    final name = frame.background;
    final path = name == null ? null : store?.imagePath(boardId, name);
    return AspectRatio(
      aspectRatio: size.width / size.height,
      child: ListenableBuilder(
        listenable: cache,
        builder: (context, _) => RepaintBoundary(
          child: CustomPaint(painter: _Painter(size, frame, cache.peek(path))),
        ),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.board, this.frame, this.background);

  final Size board;
  final Frame frame;
  final ui.Image? background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / board.width, size.height / board.height);
    paintFrame(canvas, board, frame, background: background);
  }

  @override
  bool shouldRepaint(_Painter old) =>
      !identical(old.frame, frame) || old.background != background;
}
