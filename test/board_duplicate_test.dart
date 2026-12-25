import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storyboard/data/board_store.dart';

void main() {
  test('a duplicated board has the same frames under its own name', () async {
    final root = await Directory.systemTemp.createTemp('boards');
    addTearDown(() => root.delete(recursive: true));
    final store = FileBoardStore(root);
    final id = await store.create('One', 100, 200);

    final copy = await store.duplicate(id, 'One copy');

    expect(copy, isNot(id));
    expect((await store.load(copy)).width, 100);
    expect((await store.list()).map((b) => b.name), contains('One copy'));
  });
}
