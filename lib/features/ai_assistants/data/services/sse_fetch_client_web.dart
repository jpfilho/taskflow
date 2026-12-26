import 'dart:convert';
import 'dart:js_interop';
import 'package:http/http.dart' as http;
import 'sse_fetch_client_stub.dart' as fallback_io;

@JS('fetch')
external JSPromise<_JsFetchResponse> _jsFetch(
  JSString url,
  _JsFetchInit init,
);

@JS('Headers')
extension type _JsHeaders._(JSObject _) implements JSObject {
  external factory _JsHeaders();
  external void append(JSString name, JSString value);
}

extension type _JsFetchInit._(JSObject _) implements JSObject {
  external factory _JsFetchInit({
    JSString method,
    _JsHeaders headers,
    JSString body,
  });
}

extension type _JsFetchResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external _JsReadableStream? get body;
  external JSPromise<JSString> text();
}

extension type _JsReadableStream._(JSObject _) implements JSObject {
  external _JsStreamReader getReader();
}

extension type _JsStreamReader._(JSObject _) implements JSObject {
  external JSPromise<_JsReadChunk> read();
  external void releaseLock();
}

extension type _JsReadChunk._(JSObject _) implements JSObject {
  external bool get done;
  external JSUint8Array? get value;
}

/// Implementacao Flutter Web usando `fetch()` + `ReadableStream.getReader()` via `dart:js_interop`
/// para streaming real token a token sem o buffer completo do XMLHttpRequest (`BrowserClient`).
Stream<String> postSseLineStream({
  required Uri url,
  required Map<String, String> headers,
  required String jsonBody,
  http.Client? injectedClient,
}) async* {
  if (injectedClient != null) {
    yield* fallback_io.postSseLineStream(
      url: url,
      headers: headers,
      jsonBody: jsonBody,
      injectedClient: injectedClient,
    );
    return;
  }

  final jsHeaders = _JsHeaders();
  headers.forEach((key, value) {
    jsHeaders.append(key.toJS, value.toJS);
  });

  final init = _JsFetchInit(
    method: 'POST'.toJS,
    headers: jsHeaders,
    body: jsonBody.toJS,
  );

  final response = await _jsFetch(url.toString().toJS, init).toDart;
  if (!response.ok) {
    final errText = (await response.text().toDart).toDart;
    String msg = 'Erro no Gateway IA (HTTP ${response.status}).';
    try {
      final parsed = jsonDecode(errText) as Map<String, dynamic>;
      if (parsed['message'] != null) {
        msg = parsed['message'].toString();
      }
    } catch (_) {}
    throw Exception(msg);
  }

  final bodyStream = response.body;
  if (bodyStream == null) {
    final fullText = (await response.text().toDart).toDart;
    for (final line in const LineSplitter().convert(fullText)) {
      yield line;
    }
    return;
  }

  final reader = bodyStream.getReader();
  String buffer = '';

  try {
    while (true) {
      final chunkResult = await reader.read().toDart;
      if (chunkResult.done) break;
      final jsVal = chunkResult.value;
      if (jsVal != null) {
        final bytes = jsVal.toDart;
        buffer += utf8.decode(bytes, allowMalformed: true);
        int nl = buffer.indexOf('\n');
        while (nl != -1) {
          final line = buffer.substring(0, nl);
          buffer = buffer.substring(nl + 1);
          yield line;
          nl = buffer.indexOf('\n');
        }
      }
    }
    if (buffer.trim().isNotEmpty) {
      yield buffer;
    }
  } finally {
    try {
      reader.releaseLock();
    } catch (_) {}
  }
}
