import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/hora_sap.dart';
import 'package:task2026/services/hora_sap_service.dart';
import 'package:task2026/widgets/horas_sap_view.dart';

import '../helpers/real_font_loader.dart';

const _ordemPrimeira = '4000000101';
const _ordemRecente = '4000000202';
const _ordemAntiga = '4000000303';
const _ordemPagina2Atrasada = '4000000404';
const _centroFicticio = 'Centro Fictício Norte';
const _textoConfirmacaoFicticio =
    'Unidade Regional Fictícia • Teste de proteção e sinalização do equipamento';

HoraSAP _criarHora(String numero) {
  return HoraSAP(
    id: 'hora-$numero',
    ordem: numero,
    tipoOrdem: 'ZPM2',
    operacao: '0010',
    nomeEmpregado: 'Pessoa fictícia de teste',
    numeroPessoa: '000123456',
    centroTrabalhoReal: _centroFicticio,
    textoConfirmacao: _textoConfirmacaoFicticio,
    trabalhoReal: 7.5,
    trabalhoPlanejado: 8.0,
    trabalhoRestante: 0.5,
    tipoAtividadeReal: 'HHN',
    statusSistema: 'CONF',
    confirmacao: 'CONF-$numero',
    dataLancamento: DateTime(2026, 12, 11),
    inicioReal: DateTime(2026, 12, 11),
    dataFimReal: DateTime(2026, 12, 11),
    horaInicioReal: '07:30:00',
  );
}

class _ConsultaRegistrada {
  final String? searchQuery;
  final int? limit;
  final int? offset;
  final DateTime? dataInicio;
  final DateTime? dataFim;

  const _ConsultaRegistrada({
    required this.searchQuery,
    required this.limit,
    required this.offset,
    required this.dataInicio,
    required this.dataFim,
  });
}

class _ContagemRegistrada {
  final String? searchQuery;
  final DateTime? dataInicio;
  final DateTime? dataFim;

  const _ContagemRegistrada({
    required this.searchQuery,
    required this.dataInicio,
    required this.dataFim,
  });
}

class _FakeHoraSAPService implements HoraSAPService {
  final List<_ConsultaRegistrada> consultas = [];
  final List<_ContagemRegistrada> contagens = [];
  final Map<String, Completer<List<HoraSAP>>> _listasPendentesPorBusca = {};
  final Map<String, Completer<int>> _contagensPendentesPorBusca = {};
  final Map<int, Completer<List<HoraSAP>>> _listasPendentesPorOffset = {};
  final Set<String> _buscasComErroImediato = {};

  final List<HoraSAP> _basePadrao = [
    _criarHora(_ordemPrimeira),
    ...List.generate(51, (i) => _criarHora('${5100000000 + i}')),
  ];

  Completer<List<HoraSAP>> adiarBusca(String termo) {
    final completer = Completer<List<HoraSAP>>();
    _listasPendentesPorBusca[termo] = completer;
    return completer;
  }

  Completer<int> adiarContagem(String termo) {
    final completer = Completer<int>();
    _contagensPendentesPorBusca[termo] = completer;
    return completer;
  }

  Completer<List<HoraSAP>> adiarPaginaOffset(int offset) {
    final completer = Completer<List<HoraSAP>>();
    _listasPendentesPorOffset[offset] = completer;
    return completer;
  }

  void falharBuscaImediatamente(String termo) {
    _buscasComErroImediato.add(termo);
  }

  @override
  Future<List<HoraSAP>> getAllHoras({
    String? filtroTipoOrdem,
    List<String>? filtroOrdens,
    List<String>? filtroOperacoes,
    List<String>? filtroTipoAtividade,
    List<String>? filtroNumeroPessoa,
    List<String>? filtroNomeEmpregado,
    List<String>? filtroStatusSistema,
    List<String>? filtroCentroTrabalho,
    DateTime? dataLancamentoInicio,
    DateTime? dataLancamentoFim,
    int? limit,
    int? offset,
    String? searchQuery,
  }) async {
    consultas.add(
      _ConsultaRegistrada(
        searchQuery: searchQuery,
        limit: limit,
        offset: offset,
        dataInicio: dataLancamentoInicio,
        dataFim: dataLancamentoFim,
      ),
    );

    if (searchQuery != null && _buscasComErroImediato.contains(searchQuery)) {
      throw Exception('Falha simulada para $searchQuery');
    }

    if (searchQuery != null &&
        _listasPendentesPorBusca.containsKey(searchQuery)) {
      return _listasPendentesPorBusca.remove(searchQuery)!.future;
    }

    final off = offset ?? 0;
    if (searchQuery == null && _listasPendentesPorOffset.containsKey(off)) {
      return _listasPendentesPorOffset.remove(off)!.future;
    }

    if (searchQuery == 'consulta-recente' || searchQuery == _ordemRecente) {
      return [_criarHora(_ordemRecente)];
    }

    if (searchQuery == 'consulta-antiga') {
      return [_criarHora(_ordemAntiga)];
    }

    final lim = limit ?? _basePadrao.length;
    return _basePadrao.skip(off).take(lim).toList();
  }

  @override
  Future<int> contarHoras({
    String? filtroTipoOrdem,
    List<String>? filtroOrdens,
    List<String>? filtroOperacoes,
    List<String>? filtroTipoAtividade,
    List<String>? filtroNumeroPessoa,
    List<String>? filtroNomeEmpregado,
    List<String>? filtroStatusSistema,
    List<String>? filtroCentroTrabalho,
    DateTime? dataLancamentoInicio,
    DateTime? dataLancamentoFim,
    String? searchQuery,
  }) async {
    contagens.add(
      _ContagemRegistrada(
        searchQuery: searchQuery,
        dataInicio: dataLancamentoInicio,
        dataFim: dataLancamentoFim,
      ),
    );

    if (searchQuery != null &&
        _contagensPendentesPorBusca.containsKey(searchQuery)) {
      return _contagensPendentesPorBusca.remove(searchQuery)!.future;
    }

    return searchQuery == null ? _basePadrao.length : 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _garantirAmbienteOffline() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channelName in const [
    'com.llfbandit.app_links/messages',
    'com.llfbandit.app_links/events',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(channelName),
      (_) async => null,
    );
  }
  try {
    SupabaseConfig.client;
  } catch (_) {
    await SupabaseConfig.initialize();
  }
  await loadRealTestFonts();
}

Future<void> _montarHorasView(
  WidgetTester tester, {
  required HoraSAPService service,
  required ValueNotifier<String?> busca,
  required Size viewport,
  required double textScale,
  GlobalKey<HorasSAPViewState>? viewKey,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final tema = TaskFlowTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tema.copyWith(
        textTheme: tema.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: ValueListenableBuilder<String?>(
        valueListenable: busca,
        builder: (context, termo, _) => HorasSAPView(
          key: viewKey,
          service: service,
          modoVisualizacao: 'tabela',
          searchQuery: termo,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _observarSemOverflow(
  String contexto,
  Future<void> Function(void Function(String etapa) definirEtapa) executar,
) async {
  final avisos = <String>{};
  final anterior = FlutterError.onError;
  var etapa = 'inicio';

  FlutterError.onError = (details) {
    final primeiraLinha = details.exceptionAsString().split('\n').first;
    if (!primeiraLinha.contains('RenderFlex overflowed')) {
      anterior?.call(details);
      return;
    }
    avisos.add('$contexto [$etapa] | $primeiraLinha');
  };

  try {
    await executar((novaEtapa) => etapa = novaEtapa);
  } finally {
    FlutterError.onError = anterior;
  }

  expect(avisos, isEmpty, reason: avisos.join('\n'));
}

Finder _botaoPaginacaoPorTooltip(String tooltip) {
  return find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == tooltip,
  );
}

void _verificarControleAlcancavelNaViewport(
  WidgetTester tester,
  Finder finder,
  Size viewport,
) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(viewport.width));
  expect(rect.bottom, lessThanOrEqualTo(viewport.height));
}

void main() {
  setUpAll(_garantirAmbienteOffline);

  group('Horas SAP IW47 - concorrência de buscas, consistência e paginação', () {
    testWidgets(
      'mantém resultado de consulta-recente quando consulta-antiga responde depois sem contaminar contagem',
      (tester) async {
        final servico = _FakeHoraSAPService();
        final pendenteAntiga = servico.adiarBusca('consulta-antiga');
        final busca = ValueNotifier<String?>(null);
        addTearDown(busca.dispose);

        await _montarHorasView(
          tester,
          service: servico,
          busca: busca,
          viewport: const Size(390, 844),
          textScale: 1.6,
        );

        expect(find.text(_ordemPrimeira), findsOneWidget);

        busca.value = 'consulta-antiga';
        await tester.pump();
        expect(servico.consultas.last.searchQuery, equals('consulta-antiga'));
        expect(servico.consultas.last.dataInicio, isNull);
        expect(servico.consultas.last.dataFim, isNull);
        expect(servico.consultas.last.offset, equals(0));
        expect(servico.consultas.last.limit, equals(50));

        busca.value = 'consulta-recente';
        await tester.pumpAndSettle();

        expect(
          find.text('Busca: "consulta-recente" (todo o histórico)'),
          findsOneWidget,
        );
        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.text(_ordemAntiga), findsNothing);
        expect(find.text('1 apontamento'), findsOneWidget);
        expect(find.text('• 1 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);

        final totalContagensAntes = servico.contagens.length;

        pendenteAntiga.complete([_criarHora(_ordemAntiga)]);
        await tester.pumpAndSettle();

        expect(
          find.text('Busca: "consulta-recente" (todo o histórico)'),
          findsOneWidget,
        );
        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.text(_ordemAntiga), findsNothing);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(1),
        );
        expect(find.text('1 apontamento'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);
        expect(servico.contagens.length, equals(totalContagensAntes));
        expect(
          servico.contagens.map((c) => c.searchQuery).toList(),
          equals([null, 'consulta-recente']),
        );
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ignora erro de consulta-antiga após consulta-recente concluir e preserva erro quando falha é da consulta atual',
      (tester) async {
        final servico = _FakeHoraSAPService();
        final pendenteAntiga = servico.adiarBusca('consulta-antiga');
        final busca = ValueNotifier<String?>(null);
        addTearDown(busca.dispose);

        await _montarHorasView(
          tester,
          service: servico,
          busca: busca,
          viewport: const Size(390, 844),
          textScale: 1.6,
        );

        busca.value = 'consulta-antiga';
        await tester.pump();
        expect(servico.consultas.last.searchQuery, equals('consulta-antiga'));

        busca.value = 'consulta-recente';
        await tester.pumpAndSettle();
        expect(find.text(_ordemRecente), findsOneWidget);

        pendenteAntiga.completeError(
          Exception('Erro atrasado da consulta antiga'),
        );
        await tester.pumpAndSettle();

        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.text(_ordemAntiga), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);

        // Erro atrasado também não encerra o carregamento de uma busca mais recente ainda pendente
        final pendenteAntiga2 = servico.adiarBusca('consulta-antiga');
        final pendenteRecente = servico.adiarBusca('consulta-recente');

        busca.value = 'consulta-antiga';
        await tester.pump();
        busca.value = 'consulta-recente';
        await tester.pump();

        expect(find.byType(TFLoading), findsOneWidget);
        pendenteAntiga2.completeError(
          Exception('Erro atrasado durante carregamento atual'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        pendenteRecente.complete([_criarHora(_ordemRecente)]);
        await tester.pumpAndSettle();
        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        // Quando a própria consulta atual falha, o erro continua sendo exibido
        servico.falharBuscaImediatamente('consulta-falha-atual');
        busca.value = 'consulta-falha-atual';
        await tester.pumpAndSettle();

        expect(find.byType(TFLoading), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva consistência entre lista, contagem, janela de datas e página mesmo com contagem atrasada ou paginação seguida de refresh',
      (tester) async {
        final servico = _FakeHoraSAPService();
        final viewKey = GlobalKey<HorasSAPViewState>();
        final busca = ValueNotifier<String?>(null);
        addTearDown(busca.dispose);

        await _montarHorasView(
          tester,
          service: servico,
          busca: busca,
          viewport: const Size(390, 844),
          textScale: 1.6,
          viewKey: viewKey,
        );

        // Carga inicial captura a mesma janela de 3 meses para getAllHoras e contarHoras
        final consultaInicial = servico.consultas.first;
        final contagemInicial = servico.contagens.first;
        expect(consultaInicial.searchQuery, isNull);
        expect(contagemInicial.searchQuery, isNull);
        expect(consultaInicial.dataInicio, isNotNull);
        expect(consultaInicial.dataFim, isNotNull);
        expect(contagemInicial.dataInicio, equals(consultaInicial.dataInicio));
        expect(contagemInicial.dataFim, equals(consultaInicial.dataFim));
        expect(consultaInicial.limit, equals(50));
        expect(consultaInicial.offset, equals(0));

        // Contagem atrasada da busca antiga não sobrescreve resultado nem total da busca atual
        final contagemAntigaPendente = servico.adiarContagem('consulta-antiga');
        busca.value = 'consulta-antiga';
        await tester.pump();
        await tester.pump();
        expect(servico.contagens.last.searchQuery, equals('consulta-antiga'));
        expect(servico.contagens.last.dataInicio, isNull);
        expect(servico.contagens.last.dataFim, isNull);

        busca.value = 'consulta-recente';
        await tester.pumpAndSettle();
        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.text('1 apontamento'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);

        contagemAntigaPendente.complete(99);
        await tester.pumpAndSettle();

        expect(find.text(_ordemRecente), findsOneWidget);
        expect(find.text(_ordemAntiga), findsNothing);
        expect(find.text('1 apontamento'), findsOneWidget);
        expect(find.text('• 1 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 1'), findsOneWidget);

        // Retorno ao limpar busca restaura janela padrão de 3 meses, página 1 e 52 registros
        busca.value = '';
        await tester.pumpAndSettle();

        final consultaAposLimpar = servico.consultas.last;
        final contagemAposLimpar = servico.contagens.last;
        expect(consultaAposLimpar.searchQuery, isNull);
        expect(consultaAposLimpar.offset, equals(0));
        expect(consultaAposLimpar.limit, equals(50));
        expect(consultaAposLimpar.dataInicio, isNotNull);
        expect(consultaAposLimpar.dataFim, isNotNull);
        expect(
          contagemAposLimpar.dataInicio,
          equals(consultaAposLimpar.dataInicio),
        );
        expect(
          contagemAposLimpar.dataFim,
          equals(consultaAposLimpar.dataFim),
        );
        expect(
          find.text('Últimos 3 meses (use a busca para registros antigos)'),
          findsOneWidget,
        );
        expect(find.text(_ordemPrimeira), findsOneWidget);
        expect(find.text('52 apontamentos'), findsOneWidget);
        expect(find.text('• 50 nesta página'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsOneWidget);

        // Paginação pendente seguida de refresh ignora resposta atrasada da página 2
        final pagina2Pendente = servico.adiarPaginaOffset(50);
        await tester.tap(find.byTooltip('Próxima página').hitTestable());
        await tester.pump();
        expect(servico.consultas.last.offset, equals(50));

        viewKey.currentState!.refresh();
        await tester.pumpAndSettle();
        expect(servico.consultas.last.offset, equals(0));
        expect(find.text('Página 1 de 2'), findsOneWidget);
        expect(find.text(_ordemPrimeira), findsOneWidget);

        pagina2Pendente.complete([_criarHora(_ordemPagina2Atrasada)]);
        await tester.pumpAndSettle();

        expect(find.text('Página 1 de 2'), findsOneWidget);
        expect(find.text(_ordemPrimeira), findsOneWidget);
        expect(find.text(_ordemPagina2Atrasada), findsNothing);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(50),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'limpar busca com busca antiga pendente retorna para janela padrão e ignora resposta atrasada',
      (tester) async {
        final servico = _FakeHoraSAPService();
        final pendenteAntiga = servico.adiarBusca('consulta-antiga');
        final busca = ValueNotifier<String?>(null);
        addTearDown(busca.dispose);

        await _montarHorasView(
          tester,
          service: servico,
          busca: busca,
          viewport: const Size(390, 844),
          textScale: 1.6,
        );

        busca.value = 'consulta-antiga';
        await tester.pump();
        expect(servico.consultas.last.searchQuery, equals('consulta-antiga'));

        busca.value = null;
        await tester.pumpAndSettle();

        expect(
          find.text('Últimos 3 meses (use a busca para registros antigos)'),
          findsOneWidget,
        );
        expect(find.text(_ordemPrimeira), findsOneWidget);
        expect(find.text('52 apontamentos'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsOneWidget);

        pendenteAntiga.complete([_criarHora(_ordemAntiga)]);
        await tester.pumpAndSettle();

        expect(
          find.text('Últimos 3 meses (use a busca para registros antigos)'),
          findsOneWidget,
        );
        expect(find.text(_ordemPrimeira), findsOneWidget);
        expect(find.text(_ordemAntiga), findsNothing);
        expect(find.text('52 apontamentos'), findsOneWidget);
        expect(find.text('Página 1 de 2'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    for (final (width, height, scale) in const [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'fluxo completo em ${width.toInt()}px/${(scale * 100).round()}% mantém conjunto único de paginação alcançável, 52 registros, próxima/anterior, detalhe, busca e retorno ao limpar sem overflow',
        (tester) async {
          final servico = _FakeHoraSAPService();
          final busca = ValueNotifier<String?>(null);
          addTearDown(busca.dispose);
          final viewport = Size(width, height);

          await _observarSemOverflow(
            'IW47 ${width.toInt()}/${(scale * 100).round()}%',
            (definirEtapa) async {
              await _montarHorasView(
                tester,
                service: servico,
                busca: busca,
                viewport: viewport,
                textScale: scale,
              );

              // Página 1 com 52 registros (50 por página) e conjunto único identificável de controles
              final contextBar =
                  find.byKey(const ValueKey('horas_sap_context_bar'));
              expect(contextBar, findsOneWidget);
              expect(find.byType(DataTable), findsOneWidget);
              expect(
                tester.widget<DataTable>(find.byType(DataTable)).rows,
                hasLength(50),
              );
              expect(servico.consultas.single.limit, equals(50));
              expect(servico.consultas.single.offset, equals(0));
              expect(servico.consultas.single.dataInicio, isNotNull);
              expect(servico.consultas.single.dataFim, isNotNull);
              expect(find.text('52 apontamentos'), findsOneWidget);
              expect(find.text('• 50 nesta página'), findsOneWidget);
              expect(find.text('Página 1 de 2'), findsOneWidget);

              final btnAnteriorP1 = _botaoPaginacaoPorTooltip('Página anterior');
              final btnProximaP1 = _botaoPaginacaoPorTooltip('Próxima página');
              expect(btnAnteriorP1, findsOneWidget);
              expect(btnProximaP1, findsOneWidget);
              expect(
                find.descendant(of: contextBar, matching: btnAnteriorP1),
                findsOneWidget,
              );
              expect(
                find.descendant(of: contextBar, matching: btnProximaP1),
                findsOneWidget,
              );
              expect(tester.widget<IconButton>(btnAnteriorP1).onPressed, isNull);
              expect(
                tester.widget<IconButton>(btnProximaP1).onPressed,
                isNotNull,
              );
              final proximaHit = find.byTooltip('Próxima página').hitTestable();
              expect(proximaHit, findsOneWidget);
              _verificarControleAlcancavelNaViewport(
                tester,
                proximaHit,
                viewport,
              );

              // Linha de detalhe e ações existentes preservadas
              definirEtapa('detalhe');
              final visualizar = find.byTooltip('Visualizar').first;
              expect(visualizar.hitTestable(), findsOneWidget);
              await tester.tap(visualizar);
              await tester.pumpAndSettle();

              final modal = find.byType(HoraSAPDetalheClaroDialog);
              expect(modal, findsOneWidget);
              expect(
                tester.widget<HoraSAPDetalheClaroDialog>(modal).hora.ordem,
                equals(_ordemPrimeira),
              );
              expect(
                find.descendant(
                  of: modal,
                  matching: find.text('Usar na Confirmação'),
                ),
                findsOneWidget,
              );
              final fecharBtn = find.descendant(
                of: modal,
                matching: find.text('Fechar'),
              );
              expect(fecharBtn, findsOneWidget);
              await tester.tap(fecharBtn);
              await tester.pumpAndSettle();
              expect(modal, findsNothing);

              // Próxima página (página 2 de 2 com 2 registros) sem rolar a tabela
              definirEtapa('pagina2');
              await tester.tap(find.byTooltip('Próxima página').hitTestable());
              await tester.pumpAndSettle();

              expect(servico.consultas.last.limit, equals(50));
              expect(servico.consultas.last.offset, equals(50));
              expect(
                tester.widget<DataTable>(find.byType(DataTable)).rows,
                hasLength(2),
              );
              expect(find.text('52 apontamentos'), findsOneWidget);
              expect(find.text('• 2 nesta página'), findsOneWidget);
              expect(find.text('Página 2 de 2'), findsOneWidget);

              final btnAnteriorP2 = _botaoPaginacaoPorTooltip('Página anterior');
              final btnProximaP2 = _botaoPaginacaoPorTooltip('Próxima página');
              expect(btnAnteriorP2, findsOneWidget);
              expect(btnProximaP2, findsOneWidget);
              expect(
                tester.widget<IconButton>(btnAnteriorP2).onPressed,
                isNotNull,
              );
              expect(tester.widget<IconButton>(btnProximaP2).onPressed, isNull);
              final anteriorHit =
                  find.byTooltip('Página anterior').hitTestable();
              expect(anteriorHit, findsOneWidget);
              _verificarControleAlcancavelNaViewport(
                tester,
                anteriorHit,
                viewport,
              );

              // Página anterior (retorno à página 1 de 2) sem rolar a tabela
              definirEtapa('retorno_pagina1');
              await tester.tap(anteriorHit);
              await tester.pumpAndSettle();

              expect(servico.consultas.last.limit, equals(50));
              expect(servico.consultas.last.offset, equals(0));
              expect(
                tester.widget<DataTable>(find.byType(DataTable)).rows,
                hasLength(50),
              );
              expect(find.text(_ordemPrimeira), findsOneWidget);
              expect(find.text('Página 1 de 2'), findsOneWidget);
              expect(
                tester
                    .widget<IconButton>(
                      _botaoPaginacaoPorTooltip('Página anterior'),
                    )
                    .onPressed,
                isNull,
              );
              expect(
                tester
                    .widget<IconButton>(
                      _botaoPaginacaoPorTooltip('Próxima página'),
                    )
                    .onPressed,
                isNotNull,
              );

              // Busca histórica (sem janela de datas, offset 0)
              definirEtapa('busca');
              busca.value = _ordemRecente;
              await tester.pumpAndSettle();

              expect(servico.consultas.last.searchQuery, equals(_ordemRecente));
              expect(servico.consultas.last.offset, equals(0));
              expect(servico.consultas.last.dataInicio, isNull);
              expect(servico.consultas.last.dataFim, isNull);
              expect(servico.contagens.last.searchQuery, equals(_ordemRecente));
              expect(servico.contagens.last.dataInicio, isNull);
              expect(servico.contagens.last.dataFim, isNull);
              expect(find.text(_ordemRecente), findsOneWidget);
              expect(
                tester.widget<DataTable>(find.byType(DataTable)).rows,
                hasLength(1),
              );
              expect(find.text('Página 1 de 1'), findsOneWidget);
              expect(_botaoPaginacaoPorTooltip('Próxima página'), findsNothing);
              expect(_botaoPaginacaoPorTooltip('Página anterior'), findsNothing);

              // Retorno ao limpar busca
              definirEtapa('limpar_busca');
              busca.value = null;
              await tester.pumpAndSettle();

              expect(servico.consultas.last.searchQuery, isNull);
              expect(servico.consultas.last.offset, equals(0));
              expect(servico.consultas.last.dataInicio, isNotNull);
              expect(servico.consultas.last.dataFim, isNotNull);
              expect(
                servico.contagens.last.dataInicio,
                equals(servico.consultas.last.dataInicio),
              );
              expect(
                servico.contagens.last.dataFim,
                equals(servico.consultas.last.dataFim),
              );
              expect(find.text(_ordemPrimeira), findsOneWidget);
              expect(
                tester.widget<DataTable>(find.byType(DataTable)).rows,
                hasLength(50),
              );
              expect(find.text('Página 1 de 2'), findsOneWidget);
              expect(
                find.byTooltip('Próxima página').hitTestable(),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
            },
          );
        },
      );
    }
  });
}
