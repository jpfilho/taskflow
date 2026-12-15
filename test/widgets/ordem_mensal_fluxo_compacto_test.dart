import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/common/sap_table_style.dart';
import 'package:task2026/widgets/ordem_view.dart';
import 'package:task2026/widgets/ordem_visao_mensal_view.dart';

import '../helpers/real_font_loader.dart';

/// Fixture base da auditoria UI-SAP-009 (dados exclusivamente fictícios).
List<Ordem> _criarOrdensAuditoria(int ano) => [
      Ordem(
        id: 'norte',
        ordem: '40009988776655-EXT',
        local: 'Subestação Metropolitana Norte Setor de Transformação 500 kV',
        sala: 'Sala de proteção e controle do setor leste',
        textoBreve:
            'Inspeção de proteções durante a programação do início do ano',
        inicioBase: DateTime(ano, 1, 30),
        fimBase: DateTime(ano, 2, 4),
        tolerancia: DateTime(ano, 1, 31),
        statusSistema: 'ABER',
        tipo: 'YPM1',
      ),
      Ordem(
        id: 'sul',
        ordem: '400002012345',
        local: 'Subestação Experimental Sul 230 kV',
        sala: 'Sala 02',
        textoBreve: 'Teste de medição com a equipe de operação',
        inicioBase: DateTime(ano, 2, 14),
        fimBase: DateTime(ano, 2, 16),
        tolerancia: DateTime(ano, 2, 28),
        statusSistema: 'EXEC',
        tipo: 'YPM2',
      ),
      Ordem(
        id: 'oeste',
        ordem: '400003023456',
        local: 'Torre de demonstração oeste',
        inicioBase: DateTime(ano, 3, 12),
        fimBase: DateTime(ano, 3, 18),
        tolerancia: DateTime(ano, 3, 30),
        statusSistema: 'ABER',
        tipo: 'YPM1',
      ),
      Ordem(
        id: 'leste',
        ordem: '400001012349',
        local: 'Unidade fictícia Leste',
        inicioBase: DateTime(ano + 1, 1, 12),
        fimBase: DateTime(ano + 1, 1, 18),
        tolerancia: DateTime(ano + 1, 1, 30),
        statusSistema: 'ABER',
        tipo: 'YPM1',
      ),
      Ordem(
        id: 'sem-data',
        ordem: '400000000001',
        statusSistema: 'ABER',
        tipo: 'YPM1',
      ),
    ];

/// Amplia a fixture de auditoria para > 50 linhas no recorte (58 ordens),
/// incluindo datas ausentes (inclusive apenas com tolerância) e mês limítrofe
/// na virada de exercício (29/12..03/01).
List<Ordem> _criarOrdensAmpliadas58(int ano) {
  final lista = <Ordem>[
    ..._criarOrdensAuditoria(ano),
    Ordem(
      id: 'sem-data-com-tol',
      ordem: '400000000002',
      local: 'SE Apoio Sem Datas',
      textoBreve: 'Ordem apenas com tolerância e sem início/fim base',
      tolerancia: DateTime(ano, 2, 20),
      statusSistema: 'ABER',
      tipo: 'YPM1',
    ),
    Ordem(
      id: 'sem-data-vazia',
      ordem: '400000000003',
      statusSistema: 'ABER',
      tipo: 'YPM2',
    ),
  ];

  // 50 ordens adicionais distribuídas de abril a novembro do ano corrente
  for (var i = 1; i <= 50; i++) {
    final mes = 4 + ((i - 1) % 8); // 4 (Abr) .. 11 (Nov)
    final diaInicio = 1 + ((i - 1) % 20);
    final numero = '40005500${i.toString().padLeft(4, '0')}';
    lista.add(
      Ordem(
        id: 'extra-$i',
        ordem: numero,
        local: 'Subestação Fictícia Setor ${(i % 5) + 1}',
        sala: 'Sala ${(i % 4) + 1}',
        textoBreve: 'Inspeção programada lote sintético #$i',
        inicioBase: DateTime(ano, mes, diaInicio),
        fimBase: DateTime(ano, mes, diaInicio + 2),
        tolerancia: DateTime(ano, mes, diaInicio + 5),
        statusSistema: 'ABER',
        tipo: i.isEven ? 'YPM1' : 'YPM2',
      ),
    );
  }

  // 58ª ordem atravessando Dezembro do ano corrente e Janeiro do próximo ano
  lista.add(
    Ordem(
      id: 'virada-ano',
      ordem: '400099990058',
      local: 'Subestação Fronteira Anual 500 kV',
      sala: 'Sala de Controle 58',
      textoBreve: 'Manutenção em fronteira de exercício dezembro/janeiro',
      inicioBase: DateTime(ano, 12, 29),
      fimBase: DateTime(ano + 1, 1, 3),
      tolerancia: DateTime(ano + 1, 1, 10),
      statusSistema: 'ABER',
      tipo: 'YPM1',
    ),
  );

  return lista;
}

Finder _mesCardFinder(String mesCurto, int quantidade) {
  final mensal = find.byType(OrdemVisaoMensalView);
  return find.descendant(
    of: mensal,
    matching: find.byWidgetPredicate(
      (w) =>
          w is Tooltip &&
          (w.message ?? '').startsWith('$mesCurto: $quantidade ordem(ns)'),
    ),
  );
}

Finder _registroMensalFinder(String numeroOrdem) {
  return find.descendant(
    of: find.byType(OrdemVisaoMensalView),
    matching: find.text(numeroOrdem),
  );
}

Finder _scrollableVerticalMensal() {
  return find
      .descendant(
        of: find.byType(OrdemVisaoMensalView),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .first;
}

Future<void> _rolarMensalAoTopo(WidgetTester tester) async {
  final scrollable = _scrollableVerticalMensal();
  if (scrollable.evaluate().isEmpty) return;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _rolarMensalAteEncontrar(
  WidgetTester tester,
  Finder target, {
  double delta = 220,
  int maxScrolls = 50,
}) async {
  if (target.evaluate().isNotEmpty) return;
  await tester.scrollUntilVisible(
    target,
    delta,
    maxScrolls: maxScrolls,
    scrollable: _scrollableVerticalMensal(),
  );
  await tester.pumpAndSettle();
}

void _verificarBarraMensalSemPaginacao(int totalRecorte) {
  expect(find.byKey(const ValueKey('ordens_mensal_context_bar')), findsOneWidget);
  final labelEsperado =
      '${SapTableStyle.formatPtBrInt(totalRecorte)} ${totalRecorte == 1 ? 'ordem' : 'ordens'} no recorte';
  expect(find.text(labelEsperado), findsOneWidget);
  expect(find.textContaining('nesta página'), findsNothing);
  expect(find.textContaining('Página '), findsNothing);
  expect(find.textContaining('Linhas por página'), findsNothing);
  expect(find.byTooltip('Página anterior'), findsNothing);
  expect(find.byTooltip('Próxima página'), findsNothing);
  expect(
    find.byKey(const ValueKey('ordens_rows_per_page_dropdown')),
    findsNothing,
  );
}

Future<void> _configurarAmbienteClaro(
  WidgetTester tester, {
  required double largura,
  required double altura,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(AppTheme.light);
  addTearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });
  await tester.runAsync(loadRealTestFonts);
  tester.view.physicalSize = Size(largura, altura);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapTemaClaro({
  required double escala,
  required Widget home,
}) {
  final tema = TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: tema.copyWith(textTheme: tema.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(escala),
      ),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  final cenarios = [
    (320.0, 640.0, 2.0),
    (390.0, 844.0, 1.6),
    (768.0, 1024.0, 1.6),
    (1440.0, 900.0, 1.0),
  ];

  group('UI-SAP-009 Ordens SAP > Mês a Mês no contexto real de OrdemView (Claro)', () {
    for (final (largura, altura, escala) in cenarios) {
      testWidgets(
        'fluxo completo consulta sem edição sem overflow em ${largura.toInt()}×${altura.toInt()} a ${(escala * 100).round()}%',
        (tester) async {
          await _configurarAmbienteClaro(
            tester,
            largura: largura,
            altura: altura,
          );

          final ano = DateTime.now().year;
          final ordens = _criarOrdensAuditoria(ano);
          final busca = ValueNotifier<String?>(null);
          addTearDown(busca.dispose);

          final overflows = <String>{};
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString().split('\n').first;
            if (msg.contains('RenderFlex overflowed')) {
              overflows.add(msg);
              return;
            }
            originalOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              _wrapTemaClaro(
                escala: escala,
                home: ValueListenableBuilder<String?>(
                  valueListenable: busca,
                  builder: (context, consulta, _) => OrdemView(
                    ordensIniciais: ordens,
                    modoVisualizacao: 'mensal',
                    searchQuery: consulta,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final mensalFinder = find.byType(OrdemVisaoMensalView);
            expect(mensalFinder, findsOneWidget);
            expect(tester.widget<OrdemVisaoMensalView>(mensalFinder).canEdit, isFalse);

            // Sem ações de edição para perfil de consulta
            expect(find.text('Criar tarefa'), findsNothing);
            expect(find.text('Editar tarefa'), findsNothing);
            expect(find.text('Vincular tarefa'), findsNothing);
            expect(find.byTooltip('Criar tarefa'), findsNothing);
            expect(find.byTooltip('Editar tarefa'), findsNothing);
            expect(find.byTooltip('Vincular a tarefa existente'), findsNothing);

            // Preservação das colunas na matriz desktop/tablet (>= 600 px)
            if (largura >= 600) {
              expect(find.text('Ordem / Descrição'), findsOneWidget);
              expect(find.text('Local'), findsOneWidget);
              expect(find.text('Sala'), findsOneWidget);
              expect(find.text('Status'), findsOneWidget);
              expect(find.text('Período'), findsOneWidget);
              expect(find.text('Tolerância'), findsOneWidget);
              expect(find.text('Ações'), findsOneWidget);
            }

            // Barra do pai comunica total do recorte sem paginação
            _verificarBarraMensalSemPaginacao(5);

            // Cabeçalho e indicadores iniciais alcançáveis
            expect(find.text('Programação Global — $ano'), findsOneWidget);
            expect(find.text('3 em $ano'), findsOneWidget);
            expect(find.text('1 sem início/fim'), findsOneWidget);
            expect(_mesCardFinder('Jan', 1), findsOneWidget);
            expect(_mesCardFinder('Fev', 2), findsOneWidget);
            expect(_mesCardFinder('Mar', 1), findsOneWidget);

            // Tocar em Fevereiro (alcançável inclusive a 320×640 @ 200%)
            final fevereiro = _mesCardFinder('Fev', 2);
            await tester.ensureVisible(fevereiro);
            await tester.pumpAndSettle();
            expect(
              fevereiro.hitTestable(),
              findsOneWidget,
              reason: 'O cartão de Fevereiro precisa responder ao toque.',
            );
            await tester.tap(fevereiro.hitTestable());
            await tester.pumpAndSettle();

            // Chip Mês: Fev ativo no cabeçalho, ordem atravessando Jan/Fev presente na lista e Mar ausente
            await _rolarMensalAoTopo(tester);
            expect(find.widgetWithText(InputChip, 'Mês: Fev'), findsOneWidget);
            expect(_registroMensalFinder(ordens[2].ordem), findsNothing);
            final ordemFronteira = _registroMensalFinder(ordens[0].ordem);
            await _rolarMensalAteEncontrar(tester, ordemFronteira);
            expect(
              ordemFronteira,
              findsOneWidget,
              reason: 'Ordem 30/01..04/02 deve aparecer ao filtrar Fevereiro.',
            );
            expect(_registroMensalFinder(ordens[2].ordem), findsNothing);
            // Barra do pai mantém total geral do recorte sem paginação
            _verificarBarraMensalSemPaginacao(5);

            // Percorrer lista filtrada e abrir detalhe da ordem
            await tester.ensureVisible(ordemFronteira);
            await tester.pumpAndSettle();
            expect(ordemFronteira.hitTestable(), findsOneWidget);
            await tester.tap(ordemFronteira.hitTestable());
            await tester.pumpAndSettle();

            final detalheDialog = find.byType(OrdemDetalhesDialog);
            expect(detalheDialog, findsOneWidget);
            Navigator.of(tester.element(detalheDialog)).pop();
            await tester.pumpAndSettle();
            expect(detalheDialog, findsNothing);

            // Retornar ao topo e limpar o chip clicando em Remover
            await _rolarMensalAoTopo(tester);
            final removerChip = find.byTooltip('Remover');
            expect(removerChip, findsOneWidget);
            await tester.ensureVisible(removerChip);
            await tester.pumpAndSettle();
            expect(removerChip.hitTestable(), findsOneWidget);
            await tester.tap(removerChip.hitTestable());
            await tester.pumpAndSettle();
            expect(find.widgetWithText(InputChip, 'Mês: Fev'), findsNothing);

            // Confirmar que a ordem de Março voltou à lista
            final ordemMarco = _registroMensalFinder(ordens[2].ordem);
            await tester.scrollUntilVisible(
              ordemMarco,
              250,
              scrollable: _scrollableVerticalMensal(),
            );
            await tester.pumpAndSettle();
            expect(ordemMarco, findsOneWidget);

            // Aplicar busca pelo pai e conferir recorte atualizado sem paginação
            busca.value = ordens[1].ordem;
            await tester.pumpAndSettle();
            _verificarBarraMensalSemPaginacao(1);
            expect(
              tester.widget<OrdemVisaoMensalView>(mensalFinder).ordens.map((o) => o.id),
              ['sul'],
            );
            expect(_registroMensalFinder(ordens[0].ordem), findsNothing);
            await _rolarMensalAoTopo(tester);
            await _rolarMensalAteEncontrar(tester, _mesCardFinder('Jan', 0));
            expect(_mesCardFinder('Jan', 0), findsOneWidget);
            expect(_mesCardFinder('Fev', 1), findsOneWidget);

            // Limpar busca pelo pai
            busca.value = null;
            await tester.pumpAndSettle();
            _verificarBarraMensalSemPaginacao(5);

            // Trocar para próximo ano (com ordem em janeiro)
            final proxAnoBtn = find.byTooltip('Próximo ano');
            await tester.ensureVisible(proxAnoBtn);
            await tester.pumpAndSettle();
            await tester.tap(proxAnoBtn.hitTestable());
            await tester.pumpAndSettle();
            expect(find.text('Programação Global — ${ano + 1}'), findsOneWidget);
            await _rolarMensalAteEncontrar(tester, _mesCardFinder('Jan', 1));
            expect(_mesCardFinder('Jan', 1), findsOneWidget);
            expect(_mesCardFinder('Fev', 0), findsOneWidget);

            // Trocar para ano vazio (ano + 2)
            await tester.tap(find.byTooltip('Próximo ano').hitTestable());
            await tester.pumpAndSettle();
            final vazioTexto = find.text('Nenhuma ordem com início/fim em ${ano + 2}');
            await _rolarMensalAteEncontrar(tester, vazioTexto);
            expect(vazioTexto, findsOneWidget);
            await tester.ensureVisible(vazioTexto);
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(overflows, isEmpty, reason: overflows.join('\n'));
        },
      );
    }
  });

  group('UI-SAP-009 Cenários ampliados: >50 linhas, vazios, tolerância e precedência', () {
    for (final (largura, altura, escala) in [
      (320.0, 640.0, 2.0),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'mais de 50 linhas (58 ordens) sem paginação, datas ausentes, fronteira anual e rolagem completa em ${largura.toInt()}×${altura.toInt()}',
        (tester) async {
          await _configurarAmbienteClaro(
            tester,
            largura: largura,
            altura: altura,
          );

          final ano = DateTime.now().year;
          final ordens58 = _criarOrdensAmpliadas58(ano);
          expect(ordens58.length, 58);

          final overflows = <String>{};
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString().split('\n').first;
            if (msg.contains('RenderFlex overflowed')) {
              overflows.add(msg);
              return;
            }
            originalOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              _wrapTemaClaro(
                escala: escala,
                home: OrdemView(
                  ordensIniciais: ordens58,
                  modoVisualizacao: 'mensal',
                ),
              ),
            );
            await tester.pumpAndSettle();

            final mensalFinder = find.byType(OrdemVisaoMensalView);
            expect(tester.widget<OrdemVisaoMensalView>(mensalFinder).ordens.length, 58);
            expect(tester.widget<OrdemVisaoMensalView>(mensalFinder).canEdit, isFalse);

            // Mesmo acima de 50 linhas, Mensal não pagina e exibe total do recorte
            _verificarBarraMensalSemPaginacao(58);

            // 3 ordens sem datas de início/fim (incluindo a que só tem tolerância)
            expect(find.text('54 em $ano'), findsOneWidget);
            expect(find.text('3 sem início/fim'), findsOneWidget);
            // Tolerância sozinha não distribui ordem em Fevereiro (continua 2)
            expect(_mesCardFinder('Fev', 2), findsOneWidget);
            // Fronteira 29/12..03/01 conta em Dezembro do ano corrente
            expect(_mesCardFinder('Dez', 1), findsOneWidget);

            // Percorrer toda a lista além da 50ª ordem até a 58ª (fronteira anual)
            final ultimaOrdem = _registroMensalFinder('400099990058');
            await tester.scrollUntilVisible(
              ultimaOrdem,
              600,
              maxScrolls: 60,
              scrollable: _scrollableVerticalMensal(),
            );
            await tester.pumpAndSettle();
            expect(ultimaOrdem.hitTestable(), findsOneWidget);

            // Abrir detalhes da 58ª ordem
            await tester.tap(ultimaOrdem.hitTestable());
            await tester.pumpAndSettle();
            final detalhe = find.byType(OrdemDetalhesDialog);
            expect(detalhe, findsOneWidget);
            Navigator.of(tester.element(detalhe)).pop();
            await tester.pumpAndSettle();

            // Avançar para o próximo ano: ordem de fronteira também pertence a Jan/(ano+1)
            await tester.tap(find.byTooltip('Próximo ano').hitTestable());
            await tester.pumpAndSettle();
            expect(find.text('Programação Global — ${ano + 1}'), findsOneWidget);
            expect(_mesCardFinder('Jan', 2), findsOneWidget);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(overflows, isEmpty, reason: overflows.join('\n'));
        },
      );

      testWidgets(
        'conservação do filtro de período de tolerância ativo na barra mensal e limpeza em ${largura.toInt()}×${altura.toInt()}',
        (tester) async {
          await _configurarAmbienteClaro(
            tester,
            largura: largura,
            altura: altura,
          );

          final ano = DateTime.now().year;
          final ordens = _criarOrdensAuditoria(ano);
          final periodoTol = DateTimeRange(
            start: DateTime(ano, 1, 1),
            end: DateTime(ano, 2, 28),
          );

          final overflows = <String>{};
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString().split('\n').first;
            if (msg.contains('RenderFlex overflowed')) {
              overflows.add(msg);
              return;
            }
            originalOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              _wrapTemaClaro(
                escala: escala,
                home: OrdemView(
                  ordensIniciais: ordens,
                  modoVisualizacao: 'mensal',
                  periodoToleranciaInicial: periodoTol,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Apenas norte (31/01) e sul (28/02) entram no período de tolerância
            _verificarBarraMensalSemPaginacao(2);
            final tolBadge = find.byKey(const ValueKey('ordem_periodo_tolerancia_badge'));
            final limparTolBtn = find.byKey(
              const ValueKey('ordem_badge_limpar_periodo_tolerancia'),
            );
            expect(tolBadge, findsOneWidget);
            expect(limparTolBtn, findsOneWidget);
            expect(find.textContaining('Data de tolerância:'), findsOneWidget);

            // Filtrar Fevereiro e limpar por Remover conserva o filtro de tolerância do pai
            final fevereiro = _mesCardFinder('Fev', 2);
            await _rolarMensalAteEncontrar(tester, fevereiro);
            await tester.ensureVisible(fevereiro);
            await tester.pumpAndSettle();
            await tester.tap(fevereiro.hitTestable());
            await tester.pumpAndSettle();

            expect(tolBadge, findsOneWidget);
            _verificarBarraMensalSemPaginacao(2);

            await _rolarMensalAoTopo(tester);
            expect(find.widgetWithText(InputChip, 'Mês: Fev'), findsOneWidget);
            final removerChip = find.byTooltip('Remover');
            expect(removerChip, findsOneWidget);
            await tester.ensureVisible(removerChip);
            await tester.pumpAndSettle();
            await tester.tap(removerChip.hitTestable());
            await tester.pumpAndSettle();
            expect(find.widgetWithText(InputChip, 'Mês: Fev'), findsNothing);
            expect(tolBadge, findsOneWidget);
            _verificarBarraMensalSemPaginacao(2);

            // Filtro interno de alerta "acima da tolerância" também opera sem perder filtro do pai
            final chipAlertaTol = find.widgetWithText(
              FilterChip,
              '1 acima da tolerância',
            );
            await tester.ensureVisible(chipAlertaTol);
            await tester.pumpAndSettle();
            await tester.tap(chipAlertaTol.hitTestable());
            await tester.pumpAndSettle();
            final acimaDaTolerancia = _registroMensalFinder(ordens[0].ordem);
            await _rolarMensalAteEncontrar(tester, acimaDaTolerancia);
            expect(acimaDaTolerancia, findsOneWidget);
            expect(_registroMensalFinder(ordens[1].ordem), findsNothing);
            expect(tolBadge, findsOneWidget);

            // Desativar alerta interno de tolerância e confirmar retorno da segunda ordem
            await _rolarMensalAoTopo(tester);
            await tester.ensureVisible(chipAlertaTol);
            await tester.pumpAndSettle();
            await tester.tap(chipAlertaTol.hitTestable());
            await tester.pumpAndSettle();
            final segundaOrdem = _registroMensalFinder(ordens[1].ordem);
            await tester.scrollUntilVisible(
              segundaOrdem,
              250,
              scrollable: _scrollableVerticalMensal(),
            );
            await tester.pumpAndSettle();
            expect(segundaOrdem, findsOneWidget);

            // Limpar filtro de período de tolerância pela ação da barra do pai
            await tester.tap(limparTolBtn.hitTestable());
            await tester.pumpAndSettle();
            expect(tolBadge, findsNothing);
            _verificarBarraMensalSemPaginacao(5);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(overflows, isEmpty, reason: overflows.join('\n'));
        },
      );
    }

    testWidgets(
      'recorte vazio em 320×640 a 200% sem overflow e sem paginação',
      (tester) async {
        await _configurarAmbienteClaro(
          tester,
          largura: 320,
          altura: 640,
        );

        final overflows = <String>{};
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString().split('\n').first;
          if (msg.contains('RenderFlex overflowed')) {
            overflows.add(msg);
            return;
          }
          originalOnError?.call(details);
        };

        try {
          await tester.pumpWidget(
            _wrapTemaClaro(
              escala: 2.0,
              home: const OrdemView(
                ordensIniciais: [],
                modoVisualizacao: 'mensal',
              ),
            ),
          );
          await tester.pumpAndSettle();

          _verificarBarraMensalSemPaginacao(0);
          expect(find.text('Nenhuma ordem encontrada'), findsOneWidget);
        } finally {
          FlutterError.onError = originalOnError;
        }

        expect(overflows, isEmpty, reason: overflows.join('\n'));
      },
    );

    for (final (largura, altura, escala) in [
      (320.0, 640.0, 2.0),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'precedência das datas da tarefa vinculada, tolerância apenas como alerta e permissões de consulta em ${largura.toInt()}×${altura.toInt()}',
        (tester) async {
          await _configurarAmbienteClaro(
            tester,
            largura: largura,
            altura: altura,
          );

          final ano = DateTime.now().year;
          final visualizadas = <String>[];
          final ordens = [
            Ordem(
              id: 'ord-prec',
              ordem: '400077770001',
              local: 'Subestação Precedência 500 kV',
              sala: 'Sala Relés',
              textoBreve: 'Tarefa vinculada desloca mês base de janeiro para março',
              inicioBase: DateTime(ano, 1, 10),
              fimBase: DateTime(ano, 1, 12),
              tolerancia: DateTime(ano, 2, 1),
              statusSistema: 'ABER',
              tipo: 'YPM1',
            ),
          ];
          final vinculos = <String, List<Map<String, dynamic>>>{
            'ord-prec': [
              {
                'tarefa': {
                  'id': 'task-prec-1',
                  'tarefa': 'Execução reprogramada para março',
                  'data_inicio': DateTime(ano, 3, 5).toIso8601String(),
                  'data_fim': DateTime(ano, 3, 8).toIso8601String(),
                },
              },
            ],
          };

          await tester.pumpWidget(
            _wrapTemaClaro(
              escala: escala,
              home: Scaffold(
                body: OrdemVisaoMensalView(
                  ordens: ordens,
                  ordensProgramadasInfo: vinculos,
                  canEdit: false,
                  onVisualizarTarefa: visualizadas.add,
                  onCriarTarefa: (_) {},
                  onVincularTarefa: (_) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Distribuição usa datas da tarefa vinculada (Março), não datas base (Janeiro) nem tolerância (Fevereiro)
          expect(_mesCardFinder('Jan', 0), findsOneWidget);
          expect(_mesCardFinder('Fev', 0), findsOneWidget);
          expect(_mesCardFinder('Mar', 1), findsOneWidget);
          expect(
            find.widgetWithText(FilterChip, '1 acima da tolerância'),
            findsOneWidget,
          );

          // Permissões de consulta: apenas visualizar tarefa é permitido
          expect(find.text('Criar tarefa'), findsNothing);
          expect(find.text('Editar tarefa'), findsNothing);
          expect(find.text('Vincular tarefa'), findsNothing);
          expect(find.byTooltip('Criar tarefa'), findsNothing);
          expect(find.byTooltip('Editar tarefa'), findsNothing);
          expect(find.byTooltip('Vincular a tarefa existente'), findsNothing);

          final verTarefa = largura < 600
              ? find.text('Ver tarefa')
              : find.byTooltip('Visualizar tarefa');
          await tester.ensureVisible(verTarefa);
          await tester.pumpAndSettle();
          await tester.tap(verTarefa.hitTestable());
          await tester.pumpAndSettle();
          expect(visualizadas, ['task-prec-1']);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
