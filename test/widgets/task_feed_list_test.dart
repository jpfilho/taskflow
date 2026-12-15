import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_cards_view.dart';

List<Task> _buildSyntheticTasks(int count) {
  return List.generate(count, (index) {
    final number = (index + 1).toString().padLeft(2, '0');
    return Task(
      id: 'feed-list-task-$number',
      status: index % 3 == 0 ? 'ANDA' : (index % 3 == 1 ? 'PROG' : 'CONC'),
      regional: 'PI',
      divisao: 'NEPTRFMT',
      coordenador: 'COORDENADOR $number',
      executores: ['EXECUTOR $number'],
      locais: ['SE TERESINA $number'],
      tipo: 'PMP',
      tarefa: 'Atividade $number — Inspeção operacional no barramento 230kV',
      observacoes: index.isEven
          ? 'Observação técnica da atividade $number.'
          : null,
      dataInicio: DateTime(2026, 8, 1),
      dataFim: DateTime(2026, 8, 2),
      dataAtualizacao: DateTime(2026, 8, 20).subtract(Duration(hours: index)),
    );
  });
}

class _TestFeedListHarness extends StatefulWidget {
  final List<Task> allTasks;
  final bool isLoading;
  final String initialQuery;

  const _TestFeedListHarness({
    super.key,
    required this.allTasks,
    this.isLoading = false,
    this.initialQuery = '',
  });

  @override
  State<_TestFeedListHarness> createState() => _TestFeedListHarnessState();
}

class _TestFeedListHarnessState extends State<_TestFeedListHarness> {
  late final TextEditingController _searchController = TextEditingController(
    text: widget.initialQuery,
  );
  late String _searchQuery = widget.initialQuery;
  int _displayedCount = 15;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Task> get _filteredAndSortedTasks {
    var result = List<Task>.from(widget.allTasks);
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      result = result.where((t) {
        final matchTarefa = t.tarefa.toLowerCase().contains(q);
        final matchCoord = t.coordenador.toLowerCase().contains(q);
        final matchExec =
            t.executores.any((e) => e.toLowerCase().contains(q)) ||
            t.executor.toLowerCase().contains(q);
        final matchLocal = t.locais.any((l) => l.toLowerCase().contains(q));
        final matchObs = t.observacoes?.toLowerCase().contains(q) ?? false;
        final matchTipo = t.tipo.toLowerCase().contains(q);
        return matchTarefa ||
            matchCoord ||
            matchExec ||
            matchLocal ||
            matchObs ||
            matchTipo;
      }).toList();
    }
    result.sort((a, b) {
      final dataA = a.dataAtualizacao ?? a.dataFim;
      final dataB = b.dataAtualizacao ?? b.dataFim;
      return dataB.compareTo(dataA);
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return TaskFeedListView(
      isLoading: widget.isLoading,
      tasks: _filteredAndSortedTasks,
      displayedCount: _displayedCount,
      searchController: _searchController,
      searchQuery: _searchQuery,
      onSearchChanged: (val) {
        setState(() {
          _searchQuery = val;
          _displayedCount = 15;
        });
      },
      onClearSearch: () {
        _searchController.clear();
        setState(() {
          _searchQuery = '';
          _displayedCount = 15;
        });
      },
      onLoadMore: () {
        setState(() {
          _displayedCount += 15;
        });
      },
      itemBuilder: (context, task, isMobile) => TaskFeedCard(
        task: task,
        isMobile: isMobile,
        statusLabel: task.status == 'ANDA'
            ? 'Em Andamento'
            : (task.status == 'CONC' ? 'Concluído' : 'Programado'),
        statusColor: task.status == 'ANDA'
            ? Colors.yellow[600]!
            : (task.status == 'CONC' ? Colors.green[600]! : Colors.blue[600]!),
        tipoDescricao: 'Manutenção Preventiva',
      ),
    );
  }
}

Widget _wrapFeed({
  required ThemeData theme,
  required Widget child,
  double textScale = 1.0,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: inner!,
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  group('TaskFeedListView (UI-ATIV-005 / TFDS)', () {
    testWidgets(
      'aplica tokens TFDS na superfície, cabeçalho, busca e botão Carregar mais em Claro, Escuro e AXIA',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tasks = _buildSyntheticTasks(18);
        final themes = <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          await tester.pumpWidget(
            _wrapFeed(
              theme: entry.value,
              child: _TestFeedListHarness(
                key: ValueKey('harness-${entry.key}'),
                allTasks: tasks,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'tema ${entry.key}');

          final ext = entry.value.extension<TaskFlowThemeExtension>()!;
          final isDark = entry.value.brightness == Brightness.dark;
          final expectedAccent = isDark ? ext.colors.info : ext.colors.primary;

          final surface = tester.widget<ColoredBox>(
            find.byKey(const ValueKey('task-feed-list-surface')),
          );
          expect(
            surface.color,
            ext.colors.background,
            reason: 'superfície ${entry.key}',
          );

          final header = tester.widget<Container>(
            find.byKey(const ValueKey('task-feed-header')),
          );
          final headerDecoration = header.decoration! as BoxDecoration;
          expect(
            headerDecoration.color,
            ext.colors.surface,
            reason: 'cabeçalho ${entry.key}',
          );
          expect(
            (headerDecoration.border! as Border).top.color,
            ext.colors.borderDefault,
            reason: 'borda cabeçalho ${entry.key}',
          );

          final searchField = tester.widget<TextField>(
            find.byKey(const ValueKey('task-feed-search-field')),
          );
          expect(
            searchField.decoration?.hintText,
            'Filtrar no Feed (atividade, executor, observações...)',
          );
          expect(
            searchField.decoration?.fillColor,
            ext.colors.surfaceSecondary,
            reason: 'fill busca ${entry.key}',
          );
          final focusedBorder =
              searchField.decoration?.focusedBorder as OutlineInputBorder;
          expect(
            focusedBorder.borderSide.color,
            ext.colors.borderFocus,
            reason: 'borda foco busca ${entry.key}',
          );

          expect(find.text('Feed Operacional • 18 atividades'), findsOneWidget);
          expect(find.text('Exibindo 15 de 18'), findsOneWidget);

          final loadMoreFinder =
              find.byKey(const ValueKey('task-feed-load-more-button'));
          await tester.scrollUntilVisible(
            loadMoreFinder,
            500,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Carregar mais atividades (3 restantes)'),
            findsOneWidget,
          );

          final loadMoreButton = tester.widget<OutlinedButton>(
            loadMoreFinder,
          );
          final style = loadMoreButton.style!;
          expect(
            style.foregroundColor?.resolve(<WidgetState>{}),
            expectedAccent,
            reason: 'cor Carregar mais ${entry.key}',
          );
          expect(
            style.backgroundColor?.resolve(<WidgetState>{}),
            ext.colors.surface,
            reason: 'fundo Carregar mais ${entry.key}',
          );
          final focusedSide = style.side?.resolve({WidgetState.focused});
          expect(
            focusedSide?.color,
            ext.colors.borderFocus,
            reason: 'foco Carregar mais ${entry.key}',
          );
          expect(
            style.overlayColor?.resolve({WidgetState.focused}),
            ext.colors.focus,
            reason: 'overlay foco Carregar mais ${entry.key}',
          );
        }
      },
    );

    testWidgets(
      'renderiza estado de carregamento TFDS nos temas Claro, Escuro e AXIA sem overflow em 320px/1.25',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final entry in <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        }.entries) {
          await tester.pumpWidget(
            _wrapFeed(
              theme: entry.value,
              textScale: 1.25,
              child: const _TestFeedListHarness(
                allTasks: [],
                isLoading: true,
              ),
            ),
          );
          // Spinner anima indefinidamente; avançar tempo suficiente para estabilizar AnimatedTheme.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull, reason: 'tema ${entry.key}');

          final ext = entry.value.extension<TaskFlowThemeExtension>()!;
          final isDark = entry.value.brightness == Brightness.dark;
          final loadingSurface = tester.widget<ColoredBox>(
            find.byKey(const ValueKey('task-feed-loading-state')),
          );
          expect(loadingSurface.color, ext.colors.background);

          final indicator = tester.widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          );
          expect(
            indicator.color,
            isDark ? ext.colors.info : ext.colors.primary,
          );
          expect(find.text('Carregando Feed Operacional...'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'pagina de 15 em 15, atualiza contadores/Carregar mais e quebra sem overflow em 320px com TextScaler 1.25',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tasks = _buildSyntheticTasks(32);

        await tester.pumpWidget(
          _wrapFeed(
            theme: TaskFlowTheme.dark(),
            textScale: 1.25,
            child: _TestFeedListHarness(allTasks: tasks),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Feed Operacional • 32 atividades'), findsOneWidget);
        expect(find.text('Exibindo 15 de 32'), findsOneWidget);

        // Em 320px com TextScaler 1.25, os contadores permanecem dentro da largura útil sem overflow
        final totalRect =
            tester.getRect(find.text('Feed Operacional • 32 atividades'));
        final showingRect = tester.getRect(find.text('Exibindo 15 de 32'));
        expect(totalRect.right, lessThanOrEqualTo(320));
        expect(showingRect.right, lessThanOrEqualTo(320));

        // 1º Carregar mais: 15 -> 30 (restam 2)
        final loadMoreFinder =
            find.byKey(const ValueKey('task-feed-load-more-button'));
        await tester.scrollUntilVisible(
          loadMoreFinder,
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Carregar mais atividades (17 restantes)'),
          findsOneWidget,
        );
        await tester.tap(loadMoreFinder);
        await tester.pumpAndSettle();

        // Voltar ao topo para conferir contador atualizado
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('task-feed-header')),
          -500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Exibindo 30 de 32'), findsOneWidget);

        // 2º Carregar mais: 30 -> 32 (sem mais restantes)
        await tester.scrollUntilVisible(
          loadMoreFinder,
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Carregar mais atividades (2 restantes)'),
          findsOneWidget,
        );
        await tester.tap(loadMoreFinder);
        await tester.pumpAndSettle();

        expect(loadMoreFinder, findsNothing);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('task-feed-header')),
          -500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Feed Operacional • 32 atividades'), findsOneWidget);
        expect(find.textContaining('Exibindo '), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'limpa a busca via teclado (Tab + Enter) com foco aparente e repõe os primeiros 15 itens',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final theme = TaskFlowTheme.axia();
        final ext = theme.extension<TaskFlowThemeExtension>()!;
        final tasks = _buildSyntheticTasks(20);

        await tester.pumpWidget(
          _wrapFeed(
            theme: theme,
            child: _TestFeedListHarness(allTasks: tasks),
          ),
        );
        await tester.pumpAndSettle();

        // Primeiro carrega além de 15 para garantir que limpar repõe 15
        final loadMoreFinder =
            find.byKey(const ValueKey('task-feed-load-more-button'));
        await tester.scrollUntilVisible(
          loadMoreFinder,
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(loadMoreFinder);
        await tester.pumpAndSettle();
        expect(loadMoreFinder, findsNothing);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('task-feed-search-field')),
          -500,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Digita uma consulta no campo de busca
        final searchFinder =
            find.byKey(const ValueKey('task-feed-search-field'));
        await tester.tap(searchFinder);
        await tester.enterText(searchFinder, 'Atividade 01');
        await tester.pumpAndSettle();

        expect(find.text('Feed Operacional • 1 atividade'), findsOneWidget);
        final clearFinder =
            find.byKey(const ValueKey('task-feed-clear-search-button'));
        expect(clearFinder, findsOneWidget);

        // Verifica foco aparente configurado no botão de limpar
        final clearButton = tester.widget<IconButton>(clearFinder);
        final clearStyle = clearButton.style!;
        expect(
          clearStyle.side?.resolve({WidgetState.focused})?.color,
          ext.colors.borderFocus,
        );
        expect(
          clearStyle.overlayColor?.resolve({WidgetState.focused}),
          ext.colors.focus,
        );

        // Navega via teclado até o botão de limpar e aciona com Enter
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          tester.widget<IconButton>(clearFinder).focusNode?.hasPrimaryFocus,
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        // Busca limpa, foco devolvido ao campo e paginação reposta para os primeiros 15 de 20
        expect(clearFinder, findsNothing);
        expect(find.text('Feed Operacional • 20 atividades'), findsOneWidget);
        expect(find.text('Exibindo 15 de 20'), findsOneWidget);
        expect(
          tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasPrimaryFocus,
          isTrue,
        );

        // Nova digitação imediata sem precisar tocar novamente no campo
        tester.testTextInput.enterText('Atividade 02');
        await tester.pumpAndSettle();
        expect(find.text('Feed Operacional • 1 atividade'), findsOneWidget);
        expect(
          find.text(
            'Atividade 02 — Inspeção operacional no barramento 230kV',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'preserva instância, posição e foco do campo de busca ao transitar por digitação para vazio e limpar',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tasks = _buildSyntheticTasks(20);

        await tester.pumpWidget(
          _wrapFeed(
            theme: TaskFlowTheme.light(),
            child: _TestFeedListHarness(
              key: const ValueKey('focus-transition-harness'),
              allTasks: tasks,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final searchFinder =
            find.byKey(const ValueKey('task-feed-search-field'));
        final headerFinder = find.byKey(const ValueKey('task-feed-header'));

        await tester.tap(searchFinder);
        await tester.pump();

        final textFieldElementBefore = tester.element(searchFinder);
        final headerTopBefore = tester.getRect(headerFinder).top;

        // 1ª digitação leva de resultados para 0 resultados (estado vazio)
        tester.testTextInput.enterText('z');
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('task-feed-empty-card')),
          findsOneWidget,
        );
        expect(
          find.text('Nenhuma atividade encontrada para "z".'),
          findsOneWidget,
        );
        expect(
          identical(tester.element(searchFinder), textFieldElementBefore),
          isTrue,
        );
        expect(tester.getRect(headerFinder).top, headerTopBefore);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasPrimaryFocus,
          isTrue,
        );

        // 2ª digitação contínua sem retocar o campo acumula 'zx'
        tester.testTextInput.enterText('zx');
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(searchFinder).controller?.text,
          'zx',
        );
        expect(
          find.text('Nenhuma atividade encontrada para "zx".'),
          findsOneWidget,
        );
        expect(
          identical(tester.element(searchFinder), textFieldElementBefore),
          isTrue,
        );

        // Limpa via teclado (Tab -> Enter), retorna aos 15 primeiros e devolve foco ao campo
        final clearFinder =
            find.byKey(const ValueKey('task-feed-clear-search-button'));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          tester.widget<IconButton>(clearFinder).focusNode?.hasPrimaryFocus,
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('task-feed-empty-card')),
          findsNothing,
        );
        expect(find.text('Feed Operacional • 20 atividades'), findsOneWidget);
        expect(find.text('Exibindo 15 de 20'), findsOneWidget);
        expect(
          identical(tester.element(searchFinder), textFieldElementBefore),
          isTrue,
        );
        expect(tester.getRect(headerFinder).top, headerTopBefore);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasPrimaryFocus,
          isTrue,
        );

        // Nova digitação imediata sem retocar o campo filtra normalmente
        tester.testTextInput.enterText('Atividade 05');
        await tester.pumpAndSettle();

        expect(find.text('Feed Operacional • 1 atividade'), findsOneWidget);
        expect(
          find.text(
            'Atividade 05 — Inspeção operacional no barramento 230kV',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'exibe estado vazio filtrado com consulta longa quebrando sem overflow em 320px com TextScaler 1.25',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const longQuery =
            'SUBESTACAO_TERESINA_II_DISJUNTOR_230KV_TERMOGRAFIA_CONSULTA_MUITO_LONGA_SEM_RESULTADO_2026';

        // Estado vazio sem busca
        await tester.pumpWidget(
          _wrapFeed(
            theme: TaskFlowTheme.light(),
            textScale: 1.25,
            child: const _TestFeedListHarness(
              key: ValueKey('empty-none'),
              allTasks: [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Nenhuma atividade com interações no Feed.'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.dynamic_feed), findsOneWidget);

        // Estado vazio filtrado com consulta longa em tema Escuro
        await tester.pumpWidget(
          _wrapFeed(
            theme: TaskFlowTheme.dark(),
            textScale: 1.25,
            child: _TestFeedListHarness(
              key: const ValueKey('empty-filtered'),
              allTasks: _buildSyntheticTasks(18),
              initialQuery: longQuery,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final darkExt =
            TaskFlowTheme.dark().extension<TaskFlowThemeExtension>()!;
        final sharedSurface = tester.widget<ColoredBox>(
          find.byKey(const ValueKey('task-feed-list-surface')),
        );
        expect(sharedSurface.color, darkExt.colors.background);
        expect(
          find.byKey(const ValueKey('task-feed-empty-card')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.dynamic_feed), findsOneWidget);

        final msgFinder = find.byKey(const ValueKey('task-feed-empty-message'));
        expect(
          find.text('Nenhuma atividade encontrada para "$longQuery".'),
          findsOneWidget,
        );
        final msgRect = tester.getRect(msgFinder);
        expect(msgRect.right, lessThanOrEqualTo(320));
        expect(msgRect.height, greaterThan(40));

        // Limpar busca no estado vazio restaura os 15 primeiros itens
        await tester.tap(
          find.byKey(const ValueKey('task-feed-clear-search-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Feed Operacional • 18 atividades'), findsOneWidget);
        expect(find.text('Exibindo 15 de 18'), findsOneWidget);
      },
    );
  });
}
