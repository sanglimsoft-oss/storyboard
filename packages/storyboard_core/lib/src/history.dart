import 'model.dart';

/// A reversible edit of a [Board].
abstract class BoardCommand {
  /// Lets subclasses be constant.
  const BoardCommand();

  /// Returns the edited board, or [board] itself when nothing changes.
  Board apply(Board board);
}

/// Inserts a frame before position [index]; `frames.length` appends.
final class AddFrame extends BoardCommand {
  /// Creates the command; without [frame] a blank one is inserted.
  const AddFrame(this.index, [this.frame]);

  /// Position of the new frame.
  final int index;

  /// Frame to insert.
  final Frame? frame;

  @override
  Board apply(Board board) {
    RangeError.checkValueInInterval(index, 0, board.frames.length, 'index');
    return board.copyWith(
      frames: [...board.frames]..insert(index, frame ?? Frame()),
    );
  }
}

/// Copies the frame at [index] and places the copy right after it.
final class DuplicateFrame extends BoardCommand {
  /// Creates the command.
  const DuplicateFrame(this.index);

  /// Frame to copy.
  final int index;

  @override
  Board apply(Board board) {
    RangeError.checkValidIndex(index, board.frames, 'index');
    return board.copyWith(
      frames: [...board.frames]..insert(index + 1, board.frames[index]),
    );
  }
}

/// Removes the frame at [index]. The last remaining frame cannot be removed.
final class DeleteFrame extends BoardCommand {
  /// Creates the command.
  const DeleteFrame(this.index);

  /// Frame to remove.
  final int index;

  @override
  Board apply(Board board) {
    RangeError.checkValidIndex(index, board.frames, 'index');
    if (board.frames.length == 1) {
      throw StateError('a board keeps at least one frame');
    }
    return board.copyWith(frames: [...board.frames]..removeAt(index));
  }
}

/// Moves a frame so that it ends up at position [to].
final class MoveFrame extends BoardCommand {
  /// Creates the command.
  const MoveFrame(this.from, this.to);

  /// Current position.
  final int from;

  /// Position after the move.
  final int to;

  @override
  Board apply(Board board) {
    RangeError.checkValidIndex(from, board.frames, 'from');
    RangeError.checkValidIndex(to, board.frames, 'to');
    if (from == to) return board;
    final frames = [...board.frames];
    frames.insert(to, frames.removeAt(from));
    return board.copyWith(frames: frames);
  }
}

/// Draws [stroke] on top of the frame at [frameIndex].
final class AddStroke extends BoardCommand {
  /// Creates the command.
  const AddStroke(this.frameIndex, this.stroke);

  /// Frame that receives the stroke.
  final int frameIndex;

  /// Stroke to add.
  final Stroke stroke;

  @override
  Board apply(Board board) {
    RangeError.checkValidIndex(frameIndex, board.frames, 'frameIndex');
    final frame = board.frames[frameIndex];
    final frames = [...board.frames];
    frames[frameIndex] = frame.copyWith(strokes: [...frame.strokes, stroke]);
    return board.copyWith(frames: frames);
  }
}

/// The edited board together with its undo and redo stacks.
final class BoardHistory {
  /// Starts a history at [board], keeping at most [limit] undo steps.
  BoardHistory(Board board, {this.limit = 100}) : _board = board {
    if (limit < 1) throw ArgumentError.value(limit, 'limit');
  }

  /// Maximum number of undo steps.
  final int limit;

  Board _board;
  final List<Board> _undo = [];
  final List<Board> _redo = [];

  /// The current board.
  Board get board => _board;

  /// Whether [undo] would change anything.
  bool get canUndo => _undo.isNotEmpty;

  /// Whether [redo] would change anything.
  bool get canRedo => _redo.isNotEmpty;

  /// Applies [command] and forgets the redo stack.
  ///
  /// A command that throws or changes nothing leaves the history untouched.
  Board apply(BoardCommand command) {
    final next = command.apply(_board);
    if (identical(next, _board)) return _board;
    _undo.add(_board);
    if (_undo.length > limit) _undo.removeAt(0);
    _redo.clear();
    return _board = next;
  }

  /// Steps back once and returns the board.
  Board undo() {
    if (_undo.isEmpty) return _board;
    _redo.add(_board);
    return _board = _undo.removeLast();
  }

  /// Repeats the last undone step and returns the board.
  Board redo() {
    if (_redo.isEmpty) return _board;
    _undo.add(_board);
    return _board = _redo.removeLast();
  }
}
