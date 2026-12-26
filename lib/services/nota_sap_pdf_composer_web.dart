import 'dart:js_interop';

@JS('taskflowPdfComposer.composePdf')
external JSPromise<JSString> _composePdf(JSString payload);

@JS('taskflowPdfComposer.extractVideoFrame')
external JSPromise<JSString> _extractVideoFrame(JSString payload);

Future<String> composeNotaSapPdf(String payload) async =>
    (await _composePdf(payload.toJS).toDart).toDart;

Future<String> extractNotaSapVideoFrame(String payload) async =>
    (await _extractVideoFrame(payload.toJS).toDart).toDart;
