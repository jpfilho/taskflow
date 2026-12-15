import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/features/warnings/data/models/task_warning.dart';
import 'package:task2026/features/warnings/presentation/widgets/warnings_detail_panel.dart';
import 'package:task2026/features/warnings/presentation/widgets/warnings_panel_launcher.dart';
import 'package:task2026/services/theme_service.dart';
import '../helpers/real_font_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final copiedTexts = <String>[];

  const consultaWarnings = [
    TaskWarning(
      taskId: 'fixture-warnings-001',
      warningCode: 'W1',
      severity: 'HIGH',
      message: 'Alerta fictício de status da vistoria.',
      fixHint: 'Conferir a programação e os dados da tarefa fictícia.',
      detailsJson: {
        'codigo_os_ficticio': 'OS-FICT-2026-099',
        'status_atual': 'PROG (Programada)',
      },
    ),
    TaskWarning(
      taskId: 'fixture-warnings-001',
      warningCode: 'W2',
      severity: 'MEDIUM',
      message: 'Alerta fictício de inconsistência de data.',
      fixHint: 'Conferir o período da vistoria fictícia.',
      detailsJson: {
        'periodo_previsto': '14/12/2026 a 18/12/2026',
        'equipe_ficticia': 'Equipe Norte Fictícia',
      },
    ),
  ];

  const extensiveTitle =
      'Vistoria preventiva fictícia completa do disjuntor auxiliar de média tensão na subestação Norte com inspeção termográfica, ensaios de relé de proteção e conferência documental de liberação';

  const multiWarnings = [
    TaskWarning(
      taskId: 'fixture-warnings-002',
      warningCode: 'W1',
      severity: 'HIGH',
      message: 'Primeiro alerta fictício de tarefa sem responsável confirmado.',
      fixHint: 'Vincule um executor fictício antes de liberar a execução.',
      detailsJson: {
        'codigo_referencia': 'REF-FICT-001',
        'unidade_ficticia': 'Subestação Norte - Bay 04',
      },
    ),
    TaskWarning(
      taskId: 'fixture-warnings-002',
      warningCode: 'W2',
      severity: 'MEDIUM',
      message: 'Segundo alerta fictício de janela operacional divergente.',
      fixHint: 'Alinhe o início previsto com o cronograma fictício da equipe.',
      detailsJson: {
        'janela_original': '15/12/2026 08:00 - 17:00',
      },
    ),
    TaskWarning(
      taskId: 'fixture-warnings-002',
      warningCode: 'W5',
      severity: 'LOW',
      message: 'Terceiro alerta fictício de status programado vencido.',
      fixHint: 'Reprograme a tarefa fictícia ou atualize o status final.',
      detailsJson: {
        'status_ficticio': 'PROG',
      },
    ),
  ];

  Future<void> setAppTheme(AppTheme theme) async {
    SharedPreferences.setMockInitialValues({'app_theme': theme.index});
    await ThemeService.loadTheme();
    expect(ThemeService.getCurrentTheme(), theme);
  }

  Finder buttonWithLabel(String label) {
    return find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
  }

  Finder selectableTextFinder(String value) {
    return find.byWidgetPredicate(
      (widget) => widget is SelectableText && widget.data == value,
    );
  }

  Future<List<String>> openViaLauncher(
    WidgetTester tester, {
    required AppTheme theme,
    required Size size,
    required double textScale,
    required String taskTarefaLabel,
    required List<TaskWarning> warnings,
    VoidCallback? onUpdateStatus,
    VoidCallback? onAdjustDates,
    VoidCallback? onSnooze,
  }) async {
    await setAppTheme(theme);
    await tester.runAsync(loadRealTestFonts);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final errors = <String>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details.exceptionAsString().split('\n').first);
    };
    try {
      final baseTheme = ThemeService.getThemeData(theme);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: baseTheme.copyWith(
            textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showWarningsPanel(
                    context: context,
                    taskTarefaLabel: taskTarefaLabel,
                    warnings: warnings,
                    onUpdateStatus: onUpdateStatus,
                    onAdjustDates: onAdjustDates,
                    onSnooze: onSnooze,
                  ),
                  child: const Text('Consultar alertas fictícios'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Consultar alertas fictícios'));
      await tester.pumpAndSettle();
      return errors;
    } finally {
      FlutterError.onError = previousOnError;
    }
  }

  setUp(() async {
    copiedTexts.clear();
    await setAppTheme(AppTheme.light);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>?;
            final text = args?['text']?.toString();
            if (text != null) {
              copiedTexts.add(text);
            }
            return null;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await setAppTheme(AppTheme.light);
  });

  group('UI-NOTIF-002 showWarningsPanel — fluxo real modal/drawer', () {
    for (final (label, size, textScale, expectSheet) in [
      ('320x640 a 200%', const Size(320, 640), 2.0, true),
      ('390x844 a 160%', const Size(390, 844), 1.6, true),
      ('Desktop 1440x900 a 100%', const Size(1440, 900), 1.0, false),
    ]) {
      testWidgets(
        'abre em consulta sem overflow, sem ações falsas, com leitura completa e fechamento após rolagem ($label)',
        (tester) async {
          final errors = await openViaLauncher(
            tester,
            theme: AppTheme.light,
            size: size,
            textScale: textScale,
            taskTarefaLabel:
                'Vistoria fictícia do disjuntor auxiliar na subestação Norte',
            warnings: consultaWarnings,
          );

          final panel = find.byType(WarningsDetailPanel);
          expect(panel, findsOneWidget);
          expect(find.text('Alertas da tarefa'), findsOneWidget);
          expect(
            selectableTextFinder(
              'Vistoria fictícia do disjuntor auxiliar na subestação Norte',
            ),
            findsOneWidget,
          );

          if (expectSheet) {
            expect(find.byType(DraggableScrollableSheet), findsOneWidget);
            final scrollView = tester.widget<SingleChildScrollView>(
              find.byType(SingleChildScrollView).first,
            );
            expect(scrollView.controller, isNotNull);
          } else {
            expect(find.byType(DraggableScrollableSheet), findsNothing);
          }

          // Modo consulta (sem callbacks) não exibe comandos de edição/snooze falsos.
          final fakeActions = find.descendant(
            of: panel,
            matching: find.textContaining(
              RegExp('Atualizar Status|Ajustar Datas|Ignorar este alerta'),
            ),
          );
          expect(fakeActions, findsNothing);

          // Primeira mensagem visível dentro da área rolável.
          final firstMessage = find.text(consultaWarnings.first.message);
          await tester.ensureVisible(firstMessage);
          await tester.pumpAndSettle();
          final messageRect = tester.getRect(firstMessage);
          final viewRect = tester.getRect(
            find.byType(SingleChildScrollView).first,
          );
          expect(messageRect.intersect(viewRect).isEmpty, isFalse);

          // Rola até o segundo alerta, dica e rodapé informativo.
          final secondMessage = find.text(consultaWarnings[1].message);
          await tester.ensureVisible(secondMessage);
          await tester.pumpAndSettle();
          final updatedViewRect = tester.getRect(
            find.byType(SingleChildScrollView).first,
          );
          expect(
            tester.getRect(secondMessage).intersect(updatedViewRect).isEmpty,
            isFalse,
          );

          final secondFixHint = find.text(consultaWarnings[1].fixHint);
          await tester.ensureVisible(secondFixHint);
          await tester.pumpAndSettle();
          expect(secondFixHint, findsOneWidget);

          final noOtherAlerts = find.text(
            'Não há outros alertas pendentes para esta tarefa.',
          );
          await tester.ensureVisible(noOtherAlerts);
          await tester.pumpAndSettle();
          expect(noOtherAlerts, findsOneWidget);

          // Após rolagem, o controle Fechar no cabeçalho continua acessível e fecha o modal.
          final closeButton = find.descendant(
            of: panel,
            matching: find.byTooltip('Fechar'),
          );
          expect(closeButton, findsOneWidget);
          final closeRect = tester.getRect(closeButton);
          expect(closeRect.top, greaterThanOrEqualTo(0));
          expect(closeRect.bottom, lessThanOrEqualTo(size.height));
          if (expectSheet) {
            expect(closeRect.width, greaterThanOrEqualTo(48));
            expect(closeRect.height, greaterThanOrEqualTo(48));
          }
          expect(closeButton.hitTestable(), findsOneWidget);

          await tester.tap(closeButton);
          await tester.pumpAndSettle();
          expect(panel, findsNothing);
          expect(errors, isEmpty, reason: errors.join('\n'));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'expande sheet via scrollController, colapsa/reexpande cards e lê descrição extensa com 3 alertas em 320x640 a 200%',
      (tester) async {
        final errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(320, 640),
          textScale: 2.0,
          taskTarefaLabel: extensiveTitle,
          warnings: multiWarnings,
        );

        final panel = find.byType(WarningsDetailPanel);
        expect(panel, findsOneWidget);
        expect(selectableTextFinder(extensiveTitle), findsOneWidget);

        final initialPanelHeight = tester.getRect(panel).height;
        final scrollFinder = find.byType(SingleChildScrollView).first;
        final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
        expect(scrollView.controller, isNotNull);

        // Arrastar para cima expande o DraggableScrollableSheet e, com arrasto adicional, rola o conteúdo.
        await tester.drag(scrollFinder, const Offset(0, -240));
        await tester.pumpAndSettle();
        final expandedPanelHeight = tester.getRect(panel).height;
        expect(expandedPanelHeight, greaterThan(initialPanelHeight));
        await tester.drag(scrollFinder, const Offset(0, -210));
        await tester.pumpAndSettle();
        expect(scrollView.controller!.offset, greaterThan(0));

        // Colapsa e reexpande o primeiro card via cabeçalho com alvo >= 48px.
        final w1Badge = find.text('W1');
        await tester.ensureVisible(w1Badge);
        await tester.pumpAndSettle();
        final cardHeader = find.ancestor(
          of: w1Badge,
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(cardHeader.first).height, greaterThanOrEqualTo(48));

        await tester.tap(w1Badge);
        await tester.pumpAndSettle();
        expect(find.text(multiWarnings.first.fixHint), findsNothing);

        await tester.tap(w1Badge);
        await tester.pumpAndSettle();
        expect(find.text(multiWarnings.first.fixHint), findsOneWidget);

        // Rola até o último alerta e detalhes.
        final thirdMessage = find.text(multiWarnings.last.message);
        await tester.ensureVisible(thirdMessage);
        await tester.pumpAndSettle();
        expect(thirdMessage, findsOneWidget);

        final thirdFixHint = find.text(multiWarnings.last.fixHint);
        await tester.ensureVisible(thirdFixHint);
        await tester.pumpAndSettle();
        expect(thirdFixHint, findsOneWidget);

        // Fecha pelo cabeçalho mesmo no fim da rolagem.
        final closeButton = find.descendant(
          of: panel,
          matching: find.byTooltip('Fechar'),
        );
        expect(closeButton.hitTestable(), findsOneWidget);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();
        expect(panel, findsNothing);

        expect(errors, isEmpty, reason: errors.join('\n'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'copiar dados relevantes pelo fluxo showWarningsPanel em 320x640 a 200% e 390x844 a 160%',
      (tester) async {
        for (final (size, textScale) in [
          (const Size(320, 640), 2.0),
          (const Size(390, 844), 1.6),
        ]) {
          copiedTexts.clear();
          final errors = await openViaLauncher(
            tester,
            theme: AppTheme.light,
            size: size,
            textScale: textScale,
            taskTarefaLabel: 'Vistoria fictícia com cópia de referência',
            warnings: consultaWarnings,
          );

          final copyButton = find.byTooltip('Copiar').first;
          await tester.ensureVisible(copyButton);
          await tester.pumpAndSettle();

          final copySize = tester.getSize(copyButton);
          expect(copySize.width, greaterThanOrEqualTo(48));
          expect(copySize.height, greaterThanOrEqualTo(48));

          await tester.tap(copyButton);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(copiedTexts, ['OS-FICT-2026-099']);
          expect(find.text('Copiado'), findsOneWidget);

          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          final closeButton = find.byTooltip('Fechar');
          expect(closeButton.hitTestable(), findsOneWidget);
          await tester.tap(closeButton);
          await tester.pumpAndSettle();

          expect(find.byType(WarningsDetailPanel), findsNothing);
          expect(errors, isEmpty, reason: errors.join('\n'));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'renderiza apenas callbacks fornecidos com spies individuais e sem gravação',
      (tester) async {
        // 1) Somente onUpdateStatus em 320x640 a 200%
        var updateCalls = 0;
        var errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(320, 640),
          textScale: 2.0,
          taskTarefaLabel: 'Tarefa fictícia somente status',
          warnings: consultaWarnings,
          onUpdateStatus: () => updateCalls++,
        );

        expect(find.text('Atualizar Status'), findsOneWidget);
        expect(find.text('Ajustar Datas'), findsNothing);
        expect(find.text('Ignorar este alerta (Snooze)'), findsNothing);

        final updateBtn = buttonWithLabel('Atualizar Status');
        await tester.ensureVisible(updateBtn);
        await tester.pumpAndSettle();
        expect(tester.getSize(updateBtn).height, greaterThanOrEqualTo(48));

        await tester.tap(updateBtn);
        await tester.pumpAndSettle();
        expect(updateCalls, 1);
        expect(copiedTexts, isEmpty);
        expect((await SharedPreferences.getInstance()).getKeys(), {'app_theme'});
        // Preserva contrato existente: caller controla o fechamento em onUpdateStatus.
        expect(find.byType(WarningsDetailPanel), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
        expect(find.byType(WarningsDetailPanel), findsNothing);
        expect(errors, isEmpty, reason: errors.join('\n'));

        // 2) Somente onAdjustDates em 390x844 a 160%
        var adjustCalls = 0;
        errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(390, 844),
          textScale: 1.6,
          taskTarefaLabel: 'Tarefa fictícia somente datas',
          warnings: consultaWarnings,
          onAdjustDates: () => adjustCalls++,
        );

        expect(find.text('Atualizar Status'), findsNothing);
        expect(find.text('Ajustar Datas'), findsOneWidget);
        expect(find.text('Ignorar este alerta (Snooze)'), findsNothing);

        final adjustBtn = buttonWithLabel('Ajustar Datas');
        await tester.ensureVisible(adjustBtn);
        await tester.pumpAndSettle();
        expect(tester.getSize(adjustBtn).height, greaterThanOrEqualTo(48));

        await tester.tap(adjustBtn);
        await tester.pumpAndSettle();
        expect(adjustCalls, 1);
        expect(copiedTexts, isEmpty);
        expect((await SharedPreferences.getInstance()).getKeys(), {'app_theme'});
        expect(find.byType(WarningsDetailPanel), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
        expect(find.byType(WarningsDetailPanel), findsNothing);
        expect(errors, isEmpty, reason: errors.join('\n'));

        // 3) Somente onSnooze em 390x844 a 160%
        var snoozeCalls = 0;
        errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(390, 844),
          textScale: 1.6,
          taskTarefaLabel: 'Tarefa fictícia somente snooze',
          warnings: consultaWarnings,
          onSnooze: () => snoozeCalls++,
        );

        expect(find.text('Atualizar Status'), findsNothing);
        expect(find.text('Ajustar Datas'), findsNothing);
        expect(find.text('Ignorar este alerta (Snooze)'), findsOneWidget);

        final snoozeBtn = buttonWithLabel('Ignorar este alerta (Snooze)');
        await tester.ensureVisible(snoozeBtn);
        await tester.pumpAndSettle();
        expect(tester.getSize(snoozeBtn).height, greaterThanOrEqualTo(48));

        await tester.tap(snoozeBtn);
        await tester.pumpAndSettle();
        expect(snoozeCalls, 1);
        expect(copiedTexts, isEmpty);
        expect((await SharedPreferences.getInstance()).getKeys(), {'app_theme'});
        // Preserva ciclo existente: onSnooze chama callback e fecha o painel.
        expect(find.byType(WarningsDetailPanel), findsNothing);
        expect(errors, isEmpty, reason: errors.join('\n'));
      },
    );

    testWidgets(
      'preserva todos os callbacks e ciclo de fechamento em 320x640 a 200% e desktop 1440x900',
      (tester) async {
        for (final (size, textScale, isClaroMobile) in [
          (const Size(320, 640), 2.0, true),
          (const Size(1440, 900), 1.0, false),
        ]) {
          var updateCalls = 0;
          var adjustCalls = 0;
          var snoozeCalls = 0;

          final errors = await openViaLauncher(
            tester,
            theme: AppTheme.light,
            size: size,
            textScale: textScale,
            taskTarefaLabel: 'Tarefa fictícia com ações completas',
            warnings: consultaWarnings,
            onUpdateStatus: () => updateCalls++,
            onAdjustDates: () => adjustCalls++,
            onSnooze: () => snoozeCalls++,
          );

          final updateBtn = buttonWithLabel('Atualizar Status');
          final adjustBtn = buttonWithLabel('Ajustar Datas');
          final snoozeBtn = buttonWithLabel('Ignorar este alerta (Snooze)');

          await tester.ensureVisible(updateBtn);
          await tester.pumpAndSettle();
          if (isClaroMobile) {
            expect(tester.getSize(updateBtn).height, greaterThanOrEqualTo(48));
          }
          await tester.tap(updateBtn);
          await tester.pumpAndSettle();
          expect(updateCalls, 1);
          expect(find.byType(WarningsDetailPanel), findsOneWidget);

          await tester.ensureVisible(adjustBtn);
          await tester.pumpAndSettle();
          if (isClaroMobile) {
            expect(tester.getSize(adjustBtn).height, greaterThanOrEqualTo(48));
          }
          await tester.tap(adjustBtn);
          await tester.pumpAndSettle();
          expect(adjustCalls, 1);
          expect(find.byType(WarningsDetailPanel), findsOneWidget);

          await tester.ensureVisible(snoozeBtn);
          await tester.pumpAndSettle();
          if (isClaroMobile) {
            expect(tester.getSize(snoozeBtn).height, greaterThanOrEqualTo(48));
          }
          await tester.tap(snoozeBtn);
          await tester.pumpAndSettle();
          expect(snoozeCalls, 1);
          expect(copiedTexts, isEmpty);
          expect(
            (await SharedPreferences.getInstance()).getKeys(),
            {'app_theme'},
          );
          expect(find.byType(WarningsDetailPanel), findsNothing);
          expect(errors, isEmpty, reason: errors.join('\n'));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'preserva regras de conflito W3/frota, lista vazia e demais aparências (AXIA e Escuro)',
      (tester) async {
        // Lista vazia não abre modal.
        var errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(390, 844),
          textScale: 1.0,
          taskTarefaLabel: 'Tarefa sem alertas',
          warnings: const [],
        );
        expect(find.byType(WarningsDetailPanel), findsNothing);
        expect(errors, isEmpty, reason: errors.join('\n'));

        // Conflitos W3 e FROTA continuam ocultando DADOS RELEVANTES no fluxo showWarningsPanel.
        const conflictWarnings = [
          TaskWarning(
            taskId: 'fixture-conflict-001',
            warningCode: 'W3',
            severity: 'HIGH',
            message: 'Conflito de executor fictício no período.',
            fixHint: 'Realoque o executor fictício.',
            detailsJson: {'campo_w3_oculto': 'Oculto W3'},
          ),
          TaskWarning(
            taskId: 'fixture-conflict-001',
            warningCode: 'W4_FROTA',
            severity: 'MEDIUM',
            message: 'Conflito de frota fictício identificado.',
            fixHint: 'Substitua o veículo fictício.',
            detailsJson: {'campo_frota_oculto': 'Oculto Frota'},
          ),
          TaskWarning(
            taskId: 'fixture-conflict-001',
            warningCode: 'W1',
            severity: 'LOW',
            message: 'Alerta W1 fictício com detalhe visível.',
            fixHint: 'Confira o campo fictício.',
            detailsJson: {'campo_visivel': 'Detalhe W1'},
          ),
        ];

        errors = await openViaLauncher(
          tester,
          theme: AppTheme.light,
          size: const Size(390, 844),
          textScale: 1.6,
          taskTarefaLabel: 'Tarefa fictícia de conflitos',
          warnings: conflictWarnings,
        );
        expect(find.text('Oculto W3'), findsNothing);
        expect(find.text('Oculto Frota'), findsNothing);
        final visibleDetail = selectableTextFinder('Detalhe W1');
        await tester.ensureVisible(visibleDetail);
        await tester.pumpAndSettle();
        expect(visibleDetail, findsOneWidget);
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
        expect(errors, isEmpty, reason: errors.join('\n'));

        // Demais aparências (AXIA e Escuro) preservam estilo original (AnimatedOpacity em detalhes).
        for (final theme in [AppTheme.axia, AppTheme.dark]) {
          errors = await openViaLauncher(
            tester,
            theme: theme,
            size: const Size(390, 844),
            textScale: 1.0,
            taskTarefaLabel: 'Tarefa fictícia tema alternativo',
            warnings: [consultaWarnings.first],
          );
          expect(find.byType(WarningsDetailPanel), findsOneWidget);
          expect(find.text('Atualizar Status'), findsNothing);
          expect(find.byType(AnimatedOpacity), findsWidgets);

          await tester.tap(find.byTooltip('Fechar'));
          await tester.pumpAndSettle();
          expect(find.byType(WarningsDetailPanel), findsNothing);
          expect(errors, isEmpty, reason: errors.join('\n'));
        }
      },
    );
  });
}
