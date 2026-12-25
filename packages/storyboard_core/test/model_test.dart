import 'dart:convert';

import 'package:storyboard_core/storyboard_core.dart';
import 'package:test/test.dart';

void main() {
  final stroke = Stroke(
    points: [StrokePoint(1, 2, 0.5), StrokePoint(3, 4)],
    width: 2,
    color: 0xFF112233,
    eraser: true,
  );
  final board = Board(
    width: 640,
    height: 360,
    fps: 24,
    frames: [
      Frame(strokes: [stroke], note: 'open', background: 'sky.png'),
      Frame(),
    ],
  );

  test('a new board has one blank frame', () {
    final blank = Board(width: 10, height: 10);
    expect(blank.fps, 12);
    expect(blank.frames.single.strokes, isEmpty);
  });

  test('invalid values are rejected', () {
    expect(() => Board(width: 0, height: 1), throwsArgumentError);
    expect(() => Board(width: 1, height: 1, fps: 121), throwsArgumentError);
    expect(() => Board(width: 1, height: 1, frames: []), throwsArgumentError);
    expect(() => StrokePoint(0, 0, 1.5), throwsArgumentError);
    expect(() => StrokePoint(double.nan, 0), throwsArgumentError);
    expect(() => Stroke(points: [], width: 1), throwsArgumentError);
    expect(() => stroke.copyWith(width: 0), throwsArgumentError);
    expect(() => Frame(background: ''), throwsArgumentError);
  });

  test('lists cannot be changed in place', () {
    expect(() => board.frames.add(Frame()), throwsUnsupportedError);
    expect(() => stroke.points.clear(), throwsUnsupportedError);
  });

  test('copyWith can remove the background', () {
    final frame = board.frames.first;
    expect(frame.copyWith(note: 'x').background, 'sky.png');
    expect(frame.copyWith(background: () => null).background, isNull);
  });

  test('JSON round trip ignores unknown fields', () {
    final json = jsonDecode(jsonEncode(board.toJson())) as Map<String, Object?>
      ..['future'] = true;
    expect(Board.fromJson(json).toJson(), board.toJson());
  });

  test('broken JSON is a FormatException', () {
    for (final bad in <Object?>[
      null,
      <String, Object?>{},
      {...board.toJson(), 'version': 2},
      {...board.toJson(), 'fps': 0},
      {...board.toJson(), 'width': '640'},
      {...board.toJson(), 'frames': <Object?>[]},
    ]) {
      expect(() => Board.fromJson(bad), throwsFormatException, reason: '$bad');
    }
    expect(() => StrokePoint.fromJson([1, 2]), throwsFormatException);
    expect(
      () => StrokePoint.fromJson([1, 2, double.infinity]),
      throwsFormatException,
    );
  });

  test('a board splits into board.json and numbered frame files', () {
    final files = encodeBoardFiles(board);
    expect(files.keys, ['board.json', 'frame_1.json', 'frame_2.json']);
    expect(jsonDecode(files['board.json']!), {
      'version': 1,
      'width': 640,
      'height': 360,
      'fps': 24,
      'frameCount': 2,
    });
    expect(decodeBoardFiles(files).toJson(), board.toJson());
  });

  test('missing or broken files are a FormatException', () {
    final files = encodeBoardFiles(board);
    expect(
      () => decodeBoardFiles({...files}..remove('frame_2.json')),
      throwsFormatException,
    );
    expect(
      () => decodeBoardFiles({...files, 'frame_1.json': '{'}),
      throwsFormatException,
    );
    expect(
      () => decodeBoardFiles({
        ...files,
        'board.json':
            '{"version":1,"width":1,"height":1,"fps":1,"frameCount":0}',
      }),
      throwsFormatException,
    );
  });
}
