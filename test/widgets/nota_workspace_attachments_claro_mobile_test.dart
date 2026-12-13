import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_breakpoints.dart';
import 'package:task2026/design_system/theme/taskflow_theme_extension.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_attachments_tab.dart';

class _FakeNotaSapAnaliseService implements NotaSapAnaliseService {
  _FakeNotaSapAnaliseService({
    required this.anexos,
    required this.usosNaAnalise,
  });

  final List<NotaSapAnexo> anexos;
  final Map<String, List<NotaTipoVinculoEvidencia>> usosNaAnalise;

  int listarAnexosCalls = 0;
  int buscarUsoCalls = 0;

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async {
    listarAnexosCalls++;
    return anexos;
  }

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>> buscarUsoDosAnexos(
    String notaSapId,
  ) async {
    buscarUsoCalls++;
    return usosNaAnalise;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Chamada não esperada no serviço fake offline: ${invocation.memberName}',
    );
  }
}

const _pdfSapNome = 'Laudo Termografia Transformador.pdf';
const _docSapNome = 'Procedimento Bloqueio Subestação.docx';
const _pdfTaskFlowNome = 'Relatório Inspeção Campo.pdf';

List<NotaSapAnexo> _criarAnexosFicticiosPdfDoc() {
  return [
    NotaSapAnexo(
      id: 'anexo-pdf-sap',
      notaSapId: 'nota-1',
      nomeArquivo: 'laudo_termografia_transformador.pdf',
      nomeOriginal: _pdfSapNome,
      tipoArquivo: NotaAnexoTipo.pdf,
      caminhoArquivo: 'notas/nota-1/laudo_termografia_transformador.pdf',
      tamanhoBytes: 245760,
      mimeType: 'application/pdf',
      origem: 'SAP',
      relevanteAnalise: true,
      createdAt: DateTime(2026, 3, 10, 9, 30),
    ),
    NotaSapAnexo(
      id: 'anexo-doc-sap',
      notaSapId: 'nota-1',
      nomeArquivo: 'procedimento_bloqueio_subestacao.docx',
      nomeOriginal: _docSapNome,
      tipoArquivo: NotaAnexoTipo.documento,
      caminhoArquivo: 'notas/nota-1/procedimento_bloqueio_subestacao.docx',
      tamanhoBytes: 98304,
      mimeType:
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      origem: 'SAP',
      relevanteAnalise: true,
      createdAt: DateTime(2026, 3, 9, 14, 15),
    ),
    NotaSapAnexo(
      id: 'anexo-pdf-tf',
      notaSapId: 'nota-1',
      nomeArquivo: 'relatorio_inspecao_campo.pdf',
      nomeOriginal: _pdfTaskFlowNome,
      tipoArquivo: NotaAnexoTipo.pdf,
      caminhoArquivo: 'notas/nota-1/relatorio_inspecao_campo.pdf',
      tamanhoBytes: 51200,
      mimeType: 'application/pdf',
      origem: 'TASKFLOW',
      relevanteAnalise: false,
      createdAt: DateTime(2026, 3, 8, 11, 0),
    ),
  ];
}

Map<String, List<NotaTipoVinculoEvidencia>> _criarUsosNaAnaliseFicticios() {
  return const {
    'anexo-pdf-sap': [NotaTipoVinculoEvidencia.diagnostico],
  };
}

const _metricasEsperadas = <({String title, String value})>[
  (title: 'Total Geral', value: '3'),
  (title: '★ Relevantes', value: '2'),
  (title: '📎 Na Análise', value: '1'),
  (title: 'Imagens / Fotos', value: '0'),
  (title: 'Laudos & PDFs', value: '3'),
  (title: 'Origem SAP', value: '2'),
];

const _metricasEsperadasClaroEstreito = <({String title, String value})>[
  (title: 'Total Geral', value: '3'),
  (title: 'Relevantes', value: '2'),
  (title: 'Na Análise', value: '1'),
  (title: 'Imagens / Fotos', value: '0'),
  (title: 'Laudos & PDFs', value: '3'),
  (title: 'Origem SAP', value: '2'),
];

const _tituloHeader = 'Workspace de Evidências Técnicas';
const _seloCritico = '2 evidência(s) crítica(s)';
const _descricaoHeader =
    'Documentação visual e técnica para apoio a diagnóstico, escopo, segurança e materiais da Nota SAP.';

Finder _findHeaderCard() {
  return find.descendant(
    of: find.byType(NotaWorkspaceAttachmentsTab),
    matching: find.ancestor(
      of: find.text(_tituloHeader),
      matching: find.byType(Container),
    ),
  );
}

Finder _findNovoAnexoButton() {
  return find.ancestor(
    of: find.descendant(
      of: _findHeaderCard(),
      matching: find.text('Novo Anexo'),
    ),
    matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
  );
}

Finder _findMetricCard(String title) {
  return find.ancestor(
    of: find.descendant(
      of: _findHeaderCard(),
      matching: find.text(title),
    ),
    matching: find.byType(InkWell),
  );
}

Future<void> _pumpAttachmentsTab(
  WidgetTester tester, {
  required AppTheme appTheme,
  required double width,
  double height = 1600,
  double textScale = 1.0,
  required _FakeNotaSapAnaliseService service,
}) async {
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(appTheme);

  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: NotaWorkspaceAttachmentsTab(
          notaSapId: 'nota-1',
          service: service,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Usado exclusivamente no baseline legado de AXIA estreito (fora do recorte
/// Claro estreito), onde a apresentação legada em Row é preservada sem alterações.
Future<void> _runIgnoringLegacyNonClaroOverflow(
  Future<void> Function() body,
) async {
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final isRenderFlexOverflow = details.exceptionAsString().contains(
      'A RenderFlex overflowed',
    );
    if (!isRenderFlexOverflow) {
      previousOnError?.call(details);
    }
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previousOnError;
  }
}

void _expectNoWidgetFlexOverflow(WidgetTester tester) {
  final root = find.byType(NotaWorkspaceAttachmentsTab);
  expect(root, findsOneWidget);

  final flexDescendants = find.descendant(
    of: root,
    matching: find.byWidgetPredicate((widget) => widget is Flex),
  );
  expect(flexDescendants, findsAtLeastNWidgets(1));

  for (final element in flexDescendants.evaluate()) {
    expect(
      element.renderObject?.toStringShort(),
      isNot(contains('OVERFLOWING')),
      reason: 'Nenhum Flex do widget pode sofrer overflow.',
    );
  }
}

void _expectClaroNarrowHeaderAndMetrics(
  WidgetTester tester, {
  required double viewportWidth,
}) {
  _expectNoWidgetFlexOverflow(tester);
  expect(tester.takeException(), isNull);

  final header = _findHeaderCard();
  final headerRect = tester.getRect(header);
  expect(headerRect.left, greaterThanOrEqualTo(0));
  expect(headerRect.right, lessThanOrEqualTo(viewportWidth + 0.5));

  final tituloFinder = find.descendant(
    of: header,
    matching: find.text(_tituloHeader),
  );
  final seloFinder = find.descendant(
    of: header,
    matching: find.text(_seloCritico),
  );
  final descricaoFinder = find.descendant(
    of: header,
    matching: find.text(_descricaoHeader),
  );
  final botaoFinder = _findNovoAnexoButton();

  expect(tituloFinder, findsOneWidget);
  expect(seloFinder, findsOneWidget);
  expect(descricaoFinder, findsOneWidget);
  expect(botaoFinder, findsOneWidget);

  final lightColors = ThemeService.getThemeData(
    AppTheme.light,
  ).extension<TaskFlowThemeExtension>()!.colors;

  final tituloText = tester.widget<Text>(tituloFinder);
  final seloText = tester.widget<Text>(seloFinder);
  final descricaoText = tester.widget<Text>(descricaoFinder);
  expect(tituloText.overflow, isNot(TextOverflow.ellipsis));
  expect(seloText.overflow, isNot(TextOverflow.ellipsis));
  expect(seloText.style?.color, lightColors.warningForeground);
  expect(descricaoText.overflow, isNot(TextOverflow.ellipsis));

  final tituloRect = tester.getRect(tituloFinder);
  final seloRect = tester.getRect(seloFinder);
  final descricaoRect = tester.getRect(descricaoFinder);
  final botaoRect = tester.getRect(botaoFinder);

  for (final rect in [tituloRect, seloRect, descricaoRect, botaoRect]) {
    expect(rect.left, greaterThanOrEqualTo(headerRect.left - 0.5));
    expect(rect.right, lessThanOrEqualTo(headerRect.right + 0.5));
    expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
  }

  // Sem competição horizontal: botão Novo Anexo fica abaixo da descrição.
  expect(seloRect.top, greaterThanOrEqualTo(tituloRect.bottom - 0.5));
  expect(descricaoRect.top, greaterThanOrEqualTo(seloRect.bottom - 0.5));
  expect(botaoRect.top, greaterThanOrEqualTo(descricaoRect.bottom - 0.5));
  expect(botaoRect.height, greaterThanOrEqualTo(44.0));

  // Botão acessível e habilitado (sem clicar nem abrir picker).
  final botao = tester.widget<ElevatedButton>(botaoFinder);
  expect(botao.onPressed, isNotNull);

  // Todos os 6 contadores legíveis, clicáveis, sem reticências e sem sobreposição.
  final cardRects = <Rect>[];
  for (final metrica in _metricasEsperadasClaroEstreito) {
    final cardFinder = _findMetricCard(metrica.title);
    expect(cardFinder, findsOneWidget);

    final labelFinder = find.descendant(
      of: cardFinder,
      matching: find.text(metrica.title),
    );
    final valueFinder = find.descendant(
      of: cardFinder,
      matching: find.text(metrica.value),
    );
    expect(labelFinder, findsOneWidget);
    expect(valueFinder, findsOneWidget);

    final labelText = tester.widget<Text>(labelFinder);
    expect(labelText.maxLines, isNull);
    expect(labelText.overflow, isNot(TextOverflow.ellipsis));

    final valueText = tester.widget<Text>(valueFinder);
    final expectedValueColor = metrica.title == 'Relevantes'
        ? lightColors.warningForeground
        : lightColors.textPrimary;
    expect(valueText.style?.color, expectedValueColor);

    final cardRect = tester.getRect(cardFinder);
    expect(cardRect.left, greaterThanOrEqualTo(headerRect.left - 0.5));
    expect(cardRect.right, lessThanOrEqualTo(headerRect.right + 0.5));
    expect(cardRect.height, greaterThanOrEqualTo(44.0));
    cardRects.add(cardRect);
  }

  // Chips de filtro preservam seus rótulos originais com prefixos.
  expect(find.text('★ Relevantes (2)'), findsOneWidget);
  expect(find.text('📎 Na Análise (1)'), findsOneWidget);

  // Grade de 2 colunas x 3 linhas sem sobreposição.
  expect(cardRects.length, 6);
  for (var i = 0; i < cardRects.length; i++) {
    for (var j = i + 1; j < cardRects.length; j++) {
      expect(
        cardRects[i].overlaps(cardRects[j]),
        isFalse,
        reason: 'Cards métricos $i e $j não podem se sobrepor.',
      );
    }
  }
  expect(cardRects[0].top, closeTo(cardRects[1].top, 0.5));
  expect(cardRects[1].left, greaterThan(cardRects[0].right));
  expect(cardRects[2].top, closeTo(cardRects[3].top, 0.5));
  expect(cardRects[3].left, greaterThan(cardRects[2].right));
  expect(cardRects[4].top, closeTo(cardRects[5].top, 0.5));
  expect(cardRects[5].left, greaterThan(cardRects[4].right));
  expect(cardRects[2].top, greaterThan(cardRects[0].bottom));
  expect(cardRects[4].top, greaterThan(cardRects[2].bottom));
}

void _expectClaroNarrowToolbar(
  WidgetTester tester, {
  required double viewportWidth,
}) {
  final searchFinder = find.byType(TextField);
  final cardsBtnFinder = find.byTooltip('Modo Cards (Grade)');
  final listBtnFinder = find.byTooltip('Modo Lista Detalhada');
  final groupingFinder = find.byTooltip('Agrupar evidências');
  final sortFinder = find.byTooltip('Ordenar');
  final refreshFinder = find.byTooltip('Recarregar anexos do servidor');

  expect(searchFinder, findsOneWidget);
  expect(cardsBtnFinder, findsOneWidget);
  expect(listBtnFinder, findsOneWidget);
  expect(groupingFinder, findsOneWidget);
  expect(sortFinder, findsOneWidget);
  expect(refreshFinder, findsOneWidget);

  final searchRect = tester.getRect(searchFinder);
  expect(searchRect.left, greaterThanOrEqualTo(0));
  expect(searchRect.right, lessThanOrEqualTo(viewportWidth + 0.5));
  // Busca em linha de largura total (viewport - padding horizontal 24px).
  expect(searchRect.width, greaterThanOrEqualTo(viewportWidth - 28.0));

  for (final controlFinder in [
    cardsBtnFinder,
    listBtnFinder,
    groupingFinder,
    sortFinder,
    refreshFinder,
  ]) {
    final controlRect = tester.getRect(controlFinder);
    expect(controlRect.left, greaterThanOrEqualTo(0));
    expect(controlRect.right, lessThanOrEqualTo(viewportWidth + 0.5));
    expect(controlRect.top, greaterThanOrEqualTo(searchRect.bottom - 0.5));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('NotaWorkspaceAttachmentsTab - UI-SAP-006.04 Claro estreito', () {
    testWidgets(
      '360px com texto 1,6x no Claro renderiza widget inteiro sem overflow (cabeçalho, 6 métricas e barra de controle)',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(
          anexos: _criarAnexosFicticiosPdfDoc(),
          usosNaAnalise: _criarUsosNaAnaliseFicticios(),
        );

        await _pumpAttachmentsTab(
          tester,
          appTheme: AppTheme.light,
          width: 360,
          textScale: 1.6,
          service: service,
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.light);
        expect(360, lessThan(TFBreakpoints.xs));
        expect(service.listarAnexosCalls, 1);
        expect(service.buscarUsoCalls, 1);

        _expectClaroNarrowHeaderAndMetrics(tester, viewportWidth: 360);
        _expectClaroNarrowToolbar(tester, viewportWidth: 360);
      },
    );

    testWidgets(
      '390px com texto 1,6x no Claro renderiza widget inteiro sem overflow (cabeçalho, 6 métricas e barra de controle)',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(
          anexos: _criarAnexosFicticiosPdfDoc(),
          usosNaAnalise: _criarUsosNaAnaliseFicticios(),
        );

        await _pumpAttachmentsTab(
          tester,
          appTheme: AppTheme.light,
          width: 390,
          textScale: 1.6,
          service: service,
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.light);
        expect(390, lessThan(TFBreakpoints.xs));
        expect(service.listarAnexosCalls, 1);
        expect(service.buscarUsoCalls, 1);

        _expectClaroNarrowHeaderAndMetrics(tester, viewportWidth: 390);
        _expectClaroNarrowToolbar(tester, viewportWidth: 390);
      },
    );

    testWidgets(
      '360px com texto 1,6x no Claro preserva busca local, menus/botões da barra, filtros dos 6 cards e reset sem overflow',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(
          anexos: _criarAnexosFicticiosPdfDoc(),
          usosNaAnalise: _criarUsosNaAnaliseFicticios(),
        );

        await _pumpAttachmentsTab(
          tester,
          appTheme: AppTheme.light,
          width: 360,
          textScale: 1.6,
          service: service,
        );

        // Estado inicial (Total Geral): todos os 3 anexos fictícios visíveis.
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsOneWidget);

        // 1. Busca real local + reset pelo botão limpar.
        await tester.ensureVisible(find.byType(TextField));
        await tester.enterText(find.byType(TextField), 'termografia');
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsNothing);
        expect(find.text(_pdfTaskFlowNome), findsNothing);

        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsOneWidget);

        // 2. Menu de Agrupamento (incluindo rótulo longo "Por Origem (SAP / TaskFlow)").
        await tester.ensureVisible(find.byTooltip('Agrupar evidências'));
        await tester.tap(find.byTooltip('Agrupar evidências'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Por Origem (SAP / TaskFlow)').last);
        await tester.pumpAndSettle();
        expect(find.text('Por Origem (SAP / TaskFlow)'), findsOneWidget);
        expect(find.text('Origem SAP (GOS / BDS / Módulo) (2)'), findsOneWidget);
        expect(
          find.text('Origem TaskFlow / Uploads Manuais (1)'),
          findsOneWidget,
        );
        _expectNoWidgetFlexOverflow(tester);

        // 3. Menu de Ordenação ("Mais recentes" -> "Mais antigos").
        expect(
          tester.getRect(find.text(_pdfSapNome)).top,
          lessThan(tester.getRect(find.text(_docSapNome)).top),
        );
        await tester.ensureVisible(find.byTooltip('Ordenar'));
        await tester.tap(find.byTooltip('Ordenar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mais antigos').last);
        await tester.pumpAndSettle();
        expect(find.text('Mais antigos'), findsOneWidget);
        expect(
          tester.getRect(find.text(_docSapNome)).top,
          lessThan(tester.getRect(find.text(_pdfSapNome)).top),
        );
        _expectNoWidgetFlexOverflow(tester);

        // 4. Botão Recarregar chama novamente o serviço fake offline.
        await tester.ensureVisible(
          find.byTooltip('Recarregar anexos do servidor'),
        );
        await tester.tap(find.byTooltip('Recarregar anexos do servidor'));
        await tester.pumpAndSettle();
        expect(service.listarAnexosCalls, 2);
        expect(service.buscarUsoCalls, 2);

        // 5. Filtros dos 6 cards métricos e reset.
        final lightColors = ThemeService.getThemeData(
          AppTheme.light,
        ).extension<TaskFlowThemeExtension>()!.colors;

        await tester.ensureVisible(_findMetricCard('Relevantes'));
        await tester.tap(_findMetricCard('Relevantes'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsNothing);
        final relevantesCard = _findMetricCard('Relevantes');
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: relevantesCard,
                  matching: find.text('Relevantes'),
                ),
              )
              .style
              ?.color,
          lightColors.warningForeground,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: relevantesCard,
                  matching: find.text('2'),
                ),
              )
              .style
              ?.color,
          lightColors.warningForeground,
        );

        await tester.ensureVisible(_findMetricCard('Na Análise'));
        await tester.tap(_findMetricCard('Na Análise'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsNothing);
        expect(find.text(_pdfTaskFlowNome), findsNothing);

        await tester.ensureVisible(_findMetricCard('Laudos & PDFs'));
        await tester.tap(_findMetricCard('Laudos & PDFs'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsNothing);
        expect(find.text(_pdfTaskFlowNome), findsOneWidget);

        await tester.ensureVisible(_findMetricCard('Imagens / Fotos'));
        await tester.tap(_findMetricCard('Imagens / Fotos'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsNothing);
        expect(find.text(_docSapNome), findsNothing);
        expect(find.text(_pdfTaskFlowNome), findsNothing);
        expect(
          find.text(
            'Nenhuma evidência encontrada com os filtros ou busca informados.',
          ),
          findsOneWidget,
        );

        // Alternador Cards/Lista permanece clicável na barra de controle.
        await tester.ensureVisible(find.byTooltip('Modo Lista Detalhada'));
        await tester.tap(find.byTooltip('Modo Lista Detalhada'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Modo Cards (Grade)'));
        await tester.pumpAndSettle();

        // Reset via Total Geral (restaura todos os 3 itens).
        await tester.ensureVisible(_findMetricCard('Total Geral'));
        await tester.tap(_findMetricCard('Total Geral'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsOneWidget);

        // Toggle Origem SAP (ativa -> 2 itens; toca novamente -> reseta para 3).
        await tester.ensureVisible(_findMetricCard('Origem SAP'));
        await tester.tap(_findMetricCard('Origem SAP'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsNothing);

        await tester.ensureVisible(_findMetricCard('Origem SAP'));
        await tester.tap(_findMetricCard('Origem SAP'));
        await tester.pumpAndSettle();
        expect(find.text(_pdfSapNome), findsOneWidget);
        expect(find.text(_docSapNome), findsOneWidget);
        expect(find.text(_pdfTaskFlowNome), findsOneWidget);

        // Novo Anexo permanece habilitado sem nunca ser clicado.
        final botao = tester.widget<ElevatedButton>(_findNovoAnexoButton());
        expect(botao.onPressed, isNotNull);
        expect(tester.takeException(), isNull);
        _expectNoWidgetFlexOverflow(tester);
      },
    );
  });

  group('NotaWorkspaceAttachmentsTab - Regressão Desktop e AXIA', () {
    testWidgets(
      'Desktop Claro (1280px) preserva cabeçalho em linha, barra de controle em linha e cards métricos originais',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(
          anexos: _criarAnexosFicticiosPdfDoc(),
          usosNaAnalise: _criarUsosNaAnaliseFicticios(),
        );

        await _pumpAttachmentsTab(
          tester,
          appTheme: AppTheme.light,
          width: 1280,
          height: 1000,
          textScale: 1.0,
          service: service,
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.light);
        expect(1280, greaterThanOrEqualTo(TFBreakpoints.xs));
        expect(tester.takeException(), isNull);
        _expectNoWidgetFlexOverflow(tester);

        final header = _findHeaderCard();
        final tituloRect = tester.getRect(
          find.descendant(of: header, matching: find.text(_tituloHeader)),
        );
        final descricaoRect = tester.getRect(
          find.descendant(of: header, matching: find.text(_descricaoHeader)),
        );
        final botaoRect = tester.getRect(_findNovoAnexoButton());

        // Layout desktop horizontal preservado no cabeçalho e na barra de controle.
        expect(botaoRect.left, greaterThanOrEqualTo(tituloRect.right - 0.5));
        expect(botaoRect.top, lessThan(descricaoRect.bottom));

        final searchRect = tester.getRect(find.byType(TextField));
        final groupingRect = tester.getRect(
          find.byTooltip('Agrupar evidências'),
        );
        expect(groupingRect.left, greaterThanOrEqualTo(searchRect.right - 0.5));
        expect(groupingRect.top, lessThan(searchRect.bottom));

        for (final metrica in _metricasEsperadas) {
          final cardFinder = _findMetricCard(metrica.title);
          expect(cardFinder, findsOneWidget);
          expect(
            find.descendant(of: cardFinder, matching: find.text(metrica.value)),
            findsOneWidget,
          );
          expect(tester.getSize(cardFinder).width, closeTo(130.0, 0.5));

          final labelText = tester.widget<Text>(
            find.descendant(of: cardFinder, matching: find.text(metrica.title)),
          );
          expect(labelText.maxLines, 1);
          expect(labelText.overflow, TextOverflow.ellipsis);
        }
      },
    );

    testWidgets(
      'AXIA estreito (390px) preserva baseline legado em linha no cabeçalho e barra apesar de Brightness.light',
      (tester) async {
        await _runIgnoringLegacyNonClaroOverflow(() async {
          final service = _FakeNotaSapAnaliseService(
            anexos: _criarAnexosFicticiosPdfDoc(),
            usosNaAnalise: _criarUsosNaAnaliseFicticios(),
          );

          await _pumpAttachmentsTab(
            tester,
            appTheme: AppTheme.axia,
            width: 390,
            height: 1200,
            textScale: 1.0,
            service: service,
          );

          expect(ThemeService.getCurrentTheme(), AppTheme.axia);
          expect(
            ThemeService.getThemeData(AppTheme.axia).brightness,
            Brightness.light,
          );

          final header = _findHeaderCard();
          final tituloRect = tester.getRect(
            find.descendant(of: header, matching: find.text(_tituloHeader)),
          );
          final descricaoRect = tester.getRect(
            find.descendant(of: header, matching: find.text(_descricaoHeader)),
          );
          final botaoRect = tester.getRect(_findNovoAnexoButton());

          // AXIA preserva a apresentação original em Row no cabeçalho e na barra.
          expect(botaoRect.left, greaterThanOrEqualTo(tituloRect.right - 0.5));
          expect(botaoRect.top, lessThan(descricaoRect.bottom));

          final searchRect = tester.getRect(find.byType(TextField));
          final groupingRect = tester.getRect(
            find.byTooltip('Agrupar evidências'),
          );
          expect(
            groupingRect.left,
            greaterThanOrEqualTo(searchRect.right - 0.5),
          );
          expect(groupingRect.top, lessThan(searchRect.bottom));

          for (final metrica in _metricasEsperadas) {
            final cardFinder = _findMetricCard(metrica.title);
            expect(cardFinder, findsOneWidget);
            final labelText = tester.widget<Text>(
              find.descendant(
                of: cardFinder,
                matching: find.text(metrica.title),
              ),
            );
            expect(labelText.maxLines, 1);
            expect(labelText.overflow, TextOverflow.ellipsis);
          }
        });
      },
    );

    testWidgets(
      'Desktop AXIA (1280px) preserva apresentação, barra em linha e contadores originais sem erros',
      (tester) async {
        final service = _FakeNotaSapAnaliseService(
          anexos: _criarAnexosFicticiosPdfDoc(),
          usosNaAnalise: _criarUsosNaAnaliseFicticios(),
        );

        await _pumpAttachmentsTab(
          tester,
          appTheme: AppTheme.axia,
          width: 1280,
          height: 1000,
          textScale: 1.0,
          service: service,
        );

        expect(ThemeService.getCurrentTheme(), AppTheme.axia);
        expect(tester.takeException(), isNull);
        _expectNoWidgetFlexOverflow(tester);

        final header = _findHeaderCard();
        final tituloRect = tester.getRect(
          find.descendant(of: header, matching: find.text(_tituloHeader)),
        );
        final descricaoRect = tester.getRect(
          find.descendant(of: header, matching: find.text(_descricaoHeader)),
        );
        final botaoRect = tester.getRect(_findNovoAnexoButton());

        expect(botaoRect.left, greaterThanOrEqualTo(tituloRect.right - 0.5));
        expect(botaoRect.top, lessThan(descricaoRect.bottom));

        final searchRect = tester.getRect(find.byType(TextField));
        final groupingRect = tester.getRect(
          find.byTooltip('Agrupar evidências'),
        );
        expect(groupingRect.left, greaterThanOrEqualTo(searchRect.right - 0.5));
        expect(groupingRect.top, lessThan(searchRect.bottom));

        for (final metrica in _metricasEsperadas) {
          final cardFinder = _findMetricCard(metrica.title);
          expect(cardFinder, findsOneWidget);
          expect(
            find.descendant(of: cardFinder, matching: find.text(metrica.value)),
            findsOneWidget,
          );
          expect(tester.getSize(cardFinder).width, closeTo(130.0, 0.5));

          final labelText = tester.widget<Text>(
            find.descendant(of: cardFinder, matching: find.text(metrica.title)),
          );
          expect(labelText.maxLines, 1);
          expect(labelText.overflow, TextOverflow.ellipsis);
        }
      },
    );
  });
}
