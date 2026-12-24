import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/si_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/si_view.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

import '../integracao_local/captura_r3.dart';

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final bool defaultsToTable;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.defaultsToTable,
  });
}

const List<_ViewportCase> _viewports = [
  _ViewportCase(
    label: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
    defaultsToTable: true,
  ),
  _ViewportCase(
    label: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
    defaultsToTable: true,
  ),
  _ViewportCase(
    label: '768x900/160%',
    size: Size(768, 900),
    textScale: 1.6,
    defaultsToTable: true,
  ),
  _ViewportCase(
    label: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
    defaultsToTable: true,
  ),
];

List<SI> _buildFixtureSIs() {
  return [
    SI(
      id: 'si-1',
      solicitacao: 'SI-FICT-001',
      tipo: 'T5',
      textoBreve:
          'Manutenção preventiva fictícia no disjuntor principal da baia 04 com inspeção termográfica e calibração dos relés de proteção',
      local: 'SE ALFA 230KV',
      localInstalacao: 'SE-ALFA-230KV-BAIA-04-DJ01',
      atribAT: 'AT-FICT-901',
      criadoPor: 'Ana Ficticia',
      cen: 'CEN1',
      cntrTrab: 'MNSE.ALF',
      statusSistema: 'CAPC',
      statusUsuario: 'APRV',
      dataCriacao: DateTime(2026, 3, 1),
      dataInicio: DateTime(2026, 12, 7),
      horaInicio: '08:30:00',
      dataFim: DateTime(2099, 12, 10),
      horaFim: '17:45:00',
      dataImportacao: DateTime(2026, 3, 2),
    ),
    SI(
      id: 'si-2',
      solicitacao: 'SI-FICT-002',
      tipo: 'T1',
      textoBreve:
          'Revisão fictícia do circuito de proteção com substituição urgente de seccionadora auxiliar no setor sul e bloqueio coordenado',
      local: 'SE BETA 500KV',
      localInstalacao: 'SE-BETA-500KV-SETOR-SUL-SC02',
      atribAT: 'AT-FICT-902',
      criadoPor: 'Carlos Exemplo',
      cen: 'CEN2',
      cntrTrab: 'MNSE.BET',
      statusSistema: 'CRI.',
      statusUsuario: 'CRSI',
      dataCriacao: DateTime(2026, 1, 5),
      dataInicio: DateTime(2026, 1, 10),
      horaInicio: '07:00:00',
      dataFim: DateTime(2020, 1, 15),
      horaFim: '16:15:00',
      dataImportacao: DateTime(2026, 1, 6),
    ),
    SI(
      id: 'si-3',
      solicitacao: 'SI-FICT-003',
      tipo: 'T7',
      textoBreve:
          'Verificação final fictícia concluída no transformador de serviços auxiliares',
      local: 'SE GAMA 138KV',
      localInstalacao: 'SE-GAMA-138KV-TR01',
      atribAT: 'AT-FICT-903',
      criadoPor: 'Marina Modelo',
      cen: 'CEN3',
      cntrTrab: 'MNSE.GAM',
      statusSistema: 'ENCE',
      statusUsuario: 'CONC',
      dataCriacao: DateTime(2025, 10, 20),
      dataInicio: DateTime(2025, 11, 1),
      horaInicio: '09:00:00',
      dataFim: DateTime(2025, 11, 5),
      horaFim: '18:00:00',
      dataImportacao: DateTime(2025, 11, 6),
    ),
  ];
}

List<Map<String, dynamic>> _buildFixtureProgramadas(List<SI> sis) {
  final si1 = sis[0];
  final si3 = sis[2];
  return [
    {
      'vinculo_id': 'vinc-1',
      'vinculado_em': DateTime(2026, 3, 4),
      'si': si1,
      'tarefa': {
        'id': 'task-1',
        'tarefa': 'Inspeção de Disjuntor Baia 04 - Equipe Norte',
        'status': 'PROG',
        'data_inicio': '2026-12-07T08:30:00',
        'data_fim': '2099-12-10T17:45:00',
      },
    },
    {
      'vinculo_id': 'vinc-2',
      'vinculado_em': DateTime(2026, 3, 2),
      'si': si1,
      'tarefa': {
        'id': 'task-2',
        'tarefa': 'Apoio Termográfico Subestação Alfa',
        'status': 'ANDA',
        'data_inicio': '2026-12-08T09:00:00',
        'data_fim': '2099-12-11T16:00:00',
      },
    },
    {
      'vinculo_id': 'vinc-3',
      'vinculado_em': DateTime(2025, 11, 2),
      'si': si3,
      'tarefa': {
        'id': 'task-3',
        'tarefa': 'Relatório Técnico TR01 Subestação Gama',
        'status': 'PEND',
        'data_inicio': '2025-11-01T09:00:00',
        'data_fim': '2025-11-05T18:00:00',
      },
    },
  ];
}

class _FakeSIService implements SIService {
  final List<SI> sis;
  final List<Map<String, dynamic>> programadas;

  String? lastOrderBy;
  bool? lastAscending;
  bool falharNoVinculo = false;
  final vinculosEnviados = <(String, String)>[];

  _FakeSIService({required this.sis, required this.programadas});

  @override
  Future<void> vincularSITarefa(String taskId, String siId) async {
    vinculosEnviados.add((taskId, siId));
    if (falharNoVinculo) throw StateError('Vínculo não confirmado no teste');
  }

  List<SI> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) {
    return sis.where((si) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(si.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final loc = (si.local ?? si.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => loc.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(si.statusUsuario)) return false;
      }
      if (dataInicio != null &&
          (si.dataInicio == null || si.dataInicio!.isBefore(dataInicio))) {
        return false;
      }
      if (dataFim != null &&
          (si.dataFim == null || si.dataFim!.isAfter(dataFim))) {
        return false;
      }
      return true;
    }).toList();
  }

  int _compareNullableString(String? a, String? b) =>
      (a ?? '').compareTo(b ?? '');

  int _compareNullableDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  @override
  Future<List<SI>> getAllSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
    String? orderBy,
    bool ascending = false,
  }) async {
    lastOrderBy = orderBy;
    lastAscending = ascending;
    final filtered = _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );

    final col = orderBy ?? 'data_inicio';
    filtered.sort((a, b) {
      int cmp;
      switch (col) {
        case 'solicitacao':
          cmp = a.solicitacao.compareTo(b.solicitacao);
          break;
        case 'tipo':
          cmp = _compareNullableString(a.tipo, b.tipo);
          break;
        case 'texto_breve':
          cmp = _compareNullableString(a.textoBreve, b.textoBreve);
          break;
        case 'status_sistema':
          cmp = _compareNullableString(a.statusSistema, b.statusSistema);
          break;
        case 'status_usuario':
          cmp = _compareNullableString(a.statusUsuario, b.statusUsuario);
          break;
        case 'local_instalacao':
          cmp = _compareNullableString(a.localInstalacao, b.localInstalacao);
          break;
        case 'data_fim':
          cmp = _compareNullableDate(a.dataFim, b.dataFim);
          break;
        case 'cen':
          cmp = _compareNullableString(a.cen, b.cen);
          break;
        case 'data_inicio':
        default:
          cmp = _compareNullableDate(a.dataInicio, b.dataInicio);
          break;
      }
      return ascending ? cmp : -cmp;
    });

    final start = offset ?? 0;
    if (start >= filtered.length) return [];
    final end = limit != null
        ? (start + limit).clamp(0, filtered.length)
        : filtered.length;
    return filtered.sublist(start, end);
  }

  @override
  Future<int> contarSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).length;
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async {
    return {
      'status':
          sis.map((s) => s.statusSistema).whereType<String>().toSet().toList()
            ..sort(),
      'local': sis
          .map((s) => s.local ?? s.localInstalacao)
          .whereType<String>()
          .toSet()
          .toList()
        ..sort(),
      'statusUsuario':
          sis.map((s) => s.statusUsuario).whereType<String>().toSet().toList()
            ..sort(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getSIsProgramadas() async => programadas;

  @override
  Future<List<SI>> getAllSIsSemPaginacao() async => sis;

  @override
  Future<SI?> getSIById(String id) async {
    for (final s in sis) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<SI?> getSIPorSolicitacao(String solicitacao) async {
    for (final s in sis) {
      if (s.solicitacao == solicitacao) return s;
    }
    return null;
  }

  @override
  Future<SI> criarSIManual(String solicitacao) async =>
      SI(id: 'manual', solicitacao: solicitacao);

  @override
  Future<Map<String, dynamic>> importarSIsDoCSV(String csvContent) async => {
        'sucesso': true,
        'total': 0,
        'duplicatas': 0,
        'ignoradas': 0,
        'importadas': 0,
      };

  @override
  Future<void> desvincularSITarefa(String taskId, String siId) async {}

  @override
  Future<Map<String, int>> contarSIsPorTarefas(List<String> taskIds) async =>
      {};

  @override
  Future<List<SI>> buscarSIs({
    required String termo,
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? orderBy,
    bool ascending = false,
  }) async {
    final needle = termo.toLowerCase();
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).where((item) {
      return item.solicitacao.toLowerCase().contains(needle) ||
          (item.textoBreve ?? '').toLowerCase().contains(needle) ||
          (item.local ?? '').toLowerCase().contains(needle) ||
          (item.localInstalacao ?? '').toLowerCase().contains(needle);
    }).toList();
  }

  @override
  Future<List<SI>> getSIsPorTarefa(
    String taskId, {
    bool propagarErro = false,
  }) async =>
      [];

  @override
  Future<List<String>> getTarefasPorSI(String siId) async => [];
}

class _CriacaoTaskService implements TaskService {
  final criacoes = <Task>[];
  Future<List<Task>>? respostaSelecao;

  @override
  Future<List<Task>> getTasksForSelection() async => respostaSelecao ?? [];

  @override
  Future<Task> createTask(Task task) async {
    criacoes.add(task);
    return task.copyWith(id: 'id-gerado-no-teste');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStatusService implements StatusService {
  final _controller = StreamController<String>.broadcast();
  final List<Status> statuses;

  _FakeStatusService(this.statuses);

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => statuses;

  @override
  Future<Status?> getStatusById(String id) async => null;

  @override
  Future<Status?> getStatusByCodigo(String codigo) async {
    for (final s in statuses) {
      if (s.codigo == codigo) return s;
    }
    return null;
  }

  @override
  Future<Status?> createStatus(Status status) async => status;

  @override
  Future<Status?> updateStatus(String id, Status status) async => status;

  @override
  Future<bool> deleteStatus(String id) async => true;

  @override
  Future<List<Status>> filterStatus({String? codigo, String? status}) async =>
      statuses;

  @override
  Future<List<Status>> searchStatus(String query) async => statuses;

  @override
  void notifyAllStatusChanged() => _controller.add('all');

  @override
  void notifyStatusChanged(String statusId) => _controller.add(statusId);

  @override
  void dispose() => _controller.close();
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpSIView(
  WidgetTester tester, {
  required ThemeData theme,
  required Size size,
  required double textScale,
  required _FakeSIService siService,
  required _FakeStatusService statusService,
  bool canEditTasks = true,
  Future<void> Function(String taskId)? onOpenLinkedTask,
  TaskService? taskService,
  String? initialModoVisualizacao,
}) async {
  await prepararCapturaR3(tester, mesmoSemCaptura: true);
  _configureViewport(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: SIView(
        siService: siService,
        statusService: statusService,
        canEditTasksOverride: canEditTasks,
        enableFilterCache: false,
        onOpenLinkedTask: onOpenLinkedTask,
        taskService: taskService,
        initialModoVisualizacao: initialModoVisualizacao,
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Rect _visibleIntersection(Rect rect, Size viewport) {
  final viewportRect = Offset.zero & viewport;
  return rect.intersect(viewportRect);
}

Future<void> _tapVisibleControl(
  WidgetTester tester,
  Finder finder,
  Size viewport,
) async {
  expect(finder, findsWidgets);
  final rect = tester.getRect(finder.first);
  final visible = _visibleIntersection(rect, viewport);
  expect(
    visible.width,
    greaterThan(0),
    reason: 'Controle deveria estar visível horizontalmente: $finder ($rect)',
  );
  expect(
    visible.height,
    greaterThan(0),
    reason: 'Controle deveria estar visível verticalmente: $finder ($rect)',
  );
  await tester.tapAt(visible.center);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _scrollHorizontallyToReveal(
  WidgetTester tester, {
  required Finder scrollFinder,
  required Finder targetFinder,
  required Size viewport,
  int maxSteps = 30,
}) async {
  final scrollRect =
      _visibleIntersection(tester.getRect(scrollFinder), viewport);
  expect(scrollRect.width, greaterThan(0));
  expect(scrollRect.height, greaterThan(0));

  for (var i = 0; i < maxSteps; i++) {
    final targetRect = tester.getRect(targetFinder.first);
    final clipped = targetRect.intersect(scrollRect);
    final minVisibleWidth = math.min(24.0, targetRect.width * 0.5);
    if (clipped.width >= minVisibleWidth &&
        targetRect.left >= scrollRect.left - 1 &&
        (targetRect.right <= scrollRect.right + 1 ||
            targetRect.width > scrollRect.width)) {
      return;
    }
    final step = (scrollRect.width * 0.65).clamp(80.0, 420.0);
    final dx = targetRect.left < scrollRect.left ? step : -step;
    final beforeLeft = targetRect.left;
    await tester.dragFrom(scrollRect.center, Offset(dx, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if ((tester.getRect(targetFinder.first).left - beforeLeft).abs() < 0.5) {
      return;
    }
  }
}

Future<void> _scrollVerticallyToReveal(
  WidgetTester tester, {
  required Finder scrollFinder,
  required Finder targetFinder,
  required Size viewport,
  bool searchUpwards = false,
  int maxSteps = 30,
}) async {
  final scrollRect =
      _visibleIntersection(tester.getRect(scrollFinder), viewport);
  expect(scrollRect.width, greaterThan(0));
  expect(scrollRect.height, greaterThan(0));

  for (var i = 0; i < maxSteps; i++) {
    final matches = targetFinder.evaluate();
    if (matches.isNotEmpty) {
      final targetRect = tester.getRect(targetFinder.first);
      final clipped = targetRect.intersect(scrollRect);
      final minVisibleHeight = math.min(24.0, targetRect.height * 0.5);
      if (clipped.height >= minVisibleHeight &&
          targetRect.top >= scrollRect.top - 1 &&
          (targetRect.bottom <= scrollRect.bottom + 1 ||
              targetRect.height > scrollRect.height)) {
        return;
      }
      final step = (scrollRect.height * 0.55).clamp(60.0, 320.0);
      final dy = targetRect.top < scrollRect.top ? step : -step;
      final beforeTop = targetRect.top;
      await tester.dragFrom(scrollRect.center, Offset(0, dy));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (targetFinder.evaluate().isNotEmpty &&
          (tester.getRect(targetFinder.first).top - beforeTop).abs() < 0.5) {
        return;
      }
    } else {
      final step = (scrollRect.height * 0.55).clamp(60.0, 320.0);
      await tester.dragFrom(
        scrollRect.center,
        Offset(0, searchUpwards ? step : -step),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  }
}

Future<void> _switchToTableViaToolbar(
  WidgetTester tester,
  _ViewportCase vp,
) async {
  if (vp.defaultsToTable) {
    expect(find.byKey(SIView.dataTableKey), findsOneWidget);
    return;
  }
  await _tapVisibleControl(
    tester,
    find.byKey(SIView.viewModeDropdownKey),
    vp.size,
  );
  await _tapVisibleControl(tester, find.text('Tabela').last, vp.size);
  expect(find.byKey(SIView.dataTableKey), findsOneWidget);
}

Future<void> _switchToCardsViaToolbar(
  WidgetTester tester,
  _ViewportCase vp,
) async {
  if (vp.size.width < 1024) {
    await _tapVisibleControl(
      tester,
      find.byKey(SIView.viewModeDropdownKey),
      vp.size,
    );
    await _tapVisibleControl(tester, find.text('Cards').last, vp.size);
    expect(find.byKey(SIView.cardsListKey), findsOneWidget);
    return;
  }
  final cardsSegment = find.descendant(
    of: find.byKey(SIView.viewModeSegmentedKey),
    matching: find.text('Cards'),
  );
  await _tapVisibleControl(tester, cardsSegment, vp.size);
  expect(find.byKey(SIView.cardsListKey), findsOneWidget);
}

(Color bg, Color fg) _extractPillColors(WidgetTester tester, Key containerKey) {
  final containerFinder = find.byKey(containerKey);
  expect(containerFinder, findsOneWidget);
  final container = tester.widget<Container>(containerFinder);
  final decoration = container.decoration as BoxDecoration;
  final bg = decoration.color!;
  final textFinder = find.descendant(
    of: containerFinder,
    matching: find.byType(Text),
  );
  final textWidget = tester.widget<Text>(textFinder.first);
  final fg = textWidget.style!.color!;
  return (bg, fg);
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  List<Status> buildStatuses() => [
        Status(
          id: 'st-prog',
          codigo: 'PROG',
          status: 'Programada',
          cor: '#2196F3',
        ),
        Status(
          id: 'st-anda',
          codigo: 'ANDA',
          status: 'Em Andamento',
          cor: '#FF9800',
        ),
        Status(
          id: 'st-pend',
          codigo: 'PEND',
          status: 'Pendente',
          cor: '#9E9E9E',
        ),
      ];

  group('Criação pela SI, com serviços simulados', () {
    setUpAll(() async {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'criacao-si-somente-teste',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
        httpClient: MockClient((request) async {
          if (request.method != 'GET' && request.method != 'HEAD') {
            throw StateError('O teste não deve escrever no backend.');
          }
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
    });

    for (final acao in ['cancelar', 'confirmar', 'falha de vínculo']) {
      testWidgets('SI de origem preservada ao $acao', (tester) async {
        await prepararCapturaR3(tester);
        final si = _buildFixtureSIs().first;
        final siService = _FakeSIService(sis: [si], programadas: [])
          ..falharNoVinculo = acao == 'falha de vínculo';
        final taskService = _CriacaoTaskService();
        final statusService = _FakeStatusService(buildStatuses());
        addTearDown(statusService.dispose);
        await _pumpSIView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1,
          siService: siService,
          statusService: statusService,
          taskService: taskService,
          initialModoVisualizacao: 'cards',
        );
        await tester.tap(find.text(si.solicitacao));
        await tester.pumpAndSettle();
        final criar = find.text('Criar Tarefa');
        await tester.ensureVisible(criar);
        await tester.tap(criar);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(TaskFormDialog), findsOneWidget);
        await tester.tap(find.text('SAP'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(
          find.byWidgetPredicate(
            (widget) => widget is PopupMenuItem<String> && widget.value == 'sis',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('SI de origem · ${si.solicitacao}'), findsOneWidget);
        if (acao == 'confirmar') {
          await capturarR3(tester, 'si-origem-formulario', pasta: 'r6');
        }

        if (acao == 'cancelar') {
          await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
          await tester.pumpAndSettle();
          expect(taskService.criacoes, isEmpty);
          expect(siService.vinculosEnviados, isEmpty);
          return;
        }

        final tarefa = Task(
          id: 'rascunho',
          tarefa: 'Atividade de teste',
          status: 'PROG',
          regional: 'Regional de teste',
          divisao: 'Divisão de teste',
          tipo: 'PMP',
          coordenador: 'Equipe',
          dataInicio: DateTime(2026, 6, 15),
          dataFim: DateTime(2026, 6, 16),
        );
        // Exercita o handler do pai a partir do retorno do formulário.
        Navigator.of(tester.element(find.byType(TaskFormDialog))).pop(tarefa);
        await tester.pumpAndSettle();
        expect(taskService.criacoes, [tarefa]);
        expect(siService.vinculosEnviados, [('id-gerado-no-teste', si.id)]);
        expect(
          find.textContaining('Não foi possível confirmar o vínculo'),
          acao == 'falha de vínculo' ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('SI consulta o seletor com local e só vincula após confirmar', (tester) async {
      final si = _buildFixtureSIs().first;
      final siService = _FakeSIService(sis: [si], programadas: []);
      final resposta = Completer<List<Task>>();
      final taskService = _CriacaoTaskService()..respostaSelecao = resposta.future;
      final statusService = _FakeStatusService(buildStatuses());
      addTearDown(statusService.dispose);
      await _pumpSIView(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(1440, 900),
        textScale: 1,
        siService: siService,
        statusService: statusService,
        taskService: taskService,
        initialModoVisualizacao: 'cards',
      );
      await tester.tap(find.text(si.solicitacao));
      await tester.pumpAndSettle();
      final comando = find.text('Vincular a Tarefa');
      await tester.ensureVisible(comando);
      await tester.tap(comando);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Buscando tarefas disponíveis para vincular…'), findsOneWidget);
      expect(find.textContaining('SI: ${si.solicitacao}'), findsOneWidget);
      expect(siService.vinculosEnviados, isEmpty);

      final tarefa = Task(
        id: 'tarefa-de-vinculo-ficticio',
        tarefa: 'Atividade de teste para vínculo',
        status: 'PROG',
        regional: 'Regional de teste',
        divisao: 'Divisão de teste',
        locais: [si.local!],
        tipo: 'PMP',
        coordenador: 'Equipe',
        dataInicio: DateTime(2026, 6, 15),
        dataFim: DateTime(2026, 6, 16),
      );
      resposta.complete([tarefa]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final radio = find.byType(Radio<Task>).first;
      await tester.ensureVisible(radio);
      await tester.tap(radio.hitTestable());
      await tester.pump(const Duration(milliseconds: 350));
      expect(siService.vinculosEnviados, isEmpty);
      final confirmar = find.widgetWithText(ElevatedButton, 'Vincular Selecionados');
      await tester.ensureVisible(confirmar);
      await tester.tap(confirmar.hitTestable());
      await tester.pumpAndSettle();
      expect(siService.vinculosEnviados, [(tarefa.id, si.id)]);
    });
  });

  group('Recorte 1 — Tabela (Tema Claro nos 4 viewports)', () {
    for (final vp in _viewports) {
      testWidgets(
        'Tabela preserva 12 colunas, altura escalável, rolagem até Cen, vínculos, ordenação e prazo em ${vp.label}',
        (tester) async {
          final sis = _buildFixtureSIs();
          final siService = _FakeSIService(
            sis: sis,
            programadas: _buildFixtureProgramadas(sis),
          );
          final statusService = _FakeStatusService(buildStatuses());
          addTearDown(statusService.dispose);
          final openedTaskIds = <String>[];

          await _pumpSIView(
            tester,
            theme: TaskFlowTheme.light(),
            size: vp.size,
            textScale: vp.textScale,
            siService: siService,
            statusService: statusService,
            onOpenLinkedTask: (id) async => openedTaskIds.add(id),
          );

          await _switchToTableViaToolbar(tester, vp);

          if (vp.size.width <= 390) {
            expect(find.text('Página 1 de 1'), findsOneWidget);
          }

          // 1. Todas as 12 colunas preservadas
          final tableFinder = find.byKey(SIView.dataTableKey);
          final table = tester.widget<DataTable>(tableFinder);
          expect(table.columns.length, 12);
          for (final col in const [
            'Ações',
            'Status',
            'Solicitação',
            'Tipo',
            'Texto Breve',
            'Status Sistema',
            'Status Usuário',
            'Local Instalação',
            'Tarefa Vinculada',
            'Data Início',
            'Data Fim',
            'Cen',
          ]) {
            expect(
              find.descendant(of: tableFinder, matching: find.text(col)),
              findsOneWidget,
              reason: 'Coluna ausente na tabela: $col',
            );
          }

          // 2. Altura de cabeçalho e células adaptada à escala de texto no Claro
          expect(table.dataRowMaxHeight, double.infinity);
          if (vp.textScale > 1.0) {
            expect(
              table.headingRowHeight,
              greaterThan(SapTableStyle.headingRowHeight),
            );
            expect(table.dataRowMinHeight, greaterThan(40.0));
          }

          // 3. Indicadores de vínculos (+1 na coluna Status e 2 na coluna Tarefa Vinculada)
          expect(
            find.descendant(
              of: find.byKey(SIView.tableTaskStatusKey('si-1')),
              matching: find.text('+1'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(SIView.tableLinkedTaskKey('si-1')),
              matching: find.text('2'),
            ),
            findsOneWidget,
          );

          // 4. Regra de destaque de prazo: SI 2 aberta e vencida exibe alerta
          expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

          // 5. Rolagem horizontal visível até a última coluna (Cen / CEN1)
          final lastColHeader =
              find.descendant(of: tableFinder, matching: find.text('Cen'));
          final lastColValue = find.text('CEN1');
          await _scrollHorizontallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.tableHorizontalScrollKey),
            targetFinder: lastColValue,
            viewport: vp.size,
          );
          expect(
            _visibleIntersection(tester.getRect(lastColHeader), vp.size).width,
            greaterThan(0),
          );
          expect(
            _visibleIntersection(tester.getRect(lastColValue), vp.size).width,
            greaterThan(0),
          );

          // 6. Rolar para Tarefa Vinculada, abrir diálogo de múltiplos vínculos e acessar tarefa
          final linkedTaskFinder =
              find.byKey(SIView.tableLinkedTaskKey('si-1'));
          await _scrollHorizontallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.tableHorizontalScrollKey),
            targetFinder: linkedTaskFinder,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, linkedTaskFinder, vp.size);
          expect(
            find.text('Tarefas vinculadas à SI SI-FICT-001'),
            findsOneWidget,
          );
          final taskInDialog = find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Inspeção de Disjuntor Baia 04 - Equipe Norte'),
          );
          await _tapVisibleControl(tester, taskInDialog, vp.size);
          expect(openedTaskIds, ['task-1']);

          // 7. Ordenação pela coluna Solicitação
          final solicitacaoHeader = find.descendant(
            of: tableFinder,
            matching: find.text('Solicitação'),
          );
          await _scrollHorizontallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.tableHorizontalScrollKey),
            targetFinder: solicitacaoHeader,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, solicitacaoHeader, vp.size);
          expect(siService.lastOrderBy, 'solicitacao');

          // 8. Trocar situação para 'Todas' e confirmar que SI concluída (ENCE/CONC) não dispara atraso
          await _tapVisibleControl(tester, find.text('Todas'), vp.size);
          expect(find.text('SI-FICT-003'), findsOneWidget);
          expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

          // 9. Voltar à coluna Ações e abrir/fechar modal de detalhes
          final detailsBtn = find.byKey(SIView.tableDetailsButtonKey('si-1'));
          await _scrollHorizontallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.tableHorizontalScrollKey),
            targetFinder: detailsBtn,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, detailsBtn, vp.size);
          final detailsDialog = find.byKey(SIView.detailsDialogKey);
          expect(detailsDialog, findsOneWidget);
          final closeBtn = find.descendant(
            of: detailsDialog,
            matching: find.text('Fechar'),
          );
          await _tapVisibleControl(tester, closeBtn, vp.size);
          expect(detailsDialog, findsNothing);
        },
      );
    }
  });

  group('Recorte 2 — Cartões (Tema Claro nos 4 viewports + Contraste)', () {
    for (final vp in _viewports) {
      testWidgets(
        'Cartões exibem início e fim, etiquetas, texto longo, expansão, recolhimento e tarefas em ${vp.label}',
        (tester) async {
          final sis = _buildFixtureSIs();
          final siService = _FakeSIService(
            sis: sis,
            programadas: _buildFixtureProgramadas(sis),
          );
          final statusService = _FakeStatusService(buildStatuses());
          addTearDown(statusService.dispose);
          final openedTaskIds = <String>[];

          await _pumpSIView(
            tester,
            theme: TaskFlowTheme.light(),
            size: vp.size,
            textScale: vp.textScale,
            siService: siService,
            statusService: statusService,
            onOpenLinkedTask: (id) async => openedTaskIds.add(id),
          );

          await _switchToCardsViaToolbar(tester, vp);

          if (vp.size.width <= 390) {
            expect(find.text('Página 1 de 1'), findsOneWidget);
          }

          // 1. Leitura de Início e Fim garantida inclusive em 320px/200%
          final periodBox = find.byKey(SIView.cardPeriodKey('si-1'));
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: periodBox,
            viewport: vp.size,
          );
          expect(periodBox, findsOneWidget);
          final inicioFinder = find.descendant(
            of: periodBox,
            matching: find.textContaining('Início: 07/12/2026 08:30'),
          );
          final fimFinder = find.descendant(
            of: periodBox,
            matching: find.textContaining('Fim: 10/12/2099 17:45'),
          );
          expect(inicioFinder, findsOneWidget);
          expect(fimFinder, findsOneWidget);
          final cardRect = tester.getRect(find.byKey(SIView.cardKey('si-1')));
          expect(
            tester.getRect(inicioFinder).right,
            lessThanOrEqualTo(cardRect.right + 1),
          );
          expect(
            tester.getRect(fimFinder).right,
            lessThanOrEqualTo(cardRect.right + 1),
          );

          // 2. Acesso rápido à tarefa vinculada no cartão recolhido
          final quickLinkedTask = find.byKey(SIView.cardLinkedTaskKey('si-1'));
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: quickLinkedTask,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, quickLinkedTask, vp.size);
          expect(openedTaskIds, ['task-1']);

          // 3. Expansão do cartão e acesso ao conteúdo completo e tarefas vinculadas
          final siHeader = find.descendant(
            of: find.byKey(SIView.cardKey('si-1')),
            matching: find.text('SI-FICT-001'),
          );
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: siHeader,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, siHeader, vp.size);

          final tarefasSection = find.text('Tarefas Vinculadas (2)');
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: tarefasSection,
            viewport: vp.size,
          );
          expect(tarefasSection, findsOneWidget);
          expect(find.text('SE-ALFA-230KV-BAIA-04-DJ01'), findsOneWidget);
          expect(find.text('Criar Tarefa'), findsOneWidget);
          expect(find.text('Vincular a Tarefa'), findsOneWidget);

          final secondTask = find.text('Apoio Termográfico Subestação Alfa');
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: secondTask,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, secondTask, vp.size);
          expect(openedTaskIds, ['task-1', 'task-2']);

          // 4. Recolhimento do cartão
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.cardsListKey),
            targetFinder: siHeader,
            viewport: vp.size,
            searchUpwards: true,
          );
          await _tapVisibleControl(tester, siHeader, vp.size);
          expect(find.text('Tarefas Vinculadas (2)'), findsNothing);
        },
      );
    }

    testWidgets(
      'Mede contraste WCAG AA (>= 4.5:1) de texto branco nos estados cinza e azul no Claro e preserva permissão de comando',
      (tester) async {
        final sis = _buildFixtureSIs();
        final siService = _FakeSIService(
          sis: sis,
          programadas: _buildFixtureProgramadas(sis),
        );
        final statusService = _FakeStatusService(buildStatuses());
        addTearDown(statusService.dispose);

        await _pumpSIView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          siService: siService,
          statusService: statusService,
          canEditTasks: false,
        );
        await _switchToCardsViaToolbar(tester, _viewports[1]);

        // Exibir todas para validar estado cinza também na tarefa PEND da SI 3
        await _tapVisibleControl(
          tester,
          find.text('Todas'),
          const Size(390, 844),
        );

        // Estado azul (Status Sistema CAPC e Status Tarefa PROG na SI 1)
        final (blueSisBg, blueSisFg) =
            _extractPillColors(tester, SIView.cardStatusSistemaKey('si-1'));
        expect(blueSisFg, Colors.white);
        expect(
          SIView.contrastRatio(blueSisFg, blueSisBg),
          greaterThanOrEqualTo(4.5),
        );

        final (blueTaskBg, blueTaskFg) =
            _extractPillColors(tester, SIView.cardTaskStatusKey('si-1'));
        expect(blueTaskFg, Colors.white);
        expect(
          SIView.contrastRatio(blueTaskFg, blueTaskBg),
          greaterThanOrEqualTo(4.5),
        );

        // Estado cinza (Status Sistema CRI. na SI 2)
        await _scrollVerticallyToReveal(
          tester,
          scrollFinder: find.byKey(SIView.cardsListKey),
          targetFinder: find.byKey(SIView.cardStatusSistemaKey('si-2')),
          viewport: const Size(390, 844),
        );
        final (greySisBg, greySisFg) =
            _extractPillColors(tester, SIView.cardStatusSistemaKey('si-2'));
        expect(greySisFg, Colors.white);
        expect(
          SIView.contrastRatio(greySisFg, greySisBg),
          greaterThanOrEqualTo(4.5),
        );

        // Estado cinza em tarefa vinculada (PEND na SI 3)
        await _scrollVerticallyToReveal(
          tester,
          scrollFinder: find.byKey(SIView.cardsListKey),
          targetFinder: find.byKey(SIView.cardTaskStatusKey('si-3')),
          viewport: const Size(390, 844),
        );
        final (greyTaskBg, greyTaskFg) =
            _extractPillColors(tester, SIView.cardTaskStatusKey('si-3'));
        expect(greyTaskFg, Colors.white);
        expect(
          SIView.contrastRatio(greyTaskFg, greyTaskBg),
          greaterThanOrEqualTo(4.5),
        );

        // Regra de comando: canEditTasks == false mantém 'Criar Tarefa' desabilitado
        final siHeader = find.descendant(
          of: find.byKey(SIView.cardKey('si-1')),
          matching: find.text('SI-FICT-001'),
        );
        await _scrollVerticallyToReveal(
          tester,
          scrollFinder: find.byKey(SIView.cardsListKey),
          targetFinder: siHeader,
          viewport: const Size(390, 844),
          searchUpwards: true,
        );
        await _tapVisibleControl(tester, siHeader, const Size(390, 844));
        final createBtnFinder = find.ancestor(
          of: find.text('Criar Tarefa'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        await _scrollVerticallyToReveal(
          tester,
          scrollFinder: find.byKey(SIView.cardsListKey),
          targetFinder: createBtnFinder,
          viewport: const Size(390, 844),
        );
        final createBtn =
            tester.widget<ButtonStyleButton>(createBtnFinder.first);
        expect(createBtn.onPressed, isNull);
      },
    );
  });

  group('Recorte 3 — Detalhes (Tema Claro nos 4 viewports)', () {
    for (final vp in _viewports) {
      testWidgets(
        'Detalhes preserva ordem dos 15 campos, sem reduzir escala, duas colunas quando aplicável, rolagem até o último campo, copiar e fechar em ${vp.label}',
        (tester) async {
          String? copiedClipboard;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedClipboard = args['text'] as String?;
            }
            return null;
          });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null);
          });

          final sis = _buildFixtureSIs();
          final siService = _FakeSIService(
            sis: sis,
            programadas: _buildFixtureProgramadas(sis),
          );
          final statusService = _FakeStatusService(buildStatuses());
          addTearDown(statusService.dispose);

          await _pumpSIView(
            tester,
            theme: TaskFlowTheme.light(),
            size: vp.size,
            textScale: vp.textScale,
            siService: siService,
            statusService: statusService,
          );

          await _switchToTableViaToolbar(tester, vp);

          // Abrir Detalhes pelo botão visível da linha SI 1
          final detailsBtn = find.byKey(SIView.tableDetailsButtonKey('si-1'));
          await _scrollHorizontallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.tableHorizontalScrollKey),
            targetFinder: detailsBtn,
            viewport: vp.size,
          );
          await _tapVisibleControl(tester, detailsBtn, vp.size);

          final dialogFinder = find.byKey(SIView.detailsDialogKey);
          expect(dialogFinder, findsOneWidget);
          expect(find.text('Detalhes da SI: SI-FICT-001'), findsOneWidget);

          // Sem redução de escala (nenhum FittedBox no diálogo e textScaler preservado)
          expect(
            find.descendant(of: dialogFinder, matching: find.byType(FittedBox)),
            findsNothing,
          );
          final dialogElement = tester.element(dialogFinder);
          expect(
            MediaQuery.textScalerOf(dialogElement).scale(14.0) / 14.0,
            closeTo(vp.textScale, 0.01),
          );

          // Layout com duas colunas preservado onde se aplica (1440x900/100%)
          if (vp.size.width >= 1024 && vp.textScale <= 1.25) {
            expect(find.byKey(SIView.detailsTwoColumnsKey), findsOneWidget);
          } else {
            expect(find.byKey(SIView.detailsSingleColumnKey), findsOneWidget);
          }

          // Títulos de seção visíveis e sem overflow
          expect(find.text('Identificação e Descrição'), findsOneWidget);
          expect(find.text('Responsabilidade e Datas'), findsOneWidget);

          // Todos os 15 campos presentes e na ordem exata
          const expectedLabels = [
            'Solicitação:',
            'Tipo:',
            'Status Sistema:',
            'Status Usuário:',
            'Texto Breve:',
            'Local:',
            'Local Instalação:',
            'Atrib. AT:',
            'Criado Por:',
            'Cen:',
            'CntrTrab:',
            'Data Criação:',
            'Data Início:',
            'Data Fim:',
            'Data Importação:',
          ];
          final dialogTexts = find
              .descendant(of: dialogFinder, matching: find.byType(Text))
              .evaluate()
              .map((e) => (e.widget as Text).data ?? '')
              .toList();
          var prevIndex = -1;
          for (final label in expectedLabels) {
            final idx = dialogTexts.indexOf(label);
            expect(
              idx,
              greaterThan(prevIndex),
              reason: 'Ordem incorreta para $label',
            );
            prevIndex = idx;
          }

          // Rolagem pelo corpo visível até o último campo (Data Importação / 02/03/2026)
          final lastFieldValue = find.descendant(
            of: dialogFinder,
            matching: find.text('02/03/2026'),
          );
          await _scrollVerticallyToReveal(
            tester,
            scrollFinder: find.byKey(SIView.detailsScrollKey),
            targetFinder: lastFieldValue,
            viewport: vp.size,
          );
          final scrollVisible = _visibleIntersection(
            tester.getRect(find.byKey(SIView.detailsScrollKey)),
            vp.size,
          );
          final lastFieldRect = tester.getRect(lastFieldValue);
          expect(lastFieldRect.intersect(scrollVisible).height, greaterThan(0));

          // Copiar SI e confirmar clipboard
          final copyBtn = find.descendant(
            of: dialogFinder,
            matching: find.byTooltip('Copiar SI'),
          );
          await _tapVisibleControl(tester, copyBtn, vp.size);
          expect(copiedClipboard, 'SI-FICT-001');
          expect(find.text('SI copiada!'), findsOneWidget);

          // Fechar diálogo e concluir timer do SnackBar de cópia
          final closeBtn = find.descendant(
            of: dialogFinder,
            matching: find.text('Fechar'),
          );
          await _tapVisibleControl(tester, closeBtn, vp.size);
          expect(dialogFinder, findsNothing);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Preservação de Escuro e AXIA (comportamento e aparência legada)', () {
    for (final entry in [
      ('Escuro', TaskFlowTheme.dark()),
      ('AXIA', TaskFlowTheme.axia()),
    ]) {
      testWidgets(
        'Tema ${entry.$1} mantém aparência legada na tabela, cartões e detalhes',
        (tester) async {
          final sis = _buildFixtureSIs();
          final siService = _FakeSIService(
            sis: sis,
            programadas: _buildFixtureProgramadas(sis),
          );
          final statusService = _FakeStatusService(buildStatuses());
          addTearDown(statusService.dispose);

          await _pumpSIView(
            tester,
            theme: entry.$2,
            size: const Size(1440, 900),
            textScale: 1.0,
            siService: siService,
            statusService: statusService,
          );

          // Tabela usa altura máxima legada (finita) e cores legadas de status
          final table =
              tester.widget<DataTable>(find.byKey(SIView.dataTableKey));
          expect(table.dataRowMaxHeight, isNot(double.infinity));
          final (blueBg, _) =
              _extractPillColors(tester, SIView.tableStatusSistemaKey('si-1'));
          expect(blueBg, Colors.blue);
          final (greyBg, _) =
              _extractPillColors(tester, SIView.tableStatusSistemaKey('si-2'));
          expect(greyBg, Colors.grey);

          // Detalhes abre AlertDialog legado
          await _tapVisibleControl(
            tester,
            find.byKey(SIView.tableDetailsButtonKey('si-1')),
            const Size(1440, 900),
          );
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.byKey(SIView.detailsTwoColumnsKey), findsNothing);
          expect(find.text('02/03/2026'), findsOneWidget);
          await _tapVisibleControl(
            tester,
            find.text('Fechar'),
            const Size(1440, 900),
          );
          expect(find.byType(AlertDialog), findsNothing);

          // Cartões preservam layout legado (sem container de período do Claro)
          final cardsSegment = find.descendant(
            of: find.byKey(SIView.viewModeSegmentedKey),
            matching: find.text('Cards'),
          );
          await _tapVisibleControl(tester, cardsSegment, const Size(1440, 900));
          expect(find.byKey(SIView.cardPeriodKey('si-1')), findsNothing);
          expect(find.textContaining('→'), findsWidgets);
        },
      );
    }
  });
}
