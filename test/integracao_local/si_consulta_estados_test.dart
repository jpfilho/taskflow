import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/services/si_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var falhar = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'consulta-si-apenas-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/rest/v1/sis_com_local');
        return http.Response(
          falhar ? '{"message":"consulta fictícia indisponível","code":"57014"}' : '[]',
          falhar ? 500 : 200,
          headers: const {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });

  test('consulta paginada de SIs distingue retorno vazio de falha HTTP', () async {
    final service = SIService();
    expect(await service.getAllSIs(limit: 50, offset: 0), isEmpty);
    expect(await service.contarSIs(), 0);

    falhar = true;
    final timeout = isA<PostgrestException>()
        .having((erro) => erro.code, 'código', '57014');
    await expectLater(service.getAllSIs(limit: 50, offset: 0), throwsA(timeout));
    await expectLater(service.contarSIs(), throwsA(timeout));
    expect(await service.getAllSIs(), isEmpty);
    expect(await service.getAllSIs(limit: 1000), isEmpty);
  });
}
