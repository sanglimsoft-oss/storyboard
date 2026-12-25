import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Encodes a GIF in its own isolate, one frame at a time to limit memory.
class GifWorker {
  GifWorker._(this._isolate, this._commands);

  final Isolate _isolate;
  final SendPort _commands;

  static Future<GifWorker> start() async {
    final ready = ReceivePort();
    final isolate = await Isolate.spawn(_run, ready.sendPort);
    return GifWorker._(isolate, await ready.first as SendPort);
  }

  Future<Object?> _ask(TransferableTypedData? pixels, List<int> info) async {
    final reply = ReceivePort();
    _commands.send((pixels, info, reply.sendPort));
    final answer = await reply.first;
    if (answer is String) throw Exception(answer);
    return answer;
  }

  /// Adds RGBA [pixels] shown for [centiseconds].
  Future<void> add(Uint8List pixels, int width, int height, int centiseconds) =>
      _ask(TransferableTypedData.fromList([pixels]), [
        width,
        height,
        centiseconds,
      ]);

  Future<Uint8List> finish() async {
    final data = await _ask(null, const []) as TransferableTypedData;
    return data.materialize().asUint8List();
  }

  void close() => _isolate.kill();

  static void _run(SendPort ready) {
    final commands = ReceivePort();
    ready.send(commands.sendPort);
    final encoder = img.GifEncoder(
      quantizerType: img.QuantizerType.octree,
      dither: img.DitherKernel.none,
    );
    commands.listen((message) {
      final (pixels, info, reply) =
          message as (TransferableTypedData?, List<int>, SendPort);
      try {
        if (pixels == null) {
          reply.send(TransferableTypedData.fromList([encoder.finish()!]));
          return;
        }
        encoder.addFrame(
          img.Image.fromBytes(
            width: info[0],
            height: info[1],
            bytes: pixels.materialize(),
            numChannels: 4,
            order: img.ChannelOrder.rgba,
          ),
          duration: info[2],
        );
        reply.send(true);
      } catch (e) {
        reply.send('$e');
      }
    });
  }
}
