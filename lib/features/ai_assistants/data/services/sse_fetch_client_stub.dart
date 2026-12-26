import 'dart:convert';
import 'package:http/http.dart' as http;

/// Implementacao IO / Testes usando [http.Client.send] (streaming real via socket nativo).
Stream<String> postSseLineStream({
  required Uri url,
  required Map<String, String> headers,
  required String jsonBody,
  http.Client? injectedClient,
}) async* {
  final client = injectedClient ?? http.Client();
  final shouldClose = injectedClient == null;
  try {
    final request = http.Request('POST', url);
    request.headers.addAll(headers);
    request.body = jsonBody;

    final response =
        await client.send(request).timeout(const Duration(seconds: 95));

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      String msg = 'Erro no Gateway IA (HTTP ${response.statusCode}).';
      try {
        final parsed = jsonDecode(errBody) as Map<String, dynamic>;
        if (parsed['message'] != null) {
          msg = parsed['message'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }

    yield* response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter());
  } finally {
    if (shouldClose) client.close();
  }
}
