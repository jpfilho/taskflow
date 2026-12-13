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
  }
}
