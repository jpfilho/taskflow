import 'dart:io';
import 'package:flutter/services.dart';

/// Carrega fontes reais (Roboto e MaterialIcons) do SDK Flutter local
/// para renderizações de teste legíveis (sem blocos Ahem).
///
/// Uso exclusivo para evidências técnicas de testes (não substitui capturas DEV).
Future<void> loadRealTestFonts() async {
  final flutterRoot = _resolveFlutterRoot();
  if (flutterRoot == null) return;

  final fontsDir = '$flutterRoot/bin/cache/artifacts/material_fonts';

  final robotoLoader = FontLoader('Roboto');
  for (final name in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]) {
    final file = File('$fontsDir/$name');
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      robotoLoader.addFont(
        Future.value(ByteData.sublistView(bytes)),
      );
    }
  }
  await robotoLoader.load();

  final iconsFile = File('$fontsDir/MaterialIcons-Regular.otf');
  if (iconsFile.existsSync()) {
    final iconsLoader = FontLoader('MaterialIcons');
    final bytes = await iconsFile.readAsBytes();
    iconsLoader.addFont(
      Future.value(ByteData.sublistView(bytes)),
    );
    await iconsLoader.load();
  }
}

String? _resolveFlutterRoot() {
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && Directory(envRoot).existsSync()) {
    return envRoot;
  }
  final home = Platform.environment['HOME'];
  if (home != null) {
    final candidate = '$home/development/flutter';
    if (Directory(candidate).existsSync()) return candidate;
  }
  return null;
}
