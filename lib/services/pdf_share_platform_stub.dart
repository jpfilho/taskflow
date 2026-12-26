import 'dart:ui';

import 'pdf_share_types.dart';

Future<bool> canShareNativePdfPlatform(PdfSharePayload payload) async => false;

Future<PdfShareResult> shareNativePdfPlatform(
  PdfSharePayload payload, {
  Rect? sharePositionOrigin,
}) async {
  return const PdfShareResult(
    status: PdfShareStatus.unsupported,
    message: 'Compartilhamento nativo de arquivos não suportado nesta plataforma.',
  );
}
