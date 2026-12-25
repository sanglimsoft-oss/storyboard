import 'package:storyboard_core/storyboard_core.dart';
import 'package:test/test.dart';

void main() {
  List<List<SheetCell>> layout(int count) => layoutSheets(
        frameCount: count,
        paperWidth: 230,
        paperHeight: 320,
        frameAspect: 2,
        margin: 10,
        gap: 10,
        memoHeight: 30,
      );

  test('cells, memo boxes and pages', () {
    // Cell: (230 - 20 - 10) / 2 = 100 wide, (320 - 20 - 20) / 3 high.
    final pages = layout(7);
    expect([for (final p in pages) p.length], [6, 1]);
    const cellHeight = 280 / 3;
    const area = cellHeight - 30;
    final second = pages[0][1];
    expect(second.frameIndex, 1);
    expect(second.picture.x, 120);
    expect(second.picture.width, 100);
    expect(second.picture.height, 50);
    expect(second.picture.y, closeTo(10 + (area - 50) / 2, 1e-9));
    expect(second.memo.y, closeTo(10 + area, 1e-9));
    expect(second.memo.height, 30);
    expect(pages[0][2].picture.x, 10);
    expect(pages[1].single.frameIndex, 6);
    expect(pages[1].single.picture.x, 10);
  });

  test('a tall picture is limited by height and centered', () {
    final cell = layoutSheets(
      frameCount: 1,
      paperWidth: 100,
      paperHeight: 50,
      frameAspect: 1,
      columns: 1,
      rows: 1,
    ).single.single;
    expect(cell.picture, (x: 25.0, y: 0.0, width: 50.0, height: 50.0));
  });

  test('no frames and impossible layouts', () {
    expect(layout(0), isEmpty);
    expect(() => layout(-1), throwsArgumentError);
    expect(
      () => layoutSheets(
        frameCount: 1,
        paperWidth: 10,
        paperHeight: 10,
        frameAspect: 1,
        margin: 5,
      ),
      throwsArgumentError,
    );
  });
}
