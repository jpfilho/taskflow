import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/supabase_apoios_gateway_repository.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_tipo.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/tipo_apoio_list_view.dart';

class _ViewportSpec {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportSpec({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const List<_ViewportSpec> _allViewports = [
  _ViewportSpec(label: '320x640/200%', size: Size(320, 640), textScale: 2.0),
  _ViewportSpec(label: '390x844/160%', size: Size(390, 844), textScale: 1.6),
  _ViewportSpec(label: '768x900/160%', size: Size(768, 900), textScale: 1.6),
  _ViewportSpec(label: '1440x900/100%', size: Size(1440, 900), textScale: 1.0),
];

const List<_ViewportSpec> _wideParityViewports = [
  _ViewportSpec(label: '768x900/160%', size: Size(768, 900), textScale: 1.6),
  _ViewportSpec(label: '1440x900/100%', size: Size(1440, 900), textScale: 1.0),
];

/// Fixtures locais determinísticas reutilizadas em todos os temas e dimensões
/// para comparação Antes x Depois com os mesmos dados fictícios.
List<TaskApoioTipo> _buildFixtureTipos() {
  return const [
    TaskApoioTipo(
      id: 'tipo-1',
      codigo: 'APOIO_TECNICO',
      nome: 'Apoio Técnico Especializado',
      descricao: 'Suporte técnico de campo para manobras programadas.',
      ordem: 10,
      ativo: true,
    ),
    TaskApoioTipo(
      id: 'tipo-2',
      codigo: 'FROTA_VEICULOS',
      nome: 'Frota e Veículos Pesados',
      descricao: 'Alocação de caminhão munck e viaturas de apoio.',
      ordem: 20,
      ativo: true,
    ),
    TaskApoioTipo(
      id: 'tipo-3',
      codigo: 'MANUTENCAO_SUBESTACAO',
      nome: 'Manutenção de Subestação',
      descricao: 'Equipe de proteção e ensaios elétricos em subestações.',
      ordem: 30,
      ativo: false,
    ),
    TaskApoioTipo(
      id: 'tipo-4',
      codigo: 'LOGISTICA_CAMPO_EXTERNO',
      nome: 'Logística de Campo Externo',
      descricao: 'Transporte de materiais críticos para frentes remotas.',
      ordem: 40,
      ativo: true,
    ),
  ];
}

/// Repositório em memória compatível com [SupabaseApoiosGatewayRepository],
/// sem I/O de rede, banco ou sessão.
class _InMemoryApoiosTiposRepository implements SupabaseApoiosGatewayRepository {
  final List<TaskApoioTipo> _items;
  Completer<List<TaskApoioTipo>>? pendingLoad;
  String? nextLoadError;
  String? nextMutationError;

  int loadCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  int _seq = 100;

  _InMemoryApoiosTiposRepository({
    List<TaskApoioTipo>? initialItems,
    this.pendingLoad,
    this.nextLoadError,
    this.nextMutationError,
  }) : _items = List<TaskApoioTipo>.from(initialItems ?? _buildFixtureTipos());

  List<TaskApoioTipo> get items => List<TaskApoioTipo>.unmodifiable(_items);

  @override
  Future<List<TaskApoioTipo>> listarTodosTipos() async {
    loadCalls++;
    final pending = pendingLoad;
    if (pending != null) {
      pendingLoad = null;
      return pending.future;
    }
    final err = nextLoadError;
    if (err != null) {
      nextLoadError = null;
      throw Exception(err);
    }
    return List<TaskApoioTipo>.from(_items);
  }

  @override
  Future<TaskApoioTipo> criarTipoApoio({
    required String codigo,
    required String nome,
    String? descricao,
    int ordem = 0,
    bool ativo = true,
  }) async {
    createCalls++;
    final err = nextMutationError;
    if (err != null) {
      nextMutationError = null;
      throw Exception(err);
    }
    final created = TaskApoioTipo(
      id: 'tipo-${++_seq}',
      codigo: codigo,
      nome: nome,
      descricao: (descricao == null || descricao.isEmpty) ? null : descricao,
      ordem: ordem,
      ativo: ativo,
    );
    _items.add(created);
    return created;
  }

  @override
  Future<TaskApoioTipo> atualizarTipoApoio(
    String id, {
    String? codigo,
    String? nome,
    String? descricao,
    int? ordem,
    bool? ativo,
  }) async {
    updateCalls++;
    final err = nextMutationError;
    if (err != null) {
      nextMutationError = null;
      throw Exception(err);
    }
    final idx = _items.indexWhere((t) => t.id == id);
    if (idx < 0) {
      throw Exception('Tipo de apoio não encontrado: $id');
    }
    final current = _items[idx];
    final updated = current.copyWith(
      codigo: codigo ?? current.codigo,
      nome: nome ?? current.nome,
      descricao: descricao ?? current.descricao,
      ordem: ordem ?? current.ordem,
      ativo: ativo ?? current.ativo,
    );
    _items[idx] = updated;
    return updated;
  }

  @override
  Future<void> excluirTipoApoio(String id) async {
    deleteCalls++;
    final err = nextMutationError;
    if (err != null) {
      nextMutationError = null;
      throw Exception(err);
    }
    _items.removeWhere((t) => t.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpView(
  WidgetTester tester, {
  required ThemeData theme,
  required _InMemoryApoiosTiposRepository repository,
  required _ViewportSpec viewport,
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = viewport.size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(viewport.textScale),
        ),
        child: child!,
      ),
      home: TipoApoioListView(
        key: ValueKey<Object>(repository),
        repository: repository,
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Finder _cardFor(String nome) => find.ancestor(
  of: find.text(nome),
  matching: find.byType(TFCard),
);

Finder _listScrollable() => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

Finder _dialogFieldAt(int index) => find
    .descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    )
    .at(index);

void main() {
  group('Tema Claro — leitura, comandos e identidade nas 4 dimensões', () {
    for (final viewport in _allViewports) {
      testWidgets(
        'renderiza nome, código, comandos e identidade navy sem overflow em ${viewport.label}',
        (tester) async {
          final repo = _InMemoryApoiosTiposRepository();
          await _pumpView(
            tester,
            theme: TaskFlowTheme.light(),
            repository: repo,
            viewport: viewport,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Tipos de Apoio'), findsOneWidget);
          expect(find.byTooltip('Atualizar'), findsOneWidget);
          expect(find.text('Novo Tipo'), findsOneWidget);
          expect(find.text('Apenas ativos'), findsOneWidget);
          expect(find.byType(TextField), findsOneWidget);

          // Preserva identidade navy na AppBar do tema Claro.
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

          // Verifica que os comandos principais permanecem dentro da largura do viewport.
          final refreshRect = tester.getRect(find.byTooltip('Atualizar'));
          final novoTipoRect = tester.getRect(find.text('Novo Tipo'));
          final chipRect = tester.getRect(find.text('Apenas ativos'));
          expect(refreshRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(novoTipoRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(chipRect.right, lessThanOrEqualTo(viewport.size.width));

          // Primeiro card visível acima da dobra com nome, código e ações legíveis.
          final primeiro = _buildFixtureTipos().first;
          expect(find.text(primeiro.nome), findsOneWidget);
          expect(find.text(primeiro.codigo), findsOneWidget);

          final nomeRect = tester.getRect(find.text(primeiro.nome));
          final codigoRect = tester.getRect(find.text(primeiro.codigo));
          expect(nomeRect.left, greaterThanOrEqualTo(0));
          expect(nomeRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(codigoRect.left, greaterThanOrEqualTo(0));
          expect(codigoRect.right, lessThanOrEqualTo(viewport.size.width));

          // Em 320 e 390 px, o nome do tipo não fica esmagado pelos botões de ação.
          if (viewport.size.width <= 390) {
            expect(nomeRect.width, greaterThanOrEqualTo(150));
          }

          final card = _cardFor(primeiro.nome);
          final toggleBtn = find.descendant(
            of: card,
            matching: find.byTooltip('Inativar'),
          );
          final editBtn = find.descendant(
            of: card,
            matching: find.byTooltip('Editar'),
          );
          final deleteBtn = find.descendant(
            of: card,
            matching: find.byTooltip('Excluir'),
          );
          expect(toggleBtn, findsOneWidget);
          expect(editBtn, findsOneWidget);
          expect(deleteBtn, findsOneWidget);
          expect(
            tester.getRect(deleteBtn).right,
            lessThanOrEqualTo(viewport.size.width),
          );

          // Garante leitura do tipo com código longo (LOGISTICA_CAMPO_EXTERNO).
          await tester.scrollUntilVisible(
            find.text('LOGISTICA_CAMPO_EXTERNO'),
            180,
            scrollable: _listScrollable(),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Logística de Campo Externo'), findsOneWidget);
          expect(find.text('LOGISTICA_CAMPO_EXTERNO'), findsOneWidget);
          final longCodeRect = tester.getRect(
            find.text('LOGISTICA_CAMPO_EXTERNO'),
          );
          expect(longCodeRect.right, lessThanOrEqualTo(viewport.size.width));
        },
      );
    }
  });

  group('Tema Claro — estados carregamento, vazio, erro e recuperação nas 4 dimensões', () {
    for (final viewport in _allViewports) {
      testWidgets(
        'valida carregamento, erro com retry, vazio e sucesso em ${viewport.label}',
        (tester) async {
          // 1. Carregamento -> Sucesso
          final completer = Completer<List<TaskApoioTipo>>();
          final repoLoading = _InMemoryApoiosTiposRepository(
            pendingLoad: completer,
          );
          await _pumpView(
            tester,
            theme: TaskFlowTheme.light(),
            repository: repoLoading,
            viewport: viewport,
            settle: false,
          );
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);

          completer.complete(_buildFixtureTipos());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.text('Apoio Técnico Especializado'), findsOneWidget);

          // 2. Erro -> Tentar novamente -> Sucesso
          final repoErro = _InMemoryApoiosTiposRepository(
            nextLoadError: 'Falha de comunicação com o catálogo de apoios.',
          );
          await _pumpView(
            tester,
            theme: TaskFlowTheme.light(),
            repository: repoErro,
            viewport: viewport,
          );

          expect(tester.takeException(), isNull);
          expect(
            find.text('Falha de comunicação com o catálogo de apoios.'),
            findsOneWidget,
          );
          final retryTarget = find.text('Tentar novamente');
          expect(retryTarget, findsOneWidget);

          final retryScrollable = find.ancestor(
            of: retryTarget,
            matching: find.byType(Scrollable),
          );
          expect(retryScrollable, findsOneWidget);

          for (
            var attempt = 0;
            attempt < 10 && retryTarget.hitTestable().evaluate().isEmpty;
            attempt++
          ) {
            await tester.drag(retryScrollable, const Offset(0, -120));
            await tester.pumpAndSettle();
          }
          expect(retryTarget.hitTestable(), findsOneWidget);

          await tester.tap(retryTarget.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(repoErro.loadCalls, 2);
          expect(find.text('Apoio Técnico Especializado'), findsOneWidget);

          // 3. Estado vazio
          final repoVazio = _InMemoryApoiosTiposRepository(initialItems: const []);
          await _pumpView(
            tester,
            theme: TaskFlowTheme.light(),
            repository: repoVazio,
            viewport: viewport,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Nenhum tipo de apoio encontrado.'), findsOneWidget);
        },
      );
    }
  });

  group('Tema Claro — fluxos completos e ciclo de vida dos controladores', () {
    testWidgets(
      'preserva busca, limpeza de busca e filtro Apenas ativos em 320x640/200%',
      (tester) async {
        final repo = _InMemoryApoiosTiposRepository();
        await _pumpView(
          tester,
          theme: TaskFlowTheme.light(),
          repository: repo,
          viewport: _allViewports[0],
        );

        // Filtro por código
        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'FROTA_VEICULOS');
        await tester.pumpAndSettle();
        expect(find.text('Frota e Veículos Pesados'), findsOneWidget);
        expect(find.text('Apoio Técnico Especializado'), findsNothing);

        // Filtro sem correspondência -> estado vazio
        await tester.enterText(searchField, 'INEXISTENTE_XYZ');
        await tester.pumpAndSettle();
        expect(find.text('Nenhum tipo de apoio encontrado.'), findsOneWidget);

        // Limpa busca pelo ícone clear
        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();
        expect(find.text('Apoio Técnico Especializado'), findsOneWidget);

        // Filtro "Apenas ativos" oculta item inativo
        await tester.tap(find.text('Apenas ativos'));
        await tester.pumpAndSettle();
        expect(find.text('Manutenção de Subestação'), findsNothing);

        // Desmarca "Apenas ativos" e busca pelo item inativo para confirmar retorno
        await tester.tap(find.text('Apenas ativos'));
        await tester.pumpAndSettle();
        await tester.enterText(searchField, 'MANUTENCAO_SUBESTACAO');
        await tester.pumpAndSettle();
        expect(find.text('Manutenção de Subestação'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    for (final viewport in _allViewports) {
      testWidgets(
        'cria tipo mantendo campo focado ao salvar e cancela sem descartar controladores antes da transição em ${viewport.label}',
        (tester) async {
          final repo = _InMemoryApoiosTiposRepository();
          await _pumpView(
            tester,
            theme: TaskFlowTheme.light(),
            repository: repo,
            viewport: viewport,
          );

          // 1. Abrir diálogo, focar campo e cancelar mantendo foco ativo
          await tester.tap(find.text('Novo Tipo'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Novo Tipo de Apoio'), findsOneWidget);

          await tester.tap(_dialogFieldAt(0));
          await tester.pump();
          await tester.enterText(_dialogFieldAt(0), 'Rascunho Cancelado');
          await tester.pump();
          expect(FocusManager.instance.primaryFocus, isNotNull);

          await tester.tap(find.text('Cancelar'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(repo.createCalls, 0);
          expect(find.text('Rascunho Cancelado'), findsNothing);

          // 2. Abrir diálogo novamente, validar campos obrigatórios e salvar com campo focado
          await tester.tap(find.text('Novo Tipo'));
          await tester.pumpAndSettle();

          // Validação de campos obrigatórios
          await tester.tap(find.text('Salvar'));
          await tester.pumpAndSettle();
          expect(find.text('Informe o nome do tipo de apoio'), findsOneWidget);
          expect(find.text('Informe o código identificador'), findsOneWidget);

          // Preenche Nome (gera código automático) e mantém Descrição focada ao salvar
          await tester.ensureVisible(_dialogFieldAt(0));
          await tester.pumpAndSettle();
          await tester.enterText(_dialogFieldAt(0), 'Apoio Ambiental');
          await tester.pump();

          await tester.ensureVisible(_dialogFieldAt(2));
          await tester.pumpAndSettle();
          await tester.tap(_dialogFieldAt(2));
          await tester.pump();
          await tester.enterText(
            _dialogFieldAt(2),
            'Acompanhamento ambiental em campo.',
          );
          await tester.pump();
          expect(FocusManager.instance.primaryFocus, isNotNull);

          // Salva com o campo de descrição ainda focado e avança frame a frame pela transição
          await tester.tap(find.text('Salvar'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 40));
          await tester.pump(const Duration(milliseconds: 80));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(repo.createCalls, 1);
          expect(
            repo.items.any(
              (t) => t.nome == 'Apoio Ambiental' && t.codigo == 'APOIO_AMBIENTAL',
            ),
            isTrue,
          );

          await tester.scrollUntilVisible(
            find.text('APOIO_AMBIENTAL'),
            180,
            scrollable: _listScrollable(),
          );
          await tester.pumpAndSettle();
          expect(find.text('Apoio Ambiental'), findsOneWidget);
          expect(find.text('APOIO_AMBIENTAL'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'preserva edição com campo focado ao salvar, ativação/inativação e confirmação/cancelamento de exclusão em 390x844/160%',
      (tester) async {
        final repo = _InMemoryApoiosTiposRepository();
        await _pumpView(
          tester,
          theme: TaskFlowTheme.light(),
          repository: repo,
          viewport: _allViewports[1], // 390x844/160%
        );

        // 1. Edição com campo focado ao salvar
        final primeiroCard = _cardFor('Apoio Técnico Especializado');
        final editarBtn = find.descendant(
          of: primeiroCard,
          matching: find.byTooltip('Editar'),
        );
        await tester.ensureVisible(editarBtn);
        await tester.pumpAndSettle();
        await tester.tap(editarBtn);
        await tester.pumpAndSettle();
        expect(find.text('Editar Tipo de Apoio'), findsOneWidget);

        await tester.tap(_dialogFieldAt(0));
        await tester.pump();
        await tester.enterText(_dialogFieldAt(0), 'Apoio Técnico Revisado');
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, isNotNull);

        await tester.tap(find.text('Salvar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(repo.updateCalls, 1);
        expect(find.text('Apoio Técnico Revisado'), findsOneWidget);

        // 2. Inativar e reativar item
        final inativarBtn = find.descendant(
          of: _cardFor('Apoio Técnico Revisado'),
          matching: find.byTooltip('Inativar'),
        );
        await tester.ensureVisible(inativarBtn);
        await tester.pumpAndSettle();
        await tester.tap(inativarBtn);
        await tester.pumpAndSettle();
        expect(
          repo.items.firstWhere((t) => t.id == 'tipo-1').ativo,
          isFalse,
        );
        final ativarBtn = find.descendant(
          of: _cardFor('Apoio Técnico Revisado'),
          matching: find.byTooltip('Ativar'),
        );
        expect(ativarBtn, findsOneWidget);

        await tester.ensureVisible(ativarBtn);
        await tester.pumpAndSettle();
        await tester.tap(ativarBtn);
        await tester.pumpAndSettle();
        expect(
          repo.items.firstWhere((t) => t.id == 'tipo-1').ativo,
          isTrue,
        );

        // 3. Exclusão: cancelar mantém o item
        final excluirBtn = find.descendant(
          of: _cardFor('Apoio Técnico Revisado'),
          matching: find.byTooltip('Excluir'),
        );
        await tester.ensureVisible(excluirBtn);
        await tester.pumpAndSettle();
        await tester.tap(excluirBtn);
        await tester.pumpAndSettle();
        expect(find.text('Excluir Tipo de Apoio'), findsOneWidget);
        expect(
          find.textContaining('Deseja excluir "Apoio Técnico Revisado"?'),
          findsOneWidget,
        );

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(repo.deleteCalls, 0);
        expect(find.text('Apoio Técnico Revisado'), findsOneWidget);

        // 4. Exclusão: confirmar remove o item
        await tester.ensureVisible(excluirBtn);
        await tester.pumpAndSettle();
        await tester.tap(excluirBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(repo.deleteCalls, 1);
        expect(find.text('Apoio Técnico Revisado'), findsNothing);
        expect(repo.items.any((t) => t.id == 'tipo-1'), isFalse);
      },
    );

    testWidgets(
      'exibe SnackBar quando salvar falha no repositório e preserva diálogo aberto',
      (tester) async {
        final repo = _InMemoryApoiosTiposRepository(
          nextMutationError: 'Código já cadastrado no catálogo.',
        );
        await _pumpView(
          tester,
          theme: TaskFlowTheme.light(),
          repository: repo,
          viewport: _allViewports[0],
        );

        await tester.tap(find.text('Novo Tipo'));
        await tester.pumpAndSettle();

        await tester.enterText(_dialogFieldAt(0), 'Duplicado');
        await tester.pump();
        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Código já cadastrado no catálogo.'), findsOneWidget);
        expect(find.text('Novo Tipo de Apoio'), findsOneWidget);

        // Segunda tentativa sem erro conclui e fecha normalmente com campo focado
        await tester.tap(_dialogFieldAt(0));
        await tester.pump();
        await tester.tap(find.text('Salvar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Novo Tipo de Apoio'), findsNothing);
        expect(repo.items.any((t) => t.nome == 'Duplicado'), isTrue);
      },
    );
  });

  group('Paridade Escuro e AXIA — mesmas fixtures e fluxos sem alterar estética dos outros temas', () {
    final parityThemes = <({
      String name,
      ThemeData theme,
      Color expectedBackground,
      Color expectedAppBar,
    })>[
      (
        name: 'Escuro',
        theme: TaskFlowTheme.dark(),
        expectedBackground: TFSemanticColors.dark().background,
        expectedAppBar: const Color(0xFF0D1B2A),
      ),
      (
        name: 'AXIA',
        theme: TaskFlowTheme.axia(),
        expectedBackground: TFPrimitiveColors.axiaOffWhite,
        expectedAppBar: TFPrimitiveColors.axiaNavy,
      ),
    ];

    for (final themeCase in parityThemes) {
      for (final viewport in _wideParityViewports) {
        testWidgets(
          '${themeCase.name} preserva estrutura original, tokens e cadastro com campo focado em ${viewport.label}',
          (tester) async {
            final repo = _InMemoryApoiosTiposRepository();
            await _pumpView(
              tester,
              theme: themeCase.theme,
              repository: repo,
              viewport: viewport,
            );

            expect(tester.takeException(), isNull);
            final ctx = tester.element(find.byType(TipoApoioListView));
            expect(
              Theme.of(ctx).scaffoldBackgroundColor,
              themeCase.expectedBackground,
            );
            expect(
              Theme.of(ctx).appBarTheme.backgroundColor,
              themeCase.expectedAppBar,
            );

            // Escuro e AXIA preservam layout original (código via TFStatusBadge e Novo Tipo na AppBar).
            expect(
              find.descendant(
                of: find.byType(AppBar),
                matching: find.text('Novo Tipo'),
              ),
              findsOneWidget,
            );
            expect(
              find.byWidgetPredicate(
                (w) => w is TFStatusBadge && w.label == 'APOIO_TECNICO',
              ),
              findsOneWidget,
            );

            // Busca e filtro preservados
            await tester.enterText(find.byType(TextField), 'FROTA_VEICULOS');
            await tester.pumpAndSettle();
            expect(find.text('Frota e Veículos Pesados'), findsOneWidget);
            expect(find.text('Apoio Técnico Especializado'), findsNothing);

            await tester.tap(find.byIcon(Icons.clear));
            await tester.pumpAndSettle();

            await tester.tap(find.text('Apenas ativos'));
            await tester.pumpAndSettle();
            expect(find.text('Manutenção de Subestação'), findsNothing);

            await tester.tap(find.text('Apenas ativos'));
            await tester.pumpAndSettle();

            // Cadastro com campo focado ao salvar (sem erro de controller descartado)
            await tester.tap(find.text('Novo Tipo'));
            await tester.pumpAndSettle();
            await tester.tap(_dialogFieldAt(0));
            await tester.pump();
            await tester.enterText(_dialogFieldAt(0), 'Suporte Operacional');
            await tester.pump();
            expect(FocusManager.instance.primaryFocus, isNotNull);

            await tester.tap(find.text('Salvar'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 60));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(
              repo.items.any((t) => t.codigo == 'SUPORTE_OPERACIONAL'),
              isTrue,
            );

            // Ativação/inativação e confirmação de exclusão preservadas
            final card = _cardFor('Apoio Técnico Especializado');
            await tester.tap(
              find.descendant(of: card, matching: find.byTooltip('Inativar')),
            );
            await tester.pumpAndSettle();
            expect(
              repo.items.firstWhere((t) => t.id == 'tipo-1').ativo,
              isFalse,
            );

            await tester.tap(
              find.descendant(
                of: _cardFor('Apoio Técnico Especializado'),
                matching: find.byTooltip('Excluir'),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(FilledButton, 'Excluir'));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(repo.items.any((t) => t.id == 'tipo-1'), isFalse);
          },
        );
      }

      testWidgets(
        '${themeCase.name} preserva estados de carregamento, erro e vazio',
        (tester) async {
          final completer = Completer<List<TaskApoioTipo>>();
          final repoLoading = _InMemoryApoiosTiposRepository(
            pendingLoad: completer,
          );
          await _pumpView(
            tester,
            theme: themeCase.theme,
            repository: repoLoading,
            viewport: _wideParityViewports.last,
            settle: false,
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          completer.complete(_buildFixtureTipos());
          await tester.pumpAndSettle();

          final repoErro = _InMemoryApoiosTiposRepository(
            nextLoadError: 'Erro simulado de rede.',
          );
          await _pumpView(
            tester,
            theme: themeCase.theme,
            repository: repoErro,
            viewport: _wideParityViewports.last,
          );
          expect(find.text('Erro simulado de rede.'), findsOneWidget);
          expect(find.text('Tentar novamente'), findsOneWidget);

          final repoVazio = _InMemoryApoiosTiposRepository(
            initialItems: const [],
          );
          await _pumpView(
            tester,
            theme: themeCase.theme,
            repository: repoVazio,
            viewport: _wideParityViewports.last,
          );
          expect(find.text('Nenhum tipo de apoio encontrado.'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
