import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_table.dart';

double _contrastRatio(Color foreground, Color background) {
  final effectiveFg = Color.alphaBlend(foreground, background);
  final l1 = effectiveFg.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

bool _hasDescendantPrimaryFocus(WidgetTester tester, Finder ancestorFinder) {
  final primaryContext = FocusManager.instance.primaryFocus?.context;
  if (primaryContext == null) return false;
  return find
      .descendant(
        of: ancestorFinder,
        matching: find.byElementPredicate((element) => element == primaryContext),
      )
      .evaluate()
      .isNotEmpty;
}

RenderParagraph _findParagraphFor(WidgetTester tester, Finder textFinder) {
  return tester.renderObject<RenderParagraph>(
    find
        .descendant(
          of: textFinder,
          matching: find.byType(RichText),
          matchRoot: true,
        )
        .first,
  );
}

Task _buildFakeTask({
  required String tarefa,
  required String frota,
  List<String> frotaIds = const ['frota-ficticia-01'],
}) {
  return Task(
    id: 'task-frota-ficticia-01',
    status: 'PROG',
    regional: 'REG-EXEMPLO',
    divisao: 'DIV-OPERACAO',
    locais: const ['SE EXEMPLO NORTE'],
    tipo: 'MAN-PREV',
    tarefa: tarefa,
    frota: frota,
    frotaIds: frotaIds,
    coordenador: 'Coordenação Exemplo',
    dataInicio: DateTime(2026, 11, 10),
    dataFim: DateTime(2026, 11, 12),
  );
}

const String _longTaskName =
    'Inspeção preventiva completa de subestação fictícia com ensaio termográfico de transformadores, relés de proteção e barramentos de alta tensão em área operacional estendida';

const String _longFrotaName =
    'Caminhão Munck Operacional Alfa-01 - AAA-0A01 (Fabricante Exemplo Linha Pesada — Base Operacional Norte), '
    'Caminhonete 4x4 Apoio Técnico Beta-02 - BBB-1B02 (Fabricante Exemplo Utilitário — Base Operacional Sul), '
    'Van Oficina Móvel Gama-03 - CCC-2C03 (Fabricante Exemplo Manutenção — Setor Central de Proteção), '
    'Caminhão Cesto Aéreo Isolado Delta-04 - DDD-3D04 (Fabricante Exemplo Linha Viva — Equipe Regional Leste), '
    'Veículo Leve Inspeção Épsilon-05 - EEE-4E05 (Fabricante Exemplo Supervisão — Coordenação Operacional), '
    'Trator Roçadeira Faixa de Servidão Zeta-06 - FFF-5F06 (Fabricante Exemplo Vegetação — Trecho Extenso 230kV)';

Future<void> _pumpFrotaEntry(
  WidgetTester tester, {
  required ThemeData theme,
  required Size viewportSize,
  required Task task,
  double textScale = 1.0,
  ValueNotifier<EdgeInsets>? viewInsetsNotifier,
  VoidCallback? onCellTapped,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        if (viewInsetsNotifier == null) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        }
        return ValueListenableBuilder<EdgeInsets>(
          valueListenable: viewInsetsNotifier,
          builder: (context, insets, innerChild) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: insets,
              ),
              child: innerChild!,
            );
          },
          child: child,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TaskTableResourceCounterCell(
              width: 56,
              isMobile: viewportSize.width < 600,
              icon: Icons.local_shipping,
              tone: TaskTableResourceTone.positive,
              count: task.frotaIds.isNotEmpty ? task.frotaIds.length : 1,
              showCount: true,
              onTap: () {
                onCellTapped?.call();
                TaskTableFrotaDialog.mostrar(
                  context,
                  frotaNome: task.frota,
                  task: task,
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openFrotaDialog(WidgetTester tester) async {
  await tester.tap(find.byType(TaskTableResourceCounterCell));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UI-ATIV-002.01 — TaskTableFrotaDialog no Tema Claro', () {
    testWidgets(
      'Desktop 1440x900: usa tokens TFDS com cabeçalho navy, contraste >= 4,5:1, tarefa completa sem truncamento, largura controlada e tooltip Fechar',
      (tester) async {
        final lightColors = TFSemanticColors.light();
        final task = _buildFakeTask(
          tarefa: _longTaskName,
          frota: 'Caminhão Munck Exemplo-01 - AAA-0A01 (Marca Fictícia)',
        );
        var tapCount = 0;

        await _pumpFrotaEntry(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(1440, 900),
          task: task,
          onCellTapped: () => tapCount++,
        );

        await _openFrotaDialog(tester);

        expect(tester.takeException(), isNull);
        expect(tapCount, equals(1));
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);

        // Textos operacionais preservados
        expect(find.text('Frota Vinculada'), findsOneWidget);
        expect(find.text('Tarefa: ${task.tarefa}'), findsOneWidget);
        expect(find.text(task.frota), findsOneWidget);
        expect(find.text('Fechar'), findsOneWidget);
        expect(find.byTooltip('Fechar'), findsOneWidget);

        // Cabeçalho navy corporativo TFDS (sem gradiente laranja de baixo contraste)
        final headerContainer = tester.widget<Container>(
          find.byKey(TaskTableFrotaDialog.headerKey),
        );
        final headerDecoration = headerContainer.decoration as BoxDecoration;
        expect(headerDecoration.gradient, isNull);
        expect(headerDecoration.color, equals(TFPrimitiveColors.navy800));
        final headerBg = headerDecoration.color!;

        // Contraste >= 4,5:1 no cabeçalho (título e botão fechar)
        final titleText = tester.widget<Text>(find.text('Frota Vinculada'));
        expect(
          _contrastRatio(titleText.style!.color!, headerBg),
          greaterThanOrEqualTo(4.5),
        );

        final closeIconWidget = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(TaskTableFrotaDialog.closeIconButtonKey),
            matching: find.byIcon(Icons.close),
          ),
        );
        expect(
          _contrastRatio(closeIconWidget.color!, headerBg),
          greaterThanOrEqualTo(4.5),
        );

        // Tarefa completa na área rolável sem truncamento e com contraste >= 4,5:1
        final scrollViewFinder = find.byKey(TaskTableFrotaDialog.scrollViewKey);
        final taskTextFinder = find.byKey(TaskTableFrotaDialog.taskTextKey);
        final vehicleTextFinder = find.byKey(
          TaskTableFrotaDialog.vehicleTextKey,
        );
        expect(
          find.descendant(of: scrollViewFinder, matching: taskTextFinder),
          findsOneWidget,
        );
        expect(
          find.descendant(of: scrollViewFinder, matching: vehicleTextFinder),
          findsOneWidget,
        );
        expect(_findParagraphFor(tester, taskTextFinder).didExceedMaxLines, isFalse);
        expect(
          _findParagraphFor(tester, vehicleTextFinder).didExceedMaxLines,
          isFalse,
        );

        final taskContextCard = tester.widget<Container>(
          find.byKey(TaskTableFrotaDialog.taskContextKey),
        );
        final taskContextDecoration =
            taskContextCard.decoration as BoxDecoration;
        expect(
          taskContextDecoration.color,
          equals(lightColors.surfaceSecondary),
        );

        final taskText = tester.widget<Text>(taskTextFinder);
        expect(
          _contrastRatio(
            taskText.style!.color!,
            taskContextDecoration.color!,
          ),
          greaterThanOrEqualTo(4.5),
        );

        final taskIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(TaskTableFrotaDialog.taskContextKey),
            matching: find.byIcon(Icons.assignment_outlined),
          ),
        );
        expect(
          _contrastRatio(taskIcon.color!, taskContextDecoration.color!),
          greaterThanOrEqualTo(3.0),
        );

        // Contraste >= 4,5:1 no card do veículo e >= 3,0:1 no ícone
        final vehicleCard = tester.widget<Container>(
          find.byKey(TaskTableFrotaDialog.vehicleCardKey),
        );
        final vehicleCardDecoration = vehicleCard.decoration as BoxDecoration;
        expect(vehicleCardDecoration.color, equals(lightColors.background));

        final vehicleText = tester.widget<Text>(vehicleTextFinder);
        expect(
          _contrastRatio(
            vehicleText.style!.color!,
            vehicleCardDecoration.color!,
          ),
          greaterThanOrEqualTo(4.5),
        );

        final vehicleIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(TaskTableFrotaDialog.vehicleCardKey),
            matching: find.byIcon(Icons.local_shipping),
          ),
        );
        expect(
          _contrastRatio(vehicleIcon.color!, lightColors.infoBackground),
          greaterThanOrEqualTo(3.0),
        );

        // Contraste >= 4,5:1 na ação de fechar do rodapé
        final closeActionButton = tester.widget<ElevatedButton>(
          find.byKey(TaskTableFrotaDialog.closeActionButtonKey),
        );
        final footerBg = closeActionButton.style!.backgroundColor!.resolve({})!;
        final footerLabel = tester.widget<Text>(find.text('Fechar'));
        expect(
          _contrastRatio(footerLabel.style!.color!, footerBg),
          greaterThanOrEqualTo(4.5),
        );

        // Proporção desktop 1440x900: largura controlada (<= 560px) e ação alinhada à direita
        final headerRect = tester.getRect(
          find.byKey(TaskTableFrotaDialog.headerKey),
        );
        expect(headerRect.width, equals(560.0));

        final closeActionRect = tester.getRect(
          find.byKey(TaskTableFrotaDialog.closeActionButtonKey),
        );
        expect(closeActionRect.width, lessThan(headerRect.width));
        expect(closeActionRect.right, greaterThan(headerRect.center.dx));

        // Alvo acessível no botão de fechar do cabeçalho
        final closeIconSize = tester.getSize(
          find.byKey(TaskTableFrotaDialog.closeIconButtonKey),
        );
        expect(closeIconSize.width, greaterThanOrEqualTo(40.0));
        expect(closeIconSize.height, greaterThanOrEqualTo(40.0));

        // Fechar pelo botão do cabeçalho
        await tester.tap(find.byKey(TaskTableFrotaDialog.closeIconButtonKey));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);
      },
    );

    for (final scenario in const [
      (size: Size(360, 640), textScale: 2.0),
      (size: Size(360, 800), textScale: 1.6),
      (size: Size(390, 844), textScale: 1.6),
    ]) {
      testWidgets(
        'Mobile ${scenario.size.width.toInt()}x${scenario.size.height.toInt()} a ${(scenario.textScale * 100).toInt()}% com nomes longos: zero overflow, sem truncamento (didExceedMaxLines false) e rolagem alcançando tarefa e veículo',
        (tester) async {
          final task = _buildFakeTask(
            tarefa: _longTaskName,
            frota: _longFrotaName,
            frotaIds: const ['f-1', 'f-2', 'f-3', 'f-4', 'f-5', 'f-6'],
          );

          await _pumpFrotaEntry(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: scenario.size,
            textScale: scenario.textScale,
            task: task,
          );

          await _openFrotaDialog(tester);
          expect(tester.takeException(), isNull);

          // Largura adaptada ao viewport estreito (menor que os 560px do desktop)
          final headerRect = tester.getRect(
            find.byKey(TaskTableFrotaDialog.headerKey),
          );
          expect(
            headerRect.width,
            lessThanOrEqualTo(scenario.size.width - 24.0),
          );
          expect(headerRect.width, lessThan(560.0));

          // Textos e ação Fechar visíveis sem overflow
          expect(find.text('Frota Vinculada'), findsOneWidget);
          expect(find.text('Tarefa: $_longTaskName'), findsOneWidget);
          expect(find.text(_longFrotaName), findsOneWidget);
          expect(find.byTooltip('Fechar'), findsOneWidget);
          expect(find.text('Fechar'), findsOneWidget);

          // Botão Fechar do rodapé ocupa a largura útil no mobile
          final closeActionRect = tester.getRect(
            find.byKey(TaskTableFrotaDialog.closeActionButtonKey),
          );
          expect(
            closeActionRect.width,
            greaterThanOrEqualTo(headerRect.width - 32.0),
          );

          // Tarefa e veículo dentro da área rolável sem truncamento (didExceedMaxLines == false)
          final scrollViewFinder = find.byKey(
            TaskTableFrotaDialog.scrollViewKey,
          );
          final taskTextFinder = find.byKey(TaskTableFrotaDialog.taskTextKey);
          final vehicleTextFinder = find.byKey(
            TaskTableFrotaDialog.vehicleTextKey,
          );
          expect(
            find.descendant(of: scrollViewFinder, matching: taskTextFinder),
            findsOneWidget,
          );
          expect(
            find.descendant(of: scrollViewFinder, matching: vehicleTextFinder),
            findsOneWidget,
          );
          expect(
            _findParagraphFor(tester, taskTextFinder).didExceedMaxLines,
            isFalse,
          );
          expect(
            _findParagraphFor(tester, vehicleTextFinder).didExceedMaxLines,
            isFalse,
          );

          // Tarefa alcançável no início da área rolável
          final scrollRect = tester.getRect(scrollViewFinder);
          expect(tester.getRect(taskTextFinder).overlaps(scrollRect), isTrue);

          // Rolagem real do conteúdo até alcançar o veículo
          final scrollableFinder = find.descendant(
            of: scrollViewFinder,
            matching: find.byType(Scrollable),
          );
          expect(scrollableFinder, findsOneWidget);
          final scrollableState = tester.state<ScrollableState>(
            scrollableFinder,
          );
          expect(scrollableState.position.maxScrollExtent, greaterThan(0));
          expect(scrollableState.position.pixels, equals(0));

          await tester.ensureVisible(
            find.byKey(TaskTableFrotaDialog.vehicleCardKey),
          );
          await tester.pumpAndSettle();
          if (scrollableState.position.pixels == 0) {
            await tester.drag(scrollViewFinder, const Offset(0, -240));
            await tester.pumpAndSettle();
          }

          expect(tester.takeException(), isNull);
          expect(scrollableState.position.pixels, greaterThan(0));
          expect(
            tester.getRect(vehicleTextFinder).overlaps(scrollRect),
            isTrue,
          );

          // Volta para alcançar a tarefa novamente sem perder conteúdo
          await tester.ensureVisible(taskTextFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.getRect(taskTextFinder).overlaps(scrollRect), isTrue);

          // Fechar pelo botão do rodapé após rolar
          await tester.tap(
            find.byKey(TaskTableFrotaDialog.closeActionButtonKey),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);
        },
      );
    }

    testWidgets(
      'Mobile 390x844 a 160% com viewInsets de teclado e navegação por teclado (Tab, foco visível, Enter, Space e Escape)',
      (tester) async {
        final task = _buildFakeTask(
          tarefa: _longTaskName,
          frota: _longFrotaName,
          frotaIds: const ['f-1', 'f-2', 'f-3', 'f-4', 'f-5', 'f-6'],
        );
        final viewInsetsNotifier = ValueNotifier<EdgeInsets>(
          const EdgeInsets.only(bottom: 260),
        );
        addTearDown(viewInsetsNotifier.dispose);

        await _pumpFrotaEntry(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          viewInsetsNotifier: viewInsetsNotifier,
          task: task,
        );

        // 1. Abertura com teclado virtual ativo (viewInsets bottom = 260) sem overflow
        await _openFrotaDialog(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);

        final scrollableStateWithKeyboard = tester.state<ScrollableState>(
          find.descendant(
            of: find.byKey(TaskTableFrotaDialog.scrollViewKey),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          scrollableStateWithKeyboard.position.maxScrollExtent,
          greaterThan(0),
        );

        // Recolhe teclado na mesma rota sem remontar o diálogo
        viewInsetsNotifier.value = EdgeInsets.zero;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);

        // 2. Tab #1 foca o botão Fechar do cabeçalho (tooltip + borda de foco) e Enter fecha
        final closeIconFinder = find.byKey(
          TaskTableFrotaDialog.closeIconButtonKey,
        );
        final closeIconButton = tester.widget<IconButton>(closeIconFinder);
        expect(closeIconButton.tooltip, equals('Fechar'));
        final focusedIconBorder = closeIconButton.style?.side?.resolve({
          WidgetState.focused,
        });
        expect(focusedIconBorder, isNotNull);
        expect(focusedIconBorder!.width, greaterThanOrEqualTo(2.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(_hasDescendantPrimaryFocus(tester, closeIconFinder), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);

        // 3. Reabre, Tab #1 -> Tab #2 foca o botão Fechar do rodapé (borda de foco) e Space fecha
        await _openFrotaDialog(tester);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);

        final closeActionFinder = find.byKey(
          TaskTableFrotaDialog.closeActionButtonKey,
        );
        final closeActionButton = tester.widget<ElevatedButton>(
          closeActionFinder,
        );
        final focusedActionBorder = closeActionButton.style?.side?.resolve({
          WidgetState.focused,
        });
        expect(focusedActionBorder, isNotNull);
        expect(focusedActionBorder!.width, greaterThanOrEqualTo(2.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(_hasDescendantPrimaryFocus(tester, closeActionFinder), isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);

        // 4. Reabre e confirma fechamento via Escape
        await _openFrotaDialog(tester);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);
      },
    );
  });

  group('UI-ATIV-002.01 — Preservação dos temas Escuro e AXIA', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key}: preserva apresentação prévia e fluxo de fechamento sem aplicar evolução do Claro',
        (tester) async {
          final task = _buildFakeTask(
            tarefa: 'Inspeção de rotina na linha fictícia',
            frota: 'Utilitário Exemplo-02 - BBB-1B02',
          );

          await _pumpFrotaEntry(
            tester,
            theme: entry.value,
            viewportSize: const Size(1440, 900),
            task: task,
          );

          await _openFrotaDialog(tester);
          expect(tester.takeException(), isNull);

          // Cabeçalho legado preservado (gradiente laranja original)
          final headerContainer = tester.widget<Container>(
            find.byKey(TaskTableFrotaDialog.headerKey),
          );
          final headerDecoration = headerContainer.decoration as BoxDecoration;
          expect(headerDecoration.gradient, isA<LinearGradient>());
          final gradient = headerDecoration.gradient as LinearGradient;
          expect(
            gradient.colors,
            equals([Colors.orange[600]!, Colors.orange[400]!]),
          );

          // Card legado preservado e sem rodapé exclusivo do Claro
          final vehicleCard = tester.widget<Container>(
            find.byKey(TaskTableFrotaDialog.vehicleCardKey),
          );
          final vehicleCardDecoration = vehicleCard.decoration as BoxDecoration;
          expect(vehicleCardDecoration.color, equals(Colors.orange[50]));
          expect(
            find.byKey(TaskTableFrotaDialog.closeActionButtonKey),
            findsNothing,
          );

          // Textos operacionais preservados e fechamento íntegro
          expect(find.text('Frota Vinculada'), findsOneWidget);
          expect(find.text('Tarefa: ${task.tarefa}'), findsOneWidget);
          expect(find.text(task.frota), findsOneWidget);

          await tester.tap(find.byKey(TaskTableFrotaDialog.closeIconButtonKey));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);
        },
      );
    }
  });
}
