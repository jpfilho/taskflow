import 'dart:io' as io;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'pdf_share_types.dart';

Future<bool> canShareNativePdfPlatform(PdfSharePayload payload) async => true;

Future<PdfShareResult> shareNativePdfPlatform(
  PdfSharePayload payload, {
  Rect? sharePositionOrigin,
}) async {
  try {
    final tempDir = await getTemporaryDirectory();
    String? filePath = payload.localFilePath;
    if (filePath == null || !await io.File(filePath).exists()) {
      final safeName = payload.filename.replaceAll(RegExp(r'[/\\]'), '_');
      final file = io.File('${tempDir.path}/$safeName');
      await file.writeAsBytes(payload.bytes, flush: true);
      filePath = file.path;
    }

    final xFiles = <XFile>[
      XFile(
        filePath,
        name: payload.filename,
        mimeType: 'application/pdf',
      ),
    ];
    for (final extra in payload.companionFiles) {
      if (extra.bytes.isEmpty) continue;
      final safeExtra = extra.filename.replaceAll(RegExp(r'[/\\]'), '_');
      final extraFile = io.File('${tempDir.path}/$safeExtra');
      await extraFile.writeAsBytes(extra.bytes, flush: true);
      xFiles.add(
        XFile(
          extraFile.path,
          name: safeExtra,
          mimeType: extra.mimeType,
        ),
      );
    }

    final origin = sharePositionOrigin ?? const Rect.fromLTWH(0, 0, 1, 1);
    final result = await Share.shareXFiles(
      xFiles,
      subject: payload.subject,
      text: payload.summary,
      sharePositionOrigin: origin,
    );

    if (result.status == ShareResultStatus.dismissed) {
      return PdfShareResult(
        status: PdfShareStatus.cancelled,
        message: 'Compartilhamento cancelado.',
        localFilePath: filePath,
      );
    }

    return PdfShareResult(
      status: PdfShareStatus.success,
      message: 'Relatório PDF compartilhado com o aplicativo escolhido.',
      localFilePath: filePath,
    );
  } catch (e) {
    debugPrint('[PdfSharePlatformIO] Falha ao compartilhar PDF nativamente: $e');
    return const PdfShareResult(
      status: PdfShareStatus.error,
      message: 'Não foi possível abrir o compartilhamento do sistema.',
    );
  }
}
