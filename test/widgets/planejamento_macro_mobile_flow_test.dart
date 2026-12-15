import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/backlog_macro_models.dart';
import 'package:task2026/models/carteira_manutencao_models.dart';
import 'package:task2026/models/equipe.dart';
import 'package:task2026/models/equipe_executor.dart';
import 'package:task2026/models/executor.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/capacidade_service.dart';
import 'package:task2026/services/carteira_service.dart';
import 'package:task2026/services/equipe_service.dart';
import 'package:task2026/services/executor_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/planejamento_macro/capacidade_balanceamento_panel.dart';
import 'package:task2026/widgets/planejamento_macro/planejamento_macro_view.dart';

import '../helpers/real_font_loader.dart';

List<BacklogNotaItem> _criarNotasFicticias() {
  return const [
    BacklogNotaItem(
      id: 'nota-fic-1',
      nota: '900001',
      descricao: 'Atividade fictícia de manutenção #1',
      estimativaHoras: 16.0,
      prioridade: 'Alta',
      statusSistema: 'MSPR',
      statusUsuario: 'ABER',
    ),
    BacklogNotaItem(
      id: 'nota-fic-2',
      nota: '900002',
      descricao: 'Atividade fictícia de manutenção #2',
      estimativaHoras: null,
      prioridade: 'Média',
      statusSistema: 'MSPR',
      statusUsuario: 'ABER',
    ),
  ];
}

List<BacklogNotaItem> _criarNotasFicticiasFevereiro() {
  return const [
    BacklogNotaItem(
      id: 'nota-fic-3',
      nota: '900003',
      descricao: 'Atividade fictícia de manutenção #3',
      estimativaHoras: 8.0,
      prioridade: 'Média',
      statusSistema: 'MSPR',
      statusUsuario: 'ABER',
    ),
  ];
}

class _CarteiraChamada {
  final BacklogFiltro? filtro;
  final bool forcarAtualizacao;

  const _CarteiraChamada({
    required this.filtro,
    required this.forcarAtualizacao,
  });
}

class _CarteiraFicticia implements CarteiraService {
  final bool incluirFevereiro;
  final chamadas = <_CarteiraChamada>[];

  _CarteiraFicticia({this.incluirFevereiro = false});

  @override
  Future<CarteiraResult> carregarCarteira({
    BacklogFiltro? filtro,
    bool forcarAtualizacao = false,
    DateTime? dataReferencia,
  }) async {
    chamadas.add(
      _CarteiraChamada(
        filtro: filtro,
        forcarAtualizacao: forcarAtualizacao,
      ),
    );
    final data = DateTime(2027, 1, 5);
    final termo = filtro?.buscaTexto?.trim().toLowerCase() ?? '';
    List<BacklogNotaItem> filtrarNotas(List<BacklogNotaItem> origem) {
      if (termo.isEmpty) return origem;
      return origem
          .where(
            (n) =>
                n.nota.toLowerCase().contains(termo) ||
                n.descricao.toLowerCase().contains(termo),
          )
          .toList();
    }

    final notasJan = filtrarNotas(_criarNotasFicticias());
    final grupoJan = BacklogGrupoItem(
      id: 'grupo-ficticio',
      nome: 'Grupo de manutenção fictício',
      mesProgramacaoPrevisto: 1,
      anoProgramacaoPrevisto: 2027,
      statusGrupo: 'ativo',
      notas: notasJan,
    );
    final dtoJan = NotaSapGrupo(
      id: grupoJan.id,
      nome: grupoJan.nome,
      mesProgramacaoPrevisto: 1,
      anoProgramacaoPrevisto: 2027,
    );

    final grupos = <BacklogGrupoItem>[grupoJan];
    final dtos = <NotaSapGrupo>[dtoJan];
    final meses = <BacklogMensalResumo>[
      BacklogMensalResumo(mes: 1, ano: 2027, grupos: [grupoJan]),
    ];
    final itens = <CarteiraItem>[
      for (final item in notasJan)
        CarteiraItem(
          nota: NotaSAP(
            id: item.id,
            nota: item.nota,
            descricao: item.descricao,
            tipo: 'PM',
            statusUsuario: 'ABER',
          ),
          previsao: const CarteiraPrevisao(
            mes: 1,
            ano: 2027,
            origem: OrigemPrevisao.grupo,
          ),
          grupoId: grupoJan.id,
          grupoNome: grupoJan.nome,
          estimativaHoras: item.estimativaHoras,
          situacaoPrazo: SituacaoPrazoCarteira.sit5SemPrazoConhecido,
        ),
    ];

    if (incluirFevereiro) {
      final notasFev = filtrarNotas(_criarNotasFicticiasFevereiro());
      final grupoFev = BacklogGrupoItem(
        id: 'grupo-ficticio-fev',
        nome: 'Grupo de manutenção fictício Fev',
        mesProgramacaoPrevisto: 2,
        anoProgramacaoPrevisto: 2027,
        statusGrupo: 'ativo',
        notas: notasFev,
      );
      final dtoFev = NotaSapGrupo(
        id: grupoFev.id,
        nome: grupoFev.nome,
        mesProgramacaoPrevisto: 2,
        anoProgramacaoPrevisto: 2027,
      );
      grupos.add(grupoFev);
      dtos.add(dtoFev);
      meses.add(BacklogMensalResumo(mes: 2, ano: 2027, grupos: [grupoFev]));
      for (final item in notasFev) {
        itens.add(
          CarteiraItem(
            nota: NotaSAP(
              id: item.id,
              nota: item.nota,
              descricao: item.descricao,
              tipo: 'PM',
              statusUsuario: 'ABER',
            ),
            previsao: const CarteiraPrevisao(
              mes: 2,
              ano: 2027,
              origem: OrigemPrevisao.grupo,
            ),
            grupoId: grupoFev.id,
            grupoNome: grupoFev.nome,
            estimativaHoras: item.estimativaHoras,
            situacaoPrazo: SituacaoPrazoCarteira.sit5SemPrazoConhecido,
          ),
        );
      }
    }

    return CarteiraResult(
      indicadores: CarteiraIndicadores.calcular(
        itens: itens,
        gruposAtivos: dtos,
        dataReferencia: data,
      ),
      todosItens: itens,
      itensFiltrados: itens,
      gruposAtivos: dtos,
      backlogMacro: BacklogMacroResult(
        global: BacklogGlobalResumo(
          gruposAtivos: grupos.length,
          gruposComPrevisao: grupos.length,
          gruposSemPrevisao: 0,
          gruposUltrapassados: 0,
          notasEmGrupos: itens.length,
          notasProgramadas: 0,
          notasPendentes: itens.length,
          notasUnicas: itens.length,
          temAnomaliaIntegridade: false,
        ),
        meses: meses,
        geradoEm: data,
        filtrosAplicados: filtro ?? const BacklogFiltro(),
        todosGrupos: grupos,
      ),
      geradoEm: data,
      filtrosAplicados: filtro ?? const BacklogFiltro(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EquipeFicticia implements EquipeService {
  @override
  Future<List<Equipe>> getAllEquipes() async => [
        Equipe(
          id: 'equipe-fixture',
          nome: 'Equipe fictícia de manutenção',
          tipo: 'FIXA',
          executores: [
            for (final numero in [1, 2])
              EquipeExecutor(
                executorId: 'exec-$numero',
                executorNome: 'Executor fictício $numero',
                papel: 'Membro',
              ),
          ],
        ),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExecutorFicticio implements ExecutorService {
  @override
  Future<List<Executor>> getAllExecutores() async => [
        for (final numero in [1, 2])
          Executor(id: 'exec-$numero', nome: 'Executor fictício $numero'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TarefasFicticias implements TaskService {
  final Future<List<Task>> Function(
    DateTime startDate,
    DateTime endDate,
    bool aplicarPerfil,
  )? onGetTasksForRange;
  final requests = <(DateTime, DateTime, bool)>[];

  _TarefasFicticias({this.onGetTasksForRange});

  @override
  Future<List<Task>> getTasksForRange({
    required DateTime startDate,
    required DateTime endDate,
    bool aplicarPerfil = true,
  }) async {
    requests.add((startDate, endDate, aplicarPerfil));
    if (onGetTasksForRange != null) {
      return await onGetTasksForRange!(startDate, endDate, aplicarPerfil);
    }
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _captureStage(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String stageName,
  Size expectedSize,
) async {
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      expect(image.width, expectedSize.width.toInt());
      expect(image.height, expectedSize.height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(byteData, isNotNull);
      expect(byteData!.lengthInBytes, greaterThan(0));

      final captureDir = Platform.environment['TASKFLOW_CAPTURE_DIR'];
      if (captureDir != null && captureDir.trim().isNotEmpty) {
        final file = File('$captureDir/$stageName.png');
        file.parent.createSync(recursive: true);
        await file.writeAsBytes(byteData.buffer.asUint8List());
      }
    } finally {
      image.dispose();
    }
  });
}

Finder _mainScrollable() {
  final mainList = find.byKey(const Key('planejamento_macro_scroll'));
  return find.descendant(of: mainList, matching: find.byType(Scrollable)).first;
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final scrollable = _mainScrollable();
  final state = tester.state<ScrollableState>(scrollable);
  state.position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _scrollIntoView(
  WidgetTester tester,
  Finder target, {
  double delta = 260,
}) async {
  final scrollable = _mainScrollable();
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, delta, scrollable: scrollable);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void _expectWithinViewportWidth(
  WidgetTester tester,
  Finder target,
  double viewportWidth, {
  String? label,
}) {
  expect(target, findsOneWidget, reason: label);
  final rect = tester.getRect(target);
  expect(rect.width, greaterThan(0), reason: label);
  expect(rect.height, greaterThan(0), reason: label);
  expect(rect.left, greaterThanOrEqualTo(-0.5), reason: label);
  expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5), reason: label);
}

Future<void> _tapHitTestable(
  WidgetTester tester,
  Finder target,
  double viewportWidth, {
  String? label,
}) async {
  expect(target, findsOneWidget, reason: label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  _expectWithinViewportWidth(tester, target, viewportWidth, label: label);
  expect(target.hitTestable(), findsOneWidget, reason: label);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

bool _supabaseEstaInicializado() {
  try {
    Supabase.instance;
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _garantirSupabaseFicticioInicializado() async {
  if (_supabaseEstaInicializado()) return;
  await Supabase.initialize(
    url: 'https://ficticio.supabase.co',
    anonKey: 'anon-key-ficticia',
    debug: false,
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
      detectSessionInUri: false,
      localStorage: EmptyLocalStorage(),
    ),
  );
}

int _countVisualLines(WidgetTester tester, Finder textFinder) {
  final renderParagraph = tester.renderObject<RenderParagraph>(textFinder);
  final plainText = renderParagraph.text.toPlainText();
  if (plainText.isEmpty) return 0;
  final boxes = renderParagraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: plainText.length),
  );
  final lineTops = <double>[];
  for (final box in boxes) {
    final alreadyCounted = lineTops.any((top) => (top - box.top).abs() < 2.0);
    if (!alreadyCounted) {
      lineTops.add(box.top);
    }
  }
  return lineTops.length;
}

void _expectWordsWithoutMidWordBreak(
  WidgetTester tester,
  Finder textFinder,
  List<String> expectedWords, {
  String? label,
}) {
  expect(textFinder, findsOneWidget, reason: label);
  final renderParagraph = tester.renderObject<RenderParagraph>(textFinder);
  final plainText = renderParagraph.text.toPlainText();
  var searchStart = 0;
  for (final word in expectedWords) {
    final start = plainText.indexOf(word, searchStart);
    expect(
      start,
      greaterThanOrEqualTo(0),
      reason: '$label: palavra "$word" ausente em "$plainText"',
    );
    final end = start + word.length;
    searchStart = end;

    final boxes = renderParagraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end),
    );
    expect(
      boxes,
      isNotEmpty,
      reason: '$label: sem caixas de texto renderizadas para "$word"',
    );

    final firstTop = boxes.first.top;
    final firstBottom = boxes.first.bottom;
    for (final box in boxes) {
      expect(
        (box.top - firstTop).abs(),
        lessThan(2.0),
        reason: '$label: palavra "$word" quebrou entre linhas (boxes: $boxes)',
      );
      expect(
        (box.bottom - firstBottom).abs(),
        lessThan(2.0),
        reason: '$label: palavra "$word" quebrou entre linhas (boxes: $boxes)',
      );
    }
  }
}

bool _temFoco(WidgetTester tester, Finder alvo) {
  final focusCtx = FocusManager.instance.primaryFocus?.context;
  if (focusCtx == null || alvo.evaluate().isEmpty) return false;
  final alvoElement = tester.element(alvo);
  if (focusCtx == alvoElement) return true;
  var encontrado = false;
  focusCtx.visitAncestorElements((ancestor) {
    if (ancestor == alvoElement) {
      encontrado = true;
      return false;
    }
    return true;
  });
  return encontrado;
}

void main() {
  group('UI-SAP-002 - Planejamento Macro fluxo carteira preenchida no tema Claro', () {
    testWidgets(
      'Exceção ao obter usuário autenticado produz falha estável sem agregados fora do perfil e recupera manualmente no tema Claro',
      (tester) async {
        expect(
          _supabaseEstaInicializado(),
          isFalse,
          reason:
              'A prova exige SDK Supabase ainda não inicializado para provocar exceção em AuthServiceSimples().currentUser',
        );

        await tester.runAsync(loadRealTestFonts);
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);

        const width = 390.0;
        const height = 844.0;
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(width, height);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carteira = _CarteiraFicticia();
        final tarefas = _TarefasFicticias();
        final baseTheme = TaskFlowTheme.light();
        final viewErrors = <String>{};
        var panelExpanded = false;

        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final error = details.exceptionAsString();
          if (!error.contains('RenderFlex overflowed') &&
              !error.contains(
                'ListTile background color or ink splashes may be invisible',
              )) {
            originalOnError?.call(details);
            return;
          }
          final fullText = details.toString();
          final isOnlyOutOfScopePanel = panelExpanded &&
              fullText.contains('capacidade_balanceamento_panel.dart:') &&
              !fullText.contains('planejamento_macro_view.dart:');
          if (isOnlyOutOfScopePanel) {
            return;
          }
          viewErrors.add(error.split('\n').first);
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: baseTheme.copyWith(
                textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              ),
              home: PlanejamentoMacroView(
                carteiraService: carteira,
                capacidadeService: CapacidadeService.comServicos(
                  equipeService: _EquipeFicticia(),
                  executorService: _ExecutorFicticio(),
                  taskService: tarefas,
                ),
                taskService: tarefas,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(carteira.chamadas.length, 1);

          // 1. Exceção em AuthServiceSimples().currentUser segue ao catch externo,
          // mantendo falha estável sem expor agregados fora do perfil
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Chip Jan/27 sem autenticação disponível',
          );
          expect(carteira.chamadas.length, 2);
          expect(carteira.chamadas.last.filtro?.mes, 1);
          expect(carteira.chamadas.last.filtro?.ano, 2027);
          expect(
            tarefas.requests,
            [(DateTime(2027, 1, 1), DateTime(2027, 1, 31), true)],
          );
          expect(find.text('JANEIRO DE 2027'), findsOneWidget);
          expect(find.text('Cobertura de Programação: 0 de 2'), findsOneWidget);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);
          expect(find.byType(CapacidadeBalanceamentoPanel), findsNothing);
          expect(find.text('⚠ BAIXA CONFIABILIDADE'), findsNothing);
          expect(find.text('CONFIABILIDADE ALTA'), findsNothing);
          expect(find.textContaining('disponíveis'), findsNothing);
          expect(find.textContaining('disponível'), findsNothing);
          expect(find.textContaining('comprometidas'), findsNothing);

          final estadoFalha = find.byKey(const Key('capacidade_estado_2027_1'));
          await _scrollIntoView(tester, estadoFalha);
          _expectWithinViewportWidth(
            tester,
            estadoFalha,
            width,
            label: 'Bloco de falha por exceção de autenticação',
          );
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsOneWidget,
          );
          expect(find.text('Carregar'), findsOneWidget);

          // Frames extras e re-toque no mesmo mês não disparam reenvio automático
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpAndSettle();
          expect(tarefas.requests.length, 1);

          await _scrollToTop(tester);
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Re-toque Jan/27 em falha de autenticação',
          );
          expect(tarefas.requests.length, 1);

          // Tentativa manual enquanto a autenticação segue falhando mantém erro estável
          await _scrollIntoView(tester, find.text('Carregar'));
          await _tapHitTestable(
            tester,
            find.text('Carregar'),
            width,
            label: 'Retry manual ainda sob falha de autenticação',
          );
          expect(tarefas.requests.length, 2);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);
          expect(find.byType(CapacidadeBalanceamentoPanel), findsNothing);
          expect(find.textContaining('disponíveis'), findsNothing);
          expect(find.textContaining('disponível'), findsNothing);
          expect(find.textContaining('comprometidas'), findsNothing);
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsOneWidget,
          );
          expect(find.text('Carregar'), findsOneWidget);

          // Carteira preenchida segue íntegra mesmo com falha de capacidade
          await _scrollIntoView(tester, find.text('Demandas do Mês (2)'));
          expect(find.text('Demandas do Mês (2)'), findsOneWidget);
          await _scrollIntoView(tester, find.byKey(const Key('demanda_card_nota-fic-1')));
          expect(find.text('Nota SAP: 900001'), findsOneWidget);
          await _scrollIntoView(tester, find.byKey(const Key('demanda_card_nota-fic-2')));
          expect(find.text('Nota SAP: 900002'), findsOneWidget);

          // 2. Com SDK fake inicializado (retorno null legítimo), retry manual recupera normalmente
          await _garantirSupabaseFicticioInicializado();
          await _scrollToTop(tester);
          await _scrollIntoView(tester, find.text('Carregar'));
          await _tapHitTestable(
            tester,
            find.text('Carregar'),
            width,
            label: 'Botão Carregar após inicialização do SDK fake',
          );

          expect(
            tarefas.requests,
            [
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
            ],
          );
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsNothing,
          );
          expect(find.text('Carregar'), findsNothing);

          await _scrollToTop(tester);
          final capHeader = find.byKey(const Key('capacidade_recolhivel_2027_1'));
          await _scrollIntoView(tester, capHeader);
          _expectWithinViewportWidth(
            tester,
            capHeader,
            width,
            label: 'Bloco capacidade recuperado após SDK fake inicializado',
          );
          expect(find.text('⚠ BAIXA CONFIABILIDADE'), findsOneWidget);

          panelExpanded = true;
          final capTile = find
              .descendant(of: capHeader, matching: find.byType(ListTile))
              .first;
          await _tapHitTestable(
            tester,
            capTile,
            width,
            label: 'Abrir capacidade após recuperação manual de autenticação',
          );
          final painel = find.byType(CapacidadeBalanceamentoPanel);
          expect(painel, findsOneWidget);
          final panelWidget =
              tester.widget<CapacidadeBalanceamentoPanel>(painel);
          expect(panelWidget.notasDoMes.length, 2);
          expect(panelWidget.capacidadesExecutores.length, 2);
        } finally {
          FlutterError.onError = originalOnError;
        }

        expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
      },
    );

    for (final (width, height, scale) in [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'Fluxo completo Claro em ${width.toInt()}x${height.toInt()} texto ${(scale * 100).toInt()}%',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          SharedPreferences.setMockInitialValues({});
          await ThemeService.saveTheme(AppTheme.light);
          await _garantirSupabaseFicticioInicializado();

          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = Size(width, height);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final boundaryKey = GlobalKey();
          final carteira = _CarteiraFicticia();
          final tarefas = _TarefasFicticias();
          final baseTheme = TaskFlowTheme.light();

          final viewErrors = <String>{};
          final outOfScopePanelErrors = <String>{};
          var stage = 'consolidado';
          var panelExpanded = false;

          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final error = details.exceptionAsString();
            final isTargetWarning = error.contains('RenderFlex overflowed') ||
                error.contains(
                  'ListTile background color or ink splashes may be invisible',
                );
            if (!isTargetWarning) {
              originalOnError?.call(details);
              return;
            }
            final fullText = details.toString();
            final locationLines = fullText
                .split('\n')
                .where(
                  (line) =>
                      line.contains('planejamento_macro/') &&
                      line.contains('.dart:'),
                )
                .toList();
            final summary =
                '$stage | ${error.split('\n').first} | ${locationLines.take(1).join()}';

            final isOnlyOutOfScopePanel = panelExpanded &&
                fullText.contains('capacidade_balanceamento_panel.dart:') &&
                !fullText.contains('planejamento_macro_view.dart:');
            if (isOnlyOutOfScopePanel) {
              if (outOfScopePanelErrors.add(summary)) {
                debugPrint('[OUT_OF_SCOPE_PANEL] $summary');
              }
              return;
            }
            if (viewErrors.add(summary)) {
              debugPrint('[VIEW_ERROR] $summary');
            }
          };

          try {
            await tester.pumpWidget(
              RepaintBoundary(
                key: boundaryKey,
                child: MaterialApp(
                  theme: baseTheme.copyWith(
                    textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: child!,
                  ),
                  home: PlanejamentoMacroView(
                    carteiraService: carteira,
                    capacidadeService: CapacidadeService.comServicos(
                      equipeService: _EquipeFicticia(),
                      executorService: _ExecutorFicticio(),
                      taskService: tarefas,
                    ),
                    taskService: tarefas,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // 1. Estado inicial consolidado (fluxo CarteiraService)
            expect(find.text('Planejamento Macro'), findsOneWidget);
            expect(carteira.chamadas.length, 1);
            expect(carteira.chamadas.first.filtro?.mes, isNull);
            expect(carteira.chamadas.first.filtro?.ano, isNull);
            await _captureStage(
              tester,
              boundaryKey,
              '${width.toInt()}-consolidado',
              Size(width, height),
            );

            // 2. Seleção do mês pelo chip e atualização da carteira + capacidade
            stage = 'mes';
            await _tapHitTestable(
              tester,
              find.text('Jan/27'),
              width,
              label: 'Chip Jan/27',
            );
            expect(carteira.chamadas.length, 2);
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);
            expect(
              tarefas.requests,
              [(DateTime(2027, 1, 1), DateTime(2027, 1, 31), true)],
            );
            _expectWithinViewportWidth(
              tester,
              find.text('JANEIRO DE 2027'),
              width,
              label: 'Título mês JANEIRO DE 2027',
            );
            expect(find.text('Cobertura de Programação: 0 de 2'), findsOneWidget);
            expect(find.text('Demandas Previstas'), findsOneWidget);
            expect(find.text('Programadas'), findsOneWidget);
            expect(find.text('Ainda Não Programadas'), findsOneWidget);
            expect(find.text('Vencidas / Em Risco'), findsOneWidget);
            expect(find.text('Sem Estimativa'), findsOneWidget);
            await _captureStage(
              tester,
              boundaryKey,
              '${width.toInt()}-mes',
              Size(width, height),
            );

            // 3. Largura e disposição dos cartões KPI de 1º nível
            final kpiDemandas = find
                .ancestor(
                  of: find.text('Demandas Previstas'),
                  matching: find.byType(InkWell),
                )
                .first;
            final kpiProgramadas = find
                .ancestor(
                  of: find.text('Programadas'),
                  matching: find.byType(InkWell),
                )
                .first;
            final kpiSemEst = find
                .ancestor(
                  of: find.text('Sem Estimativa'),
                  matching: find.byType(InkWell),
                )
                .first;

            final rectKpi0 = tester.getRect(kpiDemandas);
            final rectKpi1 = tester.getRect(kpiProgramadas);
            final rectKpi4 = tester.getRect(kpiSemEst);
            _expectWithinViewportWidth(tester, kpiDemandas, width, label: 'KPI 0');
            _expectWithinViewportWidth(tester, kpiProgramadas, width, label: 'KPI 1');
            _expectWithinViewportWidth(tester, kpiSemEst, width, label: 'KPI 4');

            if (width == 320.0) {
              expect(rectKpi0.width, closeTo(254.0, 2.0));
              expect(rectKpi1.top, greaterThanOrEqualTo(rectKpi0.bottom));
            } else if (width == 390.0) {
              expect(rectKpi0.width, closeTo(324.0, 2.0));
              expect(rectKpi1.top, greaterThanOrEqualTo(rectKpi0.bottom));
            } else if (width == 768.0) {
              expect(rectKpi0.width, closeTo(347.0, 2.0));
              expect((rectKpi0.top - rectKpi1.top).abs(), lessThan(2.0));
              expect(rectKpi1.left, greaterThan(rectKpi0.right));
            } else if (width == 1440.0) {
              expect((rectKpi0.top - rectKpi4.top).abs(), lessThan(2.0));
              expect(rectKpi4.left, greaterThan(rectKpi1.right));
            }

            // 4. Bloco recolhível de Capacidade: cabeçalho, abertura e fechamento
            stage = 'bloco';
            final capHeader = find.byKey(const Key('capacidade_recolhivel_2027_1'));
            await _scrollIntoView(tester, find.text('Capacidade e Carga Operacional'));
            _expectWithinViewportWidth(
              tester,
              capHeader,
              width,
              label: 'Bloco recolhível de capacidade',
            );
            _expectWithinViewportWidth(
              tester,
              find.text('⚠ BAIXA CONFIABILIDADE'),
              width,
              label: 'Selo de confiabilidade',
            );
            expect(find.byType(CapacidadeBalanceamentoPanel), findsNothing);
            await _captureStage(
              tester,
              boundaryKey,
              '${width.toInt()}-bloco',
              Size(width, height),
            );

            // Abrir bloco
            stage = 'painel';
            panelExpanded = true;
            final capTile = find
                .descendant(of: capHeader, matching: find.byType(ListTile))
                .first;
            await _tapHitTestable(
              tester,
              capTile,
              width,
              label: 'ListTile abrir capacidade',
            );
            final painel = find.byType(CapacidadeBalanceamentoPanel);
            expect(painel, findsOneWidget);
            final panelWidget =
                tester.widget<CapacidadeBalanceamentoPanel>(painel);
            expect(panelWidget.notasDoMes.length, 2);
            expect(panelWidget.capacidadesExecutores.length, 2);
            final abaPainel = find.descendant(
              of: painel,
              matching: find.text('Demandas do Mês (2)'),
            );
            expect(abaPainel, findsOneWidget);
            await _captureStage(
              tester,
              boundaryKey,
              '${width.toInt()}-painel',
              Size(width, height),
            );

            // Fechar bloco
            await _scrollToTop(tester);
            await _scrollIntoView(
              tester,
              find.text('Capacidade e Carga Operacional'),
            );
            final capTileFechar = find
                .descendant(of: capHeader, matching: find.byType(ListTile))
                .first;
            await _tapHitTestable(
              tester,
              capTileFechar,
              width,
              label: 'ListTile fechar capacidade',
            );
            panelExpanded = false;
            stage = 'bloco_fechado';
            expect(find.byType(CapacidadeBalanceamentoPanel), findsNothing);

            // 5. Seção Demandas: ordem, valores, largura dos cartões e comandos
            stage = 'demandas';
            final secaoTitulo = find.text('Demandas do Mês (2)');
            await _scrollIntoView(tester, secaoTitulo);
            _expectWithinViewportWidth(
              tester,
              secaoTitulo,
              width,
              label: 'Título seção Demandas do Mês',
            );

            final programarPendentesBtn = find.text('Programar Pendentes');
            await _scrollIntoView(tester, programarPendentesBtn);
            _expectWithinViewportWidth(
              tester,
              programarPendentesBtn,
              width,
              label: 'Comando Programar Pendentes',
            );
            expect(programarPendentesBtn.hitTestable(), findsOneWidget);

            final card1 = find.byKey(const Key('demanda_card_nota-fic-1'));
            final card2 = find.byKey(const Key('demanda_card_nota-fic-2'));
            await _scrollIntoView(tester, card1);
            expect(card1, findsOneWidget);
            expect(card2, findsOneWidget);
            final card1Rect = tester.getRect(card1);
            final card2Rect = tester.getRect(card2);
            expect(card1Rect.top, lessThan(card2Rect.top));
            _expectWithinViewportWidth(tester, card1, width, label: 'Cartão demanda #1');
            expect(card1Rect.width, greaterThanOrEqualTo(width - 90));

            expect(
              find.descendant(of: card1, matching: find.text('Nota SAP: 900001')),
              findsOneWidget,
            );
            expect(
              find.descendant(of: card1, matching: find.text('16.0 h')),
              findsOneWidget,
            );
            final programar1 =
                find.descendant(of: card1, matching: find.text('Programar'));
            final abrirNota1 =
                find.descendant(of: card1, matching: find.text('Abrir Nota'));
            await _scrollIntoView(tester, programar1);
            _expectWithinViewportWidth(tester, programar1, width, label: 'Programar #1');
            expect(programar1.hitTestable(), findsOneWidget);
            await _scrollIntoView(tester, abrirNota1);
            _expectWithinViewportWidth(tester, abrirNota1, width, label: 'Abrir Nota #1');
            expect(abrirNota1.hitTestable(), findsOneWidget);

            await _scrollIntoView(tester, card2);
            _expectWithinViewportWidth(tester, card2, width, label: 'Cartão demanda #2');
            expect(tester.getRect(card2).width, greaterThanOrEqualTo(width - 90));
            expect(
              find.descendant(of: card2, matching: find.text('Nota SAP: 900002')),
              findsOneWidget,
            );
            expect(
              find.descendant(of: card2, matching: find.text('Sem estimativa')),
              findsOneWidget,
            );
            final programar2 =
                find.descendant(of: card2, matching: find.text('Programar'));
            final abrirNota2 =
                find.descendant(of: card2, matching: find.text('Abrir Nota'));
            await _scrollIntoView(tester, programar2);
            _expectWithinViewportWidth(tester, programar2, width, label: 'Programar #2');
            expect(programar2.hitTestable(), findsOneWidget);
            await _scrollIntoView(tester, abrirNota2);
            _expectWithinViewportWidth(tester, abrirNota2, width, label: 'Abrir Nota #2');
            expect(abrirNota2.hitTestable(), findsOneWidget);
            await _captureStage(
              tester,
              boundaryKey,
              '${width.toInt()}-demandas',
              Size(width, height),
            );

            // 6. Preservação do estado dos filtros (KPI + Refresh + Busca)
            stage = 'filtros';
            await _scrollToTop(tester);
            await _scrollIntoView(tester, find.text('Sem Estimativa'));
            await _tapHitTestable(
              tester,
              kpiSemEst,
              width,
              label: 'Filtro KPI Sem Estimativa',
            );

            await _scrollIntoView(tester, find.text('Demandas do Mês (1)'));
            expect(find.text('Demandas do Mês (1)'), findsOneWidget);
            expect(find.text('Nota SAP: 900002'), findsOneWidget);
            expect(find.text('Nota SAP: 900001'), findsNothing);
            expect(
              find.text('Filtro ativo: Sem Estimativa (1 de 2 demandas)'),
              findsOneWidget,
            );

            // Refresh preserva mês selecionado e filtro KPI ativo
            final refreshBtn = find.byTooltip('Atualizar dados (ignora cache)');
            await _tapHitTestable(
              tester,
              refreshBtn,
              width,
              label: 'Botão Atualizar',
            );
            expect(carteira.chamadas.last.forcarAtualizacao, isTrue);
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);
            await _scrollIntoView(tester, find.text('Demandas do Mês (1)'));
            expect(find.text('Demandas do Mês (1)'), findsOneWidget);

            // Limpar filtro KPI restaura as 2 demandas
            await _tapHitTestable(
              tester,
              find.text('Limpar filtro'),
              width,
              label: 'Botão Limpar filtro',
            );
            await _scrollIntoView(tester, find.text('Demandas do Mês (2)'));
            expect(find.text('Demandas do Mês (2)'), findsOneWidget);

            // Busca por texto preserva filtro de mês/ano
            final searchKey = width < 900
                ? PlanejamentoMacroHeader.narrowSearchFieldKey
                : PlanejamentoMacroHeader.desktopSearchFieldKey;
            final searchFinder = find.byKey(searchKey);
            expect(searchFinder, findsOneWidget);
            _expectWithinViewportWidth(tester, searchFinder, width, label: 'Campo de busca');
            await tester.enterText(searchFinder, '900001');
            await tester.testTextInput.receiveAction(
              width < 900 ? TextInputAction.search : TextInputAction.done,
            );
            await tester.pumpAndSettle();
            expect(carteira.chamadas.last.filtro?.buscaTexto, '900001');
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);
            await _scrollIntoView(tester, find.text('Demandas do Mês (1)'));
            expect(find.text('Nota SAP: 900001'), findsOneWidget);
            expect(find.text('Nota SAP: 900002'), findsNothing);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
        },
      );
    }

    testWidgets(
      'Restrição local estreita em viewport desktop Claro com escala 160% adapta layout sem estouro',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        await _garantirSupabaseFicticioInicializado();

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carteira = _CarteiraFicticia();
        final tarefas = _TarefasFicticias();
        final baseTheme = TaskFlowTheme.light();
        final viewErrors = <String>{};

        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final error = details.exceptionAsString();
          if (!error.contains('RenderFlex overflowed') &&
              !error.contains(
                'ListTile background color or ink splashes may be invisible',
              )) {
            originalOnError?.call(details);
            return;
          }
          viewErrors.add(error.split('\n').first);
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: baseTheme.copyWith(
                textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              ),
              home: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 360,
                  height: 900,
                  child: PlanejamentoMacroView(
                    carteiraService: carteira,
                    capacidadeService: CapacidadeService.comServicos(
                      equipeService: _EquipeFicticia(),
                      executorService: _ExecutorFicticio(),
                      taskService: tarefas,
                    ),
                    taskService: tarefas,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            360.0,
            label: 'Chip Jan/27 em container local 360px',
          );

          await _scrollIntoView(tester, find.text('Capacidade e Carga Operacional'));
          _expectWithinViewportWidth(
            tester,
            find.byKey(const Key('capacidade_recolhivel_2027_1')),
            360.0,
            label: 'Bloco capacidade em container local 360px',
          );

          await _scrollIntoView(tester, find.text('Demandas do Mês (2)'));
          _expectWithinViewportWidth(
            tester,
            find.byKey(const Key('demanda_card_nota-fic-1')),
            360.0,
            label: 'Cartão demanda #1 em container local 360px',
          );
        } finally {
          FlutterError.onError = originalOnError;
        }

        expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
      },
    );

    testWidgets(
      'Falha explícita sem reenvio automático e recuperação manual pelo botão Carregar no tema Claro',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        await _garantirSupabaseFicticioInicializado();

        const width = 390.0;
        const height = 844.0;
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(width, height);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carteira = _CarteiraFicticia();
        var deveFalhar = true;
        final tarefas = _TarefasFicticias(
          onGetTasksForRange: (startDate, endDate, aplicarPerfil) async {
            if (deveFalhar) {
              throw Exception('Falha simulada ao consultar tarefas do mês');
            }
            return const [];
          },
        );
        final baseTheme = TaskFlowTheme.light();
        final viewErrors = <String>{};
        var panelExpanded = false;

        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final error = details.exceptionAsString();
          if (!error.contains('RenderFlex overflowed') &&
              !error.contains(
                'ListTile background color or ink splashes may be invisible',
              )) {
            originalOnError?.call(details);
            return;
          }
          final fullText = details.toString();
          final isOnlyOutOfScopePanel = panelExpanded &&
              fullText.contains('capacidade_balanceamento_panel.dart:') &&
              !fullText.contains('planejamento_macro_view.dart:');
          if (isOnlyOutOfScopePanel) {
            return;
          }
          viewErrors.add(error.split('\n').first);
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: baseTheme.copyWith(
                textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              ),
              home: PlanejamentoMacroView(
                carteiraService: carteira,
                capacidadeService: CapacidadeService.comServicos(
                  equipeService: _EquipeFicticia(),
                  executorService: _ExecutorFicticio(),
                  taskService: tarefas,
                ),
                taskService: tarefas,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(carteira.chamadas.length, 1);

          // 1. Falha na tentativa inicial ao selecionar Jan/27: sem loop e com falha explícita
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Chip Jan/27 em cenário de falha',
          );
          expect(carteira.chamadas.length, 2);
          expect(carteira.chamadas.last.filtro?.mes, 1);
          expect(carteira.chamadas.last.filtro?.ano, 2027);
          expect(
            tarefas.requests,
            [(DateTime(2027, 1, 1), DateTime(2027, 1, 31), true)],
          );
          expect(find.text('JANEIRO DE 2027'), findsOneWidget);
          expect(find.text('Cobertura de Programação: 0 de 2'), findsOneWidget);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);

          final estadoFalha = find.byKey(const Key('capacidade_estado_2027_1'));
          await _scrollIntoView(tester, estadoFalha);
          _expectWithinViewportWidth(
            tester,
            estadoFalha,
            width,
            label: 'Bloco de falha de capacidade',
          );
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsOneWidget,
          );
          expect(find.text('Carregar'), findsOneWidget);

          // Frames extras não disparam reenvio automático
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpAndSettle();
          expect(tarefas.requests.length, 1);

          // Carteira preenchida permanece íntegra mesmo com falha de capacidade
          await _scrollIntoView(tester, find.text('Demandas do Mês (2)'));
          expect(find.text('Demandas do Mês (2)'), findsOneWidget);
          await _scrollIntoView(tester, find.byKey(const Key('demanda_card_nota-fic-1')));
          expect(find.text('Nota SAP: 900001'), findsOneWidget);
          await _scrollIntoView(tester, find.byKey(const Key('demanda_card_nota-fic-2')));
          expect(find.text('Nota SAP: 900002'), findsOneWidget);

          // 2. Recuperação manual pelo botão Carregar
          deveFalhar = false;
          await _scrollToTop(tester);
          await _scrollIntoView(tester, find.text('Carregar'));
          await _tapHitTestable(
            tester,
            find.text('Carregar'),
            width,
            label: 'Botão Carregar para recuperação manual',
          );

          expect(
            tarefas.requests,
            [
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
            ],
          );
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsNothing,
          );
          expect(find.text('Carregar'), findsNothing);

          await _scrollToTop(tester);
          final capHeader = find.byKey(const Key('capacidade_recolhivel_2027_1'));
          await _scrollIntoView(tester, capHeader);
          _expectWithinViewportWidth(
            tester,
            capHeader,
            width,
            label: 'Bloco capacidade recuperado',
          );
          expect(find.text('⚠ BAIXA CONFIABILIDADE'), findsOneWidget);

          panelExpanded = true;
          final capTile = find
              .descendant(of: capHeader, matching: find.byType(ListTile))
              .first;
          await _tapHitTestable(
            tester,
            capTile,
            width,
            label: 'Abrir capacidade após recuperação manual',
          );
          final painel = find.byType(CapacidadeBalanceamentoPanel);
          expect(painel, findsOneWidget);
          final panelWidget =
              tester.widget<CapacidadeBalanceamentoPanel>(painel);
          expect(panelWidget.notasDoMes.length, 2);
          expect(panelWidget.capacidadesExecutores.length, 2);
        } finally {
          FlutterError.onError = originalOnError;
        }

        expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
      },
    );

    testWidgets(
      'Espera com tentativa única enquanto em andamento e descarte de retorno fora de ordem ao mudar mês no tema Claro',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        await _garantirSupabaseFicticioInicializado();

        const width = 390.0;
        const height = 844.0;
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(width, height);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final carteira = _CarteiraFicticia(incluirFevereiro: true);
        final janCompleterSucessoTardio = Completer<List<Task>>();
        final janCompleterErroTardio = Completer<List<Task>>();
        var chamadasJan = 0;

        final tarefas = _TarefasFicticias(
          onGetTasksForRange: (startDate, endDate, aplicarPerfil) {
            if (startDate == DateTime(2027, 1, 1)) {
              chamadasJan++;
              if (chamadasJan == 1) return janCompleterSucessoTardio.future;
              if (chamadasJan == 2) return janCompleterErroTardio.future;
            }
            return Future.value(const []);
          },
        );
        final baseTheme = TaskFlowTheme.light();
        final viewErrors = <String>{};

        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final error = details.exceptionAsString();
          if (!error.contains('RenderFlex overflowed') &&
              !error.contains(
                'ListTile background color or ink splashes may be invisible',
              )) {
            originalOnError?.call(details);
            return;
          }
          viewErrors.add(error.split('\n').first);
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: baseTheme.copyWith(
                textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              ),
              home: PlanejamentoMacroView(
                carteiraService: carteira,
                capacidadeService: CapacidadeService.comServicos(
                  equipeService: _EquipeFicticia(),
                  executorService: _ExecutorFicticio(),
                  taskService: tarefas,
                ),
                taskService: tarefas,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Jan/27 entra em espera: apenas uma chamada enquanto em andamento
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Chip Jan/27 em espera',
          );
          expect(find.text('JANEIRO DE 2027'), findsOneWidget);
          expect(find.text('Cobertura de Programação: 0 de 2'), findsOneWidget);
          expect(
            tarefas.requests,
            [(DateTime(2027, 1, 1), DateTime(2027, 1, 31), true)],
          );

          await _scrollIntoView(
            tester,
            find.text('Calculando capacidade e balanceamento do mês...'),
          );
          expect(
            find.text('Calculando capacidade e balanceamento do mês...'),
            findsOneWidget,
          );
          expect(find.text('Carregar'), findsNothing);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);

          // Novo toque no mesmo mês durante a espera não duplica a consulta
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Re-toque em Jan/27 enquanto em andamento',
          );
          expect(tarefas.requests.length, 1);

          // 2. Mudança para Fev/27 enquanto Jan/27 ainda aguarda
          await _scrollToTop(tester);
          await _tapHitTestable(
            tester,
            find.text('Fev/27'),
            width,
            label: 'Chip Fev/27 durante espera de Jan/27',
          );
          expect(find.text('FEVEREIRO DE 2027'), findsOneWidget);
          expect(find.text('Cobertura de Programação: 0 de 1'), findsOneWidget);
          expect(
            tarefas.requests,
            [
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 2, 1), DateTime(2027, 2, 28), true),
            ],
          );

          final capFev = find.byKey(const Key('capacidade_recolhivel_2027_2'));
          await _scrollIntoView(tester, capFev);
          expect(capFev, findsOneWidget);
          expect(find.text('CONFIABILIDADE ALTA'), findsOneWidget);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);

          // 3. Retorno fora de ordem (sucesso tardio de Jan/27) não corrompe Fev/27
          janCompleterSucessoTardio.complete(const []);
          await tester.pumpAndSettle();
          expect(capFev, findsOneWidget);
          expect(find.text('CONFIABILIDADE ALTA'), findsOneWidget);
          expect(find.byKey(const Key('capacidade_recolhivel_2027_1')), findsNothing);
          expect(find.text('⚠ BAIXA CONFIABILIDADE'), findsNothing);
          expect(tarefas.requests.length, 2);
          await _scrollToTop(tester);
          expect(find.text('FEVEREIRO DE 2027'), findsOneWidget);

          // 4. Retorno fora de ordem (erro tardio de Jan/27) também é descartado sem afetar Fev/27
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Retorno a Jan/27 para segunda espera',
          );
          expect(tarefas.requests.length, 3);
          await _scrollIntoView(
            tester,
            find.text('Calculando capacidade e balanceamento do mês...'),
          );
          expect(
            find.text('Calculando capacidade e balanceamento do mês...'),
            findsOneWidget,
          );

          await _scrollToTop(tester);
          await _tapHitTestable(
            tester,
            find.text('Fev/27'),
            width,
            label: 'Retorno a Fev/27 antes de erro tardio de Jan/27',
          );
          // Fev/27 já está em cache: nenhuma nova consulta é feita
          expect(tarefas.requests.length, 3);

          janCompleterErroTardio.completeError(
            Exception('Erro tardio fora de ordem em Jan/27'),
          );
          await tester.pumpAndSettle();
          expect(find.text('FEVEREIRO DE 2027'), findsOneWidget);
          await _scrollIntoView(tester, capFev);
          expect(capFev, findsOneWidget);
          expect(find.text('CONFIABILIDADE ALTA'), findsOneWidget);
          expect(
            find.text('Não foi possível carregar o balanço de capacidade deste mês.'),
            findsNothing,
          );
          expect(tarefas.requests.length, 3);

          // 5. Nova seleção de Jan/27 após descarte dos retornos tardios carrega normalmente
          await _scrollToTop(tester);
          await _tapHitTestable(
            tester,
            find.text('Jan/27'),
            width,
            label: 'Seleção final limpa de Jan/27',
          );
          expect(find.text('JANEIRO DE 2027'), findsOneWidget);
          expect(find.text('Cobertura de Programação: 0 de 2'), findsOneWidget);
          final capJan = find.byKey(const Key('capacidade_recolhivel_2027_1'));
          await _scrollIntoView(tester, capJan);
          expect(capJan, findsOneWidget);
          expect(find.text('⚠ BAIXA CONFIABILIDADE'), findsOneWidget);
          expect(
            tarefas.requests,
            [
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 2, 1), DateTime(2027, 2, 28), true),
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
              (DateTime(2027, 1, 1), DateTime(2027, 1, 31), true),
            ],
          );
        } finally {
          FlutterError.onError = originalOnError;
        }

        expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
      },
    );

    for (final (width, height, scale) in [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
    ]) {
      testWidgets(
        'Cabeçalho estreito Claro em ${width.toInt()}x${height.toInt()} texto ${(scale * 100).toInt()}% evita quebra intra-palavra, preserva espaço útil da lista e comandos por toque/teclado',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          SharedPreferences.setMockInitialValues({});
          await ThemeService.saveTheme(AppTheme.light);
          await _garantirSupabaseFicticioInicializado();

          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = Size(width, height);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final carteira = _CarteiraFicticia(incluirFevereiro: true);
          final tarefas = _TarefasFicticias();
          final baseTheme = TaskFlowTheme.light();
          final viewErrors = <String>{};

          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final error = details.exceptionAsString();
            if (!error.contains('RenderFlex overflowed') &&
                !error.contains(
                  'ListTile background color or ink splashes may be invisible',
                )) {
              originalOnError?.call(details);
              return;
            }
            viewErrors.add(error.split('\n').first);
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: baseTheme.copyWith(
                  textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
                ),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child!,
                ),
                home: PlanejamentoMacroView(
                  carteiraService: carteira,
                  capacidadeService: CapacidadeService.comServicos(
                    equipeService: _EquipeFicticia(),
                    executorService: _ExecutorFicticio(),
                    taskService: tarefas,
                  ),
                  taskService: tarefas,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Seleciona Janeiro/2027 (recorte mensal da prévia autorizada)
            await _tapHitTestable(
              tester,
              find.text('Jan/27'),
              width,
              label: 'Chip Jan/27 em ${width.toInt()}/${(scale * 100).toInt()}%',
            );

            // 1. Título visual: escala preservada e quebra somente entre palavras
            expect(
              find.byKey(PlanejamentoMacroHeader.compactNarrowLightHeaderKey),
              findsOneWidget,
            );
            final titleFinder = find.byKey(PlanejamentoMacroHeader.titleTextKey);
            _expectWithinViewportWidth(
              tester,
              titleFinder,
              width,
              label: 'Título Planejamento Macro',
            );
            _expectWordsWithoutMidWordBreak(
              tester,
              titleFinder,
              const ['Planejamento', 'Macro'],
              label: 'Título em ${width.toInt()}/${(scale * 100).toInt()}%',
            );
            final visualLines = _countVisualLines(tester, titleFinder);
            expect(
              visualLines,
              lessThanOrEqualTo(2),
              reason:
                  'Título deve ocupar no máximo 2 linhas limpas (encontrou $visualLines)',
            );
            expect(
              MediaQuery.textScalerOf(tester.element(titleFinder)).scale(1.0),
              closeTo(scale, 0.001),
              reason: 'TextScaler ampliado deve ser preservado no título',
            );

            // 2. Espaço útil para a lista e conteúdo mensal visível na primeira dobra
            final headerRect = tester.getRect(find.byType(PlanejamentoMacroHeader));
            final scrollRect =
                tester.getRect(find.byKey(const Key('planejamento_macro_scroll')));
            expect(scrollRect.top, greaterThanOrEqualTo(headerRect.bottom - 0.5));
            if (width == 320.0) {
              expect(headerRect.height, lessThanOrEqualTo(250.0));
              expect(scrollRect.height, greaterThanOrEqualTo(height * 0.50));
            } else {
              expect(headerRect.height, lessThanOrEqualTo(210.0));
              expect(scrollRect.height, greaterThanOrEqualTo(height * 0.65));
            }

            final mesTituloRect = tester.getRect(find.text('JANEIRO DE 2027'));
            final coberturaRect =
                tester.getRect(find.text('Cobertura de Programação: 0 de 2'));
            expect(mesTituloRect.top, greaterThanOrEqualTo(scrollRect.top - 1.0));
            expect(mesTituloRect.bottom, lessThanOrEqualTo(height + 1.0));
            expect(coberturaRect.bottom, lessThanOrEqualTo(height + 1.0));

            // 3. Busca, Parâmetros e Atualizar ao alcance na ordem de interação
            final searchFinder =
                find.byKey(PlanejamentoMacroHeader.narrowSearchFieldKey);
            final paramsFinder =
                find.byKey(PlanejamentoMacroHeader.capacityConfigButtonKey);
            final refreshFinder =
                find.byKey(PlanejamentoMacroHeader.refreshButtonKey);

            _expectWithinViewportWidth(tester, searchFinder, width, label: 'Busca');
            _expectWithinViewportWidth(
              tester,
              paramsFinder,
              width,
              label: 'Parâmetros',
            );
            _expectWithinViewportWidth(
              tester,
              refreshFinder,
              width,
              label: 'Atualizar',
            );
            expect(searchFinder.hitTestable(), findsOneWidget);
            expect(paramsFinder.hitTestable(), findsOneWidget);
            expect(refreshFinder.hitTestable(), findsOneWidget);

            final titleRect = tester.getRect(titleFinder);
            final searchRect = tester.getRect(searchFinder);
            final paramsRect = tester.getRect(paramsFinder);
            final refreshRect = tester.getRect(refreshFinder);
            expect(searchRect.top, greaterThanOrEqualTo(titleRect.bottom - 1.0));
            expect(searchRect.right, lessThanOrEqualTo(paramsRect.left + 1.0));
            expect(paramsRect.right, lessThanOrEqualTo(refreshRect.left + 1.0));

            // 4. Busca por toque/teclado e limpeza preservando o recorte mensal
            await _tapHitTestable(tester, searchFinder, width, label: 'Focar busca');
            await tester.enterText(searchFinder, '900001');
            await tester.testTextInput.receiveAction(TextInputAction.search);
            await tester.pumpAndSettle();
            expect(carteira.chamadas.last.filtro?.buscaTexto, '900001');
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);

            final clearFinder =
                find.byKey(PlanejamentoMacroHeader.clearSearchButtonKey);
            await _tapHitTestable(tester, clearFinder, width, label: 'Limpar busca');
            expect(carteira.chamadas.last.filtro?.buscaTexto, '');
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);

            // 5. Navegação por teclado (Busca -> Parâmetros -> Atualizar) e acionamento
            await _tapHitTestable(
              tester,
              searchFinder,
              width,
              label: 'Re-focar busca vazia para teclado',
            );
            expect(_temFoco(tester, searchFinder), isTrue);

            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              _temFoco(tester, paramsFinder),
              isTrue,
              reason: 'Tab após busca deve focar Parâmetros',
            );

            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              _temFoco(tester, refreshFinder),
              isTrue,
              reason: 'Tab após Parâmetros deve focar Atualizar',
            );

            final chamadasAntesEnter = carteira.chamadas.length;
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(carteira.chamadas.length, chamadasAntesEnter + 1);
            expect(carteira.chamadas.last.forcarAtualizacao, isTrue);
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);

            final chamadasAntesToque = carteira.chamadas.length;
            await _tapHitTestable(
              tester,
              refreshFinder,
              width,
              label: 'Toque em Atualizar',
            );
            expect(carteira.chamadas.length, chamadasAntesToque + 1);
            expect(carteira.chamadas.last.forcarAtualizacao, isTrue);
            expect(carteira.chamadas.last.filtro?.mes, 1);
            expect(carteira.chamadas.last.filtro?.ano, 2027);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(viewErrors, isEmpty, reason: viewErrors.join('\n'));
        },
      );

      testWidgets(
        'PlanejamentoMacroHeader em ${width.toInt()}x${height.toInt()} texto ${(scale * 100).toInt()}% aciona busca, limpar, parâmetros e atualizar por toque e teclado',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = Size(width, height);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final controller = TextEditingController();
          addTearDown(controller.dispose);
          final submitted = <String>[];
          var clearedCount = 0;
          var configCount = 0;
          var refreshCount = 0;
          final baseTheme = TaskFlowTheme.light();
          final errors = <String>{};

          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final error = details.exceptionAsString();
            if (error.contains('RenderFlex overflowed')) {
              errors.add(error.split('\n').first);
              return;
            }
            originalOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: baseTheme.copyWith(
                  textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
                ),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child!,
                ),
                home: Scaffold(
                  body: Column(
                    children: [
                      PlanejamentoMacroHeader(
                        searchController: controller,
                        appTheme: AppTheme.light,
                        onSearchSubmitted: submitted.add,
                        onSearchCleared: () => clearedCount++,
                        onOpenCapacityConfig: () => configCount++,
                        onRefresh: () => refreshCount++,
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final titleFinder = find.byKey(PlanejamentoMacroHeader.titleTextKey);
            final searchFinder =
                find.byKey(PlanejamentoMacroHeader.narrowSearchFieldKey);
            final paramsFinder =
                find.byKey(PlanejamentoMacroHeader.capacityConfigButtonKey);
            final refreshFinder =
                find.byKey(PlanejamentoMacroHeader.refreshButtonKey);

            _expectWordsWithoutMidWordBreak(
              tester,
              titleFinder,
              const ['Planejamento', 'Macro'],
              label: 'Header isolado ${width.toInt()}/${(scale * 100).toInt()}%',
            );

            // Toque em Parâmetros e Atualizar
            await _tapHitTestable(tester, paramsFinder, width, label: 'Toque Parâmetros');
            expect(configCount, 1);
            await _tapHitTestable(tester, refreshFinder, width, label: 'Toque Atualizar');
            expect(refreshCount, 1);

            // Toque + teclado na Busca e limpeza por teclado (Tab -> Limpar -> Enter)
            await _tapHitTestable(tester, searchFinder, width, label: 'Toque Busca');
            await tester.enterText(searchFinder, '900001');
            await tester.testTextInput.receiveAction(TextInputAction.search);
            await tester.pumpAndSettle();
            expect(submitted, ['900001']);

            final clearFinder =
                find.byKey(PlanejamentoMacroHeader.clearSearchButtonKey);
            _expectWithinViewportWidth(tester, clearFinder, width, label: 'Limpar busca');
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(_temFoco(tester, clearFinder), isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(clearedCount, 1);
            expect(controller.text, isEmpty);

            // Teclado em ordem de interação: Busca -> Parâmetros (Enter) -> Atualizar (Enter)
            await _tapHitTestable(tester, searchFinder, width, label: 'Focar busca vazia');
            expect(_temFoco(tester, searchFinder), isTrue);

            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(_temFoco(tester, paramsFinder), isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(configCount, 2);

            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(_temFoco(tester, refreshFinder), isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(refreshCount, 2);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: errors.join('\n'));
        },
      );
    }
  });
}
