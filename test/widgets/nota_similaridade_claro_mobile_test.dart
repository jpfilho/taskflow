import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/foundations/tf_breakpoints.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/models/nota_sap_similaridade.dart';
import 'package:task2026/services/nota_sap_grupo_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_similaridade_panel.dart';

const String _kModoHistorico = 'Histórico do Ativo (Notas Anteriores)';
const String _kModoSimilaridade = 'Similaridade & Demandas Abertas';
const String _kTextoExplicativo =
    'O motor determinístico localiza serviços anteriores similares no mesmo ativo ou instalação para apoiar seu diagnóstico e dimensionamento.';
const String _kScoreAuditavel = 'Score Auditável';
const String _kTooltipScoreAuditavel =
    'Índice determinístico baseado em regras técnicas do TaskFlow.\nNão representa probabilidade estatística.';
const String _kFiltroAbertas = 'Notas Abertas';
const String _kFiltroConcluidas = 'Concluídas / Histórico';
const String _kFiltroTodas = 'Todas';

const String _kNotaDemandaLonga = '10090004';
const String _kStatusDemandaLonga = 'MSPR ORDA';
const String _kDataDemandaLonga = 'Criada em: 12/12/2026';
const String _kDescricaoDemandaLonga =
    'Substituição preventiva de isolador de pedestal com trinca no barramento principal da subestação regional';
const String _kMotivoDemandaLonga =
    'Mesmo vão operativo e equipamento com programação recomendada em janela conjunta de desligamento';

const String _kNotaOcorrenciaConcluida = '10089950';
const String _kDescricaoOcorrenciaConcluida =
    'Troca preventiva de vedação da bucha de alta tensão com inspeção termográfica no transformador principal';
const String _kLocalOcorrenciaConcluida = 'SE-ALFA-BAY01-TRANSF-01';

class _FakeNotaSapGrupoService extends Fake implements NotaSapGrupoService {
  int buscarGrupoAtivoCalls = 0;

  @override
  Future<NotaSapGrupo?> buscarGrupoAtivoDaNota(String notaSapId) async {
    buscarGrupoAtivoCalls++;
    return null;
  }
}

NotaSAP _notaReferencia() {
  return NotaSAP(
    id: 'nota-ref-00606',
    nota: '10090001',
    tipo: 'NM',
    descricao: 'Vazamento de óleo na bucha do transformador fictício',
    equipamento: 'EQ-TRAFO-01',
    localInstalacao: 'SE-ALFA-BAY01',
    statusSistema: 'MSPR',
    criadoEm: DateTime(2026, 12, 10),
  );
}

ResultadoSimilaridadeNotaSap _resultadoInicial({
  bool incluirDemandaAberta = true,
}) {
  final ref = _notaReferencia();
  final aberta1 = NotaSapSimilar(
    nota: NotaSAP(
      id: 'nota-aberta-1',
      nota: '10090002',
      tipo: 'NM',
      descricao: 'Ocorrência aberta fictícia 1',
      equipamento: 'EQ-TRAFO-01',
      statusSistema: 'MSPR',
      criadoEm: DateTime(2026, 12, 11),
    ),
    scoreTotal: 92,
    classificacao: TipoClassificacaoSimilaridade.ocorrenciaSemelhante,
    faixa: FaixaSimilaridade.alta,
    evidencias: const EvidenciaScore(
      pontosEquipamento: 40,
      pontosDescricao: 52,
      explicacoes: ['Mesmo equipamento'],
    ),
  );
  final aberta2 = NotaSapSimilar(
    nota: NotaSAP(
      id: 'nota-aberta-2',
      nota: '10090003',
      tipo: 'NM',
      descricao: 'Ocorrência aberta fictícia 2',
      equipamento: 'EQ-TRAFO-01',
      statusSistema: 'MSPN',
      criadoEm: DateTime(2026, 12, 12),
    ),
    scoreTotal: 84,
    classificacao: TipoClassificacaoSimilaridade.ocorrenciaSemelhante,
    faixa: FaixaSimilaridade.alta,
    evidencias: const EvidenciaScore(
      pontosEquipamento: 40,
      pontosDescricao: 44,
      explicacoes: ['Mesmo equipamento'],
    ),
  );
  final concluida1 = NotaSapSimilar(
    nota: NotaSAP(
      id: 'nota-concluida-1',
      nota: '10089950',
      tipo: 'NM',
      descricao: 'Ocorrência concluída fictícia 1',
      equipamento: 'EQ-TRAFO-01',
      statusSistema: 'MSEN',
      criadoEm: DateTime(2026, 10, 5),
      encerramento: DateTime(2026, 10, 9),
    ),
    scoreTotal: 88,
    classificacao: TipoClassificacaoSimilaridade.ocorrenciaSemelhante,
    faixa: FaixaSimilaridade.alta,
    evidencias: const EvidenciaScore(
      pontosEquipamento: 40,
      pontosDescricao: 48,
      explicacoes: ['Mesmo equipamento'],
    ),
  );
  final demandaAbertaLonga = DemandaAbertaRelacionada(
    nota: NotaSAP(
      id: 'nota-demanda-aberta-1',
      nota: _kNotaDemandaLonga,
      tipo: 'NM',
      descricao: _kDescricaoDemandaLonga,
      equipamento: 'EQ-TRAFO-01',
      localInstalacao: 'SE-ALFA-BAY01',
      statusSistema: _kStatusDemandaLonga,
      criadoEm: DateTime(2026, 12, 12),
    ),
    motivo: _kMotivoDemandaLonga,
    criteriosCoincidentes: const ['Mesmo equipamento', 'Mesmo vão operativo'],
  );

  return ResultadoSimilaridadeNotaSap(
    notaReferencia: ref,
    ocorrenciasSemelhantes: const [],
    todasOcorrencias: incluirDemandaAberta
        ? [aberta1, concluida1]
        : [aberta1, aberta2, concluida1],
    historicoMesmoAtivo: const [],
    demandasAbertasRelacionadas:
        incluirDemandaAberta ? [demandaAbertaLonga] : const [],
    calculadoEm: DateTime(2026, 12, 12, 18, 0),
  );
}

ResultadoSimilaridadeNotaSap _resultadoComOcorrenciaConcluidaEDemanda() {
  final ref = _notaReferencia();
  final concluidaCard = NotaSapSimilar(
    nota: NotaSAP(
      id: 'nota-concluida-card-1',
      nota: _kNotaOcorrenciaConcluida,
      tipo: 'NM',
      descricao: _kDescricaoOcorrenciaConcluida,
      equipamento: 'EQ-TRAFO-01',
      localInstalacao: _kLocalOcorrenciaConcluida,
      statusSistema: 'MSEN',
      statusUsuario: 'CONC',
      criadoEm: DateTime(2026, 10, 5),
      encerramento: DateTime(2026, 10, 9),
    ),
    scoreTotal: 88,
    classificacao: TipoClassificacaoSimilaridade.ocorrenciaSemelhante,
    faixa: FaixaSimilaridade.alta,
    evidencias: const EvidenciaScore(
      pontosEquipamento: 40,
      pontosDescricao: 48,
      explicacoes: [
        'Mesmo equipamento (+40)',
        'Descrição técnica similar (+48)',
      ],
    ),
    horasSapConfirmadas: 6.5,
    totalAnexos: 2,
    analise: const NotaSapAnalise(
      notaSapId: 'nota-concluida-card-1',
      numeroNota: _kNotaOcorrenciaConcluida,
      diagnosticoPrevio: 'Vedação ressecada identificada em inspeção prévia.',
    ),
  );
  final demandaMspn = DemandaAbertaRelacionada(
    nota: NotaSAP(
      id: 'nota-demanda-mspn-1',
      nota: _kNotaDemandaLonga,
      tipo: 'NM',
      descricao: _kDescricaoDemandaLonga,
      equipamento: 'EQ-TRAFO-01',
      localInstalacao: 'SE-ALFA-BAY01',
      statusSistema: 'MSPN',
      criadoEm: DateTime(2026, 12, 12),
    ),
    motivo: _kMotivoDemandaLonga,
    criteriosCoincidentes: const ['Mesmo equipamento', 'Mesmo vão operativo'],
  );

  return ResultadoSimilaridadeNotaSap(
    notaReferencia: ref,
    ocorrenciasSemelhantes: [concluidaCard],
    todasOcorrencias: [concluidaCard],
    historicoMesmoAtivo: const [],
    demandasAbertasRelacionadas: [demandaMspn],
    calculadoEm: DateTime(2026, 12, 12, 18, 0),
  );
}

Future<void> _montarPainel(
  WidgetTester tester, {
  required _FakeNotaSapGrupoService grupoService,
  required AppTheme theme,
  required Size viewportSize,
  double textScale = 1.0,
  double? localWidth,
  bool incluirDemandaAberta = true,
  ResultadoSimilaridadeNotaSap? dadosCustomizados,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await ThemeService.saveTheme(theme);
  expect(ThemeService.getCurrentTheme(), theme);

  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = viewportSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final dados = dadosCustomizados ??
      _resultadoInicial(incluirDemandaAberta: incluirDemandaAberta);
  Widget panel = NotaSapSimilaridadePanel(
    key: UniqueKey(),
    nota: dados.notaReferencia,
    grupoService: grupoService,
    dadosIniciais: dados,
  );

  if (localWidth != null) {
    panel = Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: localWidth, child: panel),
    );
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(body: panel),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

Finder _containerDoItem(String titulo) {
  return find
      .ancestor(
        of: find.text(titulo),
        matching: find.byType(AnimatedContainer),
      )
      .first;
}

Finder _cardDemandaAbertaFinder() {
  return find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color == const Color(0xFFFFFBEB),
  );
}

Finder _cardOcorrenciaFinder(String numeroNota) {
  return find
      .ancestor(
        of: find.text('Nota SAP $numeroNota'),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color == Colors.white &&
              (w.decoration as BoxDecoration).boxShadow != null,
        ),
      )
      .first;
}

Finder _botaoVincularGrupoFinder() {
  return find
      .ancestor(
        of: find.text('Vincular ao grupo'),
        matching: find.byWidgetPredicate((w) => w is OutlinedButton),
      )
      .first;
}

Finder _botaoVerDetalhesFinder() {
  return find
      .ancestor(
        of: find.text('Ver Detalhes'),
        matching: find.byType(TextButton),
      )
      .first;
}

Future<void> _garantirVisivel(
  WidgetTester tester,
  Finder alvo, {
  double scrollDelta = 180,
}) async {
  final scrollableState = tester.state<ScrollableState>(
    find.byType(Scrollable).first,
  );
  final position = scrollableState.position;

  int tentativas = 0;
  while (alvo.evaluate().isEmpty && tentativas < 30) {
    final destino = (position.pixels + scrollDelta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((destino - position.pixels).abs() < 0.5) {
      break;
    }
    position.jumpTo(destino);
    await tester.pumpAndSettle();
    tentativas++;
  }

  expect(alvo, findsOneWidget);
  await Scrollable.ensureVisible(
    tester.element(alvo),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();
}

Future<void> _garantirVisivelETocar(
  WidgetTester tester,
  Finder alvo, {
  double scrollDelta = 180,
}) async {
  await _garantirVisivel(tester, alvo, scrollDelta: scrollDelta);
  expect(alvo.hitTestable(), findsOneWidget);
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void _expectTextoSemCorte(
  WidgetTester tester,
  Finder finder, {
  required Rect bounds,
}) {
  expect(finder, findsOneWidget);
  final textWidget = tester.widget<Text>(finder);
  expect(textWidget.maxLines, isNull);
  expect(textWidget.overflow, isNull);

  final richTextFinder = find.descendant(
    of: finder,
    matching: find.byType(RichText),
  );
  expect(richTextFinder, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(richTextFinder);
  expect(paragraph.didExceedMaxLines, isFalse);

  final rect = tester.getRect(finder);
  expect(rect.width, greaterThan(0));
  expect(rect.height, greaterThan(0));
  expect(rect.left, greaterThanOrEqualTo(bounds.left - 0.5));
  expect(rect.right, lessThanOrEqualTo(bounds.right + 0.5));
}

void _expectEstadoSelecionadoClaroEstreito(
  WidgetTester tester,
  String titulo, {
  required bool selecionado,
  Color? corBordaEsperada,
}) {
  final containerFinder = _containerDoItem(titulo);
  final container = tester.widget<AnimatedContainer>(containerFinder);
  final decoration = container.decoration as BoxDecoration;
  final border = decoration.border as Border;
  final text = tester.widget<Text>(find.text(titulo));

  final semanticsFinder = find
      .ancestor(
        of: find.text(titulo),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.selected != null,
        ),
      )
      .first;
  expect(
    tester.widget<Semantics>(semanticsFinder).properties.selected,
    selecionado,
  );

  if (selecionado) {
    expect(decoration.color, Colors.white);
    expect(decoration.boxShadow, isNotNull);
    if (corBordaEsperada != null) {
      expect(border.top.color, corBordaEsperada);
    } else {
      expect(border.top.color, isNot(Colors.transparent));
    }
    expect(text.style?.fontWeight, FontWeight.w700);
  } else {
    expect(decoration.color, Colors.transparent);
    expect(decoration.boxShadow, isNull);
    expect(border.top.color, Colors.transparent);
    expect(text.style?.fontWeight, FontWeight.w500);
  }
}

void _expectContagemDoFiltro(
  WidgetTester tester,
  String tituloFiltro,
  int contadorEsperado,
) {
  final containerFinder = _containerDoItem(tituloFiltro);
  expect(
    find.descendant(
      of: containerFinder,
      matching: find.text('$contadorEsperado'),
    ),
    findsOneWidget,
  );
}

Future<void> _verificarCardDemandaAbertaClaroEstreito(
  WidgetTester tester, {
  required Rect panelBounds,
}) async {
  final cardFinder = _cardDemandaAbertaFinder();
  await _garantirVisivel(tester, cardFinder, scrollDelta: 180);
  expect(tester.takeException(), isNull);

  final cardBounds = tester.getRect(cardFinder);
  expect(cardBounds.left, greaterThanOrEqualTo(panelBounds.left - 0.5));
  expect(cardBounds.right, lessThanOrEqualTo(panelBounds.right + 0.5));

  _expectTextoSemCorte(
    tester,
    find.text('Nota $_kNotaDemandaLonga'),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text(_kStatusDemandaLonga),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text(_kDataDemandaLonga),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text(_kDescricaoDemandaLonga),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text(_kMotivoDemandaLonga),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text('Vincular ao grupo'),
    bounds: cardBounds,
  );
  _expectTextoSemCorte(
    tester,
    find.text('Ver Detalhes'),
    bounds: cardBounds,
  );

  final vincularBtnFinder = _botaoVincularGrupoFinder();
  final verDetalhesBtnFinder = _botaoVerDetalhesFinder();

  final motivoRect = tester.getRect(find.text(_kMotivoDemandaLonga));
  final vincularRect = tester.getRect(vincularBtnFinder);
  final verDetalhesRect = tester.getRect(verDetalhesBtnFinder);

  expect(vincularRect.top, greaterThanOrEqualTo(motivoRect.bottom - 1));
  expect(verDetalhesRect.top, greaterThanOrEqualTo(motivoRect.bottom - 1));
  expect(vincularRect.height, greaterThanOrEqualTo(44));
  expect(verDetalhesRect.height, greaterThanOrEqualTo(44));
  expect(vincularRect.left, greaterThanOrEqualTo(cardBounds.left - 0.5));
  expect(vincularRect.right, lessThanOrEqualTo(cardBounds.right + 0.5));
  expect(verDetalhesRect.left, greaterThanOrEqualTo(cardBounds.left - 0.5));
  expect(verDetalhesRect.right, lessThanOrEqualTo(cardBounds.right + 0.5));

  await _garantirVisivel(tester, verDetalhesBtnFinder, scrollDelta: 180);
  expect(verDetalhesBtnFinder.hitTestable(), findsOneWidget);
  expect(tester.widget<TextButton>(verDetalhesBtnFinder).onPressed, isNotNull);

  await _garantirVisivelETocar(tester, vincularBtnFinder, scrollDelta: -120);
  expect(find.text('Sem Grupo Ativo'), findsOneWidget);
  await tester.tap(find.text('Entendi'));
  await tester.pumpAndSettle();
  expect(find.text('Sem Grupo Ativo'), findsNothing);
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-006.06 — Similaridade & Histórico no Claro estreito', () {
    testWidgets(
      '360 px com texto 1,6x exibe modos, explicativo, Score Auditável, filtros hitTestable e card de demanda aberta sem extravasar',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(360, 800),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(grupoService.buscarGrupoAtivoCalls, 4);

        final panelBounds = tester.getRect(find.byType(NotaSapSimilaridadePanel));

        // 1. Dois modos superiores empilhados sem corte e estado selecionado claro
        final modoHistoricoFinder = find.text(_kModoHistorico);
        final modoSimilaridadeFinder = find.text(_kModoSimilaridade);
        _expectTextoSemCorte(tester, modoHistoricoFinder, bounds: panelBounds);
        _expectTextoSemCorte(tester, modoSimilaridadeFinder, bounds: panelBounds);

        final modoHistoricoRect = tester.getRect(_containerDoItem(_kModoHistorico));
        final modoSimilaridadeRect =
            tester.getRect(_containerDoItem(_kModoSimilaridade));
        expect(
          modoSimilaridadeRect.top,
          greaterThanOrEqualTo(modoHistoricoRect.bottom - 1),
        );
        expect(modoHistoricoRect.height, greaterThanOrEqualTo(44));
        expect(modoSimilaridadeRect.height, greaterThanOrEqualTo(44));

        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kModoHistorico,
          selecionado: false,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kModoSimilaridade,
          selecionado: true,
          corBordaEsperada: const Color(0xFF0F766E),
        );

        // 2. Texto explicativo legível e Score Auditável acessível abaixo
        final explicativoFinder = find.text(_kTextoExplicativo);
        final scoreFinder = find.text(_kScoreAuditavel);
        _expectTextoSemCorte(tester, explicativoFinder, bounds: panelBounds);
        _expectTextoSemCorte(tester, scoreFinder, bounds: panelBounds);

        final explicativoRect = tester.getRect(explicativoFinder);
        final scoreRect = tester.getRect(scoreFinder);
        expect(explicativoRect.width, greaterThanOrEqualTo(240));
        expect(scoreRect.top, greaterThanOrEqualTo(explicativoRect.bottom - 1));

        final scoreTooltipFinder = find
            .ancestor(of: scoreFinder, matching: find.byType(Tooltip))
            .first;
        final scoreTooltip = tester.widget<Tooltip>(scoreTooltipFinder);
        expect(scoreTooltip.message, _kTooltipScoreAuditavel);
        expect(scoreTooltip.triggerMode, TooltipTriggerMode.tap);

        await _garantirVisivel(tester, scoreFinder, scrollDelta: -180);
        expect(scoreFinder.hitTestable(), findsOneWidget);
        await tester.tap(scoreFinder);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(_kTooltipScoreAuditavel), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 3. Três filtros empilhados sem corte, com contagens e estado selecionado
        await _garantirVisivel(
          tester,
          find.text(_kFiltroConcluidas),
          scrollDelta: 180,
        );
        for (final label in [_kFiltroAbertas, _kFiltroConcluidas, _kFiltroTodas]) {
          _expectTextoSemCorte(tester, find.text(label), bounds: panelBounds);
          expect(
            tester.getRect(_containerDoItem(label)).height,
            greaterThanOrEqualTo(44),
          );
        }

        final abertasRect = tester.getRect(_containerDoItem(_kFiltroAbertas));
        final concluidasRect =
            tester.getRect(_containerDoItem(_kFiltroConcluidas));
        final todasRect = tester.getRect(_containerDoItem(_kFiltroTodas));
        expect(concluidasRect.top, greaterThanOrEqualTo(abertasRect.bottom - 1));
        expect(todasRect.top, greaterThanOrEqualTo(concluidasRect.bottom - 1));

        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);

        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroAbertas,
          selecionado: false,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroConcluidas,
          selecionado: false,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroTodas,
          selecionado: true,
          corBordaEsperada: const Color(0xFF0F766E),
        );

        // Alternância para Notas Abertas pelo rótulo visível
        await _garantirVisivelETocar(
          tester,
          find.text(_kFiltroAbertas),
          scrollDelta: -180,
        );
        expect(tester.takeException(), isNull);

        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroAbertas,
          selecionado: true,
          corBordaEsperada: const Color(0xFFC2410C),
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroConcluidas,
          selecionado: false,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroTodas,
          selecionado: false,
        );
        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);
        expect(
          find.text('Possíveis Demandas Relacionadas (Notas Abertas)'),
          findsOneWidget,
        );
        expect(find.text('Ocorrências Históricas Semelhantes'), findsNothing);

        // 4. Card de demanda aberta real com dados longos e ações alcançáveis abaixo
        await _verificarCardDemandaAbertaClaroEstreito(
          tester,
          panelBounds: panelBounds,
        );

        // Alternância para Concluídas / Histórico pelo rótulo visível
        await _garantirVisivelETocar(
          tester,
          find.text(_kFiltroConcluidas),
          scrollDelta: -180,
        );
        expect(tester.takeException(), isNull);

        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroAbertas,
          selecionado: false,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroConcluidas,
          selecionado: true,
          corBordaEsperada: const Color(0xFF15803D),
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroTodas,
          selecionado: false,
        );
        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);
        expect(find.text('Ocorrências Históricas Semelhantes'), findsOneWidget);
        expect(
          find.text('Possíveis Demandas Relacionadas (Notas Abertas)'),
          findsNothing,
        );
        expect(_cardDemandaAbertaFinder(), findsNothing);

        // Retorno para Todas pelo rótulo visível
        await _garantirVisivelETocar(
          tester,
          find.text(_kFiltroTodas),
          scrollDelta: 180,
        );
        expect(tester.takeException(), isNull);

        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroTodas,
          selecionado: true,
          corBordaEsperada: const Color(0xFF0F766E),
        );
        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);
        expect(
          find.text('Possíveis Demandas Relacionadas (Notas Abertas)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '390 px com texto 1,6x mantém modos, explicativo, Score Auditável, filtros e card de demanda aberta sem extravasar',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);

        final panelBounds = tester.getRect(find.byType(NotaSapSimilaridadePanel));
        _expectTextoSemCorte(tester, find.text(_kModoHistorico), bounds: panelBounds);
        _expectTextoSemCorte(
          tester,
          find.text(_kModoSimilaridade),
          bounds: panelBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.text(_kTextoExplicativo),
          bounds: panelBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.text(_kScoreAuditavel),
          bounds: panelBounds,
        );

        expect(
          tester.getRect(find.text(_kScoreAuditavel)).top,
          greaterThanOrEqualTo(
            tester.getRect(find.text(_kTextoExplicativo)).bottom - 1,
          ),
        );

        await _garantirVisivel(
          tester,
          find.text(_kFiltroConcluidas),
          scrollDelta: 180,
        );
        _expectTextoSemCorte(tester, find.text(_kFiltroAbertas), bounds: panelBounds);
        _expectTextoSemCorte(
          tester,
          find.text(_kFiltroConcluidas),
          bounds: panelBounds,
        );
        _expectTextoSemCorte(tester, find.text(_kFiltroTodas), bounds: panelBounds);

        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);

        await _garantirVisivelETocar(
          tester,
          find.text(_kFiltroAbertas),
          scrollDelta: -180,
        );
        _expectEstadoSelecionadoClaroEstreito(
          tester,
          _kFiltroAbertas,
          selecionado: true,
          corBordaEsperada: const Color(0xFFC2410C),
        );
        expect(
          find.text('Possíveis Demandas Relacionadas (Notas Abertas)'),
          findsOneWidget,
        );

        await _verificarCardDemandaAbertaClaroEstreito(
          tester,
          panelBounds: panelBounds,
        );
      },
    );

    testWidgets(
      'ativa recorte por largura local < TFBreakpoints.xs no Claro mesmo em viewport desktop',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();
        const double larguraLocal = TFBreakpoints.xs - 120;

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 800),
          localWidth: larguraLocal,
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);

        final panelBounds = tester.getRect(find.byType(NotaSapSimilaridadePanel));
        expect(panelBounds.width, closeTo(larguraLocal, 0.5));

        _expectTextoSemCorte(tester, find.text(_kModoHistorico), bounds: panelBounds);
        _expectTextoSemCorte(
          tester,
          find.text(_kModoSimilaridade),
          bounds: panelBounds,
        );
        expect(
          tester.getRect(_containerDoItem(_kModoSimilaridade)).top,
          greaterThanOrEqualTo(
            tester.getRect(_containerDoItem(_kModoHistorico)).bottom - 1,
          ),
        );
        expect(
          tester.getRect(find.text(_kScoreAuditavel)).top,
          greaterThanOrEqualTo(
            tester.getRect(find.text(_kTextoExplicativo)).bottom - 1,
          ),
        );

        await _garantirVisivel(
          tester,
          find.text(_kFiltroConcluidas),
          scrollDelta: 180,
        );
        _expectTextoSemCorte(tester, find.text(_kFiltroAbertas), bounds: panelBounds);
        _expectTextoSemCorte(
          tester,
          find.text(_kFiltroConcluidas),
          bounds: panelBounds,
        );
        _expectTextoSemCorte(tester, find.text(_kFiltroTodas), bounds: panelBounds);

        await _verificarCardDemandaAbertaClaroEstreito(
          tester,
          panelBounds: panelBounds,
        );
      },
    );

    testWidgets(
      '390x844 com TextScaler 1,6 rola lista em Todas até materializar ocorrência concluída MSEN e controles sem overflow',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          dadosCustomizados: _resultadoComOcorrenciaConcluidaEDemanda(),
        );

        expect(tester.takeException(), isNull);
        expect(grupoService.buscarGrupoAtivoCalls, 3);

        final panelBounds = tester.getRect(find.byType(NotaSapSimilaridadePanel));

        // Confirma filtro 'Todas' ativo com demanda MSPN (1) + ocorrência MSEN (1) = 2
        await _garantirVisivel(
          tester,
          find.text(_kFiltroTodas),
          scrollDelta: 180,
        );
        _expectContagemDoFiltro(tester, _kFiltroAbertas, 1);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 2);

        // Rola a lista por completo até materializar o cartão da ocorrência concluída MSEN
        final cardOcorrenciaFinder =
            _cardOcorrenciaFinder(_kNotaOcorrenciaConcluida);
        await _garantirVisivel(
          tester,
          find.text('Nota SAP $_kNotaOcorrenciaConcluida'),
          scrollDelta: 180,
        );
        expect(tester.takeException(), isNull);
        expect(cardOcorrenciaFinder, findsOneWidget);

        final cardBounds = tester.getRect(cardOcorrenciaFinder);
        expect(cardBounds.left, greaterThanOrEqualTo(panelBounds.left - 0.5));
        expect(cardBounds.right, lessThanOrEqualTo(panelBounds.right + 0.5));

        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('88%'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Nota SAP $_kNotaOcorrenciaConcluida'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('NM'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('CONCLUÍDA (MSEN)'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Usu: CONC'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Concluída em: 09/10/2026'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text(_kDescricaoOcorrenciaConcluida),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Ativo: EQ-TRAFO-01'),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text(_kLocalOcorrenciaConcluida),
          ),
          bounds: cardBounds,
        );
        _expectTextoSemCorte(
          tester,
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('HH SAP: 6.5h'),
          ),
          bounds: cardBounds,
        );

        // Rola até os controles inferiores do cartão da ocorrência concluída
        final vincularOcorrenciaFinder = find
            .descendant(
              of: cardOcorrenciaFinder,
              matching: find.byWidgetPredicate((w) => w is OutlinedButton),
            )
            .first;
        final verNotaFinder = find
            .descendant(
              of: cardOcorrenciaFinder,
              matching: find.ancestor(
                of: find.text('Ver Nota'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .first;
        final verAnaliseFinder = find
            .descendant(
              of: cardOcorrenciaFinder,
              matching: find.ancestor(
                of: find.text('Ver Análise'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .first;

        await _garantirVisivel(tester, verAnaliseFinder, scrollDelta: 180);
        expect(tester.takeException(), isNull);

        final cardBoundsAtual = tester.getRect(cardOcorrenciaFinder);
        final diagnosticoRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Diagnóstico prévio disponível'),
          ),
        );
        final vincularRect = tester.getRect(vincularOcorrenciaFinder);
        final verNotaRect = tester.getRect(verNotaFinder);
        final verAnaliseRect = tester.getRect(verAnaliseFinder);

        expect(vincularRect.top, greaterThanOrEqualTo(diagnosticoRect.bottom - 1));
        expect(verNotaRect.top, greaterThanOrEqualTo(diagnosticoRect.bottom - 1));
        expect(verAnaliseRect.top, greaterThanOrEqualTo(diagnosticoRect.bottom - 1));
        expect(vincularRect.height, greaterThanOrEqualTo(44));
        expect(verNotaRect.height, greaterThanOrEqualTo(44));
        expect(verAnaliseRect.height, greaterThanOrEqualTo(44));
        expect(vincularRect.right, lessThanOrEqualTo(cardBoundsAtual.right + 0.5));
        expect(verNotaRect.right, lessThanOrEqualTo(cardBoundsAtual.right + 0.5));
        expect(verAnaliseRect.right, lessThanOrEqualTo(cardBoundsAtual.right + 0.5));

        expect(verAnaliseFinder.hitTestable(), findsOneWidget);
        expect(tester.widget<TextButton>(verAnaliseFinder).onPressed, isNotNull);

        await _garantirVisivel(tester, verNotaFinder, scrollDelta: -120);
        expect(verNotaFinder.hitTestable(), findsOneWidget);
        expect(tester.widget<TextButton>(verNotaFinder).onPressed, isNotNull);

        await _garantirVisivelETocar(
          tester,
          vincularOcorrenciaFinder,
          scrollDelta: -120,
        );
        expect(find.text('Sem Grupo Ativo'), findsOneWidget);
        await tester.tap(find.text('Entendi'));
        await tester.pumpAndSettle();
        expect(find.text('Sem Grupo Ativo'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UI-SAP-006.06 — Preservação fora do Claro estreito', () {
    testWidgets(
      'Desktop no tema Claro (>= TFBreakpoints.xs) preserva seletores, cabeçalho e card de demanda horizontais originais',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 800),
        );

        expect(tester.takeException(), isNull);

        final modoHistoricoRect = tester.getRect(_containerDoItem(_kModoHistorico));
        final modoSimilaridadeRect =
            tester.getRect(_containerDoItem(_kModoSimilaridade));
        expect(
          (modoSimilaridadeRect.center.dy - modoHistoricoRect.center.dy).abs(),
          lessThan(4),
        );
        expect(
          modoSimilaridadeRect.left,
          greaterThanOrEqualTo(modoHistoricoRect.right - 1),
        );

        final modoHistText = tester.widget<Text>(find.text(_kModoHistorico));
        expect(modoHistText.maxLines, 1);
        expect(modoHistText.overflow, TextOverflow.ellipsis);

        final explicativoRect = tester.getRect(find.text(_kTextoExplicativo));
        final scoreRect = tester.getRect(find.text(_kScoreAuditavel));
        expect(scoreRect.left, greaterThanOrEqualTo(explicativoRect.right - 1));
        expect(
          (scoreRect.center.dy - explicativoRect.center.dy).abs(),
          lessThan(16),
        );

        final scoreTooltip = tester.widget<Tooltip>(
          find
              .ancestor(
                of: find.text(_kScoreAuditavel),
                matching: find.byType(Tooltip),
              )
              .first,
        );
        expect(scoreTooltip.triggerMode, isNull);

        final abertasRect = tester.getRect(_containerDoItem(_kFiltroAbertas));
        final concluidasRect =
            tester.getRect(_containerDoItem(_kFiltroConcluidas));
        final todasRect = tester.getRect(_containerDoItem(_kFiltroTodas));
        expect((concluidasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
        expect((todasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
        expect(concluidasRect.left, greaterThanOrEqualTo(abertasRect.right - 1));
        expect(todasRect.left, greaterThanOrEqualTo(concluidasRect.right - 1));

        final filtroConcluidasText =
            tester.widget<Text>(find.text(_kFiltroConcluidas));
        expect(filtroConcluidasText.maxLines, 1);
        expect(filtroConcluidasText.overflow, TextOverflow.ellipsis);

        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);

        // Card de demanda aberta preserva Row horizontal e descrição truncada em 1 linha no Desktop
        final descricaoDesktop =
            tester.widget<Text>(find.text(_kDescricaoDemandaLonga));
        expect(descricaoDesktop.maxLines, 1);
        expect(descricaoDesktop.overflow, TextOverflow.ellipsis);

        final notaDemandaRect =
            tester.getRect(find.text('Nota $_kNotaDemandaLonga'));
        final vincularRect = tester.getRect(_botaoVincularGrupoFinder());
        final verDetalhesRect = tester.getRect(_botaoVerDetalhesFinder());
        expect(vincularRect.left, greaterThanOrEqualTo(notaDemandaRect.right - 1));
        expect(verDetalhesRect.left, greaterThanOrEqualTo(vincularRect.right - 1));
        expect(
          (verDetalhesRect.center.dy - vincularRect.center.dy).abs(),
          lessThan(8),
        );
      },
    );

    testWidgets(
      'Desktop no tema Claro (>= TFBreakpoints.xs) preserva Row horizontal no card de ocorrência concluída',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.light,
          viewportSize: const Size(1280, 800),
          dadosCustomizados: _resultadoComOcorrenciaConcluidaEDemanda(),
        );

        expect(tester.takeException(), isNull);

        final cardOcorrenciaFinder =
            _cardOcorrenciaFinder(_kNotaOcorrenciaConcluida);
        await _garantirVisivel(
          tester,
          find.text('Nota SAP $_kNotaOcorrenciaConcluida'),
          scrollDelta: 180,
        );
        expect(tester.takeException(), isNull);

        final notaRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Nota SAP $_kNotaOcorrenciaConcluida'),
          ),
        );
        final statusRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('CONCLUÍDA (MSEN)'),
          ),
        );
        final dataRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Concluída em: 09/10/2026'),
          ),
        );
        expect((statusRect.center.dy - notaRect.center.dy).abs(), lessThan(8));
        expect((dataRect.center.dy - notaRect.center.dy).abs(), lessThan(8));
        expect(statusRect.left, greaterThanOrEqualTo(notaRect.right - 1));
        expect(dataRect.left, greaterThanOrEqualTo(statusRect.right - 1));

        final diagRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Diagnóstico prévio disponível'),
          ),
        );
        final verNotaRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Ver Nota'),
          ),
        );
        final verAnaliseRect = tester.getRect(
          find.descendant(
            of: cardOcorrenciaFinder,
            matching: find.text('Ver Análise'),
          ),
        );
        expect((verNotaRect.center.dy - diagRect.center.dy).abs(), lessThan(12));
        expect(
          (verAnaliseRect.center.dy - verNotaRect.center.dy).abs(),
          lessThan(8),
        );
        expect(verNotaRect.left, greaterThanOrEqualTo(diagRect.right - 1));
        expect(verAnaliseRect.left, greaterThanOrEqualTo(verNotaRect.right - 1));
      },
    );

    testWidgets(
      'Modo AXIA em 360 px preserva árvore original sem ativar recorte Claro móvel',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.axia,
          viewportSize: const Size(360, 800),
          incluirDemandaAberta: false,
        );

        expect(tester.takeException(), isNull);

        final modoHistoricoRect = tester.getRect(_containerDoItem(_kModoHistorico));
        final modoSimilaridadeRect =
            tester.getRect(_containerDoItem(_kModoSimilaridade));
        expect(
          (modoSimilaridadeRect.center.dy - modoHistoricoRect.center.dy).abs(),
          lessThan(4),
        );
        expect(
          modoSimilaridadeRect.left,
          greaterThanOrEqualTo(modoHistoricoRect.right - 1),
        );

        final modoHistText = tester.widget<Text>(find.text(_kModoHistorico));
        expect(modoHistText.maxLines, 1);
        expect(modoHistText.overflow, TextOverflow.ellipsis);

        final explicativoRect = tester.getRect(find.text(_kTextoExplicativo));
        final scoreRect = tester.getRect(find.text(_kScoreAuditavel));
        expect(scoreRect.left, greaterThanOrEqualTo(explicativoRect.right - 1));

        final scoreTooltip = tester.widget<Tooltip>(
          find
              .ancestor(
                of: find.text(_kScoreAuditavel),
                matching: find.byType(Tooltip),
              )
              .first,
        );
        expect(scoreTooltip.triggerMode, isNull);

        await _garantirVisivel(
          tester,
          find.text(_kFiltroTodas),
          scrollDelta: 180,
        );

        final abertasRect = tester.getRect(_containerDoItem(_kFiltroAbertas));
        final concluidasRect =
            tester.getRect(_containerDoItem(_kFiltroConcluidas));
        final todasRect = tester.getRect(_containerDoItem(_kFiltroTodas));
        expect((concluidasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
        expect((todasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
        expect(concluidasRect.left, greaterThanOrEqualTo(abertasRect.right - 1));
        expect(todasRect.left, greaterThanOrEqualTo(concluidasRect.right - 1));

        final filtroAbertasText = tester.widget<Text>(find.text(_kFiltroAbertas));
        expect(filtroAbertasText.maxLines, 1);
        expect(filtroAbertasText.overflow, TextOverflow.ellipsis);

        _expectContagemDoFiltro(tester, _kFiltroAbertas, 2);
        _expectContagemDoFiltro(tester, _kFiltroConcluidas, 1);
        _expectContagemDoFiltro(tester, _kFiltroTodas, 3);
      },
    );

    testWidgets(
      'Tema Dark em 360 px preserva árvore original sem ativar recorte Claro móvel',
      (tester) async {
        final grupoService = _FakeNotaSapGrupoService();

        await _montarPainel(
          tester,
          grupoService: grupoService,
          theme: AppTheme.dark,
          viewportSize: const Size(360, 800),
          incluirDemandaAberta: false,
        );

        expect(tester.takeException(), isNull);

        final modoHistoricoRect = tester.getRect(_containerDoItem(_kModoHistorico));
        final modoSimilaridadeRect =
            tester.getRect(_containerDoItem(_kModoSimilaridade));
        expect(
          (modoSimilaridadeRect.center.dy - modoHistoricoRect.center.dy).abs(),
          lessThan(4),
        );
        expect(
          modoSimilaridadeRect.left,
          greaterThanOrEqualTo(modoHistoricoRect.right - 1),
        );

        final explicativoRect = tester.getRect(find.text(_kTextoExplicativo));
        final scoreRect = tester.getRect(find.text(_kScoreAuditavel));
        expect(scoreRect.left, greaterThanOrEqualTo(explicativoRect.right - 1));

        await _garantirVisivel(
          tester,
          find.text(_kFiltroTodas),
          scrollDelta: 180,
        );

        final abertasRect = tester.getRect(_containerDoItem(_kFiltroAbertas));
        final concluidasRect =
            tester.getRect(_containerDoItem(_kFiltroConcluidas));
        final todasRect = tester.getRect(_containerDoItem(_kFiltroTodas));
        expect((concluidasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
        expect((todasRect.center.dy - abertasRect.center.dy).abs(), lessThan(4));
      },
    );
  });
}
