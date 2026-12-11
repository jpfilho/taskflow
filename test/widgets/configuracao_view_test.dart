import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/providers/theme_provider.dart';
import 'package:task2026/widgets/color_picker_dialog.dart';
import 'package:task2026/widgets/configuracao_view.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Subetapa 1B — ConfiguracaoView e ColorPickerDialog', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'ConfiguracaoView renderiza sem overflow em 1920, 1440 e 1366 no tema ${entry.key}',
        (tester) async {
          final themeProvider = ThemeProvider();
          for (final size in const [
            Size(1920, 1080),
            Size(1440, 900),
            Size(1366, 768),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              MaterialApp(
                theme: entry.value,
                home: ConfiguracaoView(themeProvider: themeProvider),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Configurações'), findsOneWidget);
            expect(find.text('Tema do Aplicativo'), findsOneWidget);
            expect(find.text('Densidade da Interface'), findsOneWidget);
            expect(find.text('Cores Personalizadas'), findsOneWidget);
            expect(find.text('BÁSICOS'), findsOneWidget);
          }
        },
      );

      testWidgets(
        'ConfiguracaoView abre modais de Tema, Densidade e Cores no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final themeProvider = ThemeProvider();
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: ConfiguracaoView(themeProvider: themeProvider),
            ),
          );
          await tester.pumpAndSettle();

          // Modal de Tema
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsOneWidget);
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();

          // Modal de Densidade
          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsOneWidget);
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();

          // Modal de Cores Personalizadas
          await tester.tap(find.text('Cores Personalizadas'));
          await tester.pumpAndSettle();
          expect(find.text('AppBar / HeaderBar'), findsOneWidget);
          expect(find.text('Sidebar'), findsOneWidget);
          expect(find.text('Footbar'), findsOneWidget);
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'ColorPickerDialog renderiza e retorna cor selecionada no tema ${entry.key}',
        (tester) async {
          Color? chosen;
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () async {
                      chosen = await showDialog<Color>(
                        context: context,
                        builder: (_) => const ColorPickerDialog(
                          initialColor: Color(0xFF1E3A5F),
                          title: 'Selecionar Cor',
                        ),
                      );
                    },
                    child: const Text('Abrir Picker'),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Abrir Picker'));
          await tester.pumpAndSettle();

          expect(find.text('Selecionar Cor'), findsOneWidget);
          expect(find.text('#1E3A5F'), findsOneWidget);
          expect(find.text('Cores Rápidas'), findsOneWidget);

          await tester.tap(find.text('Confirmar'));
          await tester.pumpAndSettle();

          expect(chosen, equals(const Color(0xFF1E3A5F)));
        },
      );
    }
  });
}
