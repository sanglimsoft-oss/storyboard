# storyboard_core

Core logic of the SanglimSoft Storyboard Maker app, in pure Dart with no dependencies.

- Immutable boards: size, frame rate, frames with pressure-sensitive strokes, notes and background image names
- Add, duplicate, delete and reorder frames and add strokes, with 100 steps of undo and redo
- Onion skin layers with fading opacity
- Frame number from elapsed time, looping or ping-pong
- Stroke smoothing (Catmull-Rom to cubic Bezier) and point reduction
- Printable storyboard pages with picture and note boxes
- `board.json` plus one `frame_N.json` per frame

```dart
import 'package:storyboard_core/storyboard_core.dart';

void main() {
  final history = BoardHistory(Board(width: 1280, height: 720));
  final stroke = Stroke(
    points: [StrokePoint(10, 10, 0.4), StrokePoint(60, 40, 0.9)],
    width: 6,
  );
  history
    ..apply(AddStroke(0, stroke))
    ..apply(const DuplicateFrame(0));

  final files = encodeBoardFiles(history.board); // file name -> text
  final shown = frameAt(
    const Duration(milliseconds: 500),
    frameCount: history.board.frames.length,
    fps: history.board.fps,
  );
  print('${files.keys} frame $shown');
}
```

## Limits

- The package neither draws nor touches files; your app renders the strokes and reads and writes the text.
- Point reduction looks at positions only, so it can drop pressure changes along a straight line.
- Background images are referred to by name and are not stored.
- Undo history is kept in memory and is not saved.

## License

Apache-2.0. The SanglimSoft name, app names and icons are not included; see `NOTICE`.
