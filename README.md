# Storyboard Maker

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: 스토리보드 & 플립북

Draw frame by frame and play it back. English and Korean, light and dark.
Everything stays on the device: no account, no server, no ads, no tracking.

| Boards | Draw | Storyboard sheet |
|---|---|---|
| <img src="docs/home.png" width="240" alt="List of boards"> | <img src="docs/editor.png" width="240" alt="Frame editor with drawing tools"> | <img src="docs/sheet.png" width="240" alt="Frames laid out with their notes"> |

## Features

- Pen and eraser with adjustable size and a color palette; pen pressure with a stylus
- Duplicate a whole board
- Add, duplicate, delete and reorder frames
- Onion skin of neighboring frames
- A photo from your library as a frame background
- Undo and redo
- Playback at 1–30 fps, looping or back and forth
- Storyboard sheet with a note per frame, exported as PNG pages
- Animated GIF export
- Side panel layout for tablets in landscape

Not included: layers, sound, vector editing, fill tool, video (MP4) export,
cloud sync.

## Layout

- `lib/` — the Flutter app
- `packages/storyboard_core/` — the logic, in pure Dart

## Build

Requires Flutter 3.47 or later. iOS 15.0 or later.

```sh
flutter pub get
flutter run
flutter test
```

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.
