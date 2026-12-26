import 'dart:typed_data';

typedef WebPdfBinaryComposeResult = ({
  bool ok,
  Uint8List? pdfBytes,
  String? resultsJson,
  String? error,
});

Future<String> composeNotaSapPdf(String payload) =>
    Future.error(UnsupportedError('Composição Web indisponível.'));

Future<WebPdfBinaryComposeResult> composeNotaSapPdfBinary({
  required Uint8List basePdf,
  required String metadataJson,
  required List<Uint8List> attachmentBytes,
}) =>
    Future.error(UnsupportedError('Composição binária Web indisponível.'));

Future<String> extractNotaSapVideoFrame(String payload) async =>
    '{"ok":false}';
