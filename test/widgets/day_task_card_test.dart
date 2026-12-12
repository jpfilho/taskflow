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

List<Task> _buildRepresentativeTasks() {
  return [
    // 1. Multi-segment task with rich/long resources and observations
    Task(
      id: 't-card-multi',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO OLIVEIRA SANTOS FILHO',
      locais: const [
        'SE TERESINA II (TSD)',
        'SE PIRIPIRI NORTE (PPN)',
      ],
      equipes: const [
        'EQUIPE ALTA TENSÃO TERESINA METROPOLITANA',
      ],
      executores: const [
        'CARLOS EDUARDO MENDES',
        'MARIA FERNANDA COSTA',
        'JOÃO PAULO RIBEIRO',
      ],
      frota: 'CAMINHÃO MUNCK ABC-1234',
      tipo: 'MP',
      tarefa:
          'TSD: Manutenção preventiva anual em disjuntor 230kV com ensaio de resistência de contato e termografia',
      observacoes:
          'Confirmar desligamento programado com o centro de operação regional antes do deslocamento da equipe e validar bloqueios de segurança na subestação.',
      dataInicio: DateTime(2026, 8, 13),
      dataFim: DateTime(2026, 8, 18),
      ganttSegments: [
        GanttSegment(
          dataInicio: DateTime(2026, 8, 13),
          dataFim: DateTime(2026, 8, 13),
          label: 'Desloc. Ida',
          tipo: 'OUT',
          tipoPeriodo: 'DESLOCAMENTO',
        ),
        GanttSegment(
          dataInicio: DateTime(2026, 8, 14),
          dataFim: DateTime(2026, 8, 16),
          label: 'Execução',
          tipo: 'OUT',
          tipoPeriodo: 'EXECUCAO',
        ),
        GanttSegment(
          dataInicio: DateTime(2026, 8, 17),
          dataFim: DateTime(2026, 8, 17),
          label: 'Planejamento',
          tipo: 'OUT',
          tipoPeriodo: 'PLANEJAMENTO',
        ),
        GanttSegment(
          dataInicio: DateTime(2026, 8, 18),
          dataFim: DateTime(2026, 8, 18),
          label: 'Desloc. Volta',
          tipo: 'OUT',
          tipoPeriodo: 'DESLOCAMENTO',
        ),
      ],
    ),
    // 2. Single-day task
    Task(
      id: 't-card-single',
      status: 'ANDA',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'ANA CLARA SILVA',
      locais: const ['SE BOA ESPERANÇA (BPE)'],
      equipes: const ['EQUIPE PROTEÇÃO'],
      executores: const ['RAFAEL SOUZA'],
      tipo: 'MC',
      tarefa: 'BPE: Inspeção visual e reaperto de conexões do painel de comando',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    // 3. Third task (subtask) to validate forward & backward navigation
    Task(
      id: 't-card-sub',
      status: 'CONC',
      regional: 'CE',
      divisao: 'NEPTRFMO',
      coordenador: 'ROBERTO LIMA',
      locais: const ['LT 500kV TSD/BPE'],
      tipo: 'INS',
      tarefa: 'TSD/BPE: Relatório fotográfico pós-intervenção',
      observacoes: 'Anexar evidências e encerrar nota SAP após revisão.',
      parentId: 't-card-multi',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 16),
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
      'docs/design/taskflow-design-2.0/live_audit/frente3a_day_task_card/$phase';

  Future<GlobalKey> openCardModal(
    WidgetTester tester, {
    required String id,
    required ThemeData theme,
    required Size size,
    required List<Task> tasks,
    double textScale = 1.0,
  }) async {
    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);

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
              taskService: TaskService(),
              filteredTasks: tasks,
              onEdit: (_) {},
              onDuplicate: (_) {},
              onCreateSubtask: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    return key;
  }

  testWidgets('Capturar _buildTaskCard ($phase) — temas, 1 dia, multi-segmento e escala 1.25',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final allTasks = _buildRepresentativeTasks();

    // Multi-segment card with rich/long resources & observations across 3 themes (1440x900)
    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await openCardModal(
        tester,
        id: '$phase-multi-${entry.key}',
        theme: entry.value,
        size: const Size(1440, 900),
        tasks: allTasks,
      );
      final modal = find.byType(Dialog);
      expect(find.descendant(of: modal, matching: find.text('1 de 3')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.textContaining('Manutenção preventiva anual')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.text('Dia 3 de 6')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.textContaining('Confirmar desligamento programado')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.byTooltip('Abrir chat da tarefa')), findsOneWidget);
      await _savePng(tester, key, '$outDir/card_multi_${entry.key}_1440.png');
    }

    // Single-day task card (Escuro 1440x900)
    final kSingle = await openCardModal(
      tester,
      id: '$phase-single-escuro',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      tasks: [allTasks[1]],
    );
    final singleModal = find.byType(Dialog);
    expect(find.descendant(of: singleModal, matching: find.text('1 dia')), findsOneWidget);
    expect(find.descendant(of: singleModal, matching: find.text('Dia 1 de 1')), findsOneWidget);
    await _savePng(tester, kSingle, '$outDir/card_single_escuro_1440.png');

    // Multi-segment card at 1366x768 with textScale 1.25 (Escuro)
    final k1366 = await openCardModal(
      tester,
      id: '$phase-1366-125',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      tasks: allTasks,
      textScale: 1.25,
    );
    await _savePng(tester, k1366, '$outDir/card_multi_escuro_1366_escala125.png');
  });

  testWidgets(
      'Frente 3A (_buildTaskCard): avanço e retorno mantém cards corretos, nomes legíveis e comandos acessíveis',
      (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final allTasks = _buildRepresentativeTasks();
    await openCardModal(
      tester,
      id: 'nav-cards-3',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      tasks: allTasks,
      textScale: 1.25,
    );

    final modal = find.byType(Dialog);
    // Card 1: multi-segment
    expect(find.descendant(of: modal, matching: find.text('1 de 3')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.textContaining('TSD: Manutenção preventiva anual')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.text('Dia 3 de 6')), findsOneWidget);
    if (phase == 'depois') {
      // Verify resource chip text is exposed via Text.rich (inherits DefaultTextStyle / Roboto)
      expect(find.descendant(of: modal, matching: find.textContaining('SE TERESINA II (TSD)')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.textContaining('EQUIPE ALTA TENSÃO TERESINA METROPOLITANA')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.textContaining('CARLOS EDUARDO MENDES')), findsOneWidget);
      expect(find.descendant(of: modal, matching: find.textContaining('LEONARDO OLIVEIRA SANTOS FILHO')), findsOneWidget);
    }

    // Advance 1 -> 2
    await tester.tap(find.descendant(of: modal, matching: find.text('Próxima')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: modal, matching: find.text('2 de 3')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.textContaining('BPE: Inspeção visual')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.text('1 dia')), findsOneWidget);

    // Advance 2 -> 3
    await tester.tap(find.descendant(of: modal, matching: find.text('Próxima')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: modal, matching: find.text('3 de 3')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.textContaining('TSD/BPE: Relatório fotográfico')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.text('Subtarefa')), findsOneWidget);

    // Return 3 -> 2
    await tester.tap(find.descendant(of: modal, matching: find.text('Anterior')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: modal, matching: find.text('2 de 3')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.textContaining('BPE: Inspeção visual')), findsOneWidget);

    // Return 2 -> 1
    await tester.tap(find.descendant(of: modal, matching: find.text('Anterior')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: modal, matching: find.text('1 de 3')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.textContaining('TSD: Manutenção preventiva anual')), findsOneWidget);
    expect(find.descendant(of: modal, matching: find.byTooltip('Abrir chat da tarefa')), findsOneWidget);

    // Open popup menu to confirm commands are accessible
    await tester.tap(find.descendant(of: modal, matching: find.byIcon(Icons.more_vert_rounded)));
    await tester.pumpAndSettle();
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Duplicar'), findsOneWidget);
    expect(find.text('Inserir Subtarefa'), findsOneWidget);
    expect(find.text('Excluir'), findsOneWidget);
  });
}
