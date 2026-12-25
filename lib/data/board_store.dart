import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:storyboard_core/storyboard_core.dart';

/// What the board list shows without loading every frame.
class BoardSummary {
  const BoardSummary({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.frameCount,
    required this.cover,
  });

  final String id;
  final String name;
  final int width;
  final int height;
  final int frameCount;
  final Frame cover;
}

abstract class BoardStore {
  Future<List<BoardSummary>> list();
  Future<String> create(String name, int width, int height);
  Future<Board> load(String id);
  Future<void> save(String id, Board board);
  Future<void> rename(String id, String name);

  /// Copies the board with its frames and pictures and returns the new id.
  Future<String> duplicate(String id, String name);
  Future<void> delete(String id);

  /// Copies a picture into the board and returns the name a frame refers to.
  Future<String> importImage(String id, String sourcePath);
  String? imagePath(String id, String name);
}

/// One folder per board: `meta.json`, the core board files and the pictures.
class FileBoardStore implements BoardStore {
  FileBoardStore(this.root);

  final Directory root;
  Future<void> _queue = Future.value();

  // Frames are immutable, so an unchanged frame keeps its encoded text.
  final _encoded = Expando<String>();
  final _written = <String, String>{};

  // Operations run one after another so a list never sees half a save.
  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  String _dir(String id) => '${root.path}/$id';

  /// Returns false when the file already holds [text].
  Future<bool> _write(String path, String text) async {
    if (_written[path] == text) return false;
    final temp = File('$path.tmp');
    await temp.writeAsString(text, flush: true);
    await temp.rename(path);
    _written[path] = text;
    return true;
  }

  Future<void> _writeBoard(String id, Board board) async {
    final dir = _dir(id);
    var changed = false;
    for (var i = 0; i < board.frames.length; i++) {
      final frame = board.frames[i];
      final text = _encoded[frame] ??= jsonEncode({
        'version': 1,
        ...frame.toJson(),
      });
      if (await _write('$dir/${frameFileName(i)}', text)) changed = true;
    }
    final rewritten = await _write(
      '$dir/$boardFileName',
      jsonEncode({
        'version': 1,
        'width': board.width,
        'height': board.height,
        'fps': board.fps,
        'frameCount': board.frames.length,
      }),
    );
    // The list sorts by this file's time, so a drawing-only edit touches it.
    if (changed && !rewritten) {
      await File('$dir/$boardFileName').setLastModified(DateTime.now());
    }
  }

  @override
  Future<List<BoardSummary>> list() => _locked(() async {
    if (!await root.exists()) return <BoardSummary>[];
    final found = <(DateTime, BoardSummary)>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      try {
        final id = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        final file = File('${entry.path}/$boardFileName');
        final head = jsonDecode(await file.readAsString()) as Map;
        final meta = jsonDecode(
          await File('${entry.path}/meta.json').readAsString(),
        ) as Map;
        final cover = jsonDecode(
          await File('${entry.path}/${frameFileName(0)}').readAsString(),
        );
        final width = head['width'] as int;
        final height = head['height'] as int;
        // A card cannot be laid out around a board without a size.
        if (width <= 0 || height <= 0) continue;
        found.add((
          await file.lastModified(),
          BoardSummary(
            id: id,
            name: meta['name'] as String,
            width: width,
            height: height,
            frameCount: head['frameCount'] as int,
            cover: Frame.fromJson(cover),
          ),
        ));
      } on Exception {
        // A damaged board is left on disk and not listed.
      } on TypeError {
        // Same for a file with unexpected value types.
      }
    }
    found.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, summary) in found) summary];
  });

  @override
  Future<String> create(String name, int width, int height) =>
      _locked(() async {
        final id = 'b${DateTime.now().microsecondsSinceEpoch}';
        await Directory(_dir(id)).create(recursive: true);
        await _write('${_dir(id)}/meta.json', jsonEncode({'name': name}));
        await _writeBoard(id, Board(width: width, height: height));
        return id;
      });

  @override
  Future<Board> load(String id) => _locked(() => _loadBoard(_dir(id)));

  @override
  Future<void> save(String id, Board board) =>
      _locked(() => _writeBoard(id, board));

  @override
  Future<void> rename(String id, String name) => _locked(
    () => _write('${_dir(id)}/meta.json', jsonEncode({'name': name})),
  );

  @override
  Future<String> duplicate(String id, String name) => _locked(() async {
    final copy = 'b${DateTime.now().microsecondsSinceEpoch}';
    await Directory(_dir(copy)).create(recursive: true);
    await for (final file in Directory(_dir(id)).list()) {
      final leaf = file.uri.pathSegments.last;
      if (file is! File || leaf.endsWith('.tmp')) continue;
      await file.copy('${_dir(copy)}/$leaf');
    }
    await _write('${_dir(copy)}/meta.json', jsonEncode({'name': name}));
    // Copied files keep their old time; the copy belongs at the top.
    await File('${_dir(copy)}/$boardFileName').setLastModified(DateTime.now());
    return copy;
  });

  @override
  Future<void> delete(String id) => _locked(() async {
    await Directory(_dir(id)).delete(recursive: true);
    _written.removeWhere((path, _) => path.startsWith('${_dir(id)}/'));
  });

  @override
  Future<String> importImage(String id, String sourcePath) => _locked(() async {
    final file = sourcePath.split('/').last;
    final dot = file.lastIndexOf('.');
    final extension = dot < 0 ? '' : file.substring(dot);
    final name = 'bg_${DateTime.now().microsecondsSinceEpoch}$extension';
    await File(sourcePath).copy('${_dir(id)}/$name');
    return name;
  });

  @override
  String? imagePath(String id, String name) => '${_dir(id)}/$name';
}

// Top level so the isolate closure captures nothing but the path.
Future<Board> _loadBoard(String dir) => Isolate.run(() => _readBoard(dir));

Board _readBoard(String dir) {
  String read(String name) => File('$dir/$name').readAsStringSync();
  final head = read(boardFileName);
  final count = (jsonDecode(head) as Map)['frameCount'] as int;
  final board = decodeBoardFiles({
    boardFileName: head,
    for (var i = 0; i < count; i++) frameFileName(i): read(frameFileName(i)),
  });
  // Pictures no frame uses any more are removed while nothing can undo to them.
  final used = {for (final f in board.frames) f.background};
  for (final file in Directory(dir).listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    if (name.startsWith('bg_') && !used.contains(name)) file.deleteSync();
  }
  return board;
}

final boardStoreProvider = FutureProvider<BoardStore>((ref) async {
  final base = await getApplicationDocumentsDirectory();
  return FileBoardStore(Directory('${base.path}/boards'));
});

final boardListProvider = FutureProvider<List<BoardSummary>>((ref) async {
  final store = await ref.watch(boardStoreProvider.future);
  return store.list();
});
