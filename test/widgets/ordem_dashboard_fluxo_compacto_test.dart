import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/ordem_dashboard_view.dart';
import 'package:task2026/widgets/ordem_view.dart';

import '../helpers/real_font_loader.dart';

const String _kLocalLongoNorte =
    'Subestação Fictícia Alfa Nordeste Expansão 500kV - Setor Operacional Integrado Pátio Principal';
const String _kLocalLongoSul =
    'Unidade Fictícia Sul de Demonstração - Subestação 230kV Circuito Auxiliar';
const String _kLocalLongoOeste =
    'Usina Fictícia Oeste - Casa de Relés e Proteção Digital 138kV';
const String _kOrdemLongaNorte = '40009988776655-SUB-NORDESTE-EXT';

DateTime _diaRelativo(DateTime base, int dias) =>
    DateTime(base.year, base.month, base.day + dias);

List<Ordem> _buildOrdensFicticias(DateTime hoje) {
  return [
    Ordem(
      id: 'ord-1',
      ordem: _kOrdemLongaNorte,
      inicioBase: _diaRelativo(hoje, -10),
      fimBase: _diaRelativo(hoje, -6),
      tolerancia: _diaRelativo(hoje, -4),
      tipo: 'YPM1',
      statusSistema: 'ABER CAPC DMNV ERRD SCDM',
      denominacaoLocalInstalacao:
          '04T3.A - Transformador Principal de Potência Setor Leste 500kV',
      denominacaoObjeto:
          'TRAFO POTÊNCIA TRIFÁSICO REGULADOR AUXILIAR UNIDADE NORTE',
      textoBreve:
          'Inspeção dos circuitos de proteção e sinalização da Unidade Norte com revisão dos disjuntores do setor oeste',
      localInstalacao: 'SE-FICT-NORTE-LINHA-001-COMPLEMENTO-LONGO',
      local: _kLocalLongoNorte,
      sala: 'Sala de proteção e controle',
      statusUsuario: 'AGPR',
      codigoSI: '00010001/26H',
      gpm: 'GPM-210',
      dataImportacao: _diaRelativo(hoje, -12),
    ),
    Ordem(
      id: 'ord-2',
      ordem: '400011223302',
      inicioBase: _diaRelativo(hoje, -2),
      fimBase: _diaRelativo(hoje, 5),
      tolerancia: _diaRelativo(hoje, 10),
      tipo: 'YPM1',
      statusSistema: 'ABER',
      denominacaoLocalInstalacao: '04DJ2 - Disjuntor Principal 500kV',
      denominacaoObjeto: 'DISJUNTOR SF6 500KV',
      textoBreve: 'Revisão preventiva programada no barramento norte',
      localInstalacao: 'SE-FICT-NORTE-LINHA-002',
      local: _kLocalLongoNorte,
      sala: 'Sala de comando norte',
      statusUsuario: 'PROG',
      codigoSI: '00010002/26H',
      gpm: 'GPM-210',
      dataImportacao: _diaRelativo(hoje, -8),
    ),
    Ordem(
      id: 'ord-3',
      ordem: '400011223303',
      inicioBase: _diaRelativo(hoje, 1),
      fimBase: _diaRelativo(hoje, 20),
      tolerancia: _diaRelativo(hoje, 45),
      tipo: 'PREV',
      statusSistema: 'ABER',
      denominacaoLocalInstalacao: '04SC1 - Seccionadora de Barra',
      denominacaoObjeto: 'SECCIONADORA TRIPOLAR 500KV',
      textoBreve: 'Inspeção termográfica periódica no módulo norte',
      localInstalacao: 'SE-FICT-NORTE-LINHA-003',
      local: _kLocalLongoNorte,
      sala: 'Pátio 500kV',
      statusUsuario: 'AGPR',
      codigoSI: '00010003/26H',
      gpm: 'GPM-210',
      dataImportacao: _diaRelativo(hoje, -7),
    ),
    Ordem(
      id: 'ord-4',
      ordem: '400011223344',
      inicioBase: _diaRelativo(hoje, 2),
      fimBase: _diaRelativo(hoje, 12),
      tolerancia: _diaRelativo(hoje, 15),
      tipo: 'CORR',
      statusSistema: 'EXEC',
      denominacaoLocalInstalacao: '02DJ1 - Disjuntor de Linha',
      denominacaoObjeto: 'DISJUNTOR SF6 230KV',
      textoBreve: 'Manutenção corretiva programada no comando do disjuntor sul',
      localInstalacao: 'SE-FICT-SUL-LINHA-002',
      local: _kLocalLongoSul,
      sala: 'Sala de comando',
      statusUsuario: 'PROG',
      codigoSI: '00010004/26H',
      gpm: 'GPM-310',
      dataImportacao: _diaRelativo(hoje, -5),
    ),
    Ordem(
      id: 'ord-5',
      ordem: '400011223355',
      inicioBase: _diaRelativo(hoje, 5),
      fimBase: _diaRelativo(hoje, 30),
      tolerancia: _diaRelativo(hoje, 50),
      tipo: 'CORR',
      statusSistema: 'EXEC',
      denominacaoLocalInstalacao: '02TR1 - Transformador Auxiliar',
      denominacaoObjeto: 'TRAFO AUXILIAR 230KV',
      textoBreve: 'Verificação de sensores de temperatura no circuito sul',
      localInstalacao: 'SE-FICT-SUL-LINHA-003',
      local: _kLocalLongoSul,
      sala: 'Sala de comando',
      statusUsuario: 'PROG',
      codigoSI: '00010005/26H',
      gpm: 'GPM-310',
      dataImportacao: _diaRelativo(hoje, -4),
    ),
    Ordem(
      id: 'ord-6',
      ordem: '400011223366',
      inicioBase: _diaRelativo(hoje, 6),
      fimBase: _diaRelativo(hoje, 40),
      tolerancia: _diaRelativo(hoje, 60),
      tipo: 'INSP',
      statusSistema: 'LIB',
      denominacaoLocalInstalacao: '01RL1 - Painel de Relés Digital',
      denominacaoObjeto: 'PAINEL PROTEÇÃO 138KV',
      textoBreve: 'Inspeção de conformidade nos relés diferenciais oeste',
      localInstalacao: 'SE-FICT-OESTE-LINHA-001',
      local: _kLocalLongoOeste,
      sala: 'Casa de relés',
      statusUsuario: 'AGPR',
      codigoSI: '00010006/26H',
      gpm: 'GPM-410',
      dataImportacao: _diaRelativo(hoje, -3),
    ),
    // Encerrada: excluída por padrão no filtro 'abertas' do OrdemView e sempre fora de abertas por local.
    Ordem(
      id: 'ord-7-encerrada',
      ordem: '400011223377',
      inicioBase: _diaRelativo(hoje, 0),
      fimBase: _diaRelativo(hoje, 3),
      tolerancia: _diaRelativo(hoje, 5),
      tipo: 'PREV',
      statusSistema: 'LIB ENCE',
      textoBreve: 'Ordem fictícia concluída para validar filtro de abertas',
      local: _kLocalLongoNorte,
      sala: 'Sala de comando',
      gpm: 'GPM-210',
      dataImportacao: _diaRelativo(hoje, -9),
    ),
    // Fora da janela dataInicioInicial..dataFimInicial: deve permanecer filtrada.
    Ordem(
      id: 'ord-8-fora-janela',
      ordem: '400011223388',
      inicioBase: _diaRelativo(hoje, -60),
      fimBase: _diaRelativo(hoje, -55),
      tolerancia: _diaRelativo(hoje, -50),
      tipo: 'CORR',
      statusSistema: 'ABER',
      textoBreve: 'Ordem fictícia fora da janela de datas inicial',
      local: 'Local Fictício Fora da Janela',
      sala: 'Sala antiga',
      gpm: 'GPM-999',
      dataImportacao: _diaRelativo(hoje, -65),
    ),
  ];
}

ThemeData _realTheme(AppTheme appTheme) {
  final base = TaskFlowTheme.getThemeData(appTheme);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

Finder _kpiCardFinder(Finder dashboard, String title) {
  return find
      .ancestor(
        of: find.descendant(of: dashboard, matching: find.text(title)),
        matching: find.byType(Tooltip),
      )
      .first;
}

void _expectKpiCard(
  WidgetTester tester,
  Finder dashboard, {
  required String title,
  required String value,
}) {
  final cardFinder = _kpiCardFinder(dashboard, title);
  expect(cardFinder, findsOneWidget, reason: 'Card KPI "$title" deve existir');
  expect(
    find.descendant(of: cardFinder, matching: find.text(value)),
    findsOneWidget,
    reason: 'Card KPI "$title" deve exibir valor exato "$value"',
  );

  final titleFinder = find.descendant(of: cardFinder, matching: find.text(title));
  final richTextFinder = find.descendant(
    of: titleFinder,
    matching: find.byType(RichText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: 'Título KPI "$title" não deve sofrer corte',
  );
  expect(paragraph.text.toPlainText(), title);
}

void _expectFullReadableTitleInsideCard(
  WidgetTester tester, {
  required Finder cardFinder,
  required String title,
}) {
  final titleFinder = find.descendant(of: cardFinder, matching: find.text(title));
  expect(titleFinder, findsOneWidget, reason: 'Título "$title" deve estar visível');

  final richTextFinder = find.descendant(
    of: titleFinder,
    matching: find.byType(RichText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: 'Título "$title" não deve ser truncado',
  );
  expect(paragraph.text.toPlainText(), title);

  final cardRect = tester.getRect(cardFinder);
  final titleRect = tester.getRect(titleFinder);
  expect(
    titleRect.left,
    greaterThanOrEqualTo(cardRect.left - 0.5),
    reason: 'Título "$title" não deve ultrapassar borda esquerda do card',
  );
  expect(
    titleRect.right,
    lessThanOrEqualTo(cardRect.right + 0.5),
    reason: 'Título "$title" não deve ultrapassar borda direita do card',
  );
}

void _expectRankingCardEntries(
  WidgetTester tester, {
  required Finder cardFinder,
  required String cardTitle,
  required List<MapEntry<String, int>> expectedEntries,
  List<String> absentLabels = const [],
}) {
  expect(cardFinder, findsOneWidget);
  _expectFullReadableTitleInsideCard(
    tester,
    cardFinder: cardFinder,
    title: cardTitle,
  );

  final cardRect = tester.getRect(cardFinder);
  double? previousRowTop;

  for (final entry in expectedEntries) {
    final labelFinder = find.descendant(
      of: cardFinder,
      matching: find.text(entry.key),
    );
    expect(
      labelFinder,
      findsOneWidget,
      reason: 'Ranking "$cardTitle" deve conter "${entry.key}"',
    );

    final rowFinder = find
        .ancestor(of: labelFinder, matching: find.byType(Row))
        .first;
    final countFinder = find.descendant(
      of: rowFinder,
      matching: find.text('${entry.value}'),
    );
    expect(
      countFinder,
      findsOneWidget,
      reason: 'Ranking "$cardTitle" deve exibir "${entry.value}" para "${entry.key}"',
    );

    final labelWidget = tester.widget<Text>(labelFinder);
    expect(labelWidget.softWrap, isTrue);
    expect(labelWidget.overflow, isNot(TextOverflow.ellipsis));

    final richTextFinder = find.descendant(
      of: labelFinder,
      matching: find.byType(RichText),
    );
    final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'Nome completo "${entry.key}" em "$cardTitle" não deve ser cortado',
    );
    expect(paragraph.text.toPlainText(), entry.key);

    final rowRect = tester.getRect(rowFinder);
    final labelRect = tester.getRect(labelFinder);
    final countRect = tester.getRect(countFinder);

    expect(
      countRect.left,
      greaterThanOrEqualTo(labelRect.right - 0.5),
      reason: 'Valor de "${entry.key}" deve ficar à direita do nome',
    );
    expect(
      countRect.right,
      lessThanOrEqualTo(cardRect.right + 0.5),
      reason: 'Valor de "${entry.key}" não pode ultrapassar o card',
    );
    expect(
      rowRect.right,
      lessThanOrEqualTo(cardRect.right + 0.5),
      reason: 'Linha de "${entry.key}" não pode ultrapassar o card',
    );

    if (previousRowTop != null) {
      expect(
        rowRect.top,
        greaterThan(previousRowTop),
        reason: 'Ordem decrescente do ranking "$cardTitle" deve ser preservada',
      );
    }
    previousRowTop = rowRect.top;
  }

  for (final absent in absentLabels) {
    expect(
      find.descendant(of: cardFinder, matching: find.text(absent)),
      findsNothing,
      reason: '"$absent" não deve aparecer em "$cardTitle"',
    );
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('Dashboard real de Ordens SAP em Claro via OrdemView (fluxo compacto e busca)', () {
    const cenarios = <(String label, double width, double height, double scale)>[
      ('Claro 320/200%', 320.0, 640.0, 2.0),
      ('Claro 390/160%', 390.0, 844.0, 1.6),
      ('Claro 768/160%', 768.0, 1024.0, 1.6),
      ('Claro 1440/100%', 1440.0, 900.0, 1.0),
    ];

    for (final (label, width, height, scale) in cenarios) {
      testWidgets(
        '$label: cabeçalhos, locais longos, ranking e busca no pai OrdemView sem overflow',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);

          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final now = DateTime.now();
          final hoje = DateTime(now.year, now.month, now.day);
          final ordens = _buildOrdensFicticias(hoje);
          final query = ValueNotifier<String?>(null);
          addTearDown(query.dispose);

          final overflowIssues = <String>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final message = details.exceptionAsString();
            if (message.contains('RenderFlex overflowed') ||
                message.contains('overflowed by')) {
              overflowIssues.add(message.split('\n').first);
              return;
            }
            previousOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: _realTheme(AppTheme.light),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child!,
                ),
                home: ValueListenableBuilder<String?>(
                  valueListenable: query,
                  builder: (context, search, _) => OrdemView(
                    ordensIniciais: ordens,
                    modoVisualizacao: 'dashboard',
                    searchQuery: search,
                    dataInicioInicial: _diaRelativo(hoje, -30),
                    dataFimInicial: _diaRelativo(hoje, 90),
                    clock: () => hoje,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final dashboardFinder = find.byType(OrdemDashboardView);
            expect(dashboardFinder, findsOneWidget);

            // 1. Dados exatos antes da busca (respeita filtro padrão 'abertas' e janela de datas).
            final initialWidget = tester.widget<OrdemDashboardView>(dashboardFinder);
            expect(
              initialWidget.ordens.map((o) => o.id).toList(),
              unorderedEquals(['ord-1', 'ord-2', 'ord-3', 'ord-4', 'ord-5', 'ord-6']),
            );

            _expectKpiCard(tester, dashboardFinder, title: 'Total', value: '6');
            _expectKpiCard(tester, dashboardFinder, title: 'Abertas', value: '6');
            _expectKpiCard(tester, dashboardFinder, title: 'Concluídas', value: '0');
            _expectKpiCard(tester, dashboardFinder, title: 'Programadas', value: '0');
            _expectKpiCard(tester, dashboardFinder, title: 'Não Prog.', value: '6');
            _expectKpiCard(tester, dashboardFinder, title: 'Atrasadas', value: '1');
            _expectKpiCard(tester, dashboardFinder, title: 'Em Risco', value: '2');

            // Dashboard é puramente informativo: sem botões de ação dentro do OrdemDashboardView.
            expect(
              find.descendant(of: dashboardFinder, matching: find.byType(ElevatedButton)),
              findsNothing,
            );
            expect(
              find.descendant(of: dashboardFinder, matching: find.byType(TextButton)),
              findsNothing,
            );
            expect(
              find.descendant(of: dashboardFinder, matching: find.byType(OutlinedButton)),
              findsNothing,
            );

            // 2. Cabeçalhos dos cards de gráfico legíveis e dentro das restrições do card.
            final tituloTolerancia = 'Tolerância de Ordens em ${hoje.year}';
            final toleranciaTitleFinder = find.text(tituloTolerancia);
            await tester.ensureVisible(toleranciaTitleFinder);
            await tester.pumpAndSettle();
            final toleranciaCardFinder = find
                .ancestor(of: toleranciaTitleFinder, matching: find.byType(Container))
                .first;
            _expectFullReadableTitleInsideCard(
              tester,
              cardFinder: toleranciaCardFinder,
              title: tituloTolerancia,
            );
            final expectedMesCounts = <int, int>{
              for (var mes = 1; mes <= 12; mes++) mes: 0,
            };
            for (final ordem in initialWidget.ordens) {
              final prazo = ordem.tolerancia ?? ordem.fimBase;
              if (prazo != null && prazo.year == hoje.year) {
                expectedMesCounts[prazo.month] =
                    (expectedMesCounts[prazo.month] ?? 0) + 1;
              }
            }
            const nomesMeses = [
              'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
              'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
            ];
            for (var i = 0; i < nomesMeses.length; i++) {
              final mesLabelFinder = find.descendant(
                of: toleranciaCardFinder,
                matching: find.text(nomesMeses[i]),
              );
              expect(mesLabelFinder, findsOneWidget);
              final mesRowFinder = find
                  .ancestor(of: mesLabelFinder, matching: find.byType(Row))
                  .first;
              expect(
                find.descendant(
                  of: mesRowFinder,
                  matching: find.text('${expectedMesCounts[i + 1]}'),
                ),
                findsOneWidget,
                reason:
                    'Mês ${nomesMeses[i]} em $tituloTolerancia deve refletir a data de tolerância exata',
              );
            }

            final locaisChartCardFinder = find.byKey(
              OrdemDashboardView.ordensAbertasLocalCardKey,
            );
            await tester.ensureVisible(locaisChartCardFinder);
            await tester.pumpAndSettle();
            _expectFullReadableTitleInsideCard(
              tester,
              cardFinder: locaisChartCardFinder,
              title: 'Ordens Abertas por Local',
            );

            // Em 320/200%, 390/160% e 768/160% (Claro), locais usam layout empilhado sem corte;
            // em 1440/100%, usa layout desktop com Tooltip preservando acesso ao nome completo.
            if (scale >= 1.3) {
              expect(
                find.byKey(OrdemDashboardView.ordensAbertasLocalClaroListKey),
                findsOneWidget,
              );
              const expectedLocais = [
                MapEntry(_kLocalLongoNorte, 3),
                MapEntry(_kLocalLongoSul, 2),
                MapEntry(_kLocalLongoOeste, 1),
              ];
              final cardRect = tester.getRect(locaisChartCardFinder);
              for (var i = 0; i < expectedLocais.length; i++) {
                final rowFinder = find.byKey(
                  OrdemDashboardView.ordensAbertasLocalRowKey(i),
                );
                final labelFinder = find.descendant(
                  of: rowFinder,
                  matching: find.text(expectedLocais[i].key),
                );
                final countFinder = find.descendant(
                  of: rowFinder,
                  matching: find.text('${expectedLocais[i].value}'),
                );
                expect(labelFinder, findsOneWidget);
                expect(countFinder, findsOneWidget);
                final paragraph = tester.renderObject<RenderParagraph>(
                  find.descendant(of: labelFinder, matching: find.byType(RichText)),
                );
                expect(paragraph.didExceedMaxLines, isFalse);
                expect(paragraph.text.toPlainText(), expectedLocais[i].key);
                expect(
                  tester.getRect(countFinder).right,
                  lessThanOrEqualTo(cardRect.right + 0.5),
                );
              }
            } else {
              expect(
                find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
                findsOneWidget,
              );
              final tooltips = tester
                  .widgetList<Tooltip>(
                    find.descendant(
                      of: locaisChartCardFinder,
                      matching: find.byType(Tooltip),
                    ),
                  )
                  .map((t) => t.message)
                  .toList();
              expect(
                tooltips,
                containsAll([_kLocalLongoNorte, _kLocalLongoSul, _kLocalLongoOeste]),
              );
            }

            final tipoTitleFinder = find.text('Ordens por Tipo');
            await tester.ensureVisible(tipoTitleFinder);
            await tester.pumpAndSettle();
            _expectFullReadableTitleInsideCard(
              tester,
              cardFinder: find
                  .ancestor(of: tipoTitleFinder, matching: find.byType(Container))
                  .first,
              title: 'Ordens por Tipo',
            );

            final statusTitleFinder = find.text('Ordens por Status Sistema');
            await tester.ensureVisible(statusTitleFinder);
            await tester.pumpAndSettle();
            _expectFullReadableTitleInsideCard(
              tester,
              cardFinder: find
                  .ancestor(of: statusTitleFinder, matching: find.byType(Container))
                  .first,
              title: 'Ordens por Status Sistema',
            );

            // 3. Seção de prazo (críticas/atrasadas + em risco) sem corte.
            final prazoCardFinder = find.byKey(
              OrdemDashboardView.prazoSectionCardKey,
            );
            await tester.ensureVisible(prazoCardFinder);
            await tester.pumpAndSettle();
            _expectFullReadableTitleInsideCard(
              tester,
              cardFinder: prazoCardFinder,
              title: 'Ordens Críticas / Atrasadas (1)',
            );
            expect(
              find.descendant(
                of: prazoCardFinder,
                matching: find.text('2 em risco (<30d)'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: prazoCardFinder,
                matching: find.text(_kOrdemLongaNorte),
              ),
              findsOneWidget,
            );

            // 4. Top 5 Locais e Top 5 GPMs com nomes completos, valores e sem overflow.
            final topLocaisCardFinder = find.byKey(OrdemDashboardView.topLocaisCardKey);
            await tester.ensureVisible(topLocaisCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topLocaisCardFinder,
              cardTitle: 'Top 5 Locais com Mais Ordens',
              expectedEntries: const [
                MapEntry(_kLocalLongoNorte, 3),
                MapEntry(_kLocalLongoSul, 2),
                MapEntry(_kLocalLongoOeste, 1),
              ],
              absentLabels: const ['Local Fictício Fora da Janela'],
            );

            final topGpmsCardFinder = find.byKey(OrdemDashboardView.topGpmsCardKey);
            await tester.ensureVisible(topGpmsCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topGpmsCardFinder,
              cardTitle: 'Top 5 GPMs com Mais Ordens',
              expectedEntries: const [
                MapEntry('GPM-210', 3),
                MapEntry('GPM-310', 2),
                MapEntry('GPM-410', 1),
              ],
              absentLabels: const ['GPM-999'],
            );

            // 5. Exercita a busca pelo pai OrdemView (por local longo) e confere dados exatos depois.
            query.value = 'Unidade Fictícia Sul';
            await tester.pumpAndSettle();

            final filteredSulWidget =
                tester.widget<OrdemDashboardView>(dashboardFinder);
            expect(
              filteredSulWidget.ordens.map((o) => o.id).toList(),
              unorderedEquals(['ord-4', 'ord-5']),
            );

            _expectKpiCard(tester, dashboardFinder, title: 'Total', value: '2');
            _expectKpiCard(tester, dashboardFinder, title: 'Abertas', value: '2');
            _expectKpiCard(tester, dashboardFinder, title: 'Atrasadas', value: '0');
            _expectKpiCard(tester, dashboardFinder, title: 'Em Risco', value: '1');

            await tester.ensureVisible(topLocaisCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topLocaisCardFinder,
              cardTitle: 'Top 5 Locais com Mais Ordens',
              expectedEntries: const [MapEntry(_kLocalLongoSul, 2)],
              absentLabels: const [_kLocalLongoNorte, _kLocalLongoOeste],
            );

            await tester.ensureVisible(topGpmsCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topGpmsCardFinder,
              cardTitle: 'Top 5 GPMs com Mais Ordens',
              expectedEntries: const [MapEntry('GPM-310', 2)],
              absentLabels: const ['GPM-210', 'GPM-410'],
            );

            // 6. Busca por número de ordem longo e limpeza da busca restaurando totais exatos.
            query.value = _kOrdemLongaNorte;
            await tester.pumpAndSettle();

            final filteredOneWidget =
                tester.widget<OrdemDashboardView>(dashboardFinder);
            expect(filteredOneWidget.ordens.map((o) => o.id).toList(), ['ord-1']);
            _expectKpiCard(tester, dashboardFinder, title: 'Total', value: '1');
            _expectKpiCard(tester, dashboardFinder, title: 'Atrasadas', value: '1');
            _expectKpiCard(tester, dashboardFinder, title: 'Em Risco', value: '0');

            await tester.ensureVisible(topLocaisCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topLocaisCardFinder,
              cardTitle: 'Top 5 Locais com Mais Ordens',
              expectedEntries: const [MapEntry(_kLocalLongoNorte, 1)],
              absentLabels: const [_kLocalLongoSul, _kLocalLongoOeste],
            );

            query.value = '';
            await tester.pumpAndSettle();
            expect(
              tester.widget<OrdemDashboardView>(dashboardFinder).ordens.length,
              6,
            );
            _expectKpiCard(tester, dashboardFinder, title: 'Total', value: '6');
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(
            overflowIssues,
            isEmpty,
            reason: 'Overflow detectado em $label: ${overflowIssues.join(' | ')}',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva temas AXIA e Escuro em 768×1024 com TextScaler 1.6 e filtro de abertas/todas',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);

        tester.view.physicalSize = const Size(768, 1024);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final now = DateTime.now();
        final hoje = DateTime(now.year, now.month, now.day);
        final ordens = _buildOrdensFicticias(hoje);

        for (final appTheme in [AppTheme.axia, AppTheme.dark]) {
          await ThemeService.saveTheme(appTheme);

          final overflowIssues = <String>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final message = details.exceptionAsString();
            if (message.contains('RenderFlex overflowed') ||
                message.contains('overflowed by')) {
              overflowIssues.add(message.split('\n').first);
              return;
            }
            previousOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: _realTheme(appTheme),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.6),
                  ),
                  child: child!,
                ),
                home: OrdemView(
                  key: ValueKey('ordem_view_${appTheme.name}'),
                  ordensIniciais: ordens,
                  modoVisualizacao: 'dashboard',
                  dataInicioInicial: _diaRelativo(hoje, -30),
                  dataFimInicial: _diaRelativo(hoje, 90),
                  clock: () => hoje,
                ),
              ),
            );
            await tester.pumpAndSettle();

            final dashboardFinder = find.byType(OrdemDashboardView);
            expect(dashboardFinder, findsOneWidget);
            expect(
              find.byKey(OrdemDashboardView.ordensAbertasLocalLegacyListKey),
              findsOneWidget,
              reason: 'Tema $appTheme deve preservar lista legada em Ordens Abertas por Local',
            );

            // Alterna filtro de situação para 'Todas' no OrdemView e valida contagem de concluída.
            await tester.tap(find.byIcon(Icons.all_inclusive).first);
            await tester.pumpAndSettle();

            expect(
              tester.widget<OrdemDashboardView>(dashboardFinder).ordens.length,
              7,
            );
            _expectKpiCard(tester, dashboardFinder, title: 'Total', value: '7');
            _expectKpiCard(tester, dashboardFinder, title: 'Abertas', value: '6');
            _expectKpiCard(tester, dashboardFinder, title: 'Concluídas', value: '1');

            final topLocaisCardFinder = find.byKey(OrdemDashboardView.topLocaisCardKey);
            await tester.ensureVisible(topLocaisCardFinder);
            await tester.pumpAndSettle();
            _expectRankingCardEntries(
              tester,
              cardFinder: topLocaisCardFinder,
              cardTitle: 'Top 5 Locais com Mais Ordens',
              expectedEntries: const [
                MapEntry(_kLocalLongoNorte, 4),
                MapEntry(_kLocalLongoSul, 2),
                MapEntry(_kLocalLongoOeste, 1),
              ],
            );

            // Mesmo em 'Todas', Ordens Abertas por Local mantém somente as 3 abertas do Norte (exclui ENCE).
            final locaisCardFinder = find.byKey(
              OrdemDashboardView.ordensAbertasLocalCardKey,
            );
            await tester.ensureVisible(locaisCardFinder);
            await tester.pumpAndSettle();
            final norteRowFinder = find.byKey(
              OrdemDashboardView.ordensAbertasLocalRowKey(0),
            );
            expect(
              find.descendant(of: norteRowFinder, matching: find.text('3')),
              findsOneWidget,
            );
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(
            overflowIssues,
            isEmpty,
            reason: 'Overflow no tema $appTheme: ${overflowIssues.join(' | ')}',
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
