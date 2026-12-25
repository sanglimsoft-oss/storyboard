import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:storyboard/app.dart';
import 'package:storyboard/data/board_store.dart';
import 'package:storyboard/features/editor/canvas_view.dart';
import 'package:storyboard/features/export/exporter.dart';
import 'package:storyboard/features/export/gif_worker.dart';
import 'package:storyboard_core/storyboard_core.dart';

class MemoryBoardStore implements BoardStore {
  final boards = <String, Board>{};
  final names = <String, String>{};
  var _next = 0;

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
  Future<String> create(String name, int width, int height) async {
    final id = 'board${_next++}';
    names[id] = name;
    boards[id] = Board(width: width, height: height);
    return id;
  }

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

Future<MemoryBoardStore> pumpApp(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  String language = 'en',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.localesTestValue = [Locale(language)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final store = MemoryBoardStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [boardStoreProvider.overrideWith((ref) => store)],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> createBoard(WidgetTester tester, {String? name}) async {
  await tester.tap(find.byType(ActionDot));
  await tester.pumpAndSettle();
  if (name != null) await tester.enterText(find.byType(TextField), name);
  await tester.tap(find.byType(FilledButton));
  await tester.pumpAndSettle();
}

/// `tester.pageBack` only knows the English tooltip, so it fails in Korean.
Future<void> goBack(WidgetTester tester) => tester.tap(find.byType(BackButton));

/// Lets the delayed autosave run.
Future<void> settleSave(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('draw, undo, redo, add frames and play', (tester) async {
    final store = await pumpApp(tester);
    await createBoard(tester);
    await tester.drag(find.byType(CanvasView), const Offset(60, 30));
    await settleSave(tester);
    expect(store.boards['board0']!.frames.single.strokes, hasLength(1));

    await tester.tap(find.byTooltip('Undo'));
    await settleSave(tester);
    expect(store.boards['board0']!.frames.single.strokes, isEmpty);
    await tester.tap(find.byTooltip('Redo'));
    await tester.tap(find.byTooltip('Add frame'));
    await tester.tap(find.byTooltip('Duplicate frame'));
    await settleSave(tester);
    expect(store.boards['board0']!.frames, hasLength(3));
    await tester.tap(find.byTooltip('Delete frame'));
    await settleSave(tester);
    expect(store.boards['board0']!.frames, hasLength(2));

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('12 fps'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
  });

  testWidgets('eraser and color are two taps away at most', (tester) async {
    final store = await pumpApp(tester);
    await createBoard(tester);
    await tester.tap(find.byTooltip('Color'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('color-4')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CanvasView), const Offset(40, 0));
    await tester.tap(find.byTooltip('Eraser'));
    await tester.drag(find.byType(CanvasView), const Offset(0, 40));
    await settleSave(tester);
    final strokes = store.boards['board0']!.frames.single.strokes;
    expect(strokes.first.color, 0xFFB3261E);
    expect(strokes.last.eraser, isTrue);
  });

  for (final (language, size) in [
    ('en', const Size(360, 640)),
    ('ko', const Size(360, 640)),
    ('ko', const Size(1180, 820)),
  ]) {
    testWidgets('no overflow: $language $size', (tester) async {
      await pumpApp(tester, size: size, language: language);
      final ko = language == 'ko';
      await createBoard(
        tester,
        name: ko ? '아주 긴 스토리보드 이름 ' * 3 : 'A very long board name ' * 2,
      );
      expect(tester.takeException(), isNull);
      for (final tip in [
        ko ? '스토리보드 한 장 보기' : 'Storyboard sheet',
        ko ? '내보내기' : 'Export',
        ko ? '재생' : 'Play',
      ]) {
        await tester.tap(find.byTooltip(tip).first);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        await goBack(tester);
        await tester.pumpAndSettle();
      }
      await goBack(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('GIF delays add up to the chosen speed', () {
    expect(gifDelays(12, 12).reduce((a, b) => a + b), 100);
    expect(gifSize(Board(width: 1280, height: 720), 480), (480, 270));
  });

  test('an edited board moves to the front of the list', () async {
    final dir = await Directory.systemTemp.createTemp('boards');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileBoardStore(dir);
    final first = await store.create('First', 100, 100);
    final second = await store.create('Second', 100, 100);
    final past = DateTime(2020);
    File('${dir.path}/$first/$boardFileName').setLastModifiedSync(past);
    File('${dir.path}/$second/$boardFileName').setLastModifiedSync(past);
    // Only a frame file changes: same size, speed and frame count.
    await store.save(
      first,
      Board(width: 100, height: 100, frames: [Frame(note: 'x')]),
    );
    expect((await store.list()).first.id, first);
  });

  test('a damaged board is left out of the list', () async {
    final dir = await Directory.systemTemp.createTemp('boards');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileBoardStore(dir);
    final bad = await store.create('Bad', 100, 100);
    final good = await store.create('Good', 100, 100);
    File('${dir.path}/$bad/$boardFileName').writeAsStringSync(
      '{"version":1,"width":0,"height":100,"fps":12,"frameCount":1}',
    );
    expect([for (final b in await store.list()) b.id], [good]);
  });

  test('the GIF worker keeps every frame and its delay', () async {
    final worker = await GifWorker.start();
    addTearDown(worker.close);
    for (final (red, blue, delay) in [(255, 0, 8), (0, 255, 9)]) {
      final pixels = Uint8List.fromList([
        for (var i = 0; i < 16; i++) ...[red, 0, blue, 255],
      ]);
      await worker.add(pixels, 4, 4, delay);
    }
    final gif = img.decodeGif(await worker.finish())!;
    expect(gif.numFrames, 2);
    expect([for (final f in gif.frames) f.frameDuration], [80, 90]);
    expect(gif.frames.last.getPixel(0, 0).b, greaterThan(200));
  });

  test('a board survives a round trip through files', () async {
    final dir = await Directory.systemTemp.createTemp('boards');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileBoardStore(dir);
    final id = await store.create('One', 100, 100);
    final board = Board(
      width: 100,
      height: 100,
      fps: 8,
      frames: [
        Frame(note: 'a'),
        Frame(note: 'b'),
      ],
    );
    await store.save(id, board);
    final loaded = await store.load(id);
    expect(loaded.fps, 8);
    expect([for (final f in loaded.frames) f.note], ['a', 'b']);
    expect((await store.list()).single.frameCount, 2);
  });
}
