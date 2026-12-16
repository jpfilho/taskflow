import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/models/carteira_manutencao_models.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/services/carteira_service.dart';
import 'package:task2026/services/divisao_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_grupo_service.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/nota_sap_tag_service.dart';
import 'package:task2026/services/regional_service.dart';
import 'package:task2026/services/segmento_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_tag_selector_dialog.dart';
import 'package:task2026/widgets/nota_workspace/nota_tags_admin_dialog.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_discussion_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_grupos_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_materials_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_overview_tab.dart';
import 'package:task2026/widgets/previsao_dialog.dart';

class _FakeRealtimeChannel extends Fake implements RealtimeChannel {}

class _FakeTagService extends Fake implements NotaSapTagService {
  Future<List<NotaSapTag>> Function(String notaSapId)? onListarTagsDaNota;
  Future<List<NotaSapTag>> Function(Usuario usuario)? onListarCatalogoDisponivel;
  Future<List<NotaSapTag>> Function(Usuario usuario)?
      onListarCatalogoCompletoAdmin;
  Future<int> Function(String tagId)? onContarNotasComTag;
  Future<NotaSapTag> Function(NotaSapTag tag, Usuario usuario)?
      onSalvarTagCatalogo;
  Future<void> Function(String tagId, Usuario usuario)? onDesativarTagCatalogo;
  Future<void> Function(String tagId, Usuario usuario)? onReativarTagCatalogo;

  @override
  Future<List<NotaSapTag>> listarTagsDaNota(String notaSapId) async {
    if (onListarTagsDaNota != null) {
      return onListarTagsDaNota!(notaSapId);
    }
    return const [];
  }

  @override
  Future<List<NotaSapTag>> listarCatalogoDisponivel({
    required Usuario usuario,
  }) async {
    if (onListarCatalogoDisponivel != null) {
      return onListarCatalogoDisponivel!(usuario);
    }
    return const [];
  }

  @override
  Future<List<NotaSapTag>> listarCatalogoCompletoAdmin({
    required Usuario usuario,
  }) async {
    if (onListarCatalogoCompletoAdmin != null) {
      return onListarCatalogoCompletoAdmin!(usuario);
    }
    return const [];
  }

  @override
  Future<int> contarNotasComTag(String tagId) async {
    if (onContarNotasComTag != null) {
      return onContarNotasComTag!(tagId);
    }
    return 0;
  }

  @override
  Future<NotaSapTag> salvarTagCatalogo({
    required NotaSapTag tag,
    required Usuario usuario,
  }) async {
    if (onSalvarTagCatalogo != null) {
      return onSalvarTagCatalogo!(tag, usuario);
    }
    return tag.copyWith(id: tag.id ?? 'tag-salva-1');
  }

  @override
  Future<void> desativarTagCatalogo({
    required String tagId,
    required Usuario usuario,
  }) async {
    if (onDesativarTagCatalogo != null) {
      await onDesativarTagCatalogo!(tagId, usuario);
    }
  }

  @override
  Future<void> reativarTagCatalogo({
    required String tagId,
    required Usuario usuario,
  }) async {
    if (onReativarTagCatalogo != null) {
      await onReativarTagCatalogo!(tagId, usuario);
    }
  }
}

class _FakeAnaliseService extends Fake implements NotaSapAnaliseService {
  Future<List<NotaSapMaterial>> Function(String notaSapId)? onListarMateriais;
  Future<NotaSapMaterial> Function(NotaSapMaterial material)?
      onAdicionarMaterial;
  Future<List<NotaSapComentario>> Function(String notaSapId)?
      onListarComentarios;
  Future<NotaSapComentario> Function(
    String notaSapId,
    String usuarioId,
    String? usuarioNome,
    String mensagem,
    String? replyToId,
  )? onAdicionarComentario;
  Future<NotaSapComentario> Function(String comentarioId, String mensagem)?
      onEditarComentario;

  int assinarCalls = 0;
  final List<String> canceladas = [];

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaSapId) async {
    if (onListarMateriais != null) {
      return onListarMateriais!(notaSapId);
    }
    return const [];
  }

  @override
  Future<NotaSapMaterial> adicionarMaterial(NotaSapMaterial material) async {
    if (onAdicionarMaterial != null) {
      return onAdicionarMaterial!(material);
    }
    return material;
  }

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaSapId) async {
    if (onListarComentarios != null) {
      return onListarComentarios!(notaSapId);
    }
    return const [];
  }

  @override
  Future<NotaSapComentario> adicionarComentario({
    required String notaSapId,
    required String usuarioId,
    String? usuarioNome,
    required String mensagem,
    NotaComentarioTipo tipo = NotaComentarioTipo.texto,
    String? replyToId,
  }) async {
    if (onAdicionarComentario != null) {
      return onAdicionarComentario!(
        notaSapId,
        usuarioId,
        usuarioNome,
        mensagem,
        replyToId,
      );
    }
    return NotaSapComentario(
      id: 'com-novo',
      notaSapId: notaSapId,
      usuarioId: usuarioId,
      usuarioNome: usuarioNome,
      mensagem: mensagem,
      replyToId: replyToId,
      createdAt: DateTime(2026, 12, 15, 10, 0),
    );
  }

  @override
  Future<NotaSapComentario> editarComentario(
    String comentarioId,
    String novaMensagem,
  ) async {
    if (onEditarComentario != null) {
      return onEditarComentario!(comentarioId, novaMensagem);
    }
    return NotaSapComentario(
      id: comentarioId,
      notaSapId: 'nota-1',
      usuarioId: 'user-1',
      usuarioNome: 'Ana',
      mensagem: novaMensagem,
      createdAt: DateTime(2026, 12, 15, 10, 0),
      updatedAt: DateTime(2026, 12, 15, 10, 5),
    );
  }

  @override
  RealtimeChannel assinarComentarios({
    required String notaSapId,
    required void Function(NotaSapComentario) onNovoComentario,
    void Function(NotaSapComentario)? onAtualizacao,
    void Function(String id)? onExclusao,
  }) {
    assinarCalls++;
    return _FakeRealtimeChannel();
  }

  @override
  void cancelarAssinaturaComentarios(String notaSapId) {
    canceladas.add(notaSapId);
  }
}

class _FakeGrupoService extends Fake implements NotaSapGrupoService {
  Future<NotaSapGrupo?> Function(String notaSapId)? onBuscarGrupoAtivoDaNota;
  Future<List<NotaSapGrupoItem>> Function(String grupoId)? onBuscarNotasDoGrupo;
  Future<NotaSapGrupo> Function({
    required String grupoId,
    int? mes,
    int? ano,
    String? motivo,
    String? usuarioId,
    String? usuarioNome,
  })? onAlterarPrevisao;

  @override
  Future<NotaSapGrupo?> buscarGrupoAtivoDaNota(String notaSapId) async {
    if (onBuscarGrupoAtivoDaNota != null) {
      return onBuscarGrupoAtivoDaNota!(notaSapId);
    }
    return null;
  }

  @override
  Future<List<NotaSapGrupoItem>> buscarNotasDoGrupo(String grupoId) async {
    if (onBuscarNotasDoGrupo != null) {
      return onBuscarNotasDoGrupo!(grupoId);
    }
    return const [];
  }

  @override
  Future<NotaSapGrupo> alterarPrevisao({
    required String grupoId,
    int? mes,
    int? ano,
    String? motivo,
    String? usuarioId,
    String? usuarioNome,
  }) async {
    if (onAlterarPrevisao != null) {
      return onAlterarPrevisao!(
        grupoId: grupoId,
        mes: mes,
        ano: ano,
        motivo: motivo,
        usuarioId: usuarioId,
        usuarioNome: usuarioNome,
      );
    }
    return NotaSapGrupo(id: grupoId, nome: 'Grupo Teste');
  }
}

class _FakeNotaSapService extends Fake implements NotaSAPService {}

class _FakeRegionalService extends Fake implements RegionalService {
  _FakeRegionalService(this.lista);
  final List<Regional> lista;

  @override
  Future<List<Regional>> getAllRegionais() async => lista;
}

class _FakeDivisaoService extends Fake implements DivisaoService {
  _FakeDivisaoService(this.lista);
  final List<Divisao> lista;

  @override
  Future<List<Divisao>> getAllDivisoes() async => lista;
}

class _FakeSegmentoService extends Fake implements SegmentoService {
  _FakeSegmentoService(this.lista);
  final List<Segmento> lista;

  @override
  Future<List<Segmento>> getAllSegmentos() async => lista;
}

class _FakeCarteiraService extends Fake implements CarteiraService {
  Future<List<HistoricoPrevisaoNota>> Function(String notaSapId)?
      onObterHistorico;
  Future<bool> Function()? onAtribuirIndividual;
  Future<String?> Function()? onAtribuirLote;

  @override
  Future<List<HistoricoPrevisaoNota>> obterHistoricoPrevisoes({
    required String notaSapId,
  }) async {
    if (onObterHistorico != null) {
      return onObterHistorico!(notaSapId);
    }
    return const [];
  }

  @override
  Future<bool> atribuirPrevisaoIndividual({
    required String notaSapId,
    required String numeroNota,
    required int mes,
    required int ano,
    String? motivo,
  }) async {
    if (onAtribuirIndividual != null) {
      return onAtribuirIndividual!();
    }
    return true;
  }

  @override
  Future<String?> atribuirPrevisaoEmLote({
    required List<String> notaSapIds,
    required Map<String, String> numeroPorNotaId,
    required int mes,
    required int ano,
    String? motivo,
  }) async {
    if (onAtribuirLote != null) {
      return onAtribuirLote!();
    }
    return 'lote-1';
  }
}

NotaSAP _notaFicticia({String id = 'nota-r44-1', String numero = '11500001'}) {
  return NotaSAP(
    id: id,
    nota: numero,
    tipo: 'PD',
    descricao: 'Manutenção preventiva em linha fictícia de 230kV',
    local: 'SE TESTE',
    localInstalacao: 'H-L-TESTE-01',
    equipamento: 'EQ-01',
    diasRestantes: -2,
    dataVencimento: DateTime(2026, 12, 10),
  );
}

Future<Widget> _buildApp({
  required AppTheme theme,
  required Widget home,
}) async {
  await ThemeService.saveTheme(theme);
  return MaterialApp(
    theme: ThemeService.getThemeData(theme),
    home: Scaffold(body: home),
  );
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

  group('UI-SAP-006.01 — NotaWorkspaceOverviewTab R44', () {
    testWidgets(
      'sanitiza erro, recupera via Tentar novamente e descarta resposta atrasada ao trocar nota',
      (tester) async {
        final service = _FakeTagService();
        var tentativa = 0;
        final c1 = Completer<List<NotaSapTag>>();
        final c2 = Completer<List<NotaSapTag>>();

        service.onListarTagsDaNota = (notaId) {
          if (notaId == 'nota-1') {
            tentativa++;
            if (tentativa == 1) {
              return Future<List<NotaSapTag>>.error(
                StateError('SENSITIVE_DB_TOKEN_EXPOSED'),
              );
            }
            return c1.future;
          }
          return c2.future;
        };

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceOverviewTab(
              nota: _notaFicticia(id: 'nota-1', numero: '1001'),
              tagService: service,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('SENSITIVE_DB_TOKEN_EXPOSED'), findsNothing);
        expect(find.textContaining('Não foi possível carregar as tags'), findsOneWidget);

        // Retry dispara carga da nota-1 (que ficará pendente)
        await tester.tap(find.byKey(const ValueKey('overview_tags_retry_btn')));
        await tester.pump();

        // Antes da nota-1 responder, troca para nota-2
        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceOverviewTab(
              nota: _notaFicticia(id: 'nota-2', numero: '1002'),
              tagService: service,
            ),
          ),
        );
        await tester.pump();

        c2.complete([
          NotaSapTag(id: 't2', nome: 'Tag Nota 2', cor: '#10B981'),
        ]);
        await tester.pumpAndSettle();

        // Resposta atrasada da nota-1 não pode sobrescrever a nota-2
        c1.complete([
          NotaSapTag(id: 't1', nome: 'Tag Nota 1 Obsoleta', cor: '#EF4444'),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('Tag Nota 2'), findsOneWidget);
        expect(find.text('Tag Nota 1 Obsoleta'), findsNothing);
      },
    );

    testWidgets(
      'renderiza sem overflow em Escuro e AXIA a 390px',
      (tester) async {
        for (final theme in const [AppTheme.dark, AppTheme.axia]) {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final service = _FakeTagService()
            ..onListarTagsDaNota = (_) async => [
                  NotaSapTag(
                    id: 't1',
                    nome: 'Vegetação Crítica',
                    cor: '#10B981',
                    ativo: true,
                  ),
                ];

          await tester.pumpWidget(
            await _buildApp(
              theme: theme,
              home: NotaWorkspaceOverviewTab(
                nota: _notaFicticia(),
                tagService: service,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Vegetação Crítica'), findsOneWidget);
        }
      },
    );
  });

  group('UI-SAP-006.03 — NotaWorkspaceMaterialsTab R44', () {
    testWidgets(
      'preserva quantidades decimais (1.05, 0.02, 10.0), recarrega em didUpdateWidget e evita duplo clique',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final service = _FakeAnaliseService();
        service.onListarMateriais = (notaId) async {
          if (notaId == 'nota-m1') {
            return const [
              NotaSapMaterial(
                id: 'm1',
                notaSapId: 'nota-m1',
                descricao: 'Cabo Isolado',
                quantidade: 1.05,
                unidade: 'M',
                statusMaterial: NotaMaterialStatus.disponivel,
              ),
              NotaSapMaterial(
                id: 'm2',
                notaSapId: 'nota-m1',
                descricao: 'Graxa Condutiva',
                quantidade: 0.02,
                unidade: 'KG',
                statusMaterial: NotaMaterialStatus.reservado,
              ),
              NotaSapMaterial(
                id: 'm3',
                notaSapId: 'nota-m1',
                descricao: 'Parafuso M12',
                quantidade: 10.0,
                unidade: 'UN',
                statusMaterial: NotaMaterialStatus.naoVerificado,
              ),
            ];
          }
          return const [
            NotaSapMaterial(
              id: 'm4',
              notaSapId: 'nota-m2',
              descricao: 'Material Nota 2',
              quantidade: 2.0,
              unidade: 'PC',
              statusMaterial: NotaMaterialStatus.disponivel,
            ),
          ];
        };

        final saveCompleter = Completer<NotaSapMaterial>();
        var adicionarCalls = 0;
        service.onAdicionarMaterial = (mat) {
          adicionarCalls++;
          return saveCompleter.future;
        };

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceMaterialsTab(
              notaSapId: 'nota-m1',
              service: service,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1.05 M'), findsOneWidget);
        expect(find.text('0.02 KG'), findsOneWidget);
        expect(find.text('10 UN'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Testa bloqueio de duplo clique no formulário
        await tester.tap(find.text('Adicionar Material'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Descrição *'),
          'Conector Bimetálico',
        );
        final btnAdd = find.byType(ElevatedButton).last;
        await tester.ensureVisible(btnAdd);
        await tester.tap(btnAdd);
        await tester.pump();
        expect(tester.widget<ElevatedButton>(btnAdd).onPressed, isNull);
        await tester.tap(btnAdd, warnIfMissed: false);
        await tester.pump();

        expect(adicionarCalls, 1);

        saveCompleter.complete(
          const NotaSapMaterial(
            id: 'm-new',
            notaSapId: 'nota-m1',
            descricao: 'Conector Bimetálico',
            quantidade: 1.0,
            unidade: 'UN',
          ),
        );
        await tester.pumpAndSettle();

        // Troca de nota via didUpdateWidget
        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.axia,
            home: NotaWorkspaceMaterialsTab(
              notaSapId: 'nota-m2',
              service: service,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Material Nota 2'), findsOneWidget);
        expect(find.text('Cabo Isolado'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renderiza cards mobile em Escuro e AXIA a 390px sem overflow',
      (tester) async {
        for (final theme in const [AppTheme.dark, AppTheme.axia]) {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final service = _FakeAnaliseService()
            ..onListarMateriais = (_) async => const [
                  NotaSapMaterial(
                    id: 'm1',
                    notaSapId: 'nota-m1',
                    descricao: 'Isolador Polimérico 230kV de Alta Tensão',
                    quantidade: 1.05,
                    unidade: 'UN',
                    statusMaterial: NotaMaterialStatus.aguardandoMaterial,
                  ),
                ];

          await tester.pumpWidget(
            await _buildApp(
              theme: theme,
              home: NotaWorkspaceMaterialsTab(
                notaSapId: 'nota-m1',
                service: service,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.textContaining('1.05 UN'), findsOneWidget);
        }
      },
    );
  });

  group('UI-SAP-006.05 — NotaWorkspaceDiscussionTab R44', () {
    testWidgets(
      'dispose durante carga pendente não registra Realtime; troca de nota cancela antiga; cancelar edição durante envio não dá crash',
      (tester) async {
        final service = _FakeAnaliseService();
        final loadCompleter = Completer<List<NotaSapComentario>>();
        service.onListarComentarios = (_) => loadCompleter.future;

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceDiscussionTab(
              notaSapId: 'nota-d1',
              service: service,
            ),
          ),
        );
        await tester.pump();

        // Desmonta antes da resposta chegar
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        loadCompleter.complete(const []);
        await tester.pumpAndSettle();

        expect(service.assinarCalls, 0);

        // Agora monta com comentários e testa troca de nota + edição + reentrância
        final userFake = Usuario(
          id: 'u1',
          email: 'u1@axia.com',
          nome: 'Engenheiro Teste',
        );
        final editCompleter = Completer<NotaSapComentario>();
        var editarCalls = 0;
        final sendCompleter = Completer<NotaSapComentario>();
        var adicionarCalls = 0;

        service.onListarComentarios = (notaId) async {
          if (notaId == 'nota-d2') {
            return [
              NotaSapComentario(
                id: 'c1',
                notaSapId: 'nota-d2',
                usuarioId: 'u1',
                usuarioNome: 'Engenheiro Teste com Nome Muito Longo para Caber',
                mensagem: 'Mensagem original',
                createdAt: DateTime(2026, 12, 15, 9, 0),
                updatedAt: DateTime(2026, 12, 15, 9, 10),
              ),
            ];
          }
          return const [];
        };
        service.onEditarComentario = (id, msg) {
          editarCalls++;
          return editCompleter.future;
        };
        service.onAdicionarComentario = (_, __, ___, ____, _____) {
          adicionarCalls++;
          return sendCompleter.future;
        };

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceDiscussionTab(
              notaSapId: 'nota-d2',
              service: service,
              usuario: userFake,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(service.assinarCalls, 1);

        // Inicia edição e dispara envio
        await tester.tap(find.byTooltip('Editar'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Salvar Edição'));
        await tester.pump();

        // Tentar cancelar edição enquanto _isSending == true não deve limpar/quebrar
        await tester.tap(find.byTooltip('Cancelar'));
        await tester.pump();

        editCompleter.complete(
          NotaSapComentario(
            id: 'c1',
            notaSapId: 'nota-d2',
            usuarioId: 'u1',
            usuarioNome: 'Engenheiro Teste',
            mensagem: 'Mensagem editada',
            createdAt: DateTime(2026, 12, 15, 9, 0),
            updatedAt: DateTime(2026, 12, 15, 9, 20),
          ),
        );
        await tester.pumpAndSettle();

        expect(editarCalls, 1);
        expect(tester.takeException(), isNull);

        // Duplo Enter em TextField não pode duplicar requisição
        await tester.enterText(find.byType(TextField), 'Novo comentário');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(adicionarCalls, 1);

        sendCompleter.complete(
          NotaSapComentario(
            id: 'c2',
            notaSapId: 'nota-d2',
            usuarioId: 'u1',
            usuarioNome: 'Engenheiro Teste',
            mensagem: 'Novo comentário',
            createdAt: DateTime(2026, 12, 15, 9, 30),
          ),
        );
        await tester.pumpAndSettle();

        // Troca de nota cancela assinatura anterior
        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.axia,
            home: NotaWorkspaceDiscussionTab(
              notaSapId: 'nota-d3',
              service: service,
              usuario: userFake,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(service.canceladas, contains('nota-d2'));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UI-SAP-006.07 — NotaWorkspaceGruposTab R44', () {
    testWidgets(
      'suporta grupo com ano anterior (2024), envia ano null quando sem previsão, sanitiza erro e renderiza Escuro/AXIA sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final service = _FakeGrupoService();
        int? anoEnviado = 9999;
        int? mesEnviado = 9999;

        service.onBuscarGrupoAtivoDaNota = (_) async => const NotaSapGrupo(
              id: 'g1',
              nome: 'Grupo Barramento',
              mesProgramacaoPrevisto: 5,
              anoProgramacaoPrevisto: 2024,
            );
        service.onBuscarNotasDoGrupo = (_) async => [
              NotaSapGrupoItem(
                id: 'gi1',
                grupoId: 'g1',
                notaSapId: 'nota-r44-1',
                nota: _notaFicticia(),
              ),
            ];
        service.onAlterarPrevisao = ({
          required grupoId,
          mes,
          ano,
          motivo,
          usuarioId,
          usuarioNome,
        }) async {
          mesEnviado = mes;
          anoEnviado = ano;
          return NotaSapGrupo(id: grupoId, nome: 'Grupo Barramento');
        };

        for (final theme in const [AppTheme.dark, AppTheme.axia]) {
          await tester.pumpWidget(
            await _buildApp(
              theme: theme,
              home: NotaWorkspaceGruposTab(
                nota: _notaFicticia(),
                service: service,
                notaSapService: _FakeNotaSapService(),
                usuario: Usuario(id: 'u1', email: 'u@axia.com', nome: 'Teste'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('MAIO/2024'), findsOneWidget);
        }

        // Abre diálogo Alterar Previsão com ano 2024 sem lançar AssertionError
        await tester.tap(find.text('Alterar Previsão'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('2024'), findsOneWidget);

        // Muda mês para "Sem previsão" -> deve enviar mes: null e ano: null
        await tester.tap(find.text('05 - Mai'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sem previsão').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Salvar Previsão'));
        await tester.pumpAndSettle();

        expect(mesEnviado, isNull);
        expect(anoEnviado, isNull);

        // Erro no carregamento não expõe $e
        service.onBuscarGrupoAtivoDaNota = (_) async {
          throw StateError('PG_STACKTRACE_INTERNO');
        };
        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaWorkspaceGruposTab(
              nota: _notaFicticia(id: 'nota-err'),
              service: service,
              notaSapService: _FakeNotaSapService(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('PG_STACKTRACE_INTERNO'), findsNothing);
        expect(
          find.textContaining('Não foi possível carregar os dados do grupo'),
          findsOneWidget,
        );
      },
    );
  });

  group('UI-SAP-006.08 — Tags Selector & Admin R44', () {
    testWidgets(
      'Seletor: erro sanitizado com retry recupera, escopo padrão coerente e renderiza Escuro/AXIA sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final service = _FakeTagService();
        var calls = 0;
        NotaSapTag? tagCriada;

        service.onListarCatalogoDisponivel = (_) async {
          calls++;
          if (calls == 1) {
            throw StateError('SEGREDO_REDE_INTERNA');
          }
          return [
            NotaSapTag(
              id: 'tag-1',
              nome: 'Prioridade',
              categoria: 'GERAL',
              cor: '#1E88E5',
              escopoTipo: NotaSapTagEscopo.global,
            ),
          ];
        };
        service.onSalvarTagCatalogo = (tag, usuario) async {
          tagCriada = tag;
          return tag.copyWith(id: 'tag-nova');
        };

        // Usuário com segmentoIds preenchido mas segmentos (nomes) vazio
        final usuarioSemNomes = Usuario(
          id: 'u-seg',
          email: 'seg@axia.com',
          isRoot: false,
          segmentoIds: const ['seg-lt-1'],
          segmentos: const [],
        );

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaSapTagSelectorDialog(
              notaSapId: 'nota-1',
              tagsAtuaisDaNota: const [],
              tagService: service,
              usuario: usuarioSemNomes,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('SEGREDO_REDE_INTERNA'), findsNothing);
        expect(find.byKey(const ValueKey('tag_selector_retry_btn')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('tag_selector_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Prioridade'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Abre modo criação e salva sem tocar no dropdown de escopo -> deve enviar segmento!
        await tester.tap(find.text('Nova Tag'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nome da Tag *'),
          'Nova Tag Segmento',
        );
        await tester.tap(find.text('Criar e Vincular'));
        await tester.pumpAndSettle();

        expect(tagCriada, isNotNull);
        expect(tagCriada!.escopoTipo, NotaSapTagEscopo.segmento);
        expect(tagCriada!.segmentoId, 'seg-lt-1');
      },
    );

    testWidgets(
      'Admin: erro mostra retry (não cadeado), switch bloqueia reentrância, editar com alvo ausente não dá crash e salva categoria em maiúsculo',
      (tester) async {
        final service = _FakeTagService();
        var adminCalls = 0;
        final toggleCompleter = Completer<void>();
        var desativarCalls = 0;
        NotaSapTag? tagEditadaSalva;

        final tagRegionalOrfa = NotaSapTag(
          id: 'tag-orfa',
          nome: 'Tag Regional Órfã',
          categoria: 'técnica',
          cor: '#FDD835',
          escopoTipo: NotaSapTagEscopo.regional,
          regionalId: 'reg-inexistente',
          ativo: true,
        );

        service.onListarCatalogoCompletoAdmin = (_) async {
          adminCalls++;
          if (adminCalls == 1) {
            throw StateError('RAW_ADMIN_ERROR');
          }
          return [tagRegionalOrfa];
        };
        service.onContarNotasComTag = (_) async => 3;
        service.onDesativarTagCatalogo = (tagId, user) {
          desativarCalls++;
          return toggleCompleter.future;
        };
        service.onSalvarTagCatalogo = (tag, user) async {
          tagEditadaSalva = tag;
          return tag;
        };

        final rootUser = Usuario(
          id: 'root-1',
          email: 'root@axia.com',
          isRoot: true,
        );

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: NotaSapTagsAdminDialog(
              tagService: service,
              regionalService: _FakeRegionalService([
                Regional(
                  id: 'reg-1',
                  regional: 'Regional Norte',
                  divisao: 'Div 1',
                  empresa: 'Axia',
                ),
              ]),
              divisaoService: _FakeDivisaoService(const []),
              segmentoService: _FakeSegmentoService(const []),
              usuario: rootUser,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('RAW_ADMIN_ERROR'), findsNothing);
        expect(find.byIcon(Icons.lock_outline), findsNothing);
        expect(find.byKey(const ValueKey('tags_admin_retry_btn')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Retry recupera catálogo e renderiza tabela em 390px Escuro sem overflow
        await tester.tap(find.byKey(const ValueKey('tags_admin_retry_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Tag Regional Órfã'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch bloqueia reentrância durante chamada pendente
        final switchFinder = find.byType(Switch);
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pump();
        await tester.tap(switchFinder);
        await tester.pump();
        expect(desativarCalls, 1);

        toggleCompleter.complete();
        await tester.pumpAndSettle();

        // Editar tag com regionalId ausente não lança AssertionError e salva categoria em maiúsculo
        final editFinder = find.byTooltip('Editar Tag');
        await tester.ensureVisible(editFinder);
        await tester.tap(editFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final escopoDropdown = find.text(NotaSapTagEscopo.regional.descricao).last;
        await tester.ensureVisible(escopoDropdown);
        await tester.tap(escopoDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(NotaSapTagEscopo.global.descricao).last);
        await tester.pumpAndSettle();
        final salvarBtn = find.text('Salvar');
        await tester.ensureVisible(salvarBtn);
        await tester.tap(salvarBtn);
        await tester.pumpAndSettle();

        expect(tagEditadaSalva, isNotNull);
        expect(tagEditadaSalva!.categoria, 'TÉCNICA');
      },
    );
  });

  group('UI-SAP-007 — PrevisaoDialog R44', () {
    testWidgets(
      'suporta ano anterior (2024), mantém modal aberto quando falha ao salvar, recupera histórico via retry e exibe SIT-2 em lote',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final carteira = _FakeCarteiraService();
        var histCalls = 0;
        carteira.onObterHistorico = (_) async {
          histCalls++;
          if (histCalls == 1) {
            throw StateError('HIST_TIMEOUT');
          }
          return [
            HistoricoPrevisaoNota(
              id: 'h1',
              notaSapId: 'nota-p1',
              numeroNota: '11500001',
              mesNovo: 5,
              anoNovo: 2024,
              motivo: 'Reprogramada',
              operacao: 'REPROGRAMACAO',
              alteradoPorNome: 'Ana',
              alteradoEm: DateTime(2026, 12, 1, 10, 30),
            ),
          ];
        };
        carteira.onAtribuirIndividual = () async => false;

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.dark,
            home: PrevisaoDialog(
              notaSapId: 'nota-p1',
              numeroNota: '11500001',
              mesAtual: 5,
              anoAtual: 2024,
              motivoAtual: 'Motivo preservado',
              carteiraService: carteira,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('2024'), findsOneWidget);

        // Expande histórico com falha e recupera via retry
        await tester.tap(find.text('Histórico de Reprogramações (0)'));
        await tester.pumpAndSettle();
        expect(find.textContaining('HIST_TIMEOUT'), findsNothing);
        final retryHistBtn = find.byKey(
          const ValueKey('previsao_historico_retry_btn'),
        );
        await tester.ensureVisible(retryHistBtn);
        await tester.tap(retryHistBtn);
        await tester.pumpAndSettle();
        expect(find.text('Histórico de Reprogramações (1)'), findsOneWidget);

        // Falha ao salvar mantém diálogo aberto, preserva motivo e libera botão
        final salvarBtn = find.text('Salvar Previsão');
        await tester.ensureVisible(salvarBtn);
        await tester.tap(salvarBtn);
        await tester.pumpAndSettle();
        expect(find.byType(PrevisaoDialog), findsOneWidget);
        expect(
          find.textContaining('Não foi possível salvar a previsão'),
          findsOneWidget,
        );
        expect(find.text('Motivo preservado'), findsOneWidget);

        // Modo lote com SIT-2 (coincidem > 0 e violacoes == 0) em AXIA 390px
        final proximoMes = DateTime.now().month == 12 ? 1 : DateTime.now().month + 1;
        final proximoAno = DateTime.now().month == 12
            ? DateTime.now().year + 1
            : DateTime.now().year;

        await tester.pumpWidget(
          await _buildApp(
            theme: AppTheme.axia,
            home: PrevisaoDialog(
              key: const ValueKey('previsao_lote_sit2'),
              isLote: true,
              notaSapIds: const ['n1', 'n2'],
              numeroPorNotaId: const {'n1': '101', 'n2': '102'},
              vencimentoPorNotaId: {
                'n1': DateTime(proximoAno, proximoMes, 15),
                'n2': DateTime(proximoAno + 1, 1, 10),
              },
              carteiraService: carteira,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('nota(s) vencem no mesmo mês da previsão escolhida'),
          findsOneWidget,
        );
      },
    );
  });
}
