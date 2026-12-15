import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/supressao_vegetacao_view.dart';

import '../integracao_local/captura_r3.dart';

const String _linhaANome =
    'LT 230 kV Circuito Exemplo Norte-Sul Trecho Operacional A';
const String _linhaBNome =
    'LT 500 kV Interligação Fictícia Leste-Oeste Circuito Duplo B';

List<Map<String, dynamic>> _buildLinhasFixture() => [
  {
    'id': 'lt-ficticia-a',
    'nome': _linhaANome,
    'tensao_kv': 230,
    'uf': 'PA',
    'concessionaria': 'Concessionária Fictícia Norte',
    'segmento': 'Linhas de Transmissao',
  },
  {
    'id': 'lt-ficticia-b',
    'nome': _linhaBNome,
    'tensao_kv': 500,
    'uf': 'MA',
    'concessionaria': 'Concessionária Fictícia Leste',
    'segmento': 'Linhas de Transmissao',
  },
];

List<Map<String, dynamic>> _buildEstruturasFixture() => const [
  {'lt': _linhaANome},
  {'lt': _linhaBNome},
];

List<Map<String, dynamic>> _buildVaosFixture() {
  return List<Map<String, dynamic>>.generate(25, (index) {
    final numero = (index + 1).toString().padLeft(3, '0');
    final isLinhaB = index >= 22;
    final ltNome = isLinhaB ? _linhaBNome : _linhaANome;
    final hasMapeamento = index.isEven;
    return <String, dynamic>{
      'vao_id': 'vao-ficticio-$numero',
      'lt': ltNome,
      'est_codigo': 'EST-$numero',
      'familia': 'AT-230',
      'tipo': 'Suspensão Autoportante',
      'progressiva': '${(index + 1) * 450} m',
      'vao_m': 420 + index,
      'altura_util_m': 32,
      'deflexao': '0°15\'',
      'equipe': 'Equipe Campo Norte $numero',
      'geo_lat': '-1.4558',
      'geo_lon': '-48.4902',
      'numeracao_antiga': 'OLD-$numero',
      'vao_frente_m': 380 + index,
      'vao_largura_m': 40,
      'map_mec_extensao_m': hasMapeamento ? 210 + index : null,
      'map_mec_largura_m': hasMapeamento ? 25 : null,
      'map_man_extensao_m': hasMapeamento ? 95 : null,
      'map_man_largura_m': hasMapeamento ? 15 : null,
      'map_data': hasMapeamento ? '2026-10-15' : null,
      'execucao_mec_data_inicio': '2026-11-01',
      'execucao_mec_data_fim': '2026-11-05',
      'execucao_man_data_inicio': '2026-11-02',
      'execucao_man_data_fim': '2026-11-06',
      'exec_mec_extensao_m': 200,
      'exec_mec_largura_m': 25,
      'exec_mec_data': '2026-11-07',
      'exec_man_extensao_m': 90,
      'exec_man_largura_m': 15,
      'exec_man_data': '2026-11-08',
      'vao_data_conclusao': '2026-11-10',
      'roco_concluido': index.isEven,
      'numeracao_ggt': 'GGT-$numero',
      'mapeamento_ggt': 'MAP-GGT-$numero',
      'codigo_ggt_execucao': 'EXEC-GGT-$numero',
      'descricao_servicos':
          'Supressão seletiva controlada em faixa de servidão fictícia $numero',
      'prioridade': index == 0 ? 'Alta' : 'Média',
      'conferencia_vao': 'OK',
      'pend_manual': 'Sem pendências manuais críticas',
      'pend_mecanizado': 'Acesso liberado',
      'pend_seletivo': 'Área preservada sinalizada',
      'pend_manual_extra': 'Nenhuma',
      'pend_mecanizado_extra': 'Nenhuma',
      'pend_seletivo_extra': 'Nenhuma',
      'pendencias_execucao': 'Sem impedimentos operacionais',
    };
  });
}

class _OfflineSupressaoHttpClient extends http.BaseClient {
  List<Map<String, dynamic>> linhasFixture = _buildLinhasFixture();
  List<Map<String, dynamic>> estruturasFixture = _buildEstruturasFixture();
  List<Map<String, dynamic>> vaosFixture = _buildVaosFixture();

  int linhasRequests = 0;
  int estruturasRequests = 0;
  int vaosRequests = 0;
  Future<void> Function(String?)? aguardarVaos;
  bool falharConsultaVaos = false;
  final List<String> writeRequests = [];

  void resetCounters() {
    linhasRequests = 0;
    estruturasRequests = 0;
    vaosRequests = 0;
    aguardarVaos = null;
    falharConsultaVaos = false;
    vaosFixture = _buildVaosFixture();
    writeRequests.clear();
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final method = request.method.toUpperCase();
    if (method != 'GET' && method != 'HEAD') {
      writeRequests.add('$method ${request.url}');
      return _jsonResponse(
        {'error': 'Escrita bloqueada em teste offline'},
        statusCode: 405,
        request: request,
      );
    }

    final path = request.url.path;
    if (path.endsWith('/linhas_transmissao')) {
      linhasRequests++;
      return _jsonResponse(linhasFixture, request: request);
    }
    if (path.endsWith('/estruturas')) {
      estruturasRequests++;
      return _jsonResponse(estruturasFixture, request: request);
    }
    if (path.endsWith('/vw_mapeamento_completo')) {
      vaosRequests++;
      final ltParam = request.url.queryParameters['lt'];
      await aguardarVaos?.call(ltParam);
      if (falharConsultaVaos) {
        return _jsonResponse(
          {'code': 'consulta_teste', 'message': 'Falha da consulta fictícia'},
          statusCode: 400,
          request: request,
        );
      }
      Iterable<Map<String, dynamic>> rows = vaosFixture;
      if (ltParam != null && ltParam.isNotEmpty) {
        var term = ltParam;
        if (term.toLowerCase().startsWith('ilike.')) {
          term = term.substring(6);
        }
        term = term.replaceAll('%', '').replaceAll('*', '').trim().toLowerCase();
        if (term.isNotEmpty) {
          rows = rows.where(
            (row) => (row['lt'] ?? '').toString().toLowerCase().contains(term),
          );
        }
      }
      return _jsonResponse(rows.toList(), request: request);
    }

    return _jsonResponse(const <dynamic>[], request: request);
  }

  http.StreamedResponse _jsonResponse(
    Object payload, {
    int statusCode = 200,
    required http.BaseRequest request,
  }) {
    final bytes = utf8.encode(jsonEncode(payload));
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([bytes]),
      statusCode,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }
}

final _OfflineSupressaoHttpClient _offlineHttpClient =
    _OfflineSupressaoHttpClient();

Future<void> _garantirSupabaseOffline() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channelName in const [
    'com.llfbandit.app_links/messages',
    'com.llfbandit.app_links/events',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(channelName),
      (_) async => null,
    );
  }
  try {
    await Supabase.instance.dispose();
  } catch (_) {
    // Ainda não inicializado neste isolate
  }
  await Supabase.initialize(
    url: 'http://offline.supressao.local',
    anonKey: 'offline-anon-key-supressao-test',
    httpClient: _offlineHttpClient,
  );
}

void _configurarViewport(WidgetTester tester, Size viewportSize) {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _aguardarEstado(
  WidgetTester tester, {
  required bool Function() condicao,
  required String descricao,
  int maxPassos = 40,
}) async {
  for (int passo = 0; passo < maxPassos; passo++) {
    await tester.pump();
    if (condicao()) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (condicao()) {
      return;
    }
  }
  fail('Estado esperado não atingido ($descricao) após $maxPassos passos.');
}

Future<void> _pumpSupressaoView(
  WidgetTester tester, {
  required Size viewportSize,
  required ThemeData theme,
  double textScale = 1.0,
}) async {
  _configurarViewport(tester, viewportSize);
  final linhasAntes = _offlineHttpClient.linhasRequests;
  final estruturasAntes = _offlineHttpClient.estruturasRequests;

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: const bool.fromEnvironment('TASKFLOW_CAPTURAS_R3')
          ? theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
              primaryTextTheme: theme.primaryTextTheme.apply(
                fontFamily: 'Roboto',
              ),
              appBarTheme: theme.appBarTheme.copyWith(
                titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
                  fontFamily: 'Roboto',
                ),
              ),
            )
          : theme,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: SupressaoVegetacaoView(key: UniqueKey()),
    ),
  );
  await _aguardarEstado(
    tester,
    condicao: () =>
        _offlineHttpClient.linhasRequests > linhasAntes &&
        _offlineHttpClient.estruturasRequests > estruturasAntes &&
        find.byType(LinearProgressIndicator).evaluate().isEmpty &&
        find.byType(DropdownButtonFormField<String>).evaluate().isNotEmpty,
    descricao: 'carga inicial de linhas fictícias sem LinearProgressIndicator',
  );
}

Future<void> _tapVisivel(
  WidgetTester tester,
  Finder finder, {
  bool aguardarAnimacao = true,
}) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  if (aguardarAnimacao) {
    await tester.pump(const Duration(milliseconds: 320));
  }
}

Future<void> _atualizarTabelaEAguardar(
  WidgetTester tester, {
  String estEsperado = 'EST-001',
  String paginaEsperada = 'Página 1 de 2',
}) async {
  final vaosAntes = _offlineHttpClient.vaosRequests;
  await _tapVisivel(
    tester,
    find.text('Atualizar'),
    aguardarAnimacao: false,
  );
  await _aguardarEstado(
    tester,
    condicao: () =>
        _offlineHttpClient.vaosRequests > vaosAntes &&
        find.byType(CircularProgressIndicator).evaluate().isEmpty &&
        find.text(estEsperado).evaluate().isNotEmpty &&
        find.text(paginaEsperada).evaluate().isNotEmpty,
    descricao:
        'Atualizar tabela carregando $estEsperado ($paginaEsperada) sem spinner',
  );
}

void main() {
  setUpAll(_garantirSupabaseOffline);

  setUp(() {
    _offlineHttpClient.resetCounters();
  });

  group('Supressão de Vegetação — Tema Claro', () {
    testWidgets(
      'Importar: Selecionar Importar valida sem chamar picker real e adapta layout em 320×640/200% e 1440×900/100%',
      (tester) async {
        // Estado compacto com texto ampliado (320×640 / 200%)
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(320, 640),
          theme: TaskFlowTheme.light(),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);
        expect(_offlineHttpClient.linhasRequests, greaterThanOrEqualTo(1));

        expect(find.text('Importar mapeamento (XLSX)'), findsOneWidget);
        expect(find.text('Linha de Transmissão *'), findsOneWidget);
        expect(find.text('Tensão (kV) opcional'), findsOneWidget);
        expect(find.text('UF (opcional)'), findsOneWidget);
        expect(find.text('Concessionária (opcional)'), findsOneWidget);

        // Cabeçalho e seletor dentro da largura do viewport 320px
        final headerRect = tester.getRect(
          find.text('Importar mapeamento (XLSX)'),
        );
        expect(headerRect.left, greaterThanOrEqualTo(0));
        expect(headerRect.right, lessThanOrEqualTo(320));

        final dropdownFinder = find.byType(DropdownButtonFormField<String>);
        final dropdownRect = tester.getRect(dropdownFinder);
        expect(dropdownRect.right, lessThanOrEqualTo(320));

        // Campos opcionais empilhados verticalmente em 320/200%
        final tensaoRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Tensão (kV) opcional'),
        );
        final ufRect = tester.getRect(
          find.widgetWithText(TextFormField, 'UF (opcional)'),
        );
        final concRect = tester.getRect(
          find.widgetWithText(TextFormField, 'Concessionária (opcional)'),
        );
        expect(tensaoRect.bottom, lessThanOrEqualTo(ufRect.top));
        expect(ufRect.bottom, lessThanOrEqualTo(concRect.top));

        // Acionar "Selecionar e importar XLSX" sem linha selecionada dispara validação sem chamar picker real
        final importarBtn = find.text('Selecionar e importar XLSX');
        expect(importarBtn, findsOneWidget);
        await _tapVisivel(tester, importarBtn);

        expect(
          find.text('Selecione ou informe o nome da linha'),
          findsAtLeastNWidgets(1),
        );
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);

        // Seleciona linha fictícia no dropdown sem overflow (sem acionar picker)
        final dropdownButton = find.descendant(
          of: dropdownFinder,
          matching: find.byType(DropdownButton<String>),
        );
        await _tapVisivel(tester, dropdownButton);
        await tester.tap(find.text(_linhaANome).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 320));
        expect(find.text(_linhaANome), findsWidgets);
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);

        // Apresentação familiar no desktop 1440×900/100%: campos opcionais lado a lado
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
        );
        expect(tester.takeException(), isNull);

        final tensaoDesktop = tester.getRect(
          find.widgetWithText(TextFormField, 'Tensão (kV) opcional'),
        );
        final ufDesktop = tester.getRect(
          find.widgetWithText(TextFormField, 'UF (opcional)'),
        );
        final concDesktop = tester.getRect(
          find.widgetWithText(TextFormField, 'Concessionária (opcional)'),
        );
        expect(tensaoDesktop.right, lessThanOrEqualTo(ufDesktop.left));
        expect(ufDesktop.right, lessThanOrEqualTo(concDesktop.left));
      },
    );

    testWidgets(
      'Tabela desktop 1440×900/100%: Atualizar, Mostrar/Ocultar grupos, paginação e filtro por linha',
      (tester) async {
        await prepararCapturaR3(tester);
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
        );

        await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
        expect(find.text('Vãos importados (todos da linha)'), findsOneWidget);
        expect(find.text('Vãos ainda não carregados'), findsOneWidget);
        expect(find.text('Nenhum vão encontrado.'), findsNothing);
        expect(_offlineHttpClient.vaosRequests, 0);
        await capturarR3(tester, 'vaos-antes-da-consulta', pasta: 'r8');

        // Exportar desabilitado antes de carregar vãos
        final exportBtnVazio = tester.widget<FilledButton>(
          find.ancestor(
            of: find.text('Exportar XLSX'),
            matching: find.byWidgetPredicate((w) => w is FilledButton),
          ),
        );
        expect(exportBtnVazio.onPressed, isNull);

        // Carrega vãos fictícios via Atualizar
        await _atualizarTabelaEAguardar(tester);
        expect(_offlineHttpClient.vaosRequests, equals(1));
        expect(find.text('25 vãos carregados'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsOneWidget);
        expect(find.text('EST-001'), findsOneWidget);
        expect(find.text('EST-021'), findsNothing);

        // Desktop mantém split-pane sem banner de rolagem compacta e cabeçalho em linha única
        expect(
          find.text('Deslize horizontalmente para acessar todas as colunas'),
          findsNothing,
        );
        final titleRect = tester.getRect(
          find.text('Vãos importados (todos da linha)'),
        );
        final refreshRect = tester.getRect(find.text('Atualizar'));
        expect(titleRect.right, lessThanOrEqualTo(refreshRect.left));

        // Alvo Mostrar/Ocultar colunas nos grupos colapsáveis
        expect(find.byTooltip('Ocultar colunas'), findsNWidgets(6));
        expect(find.byTooltip('Mostrar colunas'), findsNothing);

        await _tapVisivel(tester, find.byTooltip('Ocultar colunas').first);
        expect(find.byTooltip('Ocultar colunas'), findsNWidgets(5));
        expect(find.byTooltip('Mostrar colunas'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _tapVisivel(tester, find.byTooltip('Mostrar colunas').first);
        expect(find.byTooltip('Ocultar colunas'), findsNWidgets(6));
        expect(find.byTooltip('Mostrar colunas'), findsNothing);
        expect(tester.takeException(), isNull);

        // Paginação: avança para página 2 e volta para página 1
        await _tapVisivel(tester, find.byTooltip('Próxima página'));
        expect(find.text('Página 2 de 2'), findsOneWidget);
        expect(find.text('EST-021'), findsOneWidget);
        expect(find.text('EST-001'), findsNothing);

        await _tapVisivel(tester, find.byTooltip('Página anterior'));
        expect(find.text('Página 1 de 2'), findsOneWidget);
        expect(find.text('EST-001'), findsOneWidget);

        // Filtro por linha filtra os vãos e reseta paginação
        final vaosAntesFiltro = _offlineHttpClient.vaosRequests;
        final filtroDropdown = find.descendant(
          of: find.byType(DropdownButtonFormField<String>),
          matching: find.byType(DropdownButton<String>),
        );
        await _tapVisivel(tester, filtroDropdown);
        await tester.tap(find.text(_linhaBNome).last);
        await tester.pump();
        await _aguardarEstado(
          tester,
          condicao: () =>
              _offlineHttpClient.vaosRequests > vaosAntesFiltro &&
              find.byType(CircularProgressIndicator).evaluate().isEmpty &&
              find.text('EST-023').evaluate().isNotEmpty &&
              find.text('Página 1 de 1').evaluate().isNotEmpty,
          descricao:
              'filtro por linha $_linhaBNome carregando EST-023 sem spinner',
        );
        await tester.pump(const Duration(milliseconds: 320));

        expect(_offlineHttpClient.vaosRequests, equals(2));
        expect(find.text('3 vãos carregados'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(find.text('EST-023'), findsOneWidget);
        expect(find.text('EST-001'), findsNothing);
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Tabela distingue carga, vazio e falha no celular e permite tentar novamente',
      (tester) async {
        await prepararCapturaR3(tester);
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(390, 844),
          theme: TaskFlowTheme.light(),
        );
        await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
        expect(find.text('Vãos ainda não carregados'), findsOneWidget);
        await capturarR3(tester, 'vaos-antes-da-consulta', pasta: 'r8');

        final primeiraConsulta = Completer<void>();
        _offlineHttpClient.aguardarVaos = (_) => primeiraConsulta.future;
        _offlineHttpClient.vaosFixture = [];
        await _tapVisivel(tester, find.text('Atualizar'));
        expect(find.text('Carregando vãos...'), findsOneWidget);
        expect(find.text('Nenhum vão encontrado.'), findsNothing);
        await capturarR3(tester, 'vaos-carregando', pasta: 'r8');
        primeiraConsulta.complete();
        await _aguardarEstado(
          tester,
          condicao: () => find.text('Nenhum vão encontrado.').evaluate().isNotEmpty,
          descricao: 'resposta vazia da primeira consulta',
        );

        _offlineHttpClient.falharConsultaVaos = true;
        await _tapVisivel(tester, find.text('Atualizar'));
        await _aguardarEstado(
          tester,
          condicao: () => find.text('Tentar novamente').evaluate().isNotEmpty,
          descricao: 'falha de consulta e botão para tentar novamente',
        );
        expect(find.text('Nenhum vão encontrado.'), findsNothing);
        await capturarR3(tester, 'vaos-falha-na-consulta', pasta: 'r8');

        _offlineHttpClient.falharConsultaVaos = false;
        _offlineHttpClient.vaosFixture = _buildVaosFixture();
        await _tapVisivel(tester, find.text('Tentar novamente'));
        await _aguardarEstado(
          tester,
          condicao: () => find.text('EST-001').evaluate().isNotEmpty,
          descricao: 'nova tentativa recupera a tabela',
        );
        expect(_offlineHttpClient.vaosRequests, 3);
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Tabela ignora respostas de filtros anteriores e de consulta após descartar a tela',
      (tester) async {
        await prepararCapturaR3(tester);
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
        );
        await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
        final primeiraConsulta = Completer<void>();
        _offlineHttpClient.aguardarVaos =
            (lt) async {
              if (lt == null) await primeiraConsulta.future;
            };
        await _tapVisivel(tester, find.text('Atualizar'));
        expect(find.text('Carregando vãos...'), findsOneWidget);

        await _tapVisivel(tester, find.byType(DropdownButton<String>));
        await tester.tap(find.text(_linhaBNome).last);
        await _aguardarEstado(
          tester,
          condicao: () => find.text('EST-023').evaluate().isNotEmpty,
          descricao: 'linha B carregada antes da solicitação geral',
        );
        primeiraConsulta.complete();
        await tester.pumpAndSettle();
        expect(find.text('EST-023'), findsOneWidget);
        expect(find.text('EST-001'), findsNothing);
        expect(find.text('3 vãos carregados'), findsOneWidget);
        await capturarR3(tester, 'vaos-consulta-concluida', pasta: 'r9');

        final terceiraConsulta = Completer<void>();
        _offlineHttpClient.aguardarVaos = (_) => terceiraConsulta.future;
        await _tapVisivel(tester, find.text('Atualizar'));
        expect(_offlineHttpClient.vaosRequests, 3);
        expect(find.text('Carregando vãos...'), findsOneWidget);
        expect(find.text('3 vãos carregados'), findsNothing);
        await capturarR3(tester, 'vaos-nova-consulta', pasta: 'r9');
        await tester.pumpWidget(const SizedBox.shrink());
        terceiraConsulta.complete();
        await tester.pumpAndSettle();
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Visualizar e Editar (sem confirmação de escrita) a partir da tabela no tema Claro',
      (tester) async {
        await _pumpSupressaoView(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
        );

        await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
        await _atualizarTabelaEAguardar(tester);

        // Alvo Visualizar: abre diálogo Claro de detalhe e fecha
        await _tapVisivel(tester, find.byTooltip('Visualizar').first);
        final detalheFinder = find.byType(Dialog);
        expect(detalheFinder, findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        Finder inDetalhe(Finder matching) =>
            find.descendant(of: detalheFinder, matching: matching);
        expect(inDetalhe(find.text('Vão EST-001')), findsOneWidget);
        expect(inDetalhe(find.text('Linha: $_linhaANome')), findsOneWidget);

        // Seção "Estrutura" (título no cabeçalho com ícone) e campo "Estrutura" (est_codigo)
        final cabecalhoSecaoEstrutura = find.ancestor(
          of: inDetalhe(find.byIcon(Icons.electrical_services_outlined)),
          matching: find.byType(Row),
        );
        expect(cabecalhoSecaoEstrutura, findsOneWidget);
        expect(
          find.descendant(
            of: cabecalhoSecaoEstrutura,
            matching: find.text('Estrutura'),
          ),
          findsOneWidget,
        );

        final campoEstrutura = find.ancestor(
          of: inDetalhe(find.text('EST-001')),
          matching: find.byType(Row),
        );
        expect(campoEstrutura, findsOneWidget);
        expect(
          find.descendant(of: campoEstrutura, matching: find.text('Estrutura')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: campoEstrutura, matching: find.text('EST-001')),
          findsOneWidget,
        );

        // Seção "Mapeamento" validada pelo mesmo padrão de cabeçalho de seção
        final cabecalhoSecaoMapeamento = find.ancestor(
          of: inDetalhe(find.byIcon(Icons.forest_outlined)),
          matching: find.byType(Row),
        );
        expect(cabecalhoSecaoMapeamento, findsOneWidget);
        expect(
          find.descendant(
            of: cabecalhoSecaoMapeamento,
            matching: find.text('Mapeamento'),
          ),
          findsOneWidget,
        );
        expect(inDetalhe(find.text('Mapeamento')), findsOneWidget);
        expect(inDetalhe(find.text('Roço concluído')), findsOneWidget);

        await _tapVisivel(tester, inDetalhe(find.text('Fechar')));
        expect(detalheFinder, findsNothing);

        // Alvo Editar: abre diálogo Claro de edição, interage e cancela sem confirmar escrita
        await _tapVisivel(tester, find.byTooltip('Editar / Mapear').first);
        final editarFinder = find.byType(Dialog);
        expect(editarFinder, findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        Finder inEditar(Finder matching) =>
            find.descendant(of: editarFinder, matching: matching);
        expect(inEditar(find.text('Editar Vão')), findsOneWidget);
        expect(inEditar(find.text('Roço concluído')), findsOneWidget);
        expect(inEditar(find.text('Data do mapeamento')), findsOneWidget);
        expect(inEditar(find.text('Salvar')), findsOneWidget);

        await _tapVisivel(tester, inEditar(find.byType(SwitchListTile)));
        await _tapVisivel(tester, inEditar(find.text('Cancelar')));

        expect(editarFinder, findsNothing);
        expect(find.text('Editar Vão'), findsNothing);
        expect(_offlineHttpClient.writeRequests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    for (final scenario in const [
      (size: Size(320, 640), scale: 2.0, label: '320×640/200%'),
      (size: Size(390, 844), scale: 1.6, label: '390×844/160%'),
      (size: Size(768, 900), scale: 1.6, label: '768×900/160%'),
    ]) {
      testWidgets(
        'Estado compacto ${scenario.label}: Tabela, filtro, Visualizar e Editar (cancelado) sem overflow',
        (tester) async {
          await _pumpSupressaoView(
            tester,
            viewportSize: scenario.size,
            theme: TaskFlowTheme.light(),
            textScale: scenario.scale,
          );
          expect(tester.takeException(), isNull);

          await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
          await _atualizarTabelaEAguardar(tester);
          expect(tester.takeException(), isNull);

          // Modo compacto ativa rolagem horizontal unificada com indicação e paginação sem estouro
          expect(
            find.text('Deslize horizontalmente para acessar todas as colunas'),
            findsOneWidget,
          );
          expect(find.text('Página 1 de 2'), findsOneWidget);

          final tituloRect = tester.getRect(
            find.text('Vãos importados (todos da linha)'),
          );
          expect(tituloRect.right, lessThanOrEqualTo(scenario.size.width));

          final filtroRect = tester.getRect(
            find.byType(DropdownButtonFormField<String>),
          );
          expect(filtroRect.right, lessThanOrEqualTo(scenario.size.width));

          // Alvo Visualizar no cenário compacto
          await _tapVisivel(tester, find.byTooltip('Visualizar').first);
          final detalheDialog = find.byType(Dialog);
          expect(detalheDialog, findsOneWidget);
          final detalheRect = tester.getRect(detalheDialog);
          expect(detalheRect.left, greaterThanOrEqualTo(0));
          expect(detalheRect.right, lessThanOrEqualTo(scenario.size.width));
          expect(detalheRect.top, greaterThanOrEqualTo(0));
          expect(detalheRect.bottom, lessThanOrEqualTo(scenario.size.height));
          expect(
            find.descendant(
              of: detalheDialog,
              matching: find.text('Vão EST-001'),
            ),
            findsOneWidget,
          );

          await tester.tap(
            find.descendant(of: detalheDialog, matching: find.text('Fechar')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 320));
          expect(detalheDialog, findsNothing);

          // Alvo Editar no cenário compacto (fecha com Cancelar, sem escrita)
          await _tapVisivel(tester, find.byTooltip('Editar / Mapear').first);
          final editarDialog = find.byType(Dialog);
          expect(editarDialog, findsOneWidget);
          final editarRect = tester.getRect(editarDialog);
          expect(editarRect.left, greaterThanOrEqualTo(0));
          expect(editarRect.right, lessThanOrEqualTo(scenario.size.width));
          expect(editarRect.top, greaterThanOrEqualTo(0));
          expect(editarRect.bottom, lessThanOrEqualTo(scenario.size.height));
          expect(
            find.descendant(
              of: editarDialog,
              matching: find.text('Editar Vão'),
            ),
            findsOneWidget,
          );

          await tester.tap(
            find.descendant(of: editarDialog, matching: find.text('Cancelar')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 320));
          expect(editarDialog, findsNothing);
          expect(_offlineHttpClient.writeRequests, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'Preserva layout legado nos temas Escuro e AXIA',
      (tester) async {
        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          await _pumpSupressaoView(
            tester,
            viewportSize: const Size(1440, 900),
            theme: theme,
            textScale: 1.0,
          );
          expect(tester.takeException(), isNull);

          // Subtítulo exclusivo do Claro não aparece em Escuro/AXIA
          expect(
            find.text(
              'Selecione a linha de transmissão e importe a planilha de vãos.',
            ),
            findsNothing,
          );

          await _tapVisivel(tester, find.widgetWithText(ChoiceChip, 'Tabela'));
          await _atualizarTabelaEAguardar(tester);

          expect(find.text('25 vãos carregados'), findsNothing);
          expect(find.text('Página 1 de 2'), findsOneWidget);

          // Diálogos legados continuam sendo AlertDialog
          await _tapVisivel(tester, find.byTooltip('Visualizar').first);
          final legacyDetalhe = find.byType(AlertDialog);
          expect(legacyDetalhe, findsOneWidget);
          await _tapVisivel(
            tester,
            find.descendant(of: legacyDetalhe, matching: find.text('Fechar')),
          );

          await _tapVisivel(tester, find.byTooltip('Editar / Mapear').first);
          final legacyEditar = find.byType(AlertDialog);
          expect(legacyEditar, findsOneWidget);
          await _tapVisivel(
            tester,
            find.descendant(of: legacyEditar, matching: find.text('Cancelar')),
          );

          expect(_offlineHttpClient.writeRequests, isEmpty);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
