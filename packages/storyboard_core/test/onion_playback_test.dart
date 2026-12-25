import 'package:storyboard_core/storyboard_core.dart';
import 'package:test/test.dart';

void main() {
  List<(int, double)> summary(List<OnionLayer> layers) =>
      [for (final l in layers) (l.frameIndex, l.opacity)];

  test('layers come farthest first with falling opacity', () {
    final layers = onionSkin(frameCount: 10, current: 5, before: 2, after: 2);
    expect(summary(layers), [(3, 0.2), (7, 0.2), (4, 0.4), (6, 0.4)]);
  });

  test('layers stop at both ends', () {
    expect(
      summary(onionSkin(frameCount: 3, current: 0, before: 3, after: 1)),
      [(1, 0.4)],
    );
    expect(onionSkin(frameCount: 1, current: 0), isEmpty);
  });

  test('onion skin rejects bad arguments', () {
    expect(() => onionSkin(frameCount: 3, current: 3), throwsRangeError);
    expect(
      () => onionSkin(frameCount: 3, current: 0, before: -1),
      throwsArgumentError,
    );
  });

  List<int> play(int count, PlaybackMode mode, int ticks) => [
        for (var i = 0; i < ticks; i++)
          frameAt(
            Duration(milliseconds: 100 * i),
            frameCount: count,
            fps: 10,
            mode: mode,
          ),
      ];

  test('loop and ping-pong order', () {
    expect(play(3, PlaybackMode.loop, 7), [0, 1, 2, 0, 1, 2, 0]);
    expect(play(4, PlaybackMode.pingPong, 8), [0, 1, 2, 3, 2, 1, 0, 1]);
    expect(play(1, PlaybackMode.pingPong, 3), [0, 0, 0]);
  });

  test('a frame changes exactly on its boundary', () {
    int at(int micros) =>
        frameAt(Duration(microseconds: micros), frameCount: 5, fps: 4);
    expect(at(249999), 0);
    expect(at(250000), 1);
  });

  test('playback rejects bad arguments', () {
    expect(
      () => frameAt(const Duration(seconds: -1), frameCount: 2, fps: 1),
      throwsArgumentError,
    );
    expect(
      () => frameAt(Duration.zero, frameCount: 0, fps: 1),
      throwsArgumentError,
    );
  });
}
