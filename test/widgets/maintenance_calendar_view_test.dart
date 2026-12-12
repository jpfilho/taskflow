import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

Future<void> _savePng(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File(path);
    f.parent.createSync(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

List<Task> _fixtureTasks() {
  return [
    // t-1: 2 segmentos sobrepostos no dia 15 -> deve aparecer 1 única vez no dia 15!
    Task(
      id: 't-1',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: PMM trafo 05T2',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 16),
      ganttSegments: [
        GanttSegment(
          dataInicio: DateTime(2026, 8, 15),
          dataFim: DateTime(2026, 8, 15),
          label: 'Execução 1',
          tipo: 'MP',
          tipoPeriodo: 'EXECUCAO',
        ),
        GanttSegment(
          dataInicio: DateTime(2026, 8, 15),
          dataFim: DateTime(2026, 8, 16),
          label: 'Execução 2',
          tipo: 'MP',
          tipoPeriodo: 'EXECUCAO',
        ),
      ],
    ),
    Task(
      id: 't-2',
      status: 'ANDA',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['THE'],
      tipo: 'MC',
      tarefa: 'THE: Ponto quente 29E1',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-3',
      status: 'CONC',
      regional: 'MA',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['IMP'],
      tipo: 'IN',
      tarefa: 'IMP: Termografia 500kV',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-4',
      status: 'CANC',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSA'],
      tipo: 'MP',
      tarefa: 'TSA: Revisão relé 87T',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-5',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: Ensaio buchas T2',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    // Atividade que cruza o mês (28/Jul -> 04/Ago)
    Task(
      id: 't-cross',
      status: 'ANDA',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: Cruza mês Jul-Ago',
      dataInicio: DateTime(2026, 7, 28),
      dataFim: DateTime(2026, 8, 4),
    ),
    // Tarefa SEM segmentos na 6ª semana (dia 31)
    Task(
      id: 't-fallback',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: Sem segmentos dia 31',
      dataInicio: DateTime(2026, 8, 31),
      dataFim: DateTime(2026, 8, 31),
    ),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/events'),
      (call) async => null,
    );
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  final phase = const String.fromEnvironment('PHASE', defaultValue: 'depois');
  final outDir =
      'docs/design/taskflow-design-2.0/live_audit/frente3a_maintenance_calendar/$phase';

  testWidgets('Renderizar MaintenanceCalendarView ($phase) — 3 temas, 6 semanas, cruzamento e escala 125%', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final targetMonth = DateTime(2026, 8, 1); // 6 semanas
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    final tasks = _fixtureTasks();
    final taskService = TaskService();

    Future<GlobalKey> mount({
      required String id,
      required ThemeData theme,
      required Size size,
      double textScale = 1.0,
    }) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      final key = GlobalKey(debugLabel: 'rb-$id');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            key: ValueKey('app-$id'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(theme),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: MaintenanceCalendarView(
                taskService: taskService,
                filteredTasks: tasks,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final navIcon =
          diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
      for (var i = 0; i < diffMonths.abs(); i++) {
        await tester.tap(find.byIcon(navIcon));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.pumpAndSettle();
      return key;
    }

    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await mount(
        id: '$phase-${entry.key}-1440',
        theme: entry.value,
        size: const Size(1440, 900),
      );
      await _savePng(tester, key, '$outDir/maint_cal_${entry.key}_1440.png');
    }

    final k1366 = await mount(
      id: '$phase-escuro-1366-125',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      textScale: 1.25,
    );
    await _savePng(tester, k1366, '$outDir/maint_cal_escuro_1366_escala125.png');
  });

  testWidgets('Frente 3A (UI-ATIV-004 parcial): 6ª semana inteira, deduplicação, cruzamento e abertura do dia', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1366, 768);

    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    final tasks = _fixtureTasks();
    final taskService = TaskService();

    await tester.pumpWidget(
      MaterialApp(
        theme: _withRealFonts(TaskFlowTheme.dark()),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.25),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: MaintenanceCalendarView(
            taskService: taskService,
            filteredTasks: tasks,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Mês anterior'), findsOneWidget);
    expect(find.byTooltip('Próximo mês'), findsOneWidget);
    expect(
      find.text('Atividades posicionadas pelos períodos programados'),
      findsOneWidget,
    );

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pumpAndSettle();
    }

    // Deduplicação: t-1 tem 2 segmentos sobrepostos no dia 15 -> 5 tarefas únicas -> "+2"
    expect(find.text('+2'), findsOneWidget);
    // Atividade que cruza o mês (Jul -> Ago) presente nos dias 1..4
    expect(find.text('TSD: Cruza mês Jul-Ago'), findsNWidgets(4));
    // Tarefa sem segmentos na 6ª semana (dia 31) presente e CÉLULA INTEIRA visível
    expect(find.text('TSD: Sem segmentos dia 31'), findsOneWidget);
    final gridRect = tester.getRect(find.byType(GridView));
    final day31CellRect = tester.getRect(
      find.ancestor(of: find.text('31'), matching: find.byType(InkWell)).first,
    );
    expect(day31CellRect.bottom, lessThanOrEqualTo(gridRect.bottom + 0.5));
    expect(day31CellRect.bottom, lessThanOrEqualTo(768.0));

    // Abertura da lista na data correta (dia 31)
    await tester.tap(find.text('TSD: Sem segmentos dia 31'));
    await tester.pumpAndSettle();
    expect(find.textContaining('31/08/2026'), findsWidgets);
  });
}
