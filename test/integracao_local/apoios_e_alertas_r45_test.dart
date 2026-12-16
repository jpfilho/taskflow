import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_colors.dart';
import 'package:task2026/design_system/theme/taskflow_theme.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/central_apoios_view.dart';
import 'package:task2026/features/warnings/data/models/task_warning.dart';
import 'package:task2026/features/warnings/presentation/widgets/warnings_detail_panel.dart';
import 'package:task2026/services/theme_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('R45 — CentralApoiosView & WarningsDetailPanel', () {
    testWidgets(
      'WarningsDetailPanel no Dark Mode usa fundo escuro legível para MEDIUM e LOW sem overflow em 320px @ 2.0x',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();

        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: WarningsDetailPanel(
                taskTarefaLabel: 'Inspeção subestação norte - OS R45',
                debugTaskId: 'task-r45',
                debugTaskStatus: 'PROG',
                warnings: const [
                  TaskWarning(
                    taskId: 'task-r45',
                    warningCode: 'W2_SUPERLONGO_AVISO_OPERACIONAL',
                    severity: 'MEDIUM',
                    message: 'Alerta médio com fixHint vazio no Dark Mode',
                    fixHint: '   ',
                    detailsJson: {
                      'campo_preenchido': 'valor ok',
                      'campo_vazio': '   ',
                    },
                  ),
                  TaskWarning(
                    taskId: 'task-r45',
                    warningCode: 'W4_ATRASO_MODERADO',
                    severity: 'LOW',
                    message: 'Alerta baixo sem fundo creme claro no Dark Mode',
                    fixHint: 'Revisar janela operacional.',
                  ),
                ],
                onClose: () {},
                onUpdateStatus: () {},
                onAdjustDates: () {},
                onSnooze: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('COMO RESOLVER'), findsOneWidget);
        // Campo vazio não deve exibir botão Copiar.
        expect(find.byTooltip('Copiar'), findsOneWidget);

        // No Dark Mode, o card MEDIUM não pode usar fundo creme claro (~0xFFFFF3E0).
        final mediumMessage = find.text(
          'Alerta médio com fixHint vazio no Dark Mode',
        );
        final cardContainer = tester.widget<Container>(
          find
              .ancestor(of: mediumMessage, matching: find.byType(Container))
              .first,
        );
        final decoration = cardContainer.decoration! as BoxDecoration;
        expect(
          decoration.color,
          TFSemanticColors.dark().warningBackground,
        );
        expect(decoration.color!.computeLuminance(), lessThan(0.2));
      },
    );

    testWidgets(
      'WarningsDetailPanel no tema AXIA a 320px @ 2.0x não sofre overflow nos badges do cabeçalho',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.axia.index,
        });
        await ThemeService.loadTheme();

        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.axia(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: WarningsDetailPanel(
                taskTarefaLabel: 'Manutenção LT AXIA 230kV',
                warnings: const [
                  TaskWarning(
                    taskId: 'task-axia',
                    warningCode: 'W1_PRAZO_CRITICO_LONG_LABEL',
                    severity: 'HIGH',
                    message: 'Prazo crítico próximo ao vencimento',
                    fixHint: 'Antecipar reprogramação.',
                  ),
                ],
                onClose: () {},
                onSnooze: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Alta Prioridade'), findsOneWidget);
      },
    );

    testWidgets(
      'CentralApoiosView no Dark Mode 320px @ 2.0x com modo demo DEV renderiza cards sem overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();

        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final ctrl = TaskApoioUiController();
        await ctrl.ativarModoDemonstracaoDev();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(1.8),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: CentralApoiosView(
                controller: ctrl,
                usuarioAtualId: 'demo-user-frota',
                usuarioAtualNome: 'Gestor Frota',
                divisaoAtualId: 'demo-div-frota',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('MODO DEMONSTRAÇÃO (DEV)'), findsOneWidget);

        // Trocar para controller protegido em didUpdateWidget limpa e exibe banner protegido.
        final protectedCtrl = TaskApoioUiController(
          disponibilidadeInicial:
              TaskApoioDisponibilidadeEstado.autenticacaoPendente,
        );
        addTearDown(protectedCtrl.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(1.8),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: CentralApoiosView(
                controller: protectedCtrl,
                usuarioAtualId: 'demo-user-frota',
                usuarioAtualNome: 'Gestor Frota',
                divisaoAtualId: 'demo-div-frota',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('Apoios Operacionais protegidos'),
          findsOneWidget,
        );
      },
    );
  });
}
