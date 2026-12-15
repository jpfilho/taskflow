import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';
import 'package:task2026/widgets/notas_sap_calendar_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_calendar_view.dart';
import 'package:task2026/widgets/ordem_view.dart';

import '../integracao_local/captura_r3.dart';

/// Calcula razão de contraste WCAG entre duas cores.
double _contrastRatio(Color foreground, Color background) {
  final effectiveFg = foreground.a < 1.0
      ? Color.alphaBlend(foreground, background)
      : foreground;
  final l1 = effectiveFg.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Ordem _criarOrdemFicticia({
  required String id,
  required String numero,
  DateTime? tolerancia,
  DateTime? inicioBase,
  DateTime? fimBase,
  String statusSistema = 'ABER',
  String local = 'SE ALFA',
  String tipo = 'PREV',
}) {
  return Ordem(
    id: id,
    ordem: numero,
    tolerancia: tolerancia,
    inicioBase: inicioBase,
    fimBase: fimBase,
    statusSistema: statusSistema,
    local: local,
    tipo: tipo,
    textoBreve: 'Inspeção preventiva fictícia $numero',
    localInstalacao: 'H-S-ALFA-01',
    gpm: '210',
    createdAt: DateTime(2026, 1, 10),
  );
}

NotaSAP _criarNotaFicticia({
  required String id,
  required String numero,
  DateTime? dataVencimento,
  int? diasRestantes,
  DateTime? criadoEm,
  DateTime? conclusaoDesejada,
  String statusSistema = 'MSPR',
  String local = 'SE ALFA',
  String? tarefaStatus,
  String tipo = 'NM',
  String prioridade = 'Média',
}) {
  return NotaSAP(
    id: id,
    nota: numero,
    tipo: tipo,
    criadoEm: criadoEm ?? DateTime(2025, 11, 1),
    conclusaoDesejada: conclusaoDesejada,
    textPrioridade: prioridade,
    descricao: 'Manutenção fictícia $numero',
    local: local,
    localInstalacao: 'H-S-ALFA-01',
    statusSistema: statusSistema,
    statusUsuario: 'REGI',
    tarefaStatus: tarefaStatus,
    dataVencimento: dataVencimento,
    diasRestantes: diasRestantes,
    gpm: '210',
  );
}

class _FakeNotaSAPServiceEnriquecida extends NotaSAPService {
  final List<NotaSAP> _notasEnriquecidas;
  int getAllNotasCalls = 0;

  _FakeNotaSAPServiceEnriquecida(this._notasEnriquecidas);

  @override
  Future<Map<String, List<Map<String, dynamic>>>> carregarMapaVinculosTarefas({
    bool forceRefresh = false,
  }) async =>
      {};

  @override
  Future<List<NotaSAP>> getAllNotas({
    String? filtroTipoNota,
    List<String>? filtroLocais,
    List<String>? filtroSalas,
    List<String>? filtroTipos,
    List<String>? filtroNotas,
    List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario,
    List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
    int? limit,
    int? offset,
    bool propagarErro = false,
  }) async {
    getAllNotasCalls++;
    return _notasEnriquecidas.where((n) {
      if (filtroTipoNota == 'abertas' && !n.estaAberta) return false;
      if (filtroTipoNota == 'concluidas' && !n.estaConcluida) return false;
      if (filtroLocais != null &&
          filtroLocais.isNotEmpty &&
          !filtroLocais.contains(n.local)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros({
    String? filtroTipoNota,
    List<String>? filtroLocais,
    List<String>? filtroSalas,
    List<String>? filtroTipos,
    List<String>? filtroNotas,
    List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario,
    List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
  }) async {
    final locais = _notasEnriquecidas
        .map((n) => n.local)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    return {
      'local': locais,
      'sala': const [],
      'tipo': const ['NM'],
      'nota': _notasEnriquecidas.map((n) => n.nota).toList(),
      'prioridade': const ['Alta', 'Média'],
      'status_usuario': const ['REGI'],
      'responsavel': const [],
      'gpm': const ['210'],
      'status_tarefa': const [],
    };
  }
}

Widget _wrapApp(
  Widget child, {
  double textScaleFactor = 1.0,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeService.getThemeData(AppTheme.light),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: child,
      ),
    ),
  );
}

Future<void> _setSurfaceSize(
  WidgetTester tester,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _expandirPainelFiltrosOrdens(WidgetTester tester) async {
  final btn = find.byKey(const ValueKey('ordens_filtros_button'));
  expect(btn, findsOneWidget);
  await tester.ensureVisible(btn);
  await tester.tap(btn);
  await tester.pumpAndSettle();
}

Future<void> _expandirPainelFiltrosNotas(WidgetTester tester) async {
  final btn = find.byKey(const ValueKey('notas_filtros_button'));
  expect(btn, findsOneWidget);
  await tester.ensureVisible(btn);
  await tester.tap(btn);
  await tester.pumpAndSettle();
}

Finder _diaNoCalendario(int dia) => find.descendant(
      of: find.byType(Dialog),
      matching: find.text('$dia'),
    );

/// Carrega a fonte Roboto local do SDK Flutter quando disponível para simular
/// métricas reais de tipografia nos cenários de acessibilidade/zoom.
Future<void> _carregarFonteRobotoSeDisponivel() async {
  try {
    final candidatos = <String>[];
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null && flutterRoot.isNotEmpty) {
      candidatos.add('$flutterRoot/bin/cache/artifacts/material_fonts');
    }
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 8; i++) {
      candidatos.add('${dir.path}/bin/cache/artifacts/material_fonts');
      candidatos.add('${dir.path}/artifacts/material_fonts');
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }

    const arquivosRoboto = [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
    ];

    for (final base in candidatos) {
      final regular = File('$base/Roboto-Regular.ttf');
      if (!regular.existsSync()) continue;
      final loader = FontLoader('Roboto');
      for (final nome in arquivosRoboto) {
        final arquivo = File('$base/$nome');
        if (arquivo.existsSync()) {
          final bytes = await arquivo.readAsBytes();
          loader.addFont(
            Future<ByteData>.value(ByteData.sublistView(bytes)),
          );
        }
      }
      await loader.load();
      return;
    }
  } catch (_) {
    // Fallback para a fonte padrão do Flutter test quando Roboto local não está disponível.
  }
}

Future<void> _abrirFiltroMultiSelecao(
  WidgetTester tester,
  String label,
) async {
  final campo = find.ancestor(
    of: find.text(label),
    matching: find.byType(InputDecorator),
  );
  expect(campo, findsOneWidget);
  await tester.ensureVisible(campo);
  await tester.pumpAndSettle();
  final alvo = campo.hitTestable();
  expect(alvo, findsOneWidget);
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

Future<void> _selecionarOpcaoNoModalFiltro(
  WidgetTester tester,
  String opcao,
) async {
  final modal = find.byType(MultiSelectFilterDialog);
  expect(modal, findsOneWidget);
  final opcaoNoModal = find.descendant(
    of: modal,
    matching: find.text(opcao),
  );
  expect(opcaoNoModal, findsOneWidget);
  await tester.ensureVisible(opcaoNoModal);
  await tester.pumpAndSettle();
  final alvoOpcao = opcaoNoModal.hitTestable();
  expect(alvoOpcao, findsOneWidget);
  await tester.tap(alvoOpcao);
  await tester.pumpAndSettle();

  final btnAplicar = find
      .descendant(of: modal, matching: find.text('Aplicar'))
      .hitTestable();
  expect(btnAplicar, findsOneWidget);
  await tester.tap(btnAplicar);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'periodos-calendario-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.method != 'GET' && request.method != 'HEAD') {
          throw StateError('A fixture de consulta não aceita gravações.');
        }
        return http.Response(
          '[]', 200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Calendário de Ordens prioriza a tolerância sobre a referência da Programação', (tester) async {
    await _setSurfaceSize(tester, const Size(1440, 900));
    await prepararCapturaR3(tester);
    final ordens = [
      _criarOrdemFicticia(id: 'junho', numero: 'ORD-FICT-06', tolerancia: DateTime(2026, 6, 10)),
      _criarOrdemFicticia(id: 'julho', numero: 'ORD-FICT-07', tolerancia: DateTime(2026, 7, 15)),
    ];
    await tester.pumpWidget(_wrapApp(OrdemView(
      modoVisualizacao: 'calendario',
      ordensIniciais: ordens,
      mesReferenciaProgramacao: DateTime(2026, 6, 23),
      clock: () => DateTime(2026, 8, 15),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Junho 2026'), findsOneWidget);
    expect(tester.widget<OrdemCalendarView>(find.byType(OrdemCalendarView)).ordens, hasLength(2));

    await _expandirPainelFiltrosOrdens(tester);
    await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mês anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Julho 2026'), findsOneWidget);
    expect(tester.widget<OrdemCalendarView>(find.byType(OrdemCalendarView)).ordens.single.id, 'julho');
    await _expandirPainelFiltrosOrdens(tester);
    await capturarR3(tester, 'ordens-calendario-tolerancia', pasta: 'r18');

    final calendario = find.byType(OrdemCalendarView);
    await tester.tap(find.descendant(of: calendario, matching: find.byTooltip('Mês anterior')));
    await tester.pumpAndSettle();
    expect(find.text('Junho 2026'), findsOneWidget);
    expect(find.text('Data de tolerância: 01/07/2026 – 31/07/2026'), findsOneWidget);
  });

  testWidgets('Calendário de Notas prioriza vencimento sobre a referência da Programação', (tester) async {
    await _setSurfaceSize(tester, const Size(1440, 900));
    await prepararCapturaR3(tester);
    final notas = [
      _criarNotaFicticia(id: 'junho', numero: '100001', dataVencimento: DateTime(2026, 6, 10)),
      _criarNotaFicticia(id: 'julho', numero: '100002', dataVencimento: DateTime(2026, 7, 15)),
    ];
    await tester.pumpWidget(_wrapApp(NotasSAPView(
      modoVisualizacao: 'calendario',
      notasIniciais: notas,
      mesReferenciaProgramacao: DateTime(2026, 6, 23),
      clock: () => DateTime(2026, 8, 15),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Junho 2026'), findsOneWidget);
    expect(tester.widget<NotasSAPCalendarView>(find.byType(NotasSAPCalendarView)).notas, hasLength(2));

    await _expandirPainelFiltrosNotas(tester);
    await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mês anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Julho 2026'), findsOneWidget);
    expect(tester.widget<NotasSAPCalendarView>(find.byType(NotasSAPCalendarView)).notas.single.id, 'julho');
    await _expandirPainelFiltrosNotas(tester);
    await capturarR3(tester, 'notas-calendario-vencimento', pasta: 'r18');
  });

  group('Ordens SAP — Filtro de período de Data de tolerância', () {
    testWidgets(
      'filtra apenas por Ordem.tolerancia (datas civis inclusivas), exclui sem data quando ativo e preserva sem data quando limpo',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));
        int consultasServico = 0;

        final ordens = [
          // Antes do intervalo (28/02/2026) — inicioBase dentro de março para provar que não substitui tolerancia
          _criarOrdemFicticia(
            id: 'o1',
            numero: 'ORD-0001',
            tolerancia: DateTime(2026, 2, 28, 23, 59, 59),
            inicioBase: DateTime(2026, 3, 10),
            fimBase: DateTime(2026, 3, 12),
          ),
          // Exatamente no início do intervalo (01/03/2026 00:00) — inicioBase fora de março
          _criarOrdemFicticia(
            id: 'o2',
            numero: 'ORD-0002',
            tolerancia: DateTime(2026, 3, 1, 0, 0, 0),
            inicioBase: DateTime(2026, 1, 5),
            fimBase: DateTime(2026, 1, 6),
          ),
          // Exatamente no fim do intervalo com horário noturno (31/03/2026 23:59:59)
          _criarOrdemFicticia(
            id: 'o3',
            numero: 'ORD-0003',
            tolerancia: DateTime(2026, 3, 31, 23, 59, 59),
            inicioBase: DateTime(2026, 5, 10),
            fimBase: DateTime(2026, 5, 11),
          ),
          // Depois do intervalo (01/04/2026 00:00)
          _criarOrdemFicticia(
            id: 'o4',
            numero: 'ORD-0004',
            tolerancia: DateTime(2026, 4, 1, 0, 0, 0),
            inicioBase: DateTime(2026, 3, 15),
            fimBase: DateTime(2026, 3, 16),
          ),
          // Sem data de tolerância — inicioBase/fimBase dentro de março
          _criarOrdemFicticia(
            id: 'o5',
            numero: 'ORD-0005',
            tolerancia: null,
            inicioBase: DateTime(2026, 3, 12),
            fimBase: DateTime(2026, 3, 14),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: ordens,
              clock: () => DateTime(2026, 4, 15),
              onConsultaOrdens: () => consultasServico++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sem filtro: todas as 5 ordens (incluindo sem tolerância) aparecem
        expect(find.text('5 ordens'), findsOneWidget);
        expect(find.text('ORD-0005'), findsOneWidget);

        await _expandirPainelFiltrosOrdens(tester);
        expect(find.text('Data de tolerância'), findsOneWidget);

        // Abrir showTFPeriodoPicker e clicar no atalho "Mês anterior" (março/2026)
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        expect(find.text('Mês anterior'), findsOneWidget);
        await tester.tap(find.text('Mês anterior'));
        await tester.pumpAndSettle();

        // Apenas ORD-0002 (01/03) e ORD-0003 (31/03 23:59:59) devem permanecer
        expect(find.text('2 ordens'), findsOneWidget);
        expect(find.text('ORD-0002'), findsOneWidget);
        expect(find.text('ORD-0003'), findsOneWidget);
        expect(find.text('ORD-0001'), findsNothing);
        expect(find.text('ORD-0004'), findsNothing);
        expect(find.text('ORD-0005'), findsNothing);

        // Exibe intervalo ativo, opção Limpar período e badge de filtro ativo = 1
        expect(find.text('01/03/2026 – 31/03/2026'), findsOneWidget);
        expect(find.text('Limpar período'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('ordens_filtros_button')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        // Não consultou o serviço (usa lista completa em memória)
        expect(consultasServico, 0);

        // Recolher painel: intervalo ativo continua visível na barra de contexto
        await _expandirPainelFiltrosOrdens(tester);
        expect(
          find.text('Data de tolerância: 01/03/2026 – 31/03/2026'),
          findsOneWidget,
        );

        // Expandir e usar Limpar período -> restaura as 5 ordens (incluindo sem data)
        await _expandirPainelFiltrosOrdens(tester);
        await tester.tap(find.byKey(const ValueKey('ordem_limpar_periodo_tolerancia')));
        await tester.pumpAndSettle();

        expect(find.text('5 ordens'), findsOneWidget);
        expect(find.text('ORD-0005'), findsOneWidget);
        expect(find.text('Limpar período'), findsNothing);
        expect(consultasServico, 0);
      },
    );

    testWidgets(
      'suporta um único dia, virada de ano, cancelamento/fechamento preservando intervalo anterior e limpar filtros geral',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));

        final ordens = [
          _criarOrdemFicticia(
            id: 'y1',
            numero: 'ORD-2025-DEZ',
            tolerancia: DateTime(2025, 12, 31, 23, 50),
          ),
          _criarOrdemFicticia(
            id: 'y2',
            numero: 'ORD-2026-JAN01',
            tolerancia: DateTime(2026, 1, 1, 0, 5),
          ),
          _criarOrdemFicticia(
            id: 'y3',
            numero: 'ORD-2026-JAN15',
            tolerancia: DateTime(2026, 1, 15, 18, 30),
          ),
          _criarOrdemFicticia(
            id: 'y4',
            numero: 'ORD-2026-JAN16',
            tolerancia: DateTime(2026, 1, 16, 0, 0),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: ordens,
              clock: () => DateTime(2026, 1, 20),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _expandirPainelFiltrosOrdens(tester);

        // 1. Selecionar um único dia (15/01/2026) no modo Dias
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(_diaNoCalendario(15).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salvar').last);
        await tester.pumpAndSettle();

        expect(find.text('15/01/2026'), findsOneWidget);
        expect(find.text('1 ordem'), findsOneWidget);
        expect(find.text('ORD-2026-JAN15'), findsOneWidget);
        expect(find.text('ORD-2026-JAN16'), findsNothing);

        // 2. Abrir picker, alterar seleção e clicar em Cancelar -> preserva 15/01/2026
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(_diaNoCalendario(16).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();

        expect(find.text('15/01/2026'), findsOneWidget);
        expect(find.text('1 ordem'), findsOneWidget);

        // 3. Abrir picker e clicar no botão Fechar (X) -> preserva 15/01/2026
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        expect(find.text('15/01/2026'), findsOneWidget);
        expect(find.text('1 ordem'), findsOneWidget);

        // 4. Virada de ano via Mês anterior (clock em Jan/2026 -> Dez/2025)
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mês anterior'));
        await tester.pumpAndSettle();

        expect(find.text('01/12/2025 – 31/12/2025'), findsOneWidget);
        expect(find.text('1 ordem'), findsOneWidget);
        expect(find.text('ORD-2025-DEZ'), findsOneWidget);
        expect(find.text('ORD-2026-JAN01'), findsNothing);

        // 5. Intervalo em Meses cruzando virada de ano (Dez/2025 – Jan/2026)
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Meses'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dez'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Próximo ano'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salvar').last);
        await tester.pumpAndSettle();

        expect(find.text('01/12/2025 – 31/01/2026'), findsOneWidget);
        expect(find.text('4 ordens'), findsOneWidget);

        // 6. Limpar filtros geral limpa também o período de tolerância
        await tester.tap(find.byKey(const ValueKey('ordens_limpar_filtros_button')));
        await tester.pumpAndSettle();

        expect(find.text('Limpar período'), findsNothing);
        expect(find.text('4 ordens'), findsOneWidget);
      },
    );

    testWidgets(
      'volta à primeira página, conserva tamanho escolhido (50..1000) e ordenação, e combina com status e local',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));

        // 130 ordens fictícias:
        // - 110 abertas em Mar/2026 no local SE ALFA
        // - 10 abertas em Mar/2026 no local SE BETA
        // - 5 concluídas (ENCE) em Mar/2026 no local SE ALFA
        // - 5 abertas em Mai/2026 no local SE ALFA
        final ordens = <Ordem>[
          for (int i = 1; i <= 110; i++)
            _criarOrdemFicticia(
              id: 'm_$i',
              numero: 'ORD-${i.toString().padLeft(4, '0')}',
              tolerancia: DateTime(2026, 3, ((i - 1) % 31) + 1),
              local: 'SE ALFA',
              statusSistema: 'ABER',
            ),
          for (int i = 111; i <= 120; i++)
            _criarOrdemFicticia(
              id: 'b_$i',
              numero: 'ORD-${i.toString().padLeft(4, '0')}',
              tolerancia: DateTime(2026, 3, 15),
              local: 'SE BETA',
              statusSistema: 'ABER',
            ),
          for (int i = 121; i <= 125; i++)
            _criarOrdemFicticia(
              id: 'c_$i',
              numero: 'ORD-${i.toString().padLeft(4, '0')}',
              tolerancia: DateTime(2026, 3, 15),
              local: 'SE ALFA',
              statusSistema: 'ENCE',
            ),
          for (int i = 126; i <= 130; i++)
            _criarOrdemFicticia(
              id: 'f_$i',
              numero: 'ORD-${i.toString().padLeft(4, '0')}',
              tolerancia: DateTime(2026, 5, 10),
              local: 'SE ALFA',
              statusSistema: 'ABER',
            ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: ordens,
              clock: () => DateTime(2026, 4, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Padrão: apenas abertas (125) com 50 por página -> Página 1 de 3
        expect(find.text('125 ordens'), findsOneWidget);
        expect(find.text('Página 1 de 3'), findsWidgets);

        // Alterar tamanho da página para 100 e conferir opções preservadas
        final dropdown = find.byKey(const ValueKey('ordens_rows_per_page_dropdown'));
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        for (final opt in SapTableStyle.rowsPerPageOptions) {
          expect(find.text(SapTableStyle.formatPtBrInt(opt)), findsWidgets);
        }
        await tester.tap(find.text('100').last);
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2'), findsWidgets);

        // Ordenar por coluna "Ordem" (asc -> desc) alcançando o cabeçalho dentro da DataTable
        final tabelaOrdens = find.byType(DataTable);
        final colunaOrdem = find.descendant(
          of: tabelaOrdens,
          matching: find.text('Ordem'),
        );
        expect(colunaOrdem, findsOneWidget);
        await tester.ensureVisible(colunaOrdem);
        await tester.pumpAndSettle();
        expect(colunaOrdem.hitTestable(), findsOneWidget);

        await tester.tap(colunaOrdem.hitTestable());
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.ancestor(of: colunaOrdem, matching: find.byType(Row)).first,
            matching: find.byIcon(Icons.arrow_upward),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(colunaOrdem);
        await tester.pumpAndSettle();
        await tester.tap(colunaOrdem.hitTestable());
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.ancestor(of: colunaOrdem, matching: find.byType(Row)).first,
            matching: find.byIcon(Icons.arrow_downward),
          ),
          findsOneWidget,
        );

        // Navegar para página 2
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(find.text('Página 2 de 2'), findsWidgets);

        // Expandir filtros, aplicar período Mês anterior (Mar/2026)
        await _expandirPainelFiltrosOrdens(tester);
        await tester.tap(find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mês anterior'));
        await tester.pumpAndSettle();

        // 120 abertas em março -> voltou à Página 1 de 2 preservando tamanho 100 e ordem desc (ORD-0120 no topo)
        expect(find.text('120 ordens'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsWidgets);
        expect(find.text('ORD-0120'), findsOneWidget);
        expect(find.text('ORD-0130'), findsNothing);

        // Combinar com filtro de Local (SE BETA -> 10 ordens)
        await _abrirFiltroMultiSelecao(tester, 'Local');
        await _selecionarOpcaoNoModalFiltro(tester, 'SE BETA');

        expect(find.text('10 ordens'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsWidgets);
        expect(find.text('ORD-0120'), findsOneWidget);

        // Trocar status para Concluídas (0 em SE BETA, 5 em SE ALFA)
        await tester.tap(find.text('Concluídas'));
        await tester.pumpAndSettle();
        expect(find.text('0 ordens'), findsOneWidget);

        // Voltar para Abertas e limpar período -> preserva tamanho 100 e Local SE BETA (10 ordens)
        await tester.tap(find.text('Abertas'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('ordem_limpar_periodo_tolerancia')));
        await tester.pumpAndSettle();
        expect(find.text('10 ordens'), findsOneWidget);

        // Limpar filtros geral -> volta às 125 abertas, Página 1 de 2 (preservando 100/página e ordenação desc: ORD-0130 visível)
        await tester.tap(find.byKey(const ValueKey('ordens_limpar_filtros_button')));
        await tester.pumpAndSettle();
        expect(find.text('125 ordens'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsWidgets);
        expect(find.text('ORD-0130'), findsOneWidget);
      },
    );
  });

  group('Notas SAP — Filtro de período de Vencimento da nota', () {
    testWidgets(
      'usa NotaSAP.dataVencimento (não criadoEm/conclusaoDesejada), exibe tooltip de prazo calculado, inclui datas civis inclusivas e trata sem data',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));

        final notas = [
          // Antes do intervalo (28/02/2026) — criadoEm e conclusaoDesejada em Mar/2026 não substituem dataVencimento
          _criarNotaFicticia(
            id: 'n1',
            numero: '900001',
            dataVencimento: DateTime(2026, 2, 28, 23, 59),
            diasRestantes: -10,
            criadoEm: DateTime(2026, 3, 5),
            conclusaoDesejada: DateTime(2026, 3, 15),
          ),
          // Início inclusivo (01/03/2026 00:00)
          _criarNotaFicticia(
            id: 'n2',
            numero: '900002',
            dataVencimento: DateTime(2026, 3, 1, 0, 0),
            diasRestantes: -9,
            criadoEm: DateTime(2025, 10, 1),
            conclusaoDesejada: DateTime(2025, 11, 1),
          ),
          // Último dia inteiro inclusivo (31/03/2026 23:59:59)
          _criarNotaFicticia(
            id: 'n3',
            numero: '900003',
            dataVencimento: DateTime(2026, 3, 31, 23, 59, 59),
            diasRestantes: 21,
            criadoEm: DateTime(2025, 12, 1),
            conclusaoDesejada: DateTime(2026, 5, 1),
          ),
          // Depois do intervalo (01/04/2026)
          _criarNotaFicticia(
            id: 'n4',
            numero: '900004',
            dataVencimento: DateTime(2026, 4, 1, 0, 0),
            diasRestantes: 22,
            criadoEm: DateTime(2026, 3, 20),
            conclusaoDesejada: DateTime(2026, 3, 25),
          ),
          // Sem dataVencimento — criadoEm e conclusaoDesejada em Mar/2026
          _criarNotaFicticia(
            id: 'n5',
            numero: '900005',
            dataVencimento: null,
            diasRestantes: null,
            criadoEm: DateTime(2026, 3, 10),
            conclusaoDesejada: DateTime(2026, 3, 20),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            NotasSAPView(
              modoVisualizacao: 'tabela',
              notasIniciais: notas,
              clock: () => DateTime(2026, 4, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sem filtro: todas as 5 notas (incluindo sem dataVencimento) aparecem
        expect(find.text('5 notas'), findsOneWidget);
        expect(find.text('900005'), findsOneWidget);

        await _expandirPainelFiltrosNotas(tester);
        expect(find.text('Vencimento da nota'), findsOneWidget);

        // Verificar tooltip explicando que corresponde ao prazo calculado da nota
        final tooltipFinder = find.ancestor(
          of: find.byKey(const ValueKey('notas_filtro_periodo_vencimento')),
          matching: find.byType(Tooltip),
        );
        expect(tooltipFinder, findsOneWidget);
        final tooltipWidget = tester.widget<Tooltip>(tooltipFinder);
        expect(
          tooltipWidget.message?.toLowerCase(),
          contains('prazo calculado da nota'),
        );

        // Aplicar Mês anterior (Mar/2026)
        await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mês anterior'));
        await tester.pumpAndSettle();

        expect(find.text('2 notas'), findsOneWidget);
        expect(find.text('900002'), findsOneWidget);
        expect(find.text('900003'), findsOneWidget);
        expect(find.text('900001'), findsNothing);
        expect(find.text('900004'), findsNothing);
        expect(find.text('900005'), findsNothing);
        expect(find.text('01/03/2026 – 31/03/2026'), findsOneWidget);
        expect(find.text('Limpar período'), findsOneWidget);

        // Badge de filtros ativos contabiliza o período
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('notas_filtros_button')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        // Cancelar preserva o intervalo ativo
        await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text('01/03/2026 – 31/03/2026'), findsOneWidget);
        expect(find.text('2 notas'), findsOneWidget);

        // Limpar período restaura todas as 5 notas incluindo sem data
        await tester.tap(find.byKey(const ValueKey('notas_limpar_periodo_vencimento')));
        await tester.pumpAndSettle();
        expect(find.text('5 notas'), findsOneWidget);
        expect(find.text('900005'), findsOneWidget);
      },
    );

    testWidgets(
      'preserva vencimento derivado após enriquecimento via NotaSAPService, aplica antes de ordenar/paginar e combina com status/local',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));

        // 115 notas já enriquecidas (com dataVencimento derivado)
        final notasEnriquecidas = <NotaSAP>[
          for (int i = 1; i <= 105; i++)
            _criarNotaFicticia(
              id: 'ne_$i',
              numero: '${700000 + i}',
              dataVencimento: DateTime(2026, 2, ((i - 1) % 28) + 1),
              diasRestantes: i,
              local: 'SE ALFA',
              statusSistema: 'MSPR',
              tarefaStatus: i <= 60 ? 'PROG' : 'ANDA',
            ),
          for (int i = 106; i <= 110; i++)
            _criarNotaFicticia(
              id: 'nb_$i',
              numero: '${700000 + i}',
              dataVencimento: DateTime(2026, 2, 28, 22, 0),
              diasRestantes: i,
              local: 'SE BETA',
              statusSistema: 'MSPR',
              tarefaStatus: 'PROG',
            ),
          for (int i = 111; i <= 115; i++)
            _criarNotaFicticia(
              id: 'nf_$i',
              numero: '${700000 + i}',
              dataVencimento: DateTime(2026, 4, 15),
              diasRestantes: i,
              local: 'SE ALFA',
              statusSistema: 'MSPR',
              tarefaStatus: 'PROG',
            ),
        ];

        final fakeService = _FakeNotaSAPServiceEnriquecida(notasEnriquecidas);

        await tester.pumpWidget(
          _wrapApp(
            NotasSAPView(
              modoVisualizacao: 'tabela',
              notaSapService: fakeService,
              clock: () => DateTime(2026, 3, 15),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('115 notas'), findsOneWidget);
        final chamadasIniciais = fakeService.getAllNotasCalls;
        expect(chamadasIniciais, greaterThanOrEqualTo(1));

        // Alterar linhas por página para 100 e ir para página 2
        await tester.tap(find.byKey(const ValueKey('notas_rows_per_page_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('100').last);
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2'), findsWidgets);

        // Ordenar por coluna "Nota" (asc -> desc) escolhendo o cabeçalho dentro da DataTable
        final tabelaNotas = find.byType(DataTable);
        final colunaNota = find.descendant(
          of: tabelaNotas,
          matching: find.text('Nota'),
        );
        expect(colunaNota, findsOneWidget);
        await tester.ensureVisible(colunaNota);
        await tester.pumpAndSettle();
        expect(colunaNota.hitTestable(), findsOneWidget);

        final tabelaAntes = tester.widget<DataTable>(tabelaNotas);
        expect(tabelaAntes.sortColumnIndex, 9);
        expect(tabelaAntes.sortAscending, isTrue);

        await tester.tap(colunaNota.hitTestable());
        await tester.pumpAndSettle();
        final tabelaAsc = tester.widget<DataTable>(tabelaNotas);
        expect(tabelaAsc.sortColumnIndex, 10);
        expect(tabelaAsc.sortAscending, isTrue);

        await tester.ensureVisible(colunaNota);
        await tester.pumpAndSettle();
        await tester.tap(colunaNota.hitTestable());
        await tester.pumpAndSettle();
        final tabelaDesc = tester.widget<DataTable>(tabelaNotas);
        expect(tabelaDesc.sortColumnIndex, 10);
        expect(tabelaDesc.sortAscending, isFalse);

        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(find.text('Página 2 de 2'), findsWidgets);

        // Aplicar Mês anterior (Fev/2026 — fim de mês 28/02/2026)
        await _expandirPainelFiltrosNotas(tester);
        await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mês anterior'));
        await tester.pumpAndSettle();

        // 110 notas em Fev/2026 -> voltou à página 1, conservou 100/página e ordenação desc (700110 visível)
        final tabelaAposPeriodo = tester.widget<DataTable>(tabelaNotas);
        expect(tabelaAposPeriodo.sortColumnIndex, 10);
        expect(tabelaAposPeriodo.sortAscending, isFalse);
        expect(find.text('01/02/2026 – 28/02/2026'), findsOneWidget);
        expect(find.text('110 notas'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsWidgets);
        expect(find.text('700110'), findsOneWidget);
        expect(find.text('700115'), findsNothing);
        // Filtro de período reutilizou a base enriquecida sem reconsultar backend
        expect(fakeService.getAllNotasCalls, chamadasIniciais);

        // Combinar com Local SE BETA -> 5 notas em 28/02/2026
        await _abrirFiltroMultiSelecao(tester, 'Local');
        await _selecionarOpcaoNoModalFiltro(tester, 'SE BETA');

        expect(find.text('5 notas'), findsOneWidget);
        expect(find.text('700110'), findsOneWidget);

        // Limpar filtros geral limpa Local e Vencimento da nota -> restaura 115 notas, Página 1 de 2
        await tester.tap(find.byKey(const ValueKey('notas_limpar_filtros_button')));
        await tester.pumpAndSettle();
        expect(find.text('115 notas'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsWidgets);
        expect(find.text('Limpar período'), findsNothing);
      },
    );

    testWidgets(
      'seleção restrita à tela: filtro em Notas SAP não altera Ordens SAP e suporta modo Anos e dia único',
      (tester) async {
        await _setSurfaceSize(tester, const Size(1440, 900));

        final notas = [
          _criarNotaFicticia(
            id: 's1',
            numero: '800001',
            dataVencimento: DateTime(2025, 12, 31, 20, 0),
            diasRestantes: -20,
          ),
          _criarNotaFicticia(
            id: 's2',
            numero: '800002',
            dataVencimento: DateTime(2026, 1, 1, 8, 0),
            diasRestantes: -19,
          ),
          _criarNotaFicticia(
            id: 's3',
            numero: '800003',
            dataVencimento: DateTime(2026, 6, 15, 14, 0),
            diasRestantes: 30,
          ),
        ];

        final ordens = [
          _criarOrdemFicticia(
            id: 'os1',
            numero: 'ORD-8001',
            tolerancia: DateTime(2025, 12, 31),
          ),
          _criarOrdemFicticia(
            id: 'os2',
            numero: 'ORD-8002',
            tolerancia: DateTime(2026, 6, 15),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            Column(
              children: [
                Expanded(
                  child: NotasSAPView(
                    modoVisualizacao: 'tabela',
                    notasIniciais: notas,
                    clock: () => DateTime(2026, 1, 10),
                  ),
                ),
                Expanded(
                  child: OrdemView(
                    modoVisualizacao: 'tabela',
                    ordensIniciais: ordens,
                    clock: () => DateTime(2026, 1, 10),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Filtrar Notas SAP no modo Anos apenas para 2025
        await _expandirPainelFiltrosNotas(tester);
        await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Anos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2025'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salvar').last);
        await tester.pumpAndSettle();

        // Notas filtrada (1 nota de 2025); Ordens permanece intacta (2 ordens)
        expect(find.text('1 nota'), findsOneWidget);
        expect(find.text('800001'), findsOneWidget);
        expect(find.text('800002'), findsNothing);
        expect(find.text('2 ordens'), findsOneWidget);
        expect(find.text('ORD-8001'), findsOneWidget);
        expect(find.text('ORD-8002'), findsOneWidget);

        // Selecionar um único dia (01/01/2026) em Notas
        await tester.tap(find.byKey(const ValueKey('notas_filtro_periodo_vencimento')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Próximo mês'));
        await tester.pumpAndSettle();
        // Mês exibido é Fev/2025? Voltar para 2026 usando atalho Este mês e depois dia 1
        await tester.tap(find.text('Este mês'));
        await tester.pumpAndSettle();
        expect(find.text('01/01/2026 – 31/01/2026'), findsOneWidget);
        expect(find.text('1 nota'), findsOneWidget);
        expect(find.text('800002'), findsOneWidget);
      },
    );
  });

  group('Tema Claro — Acessibilidade, contraste e alcance em 320×640/200% e 390×844/160%', () {
    setUpAll(() async {
      await _carregarFonteRobotoSeDisponivel();
    });

    for (final viewport in [
      (label: '320×640 @ 200%', size: const Size(320, 640), scale: 2.0),
      (label: '390×844 @ 160%', size: const Size(390, 844), scale: 1.6),
    ]) {
      testWidgets(
        'OrdemView mantém filtro Data de tolerância alcançável e sem overflow em ${viewport.label}',
        (tester) async {
          await _setSurfaceSize(tester, viewport.size);

          final ordens = [
            _criarOrdemFicticia(
              id: 'r1',
              numero: 'ORD-RESP-1',
              tolerancia: DateTime(2026, 3, 15),
            ),
            _criarOrdemFicticia(
              id: 'r2',
              numero: 'ORD-RESP-2',
              tolerancia: DateTime(2026, 5, 10),
            ),
          ];

          await tester.pumpWidget(
            _wrapApp(
              OrdemView(
                modoVisualizacao: 'cards',
                ordensIniciais: ordens,
                clock: () => DateTime(2026, 4, 15),
              ),
              textScaleFactor: viewport.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Abrir painel de filtros e acionar Data de tolerância
          await _expandirPainelFiltrosOrdens(tester);
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('ordens_painel_filtros_scroll')),
            findsOneWidget,
          );

          final campoPeriodo =
              find.byKey(const ValueKey('ordem_filtro_periodo_tolerancia'));
          expect(campoPeriodo, findsOneWidget);
          await tester.ensureVisible(campoPeriodo);
          await tester.pumpAndSettle();
          expect(campoPeriodo.hitTestable(), findsOneWidget);
          await tester.tap(campoPeriodo.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Selecionar Mês anterior (Mar/2026)
          final atalhoMesAnterior = find.text('Mês anterior');
          await tester.ensureVisible(atalhoMesAnterior);
          await tester.pumpAndSettle();
          await tester.tap(atalhoMesAnterior);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(find.text('01/03/2026 – 31/03/2026'), findsOneWidget);
          expect(find.text('1 ordem'), findsOneWidget);

          // Verificar contraste WCAG AA (>= 4.5:1) do rótulo e ação Limpar período no tema Claro
          final limparFinder =
              find.byKey(const ValueKey('ordem_limpar_periodo_tolerancia'));
          expect(limparFinder, findsOneWidget);
          final ctx = tester.element(limparFinder);
          expect(
            MediaQuery.textScalerOf(ctx).scale(14.0),
            closeTo(14.0 * viewport.scale, 0.01),
          );
          final accent = SapTableStyle.toolbarAccent(ctx);
          final bgSurface = ctx.tfColors.surfaceSecondary;
          expect(_contrastRatio(accent, bgSurface), greaterThanOrEqualTo(4.5));
          expect(
            _contrastRatio(ctx.tfColors.textPrimary, ctx.tfColors.surface),
            greaterThanOrEqualTo(4.5),
          );

          // Ação Limpar filtros geral permanece alcançável via rolagem do painel
          final limparGeralFinder =
              find.byKey(const ValueKey('ordens_limpar_filtros_button'));
          expect(limparGeralFinder, findsOneWidget);
          await tester.ensureVisible(limparGeralFinder);
          await tester.pumpAndSettle();
          expect(limparGeralFinder.hitTestable(), findsOneWidget);

          // Limpar período deve permanecer alcançável
          await tester.ensureVisible(limparFinder);
          await tester.pumpAndSettle();
          expect(limparFinder.hitTestable(), findsOneWidget);
          await tester.tap(limparFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('2 ordens'), findsOneWidget);
        },
      );

      testWidgets(
        'NotasSAPView mantém filtro Vencimento da nota alcançável e sem overflow em ${viewport.label}',
        (tester) async {
          await _setSurfaceSize(tester, viewport.size);

          final notas = [
            _criarNotaFicticia(
              id: 'nr1',
              numero: '500001',
              dataVencimento: DateTime(2026, 3, 20),
              diasRestantes: 10,
            ),
            _criarNotaFicticia(
              id: 'nr2',
              numero: '500002',
              dataVencimento: DateTime(2026, 6, 1),
              diasRestantes: 80,
            ),
          ];

          await tester.pumpWidget(
            _wrapApp(
              NotasSAPView(
                modoVisualizacao: 'cards',
                notasIniciais: notas,
                clock: () => DateTime(2026, 4, 15),
              ),
              textScaleFactor: viewport.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Abrir painel de filtros e acionar Vencimento da nota
          await _expandirPainelFiltrosNotas(tester);
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('notas_painel_filtros_scroll')),
            findsOneWidget,
          );

          final campoPeriodo =
              find.byKey(const ValueKey('notas_filtro_periodo_vencimento'));
          expect(campoPeriodo, findsOneWidget);
          await tester.ensureVisible(campoPeriodo);
          await tester.pumpAndSettle();
          expect(campoPeriodo.hitTestable(), findsOneWidget);
          await tester.tap(campoPeriodo.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Selecionar Mês anterior (Mar/2026)
          final atalhoMesAnterior = find.text('Mês anterior');
          await tester.ensureVisible(atalhoMesAnterior);
          await tester.pumpAndSettle();
          await tester.tap(atalhoMesAnterior);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(find.text('01/03/2026 – 31/03/2026'), findsOneWidget);
          expect(find.text('1 nota'), findsOneWidget);

          // Verificar contraste WCAG AA (>= 4.5:1) no tema Claro
          final limparFinder =
              find.byKey(const ValueKey('notas_limpar_periodo_vencimento'));
          expect(limparFinder, findsOneWidget);
          final ctx = tester.element(limparFinder);
          expect(
            MediaQuery.textScalerOf(ctx).scale(14.0),
            closeTo(14.0 * viewport.scale, 0.01),
          );
          final accent = SapTableStyle.toolbarAccent(ctx);
          final bgSurface = ctx.tfColors.surfaceSecondary;
          expect(_contrastRatio(accent, bgSurface), greaterThanOrEqualTo(4.5));
          expect(
            _contrastRatio(ctx.tfColors.textPrimary, ctx.tfColors.surface),
            greaterThanOrEqualTo(4.5),
          );

          // Ação Limpar filtros geral permanece alcançável via rolagem do painel
          final limparGeralFinder =
              find.byKey(const ValueKey('notas_limpar_filtros_button'));
          expect(limparGeralFinder, findsOneWidget);
          await tester.ensureVisible(limparGeralFinder);
          await tester.pumpAndSettle();
          expect(limparGeralFinder.hitTestable(), findsOneWidget);

          // Limpar período deve permanecer alcançável
          await tester.ensureVisible(limparFinder);
          await tester.pumpAndSettle();
          expect(limparFinder.hitTestable(), findsOneWidget);
          await tester.tap(limparFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('2 notas'), findsOneWidget);
        },
      );
    }
  });
}
