import 'dart:math' as math;

import 'model.dart';

/// A Bezier handle position.
typedef ControlPoint = ({double x, double y});

/// One cubic Bezier piece of a smoothed line.
final class CubicSegment {
  /// Creates a segment.
  const CubicSegment(this.start, this.control1, this.control2, this.end);

  /// First point, on the line.
  final StrokePoint start;

  /// Handle leaving [start].
  final ControlPoint control1;

  /// Handle arriving at [end].
  final ControlPoint control2;

  /// Last point, on the line.
  final StrokePoint end;

  /// Point at parameter [t] from 0 to 1; pressure is interpolated linearly.
  StrokePoint pointAt(double t) {
    if (!(t >= 0 && t <= 1)) throw ArgumentError.value(t, 't');
    final u = 1 - t;
    final a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
    return StrokePoint(
      a * start.x + b * control1.x + c * control2.x + d * end.x,
      a * start.y + b * control1.y + c * control2.y + d * end.y,
      (start.pressure + (end.pressure - start.pressure) * t).clamp(0.0, 1.0),
    );
  }
}

/// Turns [points] into a uniform Catmull-Rom curve made of Bezier pieces.
///
/// The curve passes through every point. Fewer than two points give no
/// segments.
List<CubicSegment> catmullRomToBezier(List<StrokePoint> points) {
  final last = points.length - 1;
  return [
    for (var i = 0; i < last; i++)
      () {
        final p0 = points[math.max(i - 1, 0)];
        final p1 = points[i];
        final p2 = points[i + 1];
        final p3 = points[math.min(i + 2, last)];
        return CubicSegment(
          p1,
          (x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
          (x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6),
          p2,
        );
      }(),
  ];
}

/// Drops points closer than [tolerance] to the simplified line.
///
/// Uses Ramer-Douglas-Peucker on positions; the two ends are always kept.
List<StrokePoint> simplifyPoints(List<StrokePoint> points, double tolerance) {
  if (!(tolerance >= 0 && tolerance.isFinite)) {
    throw ArgumentError.value(tolerance, 'tolerance');
  }
  if (points.length < 3) return List.of(points);
  final keep = List.filled(points.length, false);
  keep.first = keep.last = true;
  // An explicit stack: long strokes would overflow a recursive version.
  final spans = [(0, points.length - 1)];
  while (spans.isNotEmpty) {
    final (from, to) = spans.removeLast();
    var farthest = -1;
    var distance = tolerance;
    for (var i = from + 1; i < to; i++) {
      final d = _distanceToSegment(points[i], points[from], points[to]);
      if (d > distance) {
        farthest = i;
        distance = d;
      }
    }
    if (farthest < 0) continue;
    keep[farthest] = true;
    spans
      ..add((from, farthest))
      ..add((farthest, to));
  }
  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}

double _distanceToSegment(StrokePoint p, StrokePoint a, StrokePoint b) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final lengthSquared = dx * dx + dy * dy;
  final t = lengthSquared == 0
      ? 0.0
      : (((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared).clamp(0.0, 1.0);
  final ex = p.x - a.x - t * dx, ey = p.y - a.y - t * dy;
  return math.sqrt(ex * ex + ey * ey);
}
