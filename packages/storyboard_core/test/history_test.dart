import 'package:storyboard_core/storyboard_core.dart';
import 'package:test/test.dart';

void main() {
  Board named(List<String> notes) => Board(
        width: 10,
        height: 10,
        frames: [for (final n in notes) Frame(note: n)],
      );
  List<String> notes(Board board) => [for (final f in board.frames) f.note];

  test('frame commands', () {
    final history = BoardHistory(named(['a', 'b', 'c']));
    history.apply(AddFrame(3, Frame(note: 'd')));
    expect(notes(history.board), ['a', 'b', 'c', 'd']);
    history.apply(const DuplicateFrame(1));
    expect(notes(history.board), ['a', 'b', 'b', 'c', 'd']);
    history.apply(const DeleteFrame(0));
    expect(notes(history.board), ['b', 'b', 'c', 'd']);
    history.apply(const MoveFrame(3, 0));
    expect(notes(history.board), ['d', 'b', 'b', 'c']);
  });

  test('adding a stroke, undo and redo', () {
    final history = BoardHistory(named(['a']));
    final stroke = Stroke(points: [StrokePoint(0, 0)], width: 1);
    history.apply(AddStroke(0, stroke));
    expect(history.board.frames.single.strokes, [stroke]);
    expect(history.undo().frames.single.strokes, isEmpty);
    expect(history.canRedo, isTrue);
    expect(history.redo().frames.single.strokes, [stroke]);
  });

  test('a new command clears redo', () {
    final history = BoardHistory(named(['a']))..apply(const AddFrame(0));
    history.undo();
    history.apply(const AddFrame(1));
    expect(history.canRedo, isFalse);
  });

  test('failed and empty commands leave the history alone', () {
    final history = BoardHistory(named(['a']));
    expect(() => history.apply(const DeleteFrame(0)), throwsStateError);
    expect(() => history.apply(const DuplicateFrame(1)), throwsRangeError);
    expect(() => history.apply(const AddFrame(2)), throwsRangeError);
    history.apply(const MoveFrame(0, 0));
    expect(history.canUndo, isFalse);
    expect(history.undo(), same(history.board));
  });

  test('only the last 100 steps can be undone', () {
    final history = BoardHistory(named(['a']));
    for (var i = 0; i < 105; i++) {
      history.apply(const AddFrame(0));
    }
    var steps = 0;
    while (history.canUndo) {
      history.undo();
      steps++;
    }
    expect(steps, 100);
    expect(history.board.frames.length, 6);
  });
}
