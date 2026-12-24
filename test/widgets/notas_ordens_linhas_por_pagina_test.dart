import '../integracao_local/captura_r3.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_view.dart';

List<NotaSAP> _gerarNotasFicticias(int total) {
  final baseDate = DateTime(2026, 1, 1);
  return List<NotaSAP>.generate(total, (index) {
    final numero = index + 1;
    final notaNumero = (100000 + numero).toString();
    final isRegA = numero <= 240;
    return NotaSAP(
      id: 'nota_ficticia_$numero',
      nota: notaNumero,
      tipo: numero.isEven ? 'NM' : 'NP',
      descricao: isRegA
          ? 'REG-A Inspecao preventiva item $numero'
          : 'REG-B Manutencao geral item $numero',
      local: isRegA ? 'SE-REG-A' : 'SE-REG-B',
      sala: 'SALA-${(numero % 5) + 1}',
      statusSistema: 'MSPN',
      statusUsuario: 'REGI',
      gpm: isRegA ? '110' : '220',
      criadoEm: baseDate.add(Duration(days: numero % 90)),
      dataVencimento: baseDate.add(Duration(days: 30 + numero)),
      diasRestantes: numero,
    );
  });
}

List<Ordem> _gerarOrdensFicticias(int total) {
  final baseDate = DateTime(2026, 1, 1);
  return List<Ordem>.generate(total, (index) {
    final numero = index + 1;
    final ordemNumero = 'ORD-${numero.toString().padLeft(4, '0')}';
    final dentroPeriodoMarco = numero <= 135;
    final inicio = dentroPeriodoMarco
        ? DateTime(2026, 3, 1).add(Duration(days: numero % 20))
        : baseDate.add(Duration(days: numero % 45));
    final fim = inicio.add(const Duration(days: 5));

    return Ordem(
      id: 'ordem_ficticia_$numero',
      ordem: ordemNumero,
      tipo: numero.isEven ? 'PREV' : 'CORR',
      statusSistema: 'ABER',
      statusUsuario: 'REGI',
      local: dentroPeriodoMarco ? 'SE-NORTE' : 'SE-SUL',
      sala: 'SALA-${(numero % 4) + 1}',
      textoBreve: dentroPeriodoMarco
          ? 'SE-NORTE Manutencao programada $ordemNumero'
          : 'SE-SUL Verificacao operacional $ordemNumero',
      gpm: dentroPeriodoMarco ? '110' : '210',
      inicioBase: inicio,
      fimBase: fim,
      tolerancia: baseDate.add(Duration(days: 10 + numero)),
    );
  });
}

String _extrairTextoCelula(DataCell cell) {
  final child = cell.child;
  if (child is Text) return child.data ?? '';
  if (child is Row) {
    for (final item in child.children) {
      if (item is Text && item.data != null) return item.data!;
      if (item is InkWell && item.child is Text) {
        return (item.child as Text).data ?? '';
      }
    }
  }
  return '';
}

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: TaskFlowTheme.light(),
    home: child,
  );
}

Future<void> _selecionarLinhasPorPagina(
  WidgetTester tester,
  String opcaoPtBr,
) async {
  final selector = find.byTooltip('Linhas por página');
  expect(selector, findsOneWidget);
  await tester.ensureVisible(selector);
  await tester.pumpAndSettle();
  await tester.tap(selector);
  await tester.pumpAndSettle();

  final item = find.text(opcaoPtBr).last;
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('SapTableStyle - fonte única, pt-BR, acessibilidade e teclado', () {
    test('define 50 como padrão, opções finais e formatação pt-BR coerente', () {
      expect(SapTableStyle.defaultRowsPerPage, 50);
      expect(
        SapTableStyle.rowsPerPageOptions,
        const <int>[50, 100, 200, 300, 400, 500, 1000],
      );

      expect(SapTableStyle.formatPtBrInt(50), '50');
      expect(SapTableStyle.formatPtBrInt(500), '500');
      expect(SapTableStyle.formatPtBrInt(1000), '1.000');
      expect(SapTableStyle.formatPtBrInt(1051), '1.051');

      expect(SapTableStyle.calculateTotalPages(1051, 50), 22);
      expect(SapTableStyle.calculateTotalPages(1051, 1000), 2);
      expect(SapTableStyle.calculateTotalPages(23, 50), 1);
      expect(SapTableStyle.calculateTotalPages(0, 50), 1);

      expect(
        SapTableStyle.formatRangeSummary(
          totalCount: 1051,
          pageCount: 50,
          currentPage: 1,
          rowsPerPage: 50,
        ),
        '1–50 de 1.051',
      );
      expect(
        SapTableStyle.formatRangeSummary(
          totalCount: 1051,
          pageCount: 1000,
          currentPage: 1,
          rowsPerPage: 1000,
        ),
        '1–1.000 de 1.051',
      );
      expect(
        SapTableStyle.formatRangeSummary(
          totalCount: 1051,
          pageCount: 51,
          currentPage: 2,
          rowsPerPage: 1000,
        ),
        '1.001–1.051 de 1.051',
      );
      expect(
        SapTableStyle.formatRangeSummary(
          totalCount: 23,
          pageCount: 23,
          currentPage: 1,
          rowsPerPage: 1000,
        ),
        '1–23 de 23',
      );
      expect(
        SapTableStyle.formatRangeSummary(
          totalCount: 0,
          pageCount: 0,
          currentPage: 1,
          rowsPerPage: 50,
        ),
        '0 de 0',
      );
    });

    testWidgets(
      'rowsPerPageSelector expõe nome acessível, valores pt-BR e navegação por teclado',
      (tester) async {
        tester.view.physicalSize = const Size(800, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        int currentValue = SapTableStyle.defaultRowsPerPage;
        final receivedValues = <int>[];

        await tester.pumpWidget(
          _wrapWithTheme(
            Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return Center(
                    child: SapTableStyle.rowsPerPageSelector(
                      context,
                      value: currentValue,
                      focusNode: focusNode,
                      dropdownKey: const ValueKey('test_rows_selector'),
                      onChanged: (novo) {
                        receivedValues.add(novo);
                        setState(() {
                          currentValue = novo;
                        });
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final semanticsHandle = tester.ensureSemantics();
        try {
          expect(find.bySemanticsLabel('Linhas por página'), findsOneWidget);
          expect(
            tester
                .widget<DropdownButton<int>>(
                  find.byKey(const ValueKey('test_rows_selector')),
                )
                .value,
            50,
          );

          // Focar via teclado (Tab) e abrir o menu com Enter
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(focusNode.hasFocus, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          // Todas as opções da fonte única em pt-BR visíveis no menu
          for (final label in const ['50', '100', '200', '300', '400', '500', '1.000']) {
            expect(find.text(label), findsAtLeastNWidgets(1));
          }

          // Navegar por teclado até 1.000 (6 passos abaixo de 50) e confirmar com Enter
          for (var i = 0; i < 6; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pump();
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          expect(currentValue, 1000);
          expect(receivedValues, <int>[1000]);
          expect(find.text('1.000'), findsOneWidget);
          expect(
            tester
                .widget<DropdownButton<int>>(
                  find.byKey(const ValueKey('test_rows_selector')),
                )
                .value,
            1000,
          );

          // Abrir com Espaço e cancelar com Escape preserva 1000
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();

          expect(currentValue, 1000);
          expect(receivedValues, <int>[1000]);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('NotasSAPView - paginação em memória com 1.051 registros, filtros e ordenação', () {
    testWidgets(
      'inicia em 50, muda para 1.000 (pág. 1 = 1.000, pág. 2 = 51), retorna para 50 e não refaz consulta',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _gerarNotasFicticias(1051);
        var consultas = 0;
        late StateSetter rebuildParent;
        var versaoBuild = 0;

        await tester.pumpWidget(
          _wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;
                return NotasSAPView(
                  key: const ValueKey('notas_view_1051'),
                  modoVisualizacao: 'tabela',
                  notasIniciais: notas,
                  onConsultaNotas: () => consultas++,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Padrão 50 por página
        expect(consultas, 0);
        expect(find.text('1.051 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 22'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);

        // Selecionar 1.000 (mantendo inteiro 1000 na paginação)
        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(consultas, 0);
        expect(
          tester
              .widget<DropdownButton<int>>(
                find.byKey(const ValueKey('notas_rows_per_page_dropdown')),
              )
              .value,
          1000,
        );
        expect(find.text('1.051 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–1.000 de 1.051'), findsOneWidget);
        expect(find.text('• 1.000 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 1000);

        // Avançar para página 2 (51 registros restantes)
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(consultas, 0);
        expect(find.text('• Exibindo 1.001–1.051 de 1.051'), findsOneWidget);
        expect(find.text('• 51 nesta página'), findsOneWidget);
        expect(find.text('Página 2 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);

        // Reconstruir com a mesma lista não refaz consulta nem perde estado
        rebuildParent(() {
          versaoBuild++;
        });
        await tester.pumpAndSettle();
        expect(versaoBuild, 1);
        expect(consultas, 0);
        expect(find.text('Página 2 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);

        // Retornar para 50 reinicia no início (página 1)
        await _selecionarLinhasPorPagina(tester, '50');
        expect(consultas, 0);
        expect(find.text('1.051 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 22'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
      },
    );

    testWidgets(
      'preserva filtro, total filtrado e ordenação ao alterar linhas por página',
      (tester) async {
        tester.view.physicalSize = const Size(1800, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _gerarNotasFicticias(1051);
        var consultas = 0;

        await tester.pumpWidget(
          _wrapWithTheme(
            NotasSAPView(
              modoVisualizacao: 'tabela',
              searchQuery: 'REG-A',
              notasIniciais: notas,
              onConsultaNotas: () => consultas++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('240 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 240'), findsOneWidget);
        expect(find.text('Página 1 de 5'), findsAtLeastNWidgets(1));

        // Ordenar pela coluna Nota em ordem decrescente (2 toques)
        final notaHeader = find.descendant(
          of: find.byType(DataTable),
          matching: find.text('Nota'),
        );
        await tester.ensureVisible(notaHeader);
        await tester.pumpAndSettle();
        await tester.tap(notaHeader);
        await tester.pumpAndSettle();
        await tester.tap(notaHeader);
        await tester.pumpAndSettle();

        var tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(_extrairTextoCelula(tabela.rows.first.cells[10]), '100240');

        // Ir para página 2 (51–100 de 240)
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(find.text('• Exibindo 51–100 de 240'), findsOneWidget);
        expect(find.text('Página 2 de 5'), findsAtLeastNWidgets(1));

        // Alterar para 200: reinicia na página 1, preserva filtro (240) e ordenação decrescente
        await _selecionarLinhasPorPagina(tester, '200');
        expect(consultas, 0);
        expect(find.text('240 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–200 de 240'), findsOneWidget);
        expect(find.text('• 200 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
        tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(tabela.rows.length, 200);
        expect(_extrairTextoCelula(tabela.rows.first.cells[10]), '100240');
        expect(_extrairTextoCelula(tabela.rows.last.cells[10]), '100041');

        // Página 2 com 200 exibe os 40 restantes preservando ordenação
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(find.text('• Exibindo 201–240 de 240'), findsOneWidget);
        expect(find.text('• 40 nesta página'), findsOneWidget);
        tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(tabela.rows.length, 40);
        expect(_extrairTextoCelula(tabela.rows.first.cells[10]), '100040');
        expect(_extrairTextoCelula(tabela.rows.last.cells[10]), '100001');

        // Alterar para 500 em volume menor (240): exibe apenas os 240 disponíveis
        await _selecionarLinhasPorPagina(tester, '500');
        expect(consultas, 0);
        expect(find.text('240 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–240 de 240'), findsOneWidget);
        expect(find.text('• 240 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(tabela.rows.length, 240);
        expect(_extrairTextoCelula(tabela.rows.first.cells[10]), '100240');
      },
    );

    testWidgets(
      'em volume menor (23 notas) exibe apenas os disponíveis com total coerente',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _gerarNotasFicticias(23);

        await tester.pumpWidget(
          _wrapWithTheme(
            NotasSAPView(
              modoVisualizacao: 'tabela',
              notasIniciais: notas,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('23 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–23 de 23'), findsOneWidget);
        expect(find.text('• 23 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 23);

        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(find.text('23 notas'), findsOneWidget);
        expect(find.text('• Exibindo 1–23 de 23'), findsOneWidget);
        expect(find.text('• 23 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 23);
      },
    );

    testWidgets(
      'com filtro sem correspondência mantém total 0 de 0 sem refazer consulta',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _gerarNotasFicticias(23);
        var consultas = 0;

        await tester.pumpWidget(
          _wrapWithTheme(
            NotasSAPView(
              modoVisualizacao: 'tabela',
              searchQuery: 'TERMO-INEXISTENTE',
              notasIniciais: notas,
              onConsultaNotas: () => consultas++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(consultas, 0);
        expect(find.text('0 notas'), findsOneWidget);
        expect(find.text('• Exibindo 0 de 0'), findsOneWidget);
        expect(find.text('• 0 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);

        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(consultas, 0);
        expect(find.text('0 notas'), findsOneWidget);
        expect(find.text('• Exibindo 0 de 0'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
      },
    );
  });

  group('OrdemView - paginação em memória com 1.051 registros, filtros, datas e ordenação', () {
    testWidgets(
      'inicia em 50, muda para 1.000 (pág. 1 = 1.000, pág. 2 = 51), retorna para 50 e não refaz consulta',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ordens = _gerarOrdensFicticias(1051);
        var consultas = 0;
        late StateSetter rebuildParent;
        var versaoBuild = 0;

        await tester.pumpWidget(
          _wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;
                return OrdemView(
                  key: const ValueKey('ordens_view_1051'),
                  modoVisualizacao: 'tabela',
                  ordensIniciais: ordens,
                  onConsultaOrdens: () => consultas++,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(consultas, 0);
        expect(find.text('1.051 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 22'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);

        // Selecionar 1.000
        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(consultas, 0);
        expect(
          tester
              .widget<DropdownButton<int>>(
                find.byKey(const ValueKey('ordens_rows_per_page_dropdown')),
              )
              .value,
          1000,
        );
        expect(find.text('1.051 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–1.000 de 1.051'), findsOneWidget);
        expect(find.text('• 1.000 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 1000);

        // Página 2 com 51 registros
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(consultas, 0);
        expect(find.text('• Exibindo 1.001–1.051 de 1.051'), findsOneWidget);
        expect(find.text('• 51 nesta página'), findsOneWidget);
        expect(find.text('Página 2 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);

        // Reconstruir com a mesma lista preserva estado sem nova consulta
        rebuildParent(() {
          versaoBuild++;
        });
        await tester.pumpAndSettle();
        expect(versaoBuild, 1);
        expect(consultas, 0);
        expect(find.text('Página 2 de 2'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 51);

        // Retornar para 50 reinicia na página 1
        await _selecionarLinhasPorPagina(tester, '50');
        expect(consultas, 0);
        expect(find.text('1.051 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 22'), findsAtLeastNWidgets(1));
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 50);
      },
    );

    testWidgets(
      'preserva filtros, intervalo de datas, total filtrado e ordenação ao alterar linhas por página',
      (tester) async {
        tester.view.physicalSize = const Size(1800, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ordens = _gerarOrdensFicticias(1051);
        var consultas = 0;

        await tester.pumpWidget(
          _wrapWithTheme(
            OrdemView(
              modoVisualizacao: 'tabela',
              searchQuery: 'SE-NORTE',
              dataInicioInicial: DateTime(2026, 3, 1),
              dataFimInicial: DateTime(2026, 3, 31),
              ordensIniciais: ordens,
              onConsultaOrdens: () => consultas++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(consultas, 0);
        expect(find.text('135 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–50 de 135'), findsOneWidget);
        expect(find.text('Página 1 de 3'), findsAtLeastNWidgets(1));

        // Ordenar pela coluna Ordem em ordem decrescente (2 toques)
        final ordemHeader = find.descendant(
          of: find.byType(DataTable),
          matching: find.text('Ordem'),
        );
        await tester.ensureVisible(ordemHeader);
        await tester.pumpAndSettle();
        await tester.tap(ordemHeader);
        await tester.pumpAndSettle();
        await tester.tap(ordemHeader);
        await tester.pumpAndSettle();

        var tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(_extrairTextoCelula(tabela.rows.first.cells[7]), 'ORD-0135');

        // Ir para página 2
        await tester.tap(find.byTooltip('Próxima página').first);
        await tester.pumpAndSettle();
        expect(find.text('• Exibindo 51–100 de 135'), findsOneWidget);
        expect(find.text('Página 2 de 3'), findsAtLeastNWidgets(1));

        // Mudar para 100: reinicia no início da lista filtrada preservando filtro, datas e ordenação
        await _selecionarLinhasPorPagina(tester, '100');
        expect(consultas, 0);
        expect(find.text('135 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–100 de 135'), findsOneWidget);
        expect(find.text('• 100 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
        tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(tabela.rows.length, 100);
        expect(_extrairTextoCelula(tabela.rows.first.cells[7]), 'ORD-0135');
        expect(_extrairTextoCelula(tabela.rows.last.cells[7]), 'ORD-0036');

        // Mudar para 1.000 em volume menor filtrado (135): exibe apenas os 135 disponíveis
        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(consultas, 0);
        expect(find.text('135 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–135 de 135'), findsOneWidget);
        expect(find.text('• 135 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        tabela = tester.widget<DataTable>(find.byType(DataTable));
        expect(tabela.rows.length, 135);
        expect(_extrairTextoCelula(tabela.rows.first.cells[7]), 'ORD-0135');
        expect(_extrairTextoCelula(tabela.rows.last.cells[7]), 'ORD-0001');
      },
    );

    testWidgets(
      'em volume menor (23 ordens) exibe apenas os disponíveis com total coerente',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ordens = _gerarOrdensFicticias(23);

        await tester.pumpWidget(
          _wrapWithTheme(
            OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: ordens,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('23 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–23 de 23'), findsOneWidget);
        expect(find.text('• 23 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 23);

        await _selecionarLinhasPorPagina(tester, '1.000');
        expect(find.text('23 ordens'), findsOneWidget);
        expect(find.text('• Exibindo 1–23 de 23'), findsOneWidget);
        expect(find.text('• 23 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 23);
      },
    );
  });

  for (final kind in ['notas', 'ordens']) {
    for (final mode in ['tabela', 'cards']) {
      for (final (size, scale) in [
        (const Size(320, 640), 2.0),
        (const Size(390, 844), 1.6),
        (const Size(1440, 900), 1.0),
      ]) {
        testWidgets('Paginação Claro de $kind $mode ${size.width.toInt()}', (tester) async {
          await prepararCapturaR3(tester, mesmoSemCaptura: true);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final theme = TaskFlowTheme.light();
          final extension = theme.extension<TaskFlowThemeExtension>()!;
          final typography = extension.typography;
          await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.copyWith(extensions: [
              extension.copyWith(
                typography: typography.copyWith(
                  labelMedium: typography.labelMedium.copyWith(fontFamily: 'Roboto'),
                ),
              ),
            ]),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: kind == 'notas'
                ? NotasSAPView(modoVisualizacao: mode, notasIniciais: _gerarNotasFicticias(51))
                : OrdemView(modoVisualizacao: mode, ordensIniciais: _gerarOrdensFicticias(51)),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('51 $kind'), findsOneWidget);
          expect(find.text('• Exibindo 1–50 de 51'), findsOneWidget);
          expect(find.byTooltip('Linhas por página'), findsOneWidget);
          await capturarR3(tester, '$kind-$mode-51', pasta: 'notas-ordens-claro');
          final isMobile = size.width < 500;
          final navigationCount = isMobile ? 1 : 2;
          expect(find.text('Página 1 de 2'), findsNWidgets(navigationCount));
          expect(find.byTooltip('Próxima página'), findsNWidgets(navigationCount));
          final nextPage = find.byTooltip('Próxima página').last;
          if (mode == 'cards' && size.width == 390) {
            final nextPageElement = tester.element(nextPage);
            final focus = FocusManager.instance.rootScope.traversalDescendants
                .firstWhere((node) {
              var isInside = false;
              node.context?.visitAncestorElements((ancestor) {
                if (ancestor != nextPageElement) return true;
                isInside = true;
                return false;
              });
              return node.canRequestFocus && isInside;
            });
            focus.requestFocus();
            await tester.pump();
            expect(focus.hasFocus, isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          } else {
            await tester.tap(nextPage);
          }
          await tester.pumpAndSettle();
          expect(find.text('Página 2 de 2'), findsNWidgets(navigationCount));
          expect(find.text('• Exibindo 51–51 de 51'), findsOneWidget);
          await tester.tap(find.byTooltip('Página anterior').last);
          await tester.pumpAndSettle();
          expect(find.text('Página 1 de 2'), findsNWidgets(navigationCount));
          await _selecionarLinhasPorPagina(tester, '100');
          expect(find.text('Página 1 de 1'), findsOneWidget);
          expect(find.text('• Exibindo 1–51 de 51'), findsOneWidget);
          expect(find.byTooltip('Próxima página'), findsNothing);
          await _selecionarLinhasPorPagina(tester, '50');
          expect(find.text('Página 1 de 2'), findsNWidgets(navigationCount));
          expect(find.text('• Exibindo 1–50 de 51'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }


  for (final kind in ['notas', 'ordens']) {
    testWidgets('Paginação Claro de $kind preserva vazio e página única', (tester) async {
      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      for (final total in [0, 1, 50]) {
        final key = ValueKey(total);
        final view = kind == 'notas'
            ? NotasSAPView(key: key, modoVisualizacao: 'cards',
                notasIniciais: _gerarNotasFicticias(total))
            : OrdemView(key: key, modoVisualizacao: 'cards',
                ordensIniciais: _gerarOrdensFicticias(total));
        await tester.pumpWidget(_wrapWithTheme(view));
        await tester.pumpAndSettle();
        if (total == 0) {
          final entity = kind == 'notas' ? 'nota' : 'ordem';
          expect(find.text('Nenhuma $entity encontrada'), findsOneWidget);
        } else {
          expect(find.text('Página 1 de 1'), findsOneWidget);
          expect(find.text('• Exibindo 1–$total de $total'), findsOneWidget);
        }
        expect(find.byTooltip('Próxima página'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }

  group('Responsividade em 320 px sem overflow', () {
    testWidgets('NotasSAPView em 320 px exibe seletor e alterna para 1.000 sem overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final notas = _gerarNotasFicticias(1051);

      await tester.pumpWidget(
        _wrapWithTheme(
          NotasSAPView(
            modoVisualizacao: 'cards',
            notasIniciais: notas,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Linhas por página'), findsOneWidget);
      expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);

      await _selecionarLinhasPorPagina(tester, '1.000');
      expect(tester.takeException(), isNull);
      expect(find.text('• Exibindo 1–1.000 de 1.051'), findsOneWidget);
      expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
    });

    testWidgets('OrdemView em 320 px exibe seletor e alterna para 1.000 sem overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ordens = _gerarOrdensFicticias(1051);

      await tester.pumpWidget(
        _wrapWithTheme(
          OrdemView(
            modoVisualizacao: 'cards',
            ordensIniciais: ordens,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Linhas por página'), findsOneWidget);
      expect(find.text('• Exibindo 1–50 de 1.051'), findsOneWidget);

      await _selecionarLinhasPorPagina(tester, '1.000');
      expect(tester.takeException(), isNull);
      expect(find.text('• Exibindo 1–1.000 de 1.051'), findsOneWidget);
      expect(find.text('Página 1 de 2'), findsAtLeastNWidgets(1));
    });
  });
}
