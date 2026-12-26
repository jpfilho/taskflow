import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui';

import 'pdf_share_types.dart';

@JS('navigator')
external JSObject? get _navigator;

@JS('File')
extension type _JSFile._(JSObject _) implements JSObject {
  external factory _JSFile(
    JSArray<JSAny> parts,
    JSString name,
    JSObject options,
  );
}

_JSFile _buildJsFile({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) {
  final options = JSObject();
  options.setProperty('type'.toJS, mimeType.toJS);
  final parts = <JSAny>[bytes.toJS].toJS;
  return _JSFile(parts, filename.toJS, options);
}

_JSFile _buildJsPdfFile(PdfSharePayload payload) => _buildJsFile(
      bytes: payload.bytes,
      filename: payload.filename,
      mimeType: 'application/pdf',
    );

List<_JSFile> _buildAllJsFiles(PdfSharePayload payload) {
  final files = <_JSFile>[_buildJsPdfFile(payload)];
  for (final extra in payload.companionFiles) {
    if (extra.bytes.isEmpty) continue;
    files.add(
      _buildJsFile(
        bytes: extra.bytes,
        filename: extra.filename,
        mimeType: extra.mimeType.trim().isEmpty
            ? 'application/octet-stream'
            : extra.mimeType.trim(),
      ),
    );
  }
  return files;
}

JSObject _buildShareData(
  PdfSharePayload payload, {
  required List<_JSFile> files,
  required bool includeTitle,
  required bool includeText,
}) {
  final data = JSObject();
  data.setProperty('files'.toJS, <JSAny>[...files].toJS);
  if (includeTitle && payload.title.trim().isNotEmpty) {
    data.setProperty('title'.toJS, payload.title.toJS);
  }
  if (includeText && payload.summary.trim().isNotEmpty) {
    data.setProperty('text'.toJS, payload.summary.toJS);
  }
  return data;
}

bool _browserCanShare(JSObject nav, JSObject data) {
  try {
    if (!nav.has('canShare')) return false;
    final result = nav.callMethod<JSAny?>('canShare'.toJS, data);
    return result.isA<JSBoolean>() ? (result as JSBoolean).toDart : false;
  } catch (_) {
    return false;
  }
}

Future<bool> canShareNativePdfPlatform(PdfSharePayload payload) async {
  try {
    final nav = _navigator;
    if (nav == null || !nav.has('share') || !nav.has('canShare')) return false;

    final file = _buildJsPdfFile(payload);
    final checkData = _buildShareData(
      payload,
      files: [file],
      includeTitle: false,
      includeText: false,
    );
    return _browserCanShare(nav, checkData);
  } catch (_) {
    return false;
  }
}

Future<PdfShareResult> shareNativePdfPlatform(
  PdfSharePayload payload, {
  Rect? sharePositionOrigin,
}) async {
  try {
    final nav = _navigator;
    if (nav == null || !nav.has('share')) {
      return const PdfShareResult(
        status: PdfShareStatus.unsupported,
        message: 'Este navegador não suporta envio direto do arquivo PDF.',
      );
    }

    final pdfOnly = <_JSFile>[_buildJsPdfFile(payload)];
    final allFiles = _buildAllJsFiles(payload);
    JSObject? shareData;

    if (nav.has('canShare')) {
      // Prioriza enviar PDF + mídias complementares (ex.: vídeo .mov da nota);
      // se o navegador não aceitar múltiplos tipos, faz fallback seguro para o PDF.
      final candidates = <JSObject>[
        if (allFiles.length > 1) ...[
          _buildShareData(
            payload,
            files: allFiles,
            includeTitle: true,
            includeText: true,
          ),
          _buildShareData(
            payload,
            files: allFiles,
            includeTitle: false,
            includeText: false,
          ),
        ],
        _buildShareData(
          payload,
          files: pdfOnly,
          includeTitle: true,
          includeText: true,
        ),
        _buildShareData(
          payload,
          files: pdfOnly,
          includeTitle: true,
          includeText: false,
        ),
        _buildShareData(
          payload,
          files: pdfOnly,
          includeTitle: false,
          includeText: false,
        ),
      ];
      for (final candidate in candidates) {
        if (_browserCanShare(nav, candidate)) {
          shareData = candidate;
          break;
        }
      }
      if (shareData == null) {
        return const PdfShareResult(
          status: PdfShareStatus.unsupported,
          message:
              'Este navegador não permite anexar arquivos diretamente ao compartilhar.',
        );
      }
    } else {
      shareData = _buildShareData(
        payload,
        files: allFiles,
        includeTitle: true,
        includeText: true,
      );
    }

    final promise = nav.callMethod<JSPromise<JSAny?>>('share'.toJS, shareData);
    await promise.toDart;
    return const PdfShareResult(
      status: PdfShareStatus.success,
      message: 'Relatório PDF enviado para o menu de compartilhamento do sistema.',
    );
  } catch (e) {
    final lower = e.toString().toLowerCase();
    if (lower.contains('aborterror') || lower.contains('abort')) {
      return const PdfShareResult(
        status: PdfShareStatus.cancelled,
        message: 'Compartilhamento cancelado.',
      );
    }
    return const PdfShareResult(
      status: PdfShareStatus.error,
      message: 'Não foi possível abrir o compartilhamento nativo do navegador.',
    );
  }
}
