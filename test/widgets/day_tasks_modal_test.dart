import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import '../helpers/real_font_loader.dart';

class _FakeTaskService implements TaskService {
  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAnexoService implements AnexoService {
  final Map<String, List<Anexo>> byTask;

  _FakeAnexoService({this.byTask = const {}});

  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async {
    return byTask[taskId] ?? const [];
  }

  @override
  String getPublicUrl(Anexo anexo) => anexo.caminhoArquivo;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Anexo> _fakePhotos(String taskId, int count) {
  return List.generate(
    count,
    (i) => Anexo(
      id: '$taskId-foto-${i + 1}',
      taskId: taskId,
      nomeArquivo: 'foto_${i + 1}.png',
      tipoArquivo: 'imagem',
      caminhoArquivo: 'mem://$taskId/img_${i + 1}',
      tamanhoBytes: 1024,
    ),
  );
}

Widget? _fakeImageWidget(BuildContext context, String url) {
  if (!url.startsWith('mem://')) return null;
  final parts = url.replaceFirst('mem://', '').split('/');
  final taskLabel = parts.first;
  final imgLabel = parts.last.toUpperCase();
  const palette = <Color>[
    Color(0xFF1E3A8A),
    Color(0xFF0F766E),
    Color(0xFF4338CA),
    Color(0xFF9A3412),
  ];
  final idx = int.tryParse(imgLabel.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
  return Container(
    width: double.infinity,
    height: double.infinity,
    color: palette[(idx - 1) % palette.length],
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_camera_outlined,
            color: Colors.white70,
            size: 32,
          ),
          const SizedBox(height: 6),
          Text(
            '$taskLabel • $imgLabel',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    ),
  );
}

List<Task> _buildAugust2026ConsultaTasks() {
  return [
    Task(
      id: 't-aug-15-1',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO OLIVEIRA SANTOS',
      locais: const ['SE TERESINA II (TSD)', 'SE PIRIPIRI NORTE (PPN)'],
      equipes: const ['EQUIPE ALTA TENSÃO TERESINA'],
      executores: const ['CARLOS MENDES', 'MARIA COSTA'],
      frota: 'CAMINHÃO MUNCK ABC-1234',
      tipo: 'MP',
      tarefa:
          'TSD: Manutenção preventiva anual em disjuntor 230kV com ensaio de resistência de contato, termografia e revisão de intertravamento',
      observacoes:
          'Confirmar bloqueio de segurança com o centro de operação regional antes do início.',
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
    Task(
      id: 't-aug-15-2',
      status: 'ANDA',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'ANA CLARA SILVA',
      locais: const ['THE'],
      tipo: 'MC',
      tarefa: 'THE: Inspeção termográfica em chaves seccionadoras 230kV',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-aug-15-3',
      status: 'CONC',
      regional: 'MA',
      divisao: 'NEPTRFMT',
      coordenador: 'ROBERTO LIMA',
      locais: const ['IMP'],
      tipo: 'IN',
      tarefa: 'IMP: Calibração de relés diferenciais 87T no bay 02',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-aug-15-4',
      status: 'CANC',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSA'],
      tipo: 'MP',
      tarefa: 'TSA: Revisão preventiva do banco de baterias 125Vcc',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-aug-15-5',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['BPE'],
      tipo: 'MP',
      tarefa: 'BPE: Ensaio dielétrico em buchas condensivas do autotransformador',
      dataInicio: DateTime(2026, 8, 15),
      dataFim: DateTime(2026, 8, 15),
    ),
    Task(
      id: 't-aug-31',
      status: 'PROG',
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'LEONARDO',
      locais: const ['TSD'],
      tipo: 'MP',
      tarefa: 'TSD: Inspeção de fechamento mensal do pátio 500kV',
      dataInicio: DateTime(2026, 8, 31),
      dataFim: DateTime(2026, 8, 31),
    ),
  ];
}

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

  testWidgets(
    'UI-ATIV-004 (Claro estreito 320/200% e 390/160%): grade agosto/2026, dia 31 inteiro, dia 15 com 5 tarefas, fotos índice 2 e perfil consulta',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        capturedErrors.add(details);
        previousOnError?.call(details);
      };
      addTearDown(() {
        FlutterError.onError = previousOnError;
      });

      final tasks = _buildAugust2026ConsultaTasks();
      final fakeAnexos = _FakeAnexoService(
        byTask: {
          't-aug-15-1': _fakePhotos('t-aug-15-1', 3),
        },
      );
      final targetMonth = DateTime(2026, 8, 1);

      for (final scenario in const [
        (id: 'claro-320-200', size: Size(320, 640), textScale: 2.0),
        (id: 'claro-390-160', size: Size(390, 844), textScale: 1.6),
      ]) {
        capturedErrors.clear();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = scenario.size;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('app-${scenario.id}'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scenario.textScale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: MaintenanceCalendarView(
                taskService: _FakeTaskService(),
                filteredTasks: tasks,
                anexoService: fakeAnexos,
                imageBuilder: _fakeImageWidget,
                // Perfil de consulta: sem ações de edição/exclusão/duplicação/subtarefa
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Navega até Agosto de 2026 usando a navegação mensal real
        final now = DateTime.now();
        final diffMonths =
            (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
        final navTooltip = diffMonths >= 0 ? 'Próximo mês' : 'Mês anterior';
        for (var i = 0; i < diffMonths.abs(); i++) {
          await tester.tap(find.byTooltip(navTooltip));
          await tester.pumpAndSettle();
        }

        // 1) Navegação mensal, legenda do mês e abreviações dos dias acessíveis e sem truncamento
        expect(find.text('Agosto 2026'), findsOneWidget);
        final prevMonthBtn = find.byTooltip('Mês anterior');
        final nextMonthBtn = find.byTooltip('Próximo mês');
        expect(prevMonthBtn, findsOneWidget);
        expect(nextMonthBtn, findsOneWidget);
        expect(tester.getRect(prevMonthBtn).left, greaterThanOrEqualTo(0));
        expect(
          tester.getRect(nextMonthBtn).right,
          lessThanOrEqualTo(scenario.size.width + 0.5),
        );

        final legendFinder =
            find.text('Atividades posicionadas pelos períodos programados');
        expect(legendFinder, findsOneWidget);
        final legendText = tester.widget<Text>(legendFinder);
        expect(legendText.overflow, isNot(TextOverflow.ellipsis));

        for (final weekday in const [
          'Dom',
          'Seg',
          'Ter',
          'Qua',
          'Qui',
          'Sex',
          'Sáb',
        ]) {
          final wdFinder = find.text(weekday);
          expect(wdFinder, findsOneWidget);
          final wdRect = tester.getRect(wdFinder);
          expect(wdRect.left, greaterThanOrEqualTo(0));
          expect(wdRect.right, lessThanOrEqualTo(scenario.size.width + 0.5));
        }

        // 2) Último dia 31 inteiro na 6ª semana e indicador de dia denso (+2) no dia 15
        final gridRect = tester.getRect(find.byType(GridView));
        final day31Cell = find
            .ancestor(of: find.text('31'), matching: find.byType(InkWell))
            .first;
        final day31Rect = tester.getRect(day31Cell);
        expect(day31Rect.bottom, lessThanOrEqualTo(gridRect.bottom + 0.5));
        expect(day31Rect.bottom, lessThanOrEqualTo(scenario.size.height + 0.5));

        final day15Cell = find
            .ancestor(of: find.text('15'), matching: find.byType(InkWell))
            .first;
        final denseBadge = find.descendant(
          of: day15Cell,
          matching: find.text('+2'),
        );
        expect(denseBadge, findsOneWidget);
        final day15Rect = tester.getRect(day15Cell);
        final denseRect = tester.getRect(denseBadge);
        expect(denseRect.top, greaterThanOrEqualTo(day15Rect.top - 0.5));
        expect(denseRect.bottom, lessThanOrEqualTo(day15Rect.bottom + 0.5));
        expect(denseRect.left, greaterThanOrEqualTo(day15Rect.left - 0.5));
        expect(denseRect.right, lessThanOrEqualTo(day15Rect.right + 0.5));

        // 3) Abre o último dia 31, verifica leitura e ausência de edit/delete, e fecha
        await tester.tap(find.text('31'));
        await tester.pumpAndSettle();
        final modal31 = find.byType(Dialog);
        expect(
          find.descendant(of: modal31, matching: find.text('Atividades do dia 31')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal31, matching: find.text('31 de Agosto de 2026')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: modal31,
            matching: find.byIcon(Icons.more_vert_rounded),
          ),
          findsNothing,
        );
        expect(find.text('Editar'), findsNothing);
        expect(find.text('Excluir'), findsNothing);
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);

        // 4) Abre o dia 15 (5 tarefas), valida cabeçalho adaptável sem truncamento e cartão com título longo
        await tester.tap(find.text('15'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        final modal = find.byType(Dialog);
        expect(modal, findsOneWidget);
        final modalRect = tester.getRect(modal);

        final modalTitleFinder = find.descendant(
          of: modal,
          matching: find.text('Atividades do dia 15'),
        );
        final modalDateFinder = find.descendant(
          of: modal,
          matching: find.text('15 de Agosto de 2026'),
        );
        final counterFinder = find.descendant(
          of: modal,
          matching: find.text('1 de 5'),
        );
        final closeFinder = find.descendant(
          of: modal,
          matching: find.byTooltip('Fechar'),
        );

        expect(modalTitleFinder, findsOneWidget);
        expect(modalDateFinder, findsOneWidget);
        expect(counterFinder, findsOneWidget);
        expect(closeFinder, findsOneWidget);
        expect(
          tester.widget<Text>(modalTitleFinder).overflow,
          isNot(TextOverflow.ellipsis),
        );
        expect(
          tester.widget<Text>(modalDateFinder).overflow,
          isNot(TextOverflow.ellipsis),
        );
        expect(tester.getRect(closeFinder).right, lessThanOrEqualTo(modalRect.right + 0.5));

        final longTitleFinder = find.descendant(
          of: modal,
          matching: find.textContaining(
            'Manutenção preventiva anual em disjuntor 230kV',
          ),
        );
        expect(longTitleFinder, findsOneWidget);
        final longTitleRect = tester.getRect(longTitleFinder);
        expect(longTitleRect.left, greaterThanOrEqualTo(modalRect.left - 0.5));
        expect(longTitleRect.right, lessThanOrEqualTo(modalRect.right + 0.5));

        // Botão real de chat presente e deslocado junto aos badges para liberar largura do título
        final chatFinder = find.descendant(
          of: modal,
          matching: find.byTooltip('Abrir chat da tarefa'),
        );
        expect(chatFinder, findsOneWidget);
        expect(
          tester.getRect(chatFinder).top,
          greaterThanOrEqualTo(longTitleRect.bottom - 1.0),
        );

        // Mini Gantt e legenda sem overflow
        expect(
          find.descendant(of: modal, matching: find.text('13/08/2026 até 18/08/2026')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('6 dias')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('Dia 3 de 6')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('Execução')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('Deslocamento')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('Planejamento')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modal, matching: find.text('Dia Selecionado (15)')),
          findsOneWidget,
        );

        // Perfil de consulta: ausência de menu edit/delete
        expect(
          find.descendant(
            of: modal,
            matching: find.byIcon(Icons.more_vert_rounded),
          ),
          findsNothing,
        );
        expect(find.text('Editar'), findsNothing);
        expect(find.text('Excluir'), findsNothing);

        // 5) Carrossel de fotos fictícias: avança para foto 2, abre visualizador no índice 2 e retorna ao mesmo índice
        final carouselFinder = find.byKey(
          const ValueKey('task-image-carousel-t-aug-15-1'),
        );
        await tester.ensureVisible(carouselFinder);
        await tester.pumpAndSettle();
        expect(find.text('1/3'), findsOneWidget);
        expect(find.text('t-aug-15-1 • IMG_1'), findsOneWidget);

        final nextPhotoBtn = find.byTooltip('Próxima imagem');
        await tester.ensureVisible(nextPhotoBtn);
        await tester.pumpAndSettle();
        await tester.tap(nextPhotoBtn);
        await tester.pumpAndSettle();
        expect(find.text('2/3'), findsOneWidget);
        expect(find.text('t-aug-15-1 • IMG_2'), findsOneWidget);

        final expandBtn = find.byTooltip('Ampliar imagem');
        await tester.ensureVisible(expandBtn);
        await tester.pumpAndSettle();
        await tester.tap(expandBtn);
        await tester.pumpAndSettle();

        final viewerFinder = find.byType(InteractiveViewer);
        expect(viewerFinder, findsOneWidget);
        expect(find.text('2 de 3'), findsOneWidget);
        expect(
          find.descendant(
            of: viewerFinder,
            matching: find.text('t-aug-15-1 • IMG_2'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Fechar visualizador'));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);
        expect(find.text('2/3'), findsOneWidget);
        expect(find.text('t-aug-15-1 • IMG_2'), findsOneWidget);

        // 6) Navegação Anterior / Próxima visível em tela estreita percorrendo as 5 atividades
        final prevBtnFinder = find.descendant(
          of: modal,
          matching: find.widgetWithText(TextButton, 'Anterior'),
        );
        final nextBtnFinder = find.descendant(
          of: modal,
          matching: find.widgetWithText(TextButton, 'Próxima'),
        );
        expect(prevBtnFinder, findsOneWidget);
        expect(nextBtnFinder, findsOneWidget);
        expect(
          tester.getRect(prevBtnFinder).left,
          greaterThanOrEqualTo(modalRect.left - 0.5),
        );
        expect(
          tester.getRect(nextBtnFinder).right,
          lessThanOrEqualTo(modalRect.right + 0.5),
        );
        expect(tester.widget<TextButton>(prevBtnFinder).onPressed, isNull);

        const expectedSnippets = [
          'Inspeção termográfica em chaves',
          'Calibração de relés diferenciais',
          'Revisão preventiva do banco de baterias',
          'Ensaio dielétrico em buchas condensivas',
        ];
        for (var i = 0; i < expectedSnippets.length; i++) {
          await tester.tap(nextBtnFinder);
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: modal, matching: find.text('${i + 2} de 5')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: modal,
              matching: find.textContaining(expectedSnippets[i]),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: modal,
              matching: find.byIcon(Icons.more_vert_rounded),
            ),
            findsNothing,
          );
        }
        expect(tester.widget<TextButton>(nextBtnFinder).onPressed, isNull);

        for (var i = 4; i >= 1; i--) {
          await tester.tap(prevBtnFinder);
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: modal, matching: find.text('$i de 5')),
            findsOneWidget,
          );
        }
        expect(longTitleFinder, findsOneWidget);

        // 7) Fechamento do modal e confirmação de zero erros de renderização
        await tester.tap(closeFinder);
        await tester.pumpAndSettle();
        expect(find.text('Atividades do dia 15'), findsNothing);
        expect(find.text('Agosto 2026'), findsOneWidget);
        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'UI-ATIV-004 (Claro 320/200% semântica): nome acessível da rota/cabeçalho sem duplicação e atualização do contador 1 de 5 para 2 de 5',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.runAsync(() async => loadRealTestFonts());
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          capturedErrors.add(details);
          previousOnError?.call(details);
        };
        addTearDown(() {
          FlutterError.onError = previousOnError;
        });

        final tasks = _buildAugust2026ConsultaTasks();
        final fakeAnexos = _FakeAnexoService(
          byTask: {
            't-aug-15-1': _fakePhotos('t-aug-15-1', 3),
          },
        );
        final targetMonth = DateTime(2026, 8, 1);

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 640);

        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('app-claro-320-200-semantics'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: MaintenanceCalendarView(
                taskService: _FakeTaskService(),
                filteredTasks: tasks,
                anexoService: fakeAnexos,
                imageBuilder: _fakeImageWidget,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final now = DateTime.now();
        final diffMonths =
            (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
        final navTooltip = diffMonths >= 0 ? 'Próximo mês' : 'Mês anterior';
        for (var i = 0; i < diffMonths.abs(); i++) {
          await tester.tap(find.byTooltip(navTooltip));
          await tester.pumpAndSettle();
        }

        await tester.tap(find.text('15'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        final modal = find.byType(Dialog);
        expect(modal, findsOneWidget);

        final modalTitleFinder = find.descendant(
          of: modal,
          matching: find.text('Atividades do dia 15'),
        );
        final modalDateFinder = find.descendant(
          of: modal,
          matching: find.text('15 de Agosto de 2026'),
        );
        final counter1Finder = find.descendant(
          of: modal,
          matching: find.text('1 de 5'),
        );
        final closeFinder = find.descendant(
          of: modal,
          matching: find.byTooltip('Fechar'),
        );
        final prevBtnFinder = find.descendant(
          of: modal,
          matching: find.widgetWithText(TextButton, 'Anterior'),
        );
        final nextBtnFinder = find.descendant(
          of: modal,
          matching: find.widgetWithText(TextButton, 'Próxima'),
        );

        // 1) Cabeçalho como heading folha nomeando a rota sem duplicação no escopo da rota
        final titleSemantics = tester.getSemantics(modalTitleFinder);
        expect(
          titleSemantics,
          matchesSemantics(
            label: 'Atividades do dia 15',
            isHeader: true,
            namesRoute: true,
            children: const <Matcher>[],
          ),
        );

        SemanticsNode? scopeNode = titleSemantics.parent;
        while (scopeNode != null &&
            !scopeNode.getSemanticsData().hasFlag(SemanticsFlag.scopesRoute)) {
          scopeNode = scopeNode.parent;
        }
        expect(scopeNode, isNotNull);
        final routeScope = scopeNode!;
        expect(routeScope.label, isEmpty);

        List<SemanticsNode> collectMatchingNodes(
          SemanticsNode root,
          bool Function(SemanticsNode) predicate,
        ) {
          final matches = <SemanticsNode>[];
          void visit(SemanticsNode node) {
            if (predicate(node)) {
              matches.add(node);
            }
            node.visitChildren((child) {
              visit(child);
              return true;
            });
          }

          visit(root);
          return matches;
        }

        final titleNodes = collectMatchingNodes(
          routeScope,
          (node) => node.label.contains('Atividades do dia 15'),
        );
        expect(titleNodes, hasLength(1));
        expect(titleNodes.single.id, titleSemantics.id);

        // 2) Data e contador inicial 1 de 5 como nós folha acessíveis (contador com liveRegion)
        final dateSemantics = tester.getSemantics(modalDateFinder);
        expect(
          dateSemantics,
          matchesSemantics(
            label: '15 de Agosto de 2026',
            children: const <Matcher>[],
          ),
        );

        final counter1Semantics = tester.getSemantics(counter1Finder);
        expect(
          counter1Semantics,
          matchesSemantics(
            label: '1 de 5',
            isLiveRegion: true,
            children: const <Matcher>[],
          ),
        );
        final counter1Nodes = collectMatchingNodes(
          routeScope,
          (node) => node.label == '1 de 5',
        );
        expect(counter1Nodes, hasLength(1));
        expect(counter1Nodes.single.id, counter1Semantics.id);

        // Controles de fechamento e paginação continuam acessíveis
        final closeData = tester.getSemantics(closeFinder).getSemanticsData();
        expect('${closeData.label} ${closeData.tooltip}', contains('Fechar'));
        expect(tester.getSemantics(prevBtnFinder).label, contains('Anterior'));
        expect(tester.getSemantics(nextBtnFinder).label, contains('Próxima'));

        // 3) Acionar Próxima atualiza a posição acessível de 1 de 5 para 2 de 5 com liveRegion
        await tester.tap(nextBtnFinder);
        await tester.pumpAndSettle();

        final counter2Finder = find.descendant(
          of: modal,
          matching: find.text('2 de 5'),
        );
        expect(counter2Finder, findsOneWidget);
        final counter2Semantics = tester.getSemantics(counter2Finder);
        expect(
          counter2Semantics,
          matchesSemantics(
            label: '2 de 5',
            isLiveRegion: true,
            children: const <Matcher>[],
          ),
        );
        final counter2Nodes = collectMatchingNodes(
          routeScope,
          (node) => node.label == '2 de 5',
        );
        expect(counter2Nodes, hasLength(1));
        expect(counter2Nodes.single.id, counter2Semantics.id);

        // Título segue único após paginação
        final titleNodesAfterNext = collectMatchingNodes(
          routeScope,
          (node) => node.label.contains('Atividades do dia 15'),
        );
        expect(titleNodesAfterNext, hasLength(1));
        expect(titleNodesAfterNext.single.id, titleSemantics.id);

        // 4) Acionar Anterior retorna a posição acessível para 1 de 5 com liveRegion
        await tester.tap(prevBtnFinder);
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(counter1Finder),
          matchesSemantics(
            label: '1 de 5',
            isLiveRegion: true,
            children: const <Matcher>[],
          ),
        );

        await tester.tap(closeFinder);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
