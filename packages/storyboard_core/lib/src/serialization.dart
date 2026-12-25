import 'dart:convert';

import 'json.dart';
import 'model.dart';

/// Name of the file that describes a saved board.
const boardFileName = 'board.json';

const _maxFrames = 100000;

/// Name of the file holding the frame at zero-based [index].
String frameFileName(int index) => 'frame_${index + 1}.json';

/// Splits [board] into `board.json` plus one `frame_N.json` per frame.
///
/// The map goes from file name to file text. `N` starts at 1 and follows the
/// playback order.
Map<String, String> encodeBoardFiles(Board board) => {
      boardFileName: jsonEncode({
        'version': 1,
        'width': board.width,
        'height': board.height,
        'fps': board.fps,
        'frameCount': board.frames.length,
      }),
      for (var i = 0; i < board.frames.length; i++)
        frameFileName(i):
            jsonEncode({'version': 1, ...board.frames[i].toJson()}),
    };

/// Rebuilds a board from the files written by [encodeBoardFiles].
///
/// Files beyond the frame count are ignored; a missing one is a
/// [FormatException].
Board decodeBoardFiles(Map<String, String> files) {
  Map<String, Object?> read(String name) {
    final text = files[name];
    if (text == null) throw FormatException('missing $name');
    final map = asObject(jsonDecode(text), name);
    checkVersion(map, name);
    return map;
  }

  final head = read(boardFileName);
  final count = asInt(head['frameCount'], 'frameCount');
  if (count < 1 || count > _maxFrames) {
    throw const FormatException('frameCount out of range');
  }
  return guarded(
    () => Board(
      width: asInt(head['width'], 'width'),
      height: asInt(head['height'], 'height'),
      fps: asInt(head['fps'], 'fps'),
      frames: [
        for (var i = 0; i < count; i++) Frame.fromJson(read(frameFileName(i))),
      ],
    ),
  );
}
