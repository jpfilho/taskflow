import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/widgets/ordem_view.dart';

const colunaOrdem = 7;
const colunaTolerancia = 10;

Ordem ordem(String numero, DateTime? tolerancia) => Ordem(
  id: 'teste-$numero',
  ordem: numero,
  statusSistema: 'ABER',
  tipo: 'PREV',
  local: 'Subestação fictícia',
  tolerancia: tolerancia,
);

DataTable tabela(WidgetTester tester) => tester.widget(find.byType(DataTable));

String numero(DataRow row) {
  final child = row.cells[colunaOrdem].child as Row;
  for (final item in child.children) {
    if (item is Text && item.data != null) return item.data!;
    if (item is InkWell && item.child is Text) return (item.child as Text).data!;
  }
  throw StateError('Número da ordem ausente.');
}

List<String> ordensVisiveis(WidgetTester tester) =>
    tabela(tester).rows.map(numero).toList();

IconData? setaDaTolerancia(WidgetTester tester) =>
    (tabela(tester).columns[colunaTolerancia].label as Row).children.whereType<Icon>().single.icon;

Future<void> abrir(WidgetTester tester, List<Ordem> ordens, {DateTimeRange? periodo}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1920, 1000);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MaterialApp(
    theme: TaskFlowTheme.light(),
    home: OrdemView(
      modoVisualizacao: 'tabela',
      ordensIniciais: ordens,
      periodoToleranciaInicial: periodo,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> clicar(WidgetTester tester, Finder alvo) async {
  await tester.ensureVisible(alvo);
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('datas vencidas e futuras seguem a seta e sem prazo fica ao final', (tester) async {
    final hoje = DateUtils.dateOnly(DateTime.now());
    final ontem = hoje.subtract(const Duration(days: 1));
    final vencida = hoje.subtract(const Duration(days: 15));
    final vencidaRecente = hoje.subtract(const Duration(days: 10));
    final futura = hoje.add(const Duration(days: 3));
    await abrir(tester, [
      ordem('SEM-PRAZO', null),
      ordem('FUTURA-B', futura.add(const Duration(hours: 2))),
      ordem('ONTEM', ontem),
      ordem('FUTURA-A', futura.add(const Duration(hours: 17))),
      ordem('VENCIDA', vencida),
      ordem('VENCIDA-RECENTE', vencidaRecente),
    ]);

    expect(setaDaTolerancia(tester), Icons.arrow_upward);
    expect(ordensVisiveis(tester), ['VENCIDA', 'VENCIDA-RECENTE', 'ONTEM', 'FUTURA-A', 'FUTURA-B', 'SEM-PRAZO']);

    await clicar(tester, find.text('Tolerância'));
    expect(setaDaTolerancia(tester), Icons.arrow_downward);
    expect(ordensVisiveis(tester), ['FUTURA-A', 'FUTURA-B', 'ONTEM', 'VENCIDA-RECENTE', 'VENCIDA', 'SEM-PRAZO']);
  });

  testWidgets('ordenar retorna à primeira página e mantém filtro e limite de 100', (tester) async {
    final inicio = DateTime(2026, 3);
    final fim = DateTime(2026, 3, 31);
    await abrir(tester, [
      for (var i = 112; i >= 1; i--) ordem('ORD-${i.toString().padLeft(3, '0')}',
        i == 112 ? fim : i == 1 ? inicio : DateTime(2026, 3, i % 29 + 2)),
      ordem('FORA-DO-PERIODO', DateTime(2026, 4)),
      ordem('SEM-PRAZO', null),
    ], periodo: DateTimeRange(start: inicio, end: fim));

    await clicar(tester, find.byTooltip('Linhas por página'));
    await clicar(tester, find.text('100').last);
    await clicar(tester, find.byTooltip('Próxima página').first);
    expect(find.text('Página 2 de 2'), findsWidgets);
    expect(ordensVisiveis(tester), hasLength(12));

    await clicar(tester, find.text('Tolerância'));
    expect(find.text('Página 1 de 2'), findsWidgets);
    expect(find.text('112 ordens'), findsOneWidget);
    expect(ordensVisiveis(tester), hasLength(100));
    expect(ordensVisiveis(tester).first, startsWith('ORD-'));
    expect(ordensVisiveis(tester), isNot(contains('FORA-DO-PERIODO')));
    expect(ordensVisiveis(tester), isNot(contains('SEM-PRAZO')));
    expect(setaDaTolerancia(tester), Icons.arrow_downward);
  });
}
