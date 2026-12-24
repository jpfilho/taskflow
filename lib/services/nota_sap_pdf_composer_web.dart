import 'dart:js_interop';

@JS('taskflowPdfComposer.composePdf')
external JSPromise<JSString> _composePdf(JSString payload);

Future<String> composeNotaSapPdf(String payload) async =>
    (await _composePdf(payload.toJS).toDart).toDart;
