/// How playback continues after the last frame.
enum PlaybackMode {
  /// Jump back to the first frame.
  loop,

  /// Run backwards to the first frame, then forwards again.
  pingPong,
}

/// Index of the frame on screen after [elapsed] time of playback.
///
/// In [PlaybackMode.pingPong] the two end frames are not shown twice in a row.
int frameAt(
  Duration elapsed, {
  required int frameCount,
  required int fps,
  PlaybackMode mode = PlaybackMode.loop,
}) {
  if (elapsed.isNegative) throw ArgumentError.value(elapsed, 'elapsed');
  if (frameCount < 1) throw ArgumentError.value(frameCount, 'frameCount');
  if (fps < 1) throw ArgumentError.value(fps, 'fps');
  if (frameCount == 1) return 0;
  final tick = elapsed.inMicroseconds * fps ~/ Duration.microsecondsPerSecond;
  switch (mode) {
    case PlaybackMode.loop:
      return tick % frameCount;
    case PlaybackMode.pingPong:
      final period = 2 * frameCount - 2;
      final step = tick % period;
      return step < frameCount ? step : period - step;
  }
}
