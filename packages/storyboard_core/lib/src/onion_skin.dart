import 'dart:math' as math;

/// A neighboring frame to draw faintly behind or over the current one.
final class OnionLayer {
  /// Creates a layer.
  const OnionLayer({
    required this.frameIndex,
    required this.offset,
    required this.opacity,
  });

  /// Index of the frame to draw.
  final int frameIndex;

  /// Distance from the current frame; negative means earlier.
  final int offset;

  /// Opacity from 0 to 1.
  final double opacity;
}

/// Lists up to [before] earlier and [after] later frames around [current].
///
/// The direct neighbors get [nearOpacity] and each further step is multiplied
/// by [falloff]. Layers are ordered farthest first, so drawing them in order
/// leaves the closest frames on top.
List<OnionLayer> onionSkin({
  required int frameCount,
  required int current,
  int before = 1,
  int after = 1,
  double nearOpacity = 0.4,
  double falloff = 0.5,
}) {
  if (current < 0 || current >= frameCount) {
    throw RangeError.range(current, 0, frameCount - 1, 'current');
  }
  if (before < 0) throw ArgumentError.value(before, 'before');
  if (after < 0) throw ArgumentError.value(after, 'after');
  if (!(nearOpacity >= 0 && nearOpacity <= 1)) {
    throw ArgumentError.value(nearOpacity, 'nearOpacity');
  }
  if (!(falloff >= 0 && falloff <= 1)) {
    throw ArgumentError.value(falloff, 'falloff');
  }
  final earlier = math.min(before, current);
  final later = math.min(after, frameCount - 1 - current);
  OnionLayer layer(int offset) => OnionLayer(
        frameIndex: current + offset,
        offset: offset,
        opacity: nearOpacity * math.pow(falloff, offset.abs() - 1),
      );
  return [
    for (var d = math.max(earlier, later); d >= 1; d--) ...[
      if (d <= earlier) layer(-d),
      if (d <= later) layer(d),
    ],
  ];
}
