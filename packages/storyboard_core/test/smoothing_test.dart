import 'package:storyboard_core/storyboard_core.dart';
import 'package:test/test.dart';

void main() {
  test('Catmull-Rom control points', () {
    final segments = catmullRomToBezier([
      StrokePoint(0, 0, 0),
      StrokePoint(6, 0, 1),
      StrokePoint(12, 6, 1),
    ]);
    expect(segments.length, 2);
    // p0 is repeated at the start: c1 = 0 + 6/6, c2 = (6 - 12/6, 0 - 6/6).
    expect(segments[0].control1, (x: 1.0, y: 0.0));
    expect(segments[0].control2, (x: 4.0, y: -1.0));
    expect(segments[1].control1, (x: 8.0, y: 1.0));
    expect(segments[1].control2, (x: 11.0, y: 5.0));
  });

  test('a segment runs from start to end', () {
    final segment = catmullRomToBezier(
      [StrokePoint(0, 0, 0), StrokePoint(6, 0, 1)],
    ).single;
    expect(segment.pointAt(0), StrokePoint(0, 0, 0));
    expect(segment.pointAt(1), StrokePoint(6, 0, 1));
    expect(segment.pointAt(0.5), StrokePoint(3, 0, 0.5));
    expect(() => segment.pointAt(2), throwsArgumentError);
  });

  test('a single point has no segments', () {
    expect(catmullRomToBezier([StrokePoint(1, 1)]), isEmpty);
    expect(catmullRomToBezier([]), isEmpty);
  });

  test('simplifying drops points within the tolerance', () {
    final points = [
      StrokePoint(0, 0),
      StrokePoint(1, 0.1),
      StrokePoint(2, 0),
      StrokePoint(3, 5),
      StrokePoint(4, 0),
    ];
    // (1, 0.1) is 0.1 off the line from (0, 0) to (2, 0).
    expect(
      simplifyPoints(points, 0.5),
      [points[0], points[2], points[3], points[4]],
    );
    expect(simplifyPoints(points, 10), [points.first, points.last]);
  });

  test('closed strokes keep their far point', () {
    final loop = [StrokePoint(0, 0), StrokePoint(3, 4), StrokePoint(0, 0)];
    expect(simplifyPoints(loop, 1), loop);
    expect(() => simplifyPoints(loop, -1), throwsArgumentError);
  });
}
