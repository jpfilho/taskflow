import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chamadas = <http.Request>[];
  var falhar = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'consulta-paginada-iw41-apenas-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        chamadas.add(request);
        if (falhar) {
          return http.Response(
            '{"message":"timeout fictício","code":"57014"}',
            500,
            headers: const {'content-type': 'application/json'},
            request: request,
          );
        }
        return http.Response(
          jsonEncode([
            {'confirmacao': '100010', 'ordem': '400010', 'tipo': 'PM01'},
            {'confirmacao': '100009', 'ordem': '400009', 'tipo': 'PM02'},
          ]),
          206,
          headers: const {
            'content-type': 'application/json',
            'content-range': '50-51/1764',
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
    'IW41 devolve uma página e a contagem exata em uma única consulta',
    () async {
      final pagina = await ConfirmacaoSapService().getPagina(
        search: 'compressor',
        filters: {
          'tipo': {'PM01', 'PM02'},
          'centro_trabalho': 'Base fictícia',
        },
        page: 1,
      );

      final chamada = chamadas.single;
      final params = chamada.url.queryParameters;
      expect(chamada.method, 'GET');
      expect(chamada.url.path, '/rest/v1/confirmacao_sap');
      expect(chamada.headers['Prefer'], contains('count=exact'));
      expect(params['offset'], '50');
      expect(params['limit'], '50');
      expect(params['order'], 'confirmacao.desc.nullslast');
      expect(params['tipo'], 'in.("PM01","PM02")');
      expect(params['centro_trabalho'], 'eq.Base fictícia');
      expect(params['or'], contains('texto_breve.ilike.%compressor%'));
      expect(pagina.itens.map((item) => item.confirmacao), [
        '100010',
        '100009',
      ]);
      expect(pagina.total, 1764);
    },
  );

  test('IW41 preserva o timeout do servidor para a interface', () async {
    falhar = true;
    final timeout = isA<PostgrestException>().having(
      (erro) => erro.code,
      'código',
      '57014',
    );
    final service = ConfirmacaoSapService();
    await expectLater(
      service.getPagina(search: 'compressor'),
      throwsA(timeout),
    );
    await expectLater(service.getDistinctValues('tipo'), throwsA(timeout));
    expect(chamadas, hasLength(2));
  });
}
