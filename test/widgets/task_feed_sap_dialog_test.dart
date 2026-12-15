import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_cards_view.dart';

Task _buildTask({
  String tarefa =
      'TSD: Manutenção preventiva anual em transformador 230kV com ensaios de proteção',
}) {
  return Task(
    id: 'task-sap-1',
    status: 'PROG',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    coordenador: 'LEONARDO OLIVEIRA',
    locais: const ['SE TERESINA II (TSD)'],
    tipo: 'PMP',
    tarefa: tarefa,
    dataInicio: DateTime(2026, 8, 14),
    dataFim: DateTime(2026, 8, 16),
  );
}

List<NotaSAP> _buildNotas() {
  return [
    NotaSAP(
      id: 'n-1',
      nota: '100045678',
      tipo: 'NM',
      statusSistema: 'MSPR ORDA',
      statusUsuario: 'REGI',
      descricao: 'Vazamento leve no radiador lateral do transformador 04T3',
      localInstalacao: 'H-S-STSD-RB1K01-4TR1',
      sala: 'SALA RELÉS 02',
      ordem: '400098765',
      gpm: '210',
      centroTrabalhoResponsavel: 'MNSE.TSA',
      inicioDesejado: DateTime(2026, 8, 10),
      conclusaoDesejada: DateTime(2026, 8, 25),
    ),
    NotaSAP(
      id: 'n-2',
      nota: '100045679',
      tipo: 'NP',
      statusSistema: 'MSEN CONC',
      statusUsuario: 'CONC',
      descricao: 'Inspeção termográfica concluída',
      localInstalacao: 'H-S-STSD-RB1K02',
    ),
  ];
}

List<Ordem> _buildOrdens() {
  return [
    Ordem(
      id: 'o-1',
      ordem: '400098765',
      tipo: 'PREV',
      statusSistema: 'ABER MSPN',
      statusUsuario: 'EMAM',
      textoBreve: 'PREV_TR_CDST_04T3_A',
      denominacaoLocalInstalacao: '04T3.A - Transformador',
      denominacaoObjeto: 'TRAFO POTENCIA 230KV',
      localInstalacao: 'H-S-STSD-RB1K01-4TR1',
      sala: 'SALA COMANDO',
      local: 'SE TERESINA II',
      tolerancia: DateTime(2026, 8, 28),
      codigoSI: '00001299/26H',
      gpm: '210',
      inicioBase: DateTime(2026, 8, 14),
      fimBase: DateTime(2026, 8, 16),
    ),
    Ordem(
      id: 'o-2',
      ordem: '400098766',
      tipo: 'CORR',
      statusSistema: 'ENCE',
      statusUsuario: 'CONC',
      denominacaoObjeto: 'DISJUNTOR 230KV BAY 02',
      local: 'SE PIRIPIRI NORTE',
    ),
  ];
}

List<AT> _buildATs() {
  return [
    AT(
      id: 'at-1',
      autorzTrab: 'AT-2026-011',
      edificacao: 'H-S-SSBD',
      statusSistema: 'PREP ENCE',
      statusUsuario: 'CONC',
      textoBreve: 'Bloqueio e aterramento temporário do bay 04',
      localInstalacao: 'H-S-SSBD-RB4T03',
      cntrTrab: 'MNSE.FTZ',
      cen: 'HL8C',
      si: '00001299/26H',
      dataInicio: DateTime(2026, 8, 14),
      dataFim: DateTime(2026, 8, 15),
    ),
  ];
}

List<SI> _buildSIs() {
  return [
    SI(
      id: 'si-1',
      solicitacao: '00001299/26H',
      tipo: 'T5',
      statusSistema: 'CRI. PREP',
      statusUsuario: 'CRSI',
      textoBreve: 'Desligamento programado LT 230kV TSD/PPN',
      localInstalacao: 'H-S-STSD-LT01',
      criadoPor: 'CARLOS MENDES',
      cntrTrab: 'MNSE.TSA',
      cen: 'HF5C',
      atribAT: 'AT-2026-011',
      dataInicio: DateTime(2026, 8, 14),
      horaInicio: '08:00:00',
      dataFim: DateTime(2026, 8, 15),
      horaFim: '17:30:00',
    ),
  ];
}

Widget _wrapDialog({
  required ThemeData theme,
  required Widget dialog,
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
    home: Scaffold(body: Center(child: dialog)),
  );
}

void main() {
  group('TaskFeedSapLinksDialog (UI-ATIV-005 / TFDS)', () {
    testWidgets(
      'renderiza os 4 subdiálogos (Notas SAP, Ordens, ATs e SIs) com campos densos, contagens, expansão e callbacks de cópia',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1024, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final task = _buildTask();
        final copied = <(String, String)>[];
        void recordCopy(String value, String message) {
          copied.add((value, message));
        }

        // 1. Notas SAP
        await tester.pumpWidget(
          _wrapDialog(
            theme: TaskFlowTheme.light(),
            dialog: TaskFeedSapLinksDialog.notas(
              key: const ValueKey('dlg-notas'),
              notas: _buildNotas(),
              task: task,
              onCopy: recordCopy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Notas SAP Vinculadas'), findsOneWidget);
        expect(find.text('Tarefa: ${task.tarefa}'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sap-dialog-header-badges')),
          findsOneWidget,
        );
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Em aberto: 1 (50%)'), findsOneWidget);
        expect(find.text('Concluídas: 1 (50%)'), findsOneWidget);
        expect(find.text('Nota: 100045678'), findsOneWidget);
        expect(find.text('Nota: 100045679'), findsOneWidget);
        expect(find.text('Sala: SALA RELÉS 02'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sap-card-copy-nota-0')));
        await tester.pumpAndSettle();
        expect(copied.last, ('100045678', 'Nota copiada!'));
        expect(
          find.byKey(const ValueKey('sap-card-details-nota-0')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('sap-card-toggle-nota-0')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sap-card-details-nota-0')),
          findsOneWidget,
        );
        expect(find.text('MNSE.TSA'), findsOneWidget);
        expect(find.text('10/08/2026'), findsOneWidget);
        expect(find.text('25/08/2026'), findsOneWidget);

        // 2. Ordens
        await tester.pumpWidget(
          _wrapDialog(
            theme: TaskFlowTheme.dark(),
            dialog: TaskFeedSapLinksDialog.ordens(
              key: const ValueKey('dlg-ordens'),
              ordens: _buildOrdens(),
              task: task,
              onCopy: recordCopy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ordens Vinculadas'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sap-dialog-header-badges')),
          findsOneWidget,
        );
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Em aberto: 1 (50%)'), findsOneWidget);
        expect(find.text('Concluídas: 1 (50%)'), findsOneWidget);
        expect(find.text('Ordem: 400098765'), findsOneWidget);
        expect(find.text('Ordem: 400098766'), findsOneWidget);
        expect(find.text('DISJUNTOR 230KV BAY 02'), findsOneWidget);
        expect(find.text('SE PIRIPIRI NORTE'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sap-card-copy-ordem-0')));
        await tester.pumpAndSettle();
        expect(copied.last, ('400098765', 'Ordem copiada!'));

        await tester.tap(find.byKey(const ValueKey('sap-card-toggle-ordem-0')));
        await tester.pumpAndSettle();
        expect(find.text('04T3.A - Transformador'), findsOneWidget);
        expect(find.text('28/08/2026'), findsOneWidget);
        expect(find.text('14/08/2026'), findsOneWidget);
        expect(find.text('16/08/2026'), findsOneWidget);

        // 3. ATs
        await tester.pumpWidget(
          _wrapDialog(
            theme: TaskFlowTheme.axia(),
            dialog: TaskFeedSapLinksDialog.ats(
              key: const ValueKey('dlg-ats'),
              ats: _buildATs(),
              task: task,
              onCopy: recordCopy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ATs Vinculadas'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sap-dialog-header-badges')),
          findsNothing,
        );
        expect(find.text('AT: AT-2026-011'), findsOneWidget);
        expect(find.text('Status: PREP ENCE'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sap-card-copy-at-0')));
        await tester.pumpAndSettle();
        expect(copied.last, ('AT-2026-011', 'AT copiada!'));

        await tester.tap(find.byKey(const ValueKey('sap-card-toggle-at-0')));
        await tester.pumpAndSettle();
        expect(find.text('H-S-SSBD'), findsOneWidget);
        expect(find.text('MNSE.FTZ'), findsOneWidget);
        expect(find.text('14/08/2026'), findsOneWidget);
        expect(find.text('15/08/2026'), findsOneWidget);

        // 4. SIs
        await tester.pumpWidget(
          _wrapDialog(
            theme: TaskFlowTheme.light(),
            dialog: TaskFeedSapLinksDialog.sis(
              key: const ValueKey('dlg-sis'),
              sis: _buildSIs(),
              task: task,
              onCopy: recordCopy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('SIs Vinculadas'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sap-dialog-header-badges')),
          findsNothing,
        );
        expect(find.text('SI: 00001299/26H'), findsOneWidget);
        expect(
          find.text('Tipo: T5 · Início: 14/08/2026 08:00 · Fim: 15/08/2026 17:30'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('sap-card-copy-si-0')));
        await tester.pumpAndSettle();
        expect(copied.last, ('00001299/26H', 'SI copiada!'));

        await tester.tap(find.byKey(const ValueKey('sap-card-toggle-si-0')));
        await tester.pumpAndSettle();
        expect(find.text('CARLOS MENDES'), findsOneWidget);
        expect(find.text('08:00'), findsOneWidget);
        expect(find.text('17:30'), findsOneWidget);
        expect(find.text('AT-2026-011'), findsOneWidget);
      },
    );

    test(
      'garante contraste WCAG AA (>= 4.5:1) por pares reais em chips de Status Sistema e Status Usuário nos 3 temas',
      () {
        final themes = <(TFSemanticColors, bool)>[
          (TFSemanticColors.light(), false),
          (TFSemanticColors.dark(), true),
          (TFSemanticColors.axia(), false),
        ];

        for (final (semantic, isDark) in themes) {
          final headerBadges = TaskFeedSapLinksDialog.resolveHeaderBadgeColors(
            colors: semantic,
            isDark: isDark,
          );
          for (final entry in <(String, ({Color bg, Color fg, Color border}))>[
            ('total', headerBadges.total),
            ('emAberto', headerBadges.emAberto),
            ('concluidas', headerBadges.concluidas),
          ]) {
            final effectiveBg = Color.alphaBlend(entry.$2.bg, semantic.surface);
            final ratio = TaskFeedCard.contrastRatio(entry.$2.fg, effectiveBg);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste insuficiente ($ratio) no badge de cabeçalho "${entry.$1}" (dark=$isDark)',
            );
          }

          for (final statusSis in const [
            'MSPR ORDA',
            'MSPN',
            'MECE',
            'CONC',
            'ABER',
          ]) {
            final chip = TaskFeedSapLinksDialog.resolveStatusSistemaColors(
              statusSis,
              surface: semantic.surface,
              surfaceSecondary: semantic.surfaceSecondary,
              borderSubtle: semantic.borderSubtle,
              isDark: isDark,
            );
            final ratio = TaskFeedCard.contrastRatio(chip.fg, chip.bg);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste insuficiente ($ratio) em Status Sistema "$statusSis" (dark=$isDark)',
            );
          }
        }

        for (final statusUsu in const [
          'CONC',
          'CADU',
          'CAIM',
          'REGI',
          'EMAM',
          'ANLS',
          'OUTRO',
        ]) {
          final chip = TaskFeedSapLinksDialog.resolveStatusUsuarioColors(
            statusUsu,
          );
          final ratio = TaskFeedCard.contrastRatio(chip.fg, chip.bg);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason:
                'Contraste insuficiente ($ratio) em Status Usuário "$statusUsu"',
          );
        }
      },
    );

    testWidgets(
      'aplica tokens TFDS nos 3 temas (Claro, Escuro e AXIA) com foco aparente e nome acessível no botão Fechar',
      (tester) async {
        final task = _buildTask();
        final notas = _buildNotas();

        for (final entry in <String, ThemeData>{
          'claro': TaskFlowTheme.light(),
          'escuro': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        }.entries) {
          await tester.pumpWidget(
            _wrapDialog(
              theme: entry.value,
              dialog: TaskFeedSapLinksDialog.notas(
                key: ValueKey('theme-${entry.key}'),
                notas: notas,
                task: task,
                onCopy: (_, __) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'tema ${entry.key}');
          final ext = entry.value.extension<TaskFlowThemeExtension>()!;

          final dialog = tester.widget<Dialog>(
            find.byKey(const ValueKey('sap-dialog-notas')),
          );
          expect(dialog.backgroundColor, ext.colors.surface);
          expect(
            (dialog.shape as RoundedRectangleBorder).side.color,
            ext.colors.borderDefault,
          );

          // Verifica contraste real dos 3 badges efetivamente renderizados no cabeçalho
          for (final badgeKey in const [
            ValueKey('sap-dialog-badge-total'),
            ValueKey('sap-dialog-badge-open'),
            ValueKey('sap-dialog-badge-done'),
          ]) {
            final pillFinder = find.byKey(badgeKey);
            final pill = tester.widget<Container>(pillFinder);
            final pillBg = Color.alphaBlend(
              (pill.decoration! as BoxDecoration).color!,
              ext.colors.surface,
            );
            final pillText = tester.widget<Text>(
              find.descendant(of: pillFinder, matching: find.byType(Text)),
            );
            final ratio = TaskFeedCard.contrastRatio(
              pillText.style!.color!,
              pillBg,
            );
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason:
                  'Contraste renderizado insuficiente ($ratio) em $badgeKey no tema ${entry.key}',
            );
          }

          final closeFinder =
              find.byKey(const ValueKey('sap-dialog-close-button'));
          final closeButton = tester.widget<IconButton>(closeFinder);
          expect(closeButton.tooltip, 'Fechar diálogo');
          expect(
            closeButton.style?.side?.resolve({WidgetState.focused})?.color,
            ext.colors.borderFocus,
          );
          expect(
            closeButton.style?.overlayColor?.resolve({WidgetState.focused}),
            ext.colors.focus,
          );
        }
      },
    );

    testWidgets(
      'cópia por teclado não abre o card acidentalmente; expansão por teclado e fechamento por Esc/Fechar funcionam',
      (tester) async {
        final task = _buildTask();
        final notas = _buildNotas();
        final copied = <(String, String)>[];

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TaskFlowTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) => TaskFeedSapLinksDialog.notas(
                          notas: notas,
                          task: task,
                          onCopy: (v, m) => copied.add((v, m)),
                        ),
                      );
                    },
                    child: const Text('Abrir Notas'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Notas'));
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedSapLinksDialog), findsOneWidget);

        // Avança via Tab até o botão Copiar do primeiro card (Fechar -> Toggle -> Copiar)
        final copyFinder = find.byKey(const ValueKey('sap-card-copy-nota-0'));
        final copyIconFinder = find.descendant(
          of: copyFinder,
          matching: find.byType(Icon),
        );
        var focusedCopy = false;
        for (var i = 0; i < 6; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          if (Focus.of(tester.element(copyIconFinder)).hasPrimaryFocus) {
            focusedCopy = true;
            break;
          }
        }
        expect(focusedCopy, isTrue);

        // Enter no botão Copiar dispara cópia SEM expandir o card
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(copied, [('100045678', 'Nota copiada!')]);
        expect(
          find.byKey(const ValueKey('sap-card-details-nota-0')),
          findsNothing,
        );

        // Shift+Tab volta ao toggle do card e Enter expande os detalhes
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sap-card-details-nota-0')),
          findsOneWidget,
        );

        // Esc fecha o diálogo
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedSapLinksDialog), findsNothing);

        // Reabre e fecha pelo botão Fechar diálogo
        await tester.tap(find.text('Abrir Notas'));
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedSapLinksDialog), findsOneWidget);
        await tester.tap(find.byTooltip('Fechar diálogo'));
        await tester.pumpAndSettle();
        expect(find.byType(TaskFeedSapLinksDialog), findsNothing);
      },
    );

    testWidgets(
      'preserva área rolável e botão Fechar em 320x600 com TextScaler 1.25 e tarefa muito longa sem overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 600);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final longTask = _buildTask(
          tarefa:
              'Subestação Teresina II — Manutenção preventiva anual emergencial com ensaios completos de relés diferenciais, disjuntores 230kV e termografia geral de barramentos de alta tensão',
        );
        final manyNotas = List.generate(
          8,
          (i) => NotaSAP(
            id: 'n-$i',
            nota: '10000000${i + 1}',
            tipo: 'NM',
            statusSistema: i.isEven ? 'MSPR' : 'MSEN CONC',
            statusUsuario: i.isEven ? 'REGI' : 'CONC',
            descricao:
                'Descrição técnica extensa da nota ${i + 1} para validação em tela estreita',
            localInstalacao: 'H-S-STSD-RB1K0${i + 1}-4TR1',
            sala: 'SALA ${i + 1}',
            centroTrabalhoResponsavel: 'MNSE.TSA',
          ),
        );

        await tester.pumpWidget(
          _wrapDialog(
            theme: TaskFlowTheme.dark(),
            textScale: 1.25,
            dialog: TaskFeedSapLinksDialog.notas(
              notas: manyNotas,
              task: longTask,
              onCopy: (_, __) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Tooltip expõe o texto completo do subtítulo da tarefa sob maxLines/ellipsis
        expect(
          find.byTooltip('Tarefa: ${longTask.tarefa}'),
          findsOneWidget,
        );

        // Botão Fechar permanece visível dentro da janela 320x600
        final closeRect = tester.getRect(
          find.byKey(const ValueKey('sap-dialog-close-button')),
        );
        expect(closeRect.right, lessThanOrEqualTo(320));
        expect(closeRect.top, greaterThanOrEqualTo(0));

        // Lista preserva área rolável confortável mesmo com tarefa longa
        final listRect = tester.getRect(
          find.byKey(const ValueKey('sap-dialog-list')),
        );
        expect(listRect.height, greaterThanOrEqualTo(200));

        // Rola até o último item e expande sem overflow
        final lastToggle =
            find.byKey(const ValueKey('sap-card-toggle-nota-7'));
        await tester.scrollUntilVisible(
          lastToggle,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Nota: 100000008'), findsOneWidget);

        await tester.tap(lastToggle);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sap-card-details-nota-7')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
