import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/common/task_table_column_picker_dialog.dart';

void main() {
  Future<void> resetMockPrefs({
    AppTheme theme = AppTheme.light,
    List<String>? visibleColumns,
    String activePresetId = 'all',
    String customPresetsJson = '[]',
  }) async {
    SharedPreferences.setMockInitialValues({
      'app_theme': theme.index,
      'taskflow_table_visible_columns_v1': visibleColumns ??
          TaskTableColumn.values.map((c) => c.id).toList(),
      'taskflow_table_active_preset_v1': activePresetId,
      'taskflow_table_custom_presets_v1': customPresetsJson,
      'taskflow_table_apoios_migrated_v1': true,
    });
    await ThemeService.loadTheme();
    await TaskTableColumnService.instance.loadColumns();
  }

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> openPickerDialog(
    WidgetTester tester, {
    required AppTheme theme,
    required Size viewport,
    double textScale = 1.0,
    ValueNotifier<EdgeInsets>? viewInsetsNotifier,
    bool isMobile = false,
    void Function(bool? result)? onResult,
  }) async {
    setViewport(tester, viewport);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService.getThemeData(theme),
        builder: (context, child) {
          final data = MediaQuery.of(context);
          if (viewInsetsNotifier == null) {
            return MediaQuery(
              data: data.copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            );
          }
          return ValueListenableBuilder<EdgeInsets>(
            valueListenable: viewInsetsNotifier,
            builder: (context, insets, innerChild) {
              return MediaQuery(
                data: data.copyWith(
                  textScaler: TextScaler.linear(textScale),
                  viewInsets: insets,
                ),
                child: innerChild!,
              );
            },
            child: child,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final res = await TaskTableColumnPickerDialog.show(
                    context,
                    isMobile: isMobile,
                  );
                  onResult?.call(res);
                },
                child: const Text('Abrir Colunas'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir Colunas'));
    await tester.pumpAndSettle();
  }

  setUp(() async {
    await resetMockPrefs(theme: AppTheme.light);
  });

  tearDown(() async {
    await resetMockPrefs(theme: AppTheme.light);
  });

  testWidgets(
    'Tema Claro 360px texto 1.6 exibe resumo, presets, obrigatórias e ordem sem overflow',
    (tester) async {
      await openPickerDialog(
        tester,
        theme: AppTheme.light,
        viewport: const Size(360, 640),
        textScale: 1.6,
        isMobile: false,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Colunas da Tabela & Presets'), findsOneWidget);
      expect(find.textContaining('16 de 16 colunas ativas'), findsOneWidget);
      expect(
        find.text('Visualização completa de todas as 16 colunas.'),
        findsOneWidget,
      );
      expect(find.text('PRESETS SALVOS EM PREFERENCES'), findsOneWidget);
      expect(find.text('Salvar Seleção'), findsOneWidget);
      expect(find.text('⚡ Mínimo'), findsOneWidget);
      expect(find.text('🔍 Completo'), findsOneWidget);
      expect(find.text('Obrigatória'), findsNWidgets(2));
      expect(find.text('Cancelar'), findsOneWidget);
      expect(find.text('Aplicar'), findsOneWidget);

      // Em largura local estreita no Claro, usa coluna única mantendo a ordem oficial.
      expect(find.byType(GridView), findsNothing);
      double previousY = -double.infinity;
      for (final column in TaskTableColumn.values) {
        final top = tester.getTopLeft(find.text(column.label)).dy;
        expect(top, greaterThan(previousY));
        previousY = top;
      }

      // Colunas obrigatórias permanecem marcadas e desabilitadas para desmarcar.
      final statusRow = find.ancestor(
        of: find.text('Status'),
        matching: find.byType(Row),
      ).first;
      final statusCheckbox = tester.widget<Checkbox>(
        find.descendant(of: statusRow, matching: find.byType(Checkbox)),
      );
      expect(statusCheckbox.value, isTrue);
      expect(statusCheckbox.onChanged, isNull);

      final tarefaRow = find.ancestor(
        of: find.text('Tarefa'),
        matching: find.byType(Row),
      ).first;
      final tarefaCheckbox = tester.widget<Checkbox>(
        find.descendant(of: tarefaRow, matching: find.byType(Checkbox)),
      );
      expect(tarefaCheckbox.value, isTrue);
      expect(tarefaCheckbox.onChanged, isNull);
    },
  );

  testWidgets(
    'Tema Claro 390px texto 1.6 e altura reduzida aplica preset, preserva obrigatórias e persiste em mock',
    (tester) async {
      bool? dialogResult;
      await openPickerDialog(
        tester,
        theme: AppTheme.light,
        viewport: const Size(390, 520),
        textScale: 1.6,
        isMobile: true,
        onResult: (res) => dialogResult = res,
      );

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('⚡ Mínimo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('⚡ Mínimo'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('2 de 16 colunas ativas'), findsOneWidget);
      expect(
        find.textContaining('liberados diretamente para o gráfico Gantt!'),
        findsOneWidget,
      );

      // Tocar em Status (obrigatória) não desmarca.
      await tester.ensureVisible(find.text('Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Status'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 de 16 colunas ativas'), findsOneWidget);

      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();

      expect(dialogResult, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('taskflow_table_active_preset_v1'), 'minimal');
      expect(
        prefs.getStringList('taskflow_table_visible_columns_v1'),
        unorderedEquals(['status', 'tarefa']),
      );
    },
  );

  testWidgets(
    'Tema Claro Cancelar descarta alterações sem alterar SharedPreferences mock',
    (tester) async {
      bool? dialogResult;
      await openPickerDialog(
        tester,
        theme: AppTheme.light,
        viewport: const Size(360, 640),
        textScale: 1.6,
        isMobile: true,
        onResult: (res) => dialogResult = res,
      );

      await tester.ensureVisible(find.text('Local'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Local'));
      await tester.pumpAndSettle();
      expect(find.textContaining('15 de 16 colunas ativas'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(dialogResult, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList('taskflow_table_visible_columns_v1'),
        contains('local'),
      );
    },
  );

  testWidgets(
    'Subdiálogo Salvar Preset no Tema Claro suporta 360px, texto 1.6, teclado e exclusão de preset',
    (tester) async {
      final viewInsetsNotifier = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
      addTearDown(viewInsetsNotifier.dispose);

      await openPickerDialog(
        tester,
        theme: AppTheme.light,
        viewport: const Size(360, 640),
        textScale: 1.6,
        viewInsetsNotifier: viewInsetsNotifier,
        isMobile: true,
      );

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Salvar Seleção'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar Seleção'));
      await tester.pumpAndSettle();

      // Simula teclado aberto com altura útil reduzida no subdiálogo Salvar Preset.
      viewInsetsNotifier.value = const EdgeInsets.only(bottom: 260);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final saveDialog = find.byType(AlertDialog);
      expect(saveDialog, findsOneWidget);
      expect(
        find.descendant(of: saveDialog, matching: find.text('Salvar Preset')),
        findsOneWidget,
      );

      final textField = find.descendant(
        of: saveDialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(textField, 'Visão Semanal');
      await tester.pumpAndSettle();

      final saveBtn = find.descendant(
        of: saveDialog,
        matching: find.text('Salvar'),
      );
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Fecha teclado após salvar.
      viewInsetsNotifier.value = EdgeInsets.zero;
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Visão Semanal'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('taskflow_table_custom_presets_v1'),
        contains('Visão Semanal'),
      );

      // Exclui o preset customizado recém-salvo.
      final deleteBtn = find.byTooltip('Excluir preset Visão Semanal');
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Visão Semanal'), findsNothing);
      expect(
        prefs.getString('taskflow_table_custom_presets_v1'),
        isNot(contains('Visão Semanal')),
      );

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Temas Escuro e AXIA preservam apresentação legada sem aplicar ajustes do tema Claro',
    (tester) async {
      for (final theme in [AppTheme.dark, AppTheme.axia]) {
        await resetMockPrefs(theme: theme);
        await openPickerDialog(
          tester,
          theme: theme,
          viewport: const Size(1024, 768),
          textScale: 1.0,
          isMobile: false,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Obrigatória'), findsNothing);
        expect(
          find.text('Visualização completa de todas as 15 colunas.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
      }
    },
  );
}
