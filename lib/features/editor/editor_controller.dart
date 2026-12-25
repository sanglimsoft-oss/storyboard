import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storyboard_core/storyboard_core.dart';

import '../../data/board_store.dart';

/// A board that has been loaded and is open for editing.
class BoardSession {
  BoardSession({
    required this.id,
    required this.name,
    required this.board,
    required this.store,
  });

  final String id;
  final String name;
  final Board board;
  final BoardStore store;
}

enum Tool { pen, eraser }

class EditorState {
  const EditorState({
    required this.board,
    this.index = 0,
    this.tool = Tool.pen,
    this.color = 0xFF1B1B1F,
    this.penWidth = 8,
    this.eraserWidth = 40,
    this.onion = true,
    this.canUndo = false,
    this.canRedo = false,
    this.saveFailed = false,
  });

  final Board board;
  final int index;
  final Tool tool;
  final int color;
  final double penWidth;
  final double eraserWidth;
  final bool onion;
  final bool canUndo;
  final bool canRedo;
  final bool saveFailed;

  Frame get frame => board.frames[index];
  double get width => tool == Tool.pen ? penWidth : eraserWidth;

  EditorState copyWith({
    Board? board,
    int? index,
    Tool? tool,
    int? color,
    double? penWidth,
    double? eraserWidth,
    bool? onion,
    bool? canUndo,
    bool? canRedo,
    bool? saveFailed,
  }) => EditorState(
    board: board ?? this.board,
    index: index ?? this.index,
    tool: tool ?? this.tool,
    color: color ?? this.color,
    penWidth: penWidth ?? this.penWidth,
    eraserWidth: eraserWidth ?? this.eraserWidth,
    onion: onion ?? this.onion,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    saveFailed: saveFailed ?? this.saveFailed,
  );
}

/// Replaces one frame, used for notes and background pictures.
final class _ReplaceFrame extends BoardCommand {
  const _ReplaceFrame(this.index, this.frame);

  final int index;
  final Frame frame;

  @override
  Board apply(Board board) =>
      board.copyWith(frames: [...board.frames]..[index] = frame);
}

class EditorNotifier extends Notifier<EditorState> {
  EditorNotifier(this.session);

  final BoardSession session;
  late BoardHistory _history;
  Timer? _timer;
  bool _dirty = false;
  late Board _board;
  int? _fps;

  @override
  EditorState build() {
    _history = BoardHistory(session.board);
    _board = session.board;
    ref.onDispose(() {
      _timer?.cancel();
      if (_dirty) unawaited(session.store.save(session.id, _board));
    });
    return EditorState(board: session.board);
  }

  void _publish(Board board, int index) {
    final fps = _fps;
    // The speed is not an undo step, so history steps keep the current one.
    _board = fps == null || fps == board.fps ? board : board.copyWith(fps: fps);
    state = state.copyWith(
      board: _board,
      index: index.clamp(0, board.frames.length - 1),
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
    );
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 600), flush);
  }

  /// Writes pending changes now.
  Future<void> flush() async {
    _timer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    var failed = false;
    try {
      await session.store.save(session.id, _board);
    } on Exception {
      failed = true;
      _dirty = true;
    }
    if (ref.mounted && failed != state.saveFailed) {
      state = state.copyWith(saveFailed: failed);
    }
  }

  void addStroke(Stroke stroke) =>
      _publish(_history.apply(AddStroke(state.index, stroke)), state.index);

  void addFrame() =>
      _publish(_history.apply(AddFrame(state.index + 1)), state.index + 1);

  void duplicateFrame() =>
      _publish(_history.apply(DuplicateFrame(state.index)), state.index + 1);

  void deleteFrame() {
    if (state.board.frames.length == 1) return;
    _publish(_history.apply(DeleteFrame(state.index)), state.index);
  }

  void moveFrame(int from, int to) {
    if (from == to) return;
    _publish(_history.apply(MoveFrame(from, to)), to);
  }

  void setNote(int index, String note) {
    final frame = state.board.frames[index];
    if (frame.note == note) return;
    _publish(
      _history.apply(_ReplaceFrame(index, frame.copyWith(note: note))),
      state.index,
    );
  }

  void setBackground(int index, String? name) {
    final frame = state.board.frames[index];
    _publish(
      _history.apply(
        _ReplaceFrame(index, frame.copyWith(background: () => name)),
      ),
      index,
    );
  }

  /// Playback speed is a setting of the board, not an undo step.
  void setFps(int fps) {
    if (fps == state.board.fps) return;
    _fps = fps;
    _publish(state.board, state.index);
  }

  void undo() {
    if (_history.canUndo) _show(_history.undo());
  }

  void redo() {
    if (_history.canRedo) _show(_history.redo());
  }

  // Selects the first frame that changed so the undone edit is visible.
  void _show(Board board) {
    final before = state.board.frames;
    var index = 0;
    while (index < board.frames.length &&
        index < before.length &&
        identical(board.frames[index], before[index])) {
      index++;
    }
    final same =
        index == board.frames.length && board.frames.length == before.length;
    _publish(board, same ? state.index : index);
  }

  void select(int index) => state = state.copyWith(
    index: index.clamp(0, state.board.frames.length - 1),
  );
  void setTool(Tool tool) => state = state.copyWith(tool: tool);
  void setColor(int color) =>
      state = state.copyWith(color: color, tool: Tool.pen);
  void setWidth(double width) => state = state.tool == Tool.pen
      ? state.copyWith(penWidth: width)
      : state.copyWith(eraserWidth: width);
  void toggleOnion() => state = state.copyWith(onion: !state.onion);
}

final editorProvider = NotifierProvider.autoDispose
    .family<EditorNotifier, EditorState, BoardSession>(EditorNotifier.new);
