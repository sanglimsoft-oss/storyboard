import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Decoded background pictures, shared by thumbnails, canvas and export.
class BackgroundCache extends ChangeNotifier {
  static const _maxSide = 1280;

  final _images = <String, ui.Image>{};
  final _loading = <String, Future<ui.Image?>>{};

  /// The picture if it is ready; otherwise starts loading it.
  ui.Image? peek(String? path) {
    if (path == null) return null;
    final image = _images[path];
    if (image == null) load(path);
    return image;
  }

  Future<ui.Image?> load(String path) => _loading[path] ??= _decode(path);

  Future<ui.Image?> _decode(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final scale = math.min(1.0, _maxSide / math.max(width, height));
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).round()),
            height: math.max(1, (height * scale).round()),
          );
        },
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      _images[path] = frame.image;
      notifyListeners();
      return frame.image;
    } on Exception {
      return null;
    }
  }
}

final backgroundCacheProvider = Provider<BackgroundCache>(
  (ref) => BackgroundCache(),
);
