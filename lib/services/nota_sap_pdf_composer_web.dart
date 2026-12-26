import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

typedef WebPdfBinaryComposeResult = ({
  bool ok,
  Uint8List? pdfBytes,
  String? resultsJson,
  String? error,
});

@JS('taskflowPdfComposer')
external JSObject? get _composerObj;

@JS('taskflowPdfComposer.composePdf')
external JSPromise<JSString> _composePdf(JSString payload);

@JS('taskflowPdfComposer.composePdfBinary')
external JSPromise<JSObject> _composePdfBinary(
  JSUint8Array basePdfBytes,
  JSString metadataJson,
  JSArray<JSUint8Array> rawBytesArray,
);

@JS('taskflowPdfComposer.extractVideoFrame')
external JSPromise<JSString> _extractVideoFrame(JSString payload);

Future<String> composeNotaSapPdf(String payload) async =>
    (await _composePdf(payload.toJS).toDart).toDart;

Future<WebPdfBinaryComposeResult> composeNotaSapPdfBinary({
  required Uint8List basePdf,
  required String metadataJson,
  required List<Uint8List> attachmentBytes,
}) async {
  final composer = _composerObj;
  if (composer != null && composer.has('composePdfBinary')) {
    final jsList = <JSUint8Array>[
      for (final b in attachmentBytes) b.toJS,
    ].toJS;
    final resObj =
        await _composePdfBinary(basePdf.toJS, metadataJson.toJS, jsList).toDart;
    final okProp = resObj.getProperty<JSAny?>('ok'.toJS);
    final isOk = okProp.isA<JSBoolean>() && (okProp as JSBoolean).toDart;
    if (!isOk) {
      final errProp = resObj.getProperty<JSAny?>('error'.toJS);
      return (
        ok: false,
        pdfBytes: null,
        resultsJson: null,
        error: errProp.isA<JSString>()
            ? (errProp as JSString).toDart
            : 'Falha na composição binária do PDF.',
      );
    }
    final bytesProp = resObj.getProperty<JSAny?>('pdfBytes'.toJS);
    final resJsonProp = resObj.getProperty<JSAny?>('resultsJson'.toJS);
    final outBytes =
        bytesProp.isA<JSUint8Array>() ? (bytesProp as JSUint8Array).toDart : null;
    final outResultsJson =
        resJsonProp.isA<JSString>() ? (resJsonProp as JSString).toDart : '[]';
    return (
      ok: outBytes != null,
      pdfBytes: outBytes,
      resultsJson: outResultsJson,
      error: outBytes == null ? 'Bytes finais do PDF ausentes.' : null,
    );
  }

  // Fallback para ponte legada caso o script antigo ainda esteja em memoria
  final decodedMeta = jsonDecode(metadataJson) as Map<String, dynamic>;
  final rawAtts =
      (decodedMeta['attachments'] as List<dynamic>? ?? const <dynamic>[]);
  final legacyAtts = <Map<String, dynamic>>[];
  for (var i = 0; i < rawAtts.length; i++) {
    final m = Map<String, dynamic>.from(rawAtts[i] as Map);
    if (i < attachmentBytes.length) {
      m['bytesBase64'] = base64Encode(attachmentBytes[i]);
    }
    legacyAtts.add(m);
  }
  final legacyResp = jsonDecode(
    await composeNotaSapPdf(
      jsonEncode({
        ...decodedMeta,
        'basePdfBase64': base64Encode(basePdf),
        'attachments': legacyAtts,
      }),
    ),
  ) as Map<String, dynamic>;

  if (legacyResp['ok'] == true && legacyResp['pdfBase64'] is String) {
    return (
      ok: true,
      pdfBytes: base64Decode(legacyResp['pdfBase64'] as String),
      resultsJson: jsonEncode(legacyResp['results'] ?? const []),
      error: null,
    );
  }
  return (
    ok: false,
    pdfBytes: null,
    resultsJson: null,
    error: legacyResp['error']?.toString() ?? 'Falha ao compor PDF.',
  );
}

Future<String> extractNotaSapVideoFrame(String payload) async =>
    (await _extractVideoFrame(payload.toJS).toDart).toDart;
