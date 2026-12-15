import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/models/melhoria_bug.dart';
import '../../lib/models/versao.dart';
import '../../lib/modules/melhorias_bugs/presentation/screens/melhorias_bugs_list_screen.dart';
import '../../lib/modules/melhorias_bugs/presentation/widgets/melhoria_bug_card.dart';

class _ViewportCase {
  final String name;
  final Size size;
  final double textScale;
  final bool expectMobile;

  const _ViewportCase({
    required this.name,
    required this.size,
    required this.textScale,
    required this.expectMobile,
  });
}

const List<_ViewportCase> _kViewports = [
  _ViewportCase(
    name: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
    expectMobile: true,
  ),
  _ViewportCase(
    name: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
    expectMobile: true,
  ),
  _ViewportCase(
    name: '768x900/160%',
    size: Size(768, 900),
    textScale: 1.6,
    expectMobile: false,
  ),
  _ViewportCase(
    name: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
    expectMobile: false,
  ),
];

class _FixtureMelhoriaBug implements MelhoriaBug {
  final String _id;
  final bool _ativo;
  final DateTime _createdAt;
  final String? _versaoId;
  final String? _versaoNome;

  @override
  final String titulo;
  @override
  final String? descricao;
  @override
  final String tipo;
  @override
  final String status;
  @override
  final String? prioridade;
  @override
  final DateTime? prazo;
  @override
  final String? createdBy;
  @override
  final bool isAberta;
  @override
  final bool isPrazoVencido;
  @override
  final bool isPrazoProximo;
  @override
  final int? diasRestantesPrazo;

  _FixtureMelhoriaBug({
    required String id,
    required this.titulo,
    this.descricao,
    required this.tipo,
    required this.status,
    this.prioridade,
    this.prazo,
    this.createdBy,
    this.isAberta = true,
    this.isPrazoVencido = false,
    this.isPrazoProximo = false,
    this.diasRestantesPrazo,
    bool ativo = true,
    DateTime? createdAt,
    String? versaoId,
    String? versaoNome,
  })  : _id = id,
        _ativo = ativo,
        _createdAt = createdAt ?? DateTime(2026, 12, 1),
        _versaoId = versaoId,
        _versaoNome = versaoNome;

  @override
  String get statusLabel => melhoriaBugStatusLabel(status);

  String get _prioridadeLabel {
    switch (prioridade) {
      case 'CRITICA':
        return 'Crítica';
      case 'ALTA':
        return 'Alta';
      case 'MEDIA':
        return 'Média';
      case 'BAIXA':
        return 'Baixa';
      default:
        return 'Sem prioridade';
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isGetter) {
      switch (invocation.memberName) {
        case #id:
        case #codigo:
        case #numero:
          return _id;
        case #ativo:
          return _ativo;
        case #isBug:
          return tipo == kTipoBug;
        case #isMelhoria:
          return tipo == kTipoMelhoria;
        case #isConcluida:
        case #isConcluido:
          return status == 'CONCLUIDO';
        case #isFechada:
        case #isFechado:
          return !isAberta;
        case #isCritica:
          return prioridade == 'CRITICA';
        case #temPrazo:
        case #hasPrazo:
          return prazo != null;
        case #createdAt:
        case #updatedAt:
        case #dataCriacao:
        case #dataAtualizacao:
          return _createdAt;
        case #tipoLabel:
          return tipo == kTipoBug ? 'Bug' : 'Melhoria';
        case #prioridadeLabel:
          return _prioridadeLabel;
        case #versaoId:
          return _versaoId;
        case #versaoNome:
          return _versaoNome;
        case #createdByName:
        case #autorNome:
        case #solicitante:
          return createdBy;
        case #anexos:
        case #tags:
        case #comentarios:
          return const <String>[];
        case #votos:
        case #ordem:
          return 0;
        default:
          return null;
      }
    }
    return null;
  }
}

class _FixtureVersao implements Versao {
  @override
  final String id;
  @override
  final String nome;
  @override
  final String? descricao;
  @override
  final DateTime? dataPrevistaLancamento;

  const _FixtureVersao({
    required this.id,
    required this.nome,
    this.descricao,
    this.dataPrevistaLancamento,
  });

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isGetter) {
      switch (invocation.memberName) {
        case #ativo:
          return true;
        case #status:
          return 'PLANEJADA';
        case #createdAt:
        case #updatedAt:
          return DateTime(2026, 12, 1);
        case #ordem:
          return 0;
        default:
          return null;
      }
    }
    return null;
  }
}

class _LocalMelhoriasFixture {
  final List<_FixtureVersao> versoes;
  final List<_FixtureMelhoriaBug> allItems;
  int loadCalls = 0;

  _LocalMelhoriasFixture({
    List<_FixtureVersao>? versoes,
    List<_FixtureMelhoriaBug>? items,
  })  : versoes = versoes ?? _defaultVersoes(),
        allItems = items ?? _defaultItems();

  static List<_FixtureVersao> _defaultVersoes() => [
        _FixtureVersao(
          id: 'v-3-1',
          nome: 'v3.1 Operacional',
          descricao: 'Evolução de acessibilidade e desempenho',
          dataPrevistaLancamento: DateTime(2026, 12, 20),
        ),
        _FixtureVersao(
          id: 'v-3-2',
          nome: 'v3.2 Relatórios',
          descricao: 'Exportações e filtros avançados',
          dataPrevistaLancamento: DateTime(2027, 1, 15),
        ),
      ];

  static List<_FixtureMelhoriaBug> _defaultItems() => [
        _FixtureMelhoriaBug(
          id: 'mb-1',
          titulo: 'Erro ao exportar lote',
          descricao: 'Falha intermitente no fechamento do relatório CSV',
          tipo: kTipoBug,
          status: 'BACKLOG',
          prioridade: 'CRITICA',
          prazo: DateTime(2026, 12, 10),
          createdBy: 'ana.silva',
          isAberta: true,
          isPrazoVencido: true,
          diasRestantesPrazo: -3,
          ativo: true,
        ),
        _FixtureMelhoriaBug(
          id: 'mb-2',
          titulo: 'Filtro rápido por equipe',
          descricao: 'Permitir salvar filtros frequentes na lista operacional',
          tipo: kTipoMelhoria,
          status: 'ANALISE',
          prioridade: 'ALTA',
          prazo: null,
          createdBy: 'carlos.lima',
          isAberta: true,
          isPrazoVencido: false,
          isPrazoProximo: false,
          ativo: true,
        ),
        _FixtureMelhoriaBug(
          id: 'mb-3',
          titulo: 'Ajuste de leitura em tabela',
          descricao: 'Melhorar contraste de status e cabeçalhos no claro',
          tipo: kTipoMelhoria,
          status: 'DESENVOLVIMENTO',
          prioridade: 'MEDIA',
          prazo: DateTime(2026, 12, 15),
          createdBy: 'marina.costa',
          isAberta: true,
          isPrazoVencido: false,
          isPrazoProximo: true,
          diasRestantesPrazo: 2,
          ativo: true,
        ),
        _FixtureMelhoriaBug(
          id: 'mb-4',
          titulo: 'Correção de ordenação estável',
          descricao: 'Preservar posição dos registros ao atualizar status',
          tipo: kTipoBug,
          status: 'VALIDACAO',
          prioridade: 'BAIXA',
          prazo: DateTime(2026, 12, 28),
          createdBy: 'joao.santos',
          isAberta: true,
          isPrazoVencido: false,
          isPrazoProximo: false,
          diasRestantesPrazo: 15,
          ativo: true,
        ),
        _FixtureMelhoriaBug(
          id: 'mb-5',
          titulo: 'Histórico arquivado concluído',
          descricao: 'Registro encerrado disponível fora de apenas ativos',
          tipo: kTipoMelhoria,
          status: 'CONCLUIDO',
          prioridade: 'BAIXA',
          prazo: DateTime(2026, 11, 20),
          createdBy: 'paula.rocha',
          isAberta: false,
          isPrazoVencido: false,
          isPrazoProximo: false,
          ativo: false,
        ),
      ];

  Future<List<Versao>> getVersoes() async => versoes;

  Future<List<MelhoriaBug>> getItems({
    String? status,
    String? tipo,
    bool ativosApenas = true,
  }) async {
    loadCalls++;
    Iterable<_FixtureMelhoriaBug> result = allItems;
    if (ativosApenas) {
      result = result.where((i) => i._ativo && i.isAberta);
    }
    if (tipo != null) {
      result = result.where((i) => i.tipo == tipo);
    }
    if (status != null) {
      result = result.where((i) => i.status == status);
    }
    return result.toList();
  }
}

void _configureViewport(WidgetTester tester, _ViewportCase viewport) {
  tester.view.physicalSize = viewport.size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _ViewportCase viewport,
  required ThemeData theme,
  required Future<List<Versao>> Function() loadVersoes,
  required Future<List<MelhoriaBug>> Function({
    String? status,
    String? tipo,
    bool ativosApenas,
  }) loadItems,
  bool isProgramador = false,
  Future<MelhoriaBug?> Function(
    BuildContext context,
    MelhoriaBug? item,
    List<Versao> versoes,
  )? openFormOverride,
  bool settle = true,
}) async {
  _configureViewport(tester, viewport);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(viewport.textScale),
          ),
          child: child!,
        );
      },
      home: MelhoriasBugsListScreen(
        key: UniqueKey(),
        loadVersoes: loadVersoes,
        loadItems: loadItems,
        isProgramadorOverride: isProgramador,
        openFormOverride: openFormOverride,
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void _expectWithinViewport(
  WidgetTester tester,
  Finder finder,
  Size viewportSize, {
  required String description,
}) {
  expect(finder, findsOneWidget, reason: '$description deve existir');
  final rect = tester.getRect(finder);
  expect(
    rect.left,
    greaterThanOrEqualTo(0),
    reason: '$description não deve vazar à esquerda (${rect.left})',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(viewportSize.width + 0.5),
    reason: '$description não deve vazar à direita (${rect.right} > ${viewportSize.width})',
  );
  expect(
    rect.top,
    greaterThanOrEqualTo(0),
    reason: '$description não deve vazar acima (${rect.top})',
  );
  expect(
    rect.bottom,
    lessThanOrEqualTo(viewportSize.height + 0.5),
    reason: '$description não deve vazar abaixo (${rect.bottom} > ${viewportSize.height})',
  );
  expect(rect.width, greaterThan(0), reason: '$description deve ter largura > 0');
  expect(rect.height, greaterThan(0), reason: '$description deve ter altura > 0');
}

void _expectHorizontallyWithinViewport(
  WidgetTester tester,
  Finder finder,
  Size viewportSize, {
  required String description,
}) {
  expect(finder, findsOneWidget, reason: '$description deve existir');
  final rect = tester.getRect(finder);
  expect(
    rect.left,
    greaterThanOrEqualTo(0),
    reason: '$description não deve vazar à esquerda (${rect.left})',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(viewportSize.width + 0.5),
    reason:
        '$description não deve vazar à direita (${rect.right} > ${viewportSize.width})',
  );
  expect(rect.width, greaterThan(0), reason: '$description deve ter largura > 0');
  expect(rect.height, greaterThan(0), reason: '$description deve ter altura > 0');
}

Future<void> _scrollToRevealByGesture(
  WidgetTester tester,
  Finder target, {
  required Size viewportSize,
  Finder? scrollableFinder,
  double stepY = -140,
  int maxDrags = 18,
  bool settle = true,
  bool requireHitTestable = false,
}) async {
  final scrollView =
      scrollableFinder ?? find.byKey(const Key('melhorias_bugs_scroll_view'));

  bool isReady() {
    if (target.evaluate().isEmpty) return false;
    final rect = tester.getRect(target.first);
    if (requireHitTestable) {
      return rect.center.dy >= 8 &&
          rect.center.dy <= viewportSize.height - 8 &&
          target.first.hitTestable().evaluate().isNotEmpty;
    }
    return rect.bottom > 0 && rect.top < viewportSize.height;
  }

  for (var i = 0; i < maxDrags && !isReady(); i++) {
    await tester.drag(scrollView, Offset(0, stepY));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<void> _expectHitTestableAndTap(
  WidgetTester tester,
  Finder finder, {
  required String description,
  bool settle = true,
}) async {
  expect(
    finder,
    findsOneWidget,
    reason: '$description deve existir antes do toque',
  );
  expect(
    finder.hitTestable(),
    findsOneWidget,
    reason: '$description deve receber hit-test sem obstrução',
  );
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

/// Verifica se o erro corresponde exclusivamente ao overflow legado de
/// [TFStatusBadge] chamado dentro de [MelhoriaBugCard] no checkpoint 9d5af11
/// para temas não-Claro (Escuro e AXIA) sob largura/escala mobile restritas.
bool _isLegacyCardBadgeOverflow(FlutterErrorDetails details) {
  final summary = details.exceptionAsString();
  final fullText = details.toString();
  final isRenderFlexOverflow = summary.contains('A RenderFlex overflowed') ||
      fullText.contains('A RenderFlex overflowed');
  if (!isRenderFlexOverflow) return false;
  if (fullText.contains('The relevant error-causing widget was:')) {
    final afterCause =
        fullText.split('The relevant error-causing widget was:').last;
    final causeLine = afterCause
        .split('\n')
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    if (causeLine.contains('.dart:')) {
      return causeLine.contains('tf_status_badge.dart');
    }
  }
  return fullText.contains('TFStatusBadge') ||
      fullText.contains('tf_status_badge.dart');
}

double _computeWcagContrastRatio(Color foreground, Color background) {
  final opaqueBackground = Color.alphaBlend(background, Colors.white);
  final effectiveForeground = Color.alphaBlend(foreground, opaqueBackground);
  final fgLum = effectiveForeground.computeLuminance();
  final bgLum = opaqueBackground.computeLuminance();
  final lighter = fgLum > bgLum ? fgLum : bgLum;
  final darker = fgLum > bgLum ? bgLum : fgLum;
  return (lighter + 0.05) / (darker + 0.05);
}

({
  Color foreground,
  Color background,
  Finder badgeBoxFinder,
  bool hasStatusSemantics,
}) _extractRenderedBadgeColors(
  WidgetTester tester, {
  required Finder cardFinder,
  required String label,
}) {
  final textFinder = find.descendant(
    of: cardFinder,
    matching: find.text(label),
  );
  expect(
    textFinder,
    findsOneWidget,
    reason: 'Etiqueta "$label" deve estar renderizada no cartão',
  );

  final richTextFinder = find.descendant(
    of: textFinder,
    matching: find.byType(RichText),
  );
  expect(
    richTextFinder,
    findsOneWidget,
    reason: 'RichText renderizado da etiqueta "$label" deve existir',
  );
  final richText = tester.widget<RichText>(richTextFinder);
  final foreground = richText.text.style?.color;
  expect(
    foreground,
    isNotNull,
    reason: 'Cor do texto renderizado da etiqueta "$label" não pode ser nula',
  );

  DecoratedBox? badgeBox;
  Element? badgeBoxElement;
  tester.element(textFinder).visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).color != null) {
      badgeBox = widget;
      badgeBoxElement = ancestor;
      return false;
    }
    return true;
  });
  expect(
    badgeBox,
    isNotNull,
    reason: 'Fundo renderizado (DecoratedBox) da etiqueta "$label" deve existir',
  );

  var hasStatusSemantics = false;
  badgeBoxElement!.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is MelhoriaBugCard) {
      return false;
    }
    if (widget is Semantics && widget.properties.label == 'Status: $label') {
      hasStatusSemantics = true;
      return false;
    }
    return true;
  });

  final background = (badgeBox!.decoration as BoxDecoration).color!;
  final badgeBoxFinder =
      find.byElementPredicate((element) => element == badgeBoxElement);

  return (
    foreground: foreground!,
    background: background,
    badgeBoxFinder: badgeBoxFinder,
    hasStatusSemantics: hasStatusSemantics,
  );
}

Finder _expectRenderedBadge(
  WidgetTester tester, {
  required Finder cardFinder,
  required String label,
  required Color expectedForeground,
  required Color expectedBackground,
  IconData? expectedIcon,
  double? minContrastRatio,
  bool expectStatusSemantics = true,
}) {
  final extracted = _extractRenderedBadgeColors(
    tester,
    cardFinder: cardFinder,
    label: label,
  );

  expect(
    extracted.foreground,
    expectedForeground,
    reason:
        'Texto renderizado da etiqueta "$label" deve usar a cor esperada ($expectedForeground)',
  );
  expect(
    extracted.background,
    expectedBackground,
    reason:
        'Fundo renderizado da etiqueta "$label" deve preservar a cor esperada ($expectedBackground)',
  );

  if (expectedIcon != null) {
    final iconFinder = find.descendant(
      of: extracted.badgeBoxFinder,
      matching: find.byIcon(expectedIcon),
    );
    expect(
      iconFinder,
      findsOneWidget,
      reason: 'Marcador/ícone da etiqueta "$label" deve ser preservado',
    );
    expect(
      tester.widget<Icon>(iconFinder).color,
      expectedForeground,
      reason:
          'Cor do ícone renderizado da etiqueta "$label" deve acompanhar o texto',
    );
  }

  if (expectStatusSemantics) {
    expect(
      extracted.hasStatusSemantics,
      isTrue,
      reason: 'Semântica "Status: $label" deve ser preservada na etiqueta',
    );
  }

  if (minContrastRatio != null) {
    final ratio = _computeWcagContrastRatio(
      extracted.foreground,
      extracted.background,
    );
    expect(
      ratio,
      greaterThanOrEqualTo(minContrastRatio),
      reason:
          'Contraste computado da etiqueta "$label" '
          '(${extracted.foreground} sobre ${extracted.background}) '
          'foi ${ratio.toStringAsFixed(2)}:1, abaixo de ${minContrastRatio.toStringAsFixed(2)}:1',
    );
  }

  return extracted.badgeBoxFinder;
}

Future<void> _pumpCards(
  WidgetTester tester, {
  required _ViewportCase viewport,
  required ThemeData theme,
  required List<Widget> cards,
}) async {
  _configureViewport(tester, viewport);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(viewport.textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cards,
          ),
        ),
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  group('MelhoriasBugsListScreen — Evolução Claro (TFDS + Navy) nas 4 dimensões', () {
    for (final viewport in _kViewports) {
      testWidgets(
        'Claro em ${viewport.name}: sem overflow, controles alcançáveis com hit-test, badges legíveis e Reportar sem obstrução',
        (tester) async {
          final fixture = _LocalMelhoriasFixture();
          MelhoriaBug? formTarget;
          int reportarCalls = 0;

          await _pumpScreen(
            tester,
            viewport: viewport,
            theme: TaskFlowTheme.light(),
            loadVersoes: fixture.getVersoes,
            loadItems: fixture.getItems,
            isProgramador: true,
            openFormOverride: (ctx, item, versoes) async {
              reportarCalls++;
              formTarget = item;
              return null;
            },
          );

          // Sem erros de layout/overflow
          expect(tester.takeException(), isNull);

          // Identidade visual exclusiva do tema Claro (superfícies + navy)
          expect(
            find.byKey(const Key('melhorias_bugs_claro_header_surface')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('melhorias_bugs_claro_indicadores_shell')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('melhorias_bugs_claro_filters_surface')),
            findsOneWidget,
          );

          final badgeContainer = tester.widget<Container>(
            find.byKey(const Key('melhorias_bugs_count_badge')),
          );
          final badgeDecoration = badgeContainer.decoration! as BoxDecoration;
          expect(badgeDecoration.color, TFPrimitiveColors.navy800);

          // Rótulos principais e contador preservados
          expect(find.text('Central de Evolução'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const Key('melhorias_bugs_count_badge')),
              matching: find.text('4'),
            ),
            findsOneWidget,
          );

          // Reportar reposicionado fora de FAB flutuante para não cobrir cartões/estados
          expect(find.byType(FloatingActionButton), findsNothing);

          // Alcance do botão de indicadores (especialmente crítico em 320x640/200%)
          final indicadoresFinder =
              find.byKey(const Key('melhorias_bugs_indicadores_btn'));
          _expectWithinViewport(
            tester,
            indicadoresFinder,
            viewport.size,
            description: 'Botão de indicadores em ${viewport.name}',
          );

          // Alcance do botão Reportar / Reportar Item
          final reportarFinder =
              find.byKey(const Key('melhorias_bugs_reportar_btn'));
          _expectWithinViewport(
            tester,
            reportarFinder,
            viewport.size,
            description: 'Botão Reportar em ${viewport.name}',
          );
          expect(
            find.text(viewport.expectMobile ? 'Reportar' : 'Reportar Item'),
            findsOneWidget,
          );

          // Expandir indicadores via toque real com confirmação de hit-test
          await _expectHitTestableAndTap(
            tester,
            indicadoresFinder,
            description: 'Botão de indicadores (expandir) em ${viewport.name}',
          );
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('melhorias_bugs_metricas_panel')),
            findsOneWidget,
          );
          expect(find.text('Total Listado'), findsOneWidget);
          expect(find.text('Bugs Críticos'), findsOneWidget);
          expect(find.text('Sugestões'), findsOneWidget);
          expect(
            find.text(viewport.expectMobile ? 'Roadmap' : 'Versões Roadmap'),
            findsOneWidget,
          );

          // Recolher indicadores novamente com hit-test
          await _expectHitTestableAndTap(
            tester,
            indicadoresFinder,
            description: 'Botão de indicadores (recolher) em ${viewport.name}',
          );
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('melhorias_bugs_metricas_panel')),
            findsNothing,
          );

          // Acionar Reportar com hit-test e verificar que não sobrepõe cartões/lista
          final reportarRect = tester.getRect(reportarFinder);
          final firstItemFinder = find.textContaining(
            'Erro ao exportar lote',
            findRichText: true,
          );
          if (firstItemFinder.evaluate().isNotEmpty) {
            final firstItemRect = tester.getRect(firstItemFinder.first);
            expect(
              reportarRect.overlaps(firstItemRect),
              isFalse,
              reason:
                  'Botão Reportar não deve sobrepor o primeiro item da lista em ${viewport.name}',
            );
          }
          await _expectHitTestableAndTap(
            tester,
            reportarFinder,
            description: 'Botão Reportar em ${viewport.name}',
          );
          expect(reportarCalls, 1);
          expect(formTarget, isNull);

          // No desktop/tablet (768 e 1440), verificar tabela + superfície Claro + troca para Cards
          if (!viewport.expectMobile) {
            expect(
              find.byKey(const Key('melhorias_bugs_claro_table_surface')),
              findsOneWidget,
            );
            expect(find.byType(TFDataTable<MelhoriaBug>), findsOneWidget);

            // Alternar para Cards com hit-test, validar badges sem FittedBox e retornar para Tabela
            await _expectHitTestableAndTap(
              tester,
              find.byTooltip('Visualização em Cards'),
              description: 'Alternar para Cards em ${viewport.name}',
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(TFDataTable<MelhoriaBug>), findsNothing);

            final firstDesktopCard = find.ancestor(
              of: find.text('Erro ao exportar lote'),
              matching: find.byType(MelhoriaBugCard),
            );
            await _scrollToRevealByGesture(
              tester,
              firstDesktopCard,
              viewportSize: viewport.size,
            );
            expect(tester.takeException(), isNull);
            expect(firstDesktopCard, findsOneWidget);
            expect(
              find.descendant(
                of: firstDesktopCard,
                matching: find.byType(FittedBox),
              ),
              findsNothing,
            );
            expect(
              find.descendant(of: firstDesktopCard, matching: find.text('BUG')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: firstDesktopCard,
                matching: find.text('Crítica'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: firstDesktopCard,
                matching: find.text('Vencido há 3d'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: firstDesktopCard,
                matching: find.text('Aguardando análise'),
              ),
              findsOneWidget,
            );

            final tabelaToggle = find.byTooltip('Visualização em Tabela');
            await _scrollToRevealByGesture(
              tester,
              tabelaToggle,
              viewportSize: viewport.size,
              stepY: 120,
              requireHitTestable: true,
            );
            await _expectHitTestableAndTap(
              tester,
              tabelaToggle,
              description: 'Alternar para Tabela em ${viewport.name}',
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(TFDataTable<MelhoriaBug>), findsOneWidget);
          } else {
            // No mobile (320/200 e 390/160): localizar cartões preguiçosos por gesto
            final firstCardFinder = find.ancestor(
              of: find.text('Erro ao exportar lote'),
              matching: find.byType(MelhoriaBugCard),
            );
            await _scrollToRevealByGesture(
              tester,
              firstCardFinder,
              viewportSize: viewport.size,
              requireHitTestable: true,
            );
            expect(tester.takeException(), isNull);
            expect(firstCardFinder, findsOneWidget);

            // Cartão Claro em largura/escala restritas preserva os 4 badges sem FittedBox
            expect(
              find.descendant(
                of: firstCardFinder,
                matching: find.byKey(
                  const Key('melhoria_bug_card_claro_constrained_badges'),
                ),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: firstCardFinder,
                matching: find.byType(FittedBox),
              ),
              findsNothing,
            );
            for (final badgeLabel in const [
              'BUG',
              'Crítica',
              'Vencido há 3d',
              'Aguardando análise',
            ]) {
              _expectHorizontallyWithinViewport(
                tester,
                find.descendant(
                  of: firstCardFinder,
                  matching: find.text(badgeLabel),
                ),
                viewport.size,
                description: 'Badge "$badgeLabel" em ${viewport.name}',
              );
            }

            // Confirmar toque real no cartão com hit-test
            await _expectHitTestableAndTap(
              tester,
              firstCardFinder,
              description: 'Cartão do primeiro item em ${viewport.name}',
            );
            expect(tester.takeException(), isNull);
            expect(reportarCalls, 2);
            expect(formTarget?.titulo, 'Erro ao exportar lote');

            // Localizar por gesto o 3º cartão (status longo "Em desenvolvimento") sem overflow
            final thirdCardFinder = find.ancestor(
              of: find.text('Ajuste de leitura em tabela'),
              matching: find.byType(MelhoriaBugCard),
            );
            await _scrollToRevealByGesture(
              tester,
              thirdCardFinder,
              viewportSize: viewport.size,
            );
            expect(tester.takeException(), isNull);
            expect(thirdCardFinder, findsOneWidget);
            for (final badgeLabel in const [
              'MELHORIA',
              'Média',
              'Vence em 2d',
              'Em desenvolvimento',
            ]) {
              _expectHorizontallyWithinViewport(
                tester,
                find.descendant(
                  of: thirdCardFinder,
                  matching: find.text(badgeLabel),
                ),
                viewport.size,
                description:
                    'Badge "$badgeLabel" (status longo) em ${viewport.name}',
              );
            }
          }
        },
      );
    }
  });

  group('MelhoriasBugsListScreen — Estados (Carregamento, Vazio, Sucesso e Erro) nas 4 dimensões', () {
    for (final viewport in _kViewports) {
      testWidgets('Estados completos em ${viewport.name} no Claro sem overflow', (tester) async {
        final fixture = _LocalMelhoriasFixture();

        // 1. Estado de Carregamento (localizando TFLoading preguiçoso por gesto abaixo dos filtros)
        final loadingCompleter = Completer<List<MelhoriaBug>>();
        await _pumpScreen(
          tester,
          viewport: viewport,
          theme: TaskFlowTheme.light(),
          loadVersoes: fixture.getVersoes,
          loadItems: ({status, tipo, ativosApenas = true}) =>
              loadingCompleter.future,
          settle: false,
        );
        await _scrollToRevealByGesture(
          tester,
          find.byType(TFLoading),
          viewportSize: viewport.size,
          settle: false,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.text('Carregando melhorias e bugs...'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);

        // Conclui carregamento -> Estado de Sucesso (localizando item preguiçoso por gesto)
        loadingCompleter.complete(await fixture.getItems());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(TFLoading), findsNothing);
        final firstLoadedItem = find.textContaining(
          'Erro ao exportar lote',
          findRichText: true,
        );
        await _scrollToRevealByGesture(
          tester,
          firstLoadedItem,
          viewportSize: viewport.size,
        );
        expect(tester.takeException(), isNull);
        expect(firstLoadedItem, findsWidgets);

        // 2. Estado de Erro + Recuperação via Tentar novamente (gesto + hit-test)
        var shouldFail = true;
        await _pumpScreen(
          tester,
          viewport: viewport,
          theme: TaskFlowTheme.light(),
          loadVersoes: fixture.getVersoes,
          loadItems: ({status, tipo, ativosApenas = true}) async {
            if (shouldFail) {
              throw Exception('Falha simulada de rede');
            }
            return fixture.getItems(
              status: status,
              tipo: tipo,
              ativosApenas: ativosApenas,
            );
          },
        );
        expect(tester.takeException(), isNull);

        // Limpa o SnackBar antes do gesto/toque para evitar sobreposição em 320x640/200%
        ScaffoldMessenger.of(
          tester.element(find.byType(MelhoriasBugsListScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        final errorStateFinder =
            find.byKey(const Key('melhorias_bugs_error_state'));
        await _scrollToRevealByGesture(
          tester,
          errorStateFinder,
          viewportSize: viewport.size,
        );
        expect(tester.takeException(), isNull);
        expect(errorStateFinder, findsOneWidget);
        expect(find.text('Erro ao carregar itens'), findsOneWidget);
        expect(
          find.descendant(
            of: errorStateFinder,
            matching: find.textContaining('Falha simulada de rede'),
          ),
          findsOneWidget,
        );
        expect(find.byType(FloatingActionButton), findsNothing);

        final retryFinder = find.byKey(const Key('melhorias_bugs_retry_btn'));
        await _scrollToRevealByGesture(
          tester,
          retryFinder,
          viewportSize: viewport.size,
          requireHitTestable: true,
        );
        final reportarBtnInError =
            find.byKey(const Key('melhorias_bugs_reportar_btn'));
        if (reportarBtnInError.evaluate().isNotEmpty) {
          expect(
            tester
                .getRect(reportarBtnInError)
                .overlaps(tester.getRect(retryFinder)),
            isFalse,
            reason:
                'Botão Reportar não deve sobrepor o botão de recuperação em erro',
          );
        }
        shouldFail = false;
        await _expectHitTestableAndTap(
          tester,
          retryFinder,
          description: 'Botão Tentar novamente em ${viewport.name}',
        );
        expect(tester.takeException(), isNull);
        expect(errorStateFinder, findsNothing);
        await _scrollToRevealByGesture(
          tester,
          firstLoadedItem,
          viewportSize: viewport.size,
        );
        expect(tester.takeException(), isNull);
        expect(firstLoadedItem, findsWidgets);

        // 3. Estado Vazio (sem itens) + ação acessível por gesto e hit-test
        int reportFromEmptyCalls = 0;
        await _pumpScreen(
          tester,
          viewport: viewport,
          theme: TaskFlowTheme.light(),
          loadVersoes: fixture.getVersoes,
          loadItems: ({status, tipo, ativosApenas = true}) async => const [],
          openFormOverride: (ctx, item, versoes) async {
            reportFromEmptyCalls++;
            return null;
          },
        );
        expect(tester.takeException(), isNull);
        final emptyStateFinder =
            find.byKey(const Key('melhorias_bugs_empty_state'));
        await _scrollToRevealByGesture(
          tester,
          emptyStateFinder,
          viewportSize: viewport.size,
        );
        expect(tester.takeException(), isNull);
        expect(emptyStateFinder, findsOneWidget);
        expect(find.text('Nenhum item registrado'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);

        final emptyActionFinder =
            find.byKey(const Key('melhorias_bugs_empty_action_btn'));
        await _scrollToRevealByGesture(
          tester,
          emptyActionFinder,
          viewportSize: viewport.size,
          requireHitTestable: true,
        );
        final reportarBtnInEmpty =
            find.byKey(const Key('melhorias_bugs_reportar_btn'));
        if (reportarBtnInEmpty.evaluate().isNotEmpty) {
          expect(
            tester
                .getRect(reportarBtnInEmpty)
                .overlaps(tester.getRect(emptyActionFinder)),
            isFalse,
            reason: 'Botão Reportar não deve sobrepor a ação do estado vazio',
          );
        }
        await _expectHitTestableAndTap(
          tester,
          emptyActionFinder,
          description: 'Ação do estado vazio em ${viewport.name}',
        );
        expect(reportFromEmptyCalls, 1);
      });
    }
  });

  group('MelhoriasBugsListScreen — Comportamento operacional preservado (Antes × Depois)', () {
    testWidgets(
      'Preserva busca, filtros, atalhos do programador, ordenação, prioridade, contadores e recarga ao salvar',
      (tester) async {
        final fixture = _LocalMelhoriasFixture();
        MelhoriaBug? editedItem;

        await _pumpScreen(
          tester,
          viewport: _kViewports.last, // 1440x900/100%
          theme: TaskFlowTheme.light(),
          loadVersoes: fixture.getVersoes,
          loadItems: fixture.getItems,
          isProgramador: true,
          openFormOverride: (ctx, item, versoes) async {
            editedItem = item;
            return item ?? fixture.allItems.first;
          },
        );

        expect(tester.takeException(), isNull);

        // Ordenação preservada conforme fixture (top -> bottom)
        final y1 = tester.getTopLeft(find.text('Erro ao exportar lote')).dy;
        final y2 = tester.getTopLeft(find.text('Filtro rápido por equipe')).dy;
        final y3 = tester.getTopLeft(find.text('Ajuste de leitura em tabela')).dy;
        final y4 = tester.getTopLeft(find.text('Correção de ordenação estável')).dy;
        expect(y1, lessThan(y2));
        expect(y2, lessThan(y3));
        expect(y3, lessThan(y4));

        // Prioridades exibidas na tabela
        expect(find.text('Crítica'), findsOneWidget);
        expect(find.text('Alta'), findsOneWidget);
        expect(find.text('Média'), findsOneWidget);
        expect(find.text('Baixa'), findsOneWidget);

        // Banner de pendências do programador com contadores e atalhos reais com hit-test
        expect(
          find.byKey(const Key('melhorias_bugs_programador_banner')),
          findsOneWidget,
        );
        expect(find.text('Pendências:'), findsOneWidget);
        expect(find.text('1 vencidos'), findsOneWidget);
        expect(find.text('1 sem prazo'), findsOneWidget);
        expect(find.text('1 vencendo logo'), findsOneWidget);
        expect(find.text('1 em análise'), findsOneWidget);

        // Atalho de vencidos no banner filtra e desmarca corretamente
        await _expectHitTestableAndTap(
          tester,
          find.text('1 vencidos'),
          description: 'Atalho 1 vencidos no banner',
        );
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);

        await _expectHitTestableAndTap(
          tester,
          find.text('1 vencidos'),
          description: 'Desmarcar atalho 1 vencidos no banner',
        );
        expect(find.text('Filtro rápido por equipe'), findsOneWidget);

        // Atalho de BACKLOG (em análise) no banner recarrega com filtro de status e desmarca
        await _expectHitTestableAndTap(
          tester,
          find.text('1 em análise'),
          description: 'Atalho 1 em análise no banner',
        );
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);

        await _expectHitTestableAndTap(
          tester,
          find.text('1 em análise'),
          description: 'Desmarcar atalho 1 em análise no banner',
        );
        expect(find.text('Filtro rápido por equipe'), findsOneWidget);

        // Expandir métricas e validar contadores (4 total, 1 bug crítico, 2 sugestões, 2 versões)
        await _expectHitTestableAndTap(
          tester,
          find.byKey(const Key('melhorias_bugs_indicadores_btn')),
          description: 'Botão de indicadores na visão operacional',
        );
        expect(find.text('Total Listado'), findsOneWidget);
        expect(find.text('Bugs Críticos'), findsOneWidget);
        expect(find.text('Sugestões'), findsOneWidget);
        expect(find.text('Versões Roadmap'), findsOneWidget);

        // Busca por descrição + estado vazio de busca + Limpar Busca
        await tester.enterText(find.byType(TextField), 'CSV');
        await tester.pumpAndSettle();
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const Key('melhorias_bugs_count_badge')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField), 'termo-inexistente-xyz');
        await tester.pumpAndSettle();
        expect(find.text('Nenhum resultado encontrado'), findsOneWidget);
        await _expectHitTestableAndTap(
          tester,
          find.text('Limpar Busca'),
          description: 'Botão Limpar Busca',
        );
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsOneWidget);

        // Filtros de prazo: Vencidos, Sem Prazo, Vencendo em breve
        await _expectHitTestableAndTap(
          tester,
          find.text('Vencidos'),
          description: 'Chip Vencidos',
        );
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);

        await _expectHitTestableAndTap(
          tester,
          find.text('Sem Prazo'),
          description: 'Chip Sem Prazo',
        );
        expect(find.text('Filtro rápido por equipe'), findsOneWidget);
        expect(find.text('Erro ao exportar lote'), findsNothing);

        await _expectHitTestableAndTap(
          tester,
          find.text('Vencendo em breve'),
          description: 'Chip Vencendo em breve',
        );
        expect(find.text('Ajuste de leitura em tabela'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);

        // Limpar Filtros restaura lista completa ativa
        await _expectHitTestableAndTap(
          tester,
          find.text('Limpar Filtros'),
          description: 'Ação Limpar Filtros',
        );
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Correção de ordenação estável'), findsOneWidget);

        // Desmarcar Apenas Ativos inclui registro concluído
        await _expectHitTestableAndTap(
          tester,
          find.text('Apenas Ativos'),
          description: 'Desmarcar Apenas Ativos',
        );
        expect(find.text('Histórico arquivado concluído'), findsOneWidget);

        // Remarcar Apenas Ativos remove registro concluído
        await _expectHitTestableAndTap(
          tester,
          find.text('Apenas Ativos'),
          description: 'Remarcar Apenas Ativos',
        );
        expect(find.text('Histórico arquivado concluído'), findsNothing);

        // Filtro por Tipo via TFDropdown
        await _expectHitTestableAndTap(
          tester,
          find.text('Todos os Tipos'),
          description: 'Dropdown Tipo',
        );
        await tester.tap(find.text('Bugs').last);
        await tester.pumpAndSettle();
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Correção de ordenação estável'), findsOneWidget);
        expect(find.text('Filtro rápido por equipe'), findsNothing);

        // Filtro por Status via TFDropdown
        await _expectHitTestableAndTap(
          tester,
          find.text('Todos os Status'),
          description: 'Dropdown Status',
        );
        await tester.tap(find.text(melhoriaBugStatusLabel('BACKLOG')).last);
        await tester.pumpAndSettle();
        expect(find.text('Erro ao exportar lote'), findsOneWidget);
        expect(find.text('Correção de ordenação estável'), findsNothing);

        // Ocultar avisos do programador
        await _expectHitTestableAndTap(
          tester,
          find.byTooltip('Ocultar avisos'),
          description: 'Fechar banner do programador',
        );
        expect(
          find.byKey(const Key('melhorias_bugs_programador_banner')),
          findsNothing,
        );

        // Comando de edição aciona formulário com item e recarrega lista ao retornar resultado
        final loadsBeforeEdit = fixture.loadCalls;
        await _expectHitTestableAndTap(
          tester,
          find.byTooltip('Visualizar / Editar').first,
          description: 'Botão Visualizar / Editar',
        );
        expect(editedItem?.titulo, 'Erro ao exportar lote');
        expect(fixture.loadCalls, greaterThan(loadsBeforeEdit));
      },
    );

    testWidgets(
      'Roles reais: usuário comum não exibe banner de programador e mantém Reportar, filtros e indicadores operacionais',
      (tester) async {
        final fixture = _LocalMelhoriasFixture();
        int reportarCalls = 0;

        await _pumpScreen(
          tester,
          viewport: _kViewports.last, // 1440x900/100%
          theme: TaskFlowTheme.light(),
          loadVersoes: fixture.getVersoes,
          loadItems: fixture.getItems,
          isProgramador: false,
          openFormOverride: (ctx, item, versoes) async {
            reportarCalls++;
            return null;
          },
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('melhorias_bugs_programador_banner')),
          findsNothing,
        );
        expect(find.text('Pendências:'), findsNothing);

        // Fluxo operacional completo disponível ao usuário comum
        expect(find.text('Central de Evolução'), findsOneWidget);
        expect(find.text('Crítica'), findsOneWidget);
        expect(find.text('Alta'), findsOneWidget);
        expect(find.text('Média'), findsOneWidget);
        expect(find.text('Baixa'), findsOneWidget);

        await _expectHitTestableAndTap(
          tester,
          find.byKey(const Key('melhorias_bugs_indicadores_btn')),
          description: 'Indicadores para usuário comum',
        );
        expect(find.text('Total Listado'), findsOneWidget);

        await _expectHitTestableAndTap(
          tester,
          find.byKey(const Key('melhorias_bugs_reportar_btn')),
          description: 'Reportar Item para usuário comum',
        );
        expect(reportarCalls, 1);
      },
    );
  });

  group('MelhoriasBugsListScreen — Paridade nos temas Escuro e AXIA (sem vazamento do Claro)', () {
    final nonLightThemes = <String, ({ThemeData theme, TFSemanticColors expectedColors})>{
      'Escuro': (
        theme: TaskFlowTheme.dark(),
        expectedColors: TFSemanticColors.dark(),
      ),
      'AXIA': (
        theme: TaskFlowTheme.axia(),
        expectedColors: TFSemanticColors.axia(),
      ),
    };

    for (final entry in nonLightThemes.entries) {
      for (final viewport in _kViewports) {
        final testLabel = viewport.expectMobile
            ? '${entry.key} em ${viewport.name}: mantém tokens do tema, paridade com 9d5af11 (sem vazamento Claro e sem novos erros fora do TFStatusBadge legado)'
            : '${entry.key} em ${viewport.name}: mantém tokens do tema, zero overflow e paridade funcional';

        testWidgets(
          testLabel,
          (tester) async {
            final fixture = _LocalMelhoriasFixture();

            if (!viewport.expectMobile) {
              await _pumpScreen(
                tester,
                viewport: viewport,
                theme: entry.value.theme,
                loadVersoes: fixture.getVersoes,
                loadItems: fixture.getItems,
                isProgramador: true,
              );

              expect(tester.takeException(), isNull);

              // Não aplica superfícies exclusivas do tema Claro em Escuro/AXIA
              expect(
                find.byKey(const Key('melhorias_bugs_claro_header_surface')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_indicadores_shell')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_filters_surface')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_table_surface')),
                findsNothing,
              );

              final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
              expect(
                scaffold.backgroundColor,
                entry.value.expectedColors.background,
              );

              final badgeContainer = tester.widget<Container>(
                find.byKey(const Key('melhorias_bugs_count_badge')),
              );
              final badgeDecoration =
                  badgeContainer.decoration! as BoxDecoration;
              expect(
                badgeDecoration.color,
                entry.value.expectedColors.primary.withValues(alpha: 0.12),
              );

              expect(find.byType(FloatingActionButton), findsNothing);
              final indicadoresFinder =
                  find.byKey(const Key('melhorias_bugs_indicadores_btn'));
              _expectWithinViewport(
                tester,
                indicadoresFinder,
                viewport.size,
                description: 'Indicadores em ${entry.key} ${viewport.name}',
              );
              final reportarFinder =
                  find.byKey(const Key('melhorias_bugs_reportar_btn'));
              _expectWithinViewport(
                tester,
                reportarFinder,
                viewport.size,
                description: 'Reportar em ${entry.key} ${viewport.name}',
              );
              expect(reportarFinder.hitTestable(), findsOneWidget);

              await _expectHitTestableAndTap(
                tester,
                indicadoresFinder,
                description: 'Indicadores em ${entry.key} ${viewport.name}',
              );
              expect(tester.takeException(), isNull);
              expect(find.text('Total Listado'), findsOneWidget);
              return;
            }

            // Mobile (320/200 e 390/160): o recorte Claro não altera MelhoriaBugCard
            // em Escuro/AXIA (comportamento legado 9d5af11 preservado). Capturamos
            // FlutterErrorDetails para garantir que nenhum erro novo ou fora do
            // TFStatusBadge legado seja introduzido na tela ou nos controles.
            final previousOnError = FlutterError.onError;
            final capturedErrors = <FlutterErrorDetails>[];
            FlutterError.onError = (details) {
              capturedErrors.add(details);
            };

            try {
              await _pumpScreen(
                tester,
                viewport: viewport,
                theme: entry.value.theme,
                loadVersoes: fixture.getVersoes,
                loadItems: fixture.getItems,
                isProgramador: true,
              );

              // Não aplica superfícies/layout exclusivos do tema Claro em Escuro/AXIA
              expect(
                find.byKey(const Key('melhorias_bugs_claro_header_surface')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_indicadores_shell')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_filters_surface')),
                findsNothing,
              );
              expect(
                find.byKey(const Key('melhorias_bugs_claro_table_surface')),
                findsNothing,
              );
              expect(
                find.byKey(
                  const Key('melhoria_bug_card_claro_constrained_badges'),
                ),
                findsNothing,
              );

              final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
              expect(
                scaffold.backgroundColor,
                entry.value.expectedColors.background,
              );

              final badgeContainer = tester.widget<Container>(
                find.byKey(const Key('melhorias_bugs_count_badge')),
              );
              final badgeDecoration =
                  badgeContainer.decoration! as BoxDecoration;
              expect(
                badgeDecoration.color,
                entry.value.expectedColors.primary.withValues(alpha: 0.12),
              );

              // Paridade operacional: indicadores e Reportar alcançáveis com hit-test
              expect(find.byType(FloatingActionButton), findsNothing);
              final indicadoresFinder =
                  find.byKey(const Key('melhorias_bugs_indicadores_btn'));
              _expectWithinViewport(
                tester,
                indicadoresFinder,
                viewport.size,
                description: 'Indicadores em ${entry.key} ${viewport.name}',
              );
              final reportarFinder =
                  find.byKey(const Key('melhorias_bugs_reportar_btn'));
              _expectWithinViewport(
                tester,
                reportarFinder,
                viewport.size,
                description: 'Reportar em ${entry.key} ${viewport.name}',
              );
              expect(reportarFinder.hitTestable(), findsOneWidget);

              await _expectHitTestableAndTap(
                tester,
                indicadoresFinder,
                description: 'Indicadores em ${entry.key} ${viewport.name}',
              );
              expect(find.text('Total Listado'), findsOneWidget);

              // Localizar cartão preguiçoso por gesto para confirmar que Claro não vazou
              await _scrollToRevealByGesture(
                tester,
                find.byType(MelhoriaBugCard),
                viewportSize: viewport.size,
              );
              expect(find.byType(MelhoriaBugCard), findsWidgets);
              expect(
                find.byKey(
                  const Key('melhoria_bug_card_claro_constrained_badges'),
                ),
                findsNothing,
              );

              // Qualquer erro capturado só pode ser o overflow legado de TFStatusBadge (9d5af11)
              final unexpectedErrors = capturedErrors
                  .where((e) => !_isLegacyCardBadgeOverflow(e))
                  .toList();
              expect(
                unexpectedErrors,
                isEmpty,
                reason:
                    'Erros inesperados em ${entry.key} ${viewport.name} fora do TFStatusBadge legado (9d5af11): '
                    '${unexpectedErrors.map((e) => e.exceptionAsString()).join(' | ')}',
              );
            } finally {
              FlutterError.onError = previousOnError;
            }
          },
        );
      }
    }
  });

  group(
    'MelhoriaBugCard — Contraste das etiquetas no Claro, quebra em 320x640/200% e preservação de Escuro/AXIA',
    () {
      testWidgets(
        'Claro: todos os estados de etiqueta (status, tipo, prioridade e prazo) atingem >= 4,5:1 a partir do texto e fundo renderizados',
        (tester) async {
          final lightColors = TFSemanticColors.light();
          final items = <_FixtureMelhoriaBug>[
            _FixtureMelhoriaBug(
              id: 'c-backlog',
              titulo: 'Fictício backlog crítico vencido',
              descricao: 'Cobertura de BACKLOG, BUG, Crítica e prazo vencido',
              tipo: kTipoBug,
              status: 'BACKLOG',
              prioridade: 'CRITICA',
              prazo: DateTime(2026, 12, 10),
              createdBy: 'ficticio.1',
              isAberta: true,
              isPrazoVencido: true,
              diasRestantesPrazo: -3,
            ),
            _FixtureMelhoriaBug(
              id: 'c-analise',
              titulo: 'Fictício análise alta sem prazo',
              descricao: 'Cobertura de ANALISE, MELHORIA, Alta e sem prazo',
              tipo: kTipoMelhoria,
              status: 'ANALISE',
              prioridade: 'ALTA',
              prazo: null,
              createdBy: 'ficticio.2',
              isAberta: true,
            ),
            _FixtureMelhoriaBug(
              id: 'c-dev',
              titulo: 'Fictício desenvolvimento média próximo',
              descricao: 'Cobertura de DESENVOLVIMENTO, Média e prazo próximo',
              tipo: kTipoMelhoria,
              status: 'DESENVOLVIMENTO',
              prioridade: 'MEDIA',
              prazo: DateTime(2026, 12, 15),
              createdBy: 'ficticio.3',
              isAberta: true,
              isPrazoProximo: true,
              diasRestantesPrazo: 2,
            ),
            _FixtureMelhoriaBug(
              id: 'c-validacao',
              titulo: 'Fictício validação baixa futuro',
              descricao: 'Cobertura de VALIDACAO, Baixa e prazo futuro',
              tipo: kTipoBug,
              status: 'VALIDACAO',
              prioridade: 'BAIXA',
              prazo: DateTime(2026, 12, 28),
              createdBy: 'ficticio.4',
              isAberta: true,
              diasRestantesPrazo: 15,
            ),
            _FixtureMelhoriaBug(
              id: 'c-concluido',
              titulo: 'Fictício concluído melhoria',
              descricao: 'Cobertura de CONCLUIDO (verde)',
              tipo: kTipoMelhoria,
              status: 'CONCLUIDO',
              prioridade: 'BAIXA',
              prazo: null,
              createdBy: 'ficticio.5',
              isAberta: false,
            ),
            _FixtureMelhoriaBug(
              id: 'c-reaberto',
              titulo: 'Fictício reaberto bug',
              descricao: 'Cobertura de REABERTO (perigo)',
              tipo: kTipoBug,
              status: 'REABERTO',
              prioridade: 'CRITICA',
              prazo: null,
              createdBy: 'ficticio.6',
              isAberta: true,
            ),
            _FixtureMelhoriaBug(
              id: 'c-rejeitado',
              titulo: 'Fictício rejeitado bug',
              descricao: 'Cobertura de REJEITADO (perigo)',
              tipo: kTipoBug,
              status: 'REJEITADO',
              prioridade: 'MEDIA',
              prazo: null,
              createdBy: 'ficticio.7',
              isAberta: false,
            ),
            _FixtureMelhoriaBug(
              id: 'c-duplicado',
              titulo: 'Fictício duplicado melhoria',
              descricao: 'Cobertura de DUPLICADO (neutro)',
              tipo: kTipoMelhoria,
              status: 'DUPLICADO',
              prioridade: 'ALTA',
              prazo: null,
              createdBy: 'ficticio.8',
              isAberta: false,
            ),
          ];

          // Garante cobertura exaustiva de todos os status oficiais do modelo
          expect(
            items.map((item) => item.status).toSet(),
            kMelhoriasBugsStatusCodes.toSet(),
          );

          await _pumpCards(
            tester,
            viewport: _kViewports.last, // 1440x900/100%
            theme: TaskFlowTheme.light(),
            cards: [
              for (final item in items)
                MelhoriaBugCard(
                  key: ValueKey<String>('claro_contrast_${item._id}'),
                  item: item,
                ),
            ],
          );

          expect(tester.takeException(), isNull);

          final expectedByCard = <String,
              List<({String label, Color fg, Color bg, IconData? icon})>>{
            'c-backlog': [
              (
                label: 'BUG',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.bug_report_outlined,
              ),
              (
                label: 'Crítica',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: null,
              ),
              (
                label: 'Vencido há 3d',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.error_outline_rounded,
              ),
              (
                label: 'Aguardando análise',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: null,
              ),
            ],
            'c-analise': [
              (
                label: 'MELHORIA',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.lightbulb_outline,
              ),
              (
                label: 'Alta',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: null,
              ),
              (
                label: 'Sem prazo',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: Icons.calendar_today_outlined,
              ),
              (
                label: 'Em análise',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: null,
              ),
            ],
            'c-dev': [
              (
                label: 'MELHORIA',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.lightbulb_outline,
              ),
              (
                label: 'Média',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: null,
              ),
              (
                label: 'Vence em 2d',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: Icons.access_time_rounded,
              ),
              (
                label: 'Em desenvolvimento',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: null,
              ),
            ],
            'c-validacao': [
              (
                label: 'BUG',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.bug_report_outlined,
              ),
              (
                label: 'Baixa',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: null,
              ),
              (
                label: '28/12/2026',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.event_outlined,
              ),
              (
                label: 'Em validação',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: null,
              ),
            ],
            'c-concluido': [
              (
                label: 'MELHORIA',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.lightbulb_outline,
              ),
              (
                label: 'Baixa',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: null,
              ),
              (
                label: 'Concluído',
                fg: TFPrimitiveColors.green700,
                bg: lightColors.successBackground,
                icon: null,
              ),
            ],
            'c-reaberto': [
              (
                label: 'BUG',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.bug_report_outlined,
              ),
              (
                label: 'Crítica',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: null,
              ),
              (
                label: 'Sem prazo',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: Icons.calendar_today_outlined,
              ),
              (
                label: 'Reaberto',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: null,
              ),
            ],
            'c-rejeitado': [
              (
                label: 'BUG',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.bug_report_outlined,
              ),
              (
                label: 'Média',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: null,
              ),
              (
                label: 'Não será feito',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: null,
              ),
            ],
            'c-duplicado': [
              (
                label: 'MELHORIA',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.lightbulb_outline,
              ),
              (
                label: 'Alta',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: null,
              ),
              (
                label: 'Duplicado',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: null,
              ),
            ],
          };

          for (final entry in expectedByCard.entries) {
            final cardFinder = find.byKey(
              ValueKey<String>('claro_contrast_${entry.key}'),
            );
            expect(cardFinder, findsOneWidget);

            for (final badge in entry.value) {
              _expectRenderedBadge(
                tester,
                cardFinder: cardFinder,
                label: badge.label,
                expectedForeground: badge.fg,
                expectedBackground: badge.bg,
                expectedIcon: badge.icon,
                minContrastRatio: 4.5,
              );
            }
          }
        },
      );

      testWidgets(
        'Claro em 320x640/200%: MelhoriaBugCard quebra etiquetas em múltiplas linhas sem overflow, mantém contraste >= 4,5:1 e ação onTap',
        (tester) async {
          final viewport = _kViewports.first; // 320x640/200%
          final lightColors = TFSemanticColors.light();
          var tappedCard1 = false;

          final card1Item = _FixtureMelhoriaBug(
            id: 'narrow-1',
            titulo: 'Quebra de etiquetas em tela estreita',
            descricao: 'Validação com dados fictícios em 320x640 e texto 200%',
            tipo: kTipoMelhoria,
            status: 'DESENVOLVIMENTO',
            prioridade: 'CRITICA',
            prazo: DateTime(2026, 12, 10),
            createdBy: 'qa.ficticio',
            isAberta: true,
            isPrazoVencido: true,
            diasRestantesPrazo: -3,
          );
          final card2Item = _FixtureMelhoriaBug(
            id: 'narrow-2',
            titulo: 'Etiqueta concluída em tela estreita',
            descricao: 'Confirma contraste de Concluído e BUG no Wrap restrito',
            tipo: kTipoBug,
            status: 'CONCLUIDO',
            prioridade: 'BAIXA',
            prazo: DateTime(2026, 12, 28),
            createdBy: 'dev.ficticio',
            isAberta: false,
            diasRestantesPrazo: 15,
          );

          await _pumpCards(
            tester,
            viewport: viewport,
            theme: TaskFlowTheme.light(),
            cards: [
              MelhoriaBugCard(
                key: const Key('claro_320_card_dev'),
                item: card1Item,
                onTap: () => tappedCard1 = true,
              ),
              MelhoriaBugCard(
                key: const Key('claro_320_card_concluido'),
                item: card2Item,
              ),
            ],
          );

          expect(tester.takeException(), isNull);

          final narrowSpecs = <Key,
              List<({String label, Color fg, Color bg, IconData? icon})>>{
            const Key('claro_320_card_dev'): [
              (
                label: 'MELHORIA',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.lightbulb_outline,
              ),
              (
                label: 'Crítica',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: null,
              ),
              (
                label: 'Vencido há 3d',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.error_outline_rounded,
              ),
              (
                label: 'Em desenvolvimento',
                fg: TFPrimitiveColors.amber700,
                bg: lightColors.warningBackground,
                icon: null,
              ),
            ],
            const Key('claro_320_card_concluido'): [
              (
                label: 'BUG',
                fg: TFPrimitiveColors.red700,
                bg: lightColors.dangerBackground,
                icon: Icons.bug_report_outlined,
              ),
              (
                label: 'Baixa',
                fg: TFPrimitiveColors.navy800,
                bg: TFPrimitiveColors.navy50,
                icon: null,
              ),
              (
                label: '28/12/2026',
                fg: TFPrimitiveColors.blue700,
                bg: lightColors.infoBackground,
                icon: Icons.event_outlined,
              ),
              (
                label: 'Concluído',
                fg: TFPrimitiveColors.green700,
                bg: lightColors.successBackground,
                icon: null,
              ),
            ],
          };

          for (final entry in narrowSpecs.entries) {
            final cardFinder = find.byKey(entry.key);
            expect(cardFinder, findsOneWidget);
            expect(
              find.descendant(
                of: cardFinder,
                matching: find.byKey(
                  const Key('melhoria_bug_card_claro_constrained_badges'),
                ),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: cardFinder,
                matching: find.byType(FittedBox),
              ),
              findsNothing,
            );

            final distinctRowTops = <int>{};
            for (final badge in entry.value) {
              final boxFinder = _expectRenderedBadge(
                tester,
                cardFinder: cardFinder,
                label: badge.label,
                expectedForeground: badge.fg,
                expectedBackground: badge.bg,
                expectedIcon: badge.icon,
                minContrastRatio: 4.5,
              );
              _expectHorizontallyWithinViewport(
                tester,
                boxFinder,
                viewport.size,
                description:
                    'Caixa da etiqueta "${badge.label}" em 320x640/200%',
              );
              distinctRowTops.add(tester.getRect(boxFinder).top.round());
            }

            expect(
              distinctRowTops.length,
              greaterThanOrEqualTo(2),
              reason:
                  'Etiquetas em 320x640/200% devem quebrar em múltiplas linhas no Wrap',
            );
          }

          await _expectHitTestableAndTap(
            tester,
            find.text('Quebra de etiquetas em tela estreita'),
            description: 'Ação onTap do MelhoriaBugCard em 320x640/200%',
          );
          expect(tester.takeException(), isNull);
          expect(tappedCard1, isTrue);
        },
      );

      // Limitações preexistentes fora do recorte Claro (intencionalmente não alteradas aqui):
      // - Escuro (TFStatusBadge): danger (#EF4444 sobre #450A0A ≈ 4,29:1) e overflow de
      //   TFStatusBadge em larguras/escalas mobile restritas.
      // - AXIA (TFStatusBadge): success (#16A34A sobre #DCFCE7 = 3,00:1), warning (#F9B50B
      //   sobre #FEF7DC ≈ 1,68:1), danger (#DC2626 sobre #FEE2E2 = 3,95:1) e overflow de
      //   TFStatusBadge em larguras/escalas mobile restritas.
      testWidgets(
        'Escuro e AXIA: MelhoriaBugCard mantém cores originais de TFStatusBadge sem vazamento dos tokens do Claro',
        (tester) async {
          final nonLightThemes =
              <String, ({ThemeData theme, TFSemanticColors expectedColors})>{
            'Escuro': (
              theme: TaskFlowTheme.dark(),
              expectedColors: TFSemanticColors.dark(),
            ),
            'AXIA': (
              theme: TaskFlowTheme.axia(),
              expectedColors: TFSemanticColors.axia(),
            ),
          };

          for (final entry in nonLightThemes.entries) {
            final expected = entry.value.expectedColors;

            await _pumpCards(
              tester,
              viewport: _kViewports.last, // 1440x900/100%
              theme: entry.value.theme,
              cards: [
                MelhoriaBugCard(
                  key: const Key('non_light_card_1'),
                  item: _FixtureMelhoriaBug(
                    id: 'nl-1',
                    titulo: 'Cartão ${entry.key} concluído',
                    tipo: kTipoBug,
                    status: 'CONCLUIDO',
                    prioridade: 'ALTA',
                    prazo: null,
                    createdBy: 'ficticio.tema',
                    isAberta: false,
                  ),
                ),
                MelhoriaBugCard(
                  key: const Key('non_light_card_2'),
                  item: _FixtureMelhoriaBug(
                    id: 'nl-2',
                    titulo: 'Cartão ${entry.key} validação',
                    tipo: kTipoMelhoria,
                    status: 'VALIDACAO',
                    prioridade: 'BAIXA',
                    prazo: null,
                    createdBy: 'ficticio.tema',
                    isAberta: true,
                  ),
                ),
              ],
            );

            expect(tester.takeException(), isNull);
            expect(
              find.byKey(
                const Key('melhoria_bug_card_claro_constrained_badges'),
              ),
              findsNothing,
            );
            expect(find.byType(TFStatusBadge), findsNWidgets(7));

            final card1Finder = find.byKey(const Key('non_light_card_1'));
            _expectRenderedBadge(
              tester,
              cardFinder: card1Finder,
              label: 'BUG',
              expectedForeground: expected.danger,
              expectedBackground: expected.dangerBackground,
              expectedIcon: Icons.bug_report_outlined,
            );
            _expectRenderedBadge(
              tester,
              cardFinder: card1Finder,
              label: 'Alta',
              expectedForeground: expected.warning,
              expectedBackground: expected.warningBackground,
            );
            _expectRenderedBadge(
              tester,
              cardFinder: card1Finder,
              label: 'Concluído',
              expectedForeground: expected.success,
              expectedBackground: expected.successBackground,
            );

            final card2Finder = find.byKey(const Key('non_light_card_2'));
            _expectRenderedBadge(
              tester,
              cardFinder: card2Finder,
              label: 'MELHORIA',
              expectedForeground: expected.info,
              expectedBackground: expected.infoBackground,
              expectedIcon: Icons.lightbulb_outline,
            );
            _expectRenderedBadge(
              tester,
              cardFinder: card2Finder,
              label: 'Baixa',
              expectedForeground: expected.textSecondary,
              expectedBackground: expected.surfaceSecondary,
            );
            _expectRenderedBadge(
              tester,
              cardFinder: card2Finder,
              label: 'Sem prazo',
              expectedForeground: expected.textSecondary,
              expectedBackground: expected.surfaceSecondary,
              expectedIcon: Icons.calendar_today_outlined,
            );
            _expectRenderedBadge(
              tester,
              cardFinder: card2Finder,
              label: 'Em validação',
              expectedForeground: expected.warning,
              expectedBackground: expected.warningBackground,
            );
          }
        },
      );
    },
  );
}
