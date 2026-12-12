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

List<Task> _buildTasks(int count) {
  return List.generate(
    count,
    (i) => Task(
      id: 't-day-${i + 1}',
      status: i.isEven ? 'PROG' : 'ANDA',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: Atividade de teste ${i + 1}',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
  );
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
      'docs/design/taskflow-design-2.0/live_audit/frente3a_day_tasks_modal/$phase';

  Future<GlobalKey> openModal(
    WidgetTester tester, {
    required String id,
    required ThemeData theme,
    required Size size,
    required int count,
    double textScale = 1.0,
  }) async {
    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    final tasks = _buildTasks(count);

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

  testWidgets('Renderizar modal Atividades do dia ($phase) — 1, 5 e 25 tarefas', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 5 tarefas nos 3 temas (1440x900)
    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await openModal(
        tester,
        id: '$phase-5-${entry.key}',
        theme: entry.value,
        size: const Size(1440, 900),
        count: 5,
      );
      expect(find.text('Atividades do dia 15'), findsOneWidget);
      expect(find.text('1 de 5'), findsOneWidget);
      await _savePng(tester, key, '$outDir/day_modal_5_${entry.key}_1440.png');
    }

    // 1 tarefa (sem rodapé de navegação)
    final k1 = await openModal(
      tester,
      id: '$phase-1-escuro',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
      count: 1,
    );
    expect(find.text('Anterior'), findsNothing);
    expect(find.text('Próxima'), findsNothing);
    await _savePng(tester, k1, '$outDir/day_modal_1_escuro_1440.png');

    // 1366x768 com escala 125% (5 tarefas)
    final k1366 = await openModal(
      tester,
      id: '$phase-5-1366-125',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      count: 5,
      textScale: 1.25,
    );
    await _savePng(tester, k1366, '$outDir/day_modal_5_escuro_1366_escala125.png');

    // Stress test: 25 tarefas em tela estreita (520x700)
    final k25 = await openModal(
      tester,
      id: '$phase-25-narrow',
      theme: TaskFlowTheme.dark(),
      size: const Size(520, 700),
      count: 25,
    );
    expect(find.text('Página 1 / 25'), findsOneWidget);
    await _savePng(tester, k25, '$outDir/day_modal_25_escuro_520.png');
  });

  testWidgets('Frente 3A (modal): navegação Anterior/Próxima, contador 1..5 e Fechar', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openModal(
      tester,
      id: 'nav-5',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      count: 5,
      textScale: 1.25,
    );

    expect(find.text('1 de 5'), findsOneWidget);
    final prevBtn0 = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Anterior'),
    );
    expect(prevBtn0.onPressed, isNull);

    for (var i = 2; i <= 5; i++) {
      await tester.tap(find.text('Próxima'));
      await tester.pumpAndSettle();
      expect(find.text('$i de 5'), findsOneWidget);
    }
    final nextBtnLast = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Próxima'),
    );
    expect(nextBtnLast.onPressed, isNull);

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.text('Atividades do dia 15'), findsNothing);
  });
}
