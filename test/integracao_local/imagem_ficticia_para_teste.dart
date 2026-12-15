import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void prepararImagemFicticia(NetworkImage provider) {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawColor(const ui.Color(0xffc5d5e6), ui.BlendMode.src);
  canvas.drawRect(
    const ui.Rect.fromLTWH(160, 40, 320, 280),
    ui.Paint()..color = const ui.Color(0xff274761),
  );
  canvas.drawCircle(
    const ui.Offset(320, 180),
    92,
    ui.Paint()..color = const ui.Color(0xffe2b66e),
  );
  final picture = recorder.endRecording();
  final original = picture.toImageSync(640, 360);
  picture.dispose();
  final cache = PaintingBinding.instance.imageCache;
  cache.putIfAbsent(
    provider,
    () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: original))),
  );
  addTearDown(() => cache.evict(provider));
}
