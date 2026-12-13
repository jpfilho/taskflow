import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/services/nota_sap_tag_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_tag_selector_dialog.dart';

class _FakeNotaSapTagService implements NotaSapTagService {
  _FakeNotaSapTagService(this._catalogo);

  final List<NotaSapTag> _catalogo;
  int listarCatalogoCalls = 0;
  int salvarTagCalls = 0;

  @override
  Future<List<NotaSapTag>> listarCatalogoDisponivel({
    required Usuario usuario,
  }) async {
    listarCatalogoCalls++;
    return _catalogo
        .where(
          (tag) => tag.isDisponivelParaAtribuicao(
            isRoot: usuario.isRoot,
            regionalIds: usuario.regionalIds,
            divisaoIds: usuario.divisaoIds,
            segmentoIds: usuario.segmentoIds,
          ),
        )
        .toList();
  }

  @override
  Future<NotaSapTag> salvarTagCatalogo({
    required NotaSapTag tag,
    required Usuario usuario,
  }) async {
    salvarTagCalls++;
    return tag.copyWith(id: 'tag-criada-$salvarTagCalls');
  }

  @override
  Future<Map<String, List<NotaSapTag>>> buscarTagsEmLote(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async =>
      {};

  @override
  Future<int> contarNotasComTag(String tagId) async => 0;

  @override
  Future<void> desativarTagCatalogo({
    required String tagId,
    required Usuario usuario,
  }) async {}

  @override
  Future<void> desvincularTag({
    required String notaSapId,
    required String tagId,
  }) async {}

  @override
  void limparCache() {}

  @override
  void limparCacheNota(String notaSapId) {}

  @override
  void limparCacheParaTestes() {}

  @override
  void limparCacheTotal() {}

  @override
  Future<List<NotaSapTag>> listarCatalogoCompletoAdmin({
    required Usuario usuario,
  }) async =>
      List<NotaSapTag>.from(_catalogo);

  @override
  Future<List<NotaSapTag>> listarTagsDaNota(String notaSapId) async => [];

  @override
  Future<List<NotaSapTag>> listarTagsDisponiveisParaFiltro({
    Usuario? usuario,
  }) async =>
      List<NotaSapTag>.from(_catalogo);

  @override
  Future<List<NotaSapTag>> listarTodasTagsAtivas() async =>
      List<NotaSapTag>.from(_catalogo);

  @override
  Future<void> reativarTagCatalogo({
    required String tagId,
    required Usuario usuario,
  }) async {}

  @override
  Future<void> vincularTag({
    required String notaSapId,
    required String tagId,
    required Usuario usuario,
    String origem = 'MANUAL',
  }) async {}
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  const categoriaLonga =
      'MANUTENÇÃO PREVENTIVA DE SUBESTAÇÕES E LINHAS DE TRANSMISSÃO';

  final usuarioFake = Usuario(
    id: 'user-fake-1',
    email: 'operador@taskflow.local',
    nome: 'Operador Teste',
    isRoot: false,
    regionalIds: const ['reg-1'],
    regionais: const ['Regional Sudeste'],
    divisaoIds: const ['div-1'],
    divisoes: const ['Divisão Manutenção'],
    segmentoIds: const ['seg-1'],
    segmentos: const ['Transmissão'],
  );

  final tagLonga = NotaSapTag(
    id: 'tag-1',
    nome: 'Avaria Crítica em Transformador de Potência',
    descricao: 'Inspeção detalhada de equipamentos críticos de alta tensão',
    categoria: categoriaLonga,
    cor: '#EF4444',
    escopoTipo: NotaSapTagEscopo.segmento,
    segmentoId: 'seg-1',
  );

  final tagSeguranca = NotaSapTag(
    id: 'tag-2',
    nome: 'Risco Elétrico Imediato em Subestação',
    descricao: 'Sinalização prioritária para intervenção segura',
    categoria: 'SEGURANÇA',
    cor: '#F59E0B',
    escopoTipo: NotaSapTagEscopo.global,
  );

  final tagEletrica = NotaSapTag(
    id: 'tag-3',
    nome: 'Isolador Danificado',
    descricao: 'Substituição programada em linha energizada',
    categoria: 'ELÉTRICA',
    cor: '#1E88E5',
    escopoTipo: NotaSapTagEscopo.divisao,
    divisaoId: 'div-1',
  );

  final tagJaVinculada = NotaSapTag(
    id: 'tag-ja-vinculada',
    nome: 'Já Atribuída à Nota',
    categoria: 'GERAL',
    cor: '#10B981',
    escopoTipo: NotaSapTagEscopo.global,
  );

  List<NotaSapTag> criarCatalogoPadrao() => [
        tagLonga,
        tagSeguranca,
        tagEletrica,
        tagJaVinculada,
      ];

  Future<({NotaSapTag? Function() getResultado, bool Function() isFechou})>
      montarEAbrirSeletor(
    WidgetTester tester, {
    required Size surfaceSize,
    required AppTheme theme,
    required NotaSapTagService tagService,
    required Usuario usuario,
    List<NotaSapTag> tagsAtuaisDaNota = const [],
    double textScale = 1.0,
    double keyboardInset = 0.0,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(theme);

    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    NotaSapTag? resultado;
    bool fechou = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeService.getThemeData(theme),
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: EdgeInsets.only(bottom: keyboardInset),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                resultado = await NotaSapTagSelectorDialog.show(
                  context,
                  notaSapId: 'nota-sap-001',
                  tagsAtuaisDaNota: tagsAtuaisDaNota,
                  tagService: tagService,
                  usuario: usuario,
                );
                fechou = true;
              },
              child: const Text('Abrir Seletor'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir Seletor'));
    await tester.pumpAndSettle();

    return (
      getResultado: () => resultado,
      isFechou: () => fechou,
    );
  }

  group('UI-SAP-006.08 — Seletor de Tags no Claro estreito', () {
    testWidgets(
      '360px + texto 1,6x: cabeçalho sem compressão, tags/categorias longas por extenso e botão de seleção preservado',
      (tester) async {
        final fakeService = _FakeNotaSapTagService(criarCatalogoPadrao());

        await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(360, 800),
          theme: AppTheme.light,
          tagService: fakeService,
          usuario: usuarioFake,
          tagsAtuaisDaNota: [tagJaVinculada],
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(fakeService.listarCatalogoCalls, 1);

        // Título por extenso (sem ellipsis) e sem compressão entre Nova Tag e Fechar
        final tituloFinder = find.text('Adicionar Tag à Nota');
        final novaTagFinder = find.widgetWithText(ElevatedButton, 'Nova Tag');
        final fecharFinder = find.byTooltip('Fechar');

        expect(tituloFinder, findsOneWidget);
        expect(novaTagFinder, findsOneWidget);
        expect(fecharFinder, findsOneWidget);

        final tituloWidget = tester.widget<Text>(tituloFinder);
        expect(tituloWidget.overflow, isNull);

        final tituloRect = tester.getRect(tituloFinder);
        final novaTagRect = tester.getRect(novaTagFinder);
        final fecharRect = tester.getRect(fecharFinder);

        expect(tituloRect.left, greaterThanOrEqualTo(0));
        expect(tituloRect.right, lessThanOrEqualTo(fecharRect.left + 0.5));
        expect(fecharRect.right, lessThanOrEqualTo(360));
        expect(novaTagRect.top, greaterThanOrEqualTo(tituloRect.bottom - 0.5));
        expect(novaTagRect.right, lessThanOrEqualTo(360));

        // Contraste do botão Nova Tag (>= 4,5:1 com branco) no Claro estreito
        final novaTagButton = tester.widget<ElevatedButton>(novaTagFinder);
        final novaTagBg =
            novaTagButton.style?.backgroundColor?.resolve(<WidgetState>{});
        final novaTagFg =
            novaTagButton.style?.foregroundColor?.resolve(<WidgetState>{});
        expect(novaTagBg, equals(const Color(0xFF1D4ED8)));
        expect(novaTagFg, equals(Colors.white));
        expect(_contrastRatio(novaTagBg!, novaTagFg!), greaterThanOrEqualTo(4.5));

        // Busca alcançável com hintText reduzido e semântica acessível completa
        final buscaFinder = find.byType(TextField);
        expect(buscaFinder, findsOneWidget);
        final buscaField = tester.widget<TextField>(buscaFinder);
        expect(buscaField.decoration?.hintText, equals('Buscar tag'));
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pump();
          expect(
            find.bySemanticsLabel(RegExp('Buscar tag por nome ou categoria')),
            findsOneWidget,
          );
        } finally {
          semanticsHandle.dispose();
        }
        final buscaRect = tester.getRect(buscaFinder);
        expect(buscaRect.right, lessThanOrEqualTo(360));

        // Ordem de filtros preservada ('Todas' + categorias ordenadas)
        final chips = tester.widgetList<FilterChip>(find.byType(FilterChip));
        final labels = chips.map((c) => (c.label as Text).data).toList();
        expect(
          labels,
          equals(['Todas', 'ELÉTRICA', categoriaLonga, 'SEGURANÇA']),
        );

        // Tag já vinculada excluída
        expect(find.text(tagJaVinculada.nome), findsNothing);

        // Item com nome longo e categoria longa por extenso, quebrando sem sobrepor o botão '+'
        final listaFinder = find.byType(ListView);
        final nomeTagFinder = find.descendant(
          of: listaFinder,
          matching: find.text(tagLonga.nome),
        );
        final escopoFinder = find.descendant(
          of: listaFinder,
          matching: find.text('Segmento'),
        );
        final categoriaBadgeFinder = find.descendant(
          of: listaFinder,
          matching: find.text(categoriaLonga),
        );

        expect(nomeTagFinder, findsOneWidget);
        expect(escopoFinder, findsOneWidget);
        expect(categoriaBadgeFinder, findsOneWidget);

        final nomeTagWidget = tester.widget<Text>(nomeTagFinder);
        expect(nomeTagWidget.overflow, isNull);
        expect(nomeTagWidget.softWrap, isTrue);

        final itemInkWell = find
            .ancestor(of: nomeTagFinder, matching: find.byType(InkWell))
            .first;
        final selectBtnFinder = find.descendant(
          of: itemInkWell,
          matching: find.byTooltip('Vincular esta tag à nota'),
        );
        expect(selectBtnFinder, findsOneWidget);

        final nomeRect = tester.getRect(nomeTagFinder);
        final escopoRect = tester.getRect(escopoFinder);
        final categoriaRect = tester.getRect(categoriaBadgeFinder);
        final selectBtnRect = tester.getRect(selectBtnFinder);

        expect(nomeRect.right, lessThanOrEqualTo(selectBtnRect.left + 0.5));
        expect(escopoRect.top, greaterThanOrEqualTo(nomeRect.bottom - 0.5));
        expect(categoriaRect.top, greaterThanOrEqualTo(nomeRect.bottom - 0.5));
        expect(
          categoriaRect.right,
          lessThanOrEqualTo(selectBtnRect.left + 0.5),
        );
        expect(categoriaRect.height, greaterThan(escopoRect.height));
        expect(selectBtnRect.right, lessThanOrEqualTo(360));
      },
    );

    testWidgets(
      '390px + texto 1,6x: filtrar por categoria e busca, escolher e retornar tag',
      (tester) async {
        final fakeService = _FakeNotaSapTagService(criarCatalogoPadrao());

        final modal = await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(390, 844),
          theme: AppTheme.light,
          tagService: fakeService,
          usuario: usuarioFake,
          tagsAtuaisDaNota: [tagJaVinculada],
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);

        // Filtrar pela categoria SEGURANÇA (rolando barra horizontal de chips)
        final segurancaChip = find.widgetWithText(FilterChip, 'SEGURANÇA');
        await tester.ensureVisible(segurancaChip);
        await tester.pumpAndSettle();
        await tester.tap(segurancaChip);
        await tester.pumpAndSettle();

        expect(find.text(tagSeguranca.nome), findsOneWidget);
        expect(find.text(tagEletrica.nome), findsNothing);
        expect(find.text(tagLonga.nome), findsNothing);

        // Voltar para 'Todas'
        final todasChip = find.widgetWithText(FilterChip, 'Todas');
        await tester.ensureVisible(todasChip);
        await tester.pumpAndSettle();
        await tester.tap(todasChip);
        await tester.pumpAndSettle();

        // Filtrar via busca textual
        await tester.enterText(find.byType(TextField), 'Isolador');
        await tester.pumpAndSettle();

        expect(find.text(tagEletrica.nome), findsOneWidget);
        expect(find.text(tagSeguranca.nome), findsNothing);

        // Selecionar pelo botão '+' preservado e validar retorno do modal
        final selecionarBtn = find.byTooltip('Vincular esta tag à nota');
        expect(selecionarBtn, findsOneWidget);
        await tester.tap(selecionarBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(modal.isFechou(), isTrue);
        expect(modal.getResultado()?.id, equals(tagEletrica.id));
        expect(modal.getResultado()?.nome, equals(tagEletrica.nome));
        expect(find.byType(NotaSapTagSelectorDialog), findsNothing);
      },
    );

    testWidgets(
      '360px + texto 1,6x: abrir Nova Tag, voltar para lista e fechar sem salvar',
      (tester) async {
        final fakeService = _FakeNotaSapTagService(criarCatalogoPadrao());

        final modal = await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(360, 800),
          theme: AppTheme.light,
          tagService: fakeService,
          usuario: usuarioFake,
          textScale: 1.6,
        );

        // Abrir modo de criação
        await tester.tap(find.widgetWithText(ElevatedButton, 'Nova Tag'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Criar Nova Tag'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Criar Nova Tag')).overflow,
          isNull,
        );
        expect(find.text('Nome da Tag *'), findsOneWidget);
        expect(find.text('Segmento: Transmissão'), findsOneWidget);
        expect(find.text('Global (Toda a Organização)'), findsNothing);

        // Voltar para lista sem salvar
        await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
        await tester.pumpAndSettle();

        expect(find.text('Adicionar Tag à Nota'), findsOneWidget);
        expect(fakeService.salvarTagCalls, 0);
        expect(modal.isFechou(), isFalse);

        // Abrir novamente e fechar pelo botão Fechar sem salvar
        await tester.tap(find.widgetWithText(ElevatedButton, 'Nova Tag'));
        await tester.pumpAndSettle();
        expect(find.text('Criar Nova Tag'), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(modal.isFechou(), isTrue);
        expect(modal.getResultado(), isNull);
        expect(fakeService.salvarTagCalls, 0);
      },
    );

    testWidgets(
      '360x640 + teclado aberto + texto 1,6x: busca, estado vazio e seleção sem overflow',
      (tester) async {
        final fakeService = _FakeNotaSapTagService(criarCatalogoPadrao());

        final modal = await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(360, 640),
          theme: AppTheme.light,
          tagService: fakeService,
          usuario: usuarioFake,
          tagsAtuaisDaNota: [tagJaVinculada],
          textScale: 1.6,
          keyboardInset: 280.0,
        );

        expect(tester.takeException(), isNull);

        // Campo de busca alcançável com teclado aberto
        final buscaFinder = find.byType(TextField);
        await tester.ensureVisible(buscaFinder);
        await tester.pumpAndSettle();

        // Estado vazio com teclado aberto e texto 1,6x não deve dar overflow
        await tester.enterText(buscaFinder, 'TagInexistenteXYZ');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Nenhuma tag encontrada'), findsOneWidget);

        // Filtrar tag válida e selecioná-la com teclado aberto
        await tester.enterText(buscaFinder, 'Risco');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final selecionarBtn = find.byTooltip('Vincular esta tag à nota');
        expect(selecionarBtn, findsOneWidget);
        await tester.ensureVisible(selecionarBtn);
        await tester.pumpAndSettle();
        await tester.tap(selecionarBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(modal.isFechou(), isTrue);
        expect(modal.getResultado()?.id, equals(tagSeguranca.id));
      },
    );

    testWidgets(
      'Preserva layout original no desktop, no tema AXIA e no tema Escuro',
      (tester) async {
        final tagCurta = NotaSapTag(
          id: 'tag-curta',
          nome: 'Urgente',
          categoria: 'GERAL',
          cor: '#EF4444',
          escopoTipo: NotaSapTagEscopo.global,
        );

        // 1. Desktop no tema Claro (>= TFBreakpoints.xs) mantém cabeçalho,
        // apresentação horizontal com dados normais e sem overflow em categoria longa
        await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(1024, 800),
          theme: AppTheme.light,
          tagService: _FakeNotaSapTagService(criarCatalogoPadrao()),
          usuario: usuarioFake,
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable,
          isFalse,
        );
        expect(find.byType(ListTile), findsWidgets);
        final tituloDesktop = tester.getRect(find.text('Adicionar Tag à Nota'));
        final novaTagDesktopFinder =
            find.widgetWithText(ElevatedButton, 'Nova Tag');
        final novaTagDesktop = tester.getRect(novaTagDesktopFinder);
        expect(novaTagDesktop.left, greaterThanOrEqualTo(tituloDesktop.right));
        expect(
          tester
              .widget<ElevatedButton>(novaTagDesktopFinder)
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          equals(Colors.blueAccent),
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
          equals('Buscar tag por nome, categoria...'),
        );

        final listaDesktop = find.byType(ListView);
        expect(
          find.descendant(
            of: listaDesktop,
            matching: find.text(tagLonga.nome),
          ),
          findsOneWidget,
        );
        expect(find.byTooltip(categoriaLonga), findsOneWidget);

        final nomeEletricaDesktop = find.descendant(
          of: listaDesktop,
          matching: find.text(tagEletrica.nome),
        );
        final catEletricaDesktop = find.descendant(
          of: listaDesktop,
          matching: find.text('ELÉTRICA'),
        );
        expect(nomeEletricaDesktop, findsOneWidget);
        expect(catEletricaDesktop, findsOneWidget);
        expect(
          tester.getRect(catEletricaDesktop).left,
          greaterThanOrEqualTo(tester.getRect(nomeEletricaDesktop).right),
        );

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        // 2. AXIA estreito (também Brightness.light) mantém layout original
        await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(360, 800),
          theme: AppTheme.axia,
          tagService: _FakeNotaSapTagService([tagCurta]),
          usuario: usuarioFake,
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable,
          isFalse,
        );
        expect(find.byType(ListTile), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        // 3. Escuro estreito mantém layout original
        await montarEAbrirSeletor(
          tester,
          surfaceSize: const Size(360, 800),
          theme: AppTheme.dark,
          tagService: _FakeNotaSapTagService([tagCurta]),
          usuario: usuarioFake,
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable,
          isFalse,
        );
        expect(find.byType(ListTile), findsOneWidget);
      },
    );
  });
}
