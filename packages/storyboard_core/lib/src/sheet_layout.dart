import 'dart:math' as math;

/// An axis-aligned rectangle on a sheet of paper.
typedef SheetRect = ({double x, double y, double width, double height});

/// The place of one frame on a printed sheet.
final class SheetCell {
  /// Creates a cell.
  const SheetCell(this.frameIndex, this.picture, this.memo);

  /// Frame shown in this cell.
  final int frameIndex;

  /// Box for the drawing.
  final SheetRect picture;

  /// Box for the note.
  final SheetRect memo;
}

/// Lays out [frameCount] frames as pages of a [columns] by [rows] grid.
///
/// All lengths share one unit of your choice. Cells fill left to right, then
/// top to bottom. Each cell keeps [memoHeight] at its bottom for the note and
/// centers a picture of [frameAspect] (width / height) in the space above.
/// Returns one list of cells per page; no frames give no pages.
List<List<SheetCell>> layoutSheets({
  required int frameCount,
  required double paperWidth,
  required double paperHeight,
  required double frameAspect,
  double margin = 0,
  double gap = 0,
  double memoHeight = 0,
  int columns = 2,
  int rows = 3,
}) {
  if (frameCount < 0) throw ArgumentError.value(frameCount, 'frameCount');
  if (columns < 1) throw ArgumentError.value(columns, 'columns');
  if (rows < 1) throw ArgumentError.value(rows, 'rows');
  for (final (value, name) in [
    (margin, 'margin'),
    (gap, 'gap'),
    (memoHeight, 'memoHeight'),
  ]) {
    if (!(value >= 0 && value.isFinite)) {
      throw ArgumentError.value(value, name);
    }
  }
  for (final (value, name) in [
    (paperWidth, 'paperWidth'),
    (paperHeight, 'paperHeight'),
    (frameAspect, 'frameAspect'),
  ]) {
    if (!(value > 0 && value.isFinite)) throw ArgumentError.value(value, name);
  }
  final cellWidth = (paperWidth - 2 * margin - (columns - 1) * gap) / columns;
  final cellHeight = (paperHeight - 2 * margin - (rows - 1) * gap) / rows;
  final areaHeight = cellHeight - memoHeight;
  if (cellWidth <= 0 || areaHeight <= 0) {
    throw ArgumentError('margins, gaps and memos leave no room for pictures');
  }
  final width = math.min(cellWidth, areaHeight * frameAspect);
  final height = width / frameAspect;
  final perPage = columns * rows;

  SheetCell cell(int index) {
    final slot = index % perPage;
    final x = margin + (slot % columns) * (cellWidth + gap);
    final y = margin + (slot ~/ columns) * (cellHeight + gap);
    return SheetCell(
      index,
      (
        x: x + (cellWidth - width) / 2,
        y: y + (areaHeight - height) / 2,
        width: width,
        height: height,
      ),
      (x: x, y: y + areaHeight, width: cellWidth, height: memoHeight),
    );
  }

  return [
    for (var first = 0; first < frameCount; first += perPage)
      [
        for (var i = first; i < math.min(first + perPage, frameCount); i++)
          cell(i),
      ],
  ];
}
