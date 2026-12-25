import 'json.dart';

/// One sampled pen position with its pressure.
final class StrokePoint {
  /// Creates a point; [pressure] runs from 0 to 1.
  StrokePoint(this.x, this.y, [this.pressure = 1]) {
    if (!x.isFinite) throw ArgumentError.value(x, 'x', 'not finite');
    if (!y.isFinite) throw ArgumentError.value(y, 'y', 'not finite');
    if (!(pressure >= 0 && pressure <= 1)) {
      throw ArgumentError.value(pressure, 'pressure', 'outside 0..1');
    }
  }

  /// Reads a `[x, y, pressure]` triple.
  factory StrokePoint.fromJson(Object? json) {
    final list = asList(json, 'point');
    if (list.length != 3) throw const FormatException('point needs 3 values');
    return guarded(
      () => StrokePoint(
        asDouble(list[0], 'x'),
        asDouble(list[1], 'y'),
        asDouble(list[2], 'pressure'),
      ),
    );
  }

  /// Horizontal position in board units.
  final double x;

  /// Vertical position in board units, growing downwards.
  final double y;

  /// Pen pressure from 0 to 1.
  final double pressure;

  /// Returns a copy with the given fields replaced.
  StrokePoint copyWith({double? x, double? y, double? pressure}) =>
      StrokePoint(x ?? this.x, y ?? this.y, pressure ?? this.pressure);

  /// The point as a `[x, y, pressure]` triple.
  List<double> toJson() => [x, y, pressure];

  @override
  bool operator ==(Object other) =>
      other is StrokePoint &&
      other.x == x &&
      other.y == y &&
      other.pressure == pressure;

  @override
  int get hashCode => Object.hash(x, y, pressure);

  @override
  String toString() => 'StrokePoint($x, $y, $pressure)';
}

/// A continuous pen or eraser line.
final class Stroke {
  /// Creates a stroke of at least one point. [color] is 32-bit ARGB.
  Stroke({
    required Iterable<StrokePoint> points,
    required this.width,
    this.color = 0xFF000000,
    this.eraser = false,
  }) : points = List.unmodifiable(points) {
    if (this.points.isEmpty) {
      throw ArgumentError.value(points, 'points', 'empty');
    }
    if (!(width > 0 && width.isFinite)) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
    if (color < 0 || color > 0xFFFFFFFF) {
      throw ArgumentError.value(color, 'color', 'not 32-bit ARGB');
    }
  }

  /// Reads the output of [toJson].
  factory Stroke.fromJson(Object? json) {
    final map = asObject(json, 'stroke');
    final eraser = map['eraser'] ?? false;
    if (eraser is! bool) throw const FormatException('eraser must be a bool');
    return guarded(
      () => Stroke(
        points: asList(map['points'], 'points').map(StrokePoint.fromJson),
        width: asDouble(map['width'], 'width'),
        color: asInt(map['color'], 'color'),
        eraser: eraser,
      ),
    );
  }

  /// Sampled positions in drawing order; unmodifiable.
  final List<StrokePoint> points;

  /// Line width in board units at full pressure.
  final double width;

  /// 32-bit ARGB color.
  final int color;

  /// Whether the stroke removes ink instead of adding it.
  final bool eraser;

  /// Returns a copy with the given fields replaced.
  Stroke copyWith({
    Iterable<StrokePoint>? points,
    double? width,
    int? color,
    bool? eraser,
  }) =>
      Stroke(
        points: points ?? this.points,
        width: width ?? this.width,
        color: color ?? this.color,
        eraser: eraser ?? this.eraser,
      );

  /// The stroke as a JSON object.
  Map<String, Object?> toJson() => {
        'points': [for (final p in points) p.toJson()],
        'width': width,
        'color': color,
        'eraser': eraser,
      };
}

/// One drawing of a board: its strokes, note and background picture.
final class Frame {
  /// Creates a frame. [background] is an image name the app resolves.
  Frame({
    Iterable<Stroke> strokes = const [],
    this.note = '',
    this.background,
  }) : strokes = List.unmodifiable(strokes) {
    if (background != null && background!.isEmpty) {
      throw ArgumentError.value(background, 'background', 'empty name');
    }
  }

  /// Reads the output of [toJson].
  factory Frame.fromJson(Object? json) {
    final map = asObject(json, 'frame');
    final note = map['note'] ?? '';
    if (note is! String) throw const FormatException('note must be a string');
    final background = map['background'];
    if (background is! String?) {
      throw const FormatException('background must be a string');
    }
    return guarded(
      () => Frame(
        strokes: asList(map['strokes'], 'strokes').map(Stroke.fromJson),
        note: note,
        background: background,
      ),
    );
  }

  /// Strokes from bottom to top; unmodifiable.
  final List<Stroke> strokes;

  /// Free text shown next to the frame.
  final String note;

  /// Name of the background image, if any.
  final String? background;

  /// Returns a copy; pass `background: () => null` to remove the image.
  Frame copyWith({
    Iterable<Stroke>? strokes,
    String? note,
    String? Function()? background,
  }) =>
      Frame(
        strokes: strokes ?? this.strokes,
        note: note ?? this.note,
        background: background == null ? this.background : background(),
      );

  /// The frame as a JSON object.
  Map<String, Object?> toJson() => {
        'strokes': [for (final s in strokes) s.toJson()],
        'note': note,
        if (background != null) 'background': background,
      };
}

/// A storyboard or flipbook: a canvas size, a frame rate and the frames.
final class Board {
  /// Creates a board. It always holds at least one frame.
  Board({
    required this.width,
    required this.height,
    this.fps = 12,
    Iterable<Frame>? frames,
  }) : frames = List.unmodifiable(frames ?? [Frame()]) {
    if (width <= 0) throw ArgumentError.value(width, 'width');
    if (height <= 0) throw ArgumentError.value(height, 'height');
    if (fps < 1 || fps > 120) {
      throw ArgumentError.value(fps, 'fps', 'outside 1..120');
    }
    if (this.frames.isEmpty) {
      throw ArgumentError.value(frames, 'frames', 'empty');
    }
  }

  /// Reads the output of [toJson].
  factory Board.fromJson(Object? json) {
    final map = asObject(json, 'board');
    checkVersion(map, 'board');
    return guarded(
      () => Board(
        width: asInt(map['width'], 'width'),
        height: asInt(map['height'], 'height'),
        fps: asInt(map['fps'], 'fps'),
        frames: asList(map['frames'], 'frames').map(Frame.fromJson),
      ),
    );
  }

  /// Canvas width in board units.
  final int width;

  /// Canvas height in board units.
  final int height;

  /// Playback speed in frames per second.
  final int fps;

  /// Frames in playback order; unmodifiable.
  final List<Frame> frames;

  /// Returns a copy with the given fields replaced.
  Board copyWith({
    int? width,
    int? height,
    int? fps,
    Iterable<Frame>? frames,
  }) =>
      Board(
        width: width ?? this.width,
        height: height ?? this.height,
        fps: fps ?? this.fps,
        frames: frames ?? this.frames,
      );

  /// The whole board as one versioned JSON object.
  Map<String, Object?> toJson() => {
        'version': 1,
        'width': width,
        'height': height,
        'fps': fps,
        'frames': [for (final f in frames) f.toJson()],
      };
}
