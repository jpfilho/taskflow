import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/data/services/apoios_auth_session_service.dart';
import 'package:task2026/features/notificacoes/data/notificacoes_gateway_service.dart';
import 'package:task2026/features/notificacoes/domain/models/notificacao_interna.dart';
import 'package:task2026/features/notificacoes/presentation/notificacoes_controller.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_bell_button.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_panel_dialog.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_preferencias_dialog.dart';
import 'package:task2026/widgets/header_bar.dart';

class _FakeSessionService extends ChangeNotifier
    implements ApoiosAuthSessionService {
  bool _hasValidToken;
  String? _token;

  _FakeSessionService({
    bool hasValidToken = true,
    String? token = 'fake-offline-token',
  })  : _hasValidToken = hasValidToken,
        _token = token;

  @override
  String? get currentToken => _token;

  @override
  String? get currentUserId => 'user-ficticio-1';

  @override
  bool get hasValidToken => _hasValidToken;

  @override
  Future<void> setToken({
    required String usuarioId,
    required String token,
  }) async {
    _token = token;
    _hasValidToken = token.isNotEmpty;
  }

  @override
  Future<String?> restoreTokenForUser(String usuarioId) async => currentToken;

  @override
  Future<bool> refreshToken({http.Client? httpClient}) async => _hasValidToken;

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
  }) async {
    _hasValidToken = false;
    _token = null;
  }
}

class _ControllableNotificacoesGateway implements NotificacoesGatewayService {
  List<NotificacaoInterna> items;
  NotificacaoPreferencia preferencias;
  bool failNextSavePreferencias;
  bool failReadAfterSaveFailure;
  bool preferenciasIndisponiveis;
  NotificacaoPreferencia Function(NotificacaoPreferencia pref)?
      canonicalizeOnSave;
  Future<NotificacaoPreferencia> Function(int callIndex)? onBuscarPreferencias;
  Future<NotificacaoPreferencia> Function(
    NotificacaoPreferencia pref,
    int callIndex,
  )? onSalvarPreferencias;

  int buscarPreferenciasCalls = 0;
  int salvarPreferenciasCalls = 0;
  final List<NotificacaoPreferencia> savedPayloads = [];

  _ControllableNotificacoesGateway({
    List<NotificacaoInterna>? initialItems,
    NotificacaoPreferencia? initialPreferencias,
    this.failNextSavePreferencias = false,
    this.failReadAfterSaveFailure = false,
    this.preferenciasIndisponiveis = false,
    this.canonicalizeOnSave,
  })  : items = List<NotificacaoInterna>.from(
          initialItems ?? _buildFixtureNotificacoes(),
        ),
        preferencias = initialPreferencias ??
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: true,
              antecedenciasDias: [7, 3, 1, 0],
            );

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
    final filtradas = items.where((n) {
      if (apenasNaoLidas && n.lida) return false;
      if (categoria != null &&
          categoria.isNotEmpty &&
          n.categoria != categoria) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (offset >= filtradas.length) return const [];
    final end = (offset + limit).clamp(offset, filtradas.length);
    return filtradas.sublist(offset, end);
  }

  @override
  Future<void> marcarComoLida(String notificacaoId) async {
    final now = DateTime(2026, 12, 13, 12, 0);
    items = items
        .map(
          (n) => n.id == notificacaoId ? n.copyWith(lida: true, lidaEm: now) : n,
        )
        .toList();
  }

  @override
  Future<void> marcarTodasComoLidas() async {
    final now = DateTime(2026, 12, 13, 12, 5);
    items = items
        .map((n) => n.lida ? n : n.copyWith(lida: true, lidaEm: now))
        .toList();
  }

  @override
  Future<NotificacaoPreferencia> buscarPreferencias() async {
    buscarPreferenciasCalls++;
    final callIndex = buscarPreferenciasCalls;
    if (onBuscarPreferencias != null) {
      return onBuscarPreferencias!(callIndex);
    }
    if (preferenciasIndisponiveis) {
      throw StateError('Leitura simulada de preferências indisponível.');
    }
    return preferencias;
  }

  @override
  Future<NotificacaoPreferencia> salvarPreferencias(
    NotificacaoPreferencia pref,
  ) async {
    salvarPreferenciasCalls++;
    final callIndex = salvarPreferenciasCalls;
    savedPayloads.add(pref);
    if (onSalvarPreferencias != null) {
      return onSalvarPreferencias!(pref, callIndex);
    }
    if (failNextSavePreferencias) {
      failNextSavePreferencias = false;
      if (failReadAfterSaveFailure) {
        preferenciasIndisponiveis = true;
      }
      throw Exception('Falha simulada ao gravar preferências offline.');
    }
    final confirmada =
        canonicalizeOnSave != null ? canonicalizeOnSave!(pref) : pref;
    preferencias = confirmada;
    return confirmada;
  }

  @override
  Future<List<ApoioMensagemOperacional>> listarMensagensSolicitacao(
    String solicitacaoId,
  ) async =>
      const [];

  @override
  Future<ApoioMensagemOperacional> enviarMensagemSolicitacao(
    String solicitacaoId,
    String mensagem,
  ) async {
    return ApoioMensagemOperacional(
      id: 'msg-ficticia-1',
      solicitacaoId: solicitacaoId,
      autorUsuarioId: 'user-ficticio-1',
      autorNome: 'Operador Fictício',
      mensagem: mensagem,
      createdAt: DateTime(2026, 12, 13, 12, 10),
    );
  }
}

List<NotificacaoInterna> _buildFixtureNotificacoes() {
  return [
    NotificacaoInterna(
      id: 'fx-notif-0',
      categoria: 'SOLICITACAO',
      eventoTipo: 'SOLICITACAO_CRIADA',
      severidade: 'ATENCAO',
      titulo: 'NOVA SOLICITAÇÃO DE APOIO',
      mensagem: 'Atividade: Inspeção termográfica SE Horizonte',
      entidadeTipo: 'SOLICITACAO',
      entidadeId: 'fx-sol-0',
      solicitacaoId: 'fx-sol-0',
      unidadeOrigemNome: 'Divisão Eletromecânica',
      unidadeDestinoNome: 'Divisão de Frota',
      lida: false,
      createdAt: DateTime(2026, 12, 13, 11, 49),
    ),
    NotificacaoInterna(
      id: 'fx-notif-1',
      categoria: 'PROGRAMACAO',
      eventoTipo: 'ATIVIDADE_APOIO_CRIADA',
      severidade: 'INFO',
      titulo: 'APOIO PROGRAMADO',
      mensagem: 'Atividade: Substituição de isoladores LT 138kV',
      entidadeTipo: 'SOLICITACAO',
      entidadeId: 'fx-sol-1',
      solicitacaoId: 'fx-sol-1',
      unidadeOrigemNome: 'Divisão de Frota',
      lida: true,
      lidaEm: DateTime(2026, 12, 12, 16, 0),
      createdAt: DateTime(2026, 12, 12, 14, 5),
    ),
  ];
}

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const _dialogViewports = <_ViewportCase>[
  _ViewportCase(
    label: '320x640 / 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    label: '1440x900 / 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

class _ClaroNotificacoesHost extends StatelessWidget {
  final double textScale;
  final NotificacoesController controller;

  const _ClaroNotificacoesHost({
    required this.textScale,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Builder(
        builder: (homeContext) {
          final bell = NotificacoesBellButton(
            controller: controller,
            onPressed: () {
              showDialog<void>(
                context: homeContext,
                builder: (_) => NotificacoesPanelDialog(
                  controller: controller,
                ),
              );
            },
          );
          return Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HeaderBarLightAtividadesLayout(
                  isMobile: MediaQuery.sizeOf(homeContext).width < 600,
                  userName: 'Operador Comum',
                  title: 'Programação Mensal: REG.DIV',
                  startDate: DateTime(2026, 12, 1),
                  endDate: DateTime(2026, 12, 31),
                  onDateRangeChanged: (_, __) {},
                  onCreate: () {},
                  onMenuPressed: () {},
                  onChat: () {},
                  onConfig: () {},
                  unreadChatCount: 0,
                  canEditTasks: true,
                  notificationsButton: bell,
                  onOpenPerfil: () {},
                  onLogout: () {},
                  onInstallMobile: () {},
                ),
                const Expanded(
                  child: Center(
                    child: Text('Conteúdo principal fictício'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<List<FlutterErrorDetails>> _runCapturingFlutterErrors(
  Future<void> Function(List<FlutterErrorDetails> capturedErrors) body,
) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    capturedErrors.add(details);
  };
  try {
    await body(capturedErrors);
  } finally {
    FlutterError.onError = previousOnError;
  }
  return capturedErrors;
}

Rect _visibleIntersection(Rect target, Rect bounds) {
  final inter = target.intersect(bounds);
  if (inter.width <= 0 || inter.height <= 0) {
    return Rect.zero;
  }
  return inter;
}

bool _isHitTestableAt(
  WidgetTester tester,
  Finder target,
  Offset point,
) {
  if (target.evaluate().isEmpty) return false;
  final renderObject = tester.renderObject(target);
  final result = tester.hitTestOnBinding(point);
  return result.path.any((entry) => entry.target == renderObject);
}

String _collectSemanticsText(SemanticsNode root) {
  final buffer = StringBuffer();
  void visit(SemanticsNode node) {
    if (node.label.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(node.label);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return buffer.toString();
}

Future<Rect> _ensureVisibleInside(
  WidgetTester tester,
  Finder target, {
  required Rect bounds,
  Finder? scrollable,
  int maxDrags = 12,
}) async {
  final targetScrollable =
      scrollable != null && scrollable.evaluate().isNotEmpty
          ? scrollable.first
          : null;

  Rect effectiveClipBounds() {
    if (targetScrollable != null && targetScrollable.evaluate().isNotEmpty) {
      final isInsideScrollable = target.evaluate().isNotEmpty &&
          find
              .ancestor(of: target, matching: targetScrollable)
              .evaluate()
              .isNotEmpty;
      if (isInsideScrollable) {
        final scrollClip = _visibleIntersection(
          tester.getRect(targetScrollable),
          bounds,
        );
        if (scrollClip != Rect.zero) return scrollClip;
      }
    }
    return bounds;
  }

  Rect checkCurrent() {
    if (target.evaluate().isEmpty) return Rect.zero;
    final rect = tester.getRect(target);
    final inter = _visibleIntersection(rect, effectiveClipBounds());
    if (inter.width >= 10 &&
        inter.height >= 10 &&
        _isHitTestableAt(tester, target, inter.center)) {
      return inter;
    }
    return Rect.zero;
  }

  var visible = checkCurrent();
  if (visible != Rect.zero) return visible;

  if (targetScrollable != null && targetScrollable.evaluate().isNotEmpty) {
    final scrollRect = _visibleIntersection(
      tester.getRect(targetScrollable),
      bounds,
    );
    if (scrollRect.width > 0 && scrollRect.height > 0) {
      final stepDy = (scrollRect.height * 0.55).clamp(70.0, 320.0);

      Future<Rect> dragUntilVisible(Offset delta) async {
        for (int i = 0; i < maxDrags; i++) {
          if (targetScrollable.evaluate().isEmpty) break;
          final beforePixels =
              tester.state<ScrollableState>(targetScrollable).position.pixels;

          Offset effectiveDelta = delta;
          if (target.evaluate().isNotEmpty) {
            final targetRect = tester.getRect(target);
            final clip = effectiveClipBounds();
            if (targetRect.bottom <= clip.top + 10) {
              effectiveDelta = Offset(0, stepDy);
            } else if (targetRect.top >= clip.bottom - 10) {
              effectiveDelta = Offset(0, -stepDy);
            }
          }

          await tester.dragFrom(scrollRect.center, effectiveDelta);
          await tester.pumpAndSettle();
          final found = checkCurrent();
          if (found != Rect.zero) return found;

          if (targetScrollable.evaluate().isEmpty) break;
          final afterPixels =
              tester.state<ScrollableState>(targetScrollable).position.pixels;
          if ((afterPixels - beforePixels).abs() < 0.5) {
            break;
          }
        }
        return Rect.zero;
      }

      visible = await dragUntilVisible(Offset(0, -stepDy));
      if (visible != Rect.zero) return visible;

      visible = await dragUntilVisible(Offset(0, stepDy));
      if (visible != Rect.zero) return visible;
    }
  }

  return checkCurrent();
}

Future<void> _tapVisibleControl(
  WidgetTester tester,
  Finder target, {
  required Rect bounds,
  Finder? scrollable,
  bool settle = true,
}) async {
  final visibleRect = await _ensureVisibleInside(
    tester,
    target,
    bounds: bounds,
    scrollable: scrollable,
  );
  expect(
    visibleRect,
    isNot(Rect.zero),
    reason: 'Controle não ficou visível/tocável dentro de $bounds: $target',
  );
  await tester.tapAt(visibleRect.center);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group(
    'NotificacoesController — Persistência de preferências, concorrência e resposta canônica',
    () {
      test(
        'chamada direta preserva última preferência confirmada durante gravação pendente e após falha com segunda leitura indisponível',
        () async {
          final session = _FakeSessionService();
          final saveCompleter = Completer<NotificacaoPreferencia>();
          final gateway = _ControllableNotificacoesGateway();
          final controller = NotificacoesController(
            gateway: gateway,
            sessionService: session,
            persistence: InMemoryApoioPersistence(),
          );
          addTearDown(controller.dispose);

          await controller.carregarPreferencias();
          expect(gateway.buscarPreferenciasCalls, 1);
          expect(controller.preferencias.receberInterna, isTrue);
          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);

          final notifiedStates = <NotificacaoPreferencia>[];
          controller.addListener(() {
            notifiedStates.add(controller.preferencias);
          });

          gateway.onSalvarPreferencias = (pref, _) => saveCompleter.future;

          final saveFuture = controller.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7, 3, 1],
            ),
          );

          // Enquanto aguarda o gateway, mantém a última preferência confirmada e não notifica rascunho.
          expect(gateway.salvarPreferenciasCalls, 1);
          expect(notifiedStates, isEmpty);
          expect(controller.preferencias.receberInterna, isTrue);
          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);

          // Simula indisponibilidade simultânea de leitura após a falha de gravação.
          gateway.preferenciasIndisponiveis = true;
          final errorCheck = expectLater(
            saveFuture,
            throwsA(
              predicate<Object>(
                (e) => e.toString().contains('Falha simulada ao gravar'),
              ),
            ),
          );
          saveCompleter.completeError(
            Exception('Falha simulada ao gravar preferências offline.'),
          );
          await errorCheck;

          // Sem releitura adicional, estado persistido fictício e controller permanecem confirmados.
          expect(gateway.buscarPreferenciasCalls, 1);
          expect(notifiedStates, isEmpty);
          expect(gateway.preferencias.receberInterna, isTrue);
          expect(gateway.preferencias.receberTelegram, isTrue);
          expect(gateway.preferencias.antecedenciasDias, [7, 3, 1, 0]);
          expect(controller.preferencias.receberInterna, isTrue);
          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);

          // Mesmo que uma segunda leitura seja tentada e falhe, a preferência confirmada permanece intacta.
          await controller.carregarPreferencias();
          expect(gateway.buscarPreferenciasCalls, 2);
          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);
        },
      );

      test(
        'chamada direta aplica a preferência canônica devolvida pelo serviço sem expor o rascunho intermediário',
        () async {
          final session = _FakeSessionService();
          final gateway = _ControllableNotificacoesGateway(
            canonicalizeOnSave: (_) => const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7, 1],
            ),
          );
          final controller = NotificacoesController(
            gateway: gateway,
            sessionService: session,
            persistence: InMemoryApoioPersistence(),
          );
          addTearDown(controller.dispose);

          await controller.carregarPreferencias();

          final notifiedStates = <NotificacaoPreferencia>[];
          controller.addListener(() {
            notifiedStates.add(controller.preferencias);
          });

          await controller.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: false,
              receberTelegram: false,
              antecedenciasDias: [1, 7, 1],
            ),
          );

          expect(gateway.salvarPreferenciasCalls, 1);
          expect(notifiedStates.length, 1);
          expect(notifiedStates.single.receberInterna, isTrue);
          expect(notifiedStates.single.receberTelegram, isFalse);
          expect(notifiedStates.single.antecedenciasDias, [7, 1]);
          expect(controller.preferencias.receberInterna, isTrue);
          expect(controller.preferencias.receberTelegram, isFalse);
          expect(controller.preferencias.antecedenciasDias, [7, 1]);
        },
      );

      test(
        'carregamento concorrente não sobrescreve gravação confirmada (iniciado antes ou durante a gravação)',
        () async {
          final session = _FakeSessionService();
          final gateway = _ControllableNotificacoesGateway();
          final controller = NotificacoesController(
            gateway: gateway,
            sessionService: session,
            persistence: InMemoryApoioPersistence(),
          );
          addTearDown(controller.dispose);

          // Caso 1: carregamento inicia antes da gravação e termina depois com valor obsoleto.
          final slowLoadBeforeSave = Completer<NotificacaoPreferencia>();
          gateway.onBuscarPreferencias = (_) => slowLoadBeforeSave.future;

          final loadBeforeFuture = controller.carregarPreferencias();

          gateway.canonicalizeOnSave = (_) => const NotificacaoPreferencia(
                receberInterna: true,
                receberTelegram: false,
                antecedenciasDias: [7, 1],
              );
          await controller.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7, 3, 1],
            ),
          );
          expect(controller.preferencias.receberTelegram, isFalse);
          expect(controller.preferencias.antecedenciasDias, [7, 1]);

          slowLoadBeforeSave.complete(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: true,
              antecedenciasDias: [7, 3, 1, 0],
            ),
          );
          await loadBeforeFuture;

          expect(controller.preferencias.receberTelegram, isFalse);
          expect(controller.preferencias.antecedenciasDias, [7, 1]);

          // Caso 2: carregamento inicia durante gravação em andamento e conclui depois dela.
          final saveInFlight = Completer<NotificacaoPreferencia>();
          final loadDuringSave = Completer<NotificacaoPreferencia>();
          gateway.onSalvarPreferencias = (_, __) => saveInFlight.future;
          gateway.onBuscarPreferencias = (_) => loadDuringSave.future;

          final saveFuture2 = controller.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: true,
              antecedenciasDias: [3, 0],
            ),
          );
          final loadDuringFuture = controller.carregarPreferencias();

          saveInFlight.complete(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: true,
              antecedenciasDias: [3, 0],
            ),
          );
          await saveFuture2;
          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [3, 0]);

          loadDuringSave.complete(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7, 1],
            ),
          );
          await loadDuringFuture;

          expect(controller.preferencias.receberTelegram, isTrue);
          expect(controller.preferencias.antecedenciasDias, [3, 0]);

          // Caso 3: carregamento inicia durante gravação e termina antes; gravação conclui com canônica.
          final saveInFlight3 = Completer<NotificacaoPreferencia>();
          final loadBeforeSaveFinish = Completer<NotificacaoPreferencia>();
          gateway.onSalvarPreferencias = (_, __) => saveInFlight3.future;
          gateway.onBuscarPreferencias = (_) => loadBeforeSaveFinish.future;

          final saveFuture3 = controller.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7],
            ),
          );
          final loadFuture3 = controller.carregarPreferencias();

          loadBeforeSaveFinish.complete(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: true,
              antecedenciasDias: [3, 0],
            ),
          );
          await loadFuture3;

          saveInFlight3.complete(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7],
            ),
          );
          await saveFuture3;

          expect(controller.preferencias.receberTelegram, isFalse);
          expect(controller.preferencias.antecedenciasDias, [7]);
        },
      );

      test(
        'respeita sessão sem token válido e modo demonstração sem acionar o gateway',
        () async {
          final unauthenticatedSession = _FakeSessionService(
            hasValidToken: false,
            token: null,
          );
          final gatewayOffline = _ControllableNotificacoesGateway();
          final offlineController = NotificacoesController(
            gateway: gatewayOffline,
            sessionService: unauthenticatedSession,
            persistence: InMemoryApoioPersistence(),
          );
          addTearDown(offlineController.dispose);

          await offlineController.carregarPreferencias();
          expect(gatewayOffline.buscarPreferenciasCalls, 0);

          await offlineController.salvarPreferencias(
            const NotificacaoPreferencia(
              receberInterna: true,
              receberTelegram: false,
              antecedenciasDias: [7, 3],
            ),
          );
          expect(gatewayOffline.salvarPreferenciasCalls, 0);
          expect(offlineController.preferencias.receberTelegram, isFalse);
          expect(offlineController.preferencias.antecedenciasDias, [7, 3]);

          final demoGateway = _ControllableNotificacoesGateway();
          final demoController = NotificacoesController(
            gateway: demoGateway,
            sessionService: _FakeSessionService(hasValidToken: true),
            persistence: InMemoryApoioPersistence(),
          );
          addTearDown(demoController.dispose);

          demoController.ativarModoDemonstracaoDev();
          if (demoController.isModoDemonstracao) {
            await demoController.carregarPreferencias();
            expect(demoGateway.buscarPreferenciasCalls, 0);

            await demoController.salvarPreferencias(
              const NotificacaoPreferencia(
                receberInterna: false,
                receberTelegram: false,
                antecedenciasDias: [1, 0],
              ),
            );
            expect(demoGateway.salvarPreferenciasCalls, 0);
            expect(demoController.preferencias.receberInterna, isFalse);
            expect(demoController.preferencias.receberTelegram, isFalse);
            expect(demoController.preferencias.antecedenciasDias, [1, 0]);
          }
        },
      );
    },
  );

  group(
    'NotificacoesPreferenciasDialog — Tema Claro (320/200% e Desktop)',
    () {
      for (final vp in _dialogViewports) {
        testWidgets(
          '${vp.label}: erro de gravação com segunda leitura indisponível preserva preferência confirmada e rascunho, mostra alerta imediato sem releitura e recupera em Tentar novamente',
          (tester) async {
            _configureViewport(tester, vp.size);
            final screenBounds = Rect.fromLTWH(
              0,
              0,
              vp.size.width,
              vp.size.height,
            );

            await _runCapturingFlutterErrors((capturedErrors) async {
              final session = _FakeSessionService();
              final firstSaveCompleter = Completer<NotificacaoPreferencia>();
              final gateway = _ControllableNotificacoesGateway();

              gateway.onSalvarPreferencias = (pref, callIndex) {
                if (callIndex == 1) {
                  return firstSaveCompleter.future;
                }
                gateway.preferencias = pref;
                return Future.value(pref);
              };
              gateway.onBuscarPreferencias = (callIndex) {
                if (callIndex >= 2) {
                  return Future<NotificacaoPreferencia>.error(
                    StateError('Leitura simulada de preferências indisponível.'),
                  );
                }
                return Future.value(gateway.preferencias);
              };

              final controller = NotificacoesController(
                gateway: gateway,
                sessionService: session,
                persistence: InMemoryApoioPersistence(),
              );
              addTearDown(controller.dispose);
              await controller.atualizarContador();

              await tester.pumpWidget(
                _ClaroNotificacoesHost(
                  textScale: vp.textScale,
                  controller: controller,
                ),
              );
              await tester.pumpAndSettle();

              // Abre painel Claro pelo sino e entra nas preferências.
              final bellIconButton = find.descendant(
                of: find.byType(NotificacoesBellButton),
                matching: find.byType(IconButton),
              );
              await _tapVisibleControl(
                tester,
                bellIconButton,
                bounds: screenBounds,
              );

              final panelDialog =
                  find.byKey(const Key('claro_notificacoes_panel_dialog'));
              expect(panelDialog, findsOneWidget);
              final panelBounds = _visibleIntersection(
                tester.getRect(panelDialog),
                screenBounds,
              );

              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: panelDialog,
                  matching: find.byTooltip('Preferências de notificação'),
                ),
                bounds: panelBounds,
              );

              final prefsDialog =
                  find.byKey(const Key('claro_notificacoes_preferencias_dialog'));
              expect(prefsDialog, findsOneWidget);
              expect(gateway.buscarPreferenciasCalls, 1);

              final prefsBounds = _visibleIntersection(
                tester.getRect(prefsDialog),
                screenBounds,
              );
              final prefsScrollable = find.descendant(
                of: prefsDialog,
                matching: find.byType(Scrollable),
              );

              final internaTileFinder = find.descendant(
                of: prefsDialog,
                matching: find.widgetWithText(
                  SwitchListTile,
                  'Notificações internas no TaskFlow',
                ),
              );
              final telegramTileFinder = find.descendant(
                of: prefsDialog,
                matching: find.widgetWithText(
                  SwitchListTile,
                  'Receber avisos via Telegram',
                ),
              );
              final noDiaChipFinder = find.descendant(
                of: prefsDialog,
                matching: find.widgetWithText(FilterChip, 'No dia'),
              );

              // Altera rascunho para receberTelegram=false e [7, 3, 1].
              await _tapVisibleControl(
                tester,
                telegramTileFinder,
                bounds: prefsBounds,
                scrollable: prefsScrollable.evaluate().isNotEmpty
                    ? prefsScrollable.first
                    : null,
              );
              await _tapVisibleControl(
                tester,
                noDiaChipFinder,
                bounds: prefsBounds,
                scrollable: prefsScrollable.evaluate().isNotEmpty
                    ? prefsScrollable.first
                    : null,
              );
              expect(
                tester.widget<SwitchListTile>(telegramTileFinder).value,
                isFalse,
              );
              expect(
                tester.widget<FilterChip>(noDiaChipFinder).selected,
                isFalse,
              );

              final semanticsHandle = tester.ensureSemantics();
              try {
                // Dispara 1ª tentativa de gravação e valida que, enquanto pendente, o controller conserva o confirmado.
                await _tapVisibleControl(
                  tester,
                  find.descendant(
                    of: prefsDialog,
                    matching: find.text('Salvar'),
                  ),
                  bounds: prefsBounds,
                  settle: false,
                );

                expect(gateway.salvarPreferenciasCalls, 1);
                expect(controller.preferencias.receberTelegram, isTrue);
                expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);
                expect(gateway.preferencias.receberTelegram, isTrue);
                expect(gateway.preferencias.antecedenciasDias, [7, 3, 1, 0]);

                // Conclui a 1ª tentativa com erro: deve exibir alerta inline imediatamente sem 2ª leitura remota.
                firstSaveCompleter.completeError(
                  Exception('Falha simulada ao gravar preferências offline.'),
                );
                await tester.pumpAndSettle();

                expect(
                  gateway.buscarPreferenciasCalls,
                  1,
                  reason:
                      'Falha de gravação não deve disparar segunda leitura remota para restaurar o controller.',
                );
                expect(prefsDialog, findsOneWidget);
                expect(find.byType(SnackBar), findsNothing);

                // Estado persistido fictício e controller preservam receberTelegram=true e [7, 3, 1, 0].
                expect(gateway.preferencias.receberInterna, isTrue);
                expect(gateway.preferencias.receberTelegram, isTrue);
                expect(gateway.preferencias.antecedenciasDias, [7, 3, 1, 0]);
                expect(controller.preferencias.receberInterna, isTrue);
                expect(controller.preferencias.receberTelegram, isTrue);
                expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);

                // Rascunho do diálogo permanece intacto (false e [7, 3, 1]).
                expect(
                  tester.widget<SwitchListTile>(internaTileFinder).value,
                  isTrue,
                );
                expect(
                  tester.widget<SwitchListTile>(telegramTileFinder).value,
                  isFalse,
                );
                expect(
                  tester.widget<FilterChip>(noDiaChipFinder).selected,
                  isFalse,
                );

                // Alerta inline visível, legível, hit-testável e anunciado por liveRegion.
                final prefsBoundsAfterError = _visibleIntersection(
                  tester.getRect(prefsDialog),
                  screenBounds,
                );
                final errorBannerFinder = find.descendant(
                  of: prefsDialog,
                  matching: find.byKey(
                    const Key('claro_notificacoes_preferencias_erro_banner'),
                  ),
                );
                expect(errorBannerFinder, findsOneWidget);

                final errorTextFinder = find.descendant(
                  of: errorBannerFinder,
                  matching: find.textContaining('Erro ao salvar preferências'),
                );
                expect(errorTextFinder, findsOneWidget);

                final errorBannerRect = _visibleIntersection(
                  tester.getRect(errorBannerFinder),
                  prefsBoundsAfterError,
                );
                final errorTextRect = _visibleIntersection(
                  tester.getRect(errorTextFinder),
                  prefsBoundsAfterError,
                );
                expect(errorBannerRect.height, greaterThanOrEqualTo(24));
                expect(errorTextRect.height, greaterThanOrEqualTo(12));
                expect(
                  _isHitTestableAt(
                    tester,
                    errorTextFinder,
                    errorTextRect.center,
                  ),
                  isTrue,
                );

                final errorSemanticsFinder = find.descendant(
                  of: prefsDialog,
                  matching: find.byKey(
                    const Key('claro_notificacoes_preferencias_erro_semantics'),
                  ),
                );
                expect(errorSemanticsFinder, findsOneWidget);
                final semanticsWidget =
                    tester.widget<Semantics>(errorSemanticsFinder);
                expect(semanticsWidget.container, isTrue);
                expect(semanticsWidget.properties.liveRegion, isTrue);
                final semanticsText = _collectSemanticsText(
                  tester.getSemantics(errorSemanticsFinder),
                );
                expect(semanticsText, contains('Alerta'));
                expect(semanticsText, contains('Erro ao salvar preferências'));
                expect(semanticsText, contains('Tentar novamente'));

                // Retoma pelo botão Tentar novamente mantendo a leitura indisponível.
                final retryBtnFinder = find.descendant(
                  of: errorBannerFinder,
                  matching: find.byKey(
                    const Key(
                      'claro_notificacoes_preferencias_tentar_novamente_btn',
                    ),
                  ),
                );
                expect(retryBtnFinder, findsOneWidget);
                await _tapVisibleControl(
                  tester,
                  retryBtnFinder,
                  bounds: prefsBoundsAfterError,
                  scrollable: prefsScrollable.evaluate().isNotEmpty
                      ? prefsScrollable.first
                      : null,
                );
              } finally {
                semanticsHandle.dispose();
              }

              expect(gateway.salvarPreferenciasCalls, 2);
              expect(gateway.buscarPreferenciasCalls, 1);
              expect(prefsDialog, findsNothing);
              expect(controller.preferencias.receberInterna, isTrue);
              expect(controller.preferencias.receberTelegram, isFalse);
              expect(controller.preferencias.antecedenciasDias, [7, 3, 1]);
              expect(gateway.preferencias.receberTelegram, isFalse);
              expect(gateway.preferencias.antecedenciasDias, [7, 3, 1]);
              expect(capturedErrors, isEmpty);
            });
          },
        );
      }

      testWidgets(
        '320x640 / 200%: falha aparece imediatamente sem aguardar uma segunda leitura remota bloqueada',
        (tester) async {
          _configureViewport(tester, const Size(320, 640));
          const screenBounds = Rect.fromLTWH(0, 0, 320, 640);

          await _runCapturingFlutterErrors((capturedErrors) async {
            final session = _FakeSessionService();
            final neverCompletesSecondRead =
                Completer<NotificacaoPreferencia>();
            final gateway = _ControllableNotificacoesGateway(
              failNextSavePreferencias: true,
            );
            gateway.onBuscarPreferencias = (callIndex) {
              if (callIndex == 1) {
                return Future.value(gateway.preferencias);
              }
              return neverCompletesSecondRead.future;
            };

            final controller = NotificacoesController(
              gateway: gateway,
              sessionService: session,
              persistence: InMemoryApoioPersistence(),
            );
            addTearDown(controller.dispose);

            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: TaskFlowTheme.light(),
                builder: (context, child) {
                  final mq = MediaQuery.of(context);
                  return MediaQuery(
                    data: mq.copyWith(textScaler: const TextScaler.linear(2.0)),
                    child: child!,
                  );
                },
                home: Scaffold(
                  body: NotificacoesPreferenciasDialog(controller: controller),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final prefsDialog =
                find.byKey(const Key('claro_notificacoes_preferencias_dialog'));
            final prefsBounds = _visibleIntersection(
              tester.getRect(prefsDialog),
              screenBounds,
            );
            final prefsScrollable = find.descendant(
              of: prefsDialog,
              matching: find.byType(Scrollable),
            );

            await _tapVisibleControl(
              tester,
              find.widgetWithText(
                SwitchListTile,
                'Receber avisos via Telegram',
              ),
              bounds: prefsBounds,
              scrollable: prefsScrollable.evaluate().isNotEmpty
                  ? prefsScrollable.first
                  : null,
            );
            await _tapVisibleControl(
              tester,
              find.descendant(of: prefsDialog, matching: find.text('Salvar')),
              bounds: prefsBounds,
            );

            expect(gateway.salvarPreferenciasCalls, 1);
            expect(gateway.buscarPreferenciasCalls, 1);
            expect(
              find.byKey(const Key('claro_notificacoes_preferencias_erro_banner')),
              findsOneWidget,
            );
            expect(
              find.byKey(
                const Key('claro_notificacoes_preferencias_tentar_novamente_btn'),
              ),
              findsOneWidget,
            );
            expect(controller.preferencias.receberTelegram, isTrue);
            expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);
            expect(capturedErrors, isEmpty);
          });
        },
      );

      testWidgets(
        'diálogo Claro preserva rascunho durante carregamento inicial concorrente e aplica preferência canônica na confirmação',
        (tester) async {
          _configureViewport(tester, const Size(1440, 900));
          const screenBounds = Rect.fromLTWH(0, 0, 1440, 900);

          await _runCapturingFlutterErrors((capturedErrors) async {
            final session = _FakeSessionService();
            final initialLoadCompleter = Completer<NotificacaoPreferencia>();
            final gateway = _ControllableNotificacoesGateway(
              failNextSavePreferencias: true,
              canonicalizeOnSave: (_) => const NotificacaoPreferencia(
                receberInterna: true,
                receberTelegram: false,
                antecedenciasDias: [7, 1],
              ),
            );
            gateway.onBuscarPreferencias = (callIndex) {
              if (callIndex == 1) {
                return initialLoadCompleter.future;
              }
              return Future.value(gateway.preferencias);
            };

            final controller = NotificacoesController(
              gateway: gateway,
              sessionService: session,
              persistence: InMemoryApoioPersistence(),
            );
            addTearDown(controller.dispose);

            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: TaskFlowTheme.light(),
                home: Builder(
                  builder: (context) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (_) => NotificacoesPreferenciasDialog(
                              controller: controller,
                            ),
                          );
                        },
                        child: const Text('Abrir preferências'),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            await _tapVisibleControl(
              tester,
              find.text('Abrir preferências'),
              bounds: screenBounds,
            );

            final prefsDialog =
                find.byKey(const Key('claro_notificacoes_preferencias_dialog'));
            expect(prefsDialog, findsOneWidget);
            final prefsBounds = _visibleIntersection(
              tester.getRect(prefsDialog),
              screenBounds,
            );

            final telegramTileFinder = find.descendant(
              of: prefsDialog,
              matching: find.widgetWithText(
                SwitchListTile,
                'Receber avisos via Telegram',
              ),
            );
            final noDiaChipFinder = find.descendant(
              of: prefsDialog,
              matching: find.widgetWithText(FilterChip, 'No dia'),
            );

            // Usuário edita rascunho enquanto o carregamento inicial ainda está em andamento.
            await _tapVisibleControl(
              tester,
              telegramTileFinder,
              bounds: prefsBounds,
            );
            await _tapVisibleControl(
              tester,
              noDiaChipFinder,
              bounds: prefsBounds,
            );

            // Primeira gravação falha; alerta inline aparece e rascunho é preservado.
            await _tapVisibleControl(
              tester,
              find.descendant(of: prefsDialog, matching: find.text('Salvar')),
              bounds: prefsBounds,
            );
            expect(
              find.byKey(const Key('claro_notificacoes_preferencias_erro_banner')),
              findsOneWidget,
            );

            // Carregamento inicial resolve tarde com estado antigo, mas não sobrescreve o rascunho do diálogo.
            initialLoadCompleter.complete(
              const NotificacaoPreferencia(
                receberInterna: true,
                receberTelegram: true,
                antecedenciasDias: [7, 3, 1, 0],
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.widget<SwitchListTile>(telegramTileFinder).value,
              isFalse,
            );
            expect(
              tester.widget<FilterChip>(noDiaChipFinder).selected,
              isFalse,
            );
            expect(controller.preferencias.receberTelegram, isTrue);
            expect(controller.preferencias.antecedenciasDias, [7, 3, 1, 0]);

            // Nova tentativa confirma e o controller assume a preferência canônica devolvida pelo serviço ([7, 1]).
            final prefsBoundsAfterError = _visibleIntersection(
              tester.getRect(prefsDialog),
              screenBounds,
            );
            final prefsScrollable = find.descendant(
              of: prefsDialog,
              matching: find.byType(Scrollable),
            );
            await _tapVisibleControl(
              tester,
              find.byKey(
                const Key('claro_notificacoes_preferencias_tentar_novamente_btn'),
              ),
              bounds: prefsBoundsAfterError,
              scrollable: prefsScrollable.evaluate().isNotEmpty
                  ? prefsScrollable.first
                  : null,
            );

            expect(prefsDialog, findsNothing);
            expect(gateway.salvarPreferenciasCalls, 2);
            expect(controller.preferencias.receberInterna, isTrue);
            expect(controller.preferencias.receberTelegram, isFalse);
            expect(controller.preferencias.antecedenciasDias, [7, 1]);
            expect(capturedErrors, isEmpty);
          });
        },
      );
    },
  );
}
