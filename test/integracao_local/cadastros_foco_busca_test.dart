import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/divisao_list_view.dart';
import 'package:task2026/widgets/empresa_list_view.dart';
import 'package:task2026/widgets/local_list_view.dart';

import 'captura_r3.dart';

void _ignorarAcao() {}
void _ignorarValor<T>(T _) {}

Widget _empresas(TextEditingController controller, bool filtrosAtivos) =>
    EmpresaListViewPresentation(
      searchController: controller,
      isLoading: false,
      isTableView: true,
      hasAnyEmpresas: true,
      filteredEmpresas: const [],
      hasActiveFilters: filtrosAtivos,
      selectedRegionais: const {},
      selectedDivisoes: const {},
      selectedTipos: const {},
      availableRegionais: const [],
      availableDivisoes: const [],
      availableTipos: const [],
      onBack: _ignorarAcao,
      onCreate: _ignorarAcao,
      onToggleView: _ignorarAcao,
      onRefresh: _ignorarAcao,
      onClearAllFilters: controller.clear,
      onClearSearch: controller.clear,
      onRegionaisChanged: _ignorarValor,
      onDivisoesChanged: _ignorarValor,
      onTiposChanged: _ignorarValor,
      onEdit: _ignorarValor,
      onDuplicate: _ignorarValor,
      onDelete: _ignorarValor,
    );

Widget _divisoes(TextEditingController controller, bool filtrosAtivos) =>
    DivisaoListViewPresentation(
      searchController: controller,
      isLoading: false,
      isTableView: true,
      hasAnyDivisoes: true,
      paginatedDivisoes: const [],
      totalFilteredCount: 0,
      currentPage: 1,
      totalPages: 1,
      hasActiveFilters: filtrosAtivos,
      selectedRegionais: const {},
      selectedSegmentos: const {},
      availableRegionais: const [],
      availableSegmentos: const [],
      onBack: _ignorarAcao,
      onCreate: _ignorarAcao,
      onToggleView: _ignorarAcao,
      onRefresh: _ignorarAcao,
      onClearAllFilters: controller.clear,
      onClearSearch: controller.clear,
      onRegionaisChanged: _ignorarValor,
      onSegmentosChanged: _ignorarValor,
      onEdit: _ignorarValor,
      onDuplicate: _ignorarValor,
      onDelete: _ignorarValor,
      onPreviousPage: null,
      onNextPage: null,
    );

Widget _locais(TextEditingController controller, bool filtrosAtivos) =>
    LocalListViewPresentation(
      searchController: controller,
      isLoading: false,
      isTableView: true,
      hasAnyLocais: true,
      filteredLocais: const [],
      hasActiveFilters: filtrosAtivos,
      selectedRegionais: const {},
      selectedDivisoes: const {},
      selectedSegmentos: const {},
      availableRegionais: const [],
      availableDivisoes: const [],
      availableSegmentos: const [],
      onBack: _ignorarAcao,
      onCreate: _ignorarAcao,
      onToggleView: _ignorarAcao,
      onRefresh: _ignorarAcao,
      onClearAllFilters: controller.clear,
      onClearSearch: controller.clear,
      onRegionaisChanged: _ignorarValor,
      onDivisoesChanged: _ignorarValor,
      onSegmentosChanged: _ignorarValor,
      onEdit: _ignorarValor,
      onDuplicate: _ignorarValor,
      onDelete: _ignorarValor,
    );

void main() {
  for (final (nome, arquivo, tela) in [
    ('Empresas', 'empresas', _empresas),
    ('Divisões', 'divisoes', _divisoes),
    ('Locais', 'locais', _locais),
  ]) {
    for (final size in [const Size(1920, 1080), const Size(390, 844)]) {
      testWidgets('$nome mantém a busca focada em ${size.width.toInt()} px', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await prepararCapturaR3(tester);
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TaskFlowTheme.light(),
            home: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, child) =>
                  tela(controller, value.text.trim().isNotEmpty),
            ),
          ),
        );
        final busca = find.byType(EditableText);
        final limpar = find.text('Limpar Filtros');
        expect(limpar, findsNothing);
        await tester.tap(busca);
        await tester.pump();
        final foco = tester.widget<EditableText>(busca).focusNode;
        expect(foco.hasFocus, isTrue);

        for (final texto in ['N', 'Nor', '', 'Sul']) {
          tester.testTextInput.enterText(texto);
          await tester.pump();
          expect(controller.text, texto);
          expect(tester.widget<EditableText>(busca).focusNode, same(foco));
          expect(foco.hasFocus, isTrue);
          expect(limpar, texto.isEmpty ? findsNothing : findsOneWidget);
          if (texto == 'Nor') {
            await capturarR3(tester, '$arquivo-foco-busca', pasta: 'r5');
          }
        }
      });
    }
  }
}
