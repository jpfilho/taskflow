import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';

List<Task> _buildFakeTasks() {
  return [
    Task(
      id: 'task-1',
      status: 'PROG',
      regional: 'RSUL-MANUTENÇÃO',
      divisao: 'DMAN-AT',
      locais: const ['SE TSD - SUBESTAÇÃO TRÊS LAGOAS NORTE', 'SE CGR'],
      tipo: 'MAN-PREV',
      ordem: '40001001',
      tarefa:
          'Inspeção preventiva detalhada no transformador de potência 05T2 com medição de isolamento e ensaio de relé Buchholz',
      executores: const [
        'JOÃO PEDRO ALMEIDA',
        'DANIEL OLIVEIRA',
        'FERNANDO COSTA',
      ],
      coordenador: 'CARLOS',
      dataInicio: DateTime(2026, 10, 20),
      dataFim: DateTime(2026, 10, 22),
    ),
    Task(
      id: 'task-2',
      status: 'ANDA',
      regional: 'RSUL-OPERAÇÃO',
      divisao: 'DMAN-PROT',
      locais: const ['SE CGR - CAMPO GRANDE PRINCIPAL', 'SE TSD'],
      tipo: 'COR-EMERG',
      ordem: '40001002',
      tarefa:
          'Substituição completa de relé de proteção diferencial do alimentador principal 13,8kV com testes de disparo',
      executores: const ['WELLIGTON SANTOS', 'MARCOS SILVA PEREIRA'],
      coordenador: 'CARLOS',
      dataInicio: DateTime(2026, 10, 15),
      dataFim: DateTime(2026, 10, 18),
    ),
    Task(
      id: 'task-3',
      status: 'CONC',
      regional: 'RNOR',
      divisao: 'DOPE',
      locais: const ['SE JTI'],
      tipo: 'INS',
      ordem: '40001003',
      tarefa: 'Termografia geral do barramento de alta tensão 230kV',
      executores: const ['ANA PAULA MENDES'],
      coordenador: 'FERNANDA',
      dataInicio: DateTime(2026, 10, 10),
      dataFim: DateTime(2026, 10, 11),
    ),
    Task(
      id: 'task-4',
      status: 'CANC',
      regional: 'RSUL',
      divisao: 'DMAN',
      locais: const ['SE CGR'],
      tipo: 'MAN',
      ordem: '40001004',
      tarefa: 'Limpeza de isoladores da linha de transmissão 69kV',
      executores: const ['LUCAS FERREIRA'],
      coordenador: 'CARLOS',
      dataInicio: DateTime(2026, 10, 5),
      dataFim: DateTime(2026, 10, 6),
    ),
  ];
}

Future<void> _pumpLauncher(
  WidgetTester tester, {
  required ThemeData theme,
  required Size viewportSize,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  ValueNotifier<EdgeInsets>? viewInsetsNotifier,
  required List<Task> tasks,
  required ValueChanged<Task?> onResult,
  String title = 'Vincular Nota a Tarefa',
  String? notaSapNumero = '100045678',
  String? siSolicitacao,
  String? localPadrao,
  List<String>? locaisPadrao,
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
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: viewInsets,
            ),
            child: child!,
          );
        }
        return ValueListenableBuilder<EdgeInsets>(
          valueListenable: viewInsetsNotifier,
          builder: (context, currentInsets, _) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: currentInsets,
              ),
              child: child!,
            );
          },
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final selected = await showDialog<Task>(
                  context: context,
                  builder: (_) => TaskSelectionDialog(
                    tasks: tasks,
                    title: title,
                    notaSapNumero: notaSapNumero,
                    siSolicitacao: siSolicitacao,
                    localPadrao: localPadrao,
                    locaisPadrao: locaisPadrao,
                  ),
                );
                onResult(selected);
              },
              child: const Text('Abrir Seletor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSelector(WidgetTester tester) async {
  await tester.tap(find.text('Abrir Seletor'));
  await tester.pumpAndSettle();
}

Future<void> _tapWithDoubleTapTimeout(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group('UI-SHARED-006.01 — TaskSelectionDialog no Tema Claro', () {
    testWidgets(
      'Desktop 1440px normal: preserva colunas/densidade, contraste TFDS, filtra, seleciona pela rádio, atualiza contador e retorna objeto original',
      (tester) async {
        final tasks = _buildFakeTasks();
        final lightColors = TFSemanticColors.light();
        Task? resultado;

        await _pumpLauncher(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(1440, 900),
          tasks: tasks,
          onResult: (t) => resultado = t,
        );

        await _openSelector(tester);
        expect(tester.takeException(), isNull);

        // Tabela padrão no desktop com 10 colunas e densidade preservada
        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.columns.length, equals(10));
        expect(dataTable.headingRowHeight, equals(38));
        expect(dataTable.dataRowMinHeight, equals(34));
        expect(dataTable.dataRowMaxHeight, equals(44));
        expect(dataTable.columnSpacing, equals(14));

        for (final header in const [
          'STATUS',
          'LOCAL',
          'TAREFA',
          'REGIONAL',
          'DIVISÃO',
          'TIPO',
          'INÍCIO',
          'FIM',
          'EXECUTORES',
        ]) {
          expect(find.text(header), findsWidgets);
        }

        // Contraste TFDS nos badges de status no Tema Claro
        final andaText = tester.widget<Text>(find.text('ANDA').first);
        final andaBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('ANDA').first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (andaBox.decoration as BoxDecoration).color,
          equals(lightColors.warning),
        );
        expect(andaText.style?.color, equals(lightColors.warningForeground));

        final concBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('CONC').first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (concBox.decoration as BoxDecoration).color,
          equals(TFPrimitiveColors.green700),
        );

        final progBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('PROG').first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (progBox.decoration as BoxDecoration).color,
          equals(lightColors.info),
        );

        final cancBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('CANC').first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          (cancBox.decoration as BoxDecoration).color,
          equals(lightColors.danger),
        );

        // Estado inicial do contador e botão Vincular Selecionados desabilitado
        expect(
          find.text('0 tarefas selecionadas para vinculação'),
          findsOneWidget,
        );
        expect(find.text('EXIBINDO 4 DE 4 TAREFAS ENCONTRADAS'), findsOneWidget);

        final vincularFinder = find.widgetWithText(
          ElevatedButton,
          'Vincular Selecionados',
        );
        expect(tester.widget<ElevatedButton>(vincularFinder).onPressed, isNull);

        // Pesquisa textual e limpeza sincronizada do TextField
        await tester.enterText(find.byType(TextField), 'Termografia');
        await tester.pumpAndSettle();
        expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
        expect(find.text(tasks[2].tarefa), findsOneWidget);
        expect(find.text(tasks[0].tarefa), findsNothing);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );
        expect(find.text('EXIBINDO 4 DE 4 TAREFAS ENCONTRADAS'), findsOneWidget);

        // Filtro multiseleção STATUS (alvo no contêiner clicável InkWell)
        final statusFilterFinder = find
            .ancestor(
              of: find.descendant(
                of: find.byType(InputDecorator),
                matching: find.text('STATUS'),
              ),
              matching: find.byType(InkWell),
            )
            .first;
        expect(statusFilterFinder.hitTestable(), findsOneWidget);
        await tester.tap(statusFilterFinder);
        await tester.pumpAndSettle();
        expect(find.text('Selecionar STATUS'), findsOneWidget);
        await tester.tap(find.widgetWithText(CheckboxListTile, 'ANDA'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Aplicar'));
        await tester.pumpAndSettle();
        expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
        expect(find.text(tasks[1].tarefa), findsOneWidget);

        // Desmarcar filtro STATUS para validar seleção singular pela rádio
        await tester.tap(statusFilterFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(CheckboxListTile, 'ANDA'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Aplicar'));
        await tester.pumpAndSettle();
        expect(find.text('EXIBINDO 4 DE 4 TAREFAS ENCONTRADAS'), findsOneWidget);

        // Seleção singular pela Radio<Task>: seleciona 1ª e troca para 2ª tarefa
        final radios = find.byType(Radio<Task>);
        expect(radios, findsNWidgets(4));

        await tester.tap(radios.at(0));
        await tester.pumpAndSettle();
        expect(
          find.text('1 tarefa selecionada para vinculação'),
          findsOneWidget,
        );
        expect(
          tester.widget<Radio<Task>>(radios.at(0)).groupValue,
          same(tasks[0]),
        );
        expect(
          tester.widget<ElevatedButton>(vincularFinder).onPressed,
          isNotNull,
        );

        await tester.tap(radios.at(1));
        await tester.pumpAndSettle();
        expect(
          find.text('1 tarefa selecionada para vinculação'),
          findsOneWidget,
        );
        expect(
          tester.widget<Radio<Task>>(radios.at(1)).groupValue,
          same(tasks[1]),
        );

        // Clique real em Vincular Selecionados retorna instância original
        await tester.tap(vincularFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(resultado, isNotNull);
        expect(identical(resultado, tasks[1]), isTrue);
      },
    );

    for (final viewport in const [Size(360, 800), Size(390, 844)]) {
      testWidgets(
        'Largura ${viewport.width.toInt()}px com escala 1,6x e textos longos (Claro): zero overflow, pesquisa, alternância tabela/cards, seleção singular e retorno',
        (tester) async {
          final tasks = _buildFakeTasks();
          Task? resultado;

          await _pumpLauncher(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: viewport,
            textScale: 1.6,
            tasks: tasks,
            title: 'Vincular Nota a Tarefa',
            notaSapNumero: '100045678',
            onResult: (t) => resultado = t,
          );

          await _openSelector(tester);
          expect(tester.takeException(), isNull);

          // Modo cards padrão com textos longos em 360/390px + 1,6x sem overflow
          expect(find.byType(Card), findsWidgets);
          expect(
            find.text('0 tarefas selecionadas para vinculação'),
            findsOneWidget,
          );

          // Pesquisa por texto longo + estado vazio + Limpar filtros
          await tester.enterText(find.byType(TextField), 'Buchholz');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
          expect(find.text(tasks[0].tarefa), findsOneWidget);

          await tester.enterText(find.byType(TextField), 'termo-inexistente');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Nenhuma tarefa encontrada'), findsOneWidget);

          await tester.ensureVisible(find.text('Limpar filtros'));
          await tester.tap(find.text('Limpar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            isEmpty,
          );
          expect(find.text('EXIBINDO 4 DE 4 TAREFAS ENCONTRADAS'), findsOneWidget);

          // Alternar para tabela em 360/390px + 1,6x sem overflow e voltar para cards
          await tester.ensureVisible(find.byIcon(Icons.table_chart));
          await tester.tap(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(DataTable), findsOneWidget);

          await tester.ensureVisible(find.byIcon(Icons.view_module));
          await tester.tap(find.byIcon(Icons.view_module));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // No Tema Claro, toque simples no card seleciona (não fecha) e atualiza contador
          await tester.ensureVisible(find.text(tasks[0].tarefa));
          await tester.pumpAndSettle();
          await _tapWithDoubleTapTimeout(tester, find.text(tasks[0].tarefa));
          expect(tester.takeException(), isNull);
          expect(find.byType(TaskSelectionDialog), findsOneWidget);
          expect(
            find.text('1 tarefa selecionada para vinculação'),
            findsOneWidget,
          );

          await tester.scrollUntilVisible(
            find.text(tasks[1].tarefa),
            120,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.ensureVisible(find.text(tasks[1].tarefa));
          await tester.pumpAndSettle();

          await _tapWithDoubleTapTimeout(tester, find.text(tasks[1].tarefa));
          expect(tester.takeException(), isNull);
          expect(
            find.text('1 tarefa selecionada para vinculação'),
            findsOneWidget,
          );

          // Retorno do objeto original por Vincular Selecionados
          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Vincular Selecionados'),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(resultado, isNotNull);
          expect(identical(resultado, tasks[1]), isTrue);
        },
      );
    }

    for (final viewport in const [Size(360, 800), Size(360, 640)]) {
      testWidgets(
        'Largura ${viewport.width.toInt()}x${viewport.height.toInt()} com escala 1,6x e teclado virtual aberto (viewInsets) sem overflow, busca editável, filtros roláveis, retorno e cancelamento',
        (tester) async {
          final tasks = _buildFakeTasks();
          final viewInsetsNotifier = ValueNotifier<EdgeInsets>(
            const EdgeInsets.only(bottom: 280),
          );
          addTearDown(viewInsetsNotifier.dispose);
          Task? resultado = tasks.first;

          await _pumpLauncher(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: viewport,
            textScale: 1.6,
            viewInsetsNotifier: viewInsetsNotifier,
            tasks: tasks,
            onResult: (t) => resultado = t,
          );

          // 1. Abertura com teclado aberto sem overflow, busca em foco sem encolher fonte,
          // área de resultados visível, filtros roláveis e cancelamento retornando null
          await _openSelector(tester);
          expect(tester.takeException(), isNull);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );
          expect(
            tester.widget<TextField>(find.byType(TextField)).style?.fontSize,
            equals(14),
          );
          expect(
            tester.getSize(find.byType(ListView)).height,
            greaterThanOrEqualTo(80),
          );

          // Antes de qualquer rolagem programática, "Cancelar" deve estar inteiro e acionável na área visível
          final cancelFinder = find.widgetWithText(OutlinedButton, 'Cancelar');
          final vincularInitialFinder = find.widgetWithText(
            ElevatedButton,
            'Vincular Selecionados',
          );
          final counterInitialFinder = find.text(
            '0 tarefas selecionadas para vinculação',
          );
          expect(counterInitialFinder, findsOneWidget);
          expect(vincularInitialFinder, findsOneWidget);

          final footerViewportFinder = find
              .ancestor(
                of: cancelFinder,
                matching: find.byType(SingleChildScrollView),
              )
              .first;
          final dialogSurfaceFinder = find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(Material),
              )
              .first;
          final cancelRect = tester.getRect(cancelFinder);
          final footerViewportRect = tester.getRect(footerViewportFinder);
          final dialogSurfaceRect = tester.getRect(dialogSurfaceFinder);
          final visibleScreenRect = Rect.fromLTWH(
            0,
            0,
            viewport.width,
            viewport.height - 280,
          );

          expect(
            cancelRect.left,
            greaterThanOrEqualTo(footerViewportRect.left - 0.01),
          );
          expect(
            cancelRect.right,
            lessThanOrEqualTo(footerViewportRect.right + 0.01),
          );
          expect(
            cancelRect.top,
            greaterThanOrEqualTo(footerViewportRect.top - 0.01),
          );
          expect(
            cancelRect.bottom,
            lessThanOrEqualTo(footerViewportRect.bottom + 0.01),
          );
          expect(
            cancelRect.top,
            greaterThanOrEqualTo(dialogSurfaceRect.top - 0.01),
          );
          expect(
            cancelRect.bottom,
            lessThanOrEqualTo(dialogSurfaceRect.bottom + 0.01),
          );
          expect(
            cancelRect.bottom,
            lessThanOrEqualTo(visibleScreenRect.bottom + 0.01),
          );
          expect(cancelFinder.hitTestable(), findsOneWidget);

          if (viewport.height >= 800) {
            expect(
              tester.getRect(counterInitialFinder).top,
              lessThan(cancelRect.top),
            );
          }

          await tester.enterText(find.byType(TextField), 'Buchholz');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            equals('Buchholz'),
          );
          expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
          expect(find.text(tasks[0].tarefa), findsOneWidget);

          // Filtros/acessos podem rolar dentro da área superior mesmo com teclado aberto
          await tester.ensureVisible(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Clica diretamente em Cancelar sem rolagem programática do rodapé
          await tester.tap(cancelFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(resultado, isNull);

          // 2. Fluxo real na mesma rota: abrir sem teclado, abrir teclado (0 -> 280) preservando foco,
          // digitar e provar filtro/escopo, fechar teclado (280 -> 0 sem remontar) mantendo layout,
          // acionar rádio hitTestable respeitando timeout de duplo toque e Vincular Selecionados
          resultado = null;
          viewInsetsNotifier.value = EdgeInsets.zero;
          await tester.pumpAndSettle();

          await _openSelector(tester);
          expect(tester.takeException(), isNull);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );

          viewInsetsNotifier.value = const EdgeInsets.only(bottom: 280);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(TaskSelectionDialog), findsOneWidget);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );
          expect(
            tester.getSize(find.byType(ListView)).height,
            greaterThanOrEqualTo(80),
          );

          await tester.enterText(find.byType(TextField), 'Termografia');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            equals('Termografia'),
          );
          expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
          expect(find.text(tasks[2].tarefa), findsOneWidget);
          expect(find.text(tasks[0].tarefa), findsNothing);

          // Fecha o teclado na mesma rota sem remontar o diálogo e confirma layout e ordem habitual preservados
          viewInsetsNotifier.value = EdgeInsets.zero;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(TaskSelectionDialog), findsOneWidget);
          expect(find.text('EXIBINDO 1 DE 1 TAREFAS ENCONTRADAS'), findsOneWidget);
          expect(
            tester.getSize(find.byType(ListView)).height,
            greaterThanOrEqualTo(120),
          );
          expect(
            tester
                .getRect(find.text('0 tarefas selecionadas para vinculação'))
                .top,
            lessThan(
              tester
                  .getRect(find.widgetWithText(OutlinedButton, 'Cancelar'))
                  .top,
            ),
          );

          final rawRadioFinder = find.byType(Radio<Task>).first;
          await tester.ensureVisible(rawRadioFinder);
          await tester.pumpAndSettle();
          final radioFinder = find.byType(Radio<Task>).hitTestable().first;
          await _tapWithDoubleTapTimeout(tester, radioFinder);
          expect(tester.takeException(), isNull);
          expect(
            find.text('1 tarefa selecionada para vinculação'),
            findsOneWidget,
          );
          expect(
            tester.widget<Radio<Task>>(find.byType(Radio<Task>).first).groupValue,
            same(tasks[2]),
          );

          final rawVincularFinder = find.widgetWithText(
            ElevatedButton,
            'Vincular Selecionados',
          );
          await tester.ensureVisible(rawVincularFinder);
          await tester.pumpAndSettle();
          await tester.tap(rawVincularFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(TaskSelectionDialog), findsNothing);
          expect(identical(resultado, tasks[2]), isTrue);
        },
      );
    }

    testWidgets(
      'Tema Claro: duplo toque no card retorna tarefa original, Cancelar e teclado (Tab/Escape) fecham sem exceções',
      (tester) async {
        final tasks = _buildFakeTasks();
        Task? resultado;

        await _pumpLauncher(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(390, 844),
          textScale: 1.0,
          tasks: tasks,
          onResult: (t) => resultado = t,
        );

        // 1. Duplo toque no card no Claro retorna a instância original diretamente
        await _openSelector(tester);
        final firstCardTitle = find.text(tasks[0].tarefa);
        await tester.tap(firstCardTitle);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(firstCardTitle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(identical(resultado, tasks[0]), isTrue);

        // 2. Cancelar via botão retorna null
        resultado = tasks.first;
        await _openSelector(tester);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(resultado, isNull);

        // 3. Navegação Tab + Escape fecha retornando null
        resultado = tasks.first;
        await _openSelector(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TaskSelectionDialog), findsNothing);
        expect(resultado, isNull);
      },
    );
  });

  group('UI-SHARED-006.01 — Preservação de Escuro e AXIA (comportamento prévio)', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key}: preserva cores legadas, rádio/Vincular no desktop e toque simples no card retornando tarefa imediatamente',
        (tester) async {
          final tasks = _buildFakeTasks();
          Task? resultado;

          await _pumpLauncher(
            tester,
            theme: entry.value,
            viewportSize: const Size(1440, 900),
            tasks: tasks,
            onResult: (t) => resultado = t,
          );

          // 1. Desktop tabela: cores originais de badge + seleção via Radio + Vincular Selecionados
          await _openSelector(tester);
          expect(tester.takeException(), isNull);

          final andaBox = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('ANDA').first,
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            (andaBox.decoration as BoxDecoration).color,
            equals(Colors.orange),
          );
          expect(
            tester.widget<Text>(find.text('ANDA').first).style?.color,
            equals(Colors.white),
          );

          await tester.tap(find.byType(Radio<Task>).at(2));
          await tester.pumpAndSettle();
          expect(
            find.text('1 tarefa selecionada para vinculação'),
            findsOneWidget,
          );

          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Vincular Selecionados'),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(identical(resultado, tasks[2]), isTrue);

          // 2. Diferença do card conforme comportamento prévio: toque simples retorna tarefa imediatamente
          resultado = null;
          await _openSelector(tester);
          await tester.tap(find.byIcon(Icons.view_module));
          await tester.pumpAndSettle();
          expect(find.byType(Card), findsWidgets);

          await tester.tap(find.text(tasks[0].tarefa));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(TaskSelectionDialog), findsNothing);
          expect(identical(resultado, tasks[0]), isTrue);
        },
      );
    }
  });
}
