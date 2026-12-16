import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/data/services/apoios_auth_session_service.dart';
import 'package:task2026/features/notificacoes/data/notificacoes_gateway_service.dart';
import 'package:task2026/features/notificacoes/domain/models/notificacao_interna.dart';
import 'package:task2026/features/notificacoes/presentation/notificacoes_controller.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_panel_dialog.dart';
import 'package:task2026/models/funcao.dart';
import 'package:task2026/widgets/equipe_list_view.dart';
import 'package:task2026/widgets/executor_form_dialog.dart';
import 'package:task2026/widgets/executor_list_view.dart';
import 'package:task2026/widgets/frota_form_dialog.dart';
import 'package:task2026/widgets/frota_list_view.dart';
import 'package:task2026/widgets/funcao_form_dialog.dart';
import 'package:task2026/widgets/funcao_list_view.dart';

class _FakeR51BSessionService extends ChangeNotifier
    implements ApoiosAuthSessionService {
  @override
  String? get currentToken => 'fake-r51b-token';

  @override
  String? get currentUserId => 'user-r51b';

  @override
  bool get hasValidToken => true;

  @override
  Future<void> setToken({
    required String usuarioId,
    required String token,
  }) async {}

  @override
  Future<String?> restoreTokenForUser(String usuarioId) async => currentToken;

  @override
  Future<bool> refreshToken({http.Client? httpClient}) async => true;

  @override
  Future<bool> authenticateWithPassword({
    required String email,
    required String password,
    http.Client? httpClient,
  }) async =>
      true;

  @override
  Future<bool> exchangeSupabaseSession({http.Client? httpClient}) async => true;

  @override
  Future<void> clearSession({
    String? usuarioId,
    http.Client? httpClient,
  }) async {}
}

class _FakeR51BNotifGateway implements NotificacoesGatewayService {
  List<NotificacaoInterna> items;
  Completer<void>? markReadCompleter;
  int markReadCalls = 0;

  _FakeR51BNotifGateway(this.items);

  @override
  Future<int> buscarContadorNaoLidas() async =>
      items.where((n) => !n.lida).length;

  @override
  Future<List<NotificacaoInterna>> listarNotificacoes({
    bool apenasNaoLidas = false,
    String? categoria,
    int limit = 30,
    int offset = 0,
  }) async {
    return items.where((n) {
      if (apenasNaoLidas && n.lida) return false;
      if (categoria != null && categoria.isNotEmpty && n.categoria != categoria) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<void> marcarComoLida(String notificacaoId) async {
    markReadCalls++;
    if (markReadCompleter != null && !markReadCompleter!.isCompleted) {
      await markReadCompleter!.future;
    }
    items = items
        .map((n) => n.id == notificacaoId ? n.copyWith(lida: true) : n)
        .toList();
  }

  @override
  Future<void> marcarTodasComoLidas() async {}

  @override
  Future<NotificacaoPreferencia> buscarPreferencias() async =>
      const NotificacaoPreferencia(
        receberInterna: true,
        receberTelegram: false,
        antecedenciasDias: [7, 1],
      );

  @override
  Future<NotificacaoPreferencia> salvarPreferencias(
    NotificacaoPreferencia pref,
  ) async =>
      pref;

  @override
  Future<List<ApoioMensagemOperacional>> listarMensagensSolicitacao(
    String solicitacaoId,
  ) async =>
      const [];

  @override
  Future<ApoioMensagemOperacional> enviarMensagemSolicitacao(
    String solicitacaoId,
    String mensagem,
  ) async =>
      ApoioMensagemOperacional(
        id: 'm1',
        solicitacaoId: solicitacaoId,
        autorUsuarioId: 'u1',
        autorNome: 'Operador',
        mensagem: mensagem,
        createdAt: DateTime(2026, 12, 15),
      );
}

Widget _wrapR51B(
  Widget child, {
  ThemeData? theme,
  Size size = const Size(720, 840),
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme ?? TaskFlowTheme.dark(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'R51B FuncaoFormDialog valida e retorna Funcao sem dupla submissão',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(720, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Funcao? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<Funcao>(
                    context: context,
                    builder: (_) => const FuncaoFormDialog(),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Eletricista');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Manutenção em subestações',
      );

      await tester.tap(find.text('Criar Função'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.funcao, 'Eletricista');
      expect(result!.descricao, 'Manutenção em subestações');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R51B ExecutorFormDialog e FrotaFormDialog tratam dependências offline com retry recuperável',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(720, 840));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final dialog in <Widget>[
        const ExecutorFormDialog(),
        const FrotaFormDialog(),
      ]) {
        await tester.pumpWidget(_wrapR51B(dialog));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Falhou em $dialog');
        expect(find.text('Tentar novamente'), findsOneWidget);
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'R51B listas Equipe, Executor, Funcao e Frota lidam com modo offline no Tema Escuro sem erro ou overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final view in <Widget>[
        const EquipeListView(),
        const ExecutorListView(),
        const FuncaoListView(),
        const FrotaListView(),
      ]) {
        await tester.pumpWidget(
          _wrapR51B(view, size: const Size(640, 800), textScale: 1.25),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: 'Falhou em $view');
      }
    },
  );

  testWidgets(
    'R51B NotificacoesPanelDialog em Tema Escuro preserva ValueKey do filtro e evita double-pop em _abrirNotificacao',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final completer = Completer<void>();
      final gateway = _FakeR51BNotifGateway([
        NotificacaoInterna(
          id: 'n1',
          categoria: 'PRAZO',
          eventoTipo: 'TAREFA_VENCENDO',
          severidade: 'ALTA',
          titulo: 'Prazo próximo',
          mensagem: 'Ordem vence amanhã',
          entidadeTipo: 'TASK',
          entidadeId: 't1',
          taskId: 't1',
          lida: false,
          createdAt: DateTime(2026, 12, 15, 10, 0),
        ),
      ])
        ..markReadCompleter = completer;

      final session = _FakeR51BSessionService();
      addTearDown(session.dispose);
      final controller1 = NotificacoesController(
        gateway: gateway,
        sessionService: session,
        persistence: InMemoryApoioPersistence(),
      );
      addTearDown(controller1.dispose);

      var selecionadoCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => NotificacoesPanelDialog(
                      controller: controller1,
                      onSelecionar: (_) async {
                        selecionadoCount++;
                      },
                    ),
                  );
                },
                child: const Text('Abrir Painel'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir Painel'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('legacy_notif_categoria_')),
        findsOneWidget,
      );

      final openBtn = find.text('Prazo próximo');
      expect(openBtn, findsOneWidget);

      // Dois toques rápidos enquanto marcarComoLida ainda está pendente -> só 1 disparo/pop
      await tester.tap(openBtn);
      await tester.pump();
      await tester.tap(openBtn, warnIfMissed: false);
      await tester.pump();

      completer.complete();
      await tester.pumpAndSettle();

      expect(gateway.markReadCalls, 1);
      expect(selecionadoCount, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
