import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/hourly_calendar_view.dart';

double _contrastRatio(
  Color foreground,
  Color background, {
  Color baseSurface = Colors.white,
}) {
  final effectiveBg = Color.alphaBlend(background, baseSurface);
  final effectiveFg = Color.alphaBlend(foreground, effectiveBg);
  final l1 = effectiveFg.computeLuminance();
  final l2 = effectiveBg.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Task _makeTask({
  required String id,
  required String tarefa,
  required DateTime inicio,
  required DateTime fim,
  List<GanttSegment> ganttSegments = const [],
  List<ExecutorPeriod> executorPeriods = const [],
}) {
  return Task(
    id: id,
    status: 'PROG',
    regional: 'REG-N',
    divisao: 'DIV-1',
    tipo: 'BEA',
    tarefa: tarefa,
    coordenador: 'Coord Teste',
    dataInicio: inicio,
    dataFim: fim,
    ganttSegments: ganttSegments,
    executorPeriods: executorPeriods,
  );
}

Widget _wrapApp(
  Widget child, {
  required AppTheme theme,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: ThemeService.getThemeData(theme),
    builder: (context, appChild) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      );
    },
    home: Scaffold(body: child),
  );
}

class _HourlyRangeHarness extends StatefulWidget {
  final List<Task> initialTasks;
  final DateTime initialStartDate;
  final DateTime initialEndDate;
  final AppTheme theme;

  const _HourlyRangeHarness({
    super.key,
    required this.initialTasks,
    required this.initialStartDate,
    required this.initialEndDate,
    required this.theme,
  });

  @override
  State<_HourlyRangeHarness> createState() => _HourlyRangeHarnessState();
}

class _HourlyRangeHarnessState extends State<_HourlyRangeHarness> {
  late List<Task> _tasks;
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    _tasks = widget.initialTasks;
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
  }

  void updateRange({
    required DateTime startDate,
    required DateTime endDate,
    required List<Task> tasks,
  }) {
    setState(() {
      _startDate = startDate;
      _endDate = endDate;
      _tasks = tasks;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _wrapApp(
      HourlyCalendarView(
        tasks: _tasks,
        startDate: _startDate,
        endDate: _endDate,
      ),
      theme: widget.theme,
    );
  }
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
    'Claro: calendário vazio exibe 24 rótulos horários alinhados em 44px, cabeçalhos e sem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final lightColors = TFSemanticColors.light();

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: const [],
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 12),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);

      expect(find.text('10/03 • Ter'), findsOneWidget);
      expect(find.text('11/03 • Qua'), findsOneWidget);
      expect(find.text('12/03 • Qui'), findsOneWidget);

      double? previousTop;
      for (var h = 0; h < 24; h++) {
        final label = '${h.toString().padLeft(2, '0')}:00';
        final finder = find.text(label);
        expect(finder, findsOneWidget);
        final top = tester.getTopLeft(finder).dy;
        if (previousTop != null) {
          expect(top - previousTop, closeTo(44.0, 0.01));
        }
        previousTop = top;
      }

      final hourText = tester.widget<Text>(find.text('08:00'));
      expect(hourText.style?.color, lightColors.textSecondary);
      expect(hourText.style?.fontWeight, FontWeight.w600);
      expect(
        hourText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        _contrastRatio(hourText.style!.color!, lightColors.background),
        greaterThanOrEqualTo(4.5),
      );

      final headerText = tester.widget<Text>(find.text('10/03 • Ter'));
      expect(headerText.style?.color, lightColors.textPrimary);
      final headerContainer = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('10/03 • Ter'),
              matching: find.byType(Container),
            )
            .first,
      );
      final headerDeco = headerContainer.decoration as BoxDecoration?;
      expect(headerDeco?.color, lightColors.surfaceSecondary);
      expect(
        _contrastRatio(headerText.style!.color!, headerDeco!.color!),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets(
    'Claro: tarefa longa e tarefas curtas preservam escala, legibilidade e zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final lightColors = TFSemanticColors.light();
      const longTitle =
          'Manutenção preventiva completa na Subestação Norte - Circuito Principal 230kV';

      final tasks = [
        _makeTask(
          id: 't-long',
          tarefa: longTitle,
          inicio: DateTime(2026, 3, 10, 8, 0),
          fim: DateTime(2026, 3, 10, 16, 0),
        ),
        _makeTask(
          id: 't-1h',
          tarefa: 'Inspeção de relés 1h',
          inicio: DateTime(2026, 3, 10, 17, 0),
          fim: DateTime(2026, 3, 10, 18, 0),
        ),
        _makeTask(
          id: 't-30m',
          tarefa: 'Checklist rápido 30m',
          inicio: DateTime(2026, 3, 10, 18, 30),
          fim: DateTime(2026, 3, 10, 19, 0),
        ),
        _makeTask(
          id: 't-15m',
          tarefa: 'Briefing 15m',
          inicio: DateTime(2026, 3, 10, 19, 15),
          fim: DateTime(2026, 3, 10, 19, 30),
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 10),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);

      final longPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text(longTitle),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(longPos.top, 8 * 44.0);
      expect(longPos.height, 8 * 44.0);

      final longTitleWidget = tester.widget<Text>(find.text(longTitle));
      expect(longTitleWidget.maxLines, 3);
      expect(longTitleWidget.style?.color, lightColors.textPrimary);

      final longTimeWidget = tester.widget<Text>(find.text('08:00 - 16:00'));
      expect(longTimeWidget.style?.color, lightColors.textSecondary);
      expect(
        longTimeWidget.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      final longBlockContainer = tester.widget<Container>(
        find
            .ancestor(
              of: find.text(longTitle),
              matching: find.byType(Container),
            )
            .first,
      );
      final longBlockBg =
          (longBlockContainer.decoration as BoxDecoration).color!;
      expect(
        _contrastRatio(longTitleWidget.style!.color!, longBlockBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(longTimeWidget.style!.color!, longBlockBg),
        greaterThanOrEqualTo(4.5),
      );

      final oneHourPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('Inspeção de relés 1h'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(oneHourPos.top, 17 * 44.0);
      expect(oneHourPos.height, 44.0);
      expect(find.text('17:00 - 18:00'), findsOneWidget);

      final halfHourPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('Checklist rápido 30m'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(halfHourPos.height, 22.0);
      expect(find.text('18:30 - 19:00'), findsOneWidget);

      // 15 min: marca compacta sem texto recortado + acessibilidade por Semantics e Tooltip
      expect(find.text('Briefing 15m'), findsNothing);
      final quarterHourFinder = find.bySemanticsLabel(
        'Briefing 15m, 19:15 - 19:30',
      );
      expect(quarterHourFinder, findsOneWidget);
      final quarterHourPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: quarterHourFinder,
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(quarterHourPos.top, 19.25 * 44.0);
      expect(quarterHourPos.height, 11.0);

      await tester.ensureVisible(quarterHourFinder);
      await tester.pump();
      await tester.tap(quarterHourFinder);
      await tester.pump();
      expect(find.text('Briefing 15m\n19:15 - 19:30'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Claro (escala de texto 1,6x): 15 min usa marca compacta sem texto recortado com Tooltip e semântica',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tasks = [
        _makeTask(
          id: 'short-15m',
          tarefa: 'Ação Curta 15m',
          inicio: DateTime(2026, 3, 10, 8, 0),
          fim: DateTime(2026, 3, 10, 8, 15),
        ),
        _makeTask(
          id: 'short-30m',
          tarefa: 'Ação 30m Escala Alta',
          inicio: DateTime(2026, 3, 10, 9, 0),
          fim: DateTime(2026, 3, 10, 9, 30),
        ),
        _makeTask(
          id: 'long-4h',
          tarefa: 'Manutenção Programada Subestação Leste',
          inicio: DateTime(2026, 3, 10, 10, 0),
          fim: DateTime(2026, 3, 10, 14, 0),
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 10),
          ),
          theme: AppTheme.light,
          textScale: 1.6,
        ),
      );

      expect(tester.takeException(), isNull);

      // 15 min a 1,6x: sem texto recortado dentro da barra, acessível via Semantics e Tooltip
      final compact15mFinder = find.bySemanticsLabel(
        'Ação Curta 15m, 08:00 - 08:15',
      );
      expect(compact15mFinder, findsOneWidget);
      final compact15mContainer = find
          .ancestor(
            of: compact15mFinder,
            matching: find.byType(Container),
          )
          .first;
      expect(
        find.descendant(
          of: compact15mContainer,
          matching: find.byType(Text),
        ),
        findsNothing,
      );

      final compact15mPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: compact15mFinder,
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(compact15mPos.top, 8 * 44.0);
      expect(compact15mPos.height, 11.0);

      // Gesto de toque no Tooltip exibe nome e horário completos
      await tester.tap(compact15mFinder);
      await tester.pump();
      expect(find.text('Ação Curta 15m\n08:00 - 08:15'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      // Gesto de long press também aciona o Tooltip
      await tester.longPress(compact15mFinder);
      await tester.pump();
      expect(find.text('Ação Curta 15m\n08:00 - 08:15'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      // 30 min a 1,6x também evita texto recortado na altura
      final compact30mFinder = find.bySemanticsLabel(
        'Ação 30m Escala Alta, 09:00 - 09:30',
      );
      expect(compact30mFinder, findsOneWidget);
      expect(find.text('Ação 30m Escala Alta'), findsNothing);

      // Tarefa longa continua legível em 1,6x sem overflow
      expect(
        find.text('Manutenção Programada Subestação Leste'),
        findsOneWidget,
      );
      expect(find.text('10:00 - 14:00'), findsOneWidget);
    },
  );

  testWidgets(
    'Claro: tarefas sobrepostas são separadas em faixas sem oclusão e contíguas mantêm largura total',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tasks = [
        _makeTask(
          id: 'ov-a',
          tarefa: 'Equipe Alfa',
          inicio: DateTime(2026, 3, 10, 8, 0),
          fim: DateTime(2026, 3, 10, 12, 0),
        ),
        _makeTask(
          id: 'ov-b',
          tarefa: 'Equipe Beta',
          inicio: DateTime(2026, 3, 10, 9, 0),
          fim: DateTime(2026, 3, 10, 11, 0),
        ),
        _makeTask(
          id: 'ov-c',
          tarefa: 'Equipe Gama',
          inicio: DateTime(2026, 3, 10, 10, 0),
          fim: DateTime(2026, 3, 10, 13, 0),
        ),
        _makeTask(
          id: 'seq-d',
          tarefa: 'Bloco Contíguo 1',
          inicio: DateTime(2026, 3, 10, 14, 0),
          fim: DateTime(2026, 3, 10, 16, 0),
        ),
        _makeTask(
          id: 'seq-e',
          tarefa: 'Bloco Contíguo 2',
          inicio: DateTime(2026, 3, 10, 16, 0),
          fim: DateTime(2026, 3, 10, 18, 0),
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 10),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);

      final posAFinder = find
          .ancestor(
            of: find.text('Equipe Alfa'),
            matching: find.byType(Positioned),
          )
          .first;
      final posBFinder = find
          .ancestor(
            of: find.text('Equipe Beta'),
            matching: find.byType(Positioned),
          )
          .first;
      final posCFinder = find
          .ancestor(
            of: find.text('Equipe Gama'),
            matching: find.byType(Positioned),
          )
          .first;

      final posA = tester.widget<Positioned>(posAFinder);
      final posB = tester.widget<Positioned>(posBFinder);
      final posC = tester.widget<Positioned>(posCFinder);

      // Escala vertical preservada
      expect(posA.top, 8 * 44.0);
      expect(posA.height, 4 * 44.0);
      expect(posB.top, 9 * 44.0);
      expect(posB.height, 2 * 44.0);
      expect(posC.top, 10 * 44.0);
      expect(posC.height, 3 * 44.0);

      // Faixas horizontais sem sobreposição entre si
      final rectA = tester.getRect(posAFinder);
      final rectB = tester.getRect(posBFinder);
      final rectC = tester.getRect(posCFinder);
      expect(rectA.right, lessThan(rectB.left));
      expect(rectB.right, lessThan(rectC.left));

      // Contraste preservado tanto na faixa par quanto na faixa ímpar
      final containerA = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Equipe Alfa'),
              matching: find.byType(Container),
            )
            .first,
      );
      final containerB = tester.widget<Container>(
        find
            .ancestor(
              of: find.text('Equipe Beta'),
              matching: find.byType(Container),
            )
            .first,
      );
      final bgA = (containerA.decoration as BoxDecoration).color!;
      final bgB = (containerB.decoration as BoxDecoration).color!;
      expect(bgA, isNot(equals(bgB)));

      final titleB = tester.widget<Text>(find.text('Equipe Beta'));
      final timeB = tester.widget<Text>(find.text('09:00 - 11:00'));
      expect(
        _contrastRatio(titleB.style!.color!, bgB),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(timeB.style!.color!, bgB),
        greaterThanOrEqualTo(4.5),
      );

      // Tarefas contíguas (14-16 e 16-18) não colidem e mantêm largura cheia útil (208px)
      final posD = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('Bloco Contíguo 1'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      final posE = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('Bloco Contíguo 2'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(posD.width, 208.0);
      expect(posE.width, 208.0);
    },
  );

  testWidgets(
    'Claro (sobreposição densa): 10 barras simultâneas possuem 10 offsets distintos e todas (incluindo a última) são acessíveis',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tasks = List.generate(10, (index) {
        final number = (index + 1).toString().padLeft(2, '0');
        return _makeTask(
          id: 'dense-$number',
          tarefa: 'Atividade $number',
          inicio: DateTime(2026, 3, 10, 9, 0),
          fim: DateTime(2026, 3, 10, 11, 0),
        );
      });

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 10),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);

      final leftOffsets = <double>[];
      final rects = <Rect>[];
      final semanticFinders = <Finder>[];

      for (var i = 1; i <= 10; i++) {
        final number = i.toString().padLeft(2, '0');
        final label = 'Atividade $number, 09:00 - 11:00';
        final barFinder = find.bySemanticsLabel(label);
        expect(barFinder, findsOneWidget);
        semanticFinders.add(barFinder);

        final posFinder = find
            .ancestor(
              of: barFinder,
              matching: find.byType(Positioned),
            )
            .first;
        final pos = tester.widget<Positioned>(posFinder);
        expect(pos.top, 9 * 44.0);
        expect(pos.height, 2 * 44.0);
        expect(pos.left, isNotNull);
        expect(pos.width, isNotNull);
        expect(pos.left!, greaterThanOrEqualTo(6.0));
        expect(pos.left! + pos.width!, lessThanOrEqualTo(214.01));

        // Em barras densas estreitas, usa marca compacta sem texto recortado
        final blockContainer = find
            .ancestor(
              of: barFinder,
              matching: find.byType(Container),
            )
            .first;
        expect(
          find.descendant(
            of: blockContainer,
            matching: find.byType(Text),
          ),
          findsNothing,
        );

        leftOffsets.add(double.parse(pos.left!.toStringAsFixed(2)));
        rects.add(tester.getRect(posFinder));
      }

      // Todos os 10 offsets horizontais são distintos e sem reempilhamento
      expect(leftOffsets.toSet().length, 10);
      for (var i = 0; i < rects.length - 1; i++) {
        expect(rects[i].right, lessThan(rects[i + 1].left));
      }

      // Primeira e última atividade (10ª) são diretamente atingíveis via gesto do Tooltip
      await tester.tap(semanticFinders.first);
      await tester.pump();
      expect(find.text('Atividade 01\n09:00 - 11:00'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      await tester.tap(semanticFinders.last);
      await tester.pump();
      expect(find.text('Atividade 10\n09:00 - 11:00'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Claro: preserva precedência de segmentos e rolagem horizontal',
    (tester) async {
      tester.view.physicalSize = const Size(800, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tasks = [
        _makeTask(
          id: 'prec-exec',
          tarefa: 'Prioridade Executor',
          inicio: DateTime(2026, 3, 10, 13, 0),
          fim: DateTime(2026, 3, 10, 15, 0),
          executorPeriods: [
            ExecutorPeriod(
              executorId: 'ex-1',
              executorNome: 'João',
              periods: [
                GanttSegment(
                  dataInicio: DateTime(2026, 3, 10, 7, 0),
                  dataFim: DateTime(2026, 3, 10, 9, 0),
                  label: 'Exec',
                  tipo: 'BEA',
                ),
              ],
            ),
          ],
        ),
        _makeTask(
          id: 'prec-seg',
          tarefa: 'Prioridade Segmento',
          inicio: DateTime(2026, 3, 10, 15, 0),
          fim: DateTime(2026, 3, 10, 17, 0),
          ganttSegments: [
            GanttSegment(
              dataInicio: DateTime(2026, 3, 10, 10, 0),
              dataFim: DateTime(2026, 3, 10, 12, 0),
              label: 'Seg',
              tipo: 'BEA',
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 3, 10),
            endDate: DateTime(2026, 3, 15),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('07:00 - 09:00'), findsOneWidget);
      expect(find.text('13:00 - 15:00'), findsNothing);
      expect(find.text('10:00 - 12:00'), findsOneWidget);
      expect(find.text('15:00 - 17:00'), findsNothing);

      final horizontalScrollFinder = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      );
      expect(horizontalScrollFinder, findsOneWidget);

      final horizontalScroll =
          tester.widget<SingleChildScrollView>(horizontalScrollFinder);
      expect(horizontalScroll.controller, isNotNull);
      expect(horizontalScroll.controller!.offset, 0.0);

      horizontalScroll.controller!.jumpTo(400.0);
      await tester.pump();
      expect(horizontalScroll.controller!.offset, greaterThan(0.0));
      expect(find.text('15/03 • Dom'), findsOneWidget);
    },
  );

  for (final preservedTheme in [AppTheme.dark, AppTheme.axia]) {
    testWidgets(
      '${preservedTheme.name}: preserva layout e estilos legados sem aplicar recorte Claro',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await ThemeService.saveTheme(preservedTheme);

        final tasks = [
          _makeTask(
            id: 'leg-a',
            tarefa: 'Legado A',
            inicio: DateTime(2026, 3, 10, 8, 0),
            fim: DateTime(2026, 3, 10, 10, 0),
          ),
          _makeTask(
            id: 'leg-b',
            tarefa: 'Legado B',
            inicio: DateTime(2026, 3, 10, 9, 0),
            fim: DateTime(2026, 3, 10, 11, 0),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            HourlyCalendarView(
              tasks: tasks,
              startDate: DateTime(2026, 3, 10),
              endDate: DateTime(2026, 3, 10),
            ),
            theme: preservedTheme,
          ),
        );

        expect(tester.takeException(), isNull);

        // Rótulo horário preservado no estilo legado
        final hourText = tester.widget<Text>(find.text('08:00'));
        expect(hourText.style?.color, Colors.black54);

        // Cabeçalho preservado no estilo legado
        final headerContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('10/03 • Ter'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (headerContainer.decoration as BoxDecoration).color,
          Colors.blue[50],
        );

        // Blocos preservam geometria empilhada (left: 6, right: 6) e cor legada deepPurple (alpha exato 38/255)
        final posA = tester.widget<Positioned>(
          find
              .ancestor(
                of: find.text('Legado A'),
                matching: find.byType(Positioned),
              )
              .first,
        );
        final posB = tester.widget<Positioned>(
          find
              .ancestor(
                of: find.text('Legado B'),
                matching: find.byType(Positioned),
              )
              .first,
        );
        expect(posA.left, 6.0);
        expect(posA.right, 6.0);
        expect(posB.left, 6.0);
        expect(posB.right, 6.0);

        final blockContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('Legado A'),
                matching: find.byType(Container),
              )
              .first,
        );
        final blockColor = (blockContainer.decoration as BoxDecoration).color!;
        expect(blockColor, Colors.deepPurple.withAlpha(38));
      },
    );

    testWidgets(
      '${preservedTheme.name}: troca de intervalo no mesmo widget atualiza datas e preserva controlador e identidade legada',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await ThemeService.saveTheme(preservedTheme);

        final harnessKey = GlobalKey<_HourlyRangeHarnessState>();
        await tester.pumpWidget(
          _HourlyRangeHarness(
            key: harnessKey,
            theme: preservedTheme,
            initialStartDate: DateTime(2026, 12, 14),
            initialEndDate: DateTime(2026, 12, 20),
            initialTasks: [
              _makeTask(
                id: 'leg-sem-14',
                tarefa: 'Legado Semana 14/12',
                inicio: DateTime(2026, 12, 14, 8, 0),
                fim: DateTime(2026, 12, 14, 10, 0),
              ),
            ],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('14/12 • Seg'), findsOneWidget);
        expect(find.text('20/12 • Dom'), findsOneWidget);
        expect(find.text('21/12 • Seg'), findsNothing);
        expect(find.text('Legado Semana 14/12'), findsOneWidget);

        final stateBefore = tester.state(find.byType(HourlyCalendarView));
        final horizontalFinder = find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.horizontal,
        );
        expect(horizontalFinder, findsOneWidget);
        final hControllerBefore =
            tester.widget<SingleChildScrollView>(horizontalFinder).controller!;
        hControllerBefore.jumpTo(120.0);
        await tester.pump();
        expect(hControllerBefore.offset, closeTo(120.0, 0.01));

        harnessKey.currentState!.updateRange(
          startDate: DateTime(2026, 12, 21),
          endDate: DateTime(2026, 12, 27),
          tasks: [
            _makeTask(
              id: 'leg-sem-21',
              tarefa: 'Legado Semana 21/12',
              inicio: DateTime(2026, 12, 21, 10, 0),
              fim: DateTime(2026, 12, 21, 12, 0),
            ),
          ],
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('14/12 • Seg'), findsNothing);
        expect(find.text('20/12 • Dom'), findsNothing);
        expect(find.text('21/12 • Seg'), findsOneWidget);
        expect(find.text('27/12 • Dom'), findsOneWidget);
        expect(find.text('Legado Semana 14/12'), findsNothing);
        expect(find.text('Legado Semana 21/12'), findsOneWidget);

        expect(
          identical(tester.state(find.byType(HourlyCalendarView)), stateBefore),
          isTrue,
        );
        final hControllerAfter =
            tester.widget<SingleChildScrollView>(horizontalFinder).controller!;
        expect(identical(hControllerAfter, hControllerBefore), isTrue);
        expect(hControllerAfter.offset, closeTo(120.0, 0.01));

        final headerContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('21/12 • Seg'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (headerContainer.decoration as BoxDecoration).color,
          Colors.blue[50],
        );
        final blockContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('Legado Semana 21/12'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (blockContainer.decoration as BoxDecoration).color,
          Colors.deepPurple.withAlpha(38),
        );
      },
    );

    testWidgets(
      '${preservedTheme.name}: virada do dia e fim exato à meia-noite preservam geometria 24h e identidade legada',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await ThemeService.saveTheme(preservedTheme);

        final tasks = [
          _makeTask(
            id: 'leg-virada',
            tarefa: 'Noturna Legado 22h-02h',
            inicio: DateTime(2026, 12, 14, 22, 0),
            fim: DateTime(2026, 12, 15, 2, 0),
          ),
          _makeTask(
            id: 'leg-meia-noite',
            tarefa: 'Fim Meia-Noite Legado',
            inicio: DateTime(2026, 12, 15, 22, 0),
            fim: DateTime(2026, 12, 16, 0, 0),
          ),
          _makeTask(
            id: 'leg-inicio-00',
            tarefa: 'Início Meia-Noite Legado',
            inicio: DateTime(2026, 12, 16, 0, 0),
            fim: DateTime(2026, 12, 16, 2, 0),
          ),
        ];

        await tester.pumpWidget(
          _wrapApp(
            HourlyCalendarView(
              tasks: tasks,
              startDate: DateTime(2026, 12, 14),
              endDate: DateTime(2026, 12, 16),
            ),
            theme: preservedTheme,
          ),
        );

        expect(tester.takeException(), isNull);

        for (var h = 0; h < 24; h++) {
          expect(
            find.text('${h.toString().padLeft(2, '0')}:00'),
            findsOneWidget,
          );
        }

        final header14Rect = tester.getRect(
          find
              .ancestor(
                of: find.text('14/12 • Seg'),
                matching: find.byType(Container),
              )
              .first,
        );
        final header15Rect = tester.getRect(
          find
              .ancestor(
                of: find.text('15/12 • Ter'),
                matching: find.byType(Container),
              )
              .first,
        );
        final header16Rect = tester.getRect(
          find
              .ancestor(
                of: find.text('16/12 • Qua'),
                matching: find.byType(Container),
              )
              .first,
        );

        final overnightTexts = find.text('Noturna Legado 22h-02h');
        expect(overnightTexts, findsNWidgets(2));
        final firstPartFinder = find
            .ancestor(
              of: overnightTexts.at(0),
              matching: find.byType(Positioned),
            )
            .first;
        final secondPartFinder = find
            .ancestor(
              of: overnightTexts.at(1),
              matching: find.byType(Positioned),
            )
            .first;
        final firstPartPos = tester.widget<Positioned>(firstPartFinder);
        final secondPartPos = tester.widget<Positioned>(secondPartFinder);
        final firstPartRect = tester.getRect(firstPartFinder);
        final secondPartRect = tester.getRect(secondPartFinder);

        expect(firstPartPos.top, 22 * 44.0);
        expect(firstPartPos.height, 88.0);
        expect(firstPartPos.left, 6.0);
        expect(firstPartPos.right, 6.0);
        expect(firstPartRect.left, greaterThanOrEqualTo(header14Rect.left));
        expect(firstPartRect.right, lessThanOrEqualTo(header14Rect.right));

        expect(secondPartPos.top, 0.0);
        expect(secondPartPos.height, 88.0);
        expect(secondPartPos.left, 6.0);
        expect(secondPartPos.right, 6.0);
        expect(secondPartRect.left, greaterThanOrEqualTo(header15Rect.left));
        expect(secondPartRect.right, lessThanOrEqualTo(header15Rect.right));

        // Encerramento exato à meia-noite: 2h em 15/12 e ausente em 16/12
        final midnightEndFinder = find.text('Fim Meia-Noite Legado');
        expect(midnightEndFinder, findsOneWidget);
        final midnightEndPosFinder = find
            .ancestor(
              of: midnightEndFinder,
              matching: find.byType(Positioned),
            )
            .first;
        final midnightEndPos = tester.widget<Positioned>(midnightEndPosFinder);
        final midnightEndRect = tester.getRect(midnightEndPosFinder);
        expect(midnightEndPos.top, 22 * 44.0);
        expect(midnightEndPos.height, 88.0);
        expect(midnightEndRect.left, greaterThanOrEqualTo(header15Rect.left));
        expect(midnightEndRect.right, lessThanOrEqualTo(header15Rect.right));

        // Início exato à meia-noite: apenas em 16/12
        final midnightStartFinder = find.text('Início Meia-Noite Legado');
        expect(midnightStartFinder, findsOneWidget);
        final midnightStartPosFinder = find
            .ancestor(
              of: midnightStartFinder,
              matching: find.byType(Positioned),
            )
            .first;
        final midnightStartPos =
            tester.widget<Positioned>(midnightStartPosFinder);
        final midnightStartRect = tester.getRect(midnightStartPosFinder);
        expect(midnightStartPos.top, 0.0);
        expect(midnightStartPos.height, 88.0);
        expect(
          midnightStartRect.left,
          greaterThanOrEqualTo(header16Rect.left),
        );
        expect(
          midnightStartRect.right,
          lessThanOrEqualTo(header16Rect.right),
        );

        // Identidade visual legada intacta
        final hourText = tester.widget<Text>(find.text('08:00'));
        expect(hourText.style?.color, Colors.black54);
        final headerContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('14/12 • Seg'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (headerContainer.decoration as BoxDecoration).color,
          Colors.blue[50],
        );
        final blockContainer = tester.widget<Container>(
          find
              .ancestor(
                of: midnightEndFinder,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (blockContainer.decoration as BoxDecoration).color,
          Colors.deepPurple.withAlpha(38),
        );
      },
    );
  }

  testWidgets(
    'Claro: troca de intervalo no mesmo widget atualiza cabeçalhos, atividades e preserva controladores de rolagem',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harnessKey = GlobalKey<_HourlyRangeHarnessState>();
      await tester.pumpWidget(
        _HourlyRangeHarness(
          key: harnessKey,
          theme: AppTheme.light,
          initialStartDate: DateTime(2026, 12, 14),
          initialEndDate: DateTime(2026, 12, 20),
          initialTasks: [
            _makeTask(
              id: 'sem-14',
              tarefa: 'Inspeção Semana 14/12',
              inicio: DateTime(2026, 12, 14, 9, 0),
              fim: DateTime(2026, 12, 14, 11, 0),
            ),
          ],
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('14/12 • Seg'), findsOneWidget);
      expect(find.text('20/12 • Dom'), findsOneWidget);
      expect(find.text('21/12 • Seg'), findsNothing);
      expect(find.text('Inspeção Semana 14/12'), findsOneWidget);

      final stateBefore = tester.state(find.byType(HourlyCalendarView));
      final horizontalFinder = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      );
      final verticalFinder = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.vertical,
      );
      expect(horizontalFinder, findsOneWidget);
      expect(verticalFinder, findsOneWidget);

      final hControllerBefore =
          tester.widget<SingleChildScrollView>(horizontalFinder).controller!;
      final vControllerBefore =
          tester.widget<SingleChildScrollView>(verticalFinder).controller!;

      hControllerBefore.jumpTo(120.0);
      vControllerBefore.jumpTo(88.0);
      await tester.pump();
      expect(hControllerBefore.offset, closeTo(120.0, 0.01));
      expect(vControllerBefore.offset, closeTo(88.0, 0.01));

      harnessKey.currentState!.updateRange(
        startDate: DateTime(2026, 12, 21),
        endDate: DateTime(2026, 12, 27),
        tasks: [
          _makeTask(
            id: 'sem-21',
            tarefa: 'Manutenção Semana 21/12',
            inicio: DateTime(2026, 12, 21, 10, 0),
            fim: DateTime(2026, 12, 21, 12, 0),
          ),
        ],
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('14/12 • Seg'), findsNothing);
      expect(find.text('20/12 • Dom'), findsNothing);
      expect(find.text('21/12 • Seg'), findsOneWidget);
      expect(find.text('27/12 • Dom'), findsOneWidget);
      expect(find.text('Inspeção Semana 14/12'), findsNothing);
      expect(find.text('Manutenção Semana 21/12'), findsOneWidget);

      final taskPos = tester.widget<Positioned>(
        find
            .ancestor(
              of: find.text('Manutenção Semana 21/12'),
              matching: find.byType(Positioned),
            )
            .first,
      );
      expect(taskPos.top, 10 * 44.0);
      expect(taskPos.height, 2 * 44.0);

      expect(
        identical(tester.state(find.byType(HourlyCalendarView)), stateBefore),
        isTrue,
      );
      final hControllerAfter =
          tester.widget<SingleChildScrollView>(horizontalFinder).controller!;
      final vControllerAfter =
          tester.widget<SingleChildScrollView>(verticalFinder).controller!;
      expect(identical(hControllerAfter, hControllerBefore), isTrue);
      expect(identical(vControllerAfter, vControllerBefore), isTrue);
      expect(hControllerAfter.offset, closeTo(120.0, 0.01));
      expect(vControllerAfter.offset, closeTo(88.0, 0.01));

      for (var h = 0; h < 24; h++) {
        expect(find.text('${h.toString().padLeft(2, '0')}:00'), findsOneWidget);
      }

      // Redução do intervalo para 2 dias mantém controladores e recalcula a grade sem erros
      harnessKey.currentState!.updateRange(
        startDate: DateTime(2026, 12, 28),
        endDate: DateTime(2026, 12, 29),
        tasks: [
          _makeTask(
            id: 'sem-29',
            tarefa: 'Revisão 29/12',
            inicio: DateTime(2026, 12, 29, 8, 0),
            fim: DateTime(2026, 12, 29, 10, 0),
          ),
        ],
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('21/12 • Seg'), findsNothing);
      expect(find.text('28/12 • Seg'), findsOneWidget);
      expect(find.text('29/12 • Ter'), findsOneWidget);
      expect(find.text('Manutenção Semana 21/12'), findsNothing);
      expect(find.text('Revisão 29/12'), findsOneWidget);
      expect(
        identical(
          tester.widget<SingleChildScrollView>(horizontalFinder).controller,
          hControllerBefore,
        ),
        isTrue,
      );
      expect(
        identical(
          tester.widget<SingleChildScrollView>(verticalFinder).controller,
          vControllerBefore,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'Claro: virada do dia usa 24h na meia-noite (antes, no momento e depois da virada) e preserva precedência',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tasks = [
        _makeTask(
          id: 'virada-22-02',
          tarefa: 'Inspeção Noturna 22h-02h',
          inicio: DateTime(2026, 12, 14, 22, 0),
          fim: DateTime(2026, 12, 15, 2, 0),
        ),
        _makeTask(
          id: 'exec-virada',
          tarefa: 'Executor Virada 21h-01h',
          inicio: DateTime(2026, 12, 14, 12, 0),
          fim: DateTime(2026, 12, 14, 14, 0),
          ganttSegments: [
            GanttSegment(
              dataInicio: DateTime(2026, 12, 14, 8, 0),
              dataFim: DateTime(2026, 12, 14, 10, 0),
              label: 'Ignorado',
              tipo: 'BEA',
            ),
          ],
          executorPeriods: [
            ExecutorPeriod(
              executorId: 'ex-noturno',
              executorNome: 'Maria',
              periods: [
                GanttSegment(
                  dataInicio: DateTime(2026, 12, 14, 21, 0),
                  dataFim: DateTime(2026, 12, 15, 1, 0),
                  label: 'Exec Noturno',
                  tipo: 'BEA',
                ),
              ],
            ),
          ],
        ),
        _makeTask(
          id: 'fim-meia-noite',
          tarefa: 'Encerramento Meia-Noite',
          inicio: DateTime(2026, 12, 15, 22, 0),
          fim: DateTime(2026, 12, 16, 0, 0),
        ),
        _makeTask(
          id: 'inicio-meia-noite',
          tarefa: 'Início Meia-Noite',
          inicio: DateTime(2026, 12, 16, 0, 0),
          fim: DateTime(2026, 12, 16, 2, 0),
        ),
        _makeTask(
          id: 'seg-virada',
          tarefa: 'Segmento Virada 22h-01h',
          inicio: DateTime(2026, 12, 16, 10, 0),
          fim: DateTime(2026, 12, 16, 12, 0),
          ganttSegments: [
            GanttSegment(
              dataInicio: DateTime(2026, 12, 16, 22, 0),
              dataFim: DateTime(2026, 12, 17, 1, 0),
              label: 'Seg Noturno',
              tipo: 'BEA',
            ),
          ],
        ),
        _makeTask(
          id: 'curta-meia-noite',
          tarefa: 'Checklist 15m Meia-Noite',
          inicio: DateTime(2026, 12, 16, 23, 45),
          fim: DateTime(2026, 12, 17, 0, 0),
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          HourlyCalendarView(
            tasks: tasks,
            startDate: DateTime(2026, 12, 14),
            endDate: DateTime(2026, 12, 17),
          ),
          theme: AppTheme.light,
        ),
      );

      expect(tester.takeException(), isNull);

      for (var h = 0; h < 24; h++) {
        expect(find.text('${h.toString().padLeft(2, '0')}:00'), findsOneWidget);
      }

      Rect headerRect(String label) => tester.getRect(
            find
                .ancestor(
                  of: find.text(label),
                  matching: find.byType(Container),
                )
                .first,
          );

      final header14 = headerRect('14/12 • Seg');
      final header15 = headerRect('15/12 • Ter');
      final header16 = headerRect('16/12 • Qua');
      final header17 = headerRect('17/12 • Qui');

      // 1. Atividade das 22h às 02h ocupa 2h (88px) em 14/12 e 2h (88px) em 15/12
      final overnightTexts = find.text('Inspeção Noturna 22h-02h');
      expect(overnightTexts, findsNWidgets(2));
      final night14Finder = find
          .ancestor(of: overnightTexts.at(0), matching: find.byType(Positioned))
          .first;
      final night15Finder = find
          .ancestor(of: overnightTexts.at(1), matching: find.byType(Positioned))
          .first;
      final night14Pos = tester.widget<Positioned>(night14Finder);
      final night15Pos = tester.widget<Positioned>(night15Finder);
      final night14Rect = tester.getRect(night14Finder);
      final night15Rect = tester.getRect(night15Finder);

      expect(night14Pos.top, 22 * 44.0);
      expect(night14Pos.height, 88.0);
      expect(night14Rect.height, 88.0);
      expect(night14Rect.left, greaterThanOrEqualTo(header14.left));
      expect(night14Rect.right, lessThanOrEqualTo(header14.right));

      expect(night15Pos.top, 0.0);
      expect(night15Pos.height, 88.0);
      expect(night15Rect.height, 88.0);
      expect(night15Rect.left, greaterThanOrEqualTo(header15.left));
      expect(night15Rect.right, lessThanOrEqualTo(header15.right));

      // 2. Precedência de executorPeriods na virada (21h-01h) + separação de faixas com 22h-02h
      expect(find.text('08:00 - 10:00'), findsNothing);
      expect(find.text('12:00 - 14:00'), findsNothing);
      final execTexts = find.text('Executor Virada 21h-01h');
      expect(execTexts, findsNWidgets(2));
      final exec14Finder = find
          .ancestor(of: execTexts.at(0), matching: find.byType(Positioned))
          .first;
      final exec15Finder = find
          .ancestor(of: execTexts.at(1), matching: find.byType(Positioned))
          .first;
      final exec14Pos = tester.widget<Positioned>(exec14Finder);
      final exec15Pos = tester.widget<Positioned>(exec15Finder);
      final exec14Rect = tester.getRect(exec14Finder);
      final exec15Rect = tester.getRect(exec15Finder);

      expect(exec14Pos.top, 21 * 44.0);
      expect(exec14Pos.height, 3 * 44.0);
      expect(night14Rect.right, lessThan(exec14Rect.left));

      expect(exec15Pos.top, 0.0);
      expect(exec15Pos.height, 44.0);
      expect(night15Rect.right, lessThan(exec15Rect.left));

      // 3. Atividade encerrada exatamente à meia-noite (22h-00h): 88px em 15/12 e ausente em 16/12
      final midnightEndText = find.text('Encerramento Meia-Noite');
      expect(midnightEndText, findsOneWidget);
      final midnightEndFinder = find
          .ancestor(of: midnightEndText, matching: find.byType(Positioned))
          .first;
      final midnightEndPos = tester.widget<Positioned>(midnightEndFinder);
      final midnightEndRect = tester.getRect(midnightEndFinder);
      expect(midnightEndPos.top, 22 * 44.0);
      expect(midnightEndPos.height, 88.0);
      expect(midnightEndPos.width, 208.0);
      expect(midnightEndRect.left, greaterThanOrEqualTo(header15.left));
      expect(midnightEndRect.right, lessThanOrEqualTo(header15.right));

      // 4. Atividade iniciada exatamente à meia-noite (00h-02h): apenas em 16/12
      final midnightStartText = find.text('Início Meia-Noite');
      expect(midnightStartText, findsOneWidget);
      final midnightStartFinder = find
          .ancestor(of: midnightStartText, matching: find.byType(Positioned))
          .first;
      final midnightStartPos = tester.widget<Positioned>(midnightStartFinder);
      final midnightStartRect = tester.getRect(midnightStartFinder);
      expect(midnightStartPos.top, 0.0);
      expect(midnightStartPos.height, 88.0);
      expect(midnightStartPos.width, 208.0);
      expect(midnightStartRect.left, greaterThanOrEqualTo(header16.left));
      expect(midnightStartRect.right, lessThanOrEqualTo(header16.right));

      // 5. Precedência de ganttSegments na virada (22h-01h) ignorando intervalo da tarefa (10h-12h)
      expect(find.text('10:00 - 12:00'), findsNothing);
      final segTexts = find.text('Segmento Virada 22h-01h');
      expect(segTexts, findsNWidgets(2));
      final seg16Finder = find
          .ancestor(of: segTexts.at(0), matching: find.byType(Positioned))
          .first;
      final seg17Finder = find
          .ancestor(of: segTexts.at(1), matching: find.byType(Positioned))
          .first;
      final seg16Pos = tester.widget<Positioned>(seg16Finder);
      final seg17Pos = tester.widget<Positioned>(seg17Finder);
      final seg16Rect = tester.getRect(seg16Finder);
      final seg17Rect = tester.getRect(seg17Finder);

      expect(seg16Pos.top, 22 * 44.0);
      expect(seg16Pos.height, 88.0);
      expect(seg16Rect.left, greaterThanOrEqualTo(header16.left));
      expect(seg16Rect.right, lessThanOrEqualTo(header16.right));

      expect(seg17Pos.top, 0.0);
      expect(seg17Pos.height, 44.0);
      expect(seg17Pos.width, 208.0);
      expect(seg17Rect.left, greaterThanOrEqualTo(header17.left));
      expect(seg17Rect.right, lessThanOrEqualTo(header17.right));

      // 6. Atividade curta de 15 min encerrada na meia-noite (23:45-00:00): marca compacta e tooltip apenas em 16/12
      expect(find.text('Checklist 15m Meia-Noite'), findsNothing);
      final shortMidnightFinder = find.bySemanticsLabel(
        'Checklist 15m Meia-Noite, 23:45 - 00:00',
      );
      expect(shortMidnightFinder, findsOneWidget);
      final shortMidnightPosFinder = find
          .ancestor(of: shortMidnightFinder, matching: find.byType(Positioned))
          .first;
      final shortMidnightPos = tester.widget<Positioned>(shortMidnightPosFinder);
      final shortMidnightRect = tester.getRect(shortMidnightPosFinder);
      expect(shortMidnightPos.top, 23.75 * 44.0);
      expect(shortMidnightPos.height, 11.0);
      expect(shortMidnightRect.left, greaterThanOrEqualTo(header16.left));
      expect(shortMidnightRect.right, lessThanOrEqualTo(header16.right));
      expect(seg16Rect.right, lessThan(shortMidnightRect.left));

      await tester.tap(shortMidnightFinder);
      await tester.pump();
      expect(
        find.text('Checklist 15m Meia-Noite\n23:45 - 00:00'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    },
  );
}
