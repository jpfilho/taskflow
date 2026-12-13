import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/warnings/warnings.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/widgets/task_table.dart';

double _contrastRatio(Color foreground, Color background) {
  final effectiveBg = background.a < 1.0
      ? Color.alphaBlend(background, Colors.white)
      : background;
  final effectiveFg = foreground.a < 1.0
      ? Color.alphaBlend(foreground, effectiveBg)
      : foreground;
  final l1 = effectiveFg.computeLuminance();
  final l2 = effectiveBg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _buildHarness({
  required ThemeData theme,
  required Widget child,
  double width = 640,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 600),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

Container _findRowSurfaceContainer(WidgetTester tester, Finder rowFinder) {
  final inkWellFinder = find
      .descendant(of: rowFinder, matching: find.byType(InkWell))
      .first;
  return tester.widget<Container>(
    find
        .descendant(of: inkWellFinder, matching: find.byType(Container))
        .first,
  );
}

void main() {
  final themes = <String, ThemeData>{
    'Claro': TaskFlowTheme.light(),
    'Escuro': TaskFlowTheme.dark(),
    'AXIA': TaskFlowTheme.axia(),
  };

  final representativeStatuses = <({String code, Color color, String label})>[
    (
      code: 'PROG',
      color: TaskTableRowSurface.fallbackStatusColor('PROG'),
      label: 'PROG neutro',
    ),
    (
      code: 'CONC',
      color: TaskTableRowSurface.fallbackStatusColor('CONC'),
      label: 'CONC padrão',
    ),
    (
      code: 'ANDA',
      color: TaskTableRowSurface.fallbackStatusColor('ANDA'),
      label: 'ANDA padrão',
    ),
    (
      code: 'CUST_ROXO',
      color: const Color(0xFF7C3AED),
      label: 'Customizado Roxo',
    ),
    (
      code: 'CUST_AMARELO',
      color: const Color(0xFFEAB308),
      label: 'Customizado Amarelo',
    ),
    (
      code: 'CUST_VERMELHO',
      color: const Color(0xFFDC2626),
      label: 'Customizado Vermelho',
    ),
  ];

  group('TaskTableRowSurface - fundo opaco, diferenciação e contraste nos 3 temas', () {
    for (final themeEntry in themes.entries) {
      testWidgets(
        'mantém fundo opaco, diferenciação de status e contraste WCAG AA (>= 4.5:1 textos, >= 3:1 indicadores) no tema ${themeEntry.key}',
        (tester) async {
          final theme = themeEntry.value;
          final isDark = theme.brightness == Brightness.dark;
          final colors = theme.extension<TaskFlowThemeExtension>()!.colors;

          final resolvedBackgrounds = <String, Color>{};

          for (final statusCase in representativeStatuses) {
            final rowKey = ValueKey('row_${statusCase.code}');
            await tester.pumpWidget(
              _buildHarness(
                theme: theme,
                child: TaskTableRowSurface(
                  key: rowKey,
                  status: statusCase.code,
                  statusColor: statusCase.color,
                  kind: TaskTableRowKind.executor,
                  onTap: () {},
                  child: Row(
                    children: [
                      TaskTableHierarchyTitle(
                        title: 'Equipe Alfa',
                        status: statusCase.code,
                        kind: TaskTableRowKind.executor,
                        isMobile: false,
                        width: 184,
                        periodText: '01/05 a 05/05 (5d)',
                      ),
                      TaskTableResourceCounterCell(
                        width: 50,
                        isMobile: false,
                        icon: Icons.local_shipping,
                        tone: TaskTableResourceTone.positive,
                        count: 3,
                        showCount: true,
                        onTap: () {},
                      ),
                      TaskTableResourceCounterCell(
                        width: 50,
                        isMobile: false,
                        icon: Icons.description,
                        tone: TaskTableResourceTone.danger,
                        count: 2,
                        showCount: true,
                        onTap: () {},
                      ),
                      TaskTableResourceCounterCell(
                        width: 50,
                        isMobile: false,
                        icon: Icons.assignment,
                        tone: TaskTableResourceTone.neutralActive,
                        count: 4,
                        showCount: true,
                        onTap: () {},
                      ),
                      TaskTableResourceCounterCell(
                        width: 50,
                        isMobile: false,
                        icon: Icons.chat,
                        tone: TaskTableResourceTone.info,
                        count: 7,
                        showCount: true,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
              ),
            );

            final surfaceContainer = _findRowSurfaceContainer(
              tester,
              find.byKey(rowKey),
            );
            final decoration = surfaceContainer.decoration! as BoxDecoration;
            final rowBg = decoration.color!;
            resolvedBackgrounds[statusCase.code] = rowBg;

            // Fundo sempre 100% opaco
            expect(
              rowBg.a,
              equals(1.0),
              reason:
                  'Fundo deve ser opaco em ${themeEntry.key} / ${statusCase.label}',
            );

            // No tema escuro, jamais pode renderizar fundo branco/claro fixo
            if (isDark) {
              expect(
                rowBg.computeLuminance(),
                lessThan(0.15),
                reason:
                    'Fundo deve permanecer escuro em Escuro / ${statusCase.label}',
              );
              if (statusCase.code == 'PROG') {
                expect(rowBg, equals(colors.surface));
              }
            }

            // Texto primário (título) >= 4.5:1
            final titleText = tester.widget<Text>(find.text('Equipe Alfa'));
            expect(
              _contrastRatio(titleText.style!.color!, rowBg),
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste título em ${themeEntry.key} / ${statusCase.label}',
            );

            // Texto secundário (período) >= 4.5:1
            final periodText = tester.widget<Text>(
              find.text('Período: 01/05 a 05/05 (5d)'),
            );
            expect(
              _contrastRatio(periodText.style!.color!, rowBg),
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste período em ${themeEntry.key} / ${statusCase.label}',
            );

            // Números dos contadores de recurso >= 4.5:1
            for (final counterLabel in ['3', '2', '4', '7']) {
              final counterText = tester.widget<Text>(find.text(counterLabel));
              expect(
                _contrastRatio(counterText.style!.color!, rowBg),
                greaterThanOrEqualTo(4.5),
                reason:
                    'Contraste contador "$counterLabel" em ${themeEntry.key} / ${statusCase.label}',
              );
            }

            // Indicadores acionáveis selecionados >= 3.0:1
            for (final iconData in [
              Icons.local_shipping,
              Icons.description,
              Icons.assignment,
              Icons.chat,
            ]) {
              final iconWidget = tester.widget<Icon>(find.byIcon(iconData));
              expect(
                _contrastRatio(iconWidget.color!, rowBg),
                greaterThanOrEqualTo(3.0),
                reason:
                    'Contraste ícone $iconData em ${themeEntry.key} / ${statusCase.label}',
              );
            }

            // Borda de foco TFDS sobre a superfície >= 3.0:1
            expect(
              _contrastRatio(colors.borderFocus, rowBg),
              greaterThanOrEqualTo(3.0),
              reason:
                  'Contraste borda de foco em ${themeEntry.key} / ${statusCase.label}',
            );
          }

          // Diferenciação: status coloridos diferem do caso neutro PROG
          final progBg = resolvedBackgrounds['PROG']!;
          for (final code in ['CONC', 'ANDA', 'CUST_ROXO', 'CUST_AMARELO', 'CUST_VERMELHO']) {
            expect(
              resolvedBackgrounds[code],
              isNot(equals(progBg)),
              reason:
                  'Status $code deve diferenciar-se de PROG no tema ${themeEntry.key}',
            );
          }
        },
      );
    }
  });

  group('TaskTableHierarchyTitle - diferenciação de linhas hierárquicas e contraste', () {
    for (final themeEntry in themes.entries) {
      testWidgets(
        'diferencia main, subtask, executor e frota com tooltips, bordas laterais e contraste adequado no tema ${themeEntry.key}',
        (tester) async {
          final theme = themeEntry.value;
          final colors = theme.extension<TaskFlowThemeExtension>()!.colors;

          const mainKey = ValueKey('kind_main');
          const subKey = ValueKey('kind_subtask');
          const execKey = ValueKey('kind_executor');
          const frotaKey = ValueKey('kind_frota');

          await tester.pumpWidget(
            _buildHarness(
              theme: theme,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TaskTableRowSurface(
                    key: mainKey,
                    status: 'PROG',
                    statusColor: TaskTableRowSurface.fallbackStatusColor('PROG'),
                    kind: TaskTableRowKind.main,
                    child: const TaskTableHierarchyTitle(
                      title: 'Manutenção Linha 230kV',
                      status: 'PROG',
                      kind: TaskTableRowKind.main,
                      isMobile: false,
                      width: 240,
                    ),
                  ),
                  TaskTableRowSurface(
                    key: subKey,
                    status: 'ANDA',
                    statusColor: TaskTableRowSurface.fallbackStatusColor('ANDA'),
                    kind: TaskTableRowKind.subtask,
                    child: const TaskTableHierarchyTitle(
                      title: 'Inspeção de isoladores',
                      status: 'ANDA',
                      kind: TaskTableRowKind.subtask,
                      isMobile: false,
                      width: 240,
                    ),
                  ),
                  TaskTableRowSurface(
                    key: execKey,
                    status: 'ANDA',
                    statusColor: TaskTableRowSurface.fallbackStatusColor('ANDA'),
                    kind: TaskTableRowKind.executor,
                    child: const TaskTableHierarchyTitle(
                      title: 'João Silva',
                      status: 'ANDA',
                      kind: TaskTableRowKind.executor,
                      isMobile: false,
                      width: 240,
                      periodText: '10/06 a 12/06 (3d)',
                    ),
                  ),
                  TaskTableRowSurface(
                    key: frotaKey,
                    status: 'CONC',
                    statusColor: TaskTableRowSurface.fallbackStatusColor('CONC'),
                    kind: TaskTableRowKind.frota,
                    child: const TaskTableHierarchyTitle(
                      title: 'Caminhão Munck 04',
                      status: 'CONC',
                      kind: TaskTableRowKind.frota,
                      isMobile: false,
                      width: 240,
                      periodText: '10/06 a 11/06 (2d)',
                    ),
                  ),
                ],
              ),
            ),
          );

          // Verifica borda lateral de 4 px diferenciada por hierarquia
          final mainDec =
              _findRowSurfaceContainer(tester, find.byKey(mainKey)).decoration!
                  as BoxDecoration;
          final subDec =
              _findRowSurfaceContainer(tester, find.byKey(subKey)).decoration!
                  as BoxDecoration;
          final execDec =
              _findRowSurfaceContainer(tester, find.byKey(execKey)).decoration!
                  as BoxDecoration;
          final frotaDec =
              _findRowSurfaceContainer(tester, find.byKey(frotaKey)).decoration!
                  as BoxDecoration;

          expect((mainDec.border! as Border).left, equals(BorderSide.none));
          expect((subDec.border! as Border).left.width, equals(4.0));
          expect((subDec.border! as Border).left.color, equals(colors.info));
          expect((execDec.border! as Border).left.width, equals(4.0));
          expect((execDec.border! as Border).left.color, equals(colors.warning));
          expect((frotaDec.border! as Border).left.width, equals(4.0));
          expect(
            (frotaDec.border! as Border).left.color,
            equals(colors.success),
          );

          // Preservação de tooltips e textos de período
          expect(find.byTooltip('Subtarefa'), findsOneWidget);
          expect(find.byTooltip('Período por executor'), findsOneWidget);
          expect(find.byTooltip('Período por frota'), findsOneWidget);
          expect(find.text('Período: 10/06 a 12/06 (3d)'), findsOneWidget);
          expect(find.text('Período: 10/06 a 11/06 (2d)'), findsOneWidget);

          // Contraste de textos e ícones dentro dos badges hierárquicos
          final mainTitle = tester.widget<Text>(
            find.text('Manutenção Linha 230kV'),
          );
          final subTitle = tester.widget<Text>(
            find.text('Inspeção de isoladores'),
          );
          final execTitle = tester.widget<Text>(find.text('João Silva'));
          final execPeriod = tester.widget<Text>(
            find.text('Período: 10/06 a 12/06 (3d)'),
          );
          final frotaTitle = tester.widget<Text>(
            find.text('Caminhão Munck 04'),
          );
          final frotaPeriod = tester.widget<Text>(
            find.text('Período: 10/06 a 11/06 (2d)'),
          );

          expect(
            _contrastRatio(mainTitle.style!.color!, mainDec.color!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(subTitle.style!.color!, subDec.color!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(execTitle.style!.color!, execDec.color!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(execPeriod.style!.color!, execDec.color!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(frotaTitle.style!.color!, frotaDec.color!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(frotaPeriod.style!.color!, frotaDec.color!),
            greaterThanOrEqualTo(4.5),
          );

          for (final badgeIcon in [
            Icons.subdirectory_arrow_right,
            Icons.person,
            Icons.directions_car,
          ]) {
            final iconFinder = find.byIcon(badgeIcon);
            final iconWidget = tester.widget<Icon>(iconFinder);
            final badgeContainer = tester.widget<Container>(
              find
                  .ancestor(of: iconFinder, matching: find.byType(Container))
                  .first,
            );
            final badgeBg = (badgeContainer.decoration! as BoxDecoration).color!;
            expect(
              _contrastRatio(iconWidget.color!, badgeBg),
              greaterThanOrEqualTo(3.0),
              reason:
                  'Contraste do badge $badgeIcon no tema ${themeEntry.key}',
            );
          }
        },
      );
    }
  });

  group('TaskTableRowSurface - alturas, divisória de grupo, largura estreita 1.25x e callbacks', () {
    testWidgets(
      'preserva 50 px por linha, divisória de grupo de 1 px e não estoura em largura estreita com TextScaler 1.25',
      (tester) async {
        const groupedRowKey = ValueKey('grouped_row');
        const normalRowKey = ValueKey('normal_row');

        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.dark(),
            width: 320,
            textScale: 1.25,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TaskTableRowSurface(
                  key: normalRowKey,
                  status: 'PROG',
                  statusColor: TaskTableRowSurface.fallbackStatusColor('PROG'),
                  kind: TaskTableRowKind.main,
                  showGroupDivider: false,
                  child: Row(
                    children: [
                      TaskTableHierarchyTitle(
                        title: 'Inspeção de transformador principal setor norte',
                        status: 'PROG',
                        kind: TaskTableRowKind.main,
                        isMobile: true,
                        width: TaskTableColumn.tarefa.width(true),
                      ),
                      TaskTableResourceCounterCell(
                        width: TaskTableColumn.frota.width(true),
                        isMobile: true,
                        icon: Icons.local_shipping,
                        tone: TaskTableResourceTone.positive,
                        count: 12,
                        showCount: true,
                        onTap: () {},
                      ),
                      TaskTableResourceCounterCell(
                        width: TaskTableColumn.at.width(true),
                        isMobile: true,
                        icon: Icons.assignment,
                        tone: TaskTableResourceTone.neutralActive,
                        count: 15,
                        showCount: true,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
                TaskTableRowSurface(
                  key: groupedRowKey,
                  status: 'ANDA',
                  statusColor: TaskTableRowSurface.fallbackStatusColor('ANDA'),
                  kind: TaskTableRowKind.executor,
                  showGroupDivider: true,
                  child: Row(
                    children: [
                      TaskTableHierarchyTitle(
                        title: 'Equipe Manutenção Pesada',
                        status: 'ANDA',
                        kind: TaskTableRowKind.executor,
                        isMobile: true,
                        width: TaskTableColumn.tarefa.width(true),
                        periodText: '02/07 a 09/07 (8d)',
                      ),
                      TaskTableResourceCounterCell(
                        width: TaskTableColumn.chat.width(true),
                        isMobile: true,
                        icon: Icons.chat,
                        tone: TaskTableResourceTone.positive,
                        count: 8,
                        showCount: true,
                        onTap: () {},
                      ),
                      TaskTableResourceCounterCell(
                        width: TaskTableColumn.si.width(true),
                        isMobile: true,
                        icon: Icons.description,
                        tone: TaskTableResourceTone.danger,
                        count: 0,
                        showCount: false,
                        onTap: null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        // Linha sem divisória: exatamente 50 px
        expect(tester.getSize(find.byKey(normalRowKey)).height, equals(50.0));

        // Linha com divisória de agrupamento: 1 px divisória + 50 px linha = 51 px
        expect(tester.getSize(find.byKey(groupedRowKey)).height, equals(51.0));

        // A superfície interna da linha agrupada mantém exatamente 50 px
        final groupedInkWell = find
            .descendant(
              of: find.byKey(groupedRowKey),
              matching: find.byType(InkWell),
            )
            .first;
        expect(tester.getSize(groupedInkWell).height, equals(50.0));

        // Divisória usa token TFDS borderStrong (não preto fixo no tema escuro)
        final dividerContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byKey(groupedRowKey),
                matching: find.byType(Container),
              )
              .first,
        );
        final darkColors = TaskFlowTheme.dark()
            .extension<TaskFlowThemeExtension>()!
            .colors;
        expect(dividerContainer.color, equals(darkColors.borderStrong));
      },
    );

    testWidgets(
      'aciona callback de seleção por clique e teclado (Tab/Enter), exibe foco/hover e preserva callback da célula de recurso',
      (tester) async {
        var rowSelectedCount = 0;
        var resourceTappedCount = 0;
        final rowFocusNode = FocusNode();
        addTearDown(rowFocusNode.dispose);

        const rowKey = ValueKey('interactive_row');
        const cellKey = ValueKey('interactive_cell');

        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.dark(),
            child: TaskTableRowSurface(
              key: rowKey,
              status: 'PROG',
              statusColor: TaskTableRowSurface.fallbackStatusColor('PROG'),
              focusNode: rowFocusNode,
              onTap: () => rowSelectedCount++,
              child: Row(
                children: [
                  const TaskTableHierarchyTitle(
                    title: 'Troca de disjuntor',
                    status: 'PROG',
                    kind: TaskTableRowKind.main,
                    isMobile: false,
                    width: 220,
                  ),
                  TaskTableResourceCounterCell(
                    key: cellKey,
                    width: 50,
                    isMobile: false,
                    icon: Icons.chat,
                    tone: TaskTableResourceTone.positive,
                    count: 2,
                    showCount: true,
                    onTap: () => resourceTappedCount++,
                  ),
                ],
              ),
            ),
          ),
        );

        final darkColors = TaskFlowTheme.dark()
            .extension<TaskFlowThemeExtension>()!
            .colors;
        final baseBg =
            (_findRowSurfaceContainer(tester, find.byKey(rowKey)).decoration!
                    as BoxDecoration)
                .color!;

        // Clique na área do título seleciona a linha
        await tester.tap(find.text('Troca de disjuntor'));
        await tester.pump();
        expect(rowSelectedCount, equals(1));
        expect(resourceTappedCount, equals(0));

        // Clique na célula de recurso aciona o callback da própria célula
        await tester.tap(find.byKey(cellKey));
        await tester.pump();
        expect(resourceTappedCount, equals(1));
        expect(rowSelectedCount, equals(1));

        // Hover altera superfície com alphaBlend(colors.hover, baseBg)
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);

        await gesture.moveTo(tester.getCenter(find.text('Troca de disjuntor')));
        await tester.pump();

        final hoveredBg =
            (_findRowSurfaceContainer(tester, find.byKey(rowKey)).decoration!
                    as BoxDecoration)
                .color!;
        expect(hoveredBg, equals(Color.alphaBlend(darkColors.hover, baseBg)));

        await gesture.moveTo(const Offset(5, 400));
        await tester.pump();

        // Tab foca a linha com indicador visível em foregroundDecoration e Enter aciona onTap
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(rowFocusNode.hasFocus, isTrue);

        final focusedContainer = _findRowSurfaceContainer(
          tester,
          find.byKey(rowKey),
        );
        final focusDecoration =
            focusedContainer.foregroundDecoration! as BoxDecoration;
        expect(
          (focusDecoration.border! as Border).top.color,
          equals(darkColors.borderFocus),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(rowSelectedCount, equals(2));
      },
    );
  });

  group('WarningsBadge - opt-in TFDS nas superfícies de linha e fallback legado', () {
    List<TaskWarning> buildSyntheticWarnings(String maxSeverity) {
      return [
        TaskWarning(
          taskId: 'task-synth-1',
          warningCode: 'W1',
          severity: maxSeverity,
          message: 'Alerta sintético $maxSeverity',
          fixHint: 'Revisar atividade',
        ),
        const TaskWarning(
          taskId: 'task-synth-1',
          warningCode: 'W2',
          severity: 'LOW',
          message: 'Alerta secundário sintético',
          fixHint: 'Conferir datas',
        ),
      ];
    }

    testWidgets(
      'mantém contagem >= 4.5:1 e ícone ativo >= 3:1 para HIGH/MEDIUM/LOW nos 3 temas sobre PROG neutro e CONC opaco',
      (tester) async {
        final surfaceCases = <({String code, Color color})>[
          (
            code: 'PROG',
            color: TaskTableRowSurface.fallbackStatusColor('PROG'),
          ),
          (
            code: 'CONC',
            color: TaskTableRowSurface.fallbackStatusColor('CONC'),
          ),
        ];

        for (final themeEntry in themes.entries) {
          for (final surface in surfaceCases) {
            for (final severity in ['HIGH', 'MEDIUM', 'LOW']) {
              final rowKey = ValueKey(
                'warn_${themeEntry.key}_${surface.code}_$severity',
              );
              await tester.pumpWidget(
                _buildHarness(
                  theme: themeEntry.value,
                  child: Builder(
                    builder: (context) {
                      final rowBg = TaskTableRowSurface.resolveBackgroundColor(
                        context,
                        status: surface.code,
                        statusColor: surface.color,
                      );
                      return TaskTableRowSurface(
                        key: rowKey,
                        status: surface.code,
                        statusColor: surface.color,
                        child: Row(
                          children: [
                            WarningsBadge(
                              warnings: buildSyntheticWarnings(severity),
                              rowBackgroundColor: rowBg,
                              useThemeColors: true,
                              onTap: () {},
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              );

              final rowBg =
                  (_findRowSurfaceContainer(
                            tester,
                            find.byKey(rowKey),
                          ).decoration!
                          as BoxDecoration)
                      .color!;
              final countText = tester.widget<Text>(find.text('2'));
              final warnIcon = tester.widget<Icon>(
                find.byIcon(Icons.warning_amber_rounded),
              );

              expect(
                _contrastRatio(countText.style!.color!, rowBg),
                greaterThanOrEqualTo(4.5),
                reason:
                    'Contraste contagem WarningsBadge ($severity) em ${themeEntry.key} / ${surface.code}',
              );
              expect(
                _contrastRatio(warnIcon.color!, rowBg),
                greaterThanOrEqualTo(3.0),
                reason:
                    'Contraste ícone WarningsBadge ($severity) em ${themeEntry.key} / ${surface.code}',
              );
            }
          }
        }
      },
    );

    testWidgets(
      'aciona toque no WarningsBadge com contagem correta e preserva cores legadas quando useThemeColors é false',
      (tester) async {
        var taps = 0;
        final warnings = buildSyntheticWarnings('HIGH');

        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.dark(),
            child: Builder(
              builder: (context) {
                final rowBg = TaskTableRowSurface.resolveBackgroundColor(
                  context,
                  status: 'PROG',
                  statusColor: TaskTableRowSurface.fallbackStatusColor('PROG'),
                );
                return TaskTableRowSurface(
                  status: 'PROG',
                  statusColor: TaskTableRowSurface.fallbackStatusColor('PROG'),
                  child: Row(
                    children: [
                      WarningsBadge(
                        warnings: warnings,
                        rowBackgroundColor: rowBg,
                        useThemeColors: true,
                        onTap: () => taps++,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        expect(find.text('2'), findsOneWidget);
        await tester.tap(find.byType(WarningsBadge));
        await tester.pump();
        expect(taps, equals(1));

        // Padrão sem opt-in (useThemeColors: false) preserva cores legadas
        const legacySurface = Color(0xFFE8F5E9);
        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.light(),
            child: SizedBox(
              height: TaskTableRowSurface.rowHeight,
              child: WarningsBadge(
                warnings: warnings,
                rowBackgroundColor: legacySurface,
                onTap: () => taps++,
              ),
            ),
          ),
        );

        final legacyIcon = tester.widget<Icon>(
          find.byIcon(Icons.warning_amber_rounded),
        );
        final legacyCount = tester.widget<Text>(find.text('2'));
        final legacyContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(WarningsBadge),
                matching: find.byType(Container),
              )
              .first,
        );
        final legacyBorder =
            (legacyContainer.decoration! as BoxDecoration).border! as Border;

        expect(
          legacyIcon.color,
          equals(WarningSeverityTheme.colorForSeverity('HIGH')),
        );
        expect(legacyCount.style!.color, equals(Colors.grey.shade800));
        expect(legacyBorder.right.color, equals(Colors.grey.shade300));

        await tester.tap(find.byType(WarningsBadge));
        await tester.pump();
        expect(taps, equals(2));
      },
    );
  });
}
