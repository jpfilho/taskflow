import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/ordem_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/activity_report_view.dart';

class _FakeNotaSAPService implements NotaSAPService {
  final Future<List<Map<String, dynamic>>> Function() _onGetNotasProgramadas;
  int calls = 0;

  _FakeNotaSAPService(this._onGetNotasProgramadas);

  @override
  Future<List<Map<String, dynamic>>> getNotasProgramadas() {
    calls++;
    return _onGetNotasProgramadas();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeOrdemService implements OrdemService {
  final Future<List<Map<String, dynamic>>> Function() _onGetOrdensProgramadas;
  int calls = 0;

  _FakeOrdemService(this._onGetOrdensProgramadas);

  @override
  Future<List<Map<String, dynamic>>> getOrdensProgramadas() {
    calls++;
    return _onGetOrdensProgramadas();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final DateTime _periodStart = DateTime(2026, 3, 1);
final DateTime _periodEnd = DateTime(2026, 3, 31);

List<Task> _buildSyntheticTasks() {
  return [
    Task(
      id: 'task-1',
      status: 'PROG',
      regional: 'SE',
      divisao: 'MANUT',
      tipo: 'PREVENTIVA',
      tarefa: 'Inspeção Transformador TR-01',
      executores: const ['Ana Costa', 'Bruno Lima'],
      coordenador: 'Carlos Silva',
      dataInicio: DateTime(2026, 3, 5),
      dataFim: DateTime(2026, 3, 10),
    ),
    Task(
      id: 'task-2',
      status: 'ANDA',
      regional: 'SE',
      divisao: 'MANUT',
      tipo: 'CORRETIVA',
      tarefa: 'Manutenção Disjuntor DJ-04',
      executor: 'Diego Alves',
      coordenador: 'Mariana Souza',
      dataInicio: DateTime(2026, 3, 12),
      dataFim: DateTime(2026, 3, 18),
    ),
  ];
}

List<Map<String, dynamic>> _buildSyntheticNotasResponse() {
  return [
    {
      'nota': NotaSAP(
        id: 'nota-2',
        nota: '100020',
        tipo: 'NM',
        descricao: 'Ajuste de relé de proteção',
        localInstalacao: 'SE-BETA-DJ04',
        sala: 'SALA-02',
        textPrioridade: 'Alta',
        statusSistema: 'MSPR',
      ),
      'tarefa': {
        'id': 'task-2',
        'data_inicio': '2026-03-12T08:00:00.000',
        'data_fim': '2026-03-18T17:00:00.000',
      },
    },
    {
      'nota': NotaSAP(
        id: 'nota-1',
        nota: '100010',
        tipo: 'NP',
        descricao: 'Inspeção termográfica no transformador',
        localInstalacao: 'SE-ALFA-TR01',
        sala: 'SALA-01',
        textPrioridade: 'Média',
        statusSistema: 'MSPN',
      ),
      'tarefa': {
        'id': 'task-1',
        'data_inicio': '2026-03-05T08:00:00.000',
        'data_fim': '2026-03-10T17:00:00.000',
      },
    },
    // Fora do período — deve ser ignorada
    {
      'nota': NotaSAP(
        id: 'nota-fora-periodo',
        nota: '100099',
        tipo: 'NM',
        descricao: 'Nota fora do período',
      ),
      'tarefa': {
        'id': 'task-1',
        'data_inicio': '2026-04-05T08:00:00.000',
        'data_fim': '2026-04-10T17:00:00.000',
      },
    },
    // Tarefa ausente da lista filtrada — deve ser ignorada
    {
      'nota': NotaSAP(
        id: 'nota-fora-filtro',
        nota: '100098',
        tipo: 'NM',
        descricao: 'Nota de tarefa não filtrada',
      ),
      'tarefa': {
        'id': 'task-inexistente',
        'data_inicio': '2026-03-08T08:00:00.000',
        'data_fim': '2026-03-09T17:00:00.000',
      },
    },
  ];
}

List<Map<String, dynamic>> _buildSyntheticOrdensResponse() {
  final ordem1 = Ordem(
    id: 'ordem-1',
    ordem: '500010',
    tipo: 'PREV',
    textoBreve: 'PREV_TR_01_INSPECAO',
    localInstalacao: 'SE-ALFA-TR01',
    sala: 'SALA-01',
    statusSistema: 'ABER',
    gpm: '210',
  );
  final ordem2 = Ordem(
    id: 'ordem-2',
    ordem: '500020',
    tipo: 'CORR',
    textoBreve: 'CORR_DJ_04_REPARO',
    localInstalacao: 'SE-BETA-DJ04',
    sala: 'SALA-02',
    statusSistema: 'LIB',
    gpm: '220',
  );

  return [
    {
      'ordem': ordem2,
      'tarefa': {
        'id': 'task-2',
        'data_inicio': '2026-03-12T08:00:00.000',
        'data_fim': '2026-03-18T17:00:00.000',
      },
    },
    {
      'ordem': ordem1,
      'tarefa': {
        'id': 'task-1',
        'data_inicio': '2026-03-05T08:00:00.000',
        'data_fim': '2026-03-10T17:00:00.000',
      },
    },
    // Par duplicado (ordem-1 + task-1) — deve ser deduplicado
    {
      'ordem': ordem1,
      'tarefa': {
        'id': 'task-1',
        'data_inicio': '2026-03-05T08:00:00.000',
        'data_fim': '2026-03-10T17:00:00.000',
      },
    },
    // Fora do período — deve ser ignorada
    {
      'ordem': Ordem(
        id: 'ordem-fora',
        ordem: '500099',
        tipo: 'PREV',
        textoBreve: 'ORDEM_FORA_PERIODO',
      ),
      'tarefa': {
        'id': 'task-1',
        'data_inicio': '2026-02-01T08:00:00.000',
        'data_fim': '2026-02-15T17:00:00.000',
      },
    },
  ];
}

double _contrastRatio(Color foreground, Color background) {
  final blendedFg = foreground.a < 1.0
      ? Color.alphaBlend(foreground, background)
      : foreground;
  final lumA = blendedFg.computeLuminance();
  final lumB = background.computeLuminance();
  final lighter = lumA > lumB ? lumA : lumB;
  final darker = lumA > lumB ? lumB : lumA;
  return (lighter + 0.05) / (darker + 0.05);
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

bool _isPrimaryFocusInside(WidgetTester tester, Finder containerFinder) {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  final containerElement = tester.element(containerFinder);
  var current = focusContext as Element;
  while (true) {
    if (identical(current, containerElement)) return true;
    Element? parent;
    current.visitAncestorElements((ancestor) {
      parent = ancestor;
      return false;
    });
    if (parent == null) return false;
    current = parent!;
  }
}

Widget _buildTestApp({
  required List<Task> tasks,
  required NotaSAPService notaSapService,
  required OrdemService ordemService,
  DateTime? startDate,
  DateTime? endDate,
  AppTheme appTheme = AppTheme.light,
  TFDensityMode densityMode = TFDensityMode.comfortable,
  double textScaleFactor = 1.0,
}) {
  final theme = ThemeService.getThemeData(appTheme, densityMode: densityMode);

  return MaterialApp(
    theme: theme,
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          textScaler: TextScaler.linear(textScaleFactor),
        ),
        child: child!,
      );
    },
    home: ActivityReportView(
      tasks: tasks,
      startDate: startDate ?? _periodStart,
      endDate: endDate ?? _periodEnd,
      notaSapService: notaSapService,
      ordemService: ordemService,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UI-ATIV-008 — Estrutura, recorte e folha branca A4', () {
    testWidgets(
      'filtra por período e tarefas ativas, deduplica ordens e preserva folha A4 branca com taskflow-report-root',
      (tester) async {
        _setViewport(tester, const Size(1440, 900));

        final notaService = _FakeNotaSAPService(
          () async => _buildSyntheticNotasResponse(),
        );
        final ordemService = _FakeOrdemService(
          () async => _buildSyntheticOrdensResponse(),
        );

        await tester.pumpWidget(
          _buildTestApp(
            tasks: _buildSyntheticTasks(),
            notaSapService: notaService,
            ordemService: ordemService,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(notaService.calls, 1);
        expect(ordemService.calls, 1);

        // Toolbar padronizada com terminologia preservada
        expect(
          find.text('Relatório do Período — 01/03/2026 a 31/03/2026'),
          findsOneWidget,
        );
        expect(find.text('2 notas'), findsOneWidget);
        expect(find.text('2 ordens'), findsOneWidget);
        expect(find.byType(TFStatusBadge), findsNWidgets(2));
        expect(find.text('Exportar Excel'), findsOneWidget);
        expect(find.text('Imprimir / Salvar PDF'), findsOneWidget);

        // Folha branca A4 paisagem com identificador taskflow-report-root e maxWidth 1123
        final rootFinder = find.byKey(const ValueKey('taskflow-report-root'));
        expect(rootFinder, findsOneWidget);

        final rootContainer = tester.widget<Container>(rootFinder);
        final decoration = rootContainer.decoration as BoxDecoration?;
        expect(decoration?.color, Colors.white);

        final constrainedAncestor = find.ancestor(
          of: rootFinder,
          matching: find.byWidgetPredicate(
            (w) => w is ConstrainedBox && w.constraints.maxWidth == 1123,
          ),
        );
        expect(constrainedAncestor, findsOneWidget);
        expect(tester.getSize(rootFinder).width, lessThanOrEqualTo(1123));

        // Conteúdo preservado do relatório
        expect(find.text('RELATÓRIO DE ATIVIDADES PROGRAMADAS'), findsOneWidget);
        expect(find.text('Período: 01/03/2026 a 31/03/2026'), findsOneWidget);
        expect(find.textContaining('Emissão:'), findsOneWidget);
        expect(find.text('NOTAS SAP PROGRAMADAS NO PERÍODO'), findsOneWidget);
        expect(find.text('ORDENS SAP PROGRAMADAS NO PERÍODO'), findsOneWidget);
        expect(find.text('2 registros'), findsNWidgets(2));
        expect(
          find.textContaining('Gerado pelo sistema TaskFlow ·'),
          findsOneWidget,
        );

        // Filtragem por período e deduplicação
        expect(find.text('100010'), findsOneWidget);
        expect(find.text('100020'), findsOneWidget);
        expect(find.text('100099'), findsNothing);
        expect(find.text('100098'), findsNothing);

        expect(find.text('500010'), findsOneWidget);
        expect(find.text('500020'), findsOneWidget);
        expect(find.text('500099'), findsNothing);

        // Ordenação padrão por número de nota e ordem
        expect(
          tester.getTopLeft(find.text('100010')).dy,
          lessThan(tester.getTopLeft(find.text('100020')).dy),
        );
        expect(
          tester.getTopLeft(find.text('500010')).dy,
          lessThan(tester.getTopLeft(find.text('500020')).dy),
        );
      },
    );

    testWidgets('recarrega consultas quando período ou lista de tarefas muda', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));

      final notaService = _FakeNotaSAPService(
        () async => _buildSyntheticNotasResponse(),
      );
      final ordemService = _FakeOrdemService(
        () async => _buildSyntheticOrdensResponse(),
      );
      final tasks = _buildSyntheticTasks();

      await tester.pumpWidget(
        _buildTestApp(
          tasks: tasks,
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pumpAndSettle();
      expect(notaService.calls, 1);
      expect(ordemService.calls, 1);

      await tester.pumpWidget(
        _buildTestApp(
          tasks: [tasks.first],
          startDate: DateTime(2026, 3, 1),
          endDate: DateTime(2026, 3, 15),
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pumpAndSettle();

      expect(notaService.calls, 2);
      expect(ordemService.calls, 2);
      expect(find.text('1 nota'), findsOneWidget);
      expect(find.text('1 ordem'), findsOneWidget);
      expect(find.text('1 registro'), findsNWidgets(2));
    });
  });

  group('UI-ATIV-008 — Estados relevantes (Carregamento, Vazio e Erro)', () {
    testWidgets('exibe estado de carregamento TFDS e desabilita comandos até concluir', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));

      final notasCompleter = Completer<List<Map<String, dynamic>>>();
      final ordensCompleter = Completer<List<Map<String, dynamic>>>();

      final notaService = _FakeNotaSAPService(() => notasCompleter.future);
      final ordemService = _FakeOrdemService(() => ordensCompleter.future);

      await tester.pumpWidget(
        _buildTestApp(
          tasks: _buildSyntheticTasks(),
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('activity-report-loading')),
        findsOneWidget,
      );
      expect(find.byType(TFLoading), findsNWidgets(2));
      expect(find.text('Carregando relatório de atividades...'), findsOneWidget);
      expect(find.text('Carregando registros...'), findsOneWidget);

      final excelBtnLoading = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-export-excel-button')),
      );
      final printBtnLoading = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-print-pdf-button')),
      );
      expect(excelBtnLoading.onPressed, isNull);
      expect(printBtnLoading.onPressed, isNull);

      notasCompleter.complete(_buildSyntheticNotasResponse());
      ordensCompleter.complete(_buildSyntheticOrdensResponse());
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('taskflow-report-root')), findsOneWidget);
      final excelBtnReady = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-export-excel-button')),
      );
      final printBtnReady = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-print-pdf-button')),
      );
      expect(excelBtnReady.onPressed, isNotNull);
      expect(printBtnReady.onPressed, isNotNull);
    });

    testWidgets('exibe mensagens de vazio quando não há notas nem ordens vinculadas', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));

      final notaService = _FakeNotaSAPService(() async => const []);
      final ordemService = _FakeOrdemService(() async => const []);

      await tester.pumpWidget(
        _buildTestApp(
          tasks: _buildSyntheticTasks(),
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 notas'), findsOneWidget);
      expect(find.text('0 ordens'), findsOneWidget);
      expect(
        find.text('Nenhuma nota SAP vinculada às atividades do período.'),
        findsOneWidget,
      );
      expect(
        find.text('Nenhuma ordem SAP vinculada às atividades do período.'),
        findsOneWidget,
      );
    });

    testWidgets('exibe estado de erro padronizado TFDS e permite recuperação via Tentar novamente', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));

      var shouldFail = true;
      final notaService = _FakeNotaSAPService(() async {
        if (shouldFail) {
          throw Exception('Falha simulada na consulta de notas');
        }
        return _buildSyntheticNotasResponse();
      });
      final ordemService = _FakeOrdemService(
        () async => _buildSyntheticOrdensResponse(),
      );

      await tester.pumpWidget(
        _buildTestApp(
          tasks: _buildSyntheticTasks(),
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('activity-report-error-state')),
        findsOneWidget,
      );
      expect(find.byType(TFEmptyState), findsOneWidget);
      expect(
        find.text('Não foi possível carregar o relatório'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Falha simulada na consulta de notas'),
        findsOneWidget,
      );
      expect(find.text('Falha ao carregar'), findsOneWidget);

      // Comandos de exportação desabilitados durante estado de erro
      final excelBtnError = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-export-excel-button')),
      );
      final printBtnError = tester.widget<TFButton>(
        find.byKey(const ValueKey('activity-report-print-pdf-button')),
      );
      expect(excelBtnError.onPressed, isNull);
      expect(printBtnError.onPressed, isNull);

      // Recuperação
      shouldFail = false;
      await tester.tap(
        find.byKey(const ValueKey('activity-report-retry-button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('activity-report-error-state')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('taskflow-report-root')), findsOneWidget);
      expect(find.text('2 notas'), findsOneWidget);
      expect(find.text('2 ordens'), findsOneWidget);
    });
  });

  group('UI-ATIV-008 — Temas (Claro, Escuro, AXIA), contraste e densidade', () {
    for (final appTheme in AppTheme.values) {
      testWidgets(
        'aplica superfície TFDS, mantém folha branca A4 e garante contraste AA no tema ${appTheme.name}',
        (tester) async {
          _setViewport(tester, const Size(1440, 900));

          final notaService = _FakeNotaSAPService(
            () async => _buildSyntheticNotasResponse(),
          );
          final ordemService = _FakeOrdemService(
            () async => _buildSyntheticOrdensResponse(),
          );

          await tester.pumpWidget(
            _buildTestApp(
              tasks: _buildSyntheticTasks(),
              notaSapService: notaService,
              ordemService: ordemService,
              appTheme: appTheme,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          final theme = ThemeService.getThemeData(appTheme);
          final tfColors = theme.extension<TaskFlowThemeExtension>()!.colors;

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, tfColors.background);

          final toolbarMaterial = tester.widget<Material>(
            find.byKey(const ValueKey('activity-report-toolbar')),
          );
          expect(toolbarMaterial.color, tfColors.surface);

          // Folha A4 permanece branca nos 3 temas
          final rootContainer = tester.widget<Container>(
            find.byKey(const ValueKey('taskflow-report-root')),
          );
          final rootDecoration = rootContainer.decoration as BoxDecoration;
          expect(rootDecoration.color, Colors.white);

          // Contraste AA (>= 4.5:1) na toolbar, contadores, selo navy e folha A4
          final navySurface =
              theme.appBarTheme.backgroundColor ?? TFPrimitiveColors.navy800;
          final navyFg = theme.appBarTheme.foregroundColor ?? Colors.white;
          expect(
            _contrastRatio(navyFg, navySurface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(tfColors.textPrimary, tfColors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(tfColors.textSecondary, tfColors.surfaceSecondary),
            greaterThanOrEqualTo(4.5),
          );

          final reportTitleText = tester.widget<Text>(
            find.text('RELATÓRIO DE ATIVIDADES PROGRAMADAS'),
          );
          expect(reportTitleText.style?.color, isNotNull);
          expect(
            _contrastRatio(reportTitleText.style!.color!, Colors.white),
            greaterThanOrEqualTo(4.5),
          );

          final periodText = tester.widget<Text>(
            find.text('Período: 01/03/2026 a 31/03/2026'),
          );
          expect(
            _contrastRatio(periodText.style!.color!, Colors.white),
            greaterThanOrEqualTo(4.5),
          );

          final footerText = tester.widget<Text>(
            find.textContaining('Gerado pelo sistema TaskFlow ·'),
          );
          expect(
            _contrastRatio(footerText.style!.color!, Colors.white),
            greaterThanOrEqualTo(4.5),
          );

          final notasSectionText = tester.widget<Text>(
            find.text('NOTAS SAP PROGRAMADAS NO PERÍODO'),
          );
          final ordensSectionText = tester.widget<Text>(
            find.text('ORDENS SAP PROGRAMADAS NO PERÍODO'),
          );
          expect(
            _contrastRatio(notasSectionText.style!.color!, Colors.white),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(ordensSectionText.style!.color!, Colors.white),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }

    testWidgets('preserva renderização estável nas densidades comfortable, compact e dense', (
      tester,
    ) async {
      _setViewport(tester, const Size(1366, 768));

      for (final mode in TFDensityMode.values) {
        final notaService = _FakeNotaSAPService(
          () async => _buildSyntheticNotasResponse(),
        );
        final ordemService = _FakeOrdemService(
          () async => _buildSyntheticOrdensResponse(),
        );

        await tester.pumpWidget(
          _buildTestApp(
            tasks: _buildSyntheticTasks(),
            notaSapService: notaService,
            ordemService: ordemService,
            densityMode: mode,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('taskflow-report-root')), findsOneWidget);
      }
    });
  });

  group('UI-ATIV-008 — Layout 1440x900, 1366x768, largura estreita e escala de texto', () {
    for (final viewport in const [Size(1440, 900), Size(1366, 768)]) {
      testWidgets(
        'encaixa toolbar, contadores, comandos e folha A4 sem overflow em ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          _setViewport(tester, viewport);

          final notaService = _FakeNotaSAPService(
            () async => _buildSyntheticNotasResponse(),
          );
          final ordemService = _FakeOrdemService(
            () async => _buildSyntheticOrdensResponse(),
          );

          await tester.pumpWidget(
            _buildTestApp(
              tasks: _buildSyntheticTasks(),
              notaSapService: notaService,
              ordemService: ordemService,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          final toolbarRect = tester.getRect(
            find.byKey(const ValueKey('activity-report-toolbar')),
          );
          final commandGroupRect = tester.getRect(
            find.byKey(const ValueKey('activity-report-command-group')),
          );
          final sheetRect = tester.getRect(
            find.byKey(const ValueKey('taskflow-report-root')),
          );

          expect(toolbarRect.right, lessThanOrEqualTo(viewport.width));
          expect(commandGroupRect.right, lessThanOrEqualTo(viewport.width));
          expect(sheetRect.width, lessThanOrEqualTo(1123));
          expect(sheetRect.right, lessThanOrEqualTo(viewport.width));
        },
      );
    }

    testWidgets(
      'mantém comandos agrupados e rotulados sem overflow em largura estreita',
      (tester) async {
        _setViewport(tester, const Size(680, 800));

        final notaService = _FakeNotaSAPService(
          () async => _buildSyntheticNotasResponse(),
        );
        final ordemService = _FakeOrdemService(
          () async => _buildSyntheticOrdensResponse(),
        );

        await tester.pumpWidget(
          _buildTestApp(
            tasks: _buildSyntheticTasks(),
            notaSapService: notaService,
            ordemService: ordemService,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final groupFinder = find.byKey(
          const ValueKey('activity-report-command-group'),
        );
        expect(groupFinder, findsOneWidget);
        final groupWidget = tester.widget<Container>(groupFinder);
        expect(groupWidget.decoration, isA<BoxDecoration>());

        // Ambos os comandos permanecem dentro do grupo e explicitamente rotulados
        expect(
          find.descendant(of: groupFinder, matching: find.text('Exportar Excel')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: groupFinder,
            matching: find.text('Imprimir / Salvar PDF'),
          ),
          findsOneWidget,
        );
        expect(tester.getRect(groupFinder).right, lessThanOrEqualTo(680));
      },
    );

    testWidgets(
      'mantém integridade visual sob escala de texto 1.25x e 1.5x em 1366x768',
      (tester) async {
        _setViewport(tester, const Size(1366, 768));

        for (final scale in const [1.25, 1.5]) {
          final notaService = _FakeNotaSAPService(
            () async => _buildSyntheticNotasResponse(),
          );
          final ordemService = _FakeOrdemService(
            () async => _buildSyntheticOrdensResponse(),
          );

          await tester.pumpWidget(
            _buildTestApp(
              tasks: _buildSyntheticTasks(),
              notaSapService: notaService,
              ordemService: ordemService,
              textScaleFactor: scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Exportar Excel'), findsOneWidget);
          expect(find.text('Imprimir / Salvar PDF'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('taskflow-report-root')),
            findsOneWidget,
          );
        }
      },
    );
  });

  group('UI-ATIV-008 — Teclado e acessibilidade', () {
    testWidgets(
      'permite focar comandos da toolbar com Tab e ordenar tabela via Enter/Espaço',
      (tester) async {
        _setViewport(tester, const Size(1440, 900));

        final notaService = _FakeNotaSAPService(
          () async => _buildSyntheticNotasResponse(),
        );
        final ordemService = _FakeOrdemService(
          () async => _buildSyntheticOrdensResponse(),
        );

        await tester.pumpWidget(
          _buildTestApp(
            tasks: _buildSyntheticTasks(),
            notaSapService: notaService,
            ordemService: ordemService,
          ),
        );
        await tester.pumpAndSettle();

        // Navegação por Tab alcança Exportar Excel e Imprimir / Salvar PDF
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isPrimaryFocusInside(
            tester,
            find.byKey(const ValueKey('activity-report-export-excel-button')),
          ),
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isPrimaryFocusInside(
            tester,
            find.byKey(const ValueKey('activity-report-print-pdf-button')),
          ),
          isTrue,
        );

        // Avança com Tab até a coluna "Nota" (1o Tab = '#', 2o Tab = 'Nota') e ativa por Enter/Espaço
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isPrimaryFocusInside(
            tester,
            find.ancestor(
              of: find.text('Nota'),
              matching: find.byType(InkWell),
            ),
          ),
          isTrue,
        );

        // 1o Enter: ordenação crescente explícita na coluna Nota
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('100010')).dy,
          lessThan(tester.getTopLeft(find.text('100020')).dy),
        );

        // 2o Space: inverte para decrescente (100020 antes de 100010)
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('100020')).dy,
          lessThan(tester.getTopLeft(find.text('100010')).dy),
        );
      },
    );

    testWidgets('ativa botão Tentar novamente via teclado (Enter) no estado de erro', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));

      var shouldFail = true;
      final notaService = _FakeNotaSAPService(() async {
        if (shouldFail) {
          throw Exception('Erro de rede simulado');
        }
        return _buildSyntheticNotasResponse();
      });
      final ordemService = _FakeOrdemService(
        () async => _buildSyntheticOrdensResponse(),
      );

      await tester.pumpWidget(
        _buildTestApp(
          tasks: _buildSyntheticTasks(),
          notaSapService: notaService,
          ordemService: ordemService,
        ),
      );
      await tester.pumpAndSettle();

      shouldFail = false;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        _isPrimaryFocusInside(
          tester,
          find.byKey(const ValueKey('activity-report-retry-button')),
        ),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('taskflow-report-root')), findsOneWidget);
      expect(notaService.calls, 2);
    });
  });

  group('UI-ATIV-008 — Fronteira de exportação sem arquivo real nem e-mail', () {
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
        throw PlatformException(
          code: 'TEST_NO_DISK',
          message: 'Exportação interceptada sem gravação em disco',
        );
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
    });

    testWidgets(
      'percorre rotina de geração Excel em memória e trata erro na fronteira sem gravar arquivo real',
      (tester) async {
        _setViewport(tester, const Size(1440, 900));

        final notaService = _FakeNotaSAPService(
          () async => _buildSyntheticNotasResponse(),
        );
        final ordemService = _FakeOrdemService(
          () async => _buildSyntheticOrdensResponse(),
        );

        await tester.pumpWidget(
          _buildTestApp(
            tasks: _buildSyntheticTasks(),
            notaSapService: notaService,
            ordemService: ordemService,
          ),
        );
        await tester.pumpAndSettle();

        final excelButtonFinder = find.byKey(
          const ValueKey('activity-report-export-excel-button'),
        );
        await tester.tap(excelButtonFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Erro ao exportar Excel:'), findsOneWidget);

        // Botão volta ao estado pronto após finally
        final restoredButton = tester.widget<TFButton>(excelButtonFinder);
        expect(restoredButton.loading, isFalse);
        expect(restoredButton.onPressed, isNotNull);
        expect(find.text('Exportar Excel'), findsOneWidget);
      },
    );
  });
}
