// Walks through the main screens with made-up boards. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storyboard/app.dart';
import 'package:storyboard/data/board_store.dart';
import 'package:storyboard_core/storyboard_core.dart';

import 'shot.dart';

class _Store implements BoardStore {
  _Store(this.boards, this.names);

  final Map<String, Board> boards;
  final Map<String, String> names;

  @override
  Future<List<BoardSummary>> list() async => [
    for (final MapEntry(key: id, value: board) in boards.entries)
      BoardSummary(
        id: id,
        name: names[id]!,
        width: board.width,
        height: board.height,
        frameCount: board.frames.length,
        cover: board.frames.first,
      ),
  ];

  @override
  Future<String> create(String name, int width, int height) async =>
      throw UnimplementedError();

  @override
  Future<Board> load(String id) async => boards[id]!;

  @override
  Future<void> save(String id, Board board) async => boards[id] = board;

  @override
  Future<void> rename(String id, String name) async => names[id] = name;

  @override
  Future<String> duplicate(String id, String name) async {
    final copy = '$id-copy';
    names[copy] = name;
    boards[copy] = boards[id]!;
    return copy;
  }

  @override
  Future<void> delete(String id) async => boards.remove(id);

  @override
  Future<String> importImage(String id, String sourcePath) async => 'bg';

  @override
  String? imagePath(String id, String name) => null;
}

Stroke _line(
  List<(double, double)> points, {
  double width = 8,
  int color = 0xFF000000,
}) => Stroke(
  points: [for (final (x, y) in points) StrokePoint(x, y)],
  width: width,
  color: color,
);

Stroke _circle(double x, double y, double radius, int color) => _line(
  [
    for (var i = 0; i <= 36; i++)
      (x + radius * cos(i * pi / 18), y + radius * sin(i * pi / 18)),
  ],
  width: 10,
  color: color,
);

/// A ball bouncing across the board, one frame per step.
Board _bounce(int color) => Board(
  width: 800,
  height: 600,
  frames: [
    for (var i = 0; i < 6; i++)
      Frame(
        note: const [
          'Ball drops in',
          'Falls faster',
          'Hits the floor',
          'Bounces up',
          'Slows at the top',
          'Rolls away',
        ][i],
        strokes: [
          _line([(40, 500), (760, 500)]),
          _circle(
            110 + i * 115,
            const [140.0, 270.0, 440.0, 290.0, 200.0, 440.0][i],
            55,
            color,
          ),
        ],
      ),
  ],
);

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    final store = _Store(
      {
        'a': _bounce(0xFFE53935),
        'b': _bounce(0xFF1E88E5),
        'c': _bounce(0xFF43A047),
      },
      {'a': 'Bouncing ball', 'b': 'Blue marble', 'c': 'Frog jump'},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [boardStoreProvider.overrideWith((ref) => store)],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    await saveShot(tester, 'home');

    await tester.tap(find.text('Bouncing ball').last);
    await tester.pumpAndSettle();
    await saveShot(tester, 'editor');

    await tester.tap(find.byTooltip('Storyboard sheet'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'sheet');
  });
}
