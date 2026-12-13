import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/features/warnings/data/models/task_warning.dart';
import 'package:task2026/features/warnings/presentation/widgets/warnings_detail_panel.dart';
import 'package:task2026/services/theme_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final copiedTexts = <String>[];

  Future<void> setAppTheme(AppTheme theme) async {
    SharedPreferences.setMockInitialValues({'app_theme': theme.index});
    await ThemeService.loadTheme();
    expect(ThemeService.getCurrentTheme(), theme);
  }

  Future<void> pumpPanel(
    WidgetTester tester, {
    required AppTheme theme,
    required Size size,
    required List<TaskWarning> warnings,
    double textScale = 1.0,
    String taskTarefaLabel =
        'Manutenção preventiva subestação norte - OS 2026-0412',
    VoidCallback? onClose,
    VoidCallback? onUpdateStatus,
    VoidCallback? onAdjustDates,
    VoidCallback? onSnooze,
  }) async {
    await setAppTheme(theme);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService.getThemeData(theme),
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: WarningsDetailPanel(
                taskTarefaLabel: taskTarefaLabel,
                warnings: warnings,
                onClose: onClose,
                onUpdateStatus: onUpdateStatus,
                onAdjustDates: onAdjustDates,
                onSnooze: onSnooze,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder selectableTextFinder(String value) {
    return find.byWidgetPredicate(
      (widget) => widget is SelectableText && widget.data == value,
    );
  }

  Finder buttonWithLabel(String label) {
    return find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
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

  group('UI-NOTIF-002 WarningsDetailPanel — Claro móvel', () {
    testWidgets(
      'renderiza dados relevantes empilhados e badges longos sem overflow a 360px e 390px com texto 1,6x',
      (tester) async {
        const longWarningCode =
            'W5_STATUS_PROGRAMADA_COM_EXECUCAO_ULTRAPASSADA_ALERTA_LONGO';
        const warning = TaskWarning(
          taskId: 'task-claro-001',
          warningCode: longWarningCode,
          severity: 'HIGH',
          message: 'Status PROG com período de execução já encerrado.',
          fixHint:
              'Atualize o status para concluída ou reprograme o período de execução.',
          detailsJson: {
            'status_atual': 'PROG (Programada)',
            'data_prevista_termino':
                '12/12/2026 - Prazo excedido em 4 dias úteis',
            'responsavel_equipe': 'Equipe Manutenção Linha Norte',
          },
        );

        for (final size in const [Size(360, 800), Size(390, 844)]) {
          await pumpPanel(
            tester,
            theme: AppTheme.light,
            size: size,
            textScale: 1.6,
            warnings: const [warning],
            onClose: () {},
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Alertas da tarefa'), findsOneWidget);
          expect(find.text(longWarningCode), findsOneWidget);
          expect(find.text('Alta Prioridade'), findsOneWidget);
          expect(find.text('DADOS RELEVANTES'), findsOneWidget);
          expect(find.text('Status Atual'), findsOneWidget);
          expect(selectableTextFinder('PROG (Programada)'), findsOneWidget);

          final codeRect = tester.getRect(find.text(longWarningCode));
          final severityRect = tester.getRect(find.text('Alta Prioridade'));
          expect(codeRect.right, lessThanOrEqualTo(size.width));
          expect(severityRect.right, lessThanOrEqualTo(size.width));
          expect(severityRect.top, greaterThanOrEqualTo(codeRect.bottom));

          final labelRect = tester.getRect(find.text('Status Atual'));
          final valueRect = tester.getRect(
            selectableTextFinder('PROG (Programada)'),
          );
          expect(valueRect.top, greaterThanOrEqualTo(labelRect.bottom - 1.0));
          expect(labelRect.right, lessThanOrEqualTo(size.width));
          expect(valueRect.right, lessThanOrEqualTo(size.width));

          // Cópia sempre visível no Claro móvel (não depende de AnimatedOpacity/hover).
          expect(find.byType(AnimatedOpacity), findsNothing);
          expect(find.byTooltip('Copiar'), findsNWidgets(3));
        }
      },
    );

    testWidgets(
      'cópia visível e alcançável no touch (>= 48x48) envia valor ao Clipboard simulado',
      (tester) async {
        const warning = TaskWarning(
          taskId: 'task-claro-002',
          warningCode: 'W2',
          severity: 'MEDIUM',
          message: 'Período previsto diverge do planejado.',
          fixHint: 'Revise as datas de início e fim da tarefa.',
          detailsJson: {
            'codigo_referencia': 'REF-2026-CLARO-001',
            'status_atual': 'PROG',
          },
        );

        await pumpPanel(
          tester,
          theme: AppTheme.light,
          size: const Size(360, 800),
          textScale: 1.6,
          warnings: const [warning],
          onClose: () {},
        );

        final copyButtons = find.byTooltip('Copiar');
        expect(copyButtons, findsNWidgets(2));

        await tester.ensureVisible(copyButtons.first);
        await tester.pumpAndSettle();

        final copySize = tester.getSize(copyButtons.first);
        expect(copySize.width, greaterThanOrEqualTo(48));
        expect(copySize.height, greaterThanOrEqualTo(48));

        await tester.tap(copyButtons.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(copiedTexts, ['REF-2026-CLARO-001']);
        expect(find.text('Copiado'), findsOneWidget);

        // Permite encerramento limpo do timer do SnackBar.
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva expansão, ação de fechar e rodapé acessíveis com callbacks spy',
      (tester) async {
        var closeCalls = 0;
        var updateStatusCalls = 0;
        var adjustDatesCalls = 0;
        var snoozeCalls = 0;

        const warning = TaskWarning(
          taskId: 'task-claro-003',
          warningCode: 'W1',
          severity: 'LOW',
          message: 'Tarefa sem executor atribuído.',
          fixHint: 'Vincule pelo menos um executor para iniciar o plano.',
          detailsJson: {'equipe_prevista': 'Operação Sul'},
        );

        await pumpPanel(
          tester,
          theme: AppTheme.light,
          size: const Size(360, 800),
          textScale: 1.6,
          warnings: const [warning],
          onClose: () => closeCalls++,
          onUpdateStatus: () => updateStatusCalls++,
          onAdjustDates: () => adjustDatesCalls++,
          onSnooze: () => snoozeCalls++,
        );

        expect(tester.takeException(), isNull);

        // Expansão / colapso do card
        expect(find.text('COMO RESOLVER'), findsOneWidget);
        await tester.tap(find.text('W1'));
        await tester.pumpAndSettle();
        expect(find.text('COMO RESOLVER'), findsNothing);
        expect(find.byIcon(Icons.expand_more), findsOneWidget);

        await tester.tap(find.text('W1'));
        await tester.pumpAndSettle();
        expect(find.text('COMO RESOLVER'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);

        // Fechar no cabeçalho com alvo >= 48x48
        final closeButton = find.byTooltip('Fechar');
        expect(closeButton, findsOneWidget);
        final closeSize = tester.getSize(closeButton);
        expect(closeSize.width, greaterThanOrEqualTo(48));
        expect(closeSize.height, greaterThanOrEqualTo(48));

        await tester.tap(closeButton);
        await tester.pump();
        expect(closeCalls, 1);

        // Ações do rodapé com altura >= 48 e callbacks preservados
        final updateBtn = buttonWithLabel('Atualizar Status');
        final datesBtn = buttonWithLabel('Ajustar Datas');
        final snoozeBtn = buttonWithLabel('Ignorar este alerta (Snooze)');

        expect(tester.getSize(updateBtn).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(datesBtn).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(snoozeBtn).height, greaterThanOrEqualTo(48));

        await tester.tap(updateBtn);
        await tester.pump();
        expect(updateStatusCalls, 1);
        expect(closeCalls, 1);

        await tester.tap(datesBtn);
        await tester.pump();
        expect(adjustDatesCalls, 1);
        expect(closeCalls, 1);

        await tester.tap(snoozeBtn);
        await tester.pump();
        expect(snoozeCalls, 1);
        expect(closeCalls, 2);
      },
    );

    testWidgets(
      'preserva severidades, mensagens W1-W5 e ocultação de dados relevantes para conflitos W3 e frota',
      (tester) async {
        const warnings = [
          TaskWarning(
            taskId: 'task-claro-004',
            warningCode: 'W1',
            severity: 'LOW',
            message: 'Regra W1 sem executor.',
            fixHint: 'Atribua executor.',
            detailsJson: {'campo_visivel': 'Valor W1'},
          ),
          TaskWarning(
            taskId: 'task-claro-004',
            warningCode: 'W3',
            severity: 'HIGH',
            message: 'Conflito de executor no período.',
            fixHint: 'Realoque o executor.',
            detailsJson: {'conflito_oculto': 'Nao exibir W3'},
          ),
          TaskWarning(
            taskId: 'task-claro-004',
            warningCode: 'W4_FROTA',
            severity: 'MEDIUM',
            message: 'Conflito de frota identificado.',
            fixHint: 'Troque o veículo alocado.',
            detailsJson: {'frota_oculta': 'Nao exibir Frota'},
          ),
        ];

        await pumpPanel(
          tester,
          theme: AppTheme.light,
          size: const Size(390, 844),
          textScale: 1.0,
          warnings: warnings,
          onClose: () {},
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Baixa'), findsOneWidget);
        expect(find.text('Alta Prioridade'), findsOneWidget);
        expect(find.text('Média'), findsOneWidget);

        expect(find.text('Campo Visivel'), findsOneWidget);
        expect(selectableTextFinder('Valor W1'), findsOneWidget);

        // Conflitos W3 e frota continuam sem bloco DADOS RELEVANTES
        expect(find.text('Conflito Oculto'), findsNothing);
        expect(selectableTextFinder('Nao exibir W3'), findsNothing);
        expect(find.text('Frota Oculta'), findsNothing);
        expect(selectableTextFinder('Nao exibir Frota'), findsNothing);
      },
    );

    testWidgets(
      'preserva comportamento desktop Claro (> 480px), AXIA móvel e Escuro móvel sem inferir tema por cor',
      (tester) async {
        const warning = TaskWarning(
          taskId: 'task-claro-005',
          warningCode: 'W2',
          severity: 'MEDIUM',
          message: 'Datas desalinhadas.',
          fixHint: 'Ajuste o cronograma.',
          detailsJson: {'status_atual': 'PROG'},
        );

        // 1. Limite superior do recorte Claro móvel (480px) -> ativo
        await pumpPanel(
          tester,
          theme: AppTheme.light,
          size: const Size(480, 800),
          warnings: const [warning],
          onClose: () {},
        );
        expect(find.byType(AnimatedOpacity), findsNothing);

        // 2. Acima de 480px no Claro (desktop/tablet) -> preserva comportamento desktop com hover
        await pumpPanel(
          tester,
          theme: AppTheme.light,
          size: const Size(481, 800),
          warnings: const [warning],
          onClose: () {},
        );
        final desktopOpacity = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(desktopOpacity.opacity, 0.0);

        // 3. AXIA em viewport móvel (mesmo sendo Brightness.light) -> preserva layout original
        await pumpPanel(
          tester,
          theme: AppTheme.axia,
          size: const Size(360, 800),
          warnings: const [warning],
          onClose: () {},
        );
        final axiaOpacity = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(axiaOpacity.opacity, 0.0);

        // 4. Escuro em viewport móvel -> preserva layout original
        await pumpPanel(
          tester,
          theme: AppTheme.dark,
          size: const Size(360, 800),
          warnings: const [warning],
          onClose: () {},
        );
        final darkOpacity = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(darkOpacity.opacity, 0.0);
      },
    );
  });
}
