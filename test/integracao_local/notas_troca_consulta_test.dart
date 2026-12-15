import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/widgets/notas_sap_view.dart';

import 'captura_r3.dart';

List<NotaSAP> notas(int quantidade, String tipo) => List.generate(quantidade, (i) => NotaSAP(
  id: 'visual-$tipo-$i',
  nota: tipo == 'ABER' ? '21000$i' : '31000$i',
  descricao: 'Inspeção fictícia',
  statusSistema: tipo,
  conclusaoDesejada: DateTime(2026, 6, 21),
));

class _ConsultasControladas extends NotaSAPService {
  _ConsultasControladas(this.consultar);
  final Future<List<NotaSAP>> Function(String?) consultar;

  @override
  Future<List<NotaSAP>> getAllNotas({
    String? filtroTipoNota, List<String>? filtroLocais, List<String>? filtroSalas,
    List<String>? filtroTipos, List<String>? filtroNotas, List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario, List<String>? filtroResponsaveis,
    List<String>? filtroGPMs, int? limit, int? offset,
    bool propagarErro = false,
  }) => consultar(filtroTipoNota);

  @override
  Future<Map<String, List<Map<String, dynamic>>>> carregarMapaVinculosTarefas({
    bool forceRefresh = false,
  }) async => {};

  @override
  Future<Map<String, List<String>>> getValoresFiltros({
    String? filtroTipoNota, List<String>? filtroLocais, List<String>? filtroSalas,
    List<String>? filtroTipos, List<String>? filtroNotas, List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario, List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
  }) async => {};
}

Future<void> abrir(WidgetTester tester, NotaSAPService service) async {
  await prepararCapturaR3(tester);
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final tema = TaskFlowTheme.light();
  await tester.pumpWidget(MaterialApp(
    theme: const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')
      ? tema.copyWith(
          textTheme: tema.textTheme.apply(fontFamily: 'Roboto'),
          primaryTextTheme: tema.primaryTextTheme.apply(fontFamily: 'Roboto'),
        )
      : tema,
    home: NotasSAPView(modoVisualizacao: 'tabela', notaSapService: service),
  ));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9', anonKey: 'notas-consulta-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false, detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.method == 'GET' || request.method == 'HEAD') {
          return http.Response('[]', 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('{"message":"Operação bloqueada no teste"}', 403);
      }),
    );
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('trocar Abertas por Concluídas oculta o total e a paginação anteriores', (tester) async {
    final concluidas = Completer<List<NotaSAP>>();
    final service = _ConsultasControladas((tipo) async =>
      tipo == 'concluidas' ? concluidas.future : notas(60, 'ABER'));
    await abrir(tester, service);
    expect(find.text('60 notas'), findsOneWidget);
    expect(find.text('Página 1 de 2'), findsWidgets);

    await tester.tap(find.text('Concluídas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Carregando notas SAP...'), findsOneWidget);
    expect(find.text('60 notas'), findsNothing);
    expect(find.text('Página 1 de 2'), findsNothing);
    expect(find.byTooltip('Próxima página'), findsNothing);
    await capturarR3(tester, 'notas-concluidas-carregando');

    concluidas.complete(notas(1, 'ENCE'));
    await tester.pumpAndSettle();
    expect(find.text('1 nota'), findsOneWidget);
    expect(find.text('Página 1 de 1'), findsOneWidget);
  });

  testWidgets('uma consulta antiga não substitui as notas da aba mais recente', (tester) async {
    final concluidas = Completer<List<NotaSAP>>();
    final retornouAbertas = Completer<List<NotaSAP>>();
    var cargasAbertas = 0;
    final service = _ConsultasControladas((tipo) async {
      if (tipo == 'concluidas') return concluidas.future;
      if (++cargasAbertas == 1) return notas(60, 'ABER');
      return retornouAbertas.future;
    });
    await abrir(tester, service);
    await tester.tap(find.text('Concluídas'));
    await tester.pump();
    await tester.tap(find.text('Abertas'));
    await tester.pump();

    retornouAbertas.complete(notas(3, 'ABER'));
    await tester.pumpAndSettle();
    expect(find.text('3 notas'), findsOneWidget);
    concluidas.complete(notas(1, 'ENCE'));
    await tester.pumpAndSettle();
    expect(find.text('3 notas'), findsOneWidget);
    expect(find.text('1 nota'), findsNothing);
  });

  testWidgets('falha na consulta atual mantém a opção de tentar novamente sem números antigos', (tester) async {
    var tentativas = 0;
    final service = _ConsultasControladas((tipo) async {
      if (tipo != 'concluidas') return notas(60, 'ABER');
      if (++tentativas == 1) throw StateError('Falha de teste');
      return notas(1, 'ENCE');
    });
    await abrir(tester, service);
    await tester.tap(find.text('Concluídas'));
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível carregar as notas'), findsOneWidget);
    expect(find.text('60 notas'), findsNothing);
    expect(find.text('Página 1 de 2'), findsNothing);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('1 nota'), findsOneWidget);
    expect(tentativas, 2);
  });
}
