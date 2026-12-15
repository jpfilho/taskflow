import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/horas_apontadas_ordem_mes.dart';
import 'package:task2026/models/horas_empregado_mes.dart';
import 'package:task2026/models/ordem_programada_empregado_mes.dart';
import 'package:task2026/services/hora_sap_service.dart';
import 'package:task2026/widgets/horas_metas_view.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';

import '../integracao_local/captura_r3.dart';

class _FakeHoraSAPService implements HoraSAPService {
  final List<HorasEmpregadoMes> horasEmpregadoMes;
  final Map<String, Map<String, double>> horasPorDiaPorMatricula;
  final Map<String, List<OrdemProgramadaEmpregadoMes>> ordensProgramadasPorMat;
  final Map<String, List<HorasApontadasOrdemMes>> horasPorOrdemPorMat;
  final Map<String, Map<String, String?>> detalhesOrdens;
  final consultasAno = <int?>[];
  final consultasDia = <({int ano, int mes})>[];
  final respostasAno = <int, Completer<List<HorasEmpregadoMes>>>{};
  final respostasDia = <int, Completer<Map<String, double>>>{};

  _FakeHoraSAPService({
    required this.horasEmpregadoMes,
    required this.horasPorDiaPorMatricula,
    required this.ordensProgramadasPorMat,
    required this.horasPorOrdemPorMat,
    required this.detalhesOrdens,
  });

  @override
  Future<List<HorasEmpregadoMes>> getHorasPorEmpregadoMes({
    int? ano,
    int? mes,
  }) async {
    consultasAno.add(ano);
    final resposta = respostasAno.remove(ano);
    if (resposta != null) return resposta.future;
    return horasEmpregadoMes.where((item) {
      if (ano != null && item.ano != ano) return false;
      if (mes != null && item.mes != mes) return false;
      return true;
    }).toList();
  }

  @override
  Future<Map<String, double>> getHorasAlocadasPorDiaNoMes(
    int ano,
    int mes,
    List<String> matriculas,
  ) async {
    consultasDia.add((ano: ano, mes: mes));
    final resposta = respostasDia.remove(mes);
    if (resposta != null) return resposta.future;
    final prefix = '$ano-${mes.toString().padLeft(2, '0')}-';
    final result = <String, double>{};
    for (final mat in matriculas) {
      final map = horasPorDiaPorMatricula[mat.trim()];
      if (map == null) continue;
      map.forEach((dayKey, hours) {
        if (dayKey.startsWith(prefix)) {
          result[dayKey] = (result[dayKey] ?? 0.0) + hours;
        }
      });
    }
    return result;
  }

  @override
  Future<List<OrdemProgramadaEmpregadoMes>> getOrdensProgramadasPorEmpregadoMes({
    required int ano,
    int? mes,
    List<String>? matriculas,
  }) async {
    final out = <OrdemProgramadaEmpregadoMes>[];
    final mats = matriculas ?? ordensProgramadasPorMat.keys.toList();
    for (final mat in mats) {
      final list = ordensProgramadasPorMat[mat.trim()] ?? const [];
      for (final item in list) {
        if (item.ano != ano) continue;
        if (mes != null && item.mes != mes) continue;
        out.add(item);
      }
    }
    return out;
  }

  @override
  Future<List<HorasApontadasOrdemMes>> getHorasApontadasPorEmpregadoOrdemMes({
    required int ano,
    int? mes,
    List<String>? matriculas,
  }) async {
    final out = <HorasApontadasOrdemMes>[];
    final mats = matriculas ?? horasPorOrdemPorMat.keys.toList();
    for (final mat in mats) {
      final list = horasPorOrdemPorMat[mat.trim()] ?? const [];
      for (final item in list) {
        if (item.ano != ano) continue;
        if (mes != null && item.mes != mes) continue;
        out.add(item);
      }
    }
    return out;
  }

  @override
  Future<Map<String, Map<String, String?>>> getDetalhesOrdensByNumeros(
    List<String> numerosOrdem,
  ) async {
    final out = <String, Map<String, String?>>{};
    for (final ordem in numerosOrdem) {
      final det = detalhesOrdens[ordem];
      if (det != null) out[ordem] = det;
    }
    return out;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _kAna = 'Ana Fictícia da Equipe Norte';
const _kBreno = 'Breno Fictício da Equipe de Proteção';
const _kCris = 'Cris Fictícia da Manutenção';

_FakeHoraSAPService _buildFictitiousHorasService() {
  final registros = <HorasEmpregadoMes>[
    // Ana (101) — Out, Nov, Dez/2026: HE Custeio 12 + HE Investimento 6 = 18h/mês
    for (final mes in const [10, 11, 12])
      HorasEmpregadoMes(
        numeroPessoa: '101',
        nomeEmpregado: _kAna,
        matricula: '101',
        ano: 2026,
        mes: mes,
        horasApontadas: 184.0,
        horasFaltantes: 0.0,
        semApontamento: false,
        horasExtras: 18.0,
        metaMensal: 176.0,
        horasProgramadas: 176.0,
        horasProgramadasCusteio: 110.0,
        horasProgramadasInvestimento: 66.0,
        horasCusteio: 116.0,
        horasInvestimento: 68.0,
        horasExtrasCusteio: 12.0,
        horasExtrasInvestimento: 6.0,
        horasExtras50Custeio: 8.0,
        horasExtras50Investimento: 4.0,
        horasExtras100Custeio: 4.0,
        horasExtras100Investimento: 2.0,
      ),

    // Breno (102) — Out, Nov, Dez/2026: HE Custeio 8 + HE Investimento 4 = 12h/mês
    // Soma mensal Out/Nov/Dez com Ana: HE Custeio = 20, HE Investimento = 10, Total = 30
    for (final mes in const [10, 11, 12])
      HorasEmpregadoMes(
        numeroPessoa: '102',
        nomeEmpregado: _kBreno,
        matricula: '102',
        ano: 2026,
        mes: mes,
        horasApontadas: 144.0,
        horasFaltantes: 32.0,
        semApontamento: false,
        horasExtras: 12.0,
        metaMensal: 176.0,
        horasProgramadas: 160.0,
        horasProgramadasCusteio: 104.0,
        horasProgramadasInvestimento: 56.0,
        horasCusteio: 96.0,
        horasInvestimento: 48.0,
        horasExtrasCusteio: 8.0,
        horasExtrasInvestimento: 4.0,
        horasExtras50Custeio: 6.0,
        horasExtras50Investimento: 2.0,
        horasExtras100Custeio: 2.0,
        horasExtras100Investimento: 2.0,
      ),

    // Cris (103) — somente em Set/2026 (0 HE); em Nov/Dez entra como Sem Apontamento
    HorasEmpregadoMes(
      numeroPessoa: '103',
      nomeEmpregado: _kCris,
      matricula: '103',
      ano: 2026,
      mes: 9,
      horasApontadas: 120.0,
      horasFaltantes: 56.0,
      semApontamento: false,
      horasExtras: 0.0,
      metaMensal: 176.0,
      horasProgramadas: 136.0,
      horasProgramadasCusteio: 96.0,
      horasProgramadasInvestimento: 40.0,
      horasCusteio: 80.0,
      horasInvestimento: 40.0,
    ),
  ];

  final horasPorDia = <String, Map<String, double>>{
    '101': {
      '2026-11-02': 16.0,
      '2026-11-10': 24.0,
      '2026-11-20': 24.0,
      '2026-12-01': 16.0,
      '2026-12-03': 20.0,
      '2026-12-07': 20.0,
      '2026-12-09': 20.0,
      '2026-12-11': 16.0,
    },
    '102': {
      '2026-11-02': 12.0,
      '2026-11-10': 16.0,
      '2026-12-01': 14.0,
      '2026-12-04': 16.0,
      '2026-12-08': 16.0,
      '2026-12-10': 14.0,
    },
  };

  final ordensProgramadas = <String, List<OrdemProgramadaEmpregadoMes>>{
    '101': [
      OrdemProgramadaEmpregadoMes(
        matricula: '101',
        ano: 2026,
        mes: 12,
        anoMes: '2026-12',
        ordem: '4900000101',
        tipo: 'MANU',
        sala: 'S01',
        textoBreve: 'Inspeção preventiva disjuntor fictício',
        taskId: 'task-fict-101',
        taskTarefa: 'Revisão Disjuntor F01',
        taskStatus: 'CONC',
        localDetalhe: 'Subestação Alfa',
      ),
      OrdemProgramadaEmpregadoMes(
        matricula: '101',
        ano: 2026,
        mes: 12,
        anoMes: '2026-12',
        ordem: '4900000102',
        tipo: 'PROJ',
        sala: 'S02',
        textoBreve: 'Adequação painel de controle fictício',
        taskId: 'task-fict-102',
        taskTarefa: 'Montagem Painel F02',
        taskStatus: 'ANDA',
        localDetalhe: 'Subestação Beta',
      ),
    ],
  };

  final horasPorOrdem = <String, List<HorasApontadasOrdemMes>>{
    '101': [
      HorasApontadasOrdemMes(
        matricula: '101',
        ordem: '4900000101',
        ano: 2026,
        mes: 12,
        anoMes: '2026-12',
        horasApontadas: 24.5,
      ),
      HorasApontadasOrdemMes(
        matricula: '101',
        ordem: '4900000199',
        ano: 2026,
        mes: 12,
        anoMes: '2026-12',
        horasApontadas: 7.3,
      ),
    ],
  };

  final detalhesOrdens = <String, Map<String, String?>>{
    '4900000199': {
      'tipo': 'EMER',
      'sala': 'S09',
      'local': 'Subestação Gama',
      'texto_breve': 'Atendimento emergencial fictício',
    },
  };

  return _FakeHoraSAPService(
    horasEmpregadoMes: registros,
    horasPorDiaPorMatricula: horasPorDia,
    ordensProgramadasPorMat: ordensProgramadas,
    horasPorOrdemPorMat: horasPorOrdem,
    detalhesOrdens: detalhesOrdens,
  );
}

void main() {
  final referenceDate = DateTime(2026, 12, 13, 10, 30);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpPainel(
    WidgetTester tester, {
    required ThemeData theme,
    required Size viewportSize,
    required double textScale,
    required HoraSAPService service,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = viewportSize;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: HorasMetasView(
          service: service,
          initialReferenceDate: referenceDate,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder target) async {
    expect(target, findsAtLeastNWidgets(1));
    final first = target.first;
    await Scrollable.ensureVisible(tester.element(first), alignment: 0.42);
    await tester.pumpAndSettle();
    expect(first.hitTestable(), findsOneWidget);
    await tester.tap(first.hitTestable());
    await tester.pumpAndSettle();
  }

  Future<void> tapFilterOption(WidgetTester tester, String label) async {
    final option = find.descendant(
      of: find.byType(MultiSelectFilterDialog),
      matching: find.text(label),
    );
    if (option.evaluate().isEmpty) {
      final list = find.descendant(
        of: find.byType(MultiSelectFilterDialog),
        matching: find.byWidgetPredicate(
          (w) => w is ListView || w is CustomScrollView,
        ),
      );
      final scroller = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        option,
        104,
        scrollable: scroller.first,
      );
    }
    await tapVisible(tester, option);
  }

  testWidgets('mês selecionado reaproveita o ano e descarta a série diária antiga', (tester) async {
    final service = _buildFictitiousHorasService();
    final dezembro = Completer<Map<String, double>>();
    service.respostasDia[12] = dezembro;
    await pumpPainel(
      tester,
      theme: TaskFlowTheme.light(),
      viewportSize: const Size(1440, 900),
      textScale: 1,
      service: service,
    );

    await tapVisible(tester, find.text('Dez'));
    await tapFilterOption(tester, '11 - Novembro');
    await tapFilterOption(tester, '12 - Dezembro');
    await tapVisible(tester, find.text('Aplicar'));
    expect(service.consultasAno, [2026]);
    expect(service.consultasDia, [(ano: 2026, mes: 12), (ano: 2026, mes: 11)]);
    final grafico = find.byType(LineChart).first;
    expect(tester.widget<LineChart>(grafico).data.lineBarsData[1].spots.last.y, 92);

    dezembro.complete({'2026-12-01': 999});
    await tester.pumpAndSettle();
    expect(tester.widget<LineChart>(grafico).data.lineBarsData[1].spots.last.y, 92);

    await tapVisible(tester, find.text('Nov').first);
    await tapFilterOption(tester, '11 - Novembro');
    await tapVisible(tester, find.text('Aplicar'));
    expect(find.text('Nenhum'), findsOneWidget);
    expect(find.byType(DataTable), findsNothing);
    expect(service.consultasAno, [2026]);
    expect(service.consultasDia, [(ano: 2026, mes: 12), (ano: 2026, mes: 11)]);
  });

  testWidgets('falha diária preserva a tabela e a nova tentativa recupera o gráfico', (tester) async {
    final service = _buildFictitiousHorasService();
    final dezembro = Completer<Map<String, double>>();
    service.respostasDia[12] = dezembro;
    await pumpPainel(
      tester,
      theme: TaskFlowTheme.light(),
      viewportSize: const Size(390, 844),
      textScale: 1.6,
      service: service,
    );
    expect(find.text('Carregando horas por dia...'), findsOneWidget);
    final tabela = find.byType(DataTable);
    expect(tester.widget<DataTable>(tabela).rows.length, 3);

    dezembro.completeError(StateError('falha simulada'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar as horas por dia.'), findsOneWidget);
    expect(tester.widget<DataTable>(tabela).rows.length, 3);
    await tapVisible(tester, find.text('Tentar novamente'));
    expect(find.text('Não foi possível carregar as horas por dia.'), findsNothing);
    expect(find.byType(LineChart), findsWidgets);
    expect(service.consultasAno, [2026]);
    expect(service.consultasDia, [(ano: 2026, mes: 12), (ano: 2026, mes: 12)]);
  });

  testWidgets('falha do ano atual permite nova consulta depois de uma resposta atrasada', (tester) async {
    final service = _buildFictitiousHorasService();
    final anterior = Completer<List<HorasEmpregadoMes>>();
    final atual = Completer<List<HorasEmpregadoMes>>();
    service.respostasAno[2025] = anterior;
    service.respostasAno[2024] = atual;
    await prepararCapturaR3(tester);
    await pumpPainel(
      tester,
      theme: TaskFlowTheme.light(),
      viewportSize: const Size(1440, 900),
      textScale: 1,
      service: service,
    );

    Future<void> escolherAno(int ano) async {
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('$ano').last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
    }

    await escolherAno(2025);
    await escolherAno(2024);
    final carregando = find.text('Carregando dados de 2024...');
    expect(carregando, findsOneWidget);
    expect(find.byType(DataTable), findsNothing);

    anterior.complete(service.horasEmpregadoMes);
    await tester.pump();
    expect(carregando, findsOneWidget);
    expect(find.byType(DataTable), findsNothing);

    atual.completeError(StateError('falha simulada'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar os dados de 2024.'), findsOneWidget);
    expect(find.text('Nenhum dado encontrado'), findsNothing);
    await capturarR3(tester, 'horas-erro-no-ano', pasta: 'r14');
    await tapVisible(tester, find.text('Tentar novamente'));
    expect(service.consultasAno, [2026, 2025, 2024, 2024]);
    expect(find.text('Nenhum dado encontrado para 2024.'), findsOneWidget);
  });

  void expectHorizontalBounds(
    WidgetTester tester,
    Finder finder,
    double viewportWidth,
  ) {
    expect(finder, findsAtLeastNWidgets(1));
    final rect = tester.getRect(finder.first);
    expect(rect.left, greaterThanOrEqualTo(-0.5));
    expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
  }

  void expectRealLabelSize(Finder finder) {
    expect(finder, findsAtLeastNWidgets(1));
    for (final element in finder.evaluate()) {
      final textWidget = element.widget as Text;
      final box = element.renderObject! as RenderBox;
      final effectiveStyle = DefaultTextStyle.of(element).style.merge(
        textWidget.style,
      );
      final painter = TextPainter(
        text: TextSpan(text: textWidget.data, style: effectiveStyle),
        textDirection: Directionality.of(element),
        textScaler: MediaQuery.textScalerOf(element),
        locale: Localizations.maybeLocaleOf(element),
        maxLines: textWidget.maxLines,
      )..layout();
      try {
        expect(box.size.width, greaterThanOrEqualTo(painter.width - 0.5));
        expect(box.size.height, greaterThanOrEqualTo(painter.height - 0.5));
      } finally {
        painter.dispose();
      }
    }
  }

  void expectHeBar(
    WidgetTester tester,
    int month,
    double cost,
    double investment,
  ) {
    final chart = find.byType(BarChart);
    expect(chart, findsOneWidget);
    final data = tester.widget<BarChart>(chart).data;
    expect(data.barGroups.length, 12);
    final group = data.barGroups.singleWhere((e) => e.x == month - 1);
    final rod = group.barRods.single;
    expect(rod.toY, closeTo(cost + investment, 0.00001));
    expect(rod.rodStackItems.length, 2);
    expect(rod.rodStackItems.first.fromY, 0);
    expect(rod.rodStackItems.first.toY, closeTo(cost, 0.00001));
    expect(rod.rodStackItems.last.fromY, closeTo(cost, 0.00001));
    expect(rod.rodStackItems.last.toY, closeTo(cost + investment, 0.00001));
    final tooltip = data.barTouchData.touchTooltipData.getTooltipItem(
      group,
      month - 1,
      rod,
      0,
    )!;
    expect(
      tooltip.children!.map((part) => part.text).join(),
      allOf(
        contains('Custeio: ${cost.toStringAsFixed(0)} h'),
        contains('Invest.: ${investment.toStringAsFixed(0)} h'),
        contains('Total: ${(cost + investment).toStringAsFixed(0)} h'),
      ),
    );
  }

  group('UI-HORAS-001 e UI-HORAS-001.01 — Tema Claro nos 4 viewports', () {
    const viewports = <({String name, Size size, double scale})>[
      (name: '320x640 / 200%', size: Size(320, 640), scale: 2.0),
      (name: '390x844 / 160%', size: Size(390, 844), scale: 1.6),
      (name: '768x900 / 160%', size: Size(768, 900), scale: 1.6),
      (name: '1440x900 / 100%', size: Size(1440, 900), scale: 1.0),
    ];

    for (final vp in viewports) {
      testWidgets(
        'Contrato integrado no Claro em ${vp.name}',
        (tester) async {
          final overflows = <String>{};
          final defaultHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            final line = details.exceptionAsString().split('\n').first;
            if (line.startsWith('A RenderFlex overflowed')) {
              overflows.add(line);
            } else {
              defaultHandler?.call(details);
            }
          };

          try {
            final service = _buildFictitiousHorasService();
            await prepararCapturaR3(tester);
            await pumpPainel(
              tester,
              theme: TaskFlowTheme.light(),
              viewportSize: vp.size,
              textScale: vp.scale,
              service: service,
            );

            expect(tester.takeException(), isNull);
            expect(overflows, isEmpty);

            final table = find.byType(DataTable);
            Finder inTable(Finder item) =>
                find.descendant(of: table, matching: item);
            Finder inFilter(Finder item) => find.descendant(
              of: find.byType(MultiSelectFilterDialog),
              matching: item,
            );

            // 1. Resumo de alocação e gráficos da aba principal (sem gráfico estreito)
            expectHorizontalBounds(
              tester,
              find.text('RESUMO DE ALOCAÇÃO'),
              vp.size.width,
            );
            expect(find.text('Horas acumuladas no mês'), findsWidgets);
            expect(find.text('Acumulado no ano + Mês a mês'), findsOneWidget);
            for (final element in find.byType(LineChart).evaluate()) {
              final box = element.renderObject! as RenderBox;
              expect(box.size.width, greaterThanOrEqualTo(220.0));
            }
            for (final element in find.byType(BarChart).evaluate()) {
              final box = element.renderObject! as RenderBox;
              expect(box.size.width, greaterThanOrEqualTo(220.0));
            }
            for (final legend in const [
              'Possível',
              'Alocado',
              'Custeio',
              'Investimento',
              'Meta (Possível)',
              'Alocadas',
            ]) {
              expectHorizontalBounds(tester, find.text(legend), vp.size.width);
            }

            // Tabela inicial com 3 colaboradores fictícios e rótulos da coluna Gráficos em tamanho real
            expect(tester.widget<DataTable>(table).rows.length, 3);
            expect(inTable(find.text(_kAna)), findsOneWidget);
            expect(inTable(find.text(_kBreno)), findsOneWidget);
            expect(inTable(find.text(_kCris)), findsOneWidget);
            expect(inTable(find.text('Prog.')), findsNWidgets(3));
            expect(inTable(find.text('Aloc.')), findsNWidgets(3));
            expectRealLabelSize(inTable(find.text('184.00')));
            expectRealLabelSize(inTable(find.text('/ 176h')));
            expectRealLabelSize(inTable(find.text('Prog.')));
            expectRealLabelSize(inTable(find.text('Aloc.')));

            // 2. Aba Horas Extras (UI-HORAS-001.01): série anual e legendas
            await tapVisible(tester, find.text('Horas Extras'));
            expect(find.text('HE Custeio'), findsOneWidget);
            expect(find.text('HE Investimento'), findsOneWidget);
            expectHorizontalBounds(
              tester,
              find.text('HE Custeio'),
              vp.size.width,
            );
            expectHorizontalBounds(
              tester,
              find.text('HE Investimento'),
              vp.size.width,
            );
            final heChartBox =
                tester.renderObject<RenderBox>(find.byType(BarChart).first);
            expect(heChartBox.size.width, greaterThanOrEqualTo(220.0));
            expectHeBar(tester, 10, 20, 10);
            expectHeBar(tester, 11, 20, 10);
            expectHeBar(tester, 12, 20, 10);
            expectHeBar(tester, 9, 0, 0);

            // 3. Filtro de Meses: cancelar e depois aplicar
            if (vp.size.width == 1440) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pumpAndSettle();
              await capturarR3(tester, 'horas-foco-no-seletor', pasta: 'r14');
              await tester.sendKeyEvent(LogicalKeyboardKey.enter);
              await tester.pumpAndSettle();
            } else {
              await tapVisible(tester, find.text('Dez'));
            }
            expect(find.text('Selecionar Meses'), findsOneWidget);
            expect(inFilter(find.text('Pesquisar mês...')), findsOneWidget);
            expect(inFilter(find.text('Pesquisar empregado...')), findsNothing);
            if (vp.size.width == 390 || vp.size.width == 1440) {
              await capturarR3(tester, 'horas-selecionar-meses', pasta: 'r14');
            }
            await tapFilterOption(tester, '11 - Novembro');
            await tapVisible(tester, inFilter(find.text('Cancelar')));
            expect(find.byType(MultiSelectFilterDialog), findsNothing);
            expect(find.text('Nov, Dez'), findsNothing);

            await tapVisible(tester, find.text('Dez'));
            expect(find.text('Selecionar Meses'), findsOneWidget);
            await tapFilterOption(tester, '11 - Novembro');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            final bothMonths = find.byWidgetPredicate(
              (w) =>
                  w is Text && (w.data == 'Nov, Dez' || w.data == 'Dez, Nov'),
            );
            expect(bothMonths, findsAtLeastNWidgets(1));
            expect(tester.widget<DataTable>(table).rows.length, 3);
            expectRealLabelSize(inTable(find.text('368.00')));
            expectRealLabelSize(inTable(find.text('/ 352h')));
            expectRealLabelSize(inTable(find.text('Prog.')));
            expectRealLabelSize(inTable(find.text('Aloc.')));
            expect(overflows, isEmpty);
            expectHeBar(tester, 11, 20, 10);
            expectHeBar(tester, 12, 20, 10);

            await tapVisible(tester, bothMonths);
            await tapFilterOption(tester, '11 - Novembro');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            expect(find.text('Dez'), findsAtLeastNWidgets(1));

            // 4. Filtro de Status: restringe tabela e preserva série anual de HE
            await tapVisible(tester, find.text('Todos'));
            expect(find.text('Selecionar Status'), findsOneWidget);
            await tapFilterOption(tester, 'Sem Apontamento');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            expect(tester.widget<DataTable>(table).rows.length, 1);
            expect(inTable(find.text(_kCris)), findsOneWidget);
            expect(inTable(find.text(_kAna)), findsNothing);
            expectHeBar(tester, 12, 20, 10);

            await tapVisible(tester, find.text('1 sel.'));
            await tapFilterOption(tester, 'Sem Apontamento');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            expect(tester.widget<DataTable>(table).rows.length, 3);

            // 5. Filtro de Colaborador: atualiza tabela e série de HE para Ana (12+6)
            await tapVisible(tester, find.text('Todos os Colaboradores'));
            expect(find.text('Selecionar Empregados'), findsOneWidget);
            expect(inFilter(find.text('Pesquisar empregado...')), findsOneWidget);
            await tapFilterOption(tester, '$_kAna (101)');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            expect(tester.widget<DataTable>(table).rows.length, 1);
            expect(inTable(find.text(_kAna)), findsOneWidget);
            expectHeBar(tester, 12, 12, 6);

            // 6. Recolher e expandir gráficos
            await tapVisible(tester, find.text('Recolher gráficos'));
            expect(find.text('Expandir gráficos'), findsOneWidget);
            expectHorizontalBounds(
              tester,
              find.text('Expandir gráficos'),
              vp.size.width,
            );
            await tapVisible(tester, find.text('Expandir gráficos'));
            expect(find.text('Recolher gráficos'), findsOneWidget);

            // 7. Modal Detalhe das Ordens: programadas e não programadas + fechamento
            await tapVisible(tester, inTable(find.text('Ver')));
            final modal = find.byType(Dialog);
            expect(modal, findsOneWidget);
            expect(find.byType(HorasMetasOrdensDialogContent), findsOneWidget);
            Finder inModal(Finder item) =>
                find.descendant(of: modal, matching: item);
            expect(inModal(find.text('4900000101')), findsOneWidget);
            expect(inModal(find.text('4900000199')), findsOneWidget);
            expect(inModal(find.text('24.5')), findsOneWidget);
            expect(inModal(find.text('7.3')), findsOneWidget);
            expect(
              inModal(find.textContaining('Ordens programadas')),
              findsOneWidget,
            );
            expect(
              inModal(find.textContaining('Ordens não programadas')),
              findsOneWidget,
            );

            final dialogSurface = find
                .descendant(of: modal, matching: find.byType(Material))
                .first;
            final dialogRect = tester.getRect(dialogSurface);
            expect(dialogRect.right, lessThanOrEqualTo(vp.size.width + 0.5));
            expect(dialogRect.bottom, lessThanOrEqualTo(vp.size.height + 0.5));

            final firstCheckbox = inModal(find.byType(Checkbox)).first;
            expect(tester.widget<Checkbox>(firstCheckbox).value, isFalse);
            await tapVisible(tester, firstCheckbox);
            expect(tester.widget<Checkbox>(firstCheckbox).value, isTrue);

            await tapVisible(tester, inModal(find.byIcon(Icons.close)));
            expect(modal, findsNothing);

            // Reabrir e fechar pelo botão Fechar
            await tapVisible(tester, inTable(find.text('Ver')));
            expect(modal, findsOneWidget);
            await tapVisible(tester, inModal(find.text('Fechar')));
            expect(modal, findsNothing);

            expect(tester.takeException(), isNull);
            expect(overflows, isEmpty);
          } finally {
            FlutterError.onError = defaultHandler;
          }
        },
      );
    }
  });

  group('Paridade dos temas Escuro e AXIA em 1440x900', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key} preserva série de HE, filtros e dimensões legadas do modal de Ordens',
        (tester) async {
          final overflows = <String>{};
          final defaultHandler = FlutterError.onError;
          FlutterError.onError = (details) {
            final line = details.exceptionAsString().split('\n').first;
            if (line.startsWith('A RenderFlex overflowed')) {
              overflows.add(line);
            } else {
              defaultHandler?.call(details);
            }
          };

          try {
            final service = _buildFictitiousHorasService();
            await pumpPainel(
              tester,
              theme: entry.value,
              viewportSize: const Size(1440, 900),
              textScale: 1.0,
              service: service,
            );

            expect(tester.takeException(), isNull);
            expect(overflows, isEmpty);

            final table = find.byType(DataTable);
            Finder inTable(Finder item) =>
                find.descendant(of: table, matching: item);
            Finder inFilter(Finder item) => find.descendant(
              of: find.byType(MultiSelectFilterDialog),
              matching: item,
            );

            await tapVisible(tester, find.text('Horas Extras'));
            expectHeBar(tester, 12, 20, 10);

            await tapVisible(tester, find.text('Todos os Colaboradores'));
            await tapFilterOption(tester, '$_kAna (101)');
            await tapVisible(tester, inFilter(find.text('Aplicar')));
            expect(tester.widget<DataTable>(table).rows.length, 1);
            expectHeBar(tester, 12, 12, 6);

            await tapVisible(tester, inTable(find.text('Ver')));
            final modal = find.byType(Dialog);
            expect(modal, findsOneWidget);
            Finder inModal(Finder item) =>
                find.descendant(of: modal, matching: item);

            expect(inModal(find.text('4900000101')), findsOneWidget);
            expect(inModal(find.text('4900000199')), findsOneWidget);
            expect(inModal(find.text('24.5')), findsOneWidget);
            expect(inModal(find.text('7.3')), findsOneWidget);

            // Verifica recuperação das dimensões, alinhamentos e espaçamentos legados de 9d5af11
            final dialogWidget = tester.widget<Dialog>(modal);
            final dialogSizedBox = dialogWidget.child! as SizedBox;
            expect(dialogSizedBox.width, closeTo(1224.0, 0.01));
            expect(dialogSizedBox.height, closeTo(675.0, 0.01));

            final tables = tester
                .widgetList<Table>(inModal(find.byType(Table)))
                .toList();
            expect(tables.length, 2);
            for (final t in tables) {
              expect(t.defaultVerticalAlignment, TableCellVerticalAlignment.top);
              expect(t.border!.top.width, 0.5);
            }

            final checkboxPadding = tester.widget<Padding>(
              find
                  .ancestor(
                    of: inModal(find.byType(Checkbox)).first,
                    matching: find.byType(Padding),
                  )
                  .first,
            );
            expect(
              checkboxPadding.padding,
              const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            );
            expect(
              find.descendant(
                of: inModal(find.byType(Table)).first,
                matching: find.byType(Center),
              ),
              findsNothing,
            );

            final headerSelText = tester.widget<Text>(inModal(find.text('Sel.')));
            expect(headerSelText.style?.fontWeight, FontWeight.w600);

            final titleText = tester.widget<Text>(
              inModal(find.text('Ordens — $_kAna')),
            );
            expect(titleText.style?.fontWeight, isNull);

            await tapVisible(tester, inModal(find.byIcon(Icons.close)));
            expect(modal, findsNothing);
            expect(tester.takeException(), isNull);
            expect(overflows, isEmpty);
          } finally {
            FlutterError.onError = defaultHandler;
          }
        },
      );
    }
  });
}
