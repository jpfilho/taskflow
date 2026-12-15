import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_cards_view.dart';

Task _buildSampleTask({
  String id = 'feed-task-1',
  String status = 'ANDA',
  String tarefa =
      'TSD: Manutenção preventiva anual em disjuntor 230kV com ensaio de resistência de contato e termografia',
  String coordenador = 'LEONARDO OLIVEIRA SANTOS FILHO',
  List<String> executores = const [
    'CARLOS EDUARDO MENDES',
    'MARIA FERNANDA COSTA',
  ],
  List<String> locais = const [
    'SE TERESINA II (TSD)',
    'SE PIRIPIRI NORTE (PPN)',
  ],
  String frota = 'CAMINHÃO MUNCK ABC-1234',
  String tipo = 'PMP',
  String? ordem = '400123456',
  String? observacoes =
      'Confirmar desligamento programado com o centro de operação regional antes do deslocamento da equipe.',
  String? parentId,
}) {
  return Task(
    id: id,
    status: status,
    regional: 'PI',
    divisao: 'NEPTRFMT',
    coordenador: coordenador,
    executores: executores,
    locais: locais,
    frota: frota,
    tipo: tipo,
    ordem: ordem,
    tarefa: tarefa,
    observacoes: observacoes,
    parentId: parentId,
    dataInicio: DateTime(2026, 8, 13),
    dataFim: DateTime(2026, 8, 15),
  );
}

Widget _wrapCard({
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
  group('TaskFeedCard (UI-ATIV-005 / TFDS)', () {
    testWidgets(
      'aplica tokens TFDS nos temas Claro, Escuro e AXIA preservando ordem de mídia, ações, metadados e comentários',
      (tester) async {
        final task = _buildSampleTask();
        final themes = <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          await tester.pumpWidget(
            _wrapCard(
              theme: entry.value,
              child: TaskFeedCard(
                task: task,
                statusLabel: 'Em Andamento',
                statusColor: Colors.yellow[600]!,
                tipoDescricao: 'Manutenção Preventiva',
                likeCount: 12,
                extraMetadata: const [
                  TaskFeedMetadataItem(
                    label: 'Frota',
                    value: 'CAMINHÃO MUNCK ABC-1234',
                  ),
                  TaskFeedMetadataItem(label: 'Nota', value: '2'),
                  TaskFeedMetadataItem(label: 'Ordem', value: '400123456'),
                  TaskFeedMetadataItem(label: 'AT', value: '1'),
                  TaskFeedMetadataItem(value: 'SI-2026-0091'),
                ],
                media: const SizedBox(
                  key: ValueKey('slot-media'),
                  height: 160,
                  child: ColoredBox(color: Colors.blueGrey),
                ),
                actions: const Padding(
                  key: ValueKey('slot-actions'),
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.favorite_border),
                      SizedBox(width: 16),
                      Icon(Icons.comment_outlined),
                      SizedBox(width: 16),
                      Icon(Icons.share_outlined),
                    ],
                  ),
                ),
                comments: const Padding(
                  key: ValueKey('slot-comments'),
                  padding: EdgeInsets.all(12),
                  child: Text('Comentário de teste'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'tema ${entry.key}');

          final ext = entry.value.extension<TaskFlowThemeExtension>()!;
          final cardMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(TaskFeedCard),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(cardMaterial.type, MaterialType.canvas, reason: 'tema ${entry.key}');
          expect(cardMaterial.color, ext.colors.surface, reason: 'tema ${entry.key}');

          final shape = cardMaterial.shape as RoundedRectangleBorder;
          expect(
            shape.side.color,
            ext.colors.borderDefault,
            reason: 'tema ${entry.key}',
          );

          expect(find.text(task.tarefa), findsOneWidget);
          expect(find.text(task.coordenador), findsOneWidget);
          expect(find.text('Em Andamento'), findsOneWidget);
          expect(find.text('12 curtidas'), findsOneWidget);
          expect(
            find.text('CARLOS EDUARDO MENDES, MARIA FERNANDA COSTA'),
            findsOneWidget,
          );
          expect(find.text(task.observacoes!), findsOneWidget);
          expect(
            find.text('SE TERESINA II (TSD), SE PIRIPIRI NORTE (PPN)'),
            findsOneWidget,
          );
          expect(find.text('Manutenção Preventiva'), findsOneWidget);
          expect(find.text('Frota: CAMINHÃO MUNCK ABC-1234'), findsOneWidget);
          expect(find.text('Nota: 2'), findsOneWidget);
          expect(find.text('Ordem: 400123456'), findsOneWidget);
          expect(find.text('AT: 1'), findsOneWidget);
          expect(find.text('SI-2026-0091'), findsOneWidget);

          final dividers = tester.widgetList<Divider>(
            find.descendant(
              of: find.byType(TaskFeedCard),
              matching: find.byType(Divider),
            ),
          );
          expect(dividers.length, greaterThanOrEqualTo(2));
          for (final d in dividers) {
            expect(d.color, ext.colors.borderSubtle);
          }

          // Preserva hierarquia vertical: cabeçalho -> mídia -> ações -> corpo -> comentários
          final headerRect = tester.getRect(find.text(task.tarefa));
          final mediaRect = tester.getRect(find.byKey(const ValueKey('slot-media')));
          final actionsRect =
              tester.getRect(find.byKey(const ValueKey('slot-actions')));
          final obsRect = tester.getRect(find.text(task.observacoes!));
          final commentsRect =
              tester.getRect(find.byKey(const ValueKey('slot-comments')));

          expect(headerRect.bottom, lessThanOrEqualTo(mediaRect.top));
          expect(mediaRect.bottom, lessThanOrEqualTo(actionsRect.top));
          expect(actionsRect.bottom, lessThanOrEqualTo(obsRect.top));
          expect(obsRect.bottom, lessThanOrEqualTo(commentsRect.top));
        }
      },
    );

    testWidgets(
      'preserva estados com e sem observações sem espaços ou placeholders artificiais',
      (tester) async {
        final taskWithoutObs = _buildSampleTask(
          id: 'feed-no-obs',
          observacoes: '   ',
          executores: const [],
        );

        await tester.pumpWidget(
          _wrapCard(
            theme: TaskFlowTheme.light(),
            child: TaskFeedCard(
              task: taskWithoutObs,
              statusLabel: 'Concluído',
              statusColor: Colors.green[600]!,
              tipoDescricao: 'Inspeção',
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Concluído'), findsOneWidget);
        expect(find.text('Inspeção'), findsOneWidget);
        // Apenas a divisória pós-cabeçalho (sem narrativa acima dos metadados e sem comentários)
        final dividers = find.descendant(
          of: find.byType(TaskFeedCard),
          matching: find.byType(Divider),
        );
        expect(dividers, findsOneWidget);
      },
    );

    test(
      'garante contraste WCAG AA (>= 4.5:1) para cores de status configuradas em Claro, Escuro e AXIA',
      () {
        final configuredColors = <Color>[
          Colors.yellow[600]!,
          Colors.green[600]!,
          Colors.blue[600]!,
          Colors.grey[600]!,
          const Color(0xFFE2E8F0),
          const Color(0xFF0A003C),
        ];

        final surfaces = <(TFSemanticColors, bool)>[
          (TFSemanticColors.light(), false),
          (TFSemanticColors.dark(), true),
          (TFSemanticColors.axia(), false),
        ];

        for (final (semantic, isDark) in surfaces) {
          for (final statusColor in configuredColors) {
            final bg = Color.alphaBlend(
              statusColor.withValues(alpha: isDark ? 0.24 : 0.14),
              semantic.surface,
            );
            final fg = TaskFeedCard.resolveAccessibleStatusForeground(
              statusColor,
              bg,
              semantic.textPrimary,
            );
            final ratio = TaskFeedCard.contrastRatio(fg, bg);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste insuficiente ($ratio) para $statusColor em fundo $bg',
            );
          }
        }
      },
    );

    testWidgets(
      'suporta cabeçalhos longos, espaço estreito (320px) e escala 1.25 sem overflow',
      (tester) async {
        final longTask = _buildSampleTask(
          id: 'feed-narrow',
          tarefa:
              'Subestação Teresina II — Substituição emergencial de transformador de corrente de alta tensão 230kV com testes completos de relé diferencial',
          coordenador:
              'COORDENADOR RESPONSÁVEL DE OPERAÇÃO E MANUTENÇÃO REGIONAL NORDESTE',
          locais: const [
            'SE TERESINA II (TSD) — PÁTIO 230KV',
            'SE PIRIPIRI NORTE (PPN) — BAY 04',
          ],
        );

        await tester.pumpWidget(
          _wrapCard(
            theme: TaskFlowTheme.dark(),
            width: 320,
            textScale: 1.25,
            child: TaskFeedCard(
              task: longTask,
              isMobile: true,
              statusLabel: 'Aguardando Liberação Operacional',
              statusColor: Colors.yellow[600]!,
              tipoDescricao: 'Manutenção Corretiva Emergencial',
              extraMetadata: const [
                TaskFeedMetadataItem(
                  label: 'Frota',
                  value: 'CAMINHÃO GUINDAUTO 18T PLACA XYZ-9876',
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final coordRect = tester.getRect(find.text(longTask.coordenador));
        final statusRect =
            tester.getRect(find.text('Aguardando Liberação Operacional'));
        expect(statusRect.top, greaterThanOrEqualTo(coordRect.bottom - 1));
      },
    );

    testWidgets(
      'respeita densidade TFDS (comfortable vs dense)',
      (tester) async {
        final task = _buildSampleTask(id: 'feed-density', observacoes: null);

        await tester.pumpWidget(
          _wrapCard(
            theme: TaskFlowTheme.light(
              customExtension: TaskFlowThemeExtension.light(
                customDensity: TFDensity.comfortable(),
              ),
            ),
            child: TaskFeedCard(
              task: task,
              statusLabel: 'Programado',
              statusColor: Colors.blue[600]!,
              tipoDescricao: 'Preventiva',
            ),
          ),
        );
        await tester.pumpAndSettle();
        final comfortableHeight =
            tester.getSize(find.byType(TaskFeedCard)).height;

        await tester.pumpWidget(
          _wrapCard(
            theme: TaskFlowTheme.light(
              customExtension: TaskFlowThemeExtension.light(
                customDensity: TFDensity.dense(),
              ),
            ),
            child: TaskFeedCard(
              task: task,
              statusLabel: 'Programado',
              statusColor: Colors.blue[600]!,
              tipoDescricao: 'Preventiva',
            ),
          ),
        );
        await tester.pumpAndSettle();
        final denseHeight = tester.getSize(find.byType(TaskFeedCard)).height;

        expect(denseHeight, lessThan(comfortableHeight));
      },
    );

    testWidgets(
      'expõe foco aparente no menu do cabeçalho e preserva callbacks de ações',
      (tester) async {
        var edited = false;
        var duplicated = false;
        var createdSubtask = false;
        var deleted = false;

        final theme = TaskFlowTheme.axia();
        final ext = theme.extension<TaskFlowThemeExtension>()!;
        final mainTask = _buildSampleTask(id: 'feed-focus-main');

        await tester.pumpWidget(
          _wrapCard(
            theme: theme,
            child: TaskFeedCard(
              task: mainTask,
              statusLabel: 'Programado',
              statusColor: Colors.blue[600]!,
              tipoDescricao: 'Preventiva',
              onEdit: () => edited = true,
              onDuplicate: () => duplicated = true,
              onCreateSubtask: () => createdSubtask = true,
              onDelete: () => deleted = true,
            ),
          ),
        );

        // Navegação por teclado foca o menu de ações com borda/overlay TFDS de foco
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        final menuFinder =
            find.byKey(ValueKey('task-feed-card-menu-${mainTask.id}'));
        final menuButton = tester.widget<PopupMenuButton<String>>(menuFinder);
        final style = menuButton.style!;
        final focusedSide = style.side?.resolve({WidgetState.focused});
        final focusedOverlay =
            style.overlayColor?.resolve({WidgetState.focused});
        expect(focusedSide?.color, ext.colors.borderFocus);
        expect(focusedSide?.width, ext.borders.widthFocus);
        expect(focusedOverlay, ext.colors.focus);

        final focusNode = FocusManager.instance.primaryFocus;
        expect(focusNode, isNotNull);

        // Valida itens e callbacks do menu para tarefa principal
        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        expect(edited, isTrue);

        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicar'));
        await tester.pumpAndSettle();
        expect(duplicated, isTrue);

        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inserir Subtarefa'));
        await tester.pumpAndSettle();
        expect(createdSubtask, isTrue);

        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Excluir'));
        await tester.pumpAndSettle();
        expect(deleted, isTrue);

        // Subtarefa não deve exibir "Inserir Subtarefa"
        final subTask = _buildSampleTask(
          id: 'feed-focus-sub',
          parentId: 'feed-focus-main',
        );
        await tester.pumpWidget(
          _wrapCard(
            theme: theme,
            child: TaskFeedCard(
              task: subTask,
              statusLabel: 'Concluído',
              statusColor: Colors.green[600]!,
              tipoDescricao: 'Preventiva',
            ),
          ),
        );
        await tester.tap(
          find.byKey(ValueKey('task-feed-card-menu-${subTask.id}')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Inserir Subtarefa'), findsNothing);
      },
    );
  });
}
