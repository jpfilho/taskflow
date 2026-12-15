import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void>? _fontes;

Future<void> _carregarFontes() async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk == null) throw StateError('FLUTTER_ROOT é necessário para localizar as fontes locais.');
  final pasta = '$sdk/bin/cache/artifacts/material_fonts';
  for (final (familia, arquivo) in [
    ('Ahem', 'Roboto-Regular.ttf'),
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf'),
  ]) {
    final bytes = await File('$pasta/$arquivo').readAsBytes();
    final loader = FontLoader(familia)..addFont(Future.value(bytes.buffer.asByteData()));
    await loader.load();
  }
}

Future<void> prepararCapturaR3(
  WidgetTester tester, {
  bool mesmoSemCaptura = false,
}) async {
  if (!mesmoSemCaptura && !const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')) return;
  await tester.runAsync(() => _fontes ??= _carregarFontes());
}

Future<void> capturarR3(WidgetTester tester, String tela, {String pasta = 'r3'}) async {
  if (!const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')) return;
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final width = view.size.width.round();
  final height = view.size.height.round();
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final galeria = Platform.environment['TASKFLOW_GALERIA_LOCAL'] ?? '../../galeria';
      final file = File('$galeria/$pasta/$tela-${width}x$height.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}
