import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/services/at_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chamadas = <http.Request>[];
  var falhar = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'consulta-paginada-at-apenas-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        chamadas.add(request);
        if (falhar) {
          return http.Response(
            '{"message":"consulta fictícia indisponível","code":"57014"}',
            500,
            headers: {'content-type': 'application/json'},
          request: request,
          );
        }
        return http.Response(
          jsonEncode([
            {'id': 'at-002', 'autorz_trab': 'AT-FICT-01'},
            {'id': 'at-003', 'autorz_trab': 'AT-FICT-01'},
          ]),
          206,
          headers: {
            'content-type': 'application/json',
            'content-range': '2-3/55',
          },
        request: request,
        );
      }),
    );
  });

  setUp(() {
    chamadas.clear();
    falhar = false;
  });

  test(
    'uma consulta aplica localização, página e contagem na mesma fonte',
    () async {
      final resultado = await ATService().getPaginaATs(
        filtroStatus: ['ENCE'],
        filtroLocal: ['Base de teste'],
        filtroStatusUsuario: ['COMP'],
        dataInicio: DateTime(2026, 12, 1),
        dataFim: DateTime(2026, 12, 31),
        limit: 2,
        offset: 2,
      );

      expect(chamadas, hasLength(1));
      final request = chamadas.single;
      final query = request.url.queryParameters;
      expect(request.method, 'GET');
      expect(request.url.path, '/rest/v1/ats_com_local');
      expect(request.headers['Prefer'], contains('count=exact'));
      expect(
        query['or'],
        '(local.ilike.%Base de teste%,local_instalacao.ilike.%Base de teste%)',
      );
      expect(query['status_sistema'], 'eq.ENCE');
      expect(query['status_usuario'], 'eq.COMP');
      expect(query['data_inicio'], 'gte.2026-12-01');
      expect(query['data_fim'], 'lte.2026-12-31');
      expect(
        query['order'],
        'data_inicio.asc.nullslast,data_fim.asc.nullslast,id.asc.nullslast',
      );
      expect(query['offset'], '2');
      expect(query['limit'], '2');
      expect(resultado.total, 55);
      expect(resultado.itens.map((at) => at.id), ['at-002', 'at-003']);
      expect(resultado.itens.map((at) => at.autorzTrab), [
        'AT-FICT-01',
        'AT-FICT-01',
      ]);
    },
  );

  test('falha da fonte paginada é propagada para o estado de erro', () async {
    falhar = true;
    await expectLater(
      ATService().getPaginaATs(limit: 50, offset: 0),
      throwsA(isA<PostgrestException>()),
    );
    expect(chamadas, hasLength(1));
  });
}
