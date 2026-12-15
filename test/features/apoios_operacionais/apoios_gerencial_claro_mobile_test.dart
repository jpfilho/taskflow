import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/utils/export_result.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/in_memory_task_apoio_repository.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_gerencial.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_situacao.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/apoios_gerencial_dashboard_view.dart';
import 'package:task2026/services/theme_service.dart';

Future<
  ({
    TaskApoioUiController controller,
    List<TaskApoioSolicitacao> solicitacoes,
    Map<String, TaskApoioSituacao> situacoes,
  })
>
_criarFixturesDemoOffline() async {
  final controller = TaskApoioUiController(
    repository: InMemoryTaskApoioRepository(),
    offlineStore: TaskApoioOfflineStore(
      persistence: InMemoryApoioPersistence(),
    ),
    disponibilidadeInicial: TaskApoioDisponibilidadeEstado.modoDemonstracao,
  );
  await controller.ativarModoDemonstracaoDev();
  final (solicitacoes, situacoes) =
      await controller.carregarDadosGanttIntegrado();
  return (
    controller: controller,
    solicitacoes: solicitacoes,
    situacoes: situacoes,
  );
}

Future<void> _pumpDashboard(
  WidgetTester tester, {
  required TaskApoioUiController controller,
  required List<TaskApoioSolicitacao> solicitacoes,
  required Map<String, TaskApoioSituacao> situacoes,
  required Size viewport,
  required AppTheme theme,
  double textScale = 1.6,
  String? divisaoAtualId = 'demo-div-frota',
  void Function(String filtroChave)? onSelecionarIndicador,
  Future<ExportResult> Function({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  })? onExportBytes,
}) async {
  await ThemeService.saveTheme(theme);
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.getThemeData(theme),
      home: MediaQuery(
        data: MediaQueryData(
          size: viewport,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: ApoiosGerencialDashboardView(
            controller: controller,
            solicitacoes: solicitacoes,
            situacoes: situacoes,
            usuarioAtualId: 'demo-user-1',
            usuarioAtualNome: 'Usuário Demo',
            divisaoAtualId: divisaoAtualId,
            onSelecionarIndicador: onSelecionarIndicador,
            onExportBytes: onExportBytes,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  testWidgets(
    'Claro mobile 360x800 a texto 1.6 melhora cabeçalho, filtros, indicadores e listas sem overflow',
    (tester) async {
      final fixtures = await _criarFixturesDemoOffline();
      addTearDown(fixtures.controller.dispose);
      final filtrosSelecionados = <String>[];
      final exportacoes = <({String filename, int bytesLen})>[];

      await _pumpDashboard(
        tester,
        controller: fixtures.controller,
        solicitacoes: fixtures.solicitacoes,
        situacoes: fixtures.situacoes,
        viewport: const Size(360, 800),
        theme: AppTheme.light,
        textScale: 1.6,
        onSelecionarIndicador: filtrosSelecionados.add,
        onExportBytes: ({
          required bytes,
          required filename,
          required mimeType,
        }) async {
          exportacoes.add((filename: filename, bytesLen: bytes.length));
          return ExportResult(
            success: true,
            filename: filename,
            pathOrLocation: 'browser',
            browserDownloadRequested: true,
          );
        },
      );

      final scrollable = find.byType(Scrollable).first;

      // 1. Cabeçalho e filtros: chips responsivos substituem SegmentedButton apertado
      expect(
        find.byType(SegmentedButton<TaskApoioGerencialPerspectiva>),
        findsNothing,
      );
      expect(find.text('Perspectiva'), findsOneWidget);
      for (final p in TaskApoioGerencialPerspectiva.values) {
        final chipFinder = find.ancestor(
          of: find.text(p.label),
          matching: find.byType(InkWell),
        );
        expect(chipFinder, findsOneWidget);
        final rect = tester.getRect(chipFinder);
        expect(rect.height, greaterThanOrEqualTo(44.0));
        expect(rect.right, lessThanOrEqualTo(360.0));
      }

      // Botão Exportar Excel ocupa largura total com alvo tátil adequado e callback preservado
      final exportBtn = find.byType(TFButton);
      expect(exportBtn, findsOneWidget);
      final exportRect = tester.getRect(exportBtn);
      expect(exportRect.width, greaterThanOrEqualTo(320.0));
      expect(exportRect.height, greaterThanOrEqualTo(44.0));
      await tester.tap(exportBtn);
      await tester.pumpAndSettle();
      expect(exportacoes, hasLength(1));
      expect(exportacoes.first.filename, endsWith('.xlsx'));
      expect(exportacoes.first.bytesLen, greaterThan(0));
      expect(
        find.textContaining('Relatório Excel (.xlsx) gerado com sucesso'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(
        tester.element(find.byType(ApoiosGerencialDashboardView)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // 2. Indicadores Operacionais: faixa cheia sem espaço morto e callbacks preservados
      final totalTile = find.ancestor(
        of: find.text('Total solicitações'),
        matching: find.byType(InkWell),
      );
      expect(totalTile, findsOneWidget);
      expect(
        find.descendant(of: totalTile, matching: find.text('9')),
        findsOneWidget,
      );
      expect(tester.getSize(totalTile).width, greaterThanOrEqualTo(330.0));
      await tester.ensureVisible(totalTile);
      await tester.pumpAndSettle();
      await tester.tap(totalTile);
      await tester.pumpAndSettle();
      expect(filtrosSelecionados, contains('todos'));

      final riscoLabel = find.text('Essenciais em risco');
      await tester.scrollUntilVisible(riscoLabel, 250, scrollable: scrollable);
      await tester.pumpAndSettle();
      final riscoTile = find.ancestor(
        of: riscoLabel,
        matching: find.byType(InkWell),
      );
      await tester.ensureVisible(riscoTile);
      await tester.pumpAndSettle();
      await tester.tap(riscoTile);
      await tester.pumpAndSettle();
      expect(filtrosSelecionados, contains('emRisco'));

      // 3. Desempenho entre Unidades: cards em largura cheia sem espaço morto
      final coberturaLabel = find.text('Cobertura temporal média');
      await tester.scrollUntilVisible(
        coberturaLabel,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      final coberturaCard = find
          .ancestor(
            of: coberturaLabel,
            matching: find.byType(Container),
          )
          .first;
      expect(tester.getSize(coberturaCard).width, greaterThanOrEqualTo(330.0));

      final reprogramacoesLabel = find.text('Reprogramações registradas');
      await tester.scrollUntilVisible(
        reprogramacoesLabel,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Sem dados suficientes'), findsWidgets);

      // 4. Listas — Distribuição por Unidade e Demanda por Tipo sem truncamento em 1 linha
      final distUnidadeTitulo = find.text('Distribuição por Unidade');
      await tester.scrollUntilVisible(
        distUnidadeTitulo,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      final unidadeEspecializada = find.text(
        'Divisão Técnica Especializada (Demo)',
      );
      await tester.scrollUntilVisible(
        unidadeEspecializada,
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      final unidadeText = tester.widget<Text>(unidadeEspecializada);
      expect(unidadeText.maxLines, isNull);
      expect(unidadeText.overflow, isNull);
      expect(find.textContaining('sol. ('), findsWidgets);

      final distTipoTitulo = find.text('Demanda por Tipo de Apoio');
      await tester.scrollUntilVisible(
        distTipoTitulo,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      final tipoFrota = find.text('Frota e veículos');
      await tester.scrollUntilVisible(tipoFrota, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(tipoFrota, findsOneWidget);

      // 5. Listas — Reunião Semanal: título com largura cheia, alto contraste na providência
      //    e botão Gantt Integrado posicionado abaixo sem esmagar o título
      final reuniaoTitulo = find.textContaining(
        'Reunião Semanal de Programação',
      );
      await tester.scrollUntilVisible(
        reuniaoTitulo,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      final primeiroGanttLabel = find.text('Gantt Integrado').first;
      await tester.scrollUntilVisible(
        primeiroGanttLabel,
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      final primeiroTitulo =
          find.textContaining('Cenário E1: Solicitante Norte').first;
      final primeiroCard = find.ancestor(
        of: primeiroTitulo,
        matching: find.byType(TFCard),
      );
      final providenciaFinder = find.descendant(
        of: primeiroCard,
        matching: find.textContaining('Providência:'),
      );
      final primeiroGanttBtn = find.descendant(
        of: primeiroCard,
        matching: find.byWidgetPredicate((w) => w is OutlinedButton),
      );
      expect(primeiroGanttBtn, findsOneWidget);

      final tituloRect = tester.getRect(primeiroTitulo);
      final ganttRect = tester.getRect(primeiroGanttBtn);
      expect(ganttRect.top, greaterThanOrEqualTo(tituloRect.bottom));
      expect(ganttRect.height, greaterThanOrEqualTo(44.0));
      expect(ganttRect.right, lessThanOrEqualTo(360.0));

      final providenciaText = tester.widget<Text>(providenciaFinder);
      expect(
        providenciaText.style?.color,
        equals(TFSemanticColors.light().warningForeground),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Claro mobile 390x844 a texto 1.6 preserva troca de perspectiva, cálculos e estados',
    (tester) async {
      final fixtures = await _criarFixturesDemoOffline();
      addTearDown(fixtures.controller.dispose);

      await _pumpDashboard(
        tester,
        controller: fixtures.controller,
        solicitacoes: fixtures.solicitacoes,
        situacoes: fixtures.situacoes,
        viewport: const Size(390, 844),
        theme: AppTheme.light,
        textScale: 1.6,
        divisaoAtualId: 'demo-div-frota',
      );

      final scrollable = find.byType(Scrollable).first;

      // Largura cheia aproveitada em 390px
      final totalTile = find.ancestor(
        of: find.text('Total solicitações'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(totalTile).width, greaterThanOrEqualTo(360.0));
      expect(
        find.descendant(of: totalTile, matching: find.text('9')),
        findsOneWidget,
      );

      // Troca para Unidade Prestadora (demo-div-frota possui 6 solicitações)
      await tester.tap(find.text('Unidade Prestadora'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: totalTile, matching: find.text('6')),
        findsOneWidget,
      );

      // Troca para Unidade Solicitante (demo-div-frota possui 0 enviadas -> estados vazios preservados)
      await tester.tap(find.text('Unidade Solicitante'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: totalTile, matching: find.text('0')),
        findsOneWidget,
      );

      final vazioReuniao = find.text(
        'Nenhuma pendência operacional aberta para a perspectiva selecionada.',
      );
      await tester.scrollUntilVisible(
        vazioReuniao,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(vazioReuniao, findsOneWidget);
      expect(find.text('Sem dados para distribuição.'), findsWidgets);

      // Retorna para Visão Consolidada e confere restauração do cálculo
      final consolidadaLabel = find.text('Visão Consolidada');
      await tester.scrollUntilVisible(
        consolidadaLabel,
        -250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(consolidadaLabel);
      await tester.pumpAndSettle();
      await tester.tap(consolidadaLabel);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: totalTile, matching: find.text('9')),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Claro compacto preserva abertura do diálogo Gantt Integrado a partir da lista de reunião',
    (tester) async {
      final fixtures = await _criarFixturesDemoOffline();
      addTearDown(fixtures.controller.dispose);

      await _pumpDashboard(
        tester,
        controller: fixtures.controller,
        solicitacoes: fixtures.solicitacoes,
        situacoes: fixtures.situacoes,
        viewport: const Size(720, 800),
        theme: AppTheme.light,
        textScale: 1.0,
      );

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.textContaining('Reunião Semanal de Programação'),
        250,
        scrollable: scrollable,
      );
      final ganttLabel = find.text('Gantt Integrado').first;
      await tester.scrollUntilVisible(ganttLabel, 250, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.ensureVisible(ganttLabel);
      await tester.pumpAndSettle();

      await tester.tap(ganttLabel);
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.textContaining('Gantt Integrado —'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Escuro e AXIA preservam layout original sem ativar o recorte do Claro',
    (tester) async {
      final fixtures = await _criarFixturesDemoOffline();
      addTearDown(fixtures.controller.dispose);

      for (final theme in const [AppTheme.dark, AppTheme.axia]) {
        await _pumpDashboard(
          tester,
          controller: fixtures.controller,
          solicitacoes: fixtures.solicitacoes,
          situacoes: fixtures.situacoes,
          viewport: const Size(390, 844),
          theme: theme,
          textScale: 1.0,
        );

        expect(
          find.byType(SegmentedButton<TaskApoioGerencialPerspectiva>),
          findsOneWidget,
        );
        expect(find.text('Perspectiva'), findsNothing);

        final totalTile = find.ancestor(
          of: find.text('Total solicitações'),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(totalTile).width, equals(170.0));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
