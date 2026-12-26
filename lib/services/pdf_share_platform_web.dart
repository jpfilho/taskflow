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

/// Limite seguro da Web Share API no Chromium (`kMaxSharedFileBytes` = 50 MB).
const int _kBrowserMaxShareBytes = 48 * 1024 * 1024;

Future<bool> canShareNativePdfPlatform(PdfSharePayload payload) async {
  try {
    if (payload.bytes.length > _kBrowserMaxShareBytes) return false;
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
  if (payload.bytes.length > _kBrowserMaxShareBytes) {
    final sizeMb = (payload.bytes.length / (1024 * 1024)).toStringAsFixed(1);
    return PdfShareResult(
      status: PdfShareStatus.unsupported,
      message:
          'Este arquivo ($sizeMb MB) excede o limite de 50 MB do compartilhamento direto do navegador. Use "Baixar PDF" abaixo.',
    );
  }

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
    final validCandidates = <JSObject>[];

    if (nav.has('canShare')) {
      final totalAllBytes = payload.bytes.length +
          payload.companionFiles.fold<int>(0, (s, f) => s + f.bytes.length);
      final candidates = <JSObject>[
        if (allFiles.length > 1 && totalAllBytes <= _kBrowserMaxShareBytes) ...[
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
          validCandidates.add(candidate);
        }
      }
      if (validCandidates.isEmpty) {
        return const PdfShareResult(
          status: PdfShareStatus.unsupported,
          message:
              'Este navegador não permite anexar arquivos diretamente ao compartilhar.',
        );
      }
    } else {
      validCandidates.add(
        _buildShareData(
          payload,
          files: pdfOnly,
          includeTitle: false,
          includeText: false,
        ),
      );
    }

    Object? lastError;
    for (final candidate in validCandidates) {
      try {
        final promise =
            nav.callMethod<JSPromise<JSAny?>>('share'.toJS, candidate);
        await promise.toDart;
        return const PdfShareResult(
          status: PdfShareStatus.success,
          message:
              'Relatório PDF enviado para o menu de compartilhamento do sistema.',
        );
      } catch (err) {
        final lowerErr = err.toString().toLowerCase();
        if (lowerErr.contains('aborterror') || lowerErr.contains('abort')) {
          return const PdfShareResult(
            status: PdfShareStatus.cancelled,
            message: 'Compartilhamento cancelado.',
          );
        }
        lastError = err;
      }
    }
    throw lastError ?? StateError('navigator.share recusado');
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
      message:
          'O menu nativo deste navegador (Chrome Desktop) não aceitou anexar o PDF diretamente. Use "Abrir E-mail com PDF anexado (.eml)", "Enviar por WhatsApp" ou "Baixar PDF".',
    );
  }
}
