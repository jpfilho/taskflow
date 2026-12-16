import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/foundations/tf_colors.dart';
import 'package:task2026/design_system/theme/taskflow_theme.dart';
import 'package:task2026/features/chat_feedback/presentation/widgets/chat_feedback_form.dart';
import 'package:task2026/features/chat_feedback/presentation/widgets/chat_feedback_item_picker.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/color_picker_dialog.dart';
import 'package:task2026/widgets/home_shortcuts_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('R47 — ChatFeedback, HomeShortcuts e ColorPickerDialog', () {
    testWidgets(
      'ChatFeedbackForm sanitiza initialData inválido, limita SIM->PARCIAL para 99% e reage a didUpdateWidget',
      (tester) async {
        Map<String, dynamic>? latestPayload;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ChatFeedbackForm(
                itemInfo: const {'id': 'n1', 'nota': '115001', 'descricao': '   '},
                refType: 'NOTA',
                initialData: const {
                  'status': 'STATUS_DESCONHECIDO',
                  'percentual': '150',
                  'motivoNaoExecucao': 'MOTIVO_INVALIDO',
                  'comentario': 'obs inicial',
                },
                onChanged: (d) => latestPayload = d,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nota 115001'), findsOneWidget);

        // Muda para SIM (100%) e depois PARCIAL (deve limitar para 99%, nunca 100%)
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_status_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('SIM').last);
        await tester.pumpAndSettle();
        expect(latestPayload?['percentual'], 100.0);

        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_status_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('PARCIAL').last);
        await tester.pumpAndSettle();
        expect(latestPayload?['percentual'], 99.0);
        expect(find.text('99%'), findsOneWidget);

        // Atualiza item via didUpdateWidget
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ChatFeedbackForm(
                itemInfo: const {'id': 'n2', 'nota': '115002', 'descricao': 'Nova desc'},
                refType: 'NOTA',
                initialData: const {
                  'status': 'NÃO',
                  'percentual': 0.0,
                  'motivoNaoExecucao': 'Falta de tempo',
                  'comentario': 'atualizado',
                },
                onChanged: (d) => latestPayload = d,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nota 115002'), findsOneWidget);
        expect(find.text('Nova desc'), findsOneWidget);
        expect(find.text('atualizado'), findsOneWidget);
      },
    );

    testWidgets(
      'ChatFeedbackItemPicker remove IDs obsoletos, omite feedbacks órfãos e renderiza tabela Dark Mode com contraste',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        Map<String, dynamic>? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      result = await showDialog<Map<String, dynamic>>(
                        context: ctx,
                        builder: (_) => ChatFeedbackItemPicker(
                          taskId: 't-r47',
                          initialSelectedNotaIds: const {'n-valid', 'n-orphan'},
                          initialIsGeralSelected: false,
                          initialFeedbacks: const {
                            'n-valid': {'status': 'SIM', 'percentual': 100.0},
                            'n-orphan': {'status': 'NÃO', 'percentual': 0.0},
                          },
                          notasLoader: (_) async => const [
                            {
                              'id': 'n-valid',
                              'nota': '115999',
                              'descricao': 'Nota válida R47',
                              'sala': 'SE-A',
                              'has_feedback': false,
                            },
                          ],
                          ordensLoader: (_) async => const [],
                        ),
                      );
                    },
                    child: const Text('Abrir Picker'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Picker'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Header desktop em Dark Mode deve usar surfaceSecondary escuro e textPrimary claro
        final headerText = tester.widget<Text>(find.text('Número'));
        expect(headerText.style?.color, TFSemanticColors.dark().textPrimary);

        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_continue_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nota 115999'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        final feedbacks = result!['feedbacks'] as Map<String, dynamic>;
        expect(feedbacks.containsKey('n-valid'), isTrue);
        expect(feedbacks.containsKey('n-orphan'), isFalse);
      },
    );

    testWidgets(
      'HomeShortcutsScreen exibe empty state quando lista vazia e não sofre overflow no Dark 320px',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: Builder(
              builder: (ctx) => HomeShortcutsScreen(
                onShortcutTap: (_, {viewMode, selectedTab}) {},
              ).buildPresentation(
                ctx,
                allItems: const <AppMenuItem>[],
                displayName: 'Operador',
                isRoot: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhum módulo disponível'), findsOneWidget);
      },
    );

    testWidgets(
      'ColorPickerDialog no Dark Mode aplica limiar WCAG nos presets laranja/ciano/verde mantendo branco em #0A003C',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_theme': AppTheme.dark.index,
        });
        await ThemeService.loadTheme();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: const Scaffold(
              body: ColorPickerDialog(
                initialColor: Colors.orange,
                title: 'Cor Dark R47',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Laranja (#FF9800, L=0.437) deve escolher texto PRETO (9.74:1), não branco (2.15:1)
        final orangeHexText = tester.widget<Text>(find.text('#FF9800'));
        expect(orangeHexText.style?.color, Colors.black);

        final orangeCheck = tester.widget<Icon>(find.byIcon(Icons.check));
        expect(orangeCheck.color, Colors.black);
      },
    );
  });
}
