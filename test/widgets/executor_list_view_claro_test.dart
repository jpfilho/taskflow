import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/executor.dart';
import 'package:task2026/widgets/executor_list_view.dart';

List<Executor> _buildFixtureExecutores({int count = 12}) {
  final empresas = ['Alpha Energia', 'Beta Manutenção', 'Gamma Redes'];
  final funcoes = ['Técnico Sênior', 'Operador de Subestação', 'Coordenador'];
  final divisoes = ['Norte', 'Sul', 'Leste'];
  final segmentos = [
    ['Alta Tensão', 'Proteção'],
    ['Subestações'],
    ['Automação', 'Telecom'],
  ];

  return List<Executor>.generate(count, (index) {
    final number = index + 1;
    final padded = number.toString().padLeft(2, '0');
    return Executor(
      id: 'exec-$padded',
      nome: 'Executor $padded',
      nomeCompleto: 'Colaborador Completo $padded',
      matricula: 'MAT-$padded',
      login: 'exec$padded',
      empresa: empresas[index % empresas.length],
      funcao: funcoes[index % funcoes.length],
      divisao: divisoes[index % divisoes.length],
      segmentos: segmentos[index % segmentos.length],
      ativo: index % 3 != 2,
    );
  });
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget _buildTestApp({
  required Widget home,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: home,
  );
}

bool _isFocusedInside(WidgetTester tester, Finder ancestor) {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  final ancestorElement = tester.element(ancestor);
  if (focusContext == ancestorElement) return true;
  var found = false;
  focusContext.visitAncestorElements((element) {
    if (element == ancestorElement) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

Finder _verticalScrollable() {
  return find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable &&
            widget.axisDirection == AxisDirection.down,
      )
      .first;
}

Future<void> _scrollDownToAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    180.0,
    scrollable: _verticalScrollable(),
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('UI-EQUIPE-003.01 Lista de Executores — Apresentação no Claro', () {
    testWidgets(
      '320x640 com texto a 200%: sem overflow, cartões mobile e acesso a todos os comandos',
      (tester) async {
        _setViewport(tester, const Size(320, 640));

        var backTapped = 0;
        var refreshTapped = 0;
        var createTapped = 0;
        Executor? duplicated;
        Executor? edited;
        Executor? deleted;

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 2.0,
            home: ExecutorListContent(
              executores: _buildFixtureExecutores(count: 12),
              onBack: () => backTapped++,
              onRefresh: () => refreshTapped++,
              onCreate: () => createTapped++,
              onDuplicate: (e) => duplicated = e,
              onEdit: (e) => edited = e,
              onDelete: (e) => deleted = e,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Executor>), findsNothing);
        expect(find.text('Executores'), findsOneWidget);
        expect(find.text('Buscar executores'), findsOneWidget);
        expect(find.text('Filtros'), findsOneWidget);

        // Comandos do cabeçalho acessíveis no topo
        await tester.ensureVisible(find.byTooltip('Voltar'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Voltar'));
        await tester.pumpAndSettle();
        expect(backTapped, 1);

        await tester.ensureVisible(find.byTooltip('Atualizar'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Atualizar'));
        await tester.pumpAndSettle();
        expect(refreshTapped, 1);

        await tester.ensureVisible(find.text('Novo Executor'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Novo Executor'));
        await tester.pumpAndSettle();
        expect(createTapped, 1);

        // Cartão mobile e comandos Duplicar, Editar e Excluir acessíveis via rolagem
        await _scrollDownToAndTap(tester, find.byTooltip('Duplicar Executor 01'));
        expect(duplicated?.id, 'exec-01');

        await tester.ensureVisible(find.byTooltip('Editar Executor 01'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Editar Executor 01'));
        await tester.pumpAndSettle();
        expect(edited?.id, 'exec-01');

        await tester.ensureVisible(find.byTooltip('Excluir Executor 01'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Excluir Executor 01'));
        await tester.pumpAndSettle();
        expect(deleted?.id, 'exec-01');

        // Paginação acessível sem overflow ao final da página
        await _scrollDownToAndTap(tester, find.byTooltip('Próxima página'));
        expect(tester.takeException(), isNull);
        expect(find.text('Página 2 de 2 (12 executores)'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Executor 11'),
          -180.0,
          scrollable: _verticalScrollable(),
        );
        expect(find.text('Executor 11'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Executor 12'),
          180.0,
          scrollable: _verticalScrollable(),
        );
        expect(find.text('Executor 12'), findsOneWidget);
      },
    );

    testWidgets(
      '320x640 com texto a 200%: estado vazio sem overflow e botão de cadastro acessível',
      (tester) async {
        _setViewport(tester, const Size(320, 640));
        var createTapped = 0;

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 2.0,
            home: ExecutorListContent(
              executores: const [],
              onCreate: () => createTapped++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await _scrollDownToAndTap(
          tester,
          find.widgetWithText(TFButton, 'Cadastrar Primeiro Executor'),
        );
        expect(createTapped, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 com texto a 160%: sem overflow, cartões mobile, busca, filtros e comandos',
      (tester) async {
        _setViewport(tester, const Size(390, 844));

        Executor? edited;
        await tester.pumpWidget(
          _buildTestApp(
            textScale: 1.6,
            home: ExecutorListContent(
              executores: _buildFixtureExecutores(count: 12),
              onBack: () {},
              onRefresh: () {},
              onCreate: () {},
              onDuplicate: (_) {},
              onEdit: (e) => edited = e,
              onDelete: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Executor>), findsNothing);
        expect(find.text('Buscar executores'), findsOneWidget);
        expect(find.text('Empresa'), findsOneWidget);
        expect(find.text('Função'), findsOneWidget);
        expect(find.text('Divisão'), findsOneWidget);
        expect(find.text('Segmento'), findsOneWidget);

        // Cartão mobile exibe dados completos e status Ativo/Inativo
        expect(find.text('Executor 01'), findsOneWidget);
        expect(find.text('Colaborador Completo 01'), findsOneWidget);
        expect(find.textContaining('Função: Técnico Sênior'), findsWidgets);
        expect(find.textContaining('Segmentos: Alta Tensão, Proteção'), findsWidgets);
        expect(find.text('Ativo'), findsWidgets);

        await _scrollDownToAndTap(tester, find.byTooltip('Editar Executor 01'));
        expect(edited?.id, 'exec-01');

        // Busca por matrícula e limpeza inline da busca
        await tester.scrollUntilVisible(
          find.byType(TFTextField),
          -180.0,
          scrollable: _verticalScrollable(),
        );
        await tester.ensureVisible(find.byType(TFTextField));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TFTextField), 'MAT-03');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Executor 03'),
          180.0,
          scrollable: _verticalScrollable(),
        );
        expect(find.text('Executor 03'), findsOneWidget);
        expect(find.text('Inativo'), findsOneWidget);
        expect(find.text('Executor 01'), findsNothing);

        await tester.scrollUntilVisible(
          find.byTooltip('Limpar busca'),
          -180.0,
          scrollable: _verticalScrollable(),
        );
        expect(find.byTooltip('Limpar busca'), findsOneWidget);
        expect(find.text('Limpar Filtros'), findsOneWidget);

        await tester.ensureVisible(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Executor 01'),
          180.0,
          scrollable: _verticalScrollable(),
        );
        expect(find.text('Executor 01'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Layout desktop: preserva tabela, colunas, visibilidade, busca, filtros multiescolha e paginação',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 1.0,
            home: ExecutorListContent(
              executores: _buildFixtureExecutores(count: 12),
              onBack: () {},
              onRefresh: () {},
              onCreate: () {},
              onDuplicate: (_) {},
              onEdit: (_) {},
              onDelete: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Executor>), findsOneWidget);

        // Colunas da tabela preservadas
        expect(find.text('Nome'), findsOneWidget);
        expect(find.text('Matrícula'), findsOneWidget);
        expect(find.text('Função'), findsWidgets);
        expect(find.text('Divisão'), findsWidgets);
        expect(find.text('Empresa'), findsWidgets);
        expect(find.text('Status'), findsOneWidget);
        expect(find.text('Ações'), findsOneWidget);

        // Níveis de visibilidade (Ativo e Inativo) e paginação (10 por página)
        expect(find.text('Ativo'), findsWidgets);
        expect(find.text('Inativo'), findsWidgets);
        expect(find.text('Página 1 de 2 (12 executores)'), findsOneWidget);
        expect(find.text('Executor 10'), findsOneWidget);
        expect(find.text('Executor 11'), findsNothing);

        // Avançar e voltar página
        await tester.tap(find.byTooltip('Próxima página'));
        await tester.pumpAndSettle();
        expect(find.text('Página 2 de 2 (12 executores)'), findsOneWidget);
        expect(find.text('Executor 11'), findsOneWidget);
        expect(find.text('Executor 12'), findsOneWidget);

        await tester.tap(find.byTooltip('Página anterior'));
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2 (12 executores)'), findsOneWidget);

        // Filtro multiescolha por Empresa
        await tester.tap(
          find.widgetWithText(TFMultiSelectFilterField, 'Empresa'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Aplicar'), findsOneWidget);

        await tester.tap(find.widgetWithText(CheckboxListTile, 'Alpha Energia'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aplicar'));
        await tester.pumpAndSettle();

        expect(find.text('Executor 01'), findsOneWidget);
        expect(find.text('Executor 02'), findsNothing);
        expect(find.text('Limpar Filtros'), findsOneWidget);

        // Busca combinada sem resultados -> estado vazio com ação de limpeza
        await tester.enterText(find.byType(TFTextField), 'inexistente-xyz');
        await tester.pumpAndSettle();
        expect(find.text('Nenhum executor encontrado'), findsOneWidget);
        expect(find.text('Limpar Busca'), findsOneWidget);

        // Limpar todos os filtros restaura a lista completa
        await tester.tap(find.text('Limpar Filtros'));
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2 (12 executores)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Foco e tabulação no Claro: ordem lógica e ativação por teclado (Enter/Space)',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));

        var backCount = 0;
        var refreshCount = 0;
        var createCount = 0;
        Executor? duplicated;
        Executor? edited;
        Executor? deleted;

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 1.0,
            home: ExecutorListContent(
              executores: _buildFixtureExecutores(count: 1),
              onBack: () => backCount++,
              onRefresh: () => refreshCount++,
              onCreate: () => createCount++,
              onDuplicate: (e) => duplicated = e,
              onEdit: (e) => edited = e,
              onDelete: (e) => deleted = e,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Voltar (Enter)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_isFocusedInside(tester, find.byTooltip('Voltar')), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(backCount, 1);

        // 2. Atualizar (Space)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_isFocusedInside(tester, find.byTooltip('Atualizar')), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(refreshCount, 1);

        // 3. Novo Executor (Enter)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isFocusedInside(
            tester,
            find.widgetWithText(TFButton, 'Novo Executor'),
          ),
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(createCount, 1);

        // 4. Campo de busca
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_isFocusedInside(tester, find.byType(TFTextField)), isTrue);

        // 5-8. Filtros Empresa, Função, Divisão, Segmento
        for (final filterLabel in ['Empresa', 'Função', 'Divisão', 'Segmento']) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(
            _isFocusedInside(
              tester,
              find.widgetWithText(TFMultiSelectFilterField, filterLabel),
            ),
            isTrue,
          );
        }

        // 9. Duplicar (Enter)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isFocusedInside(tester, find.byTooltip('Duplicar Executor 01')),
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(duplicated?.id, 'exec-01');

        // 10. Editar (Space)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isFocusedInside(tester, find.byTooltip('Editar Executor 01')),
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(edited?.id, 'exec-01');

        // 11. Excluir (Enter)
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          _isFocusedInside(tester, find.byTooltip('Excluir Executor 01')),
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(deleted?.id, 'exec-01');
      },
    );

    testWidgets(
      'Fluxos preservados: edição, duplicação, confirmação e exclusão com fixtures locais',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));

        final items = _buildFixtureExecutores(count: 2);
        String? lastEditedId;

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 1.0,
            home: StatefulBuilder(
              builder: (context, setState) {
                return ExecutorListContent(
                  executores: List<Executor>.from(items),
                  onEdit: (executor) => lastEditedId = executor.id,
                  onDuplicate: (executor) {
                    setState(() {
                      items.add(
                        executor.copyWith(
                          id: 'copy-${executor.id}',
                          nome: '${executor.nome} (Cópia)',
                        ),
                      );
                    });
                  },
                  onDelete: (executor) async {
                    final confirmed = await TFModalDialog.confirm(
                      context: context,
                      title: 'Confirmar Exclusão',
                      message:
                          'Deseja realmente excluir o executor "${executor.nome}"?',
                      confirmLabel: 'Excluir',
                      isDestructive: true,
                    );
                    if (confirmed) {
                      setState(() {
                        items.removeWhere((item) => item.id == executor.id);
                      });
                    }
                  },
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Edição
        await tester.tap(find.byTooltip('Editar Executor 01'));
        await tester.pumpAndSettle();
        expect(lastEditedId, 'exec-01');

        // Duplicação
        await tester.tap(find.byTooltip('Duplicar Executor 01'));
        await tester.pumpAndSettle();
        expect(find.text('Executor 01 (Cópia)'), findsOneWidget);

        // Cancelar exclusão preserva o executor
        await tester.tap(find.byTooltip('Excluir Executor 02'));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar Exclusão'), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text('Executor 02'), findsOneWidget);

        // Confirmar exclusão remove o executor
        await tester.tap(find.byTooltip('Excluir Executor 02'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TFButton, 'Excluir'));
        await tester.pumpAndSettle();
        expect(find.text('Executor 02'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Escopo estrito ao Claro: temas Escuro e Axia mantêm apresentação original',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));
        final fixtures = _buildFixtureExecutores(count: 1);

        // Escuro mantém layout original (sem rótulo Claro e com tooltips legados)
        await tester.pumpWidget(
          _buildTestApp(
            theme: TaskFlowTheme.dark(),
            home: ExecutorListContent(executores: fixtures),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Buscar executores'), findsNothing);
        expect(find.byTooltip('Editar'), findsOneWidget);
        expect(find.byTooltip('Editar Executor 01'), findsNothing);

        // Axia mantém layout original
        await tester.pumpWidget(
          _buildTestApp(
            theme: TaskFlowTheme.axia(),
            home: ExecutorListContent(executores: fixtures),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Buscar executores'), findsNothing);
        expect(find.byTooltip('Editar'), findsOneWidget);
        expect(find.byTooltip('Editar Executor 01'), findsNothing);
      },
    );
  });
}
