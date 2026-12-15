import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/data/services/apoios_auth_session_service.dart';
import 'package:task2026/features/notificacoes/data/notificacoes_gateway_service.dart';
import 'package:task2026/features/notificacoes/domain/models/notificacao_interna.dart';
import 'package:task2026/features/notificacoes/presentation/notificacoes_controller.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacao_card.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_bell_button.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_panel_dialog.dart';
import 'package:task2026/features/notificacoes/presentation/widgets/notificacoes_preferencias_dialog.dart';
import 'package:task2026/widgets/header_bar.dart';

class _FakeSessionService extends ChangeNotifier
    implements ApoiosAuthSessionService {
  @override
  String? get currentToken => 'fake-offline-token';

  @override
  String? get currentUserId => 'user-ficticio-1';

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

class _FixtureNotificacoesGateway implements NotificacoesGatewayService {
  List<NotificacaoInterna> items;
  NotificacaoPreferencia preferencias;
  bool failNextLoad;
  bool failNextSavePreferencias;
  final List<String> markedReadIds = [];
  int listCalls = 0;
  int? lastRequestedOffset;
  int markAllReadCalls = 0;
  int savePreferenciasCalls = 0;

  _FixtureNotificacoesGateway({
    required List<NotificacaoInterna> initialItems,
    NotificacaoPreferencia? initialPreferencias,
    this.failNextLoad = false,
    this.failNextSavePreferencias = false,
  })  : items = List<NotificacaoInterna>.from(initialItems),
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
    listCalls++;
    lastRequestedOffset = offset;
    if (failNextLoad) {
      failNextLoad = false;
      throw Exception('Falha simulada ao carregar notificações offline.');
    }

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
    markedReadIds.add(notificacaoId);
    final now = DateTime(2026, 12, 13, 12, 0);
    items = items
        .map(
          (n) => n.id == notificacaoId ? n.copyWith(lida: true, lidaEm: now) : n,
        )
        .toList();
  }

  @override
  Future<void> marcarTodasComoLidas() async {
    markAllReadCalls++;
    final now = DateTime(2026, 12, 13, 12, 5);
    items = items
        .map((n) => n.lida ? n : n.copyWith(lida: true, lidaEm: now))
        .toList();
  }

  @override
  Future<NotificacaoPreferencia> buscarPreferencias() async => preferencias;

  @override
  Future<NotificacaoPreferencia> salvarPreferencias(
    NotificacaoPreferencia pref,
  ) async {
    savePreferenciasCalls++;
    if (failNextSavePreferencias) {
      failNextSavePreferencias = false;
      throw Exception('Falha simulada ao gravar preferências offline.');
    }
    preferencias = pref;
    return pref;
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
      mensagem:
          'Atividade: Inspeção termográfica SE Horizonte\n'
          'Necessidade: Caminhão Munck 12t com operador\n'
          'Período necessário: 14/12 a 16/12\n'
          'Criticidade: Essencial',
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
      categoria: 'NEGOCIACAO',
      eventoTipo: 'CONTRAPROPOSTA_ENVIADA',
      severidade: 'ATENCAO',
      titulo: 'CONTRAPROPOSTA DE APOIO',
      mensagem:
          'Atividade: Roço de faixa LT 230kV Norte\n'
          'Necessidade: Trator com roçadeira hidráulica\n'
          'Período proposto: 15/12 a 17/12\n'
          'Criticidade: Essencial',
      entidadeTipo: 'SOLICITACAO',
      entidadeId: 'fx-sol-1',
      solicitacaoId: 'fx-sol-1',
      unidadeOrigemNome: 'Divisão de Frota',
      unidadeDestinoNome: 'Divisão de Linhas',
      lida: false,
      createdAt: DateTime(2026, 12, 13, 10, 35),
    ),
    NotificacaoInterna(
      id: 'fx-notif-2',
      categoria: 'PRAZO',
      eventoTipo: 'ALERTA_PRAZO_APOIO',
      severidade: 'RISCO',
      titulo: 'LEMBRETE DE PRAZO OPERACIONAL',
      mensagem:
          'Atividade: Vistoria de proteção de barramento\n'
          'Necessidade: Revisão de cronograma antes da janela programada',
      entidadeTipo: 'TASK',
      entidadeId: 'fx-task-2',
      taskId: 'fx-task-2',
      unidadeOrigemNome: 'Engenharia de Proteção',
      lida: false,
      createdAt: DateTime(2026, 12, 12, 17, 15),
    ),
    NotificacaoInterna(
      id: 'fx-notif-3',
      categoria: 'ALTERACAO',
      eventoTipo: 'ATIVIDADE_REPROGRAMADA',
      severidade: 'RISCO',
      titulo: 'ATENÇÃO — APOIO OPERACIONAL EM RISCO',
      mensagem:
          'Atividade: Manutenção de disjuntor 500kV\n'
          'Necessidade: Equipe de manobra em subestação\n'
          'Período necessário: 18/12 a 20/12\n'
          'Criticidade: Bloqueante',
      entidadeTipo: 'SOLICITACAO',
      entidadeId: 'fx-sol-3',
      solicitacaoId: 'fx-sol-3',
      unidadeOrigemNome: 'Manutenção SE Sul',
      unidadeDestinoNome: 'Operação Regional',
      lida: true,
      lidaEm: DateTime(2026, 12, 12, 16, 0),
      createdAt: DateTime(2026, 12, 12, 14, 5),
    ),
    NotificacaoInterna(
      id: 'fx-notif-4',
      categoria: 'PROGRAMACAO',
      eventoTipo: 'ATIVIDADE_APOIO_CRIADA',
      severidade: 'INFO',
      titulo: 'APOIO PROGRAMADO',
      mensagem:
          'Atividade: Substituição de isoladores LT 138kV\n'
          'Necessidade: Guindaste 25t alocado com cobertura integral',
      entidadeTipo: 'SOLICITACAO',
      entidadeId: 'fx-sol-4',
      solicitacaoId: 'fx-sol-4',
      unidadeOrigemNome: 'Divisão de Frota',
      lida: true,
      lidaEm: DateTime(2026, 12, 11, 13, 0),
      createdAt: DateTime(2026, 12, 11, 11, 20),
    ),
  ];
}

List<NotificacaoInterna> _buildPaginatedFixtureNotificacoes({int total = 33}) {
  final base = _buildFixtureNotificacoes();
  final extraCount = total - base.length;
  final anchor = DateTime(2026, 12, 11, 10, 0);
  for (int i = 0; i < extraCount; i++) {
    final numItem = base.length + 1;
    final isLast = i == extraCount - 1;
    base.add(
      NotificacaoInterna(
        id: 'fx-notif-extra-$numItem',
        categoria: 'PROGRAMACAO',
        eventoTipo: 'ATIVIDADE_APOIO_CRIADA',
        severidade: 'INFO',
        titulo: 'HISTÓRICO OPERACIONAL #$numItem',
        mensagem: isLast
            ? 'Atividade: Inspeção complementar página 2 — item $numItem\n'
                'Necessidade: Conferência de histórico paginado'
            : 'Atividade: Registro histórico de apoio #$numItem\n'
                'Necessidade: Acompanhamento programado de equipe',
        entidadeTipo: 'TASK',
        entidadeId: 'fx-task-extra-$numItem',
        taskId: 'fx-task-extra-$numItem',
        unidadeOrigemNome: 'Divisão de Programação',
        lida: true,
        lidaEm: anchor.subtract(Duration(hours: i)),
        createdAt: anchor.subtract(Duration(hours: i)),
      ),
    );
  }
  return base;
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

const _viewportMatrix = <_ViewportCase>[
  _ViewportCase(
    label: '320x640 / 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    label: '390x844 / 160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '768x900 / 160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '1440x900 / 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

class _NotificacoesEntryHost extends StatefulWidget {
  final ThemeData theme;
  final double textScale;
  final NotificacoesController controller;
  final bool useLightHeaderBar;
  final Future<void> Function(NotificacaoInterna notificacao)? onSelecionar;

  const _NotificacoesEntryHost({
    required this.theme,
    required this.textScale,
    required this.controller,
    this.useLightHeaderBar = true,
    this.onSelecionar,
  });

  @override
  State<_NotificacoesEntryHost> createState() => _NotificacoesEntryHostState();
}

class _NotificacoesEntryHostState extends State<_NotificacoesEntryHost> {
  String _ultimoDestino = 'Nenhum destino aberto';

  Future<void> _handleSelecionar(NotificacaoInterna n) async {
    if (widget.onSelecionar != null) {
      await widget.onSelecionar!(n);
    }
    if (!mounted) return;
    setState(() {
      _ultimoDestino = n.solicitacaoId != null
          ? 'Solicitação aberta: ${n.solicitacaoId}'
          : 'Atividade aberta: ${n.taskId}';
    });
  }

  Widget _buildBell(BuildContext dialogContext) {
    return NotificacoesBellButton(
      controller: widget.controller,
      onPressed: () {
        showDialog<void>(
          context: dialogContext,
          builder: (_) => NotificacoesPanelDialog(
            controller: widget.controller,
            onSelecionar: _handleSelecionar,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: widget.theme,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(widget.textScale),
          ),
          child: child!,
        );
      },
      home: Builder(
        builder: (homeContext) {
          final bell = _buildBell(homeContext);
          if (widget.useLightHeaderBar) {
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
                  Expanded(
                    child: Center(
                      child: Text(_ultimoDestino),
                    ),
                  ),
                ],
              ),
            );
          }

          return Scaffold(
            appBar: AppBar(
              title: const Text('TaskFlow'),
              actions: [bell],
            ),
            body: Center(
              child: Text(_ultimoDestino),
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

Finder _expectBellReadyAndEnabled(
  WidgetTester tester, {
  required Rect screenBounds,
  int expectedUnreadCount = 3,
}) {
  final bellWidgetFinder = find.byType(NotificacoesBellButton);
  expect(bellWidgetFinder, findsOneWidget);

  final bellIconButtonFinder = find.descendant(
    of: bellWidgetFinder,
    matching: find.byType(IconButton),
  );
  expect(bellIconButtonFinder, findsOneWidget);

  final iconButton = tester.widget<IconButton>(bellIconButtonFinder);
  expect(
    iconButton.onPressed,
    isNotNull,
    reason: 'IconButton do sino não pode ficar desabilitado no host.',
  );

  final bellRect = tester.getRect(bellIconButtonFinder);
  final visibleRect = _visibleIntersection(bellRect, screenBounds);
  expect(
    visibleRect.width,
    greaterThanOrEqualTo(36),
    reason: 'Área tocável horizontal do sino está vazia ou colapsada.',
  );
  expect(
    visibleRect.height,
    greaterThanOrEqualTo(36),
    reason: 'Área tocável vertical do sino está vazia ou colapsada.',
  );
  expect(
    _isHitTestableAt(tester, bellIconButtonFinder, visibleRect.center),
    isTrue,
    reason:
        'Centro do IconButton do sino não está hit-testável antes de abrir o painel.',
  );

  if (expectedUnreadCount > 0) {
    final expectedTooltip =
        'Notificações operacionais ($expectedUnreadCount não lida${expectedUnreadCount > 1 ? 's' : ''})';
    expect(find.byTooltip(expectedTooltip), findsOneWidget);

    final badgeText = expectedUnreadCount > 99 ? '99+' : '$expectedUnreadCount';
    final badgeFinder = find.descendant(
      of: bellWidgetFinder,
      matching: find.text(badgeText),
    );
    expect(badgeFinder, findsOneWidget);

    final badgeCenter = tester.getCenter(badgeFinder);
    expect(
      _isHitTestableAt(tester, bellIconButtonFinder, badgeCenter),
      isTrue,
      reason:
          'Badge do contador não pode interceptar o toque destinado ao IconButton do sino.',
    );
  }

  return bellIconButtonFinder;
}

Future<void> _expectBellKeyboardFocusOpensPanel(
  WidgetTester tester, {
  required Finder bellIconButtonFinder,
  required Finder expectedDialogFinder,
  required Rect screenBounds,
}) async {
  final bellIconElement = tester.element(
    find.descendant(of: bellIconButtonFinder, matching: find.byType(Icon)),
  );
  final bellFocusNode = Focus.of(bellIconElement);
  expect(
    bellFocusNode.canRequestFocus,
    isTrue,
    reason: 'Botão do sino deve aceitar foco de teclado.',
  );
  bellFocusNode.requestFocus();
  await tester.pump();
  expect(
    bellFocusNode.hasPrimaryFocus,
    isTrue,
    reason: 'Botão do sino não recebeu foco primário.',
  );

  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  expect(
    expectedDialogFinder,
    findsOneWidget,
    reason: 'Ativação por teclado (Enter) com foco no sino deve abrir o painel.',
  );

  final reopenedBounds = _visibleIntersection(
    tester.getRect(expectedDialogFinder),
    screenBounds,
  );
  await _tapVisibleControl(
    tester,
    find.descendant(
      of: expectedDialogFinder,
      matching: find.byTooltip('Fechar'),
    ),
    bounds: reopenedBounds,
  );
  expect(expectedDialogFinder, findsNothing);
}

Finder _findClaroPanelScrollable(Finder dialogFinder) {
  final scrollViewFinder = find.descendant(
    of: dialogFinder,
    matching: find.byKey(const Key('claro_notificacoes_scroll_view')),
  );
  expect(
    scrollViewFinder,
    findsOneWidget,
    reason:
        'Painel Claro deve expor exatamente uma lista rolável principal identificada por chave.',
  );
  final scrollableFinder = find.descendant(
    of: scrollViewFinder,
    matching: find.byType(Scrollable),
  );
  expect(
    scrollableFinder,
    findsOneWidget,
    reason:
        'A lista rolável principal do painel Claro deve conter exatamente um Scrollable.',
  );
  return scrollableFinder;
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
  bool preferScrollUp = false,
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
      final firstDelta = Offset(0, preferScrollUp ? stepDy : -stepDy);
      final secondDelta = Offset(0, preferScrollUp ? -stepDy : stepDy);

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

      visible = await dragUntilVisible(firstDelta);
      if (visible != Rect.zero) return visible;

      visible = await dragUntilVisible(secondDelta);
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
  bool preferScrollUp = false,
  int maxDrags = 12,
}) async {
  final visibleRect = await _ensureVisibleInside(
    tester,
    target,
    bounds: bounds,
    scrollable: scrollable,
    preferScrollUp: preferScrollUp,
    maxDrags: maxDrags,
  );
  expect(
    visibleRect,
    isNot(Rect.zero),
    reason: 'Controle não ficou visível/tocável dentro de $bounds: $target',
  );
  await tester.tapAt(visibleRect.center);
  await tester.pumpAndSettle();
}

void _expectDateVisibleAndNotTruncated(
  WidgetTester tester, {
  required String formattedDate,
  required Finder cardFinder,
  required Rect dialogBounds,
}) {
  expect(cardFinder, findsOneWidget);
  final dateTextFinder = find.descendant(
    of: cardFinder,
    matching: find.text(formattedDate),
  );
  expect(dateTextFinder, findsOneWidget);

  final cardRect = tester.getRect(cardFinder);
  final dateRect = tester.getRect(dateTextFinder);
  final renderParagraph = tester.renderObject<RenderParagraph>(dateTextFinder);

  expect(
    renderParagraph.didExceedMaxLines,
    isFalse,
    reason: 'Data "$formattedDate" excedeu maxLines e foi truncada.',
  );
  expect(
    renderParagraph.size.width,
    greaterThanOrEqualTo(
      renderParagraph.getMaxIntrinsicWidth(double.infinity) - 1.0,
    ),
    reason: 'Data "$formattedDate" sofreu recorte horizontal.',
  );
  expect(
    dateRect.left,
    greaterThanOrEqualTo(cardRect.left - 0.5),
    reason: 'Data "$formattedDate" ultrapassou a borda esquerda do cartão.',
  );
  expect(
    dateRect.right,
    lessThanOrEqualTo(cardRect.right + 0.5),
    reason: 'Data "$formattedDate" ultrapassou a borda direita do cartão.',
  );
  expect(
    dateTextFinder.hitTestable(),
    findsOneWidget,
    reason: 'Data "$formattedDate" não está visível/interativa na área visível.',
  );
  expect(
    _visibleIntersection(dateRect, dialogBounds).height,
    greaterThan(0),
    reason: 'Data "$formattedDate" não está visível dentro do diálogo.',
  );
}

void _expectSwitchTilesOnDedicatedMaterial(
  WidgetTester tester, {
  required Finder prefsDialog,
}) {
  final lightColors = TFSemanticColors.light();
  const standardRadius = TFRadius();
  final groupMaterialFinder = find.descendant(
    of: prefsDialog,
    matching: find.byKey(
      const Key('claro_notificacoes_preferencias_switches_group'),
    ),
  );
  expect(
    groupMaterialFinder,
    findsOneWidget,
    reason:
        'Os dois SwitchListTile devem compartilhar um Material de grupo dedicado no diálogo Claro.',
  );

  final groupMaterial = tester.widget<Material>(groupMaterialFinder);
  expect(groupMaterial.color, lightColors.background);
  expect(groupMaterial.clipBehavior, Clip.antiAlias);
  expect(groupMaterial.shape, isA<RoundedRectangleBorder>());
  final shape = groupMaterial.shape! as RoundedRectangleBorder;
  expect(shape.side.color, lightColors.borderSubtle);
  expect(shape.borderRadius, BorderRadius.circular(standardRadius.md));

  final tiles = find.descendant(
    of: prefsDialog,
    matching: find.byType(SwitchListTile),
  );
  expect(tiles, findsNWidgets(2));

  final tilesInsideGroup = find.descendant(
    of: groupMaterialFinder,
    matching: find.byType(SwitchListTile),
  );
  expect(
    tilesInsideGroup,
    findsNWidgets(2),
    reason:
        'Ambos os SwitchListTile devem estar dentro do Material de grupo com fundo e recorte.',
  );

  for (int i = 0; i < 2; i++) {
    Material? nearestMaterial;
    tester.element(tiles.at(i)).visitAncestorElements((ancestor) {
      if (ancestor.widget is Material) {
        nearestMaterial = ancestor.widget as Material;
        return false;
      }
      return true;
    });
    expect(
      nearestMaterial,
      same(groupMaterial),
      reason:
          'O ancestral Material imediato do SwitchListTile #$i deve ser o Material de grupo dedicado.',
    );
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group(
    'NotificacoesPanelDialog — Tema Claro na matriz responsiva (HeaderBar + sino real)',
    () {
      for (final vp in _viewportMatrix) {
        testWidgets(
          '${vp.label}: sino habilitado no HeaderBar Claro, gesto e foco reais, filtros, preferências (salvar/cancelar), marcar todas e fechar',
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
              final gateway = _FixtureNotificacoesGateway(
                initialItems: _buildFixtureNotificacoes(),
              );
              final controller = NotificacoesController(
                gateway: gateway,
                sessionService: session,
                persistence: InMemoryApoioPersistence(),
              );
              addTearDown(controller.dispose);
              await controller.atualizarContador();

              await tester.pumpWidget(
                _NotificacoesEntryHost(
                  theme: TaskFlowTheme.light(),
                  textScale: vp.textScale,
                  controller: controller,
                  useLightHeaderBar: true,
                ),
              );
              await tester.pumpAndSettle();

              final scaffoldContext = tester.element(find.byType(Scaffold));
              expect(
                HeaderBar.shouldUseLightAtividadesLayout(
                  scaffoldContext,
                  isAtividadesScreen: true,
                  isLightThemeSelected: true,
                ),
                isTrue,
              );
              expect(find.byType(HeaderBarLightAtividadesLayout), findsOneWidget);

              // 1. Sino real no HeaderBar Claro com contador 3, habilitado e tocável (inclusive sobre o badge)
              final bellFinder = _expectBellReadyAndEnabled(
                tester,
                screenBounds: screenBounds,
                expectedUnreadCount: 3,
              );
              await _tapVisibleControl(
                tester,
                bellFinder,
                bounds: screenBounds,
              );

              // 2. Painel Claro TFDS aberto sem erros ou overflow
              final dialogFinder =
                  find.byKey(const Key('claro_notificacoes_panel_dialog'));
              expect(dialogFinder, findsOneWidget);
              expect(find.text('Notificações Operacionais'), findsOneWidget);
              expect(find.text('3 não lidas'), findsOneWidget);
              expect(capturedErrors, isEmpty);

              final dialogBounds = _visibleIntersection(
                tester.getRect(dialogFinder),
                screenBounds,
              );
              final panelScrollable = find.descendant(
                of: dialogFinder,
                matching: find.byType(Scrollable),
              );

              // 3. Data do cartão visível e sem truncamento após rolagem
              final firstDateText = DateFormat('dd/MM HH:mm').format(
                DateTime(2026, 12, 13, 11, 49),
              );
              final firstCardFinder = find.ancestor(
                of: find.text('Inspeção termográfica SE Horizonte'),
                matching: find.byType(NotificacaoCard),
              );
              await _ensureVisibleInside(
                tester,
                find.descendant(
                  of: firstCardFinder,
                  matching: find.text(firstDateText),
                ),
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
              );
              _expectDateVisibleAndNotTruncated(
                tester,
                formattedDate: firstDateText,
                cardFinder: firstCardFinder,
                dialogBounds: dialogBounds,
              );

              // 4. Ativa filtro "Não lidas" e categoria "Solicitações"
              await _tapVisibleControl(
                tester,
                find.widgetWithText(ChoiceChip, 'Não lidas (3)'),
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
                preferScrollUp: true,
              );
              expect(controller.apenasNaoLidas, isTrue);
              expect(controller.notificacoesFiltradas.length, 3);

              final dropdownFinder = find.descendant(
                of: dialogFinder,
                matching: find.byType(DropdownButtonFormField<String>),
              );
              await _tapVisibleControl(
                tester,
                dropdownFinder,
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
                preferScrollUp: true,
              );

              final menuScrollable = find.byType(Scrollable).last;
              await _tapVisibleControl(
                tester,
                find.text('Solicitações').last,
                bounds: screenBounds,
                scrollable: menuScrollable,
              );
              expect(controller.categoriaFiltro, 'SOLICITACAO');
              expect(controller.notificacoesFiltradas.length, 1);

              // 5. Preferências: abre sem diagnóstico de ListTile/Material, salva e depois testa cancelar
              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: dialogFinder,
                  matching: find.byTooltip('Preferências de notificação'),
                ),
                bounds: dialogBounds,
              );

              final prefsDialog =
                  find.byKey(const Key('claro_notificacoes_preferencias_dialog'));
              expect(prefsDialog, findsOneWidget);
              expect(find.byType(NotificacoesPreferenciasDialog), findsOneWidget);
              expect(
                capturedErrors,
                isEmpty,
                reason:
                    'Diálogo Claro de preferências não deve emitir erro de Material/ListTile ou overflow.',
              );
              _expectSwitchTilesOnDedicatedMaterial(
                tester,
                prefsDialog: prefsDialog,
              );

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
                find.widgetWithText(FilterChip, '3 dia(s) antes'),
                bounds: prefsBounds,
                scrollable: prefsScrollable.evaluate().isNotEmpty
                    ? prefsScrollable.first
                    : null,
              );

              await _tapVisibleControl(
                tester,
                find.widgetWithText(FilterChip, 'No dia'),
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

              expect(prefsDialog, findsNothing);
              expect(gateway.savePreferenciasCalls, 1);
              expect(controller.preferencias.receberInterna, isTrue);
              expect(controller.preferencias.receberTelegram, isFalse);
              expect(controller.preferencias.antecedenciasDias, [7, 1]);
              expect(capturedErrors, isEmpty);

              // Reabre preferências, altera estados e cancela sem persistir
              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: dialogFinder,
                  matching: find.byTooltip('Preferências de notificação'),
                ),
                bounds: dialogBounds,
              );
              expect(prefsDialog, findsOneWidget);
              final prefsBoundsCancel = _visibleIntersection(
                tester.getRect(prefsDialog),
                screenBounds,
              );
              final prefsScrollableCancel = find.descendant(
                of: prefsDialog,
                matching: find.byType(Scrollable),
              );

              await _tapVisibleControl(
                tester,
                find.widgetWithText(
                  SwitchListTile,
                  'Receber avisos via Telegram',
                ),
                bounds: prefsBoundsCancel,
                scrollable: prefsScrollableCancel.evaluate().isNotEmpty
                    ? prefsScrollableCancel.first
                    : null,
              );
              await _tapVisibleControl(
                tester,
                find.widgetWithText(FilterChip, '7 dia(s) antes'),
                bounds: prefsBoundsCancel,
                scrollable: prefsScrollableCancel.evaluate().isNotEmpty
                    ? prefsScrollableCancel.first
                    : null,
              );
              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: prefsDialog,
                  matching: find.text('Cancelar'),
                ),
                bounds: prefsBoundsCancel,
              );

              expect(prefsDialog, findsNothing);
              expect(gateway.savePreferenciasCalls, 1);
              expect(controller.preferencias.receberTelegram, isFalse);
              expect(controller.preferencias.antecedenciasDias, [7, 1]);
              expect(capturedErrors, isEmpty);

              // 6. Marcar todas como lidas com filtros ativos -> estado vazio -> Limpar filtros -> volta à lista
              await _tapVisibleControl(
                tester,
                find.text('Marcar todas como lidas'),
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
                preferScrollUp: true,
              );

              expect(gateway.markAllReadCalls, 1);
              expect(controller.naoLidas, 0);
              expect(find.text('Em dia'), findsOneWidget);
              expect(find.text('Não lidas (0)'), findsOneWidget);
              expect(
                find.text(
                  'Nenhuma notificação encontrada para os filtros selecionados.',
                ),
                findsOneWidget,
              );
              expect(capturedErrors, isEmpty);

              final limparFiltrosFinder =
                  find.byKey(const Key('claro_notificacoes_limpar_filtros_btn'));
              await _tapVisibleControl(
                tester,
                limparFiltrosFinder,
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
              );

              expect(controller.apenasNaoLidas, isFalse);
              expect(controller.categoriaFiltro, isNull);
              expect(controller.notificacoesFiltradas.length, 5);
              expect(find.text('Todas as categorias'), findsOneWidget);

              await _ensureVisibleInside(
                tester,
                find.text('Inspeção termográfica SE Horizonte'),
                bounds: dialogBounds,
                scrollable: panelScrollable.evaluate().isNotEmpty
                    ? panelScrollable.first
                    : null,
              );
              expect(
                find.text('Inspeção termográfica SE Horizonte'),
                findsOneWidget,
              );

              // 7. Fecha o painel pelo botão Fechar do cabeçalho
              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: dialogFinder,
                  matching: find.byTooltip('Fechar'),
                ),
                bounds: dialogBounds,
              );
              expect(dialogFinder, findsNothing);
              expect(find.text('Notificações Operacionais'), findsNothing);

              // 8. Valida foco real de teclado no sino + ativação por Enter
              await _expectBellKeyboardFocusOpensPanel(
                tester,
                bellIconButtonFinder: bellFinder,
                expectedDialogFinder: dialogFinder,
                screenBounds: screenBounds,
              );
              expect(capturedErrors, isEmpty);
            });
          },
        );
      }
    },
  );

  group(
    'NotificacoesPanelDialog — Paginação, erro de gravação, leitura individual e recuperação (Claro)',
    () {
      final paginationAndWriteErrorViewports = <_ViewportCase>[
        _viewportMatrix.first, // 320x640 / 200%
        _viewportMatrix.last, // 1440x900 / 100%
      ];

      for (final vp in paginationAndWriteErrorViewports) {
        testWidgets(
          '${vp.label}: pagina com Carregar anteriores e trata erro de gravação nas preferências com recuperação',
          (tester) async {
            _configureViewport(tester, vp.size);
            final screenBounds = Rect.fromLTWH(
              0,
              0,
              vp.size.width,
              vp.size.height,
            );

            await _runCapturingFlutterErrors((capturedErrors) async {
              const totalItems = 33;
              final session = _FakeSessionService();
              final gateway = _FixtureNotificacoesGateway(
                initialItems: _buildPaginatedFixtureNotificacoes(
                  total: totalItems,
                ),
                failNextSavePreferencias: true,
              );
              final controller = NotificacoesController(
                gateway: gateway,
                sessionService: session,
                persistence: InMemoryApoioPersistence(),
              );
              addTearDown(controller.dispose);
              await controller.atualizarContador();

              await tester.pumpWidget(
                _NotificacoesEntryHost(
                  theme: TaskFlowTheme.light(),
                  textScale: vp.textScale,
                  controller: controller,
                  useLightHeaderBar: true,
                ),
              );
              await tester.pumpAndSettle();

              final bellFinder = _expectBellReadyAndEnabled(
                tester,
                screenBounds: screenBounds,
                expectedUnreadCount: 3,
              );
              await _tapVisibleControl(
                tester,
                bellFinder,
                bounds: screenBounds,
              );

              final dialogFinder =
                  find.byKey(const Key('claro_notificacoes_panel_dialog'));
              expect(dialogFinder, findsOneWidget);
              final dialogBounds = _visibleIntersection(
                tester.getRect(dialogFinder),
                screenBounds,
              );
              final panelScrollable = _findClaroPanelScrollable(dialogFinder);

              // 1. Paginação real: página 1 com temMais=true -> Carregar anteriores -> 33 itens
              final firstPageCount = controller.notificacoesFiltradas.length;
              expect(firstPageCount, greaterThan(0));
              expect(firstPageCount, lessThan(totalItems));
              expect(controller.temMais, isTrue);

              await _tapVisibleControl(
                tester,
                find.text('Carregar anteriores'),
                bounds: dialogBounds,
                scrollable: panelScrollable,
                maxDrags: 80,
              );

              expect(controller.notificacoesFiltradas.length, totalItems);
              expect(controller.temMais, isFalse);
              expect(gateway.lastRequestedOffset, firstPageCount);
              expect(find.text('Carregar anteriores'), findsNothing);

              final lastIndex = totalItems - 1;
              final lastCardFinder = find.descendant(
                of: dialogFinder,
                matching: find.byKey(
                  ValueKey('claro_notificacao_item_$lastIndex'),
                ),
              );
              final lastItemTextFinder = find.descendant(
                of: lastCardFinder,
                matching: find.text(
                  'Inspeção complementar página 2 — item $totalItems',
                ),
              );

              final visibleLastItemRect = await _ensureVisibleInside(
                tester,
                lastItemTextFinder,
                bounds: dialogBounds,
                scrollable: panelScrollable,
                maxDrags: 80,
              );
              expect(
                lastCardFinder,
                findsOneWidget,
                reason:
                    'O último cartão paginado (índice $lastIndex) deve estar montado após rolagem real.',
              );
              expect(
                lastItemTextFinder,
                findsOneWidget,
                reason:
                    'O texto do último item paginado (#$totalItems) deve estar montado na árvore.',
              );
              expect(
                visibleLastItemRect,
                isNot(Rect.zero),
                reason:
                    'O texto do último item paginado (#$totalItems) deve ficar visível e hit-testável dentro do painel.',
              );
              final visibleLastCardRect = _visibleIntersection(
                tester.getRect(lastCardFinder),
                dialogBounds,
              );
              expect(visibleLastCardRect.height, greaterThanOrEqualTo(10));
              expect(
                _isHitTestableAt(
                  tester,
                  lastCardFinder,
                  visibleLastCardRect.center,
                ),
                isTrue,
                reason:
                    'O último cartão paginado (#$totalItems) deve ser hit-testável dentro do painel.',
              );
              expect(
                _isHitTestableAt(
                  tester,
                  lastItemTextFinder,
                  visibleLastItemRect.center,
                ),
                isTrue,
                reason:
                    'O texto do último item paginado (#$totalItems) deve ser hit-testável dentro do painel.',
              );
              expect(capturedErrors, isEmpty);

              // 2. Erro simulado de gravação nas preferências: mantém diálogo aberto, exibe alerta inline legível e preserva snapshot pré-edição
              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: dialogFinder,
                  matching: find.byTooltip('Preferências de notificação'),
                ),
                bounds: dialogBounds,
              );
              final prefsDialog =
                  find.byKey(const Key('claro_notificacoes_preferencias_dialog'));
              expect(prefsDialog, findsOneWidget);
              final prefsBounds = _visibleIntersection(
                tester.getRect(prefsDialog),
                screenBounds,
              );
              final prefsScrollable = find.descendant(
                of: prefsDialog,
                matching: find.byType(Scrollable),
              );

              final preEditControllerPrefs = NotificacaoPreferencia(
                receberInterna: controller.preferencias.receberInterna,
                receberTelegram: controller.preferencias.receberTelegram,
                antecedenciasDias: List<int>.from(
                  controller.preferencias.antecedenciasDias,
                ),
              );
              final preEditGatewayPrefs = NotificacaoPreferencia(
                receberInterna: gateway.preferencias.receberInterna,
                receberTelegram: gateway.preferencias.receberTelegram,
                antecedenciasDias: List<int>.from(
                  gateway.preferencias.antecedenciasDias,
                ),
              );
              expect(
                preEditControllerPrefs.receberInterna,
                preEditGatewayPrefs.receberInterna,
              );
              expect(
                preEditControllerPrefs.receberTelegram,
                preEditGatewayPrefs.receberTelegram,
              );
              expect(
                preEditControllerPrefs.antecedenciasDias,
                preEditGatewayPrefs.antecedenciasDias,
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

              final requestedTelegram =
                  tester.widget<SwitchListTile>(telegramTileFinder).value;
              final requestedNoDiaSelected =
                  tester.widget<FilterChip>(noDiaChipFinder).selected;
              final expectedAntecedenciasAposSalvar = List<int>.from(
                preEditControllerPrefs.antecedenciasDias,
              );
              if (requestedNoDiaSelected) {
                if (!expectedAntecedenciasAposSalvar.contains(0)) {
                  expectedAntecedenciasAposSalvar.add(0);
                }
              } else {
                expectedAntecedenciasAposSalvar.remove(0);
              }
              expectedAntecedenciasAposSalvar.sort((a, b) => b.compareTo(a));

              expect(
                requestedTelegram,
                isNot(preEditControllerPrefs.receberTelegram),
                reason:
                    'A alteração solicitada para Telegram deve diferir do snapshot pré-edição.',
              );
              expect(
                expectedAntecedenciasAposSalvar,
                isNot(equals(preEditControllerPrefs.antecedenciasDias)),
                reason:
                    'As antecedências solicitadas devem diferir do snapshot pré-edição.',
              );

              final semanticsHandle = tester.ensureSemantics();
              try {
                await _tapVisibleControl(
                  tester,
                  find.descendant(
                    of: prefsDialog,
                    matching: find.text('Salvar'),
                  ),
                  bounds: prefsBounds,
                );

                expect(gateway.savePreferenciasCalls, 1);
                expect(
                  prefsDialog,
                  findsOneWidget,
                  reason:
                      'Falha de gravação deve manter o diálogo de preferências aberto para correção/nova tentativa.',
                );
                expect(
                  find.byType(SnackBar),
                  findsNothing,
                  reason:
                      'Feedback de erro no diálogo Claro não deve ficar em SnackBar atrás do modal.',
                );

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
                expect(
                  errorBannerRect.height,
                  greaterThanOrEqualTo(24),
                  reason:
                      'Alerta de erro deve estar visível dentro do diálogo de preferências.',
                );
                expect(
                  errorTextRect.height,
                  greaterThanOrEqualTo(12),
                  reason:
                      'Mensagem de erro deve estar legível dentro da área visível do diálogo.',
                );
                expect(
                  _isHitTestableAt(
                    tester,
                    errorTextFinder,
                    errorTextRect.center,
                  ),
                  isTrue,
                  reason:
                      'Feedback de erro deve estar visível na frente (hit-testável) com o diálogo aberto.',
                );

                final errorSemanticsFinder = find.descendant(
                  of: prefsDialog,
                  matching: find.byKey(
                    const Key('claro_notificacoes_preferencias_erro_semantics'),
                  ),
                );
                expect(errorSemanticsFinder, findsOneWidget);
                final errorSemanticsWidget =
                    tester.widget<Semantics>(errorSemanticsFinder);
                expect(errorSemanticsWidget.container, isTrue);
                expect(errorSemanticsWidget.properties.liveRegion, isTrue);
                final semanticsText = _collectSemanticsText(
                  tester.getSemantics(errorSemanticsFinder),
                );
                expect(semanticsText, contains('Alerta'));
                expect(semanticsText, contains('Erro ao salvar preferências'));
                expect(semanticsText, contains('Tentar novamente'));

                expect(
                  gateway.preferencias.receberInterna,
                  preEditGatewayPrefs.receberInterna,
                );
                expect(
                  gateway.preferencias.receberTelegram,
                  preEditGatewayPrefs.receberTelegram,
                );
                expect(
                  gateway.preferencias.antecedenciasDias,
                  preEditGatewayPrefs.antecedenciasDias,
                );
                expect(
                  controller.preferencias.receberInterna,
                  preEditControllerPrefs.receberInterna,
                );
                expect(
                  controller.preferencias.receberTelegram,
                  preEditControllerPrefs.receberTelegram,
                );
                expect(
                  controller.preferencias.antecedenciasDias,
                  preEditControllerPrefs.antecedenciasDias,
                );
                expect(capturedErrors, isEmpty);

                // Nova tentativa direta pelo alerta de erro deve persistir as alterações e fechar o diálogo
                final retryPrefsBtn = find.descendant(
                  of: errorBannerFinder,
                  matching: find.byKey(
                    const Key(
                      'claro_notificacoes_preferencias_tentar_novamente_btn',
                    ),
                  ),
                );
                expect(retryPrefsBtn, findsOneWidget);
                await _tapVisibleControl(
                  tester,
                  retryPrefsBtn,
                  bounds: prefsBoundsAfterError,
                  scrollable: prefsScrollable.evaluate().isNotEmpty
                      ? prefsScrollable.first
                      : null,
                );
              } finally {
                semanticsHandle.dispose();
              }

              expect(gateway.savePreferenciasCalls, 2);
              expect(prefsDialog, findsNothing);
              expect(controller.preferencias.receberTelegram, requestedTelegram);
              expect(
                controller.preferencias.antecedenciasDias,
                expectedAntecedenciasAposSalvar,
              );
              expect(gateway.preferencias.receberTelegram, requestedTelegram);
              expect(
                gateway.preferencias.antecedenciasDias,
                expectedAntecedenciasAposSalvar,
              );

              await _tapVisibleControl(
                tester,
                find.descendant(
                  of: dialogFinder,
                  matching: find.byTooltip('Fechar'),
                ),
                bounds: dialogBounds,
              );
              expect(dialogFinder, findsNothing);
              expect(capturedErrors, isEmpty);
            });
          },
        );
      }

      testWidgets(
        'preserva leitura individual, feedback obrigatório em solicitação e leitura automática em atividade',
        (tester) async {
          _configureViewport(tester, const Size(1440, 900));
          const screenBounds = Rect.fromLTWH(0, 0, 1440, 900);

          await _runCapturingFlutterErrors((capturedErrors) async {
            final session = _FakeSessionService();
            final gateway = _FixtureNotificacoesGateway(
              initialItems: _buildFixtureNotificacoes(),
            );
            final controller = NotificacoesController(
              gateway: gateway,
              sessionService: session,
              persistence: InMemoryApoioPersistence(),
            );
            addTearDown(controller.dispose);
            await controller.atualizarContador();

            final selecionadas = <NotificacaoInterna>[];

            await tester.pumpWidget(
              _NotificacoesEntryHost(
                theme: TaskFlowTheme.light(),
                textScale: 1.0,
                controller: controller,
                useLightHeaderBar: true,
                onSelecionar: (n) async => selecionadas.add(n),
              ),
            );
            await tester.pumpAndSettle();

            final bellFinder = _expectBellReadyAndEnabled(
              tester,
              screenBounds: screenBounds,
              expectedUnreadCount: 3,
            );
            await _tapVisibleControl(tester, bellFinder, bounds: screenBounds);

            final dialogFinder =
                find.byKey(const Key('claro_notificacoes_panel_dialog'));
            final dialogBounds = tester.getRect(dialogFinder);
            final scrollable = find.descendant(
              of: dialogFinder,
              matching: find.byType(Scrollable),
            );

            // Marca apenas a notificação de contraproposta como lida
            final cardNegociacao = find.ancestor(
              of: find.text('Roço de faixa LT 230kV Norte'),
              matching: find.byType(NotificacaoCard),
            );
            await _tapVisibleControl(
              tester,
              find.descendant(
                of: cardNegociacao,
                matching: find.text('Marcar como lida'),
              ),
              bounds: dialogBounds,
              scrollable: scrollable.first,
            );
            expect(controller.naoLidas, 2);
            expect(gateway.markedReadIds, contains('fx-notif-1'));

            // Abrir solicitação que exige feedback mantém não lida e navega
            final cardSolicitacao = find.ancestor(
              of: find.text('Inspeção termográfica SE Horizonte'),
              matching: find.byType(NotificacaoCard),
            );
            await _tapVisibleControl(
              tester,
              find.descendant(
                of: cardSolicitacao,
                matching: find.text('Abrir solicitação'),
              ),
              bounds: dialogBounds,
              scrollable: scrollable.first,
              preferScrollUp: true,
            );
            expect(dialogFinder, findsNothing);
            expect(selecionadas.last.id, 'fx-notif-0');
            expect(controller.naoLidas, 2);
            expect(find.text('Solicitação aberta: fx-sol-0'), findsOneWidget);

            // Reabre e abre atividade sem feedback obrigatório -> marca como lida
            await _tapVisibleControl(tester, bellFinder, bounds: screenBounds);
            final reopenedDialog =
                find.byKey(const Key('claro_notificacoes_panel_dialog'));
            final reopenedBounds = tester.getRect(reopenedDialog);
            final reopenedScrollable = find.descendant(
              of: reopenedDialog,
              matching: find.byType(Scrollable),
            );

            final cardPrazo = find.ancestor(
              of: find.text('Vistoria de proteção de barramento'),
              matching: find.byType(NotificacaoCard),
            );
            await _tapVisibleControl(
              tester,
              find.descendant(
                of: cardPrazo,
                matching: find.text('Abrir atividade'),
              ),
              bounds: reopenedBounds,
              scrollable: reopenedScrollable.first,
            );
            expect(reopenedDialog, findsNothing);
            expect(selecionadas.last.id, 'fx-notif-2');
            expect(gateway.markedReadIds, contains('fx-notif-2'));
            expect(controller.naoLidas, 1);
            expect(find.text('Atividade aberta: fx-task-2'), findsOneWidget);
            expect(capturedErrors, isEmpty);
          });
        },
      );

      testWidgets(
        'exibe banner de erro e recupera com Tentar novamente em 320x640 / 200%',
        (tester) async {
          _configureViewport(tester, const Size(320, 640));
          const screenBounds = Rect.fromLTWH(0, 0, 320, 640);

          await _runCapturingFlutterErrors((capturedErrors) async {
            final session = _FakeSessionService();
            final gateway = _FixtureNotificacoesGateway(
              initialItems: _buildFixtureNotificacoes(),
              failNextLoad: true,
            );
            final controller = NotificacoesController(
              gateway: gateway,
              sessionService: session,
              persistence: InMemoryApoioPersistence(),
            );
            addTearDown(controller.dispose);
            await controller.atualizarContador();

            await tester.pumpWidget(
              _NotificacoesEntryHost(
                theme: TaskFlowTheme.light(),
                textScale: 2.0,
                controller: controller,
                useLightHeaderBar: true,
              ),
            );
            await tester.pumpAndSettle();

            final bellFinder = _expectBellReadyAndEnabled(
              tester,
              screenBounds: screenBounds,
              expectedUnreadCount: 3,
            );
            await _tapVisibleControl(tester, bellFinder, bounds: screenBounds);

            final dialogFinder =
                find.byKey(const Key('claro_notificacoes_panel_dialog'));
            final dialogBounds = _visibleIntersection(
              tester.getRect(dialogFinder),
              screenBounds,
            );
            final scrollable = find.descendant(
              of: dialogFinder,
              matching: find.byType(Scrollable),
            );

            expect(find.textContaining('Falha simulada'), findsOneWidget);
            expect(capturedErrors, isEmpty);

            await _tapVisibleControl(
              tester,
              find.text('Tentar novamente'),
              bounds: dialogBounds,
              scrollable: scrollable.first,
            );

            expect(find.textContaining('Falha simulada'), findsNothing);
            expect(controller.notificacoesFiltradas.length, 5);
            expect(capturedErrors, isEmpty);
          });
        },
      );
    },
  );

  group('NotificacoesPanelDialog — Preservação de Escuro e AXIA', () {
    final nonLightThemes = <(String, ThemeData)>[
      ('Escuro', TaskFlowTheme.dark()),
      ('AXIA', TaskFlowTheme.axia()),
    ];

    for (final (themeName, themeData) in nonLightThemes) {
      testWidgets(
        'Tema $themeName preserva aparência legada, sino tocável/focável e comportamento completo',
        (tester) async {
          _configureViewport(tester, const Size(1440, 900));
          const screenBounds = Rect.fromLTWH(0, 0, 1440, 900);

          await _runCapturingFlutterErrors((capturedErrors) async {
            final session = _FakeSessionService();
            final gateway = _FixtureNotificacoesGateway(
              initialItems: _buildFixtureNotificacoes(),
            );
            final controller = NotificacoesController(
              gateway: gateway,
              sessionService: session,
              persistence: InMemoryApoioPersistence(),
            );
            addTearDown(controller.dispose);
            await controller.atualizarContador();

            await tester.pumpWidget(
              _NotificacoesEntryHost(
                theme: themeData,
                textScale: 1.0,
                controller: controller,
                useLightHeaderBar: false,
              ),
            );
            await tester.pumpAndSettle();

            final scaffoldContext = tester.element(find.byType(Scaffold));
            expect(
              HeaderBar.shouldUseLightAtividadesLayout(
                scaffoldContext,
                isAtividadesScreen: true,
                isLightThemeSelected: true,
              ),
              isFalse,
              reason:
                  'Tema $themeName não pode ativar o layout exclusivo do Claro no HeaderBar.',
            );

            final bellFinder = _expectBellReadyAndEnabled(
              tester,
              screenBounds: screenBounds,
              expectedUnreadCount: 3,
            );
            await _tapVisibleControl(tester, bellFinder, bounds: screenBounds);

            // Garante que Escuro e AXIA mantêm o diálogo legado
            expect(
              find.byKey(const Key('claro_notificacoes_panel_dialog')),
              findsNothing,
            );
            final legacyDialogFinder = find.byType(NotificacoesPanelDialog);
            expect(legacyDialogFinder, findsOneWidget);
            expect(find.text('3 não lidas'), findsOneWidget);

            final dialogBounds = tester.getRect(find.byType(Dialog));

            // Filtra por Não lidas + Solicitações, marca todas como lidas e limpa filtros
            await _tapVisibleControl(
              tester,
              find.widgetWithText(ChoiceChip, 'Não lidas (3)'),
              bounds: dialogBounds,
            );
            await _tapVisibleControl(
              tester,
              find.byType(DropdownButtonFormField<String>),
              bounds: dialogBounds,
            );
            await _tapVisibleControl(
              tester,
              find.text('Solicitações').last,
              bounds: screenBounds,
            );
            await _tapVisibleControl(
              tester,
              find.text('Marcar todas como lidas'),
              bounds: dialogBounds,
            );
            expect(controller.naoLidas, 0);
            expect(find.text('Em dia'), findsOneWidget);
            expect(find.text('Limpar filtros'), findsOneWidget);

            await _tapVisibleControl(
              tester,
              find.text('Limpar filtros'),
              bounds: dialogBounds,
            );
            expect(controller.notificacoesFiltradas.length, 5);

            // Preferências usa AlertDialog legado, salva e cancela corretamente
            await _tapVisibleControl(
              tester,
              find.byTooltip('Preferências de notificação'),
              bounds: dialogBounds,
            );
            expect(
              find.byKey(const Key('claro_notificacoes_preferencias_dialog')),
              findsNothing,
            );
            expect(find.byType(AlertDialog), findsOneWidget);

            final prefsBounds = tester.getRect(find.byType(AlertDialog));
            await _tapVisibleControl(
              tester,
              find.widgetWithText(FilterChip, '7 dia(s) antes'),
              bounds: prefsBounds,
            );
            await _tapVisibleControl(
              tester,
              find.text('Salvar'),
              bounds: prefsBounds,
            );
            expect(gateway.savePreferenciasCalls, 1);
            expect(controller.preferencias.antecedenciasDias, [3, 1, 0]);

            await _tapVisibleControl(
              tester,
              find.byTooltip('Preferências de notificação'),
              bounds: dialogBounds,
            );
            final prefsBoundsCancel = tester.getRect(find.byType(AlertDialog));
            await _tapVisibleControl(
              tester,
              find.widgetWithText(FilterChip, '3 dia(s) antes'),
              bounds: prefsBoundsCancel,
            );
            await _tapVisibleControl(
              tester,
              find.text('Cancelar'),
              bounds: prefsBoundsCancel,
            );
            expect(gateway.savePreferenciasCalls, 1);
            expect(controller.preferencias.antecedenciasDias, [3, 1, 0]);

            await _tapVisibleControl(
              tester,
              find.byTooltip('Fechar'),
              bounds: dialogBounds,
            );
            expect(legacyDialogFinder, findsNothing);

            // Valida foco real de teclado no sino também em Escuro e AXIA
            await _expectBellKeyboardFocusOpensPanel(
              tester,
              bellIconButtonFinder: bellFinder,
              expectedDialogFinder: legacyDialogFinder,
              screenBounds: screenBounds,
            );
            expect(capturedErrors, isEmpty);
          });
        },
      );
    }
  });
}
