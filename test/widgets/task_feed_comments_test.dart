import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/mensagem.dart';
import 'package:task2026/widgets/task_cards_view.dart';

Mensagem _buildMessage({
  required String id,
  required String? autor,
  required String conteudo,
  required DateTime createdAt,
}) {
  return Mensagem(
    id: id,
    grupoId: 'grupo-feed-1',
    usuarioId: 'user-$id',
    usuarioNome: autor,
    conteudo: conteudo,
    createdAt: createdAt,
  );
}

String _syntheticFormatTime(DateTime dateTime) {
  final hour = dateTime.hour.toString().padLeft(2, '0');
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

Widget _wrapComments({
  required ThemeData theme,
  required Widget child,
  double width = 500,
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
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('TaskFeedComments (UI-ATIV-005 / TFDS)', () {
    testWidgets(
      'cobre estados 0, 2 e 3 comentários preservando ordem dos 2 últimos e limiar (>2) com clique em Ver todos',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        var viewAllCalls = 0;
        final m1 = _buildMessage(
          id: '1',
          autor: 'Ana Silva',
          conteudo: 'Primeiro registro em campo.',
          createdAt: DateTime(2026, 8, 15, 8, 10),
        );
        final m2 = _buildMessage(
          id: '2',
          autor: 'Bruno Costa',
          conteudo: 'Segundo registro validado.',
          createdAt: DateTime(2026, 8, 15, 9, 25),
        );
        final m3 = _buildMessage(
          id: '3',
          autor: 'Carla Lima',
          conteudo: 'Terceiro registro mais recente.',
          createdAt: DateTime(2026, 8, 15, 10, 40),
        );

        // Estado 0 comentários
        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.light(),
            child: TaskFeedComments(
              key: const ValueKey('comments-0'),
              mensagens: const [],
              controller: controller,
              currentUserInitial: 'J',
              formatTime: _syntheticFormatTime,
              onViewAll: () => viewAllCalls++,
              onSubmit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('task-feed-comments-view-all')),
          findsNothing,
        );
        expect(find.byType(Divider), findsNothing);
        expect(find.text('Adicione um comentário...'), findsOneWidget);
        expect(find.text('J'), findsOneWidget);

        // Estado 2 comentários (sem "Ver todos", ordem m2 acima de m1)
        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.light(),
            child: TaskFeedComments(
              key: const ValueKey('comments-2'),
              mensagens: [m1, m2],
              controller: controller,
              currentUserInitial: 'J',
              formatTime: _syntheticFormatTime,
              onViewAll: () => viewAllCalls++,
              onSubmit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('task-feed-comments-view-all')),
          findsNothing,
        );
        expect(find.byType(Divider), findsOneWidget);

        final m2Finder = find.text('Bruno Costa Segundo registro validado.');
        final m1Finder = find.text('Ana Silva Primeiro registro em campo.');
        expect(m2Finder, findsOneWidget);
        expect(m1Finder, findsOneWidget);
        expect(find.text('09:25'), findsOneWidget);
        expect(find.text('08:10'), findsOneWidget);
        expect(
          tester.getRect(m2Finder).top,
          lessThan(tester.getRect(m1Finder).top),
        );

        // Estado 3 comentários ("Ver todos os 3 comentários", apenas m3 e m2 na ordem)
        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.light(),
            child: TaskFeedComments(
              key: const ValueKey('comments-3'),
              mensagens: [m1, m2, m3],
              controller: controller,
              currentUserInitial: 'J',
              formatTime: _syntheticFormatTime,
              onViewAll: () => viewAllCalls++,
              onSubmit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final viewAllFinder =
            find.byKey(const ValueKey('task-feed-comments-view-all'));
        expect(viewAllFinder, findsOneWidget);
        expect(find.text('Ver todos os 3 comentários'), findsOneWidget);

        final m3Finder =
            find.text('Carla Lima Terceiro registro mais recente.');
        expect(m3Finder, findsOneWidget);
        expect(m2Finder, findsOneWidget);
        expect(m1Finder, findsNothing);
        expect(find.text('10:40'), findsOneWidget);
        expect(find.text('09:25'), findsOneWidget);
        expect(
          tester.getRect(m3Finder).top,
          lessThan(tester.getRect(m2Finder).top),
        );

        await tester.tap(viewAllFinder);
        await tester.pumpAndSettle();
        expect(viewAllCalls, 1);
      },
    );

    testWidgets(
      'aplica TFDS nos temas Claro, Escuro e AXIA com foco visível e nomes acessíveis em Ver todos e Enviar',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        final messages = [
          _buildMessage(
            id: '1',
            autor: 'Ana',
            conteudo: 'Item 1',
            createdAt: DateTime(2026, 8, 15, 8, 0),
          ),
          _buildMessage(
            id: '2',
            autor: 'Bruno',
            conteudo: 'Item 2',
            createdAt: DateTime(2026, 8, 15, 9, 0),
          ),
          _buildMessage(
            id: '3',
            autor: 'Carla',
            conteudo: 'Item 3',
            createdAt: DateTime(2026, 8, 15, 10, 0),
          ),
        ];

        final themes = <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        try {
          for (final entry in themes.entries) {
            await tester.pumpWidget(
              _wrapComments(
                theme: entry.value,
                child: TaskFeedComments(
                  key: ValueKey('comments-theme-${entry.key}'),
                  mensagens: messages,
                  controller: controller,
                  currentUserInitial: 'M',
                  formatTime: _syntheticFormatTime,
                  onViewAll: () {},
                  onSubmit: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull, reason: 'tema ${entry.key}');

            final ext = entry.value.extension<TaskFlowThemeExtension>()!;
            final isDark = entry.value.brightness == Brightness.dark;
            final expectedAccent =
                isDark ? ext.colors.info : ext.colors.primary;

            // Ver todos: cor, foco visível e nome acessível
            final viewAllFinder =
                find.byKey(const ValueKey('task-feed-comments-view-all'));
            final viewAllButton = tester.widget<TextButton>(viewAllFinder);
            expect(
              viewAllButton.style?.foregroundColor?.resolve(<WidgetState>{}),
              expectedAccent,
              reason: 'cor Ver todos ${entry.key}',
            );
            expect(
              viewAllButton.style?.side?.resolve({WidgetState.focused})?.color,
              ext.colors.borderFocus,
              reason: 'borda foco Ver todos ${entry.key}',
            );
            expect(
              viewAllButton.style?.overlayColor?.resolve({WidgetState.focused}),
              ext.colors.focus,
              reason: 'overlay foco Ver todos ${entry.key}',
            );
            expect(
              tester.getSemantics(viewAllFinder).label,
              contains('Ver todos os 3 comentários'),
              reason: 'semântica Ver todos ${entry.key}',
            );

            // Campo de entrada: fill, hint e foco visível
            final inputFinder =
                find.byKey(const ValueKey('task-feed-comment-input'));
            final inputField = tester.widget<TextField>(inputFinder);
            expect(
              inputField.decoration?.fillColor,
              ext.colors.surfaceSecondary,
            );
            expect(
              inputField.decoration?.hintStyle?.color,
              ext.colors.textSecondary,
            );
            final focusedBorder =
                inputField.decoration?.focusedBorder as OutlineInputBorder;
            expect(focusedBorder.borderSide.color, ext.colors.borderFocus);

            // Botão Enviar: ícone, foco visível e nome acessível/tooltip
            final sendFinder =
                find.byKey(const ValueKey('task-feed-comment-send-button'));
            final sendButton = tester.widget<IconButton>(sendFinder);
            expect(sendButton.tooltip, 'Enviar comentário');
            expect(
              (sendButton.icon as Icon).color,
              expectedAccent,
              reason: 'cor Enviar ${entry.key}',
            );
            expect(
              sendButton.style?.side?.resolve({WidgetState.focused})?.color,
              ext.colors.borderFocus,
              reason: 'borda foco Enviar ${entry.key}',
            );
            expect(
              sendButton.style?.overlayColor?.resolve({WidgetState.focused}),
              ext.colors.focus,
              reason: 'overlay foco Enviar ${entry.key}',
            );
            expect(find.byTooltip('Enviar comentário'), findsOneWidget);
          }
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'trata nome de autor nulo, vazio e em branco no avatar sem falhar',
      (tester) async {
        expect(TaskFeedComments.resolveInitial(null), 'U');
        expect(TaskFeedComments.resolveInitial(''), 'U');
        expect(TaskFeedComments.resolveInitial('   '), 'U');
        expect(TaskFeedComments.resolveInitial('  maria'), 'M');
        expect(TaskFeedComments.resolveAuthorName(''), 'Usuário');
        expect(TaskFeedComments.resolveAuthorName('   '), 'Usuário');

        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.light(),
            child: TaskFeedComments(
              mensagens: [
                _buildMessage(
                  id: 'empty-author',
                  autor: '',
                  conteudo: 'Comentário com nome vazio.',
                  createdAt: DateTime(2026, 8, 15, 11, 0),
                ),
                _buildMessage(
                  id: 'blank-author',
                  autor: '   ',
                  conteudo: 'Comentário com nome em branco.',
                  createdAt: DateTime(2026, 8, 15, 11, 5),
                ),
              ],
              controller: controller,
              currentUserInitial: '   ',
              formatTime: _syntheticFormatTime,
              onViewAll: () {},
              onSubmit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('U'), findsNWidgets(3));
        expect(
          find.text('Usuário Comentário com nome vazio.'),
          findsOneWidget,
        );
        expect(
          find.text('Usuário Comentário com nome em branco.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'quebra autores, conteúdos e campo longos sem overflow em 320px com TextScaler 1.25',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = TextEditingController(
          text:
              'Comentário operacional longo digitado no campo para validar quebra em múltiplas linhas e preservação do botão Enviar em largura estreita de 320px com escala aumentada.',
        );
        addTearDown(controller.dispose);

        final longMessages = [
          _buildMessage(
            id: 'l1',
            autor: 'Primeiro Autor',
            conteudo: 'Antigo',
            createdAt: DateTime(2026, 8, 15, 7, 0),
          ),
          _buildMessage(
            id: 'l2',
            autor:
                'COORDENADOR RESPONSÁVEL DE MANUTENÇÃO REGIONAL NORDESTE ALTA TENSÃO',
            conteudo:
                'Evidência fotográfica anexada após ensaio de resistência de contato e inspeção termográfica no barramento 230kV sem anomalias críticas.',
            createdAt: DateTime(2026, 8, 15, 13, 15),
          ),
          _buildMessage(
            id: 'l3',
            autor: 'ENGENHEIRO_RESPONSAVEL_SUBESTACAO_TERESINA_II_230KV',
            conteudo:
                'OS_400123456_RELATORIO_FINAL_CONCLUIDO_COM_LIBERACAO_DO_CENTRO_DE_OPERACAO_REGIONAL',
            createdAt: DateTime(2026, 8, 15, 14, 30),
          ),
        ];

        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.dark(),
            width: 320,
            textScale: 1.25,
            child: TaskFeedComments(
              mensagens: longMessages,
              controller: controller,
              currentUserInitial: 'R',
              formatTime: _syntheticFormatTime,
              onViewAll: () {},
              onSubmit: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final inputRect = tester.getRect(
          find.byKey(const ValueKey('task-feed-comment-input')),
        );
        final sendRect = tester.getRect(
          find.byKey(const ValueKey('task-feed-comment-send-button')),
        );
        expect(inputRect.height, greaterThan(60));
        expect(sendRect.right, lessThanOrEqualTo(320));
      },
    );

    testWidgets(
      'aciona envio via teclado (TextInputAction.send e Tab+Enter no botão) e via clique mantendo controller externo',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        final submittedTexts = <String>[];
        void handleSubmit() {
          submittedTexts.add(controller.text);
          controller.clear();
        }

        await tester.pumpWidget(
          _wrapComments(
            theme: TaskFlowTheme.axia(),
            child: TaskFeedComments(
              mensagens: const [],
              controller: controller,
              currentUserInitial: 'A',
              formatTime: _syntheticFormatTime,
              onViewAll: () {},
              onSubmit: handleSubmit,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final inputFinder =
            find.byKey(const ValueKey('task-feed-comment-input'));
        final sendFinder =
            find.byKey(const ValueKey('task-feed-comment-send-button'));

        // 1. Envio via ação de teclado no TextField (TextInputAction.send)
        await tester.tap(inputFinder);
        await tester.enterText(inputFinder, 'Comentário enviado pelo teclado');
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pumpAndSettle();

        expect(submittedTexts, ['Comentário enviado pelo teclado']);
        expect(controller.text, isEmpty);

        // 2. Envio via clique no botão Enviar
        await tester.enterText(inputFinder, 'Comentário enviado pelo botão');
        await tester.tap(sendFinder);
        await tester.pumpAndSettle();

        expect(submittedTexts, [
          'Comentário enviado pelo teclado',
          'Comentário enviado pelo botão',
        ]);
        expect(controller.text, isEmpty);

        // 3. Envio via navegação de teclado (Tab até o botão Enviar + Enter)
        await tester.tap(inputFinder);
        await tester.enterText(inputFinder, 'Comentário via Tab e Enter');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(submittedTexts, [
          'Comentário enviado pelo teclado',
          'Comentário enviado pelo botão',
          'Comentário via Tab e Enter',
        ]);
        expect(controller.text, isEmpty);
      },
    );
  });
}
