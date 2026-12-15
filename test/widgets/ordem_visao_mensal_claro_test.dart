import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/ordem_visao_mensal_view.dart';

import '../integracao_local/captura_r3.dart';

const String _localLongo =
    'Subestação Regional Norte — Pátio 230kV Transformação Setor B';

List<Ordem> _criarOrdensFicticias(int anoBase) {
  final anoProximo = anoBase + 1;
  return [
    Ordem(
      id: 'ord-1',
      ordem: 'ORD-9001',
      inicioBase: DateTime(anoBase, 1, 5),
      fimBase: DateTime(anoBase, 1, 25),
      tolerancia: DateTime(anoBase, 1, 15),
      statusSistema: 'ABER',
      textoBreve: 'Inspeção termográfica no transformador de potência',
      local: _localLongo,
      sala: 'Sala Relés 01',
    ),
    Ordem(
      id: 'ord-2',
      ordem: 'ORD-9002',
      inicioBase: DateTime(anoBase, 2, 10),
      fimBase: DateTime(anoBase, 2, 14),
      tolerancia: DateTime(anoBase, 2, 28),
      statusSistema: 'ABER',
      textoBreve: 'Verificação de disjuntores de linha',
      local: 'SE Sul — Subestação de Distribuição 138kV',
      sala: 'Sala Comando',
    ),
    Ordem(
      id: 'ord-3',
      ordem: 'ORD-9003',
      inicioBase: DateTime(anoBase, 3, 10),
      fimBase: DateTime(anoBase, 3, 12),
      tolerancia: DateTime(anoBase, 3, 20),
      statusSistema: 'ENCE',
      textoBreve: 'Aferição de proteção diferencial concluída',
      local: 'Subestação Centro Oeste — Setor Proteção',
      sala: 'Sala Proteção',
    ),
    Ordem(
      id: 'ord-4',
      ordem: 'ORD-9004',
      inicioBase: DateTime(anoProximo, 2, 10),
      fimBase: DateTime(anoProximo, 2, 18),
      tolerancia: DateTime(anoProximo, 2, 28),
      statusSistema: 'ABER',
      textoBreve: 'Programação anual exercício seguinte',
      local: 'Subestação Leste Expansão',
      sala: 'Sala 04',
    ),
    Ordem(
      id: 'ord-5',
      ordem: 'ORD-9005',
      statusSistema: 'ABER',
      textoBreve: 'Ordem sintética sem datas definidas',
      local: 'SE Apoio',
    ),
  ];
}

Map<String, List<Map<String, dynamic>>> _criarVinculosFicticios(int anoBase) {
  return {
    'ord-1': [
      {
        'tarefa': {
          'id': 'task-1',
          'tarefa': 'Manutenção preventiva transformador TR-01',
          'data_inicio': DateTime(anoBase, 1, 5).toIso8601String(),
          'data_fim': DateTime(anoBase, 1, 25).toIso8601String(),
        },
      },
    ],
  };
}

List<Ordem> _criarOrdensLegadoCompativeis(int anoBase) {
  return [
    Ordem(
      id: 'ord-leg-1',
      ordem: 'ORD-10',
      inicioBase: DateTime(anoBase, 1, 5),
      fimBase: DateTime(anoBase, 1, 12),
      tolerancia: DateTime(anoBase, 1, 20),
      statusSistema: 'ABER',
      textoBreve: 'Inspeção de rotina',
      local: 'SE-01',
      sala: 'S1',
    ),
  ];
}

Map<String, List<Map<String, dynamic>>> _criarVinculosLegadoCompativeis(
  int anoBase,
) {
  return {
    'ord-leg-1': [
      {
        'tarefa': {
          'id': 'task-leg-1',
          'tarefa': 'Tarefa preventiva',
          'data_inicio': DateTime(anoBase, 1, 5).toIso8601String(),
          'data_fim': DateTime(anoBase, 1, 12).toIso8601String(),
        },
      },
    ],
  };
}

Future<void> _pumpVisaoMensal(
  WidgetTester tester, {
  required Size viewportSize,
  required AppTheme appTheme,
  double textScale = 1.0,
  required List<Ordem> ordens,
  Map<String, List<Map<String, dynamic>>> ordensProgramadasInfo = const {},
  void Function(Ordem ordem)? onOrdemTap,
  Set<String> selectedOrdemIds = const {},
  void Function(String ordemId, bool selected)? onToggleOrdemSelection,
  void Function(List<String> ordemIds, bool selected)? onToggleAllSelection,
  void Function(Ordem ordem)? onCriarTarefa,
  void Function(Ordem ordem)? onVincularTarefa,
  void Function(String taskId)? onVisualizarTarefa,
  void Function(String taskId)? onEditarTarefa,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(appTheme);
  addTearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(ThemeService.getCurrentTheme()),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(
        body: OrdemVisaoMensalView(
          ordens: ordens,
          ordensProgramadasInfo: ordensProgramadasInfo,
          onOrdemTap: onOrdemTap,
          selectedOrdemIds: selectedOrdemIds,
          onToggleOrdemSelection: onToggleOrdemSelection,
          onToggleAllSelection: onToggleAllSelection,
          onCriarTarefa: onCriarTarefa,
          onVincularTarefa: onVincularTarefa,
          onVisualizarTarefa: onVisualizarTarefa,
          onEditarTarefa: onEditarTarefa,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final anoBase = DateTime.now().year;
  final anoProximo = anoBase + 1;

  group('UI-SAP-009 Visão Mensal de Ordens — Tema Claro e preservação legada',
      () {
    for (final viewport in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('filtro de tolerância pode ser removido no ano sem resultado em $viewport', (tester) async {
        await prepararCapturaR3(tester);
        await _pumpVisaoMensal(
          tester,
          viewportSize: viewport,
          appTheme: AppTheme.light,
          ordens: _criarOrdensFicticias(anoBase),
          ordensProgramadasInfo: _criarVinculosFicticios(anoBase),
        );

        await tester.tap(find.widgetWithText(FilterChip, '1 acima da tolerância'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Próximo ano'));
        await tester.pumpAndSettle();

        final chip = find.widgetWithText(FilterChip, '0 acima da tolerância');
        expect(tester.widget<FilterChip>(chip).selected, isTrue);
        expect(find.text('Nenhuma ordem acima da tolerância em $anoProximo'), findsOneWidget);
        expect(find.text('ORD-9004'), findsNothing);
        await capturarR3(tester, 'ordens-mensal-filtro-ativo');

        final limpar = find.text('Limpar filtro de tolerância');
        await tester.ensureVisible(limpar);
        await tester.tap(limpar);
        await tester.pumpAndSettle();
        expect(find.text('Programação Global — $anoProximo'), findsOneWidget);
        expect(find.text('ORD-9004'), findsOneWidget);
        expect(chip, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'fluxos reais em 390 px no Claro: mês e limpar, ano, tolerância, local longo e callback',
      (tester) async {
        final tappedOrdens = <Ordem>[];
        final toggledSelections = <(String, bool)>[];

        await _pumpVisaoMensal(
          tester,
          viewportSize: const Size(390, 844),
          appTheme: AppTheme.light,
          ordens: _criarOrdensFicticias(anoBase),
          ordensProgramadasInfo: _criarVinculosFicticios(anoBase),
          onOrdemTap: tappedOrdens.add,
          onToggleOrdemSelection: (id, selected) =>
              toggledSelections.add((id, selected)),
        );

        expect(tester.takeException(), isNull);

        // Cabeçalho anual completo dentro da largura do celular
        final titleFinder = find.text('Programação Global — $anoBase');
        expect(titleFinder, findsOneWidget);
        final titleRect = tester.getRect(titleFinder);
        expect(titleRect.left, greaterThanOrEqualTo(0));
        expect(titleRect.right, lessThanOrEqualTo(390));

        // Local longo e estado distintos, completos e dentro da viewport
        final localFinder = find.text(_localLongo);
        final statusFinder = find.text('Programada');
        expect(localFinder, findsOneWidget);
        expect(statusFinder, findsOneWidget);

        final localRect = tester.getRect(localFinder);
        final statusRect = tester.getRect(statusFinder);
        expect(localRect.left, greaterThanOrEqualTo(0));
        expect(localRect.right, lessThanOrEqualTo(390));
        expect(statusRect.left, greaterThanOrEqualTo(0));
        expect(statusRect.right, lessThanOrEqualTo(390));
        expect(localRect.overlaps(statusRect), isFalse);
        expect(localRect.top, greaterThanOrEqualTo(statusRect.bottom));

        // Clicar na ordem e na seleção confirma os callbacks
        await tester.tap(find.text('ORD-9001'));
        await tester.pumpAndSettle();
        expect(tappedOrdens.map((o) => o.id).toList(), ['ord-1']);

        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();
        expect(toggledSelections, [('ord-1', true)]);

        // Alterar mês na faixa de 12 meses e confirmar chip alcançável
        final fevCardFinder = find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.text('Fev'),
        );
        await tester.tap(fevCardFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final monthChipFinder = find.widgetWithText(InputChip, 'Mês: Fev');
        expect(monthChipFinder, findsOneWidget);
        final chipRect = tester.getRect(monthChipFinder);
        expect(chipRect.left, greaterThanOrEqualTo(0));
        expect(chipRect.right, lessThanOrEqualTo(390));
        expect(find.text('ORD-9002'), findsOneWidget);
        expect(find.text('ORD-9001'), findsNothing);

        // Limpar filtro de mês pelo botão de exclusão do chip
        final deleteChipIcon = find.descendant(
          of: monthChipFinder,
          matching: find.byType(Icon),
        );
        await tester.tap(deleteChipIcon);
        await tester.pumpAndSettle();
        expect(monthChipFinder, findsNothing);
        expect(find.text('ORD-9001'), findsOneWidget);

        // Filtrar acima da tolerância e limpar novamente
        final tolFilterFinder =
            find.widgetWithText(FilterChip, '1 acima da tolerância');
        expect(tolFilterFinder, findsOneWidget);
        await tester.tap(tolFilterFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('ORD-9001'), findsOneWidget);
        expect(find.text('Tarefa +10d após tolerância'), findsOneWidget);
        expect(find.text('ORD-9002'), findsNothing);

        await tester.tap(tolFilterFinder);
        await tester.pumpAndSettle();
        expect(find.text('ORD-9002'), findsOneWidget);

        // Trocar ano para o próximo exercício e voltar
        await tester.tap(find.byTooltip('Próximo ano'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Programação Global — $anoProximo'), findsOneWidget);
        expect(find.text('ORD-9004'), findsOneWidget);
        expect(find.text('ORD-9001'), findsNothing);

        await tester.tap(find.byTooltip('Ano anterior'));
        await tester.pumpAndSettle();
        expect(find.text('Programação Global — $anoBase'), findsOneWidget);
        expect(find.text('ORD-9001'), findsOneWidget);
      },
    );

    testWidgets(
      'sem render exception em 390 px com texto a 1,6x no Claro (com chip de mês, local longo e alerta)',
      (tester) async {
        final tappedOrdens = <Ordem>[];

        await _pumpVisaoMensal(
          tester,
          viewportSize: const Size(390, 844),
          appTheme: AppTheme.light,
          textScale: 1.6,
          ordens: _criarOrdensFicticias(anoBase),
          ordensProgramadasInfo: _criarVinculosFicticios(anoBase),
          onOrdemTap: tappedOrdens.add,
          onToggleOrdemSelection: (_, __) {},
        );

        expect(tester.takeException(), isNull);

        // Título anual e navegação sem corte/overflow
        final titleRect =
            tester.getRect(find.text('Programação Global — $anoBase'));
        final prevRect = tester.getRect(find.byTooltip('Ano anterior'));
        final nextRect = tester.getRect(find.byTooltip('Próximo ano'));
        expect(titleRect.left, greaterThanOrEqualTo(0));
        expect(titleRect.right, lessThanOrEqualTo(390));
        expect(prevRect.left, greaterThanOrEqualTo(0));
        expect(nextRect.right, lessThanOrEqualTo(390));

        // Local longo e estado distintos, completos e dentro de 390 px
        final localFinder = find.text(_localLongo);
        final statusFinder = find.text('Programada');
        expect(localFinder, findsOneWidget);
        expect(statusFinder, findsOneWidget);

        final localRect = tester.getRect(localFinder);
        final statusRect = tester.getRect(statusFinder);
        expect(localRect.left, greaterThanOrEqualTo(0));
        expect(localRect.right, lessThanOrEqualTo(390));
        expect(statusRect.left, greaterThanOrEqualTo(0));
        expect(statusRect.right, lessThanOrEqualTo(390));
        expect(localRect.overlaps(statusRect), isFalse);

        // Clicar na ordem funciona com texto a 1,6x
        await tester.ensureVisible(find.text('ORD-9001'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('ORD-9001'));
        await tester.pumpAndSettle();
        expect(tappedOrdens.map((o) => o.id).toList(), ['ord-1']);

        // Alerta de tolerância alcançável e sem overflow no card
        final listScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        final alertaFinder = find.text('Tarefa +10d após tolerância');
        await tester.scrollUntilVisible(
          alertaFinder,
          120,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final alertaRect = tester.getRect(alertaFinder);
        expect(alertaRect.left, greaterThanOrEqualTo(0));
        expect(alertaRect.right, lessThanOrEqualTo(390));

        // Selecionar mês e limpar chip a 1,6x sem exceção
        final fevCardFinder = find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.text('Fev'),
        );
        await tester.tap(fevCardFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final chipFinder = find.widgetWithText(InputChip, 'Mês: Fev');
        expect(chipFinder, findsOneWidget);
        final chipRect = tester.getRect(chipFinder);
        expect(chipRect.left, greaterThanOrEqualTo(0));
        expect(chipRect.right, lessThanOrEqualTo(390));

        await tester.tap(
          find.descendant(of: chipFinder, matching: find.byType(Icon)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(chipFinder, findsNothing);

        // Filtrar acima da tolerância a 1,6x sem exceção
        final tolFilterFinder =
            find.widgetWithText(FilterChip, '1 acima da tolerância');
        await tester.tap(tolFilterFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('ORD-9001'), findsOneWidget);
      },
    );

    testWidgets(
      'sem render exception em 360 px com texto a 1,6x no Claro',
      (tester) async {
        await _pumpVisaoMensal(
          tester,
          viewportSize: const Size(360, 800),
          appTheme: AppTheme.light,
          textScale: 1.6,
          ordens: _criarOrdensFicticias(anoBase),
          ordensProgramadasInfo: _criarVinculosFicticios(anoBase),
          onToggleOrdemSelection: (_, __) {},
        );

        expect(tester.takeException(), isNull);
        final localRect = tester.getRect(find.text(_localLongo));
        final statusRect = tester.getRect(find.text('Programada'));
        expect(localRect.right, lessThanOrEqualTo(360));
        expect(statusRect.right, lessThanOrEqualTo(360));
        expect(localRect.overlaps(statusRect), isFalse);

        final fevCardFinder = find.descendant(
          of: find.byType(SingleChildScrollView).first,
          matching: find.text('Fev'),
        );
        await tester.tap(fevCardFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.widgetWithText(InputChip, 'Mês: Fev'), findsOneWidget);
      },
    );

    testWidgets(
      'desktop Claro (1440 px) sem overflow com locais longos e status, preservando altura e tooltip',
      (tester) async {
        final tappedOrdens = <Ordem>[];

        await _pumpVisaoMensal(
          tester,
          viewportSize: const Size(1440, 900),
          appTheme: AppTheme.light,
          ordens: _criarOrdensFicticias(anoBase),
          ordensProgramadasInfo: _criarVinculosFicticios(anoBase),
          onOrdemTap: tappedOrdens.add,
          onToggleOrdemSelection: (_, __) {},
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Programação Global — $anoBase'), findsOneWidget);
        expect(find.text('Ordem / Descrição'), findsOneWidget);
        expect(find.text('Local'), findsOneWidget);
        expect(find.text('Sala'), findsOneWidget);
        expect(find.text('Status'), findsOneWidget);
        expect(find.text('Período'), findsOneWidget);
        expect(find.text('Tolerância'), findsOneWidget);
        expect(find.text('Ações'), findsOneWidget);

        // Todas as ordens do ano com locais longos e ambos os status sem overflow
        expect(find.text('ORD-9001'), findsOneWidget);
        expect(find.text('ORD-9002'), findsOneWidget);
        expect(find.text('ORD-9003'), findsOneWidget);
        expect(find.text('Programada'), findsOneWidget);
        expect(find.text('Não programada'), findsNWidgets(2));

        // Altura original da linha (68 px) e tooltip com valor inteiro do local
        final rowInkWell = find
            .ancestor(
              of: find.text('ORD-9001'),
              matching: find.byType(InkWell),
            )
            .first;
        expect(tester.getSize(rowInkWell).height, 68.0);
        expect(
          find.byTooltip('Local: $_localLongo\nSala: Sala Relés 01'),
          findsOneWidget,
        );

        await tester.tap(find.text('ORD-9001'));
        await tester.pumpAndSettle();
        expect(tappedOrdens.map((o) => o.id).toList(), ['ord-1']);
      },
    );

    for (final tema in [AppTheme.dark, AppTheme.axia]) {
      testWidgets(
        'preserva composição original do tema legado ${tema.name} com fixture compatível (mobile e desktop)',
        (tester) async {
          final tappedOrdens = <Ordem>[];

          // Mobile legado com fixture curta e escala compatível
          await _pumpVisaoMensal(
            tester,
            viewportSize: const Size(520, 844),
            appTheme: tema,
            textScale: 0.7,
            ordens: _criarOrdensLegadoCompativeis(anoBase),
            ordensProgramadasInfo: _criarVinculosLegadoCompativeis(anoBase),
            onOrdemTap: tappedOrdens.add,
            onToggleOrdemSelection: (_, __) {},
          );

          expect(tester.takeException(), isNull);
          final ctx = tester.element(find.byType(OrdemVisaoMensalView));
          if (tema == AppTheme.dark) {
            expect(Theme.of(ctx).brightness, Brightness.dark);
          } else {
            expect(Theme.of(ctx).colorScheme.primary, ThemeService.axiaBlue);
          }

          // Hierarquia original no cabeçalho anual (Row sem Flexible)
          final headerRow = find
              .ancestor(
                of: find.text('Programação Global — $anoBase'),
                matching: find.byType(Row),
              )
              .first;
          expect(
            find.descendant(of: headerRow, matching: find.byType(Flexible)),
            findsNothing,
          );

          // Hierarquia original no card mobile: TFStatusBadge de local e estado na mesma linha, sem ícone de local
          expect(find.byIcon(Icons.location_on_outlined), findsNothing);
          final localBadge = find.widgetWithText(TFStatusBadge, 'SE-01');
          final statusBadge = find.widgetWithText(TFStatusBadge, 'Programada');
          expect(localBadge, findsOneWidget);
          expect(statusBadge, findsOneWidget);
          expect(
            (tester.getRect(localBadge).center.dy -
                    tester.getRect(statusBadge).center.dy)
                .abs(),
            lessThan(4),
          );

          await tester.tap(find.text('ORD-10'));
          await tester.pumpAndSettle();
          expect(tappedOrdens.map((o) => o.id).toList(), ['ord-leg-1']);

          // Desktop legado com fixture curta e escala compatível preservando TFStatusBadge
          await _pumpVisaoMensal(
            tester,
            viewportSize: const Size(1280, 800),
            appTheme: tema,
            textScale: 0.7,
            ordens: _criarOrdensLegadoCompativeis(anoBase),
            ordensProgramadasInfo: _criarVinculosLegadoCompativeis(anoBase),
            onToggleOrdemSelection: (_, __) {},
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Ordem / Descrição'), findsOneWidget);
          expect(find.text('ORD-10'), findsOneWidget);
          expect(find.widgetWithText(TFStatusBadge, 'SE-01'), findsOneWidget);
          expect(
            find.widgetWithText(TFStatusBadge, 'Programada'),
            findsOneWidget,
          );
        },
      );
    }
  });
}
