import 'dart:async';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/chat_unread_snapshot.dart';
import 'package:task2026/models/grupo_chat.dart';
import 'package:task2026/models/mensagem.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/chat_service.dart';
import 'package:task2026/services/unread_chat_manager.dart';
import 'package:task2026/widgets/chat_screen.dart';

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final bool expectCompactComposer;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectCompactComposer,
  });
}

const List<_ViewportCase> _claroViewportCases = [
  _ViewportCase(
    label: '320x640 / 200%',
    size: Size(320, 640),
    textScale: 2.0,
    expectCompactComposer: true,
  ),
  _ViewportCase(
    label: '390x844 / 160%',
    size: Size(390, 844),
    textScale: 1.6,
    expectCompactComposer: true,
  ),
  _ViewportCase(
    label: '768x900 / 160%',
    size: Size(768, 900),
    textScale: 1.6,
    expectCompactComposer: false,
  ),
  _ViewportCase(
    label: '1440x900 / 100%',
    size: Size(1440, 900),
    textScale: 1.0,
    expectCompactComposer: false,
  ),
];

class _FakeChatService extends ChatService {
  _FakeChatService({
    required this.userId,
    required GrupoChat grupo,
    required List<Mensagem> initialMessages,
    this.failOnSend = false,
  }) : _grupo = grupo,
       _messages = List<Mensagem>.from(initialMessages),
       super.forTesting();

  final String userId;
  final GrupoChat _grupo;
  final List<Mensagem> _messages;
  bool failOnSend;

  final StreamController<List<Mensagem>> _streamController =
      StreamController<List<Mensagem>>.broadcast();

  final List<Mensagem> sentMessages = [];
  final List<(String mensagemId, String novoConteudo)> editedCalls = [];
  final List<String> markedReadGroups = [];
  final List<String> deletedMessageIds = [];
  int _nextId = 100;

  @override
  String? get currentUserId => userId;

  @override
  Future<List<Mensagem>> listarMensagens(
    String grupoId, {
    bool apenasAtivas = true,
    int? limit,
  }) async {
    final ordered = List<Mensagem>.from(_messages)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (limit != null && ordered.length > limit) {
      return ordered.sublist(ordered.length - limit);
    }
    return ordered;
  }

  @override
  Future<GrupoChat?> obterGrupoPorId(String grupoId) async {
    return grupoId == _grupo.id ? _grupo : null;
  }

  @override
  Future<GrupoChat?> obterGrupoPorTarefaId(String tarefaId) async {
    return tarefaId == _grupo.tarefaId ? _grupo : null;
  }

  @override
  Future<void> marcarMensagensComoLidasPorGrupo(
    String grupoIdOuTarefaId,
  ) async {
    markedReadGroups.add(grupoIdOuTarefaId);
  }

  @override
  Stream<List<Mensagem>> streamMensagens(String grupoId) {
    return _streamController.stream;
  }

  void emitStream(List<Mensagem> mensagens) {
    if (!_streamController.isClosed) {
      _streamController.add(mensagens);
    }
  }

  @override
  Future<Mensagem> enviarMensagem(
    String grupoId,
    String conteudo, {
    String? tipo,
    String? arquivoUrl,
    String? usuarioNome,
    String? mensagemRespondidaId,
    List<String>? usuariosMencionados,
    Map<String, dynamic>? localizacao,
    String? refType,
    String? refId,
    String? refLabel,
    bool? refExecutado,
    Map<String, dynamic>? structuredPayload,
  }) async {
    if (failOnSend) {
      throw Exception('Falha simulada no envio');
    }

    final created = Mensagem(
      id: 'msg-sent-${++_nextId}',
      grupoId: grupoId,
      usuarioId: userId,
      usuarioNome: usuarioNome ?? 'Operador Teste',
      conteudo: conteudo,
      tipo: tipo ?? 'texto',
      arquivoUrl: arquivoUrl,
      createdAt: DateTime.now(),
      mensagemRespondidaId: mensagemRespondidaId,
      usuariosMencionados: usuariosMencionados,
      localizacao: localizacao,
      refType: refType ?? 'GERAL',
      refId: refId,
      refLabel: refLabel,
      refExecutado: refExecutado,
      structuredPayload: structuredPayload,
    );
    _messages.add(created);
    sentMessages.add(created);
    return created;
  }

  @override
  Future<Mensagem> editarMensagem(
    String mensagemId,
    String novoConteudo,
  ) async {
    final index = _messages.indexWhere((m) => m.id == mensagemId);
    if (index == -1) {
      throw Exception('Mensagem não encontrada');
    }
    final original = _messages[index];
    final updated = original.copyWith(
      conteudo: novoConteudo,
      updatedAt: original.createdAt.add(const Duration(minutes: 1)),
    );
    _messages[index] = updated;
    editedCalls.add((mensagemId, novoConteudo));
    return updated;
  }

  @override
  Future<void> excluirMensagem(String mensagemId) async {
    deletedMessageIds.add(mensagemId);
    _messages.removeWhere((m) => m.id == mensagemId);
  }

  @override
  Future<ChatUnreadSnapshot> carregarSnapshotNaoLidasCompleto() async {
    return ChatUnreadSnapshot.empty();
  }

  @override
  void invalidarCacheNaoLidas() {}

  Future<void> close() => _streamController.close();
}

const String _grupoId = 'grupo-chat-claro-1';
const String _taskId = 'task-chat-claro-1';
const String _currentUserId = 'user-atual';

GrupoChat _buildFakeGrupo() {
  return GrupoChat(
    id: _grupoId,
    tarefaId: _taskId,
    tarefaNome: 'Inspeção preventiva SE Norte',
    comunidadeId: 'comunidade-sintetica-1',
  );
}

List<Mensagem> _buildInitialMessages() {
  final now = DateTime.now();
  return [
    Mensagem(
      id: 'msg-1',
      grupoId: _grupoId,
      usuarioId: 'user-colega',
      usuarioNome: 'Carlos Técnico',
      conteudo: 'Checklist inicial concluído na subestação.',
      createdAt: now.subtract(const Duration(minutes: 4)),
    ),
    Mensagem(
      id: 'msg-2',
      grupoId: _grupoId,
      usuarioId: _currentUserId,
      usuarioNome: 'Ana Operadora',
      conteudo: 'Confirmado, seguindo para conferência térmica.',
      createdAt: now.subtract(const Duration(minutes: 2)),
    ),
  ];
}

Task _buildSyntheticTask() {
  final now = DateTime.now();
  return Task(
    id: _taskId,
    status: 'ANDA',
    regional: 'Regional Sintética',
    divisao: 'Divisão Norte',
    locais: const ['SE Norte'],
    tipo: 'Preventiva',
    tarefa: 'Inspeção preventiva SE Norte',
    coordenador: 'Coordenação Teste',
    dataInicio: now.subtract(const Duration(days: 1)),
    dataFim: now.add(const Duration(days: 1)),
    observacoes: 'Conferir barramentos e registrar medições antes do fechamento.',
  );
}

List<Map<String, dynamic>> _buildSyntheticNotas() {
  return const [
    {
      'id': 'nota-sintetica-1',
      'nota': '4500123',
      'label': 'NOTA 4500123',
      'descricao': 'Inspeção térmica do transformador auxiliar',
      'sala': 'S01',
    },
  ];
}

Future<_FakeChatService> _pumpChatScreen(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  ThemeData? theme,
  double keyboardInset = 0.0,
  bool failOnSend = false,
  bool includeTaskContext = true,
  List<Mensagem>? initialMessages,
  void Function(NotaSAP nota)? onOpenNotaSapAnalise,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  final fakeService = _FakeChatService(
    userId: _currentUserId,
    grupo: _buildFakeGrupo(),
    initialMessages: initialMessages ?? _buildInitialMessages(),
    failOnSend: failOnSend,
  );
  final unreadManager = UnreadChatManager.test(chatService: fakeService);

  addTearDown(() async {
    await fakeService.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
          ),
          child: child!,
        );
      },
      home: ChatScreen(
        grupoId: _grupoId,
        onBack: () {},
        chatService: fakeService,
        unreadChatManager: unreadManager,
        currentUserName: 'Ana Operadora',
        initialTaskId: includeTaskContext ? _taskId : null,
        initialTask: includeTaskContext ? _buildSyntheticTask() : null,
        initialAnexosTarefa: const [],
        initialNotasDisponiveis: includeTaskContext
            ? _buildSyntheticNotas()
            : const [],
        skipRemoteContextLoad: true,
        onOpenNotaSapAnalise: onOpenNotaSapAnalise,
      ),
    ),
  );
  await tester.pumpAndSettle();

  return fakeService;
}

Future<void> _verifyMessageBubbleInVirtualizedList(
  WidgetTester tester, {
  required ScrollController listController,
  required Rect viewportRect,
  required Key bubbleKey,
  required Key menuButtonKey,
  required Color expectedColor,
  required bool scrollToEnd,
}) async {
  final bubbleFinder = find.byKey(bubbleKey);

  bool isMountedAndIntersectsViewport() {
    if (bubbleFinder.evaluate().isEmpty) return false;
    return tester.getRect(bubbleFinder).overlaps(viewportRect);
  }

  if (!isMountedAndIntersectsViewport() &&
      listController.position.maxScrollExtent > 0) {
    final targetOffset = scrollToEnd
        ? listController.position.maxScrollExtent
        : listController.position.minScrollExtent;
    listController.jumpTo(targetOffset);
    await tester.pumpAndSettle();
    if (scrollToEnd &&
        listController.offset != listController.position.maxScrollExtent) {
      listController.jumpTo(listController.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
  }

  expect(bubbleFinder, findsOneWidget);
  final bubbleRect = tester.getRect(bubbleFinder);
  expect(bubbleRect.overlaps(viewportRect), isTrue);

  final deco =
      tester.widget<Container>(bubbleFinder).decoration as BoxDecoration;
  expect(deco.color, expectedColor);
  expect(find.byKey(menuButtonKey), findsOneWidget);
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ChatScreen no tema Claro — quatro dimensões oficiais', () {
    for (final viewport in _claroViewportCases) {
      testWidgets(
        'renderiza conversa sem overflow e com tokens TFDS em ${viewport.label}',
        (tester) async {
          final fakeService = await _pumpChatScreen(
            tester,
            size: viewport.size,
            textScale: viewport.textScale,
            theme: TaskFlowTheme.light(),
          );

          expect(tester.takeException(), isNull);
          expect(fakeService.markedReadGroups, contains(_grupoId));

          final chatContext = tester.element(find.byType(ChatScreen));
          expect(ChatScreen.shouldUseLightChatLayout(chatContext), isTrue);

          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);
          expect(appBar.foregroundColor, Colors.white);
          expect(find.text('Inspeção preventiva SE Norte'), findsOneWidget);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, TFSemanticColors.light().background);

          final contextToggleFinder = find.byKey(
            const Key('chat_activity_context_toggle'),
          );
          expect(contextToggleFinder, findsOneWidget);

          final obsChipFinder = find.byKey(
            const Key('chat_activity_context_observacoes_chip'),
          );
          final obsTextFinder = find.descendant(
            of: obsChipFinder,
            matching: find.text('Observações'),
          );
          expect(obsChipFinder, findsOneWidget);
          expect(obsTextFinder, findsOneWidget);

          final obsChipDeco =
              tester.widget<Container>(obsChipFinder).decoration
                  as BoxDecoration;
          expect(obsChipDeco.color, TFSemanticColors.light().warningBackground);

          final obsTextWidget = tester.widget<Text>(obsTextFinder);
          expect(obsTextWidget.data, 'Observações');
          expect(obsTextWidget.softWrap, isTrue);
          expect(obsTextWidget.maxLines, isNull);
          expect(obsTextWidget.overflow, isNull);
          expect(
            obsTextWidget.style?.color,
            TFSemanticColors.light().warningForeground,
          );
          expect(
            MediaQuery.textScalerOf(tester.element(obsTextFinder)).scale(10.0),
            closeTo(10.0 * viewport.textScale, 0.001),
          );

          final contextToggleRect = tester.getRect(contextToggleFinder);
          final obsChipRect = tester.getRect(obsChipFinder);
          final obsTextRect = tester.getRect(obsTextFinder);
          expect(obsChipRect.left, greaterThanOrEqualTo(0));
          expect(obsChipRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(obsChipRect.right, lessThanOrEqualTo(contextToggleRect.right));
          expect(obsTextRect.left, greaterThanOrEqualTo(obsChipRect.left));
          expect(obsTextRect.right, lessThanOrEqualTo(obsChipRect.right));
          expect(obsTextRect.width, greaterThan(0));
          expect(obsTextRect.height, greaterThan(0));

          if (viewport.size == const Size(320, 640) &&
              viewport.textScale == 2.0) {
            expect(find.text('Contexto da Atividade'), findsOneWidget);
            expect(find.text('SAP 1'), findsOneWidget);
            expect(
              find.text(
                'Conferir barramentos e registrar medições antes do fechamento.',
              ),
              findsOneWidget,
            );
            final singleLineHeight =
                (obsTextWidget.style?.fontSize ?? 10.0) *
                viewport.textScale *
                (obsTextWidget.style?.height ?? 1.0);
            expect(obsTextRect.height, greaterThan(singleLineHeight * 1.5));
          }
          final viewportFinder = find.byKey(
            const Key('chat_messages_viewport'),
          );
          final messagesListFinder = find.byKey(
            const Key('chat_messages_list'),
          );
          expect(viewportFinder, findsOneWidget);
          expect(messagesListFinder, findsOneWidget);
          expect(
            find.byKey(const Key('chat_composer_container')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('chat_tag_selector_chip')),
            findsOneWidget,
          );

          final viewportRect = tester.getRect(viewportFinder);
          expect(viewportRect.height, greaterThan(0));

          final listController = tester
              .widget<ListView>(messagesListFinder)
              .controller;
          expect(listController, isNotNull);
          expect(listController!.hasClients, isTrue);

          // Verifica cada bolha na sua posição real de scroll da lista virtualizada
          await _verifyMessageBubbleInVirtualizedList(
            tester,
            listController: listController,
            viewportRect: viewportRect,
            bubbleKey: const Key('chat_message_bubble_msg-1'),
            menuButtonKey: const Key('chat_message_menu_btn_msg-1'),
            expectedColor: TFSemanticColors.light().surface,
            scrollToEnd: false,
          );
          await _verifyMessageBubbleInVirtualizedList(
            tester,
            listController: listController,
            viewportRect: viewportRect,
            bubbleKey: const Key('chat_message_bubble_msg-2'),
            menuButtonKey: const Key('chat_message_menu_btn_msg-2'),
            expectedColor: TFPrimitiveColors.navy50,
            scrollToEnd: true,
          );

          // Ícone Outline de emoji e botão de áudio quando vazio
          final emojiBtnFinder = find.byKey(
            const Key('chat_composer_emoji_button'),
          );
          expect(
            find.descendant(
              of: emojiBtnFinder,
              matching: find.byIcon(Icons.emoji_emotions_outlined),
            ),
            findsOneWidget,
          );

          final sendBtnFinder = find.byKey(
            const Key('chat_composer_send_button'),
          );
          expect(
            find.descendant(
              of: sendBtnFinder,
              matching: find.byIcon(Icons.mic),
            ),
            findsOneWidget,
          );

          // Geometria do compositor dentro da janela
          final fieldRect = tester.getRect(
            find.byKey(const Key('chat_composer_text_field')),
          );
          final sendRect = tester.getRect(sendBtnFinder);

          expect(fieldRect.left, greaterThanOrEqualTo(0));
          expect(fieldRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(fieldRect.bottom, lessThanOrEqualTo(viewport.size.height));
          expect(sendRect.left, greaterThanOrEqualTo(0));
          expect(sendRect.right, lessThanOrEqualTo(viewport.size.width));
          expect(sendRect.bottom, lessThanOrEqualTo(viewport.size.height));

          if (viewport.expectCompactComposer) {
            // No modo compacto (<600px), ações ficam em linha abaixo do campo
            expect(sendRect.top, greaterThanOrEqualTo(fieldRect.bottom));
          } else {
            // No modo amplo (>=600px), enviar fica à direita do campo
            expect(sendRect.left, greaterThanOrEqualTo(fieldRect.right));
          }
        },
      );
    }
  });

  group('ChatScreen no tema Claro — composição longa em 320x640 / 200%', () {
    testWidgets(
      'mantém campo e botão Enviar visíveis acima do teclado simulado',
      (tester) async {
        const keyboardInset = 240.0;
        const viewportSize = Size(320, 640);
        final visibleBottom = viewportSize.height - keyboardInset;

        final fakeService = await _pumpChatScreen(
          tester,
          size: viewportSize,
          textScale: 2.0,
          keyboardInset: keyboardInset,
          theme: TaskFlowTheme.light(),
        );

        const longMessage =
            'Linha 1: relatório detalhado da inspeção elétrica na subestação norte.\n'
            'Linha 2: medições térmicas conferidas nos barramentos principais.\n'
            'Linha 3: conexões reapertadas conforme procedimento operacional.\n'
            'Linha 4: registro fotográfico concluído para fechamento da atividade.\n'
            'Linha 5: aguardando liberação final da coordenação para encerrar.';

        final fieldFinder = find.byKey(const Key('chat_composer_text_field'));
        final boundsFinder = find.byKey(
          const Key('chat_composer_input_bounds'),
        );
        final sendFinder = find.byKey(const Key('chat_composer_send_button'));

        await tester.enterText(fieldFinder, longMessage);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(of: sendFinder, matching: find.byIcon(Icons.send)),
          findsOneWidget,
        );

        final boundsRect = tester.getRect(boundsFinder);
        final fieldRect = tester.getRect(fieldFinder);
        final sendRect = tester.getRect(sendFinder);
        final viewportRect = tester.getRect(
          find.byKey(const Key('chat_messages_viewport')),
        );

        expect(boundsRect.height, lessThanOrEqualTo(80.5));
        expect(viewportRect.height, greaterThan(0));

        expect(fieldRect.top, greaterThanOrEqualTo(kToolbarHeight));
        expect(fieldRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(fieldRect.left, greaterThanOrEqualTo(0));
        expect(fieldRect.right, lessThanOrEqualTo(viewportSize.width));

        expect(sendRect.top, greaterThanOrEqualTo(kToolbarHeight));
        expect(sendRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(sendRect.left, greaterThanOrEqualTo(0));
        expect(sendRect.right, lessThanOrEqualTo(viewportSize.width));

        await tester.tap(sendFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(fakeService.sentMessages, hasLength(1));
        expect(fakeService.sentMessages.single.conteudo, longMessage);
        expect(
          tester.widget<TextField>(fieldFinder).controller!.text,
          isEmpty,
        );
      },
    );
  });

  group('ChatScreen no tema Claro — interações com serviço fictício', () {
    testWidgets('abre e fecha menu dos anexos em 320x640 / 200%', (
      tester,
    ) async {
      await _pumpChatScreen(
        tester,
        size: const Size(320, 640),
        textScale: 2.0,
        theme: TaskFlowTheme.light(),
      );

      await tester.tap(find.byKey(const Key('chat_composer_attach_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Anexar à conversa'), findsOneWidget);
      expect(find.text('Tirar foto'), findsOneWidget);
      expect(find.text('Galeria'), findsOneWidget);
      expect(find.text('Documentos'), findsOneWidget);
      expect(find.text('Áudio'), findsOneWidget);
      expect(find.text('Localização'), findsOneWidget);

      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      expect(find.text('Anexar à conversa'), findsNothing);
    });

    testWidgets('exercita resposta a mensagem pelo menu explícito', (
      tester,
    ) async {
      final fakeService = await _pumpChatScreen(
        tester,
        size: const Size(390, 844),
        textScale: 1.6,
        theme: TaskFlowTheme.light(),
      );

      final menuBtn = find.byKey(const Key('chat_message_menu_btn_msg-1'));
      await tester.ensureVisible(menuBtn);
      await tester.tap(menuBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chat_message_menu_sheet')), findsOneWidget);
      expect(find.text('Ações da mensagem'), findsOneWidget);
      expect(find.byKey(const Key('chat_menu_action_edit')), findsNothing);
      expect(find.byKey(const Key('chat_menu_action_delete')), findsNothing);

      final replyAction = find.byKey(const Key('chat_menu_action_reply'));
      await tester.ensureVisible(replyAction);
      await tester.tap(replyAction);
      await tester.pumpAndSettle();

      final bannerFinder = find.byKey(const Key('chat_reply_preview_banner'));
      expect(bannerFinder, findsOneWidget);
      expect(
        find.descendant(of: bannerFinder, matching: find.text('Carlos Técnico')),
        findsOneWidget,
      );

      final fieldFinder = find.byKey(const Key('chat_composer_text_field'));
      expect(
        tester.widget<TextField>(fieldFinder).decoration?.hintText,
        'Digite sua resposta...',
      );

      // Cancelar resposta limpa o preview
      await tester.tap(find.byKey(const Key('chat_reply_preview_close')));
      await tester.pumpAndSettle();
      expect(bannerFinder, findsNothing);

      // Abrir novamente e enviar resposta
      await tester.ensureVisible(menuBtn);
      await tester.tap(menuBtn);
      await tester.pumpAndSettle();
      await tester.ensureVisible(replyAction);
      await tester.tap(replyAction);
      await tester.pumpAndSettle();

      await tester.enterText(fieldFinder, 'Resposta registrada em campo.');
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_composer_send_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(bannerFinder, findsNothing);
      expect(fakeService.sentMessages, hasLength(1));
      expect(
        fakeService.sentMessages.single.conteudo,
        'Resposta registrada em campo.',
      );
      expect(fakeService.sentMessages.single.mensagemRespondidaId, 'msg-1');
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_messages_list')),
          matching: find.text('Resposta registrada em campo.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('exercita edição inline de mensagem própria', (tester) async {
      final fakeService = await _pumpChatScreen(
        tester,
        size: const Size(768, 900),
        textScale: 1.6,
        theme: TaskFlowTheme.light(),
      );

      final ownMenuBtn = find.byKey(const Key('chat_message_menu_btn_msg-2'));
      await tester.ensureVisible(ownMenuBtn);
      await tester.tap(ownMenuBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('chat_message_menu_sheet')), findsOneWidget);
      expect(find.text('Sua mensagem'), findsOneWidget);
      expect(find.byKey(const Key('chat_menu_action_edit')), findsOneWidget);
      expect(find.byKey(const Key('chat_menu_action_delete')), findsOneWidget);

      final editAction = find.byKey(const Key('chat_menu_action_edit'));
      await tester.ensureVisible(editAction);
      await tester.tap(editAction);
      await tester.pumpAndSettle();

      final editField = find.byKey(const Key('chat_inline_edit_field'));
      expect(editField, findsOneWidget);
      expect(find.byKey(const Key('chat_inline_edit_save')), findsOneWidget);
      expect(find.byKey(const Key('chat_inline_edit_cancel')), findsOneWidget);

      await tester.enterText(
        editField,
        'Confirmado, conferência térmica finalizada.',
      );
      await tester.tap(find.byKey(const Key('chat_inline_edit_save')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(editField, findsNothing);
      expect(fakeService.editedCalls, [
        ('msg-2', 'Confirmado, conferência térmica finalizada.'),
      ]);
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_message_bubble_msg-2')),
          matching: find.text('Confirmado, conferência térmica finalizada.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_message_bubble_msg-2')),
          matching: find.text('editado'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('atualiza lista ao receber evento de stream sem duplicar', (
      tester,
    ) async {
      final fakeService = await _pumpChatScreen(
        tester,
        size: const Size(768, 900),
        textScale: 1.6,
        theme: TaskFlowTheme.light(),
      );

      final readsBefore = fakeService.markedReadGroups.length;
      final incoming = Mensagem(
        id: 'msg-stream-1',
        grupoId: _grupoId,
        usuarioId: 'user-coord',
        usuarioNome: 'Marina Coordenação',
        conteudo: 'Atualização recebida em tempo real pelo stream.',
        createdAt: DateTime.now().add(const Duration(seconds: 1)),
      );

      fakeService.emitStream([incoming]);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('chat_message_bubble_msg-stream-1')),
        findsOneWidget,
      );
      expect(find.text('Marina Coordenação'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_message_bubble_msg-stream-1')),
          matching: find.text(
            'Atualização recebida em tempo real pelo stream.',
          ),
        ),
        findsOneWidget,
      );
      expect(fakeService.markedReadGroups.length, greaterThan(readsBefore));

      // Reenvio do mesmo ID no stream não deve duplicar bolhas
      fakeService.emitStream([incoming]);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('chat_message_bubble_msg-stream-1')),
        findsOneWidget,
      );
    });

    testWidgets('alterna emoji com ícone Outline e retorno ao teclado', (
      tester,
    ) async {
      await _pumpChatScreen(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.light(),
      );

      final emojiBtnFinder = find.byKey(
        const Key('chat_composer_emoji_button'),
      );
      final fieldFinder = find.byKey(const Key('chat_composer_text_field'));

      // Estado inicial: Outline e EmojiPicker fechado
      expect(
        find.descendant(
          of: emojiBtnFinder,
          matching: find.byIcon(Icons.emoji_emotions_outlined),
        ),
        findsOneWidget,
      );
      expect(tester.widget<IconButton>(emojiBtnFinder).tooltip, 'Inserir emoji');
      expect(find.byType(EmojiPicker), findsNothing);

      // Abrir seletor de emojis -> ícone muda para teclado
      await tester.tap(emojiBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(EmojiPicker), findsOneWidget);
      expect(
        find.descendant(
          of: emojiBtnFinder,
          matching: find.byIcon(Icons.keyboard),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<IconButton>(emojiBtnFinder).tooltip,
        'Mostrar teclado',
      );

      // Retornar ao teclado pelo próprio botão
      await tester.tap(emojiBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(EmojiPicker), findsNothing);
      expect(
        find.descendant(
          of: emojiBtnFinder,
          matching: find.byIcon(Icons.emoji_emotions_outlined),
        ),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(fieldFinder).focusNode?.hasFocus, isTrue);

      // Abrir novamente e retornar ao teclado tocando no campo de texto
      await tester.tap(emojiBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(EmojiPicker), findsOneWidget);

      await tester.tap(fieldFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(EmojiPicker), findsNothing);
      expect(
        find.descendant(
          of: emojiBtnFinder,
          matching: find.byIcon(Icons.emoji_emotions_outlined),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Shift+Enter não envia e Enter envia mensagem', (tester) async {
      final fakeService = await _pumpChatScreen(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.light(),
      );

      final fieldFinder = find.byKey(const Key('chat_composer_text_field'));
      await tester.tap(fieldFinder);
      await tester.pump();
      await tester.enterText(fieldFinder, 'Primeira linha do relato');
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      try {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } finally {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      }
      await tester.pumpAndSettle();

      expect(fakeService.sentMessages, isEmpty);
      expect(
        tester.widget<TextField>(fieldFinder).controller!.text,
        contains('Primeira linha do relato'),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(fakeService.sentMessages, hasLength(1));
      expect(
        fakeService.sentMessages.single.conteudo,
        startsWith('Primeira linha do relato'),
      );
      expect(tester.widget<TextField>(fieldFinder).controller!.text, isEmpty);
    });

    testWidgets('exibe mensagem de falha e remove bolha otimista no erro', (
      tester,
    ) async {
      final fakeService = await _pumpChatScreen(
        tester,
        size: const Size(390, 844),
        textScale: 1.6,
        theme: TaskFlowTheme.light(),
        failOnSend: true,
      );

      final fieldFinder = find.byKey(const Key('chat_composer_text_field'));
      await tester.enterText(fieldFinder, 'Mensagem com falha simulada');
      await tester.pump();
      await tester.tap(find.byKey(const Key('chat_composer_send_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(fakeService.sentMessages, isEmpty);
      expect(
        find.descendant(
          of: find.byKey(const Key('chat_messages_list')),
          matching: find.text('Mensagem com falha simulada'),
        ),
        findsNothing,
      );
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Erro ao enviar mensagem:'), findsOneWidget);
      expect(find.textContaining('Falha simulada no envio'), findsOneWidget);
    });

    testWidgets(
      'expande contexto da atividade e aciona análise da Nota SAP sintética',
      (tester) async {
        NotaSAP? openedNota;

        await _pumpChatScreen(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          theme: TaskFlowTheme.light(),
          onOpenNotaSapAnalise: (nota) => openedNota = nota,
        );

        expect(find.text('Contexto da Atividade'), findsOneWidget);
        expect(find.text('SAP 1'), findsOneWidget);

        await tester.tap(find.byKey(const Key('chat_activity_context_toggle')));
        await tester.pumpAndSettle();

        expect(find.text('Nota SAP vinculada: 4500123'), findsOneWidget);
        final sapAnaliseFinder = find.byKey(
          const Key('chat_sap_nota_analise_4500123'),
        );
        await tester.ensureVisible(sapAnaliseFinder);
        await tester.tap(sapAnaliseFinder);
        await tester.pumpAndSettle();

        expect(openedNota, isNotNull);
        expect(openedNota!.nota, '4500123');
      },
    );

    testWidgets(
      'expande contexto em 320x640 / 200% preservando viewport positivo sem overflow e acesso à Nota SAP',
      (tester) async {
        const viewportSize = Size(320, 640);
        NotaSAP? openedNota;

        await _pumpChatScreen(
          tester,
          size: viewportSize,
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          onOpenNotaSapAnalise: (nota) => openedNota = nota,
        );

        expect(tester.takeException(), isNull);
        final viewportFinder = find.byKey(const Key('chat_messages_viewport'));
        final collapsedViewportRect = tester.getRect(viewportFinder);
        expect(collapsedViewportRect.height, greaterThan(0));

        await tester.tap(find.byKey(const Key('chat_activity_context_toggle')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final expandedViewportRect = tester.getRect(viewportFinder);
        expect(expandedViewportRect.height, greaterThan(0));
        expect(
          expandedViewportRect.bottom,
          lessThanOrEqualTo(viewportSize.height),
        );

        final expandedScrollFinder = find.byKey(
          const Key('chat_activity_context_expanded_scroll'),
        );
        expect(expandedScrollFinder, findsOneWidget);
        final expandedScrollRect = tester.getRect(expandedScrollFinder);
        expect(expandedScrollRect.height, greaterThanOrEqualTo(48.0));
        expect(expandedScrollRect.height, lessThan(220.0));
        expect(
          MediaQuery.textScalerOf(
            tester.element(expandedScrollFinder),
          ).scale(1.0),
          closeTo(2.0, 0.001),
        );
        expect(
          find.descendant(
            of: expandedScrollFinder,
            matching: find.text(
              'Conferir barramentos e registrar medições antes do fechamento.',
            ),
          ),
          findsOneWidget,
        );

        final expandedScrollController = tester
            .widget<SingleChildScrollView>(expandedScrollFinder)
            .controller;
        expect(expandedScrollController, isNotNull);
        expect(expandedScrollController!.hasClients, isTrue);
        expect(expandedScrollController.position.maxScrollExtent, greaterThan(0));

        final fieldRect = tester.getRect(
          find.byKey(const Key('chat_composer_text_field')),
        );
        final sendRect = tester.getRect(
          find.byKey(const Key('chat_composer_send_button')),
        );
        expect(fieldRect.bottom, lessThanOrEqualTo(viewportSize.height));
        expect(sendRect.bottom, lessThanOrEqualTo(viewportSize.height));

        // Valida a lista virtualizada com o banner expandido
        final messagesListFinder = find.byKey(const Key('chat_messages_list'));
        final listController = tester
            .widget<ListView>(messagesListFinder)
            .controller;
        expect(listController, isNotNull);
        expect(listController!.hasClients, isTrue);

        await _verifyMessageBubbleInVirtualizedList(
          tester,
          listController: listController,
          viewportRect: expandedViewportRect,
          bubbleKey: const Key('chat_message_bubble_msg-1'),
          menuButtonKey: const Key('chat_message_menu_btn_msg-1'),
          expectedColor: TFSemanticColors.light().surface,
          scrollToEnd: false,
        );
        await _verifyMessageBubbleInVirtualizedList(
          tester,
          listController: listController,
          viewportRect: expandedViewportRect,
          bubbleKey: const Key('chat_message_bubble_msg-2'),
          menuButtonKey: const Key('chat_message_menu_btn_msg-2'),
          expectedColor: TFPrimitiveColors.navy50,
          scrollToEnd: true,
        );

        // Rola o conteúdo expandido até a Nota SAP e aciona análise técnica
        final sapAnaliseFinder = find.byKey(
          const Key('chat_sap_nota_analise_4500123'),
        );
        expect(sapAnaliseFinder, findsOneWidget);
        await tester.ensureVisible(sapAnaliseFinder);
        await tester.pumpAndSettle();

        expect(
          tester.getRect(sapAnaliseFinder).overlaps(expandedScrollRect),
          isTrue,
        );
        await tester.tap(sapAnaliseFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(openedNota, isNotNull);
        expect(openedNota!.nota, '4500123');
      },
    );

    testWidgets(
      'expande contexto com teclado simulado em 320x640 / 200% preservando viewport positivo sem overflow e acesso à Nota SAP',
      (tester) async {
        const viewportSize = Size(320, 640);
        const keyboardInset = 240.0;
        final visibleBottom = viewportSize.height - keyboardInset;
        NotaSAP? openedNota;

        await _pumpChatScreen(
          tester,
          size: viewportSize,
          textScale: 2.0,
          keyboardInset: keyboardInset,
          theme: TaskFlowTheme.light(),
          onOpenNotaSapAnalise: (nota) => openedNota = nota,
        );

        expect(tester.takeException(), isNull);
        final viewportFinder = find.byKey(const Key('chat_messages_viewport'));
        expect(tester.getRect(viewportFinder).height, greaterThan(0));

        await tester.tap(find.byKey(const Key('chat_activity_context_toggle')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final expandedViewportRect = tester.getRect(viewportFinder);
        expect(expandedViewportRect.height, greaterThan(0));
        expect(expandedViewportRect.bottom, lessThanOrEqualTo(visibleBottom));

        final expandedScrollFinder = find.byKey(
          const Key('chat_activity_context_expanded_scroll'),
        );
        expect(expandedScrollFinder, findsOneWidget);
        final expandedScrollRect = tester.getRect(expandedScrollFinder);
        expect(expandedScrollRect.height, greaterThanOrEqualTo(48.0));
        expect(expandedScrollRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(
          MediaQuery.textScalerOf(
            tester.element(expandedScrollFinder),
          ).scale(1.0),
          closeTo(2.0, 0.001),
        );
        expect(
          find.descendant(
            of: expandedScrollFinder,
            matching: find.text(
              'Conferir barramentos e registrar medições antes do fechamento.',
            ),
          ),
          findsOneWidget,
        );

        final expandedScrollController = tester
            .widget<SingleChildScrollView>(expandedScrollFinder)
            .controller;
        expect(expandedScrollController, isNotNull);
        expect(expandedScrollController!.hasClients, isTrue);
        expect(expandedScrollController.position.maxScrollExtent, greaterThan(0));

        final fieldRect = tester.getRect(
          find.byKey(const Key('chat_composer_text_field')),
        );
        final sendRect = tester.getRect(
          find.byKey(const Key('chat_composer_send_button')),
        );
        expect(fieldRect.top, greaterThanOrEqualTo(kToolbarHeight));
        expect(fieldRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(fieldRect.left, greaterThanOrEqualTo(0));
        expect(fieldRect.right, lessThanOrEqualTo(viewportSize.width));
        expect(sendRect.top, greaterThanOrEqualTo(kToolbarHeight));
        expect(sendRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(sendRect.left, greaterThanOrEqualTo(0));
        expect(sendRect.right, lessThanOrEqualTo(viewportSize.width));

        // Rola o conteúdo expandido dentro do espaço útil acima do teclado e abre a Nota SAP
        final sapAnaliseFinder = find.byKey(
          const Key('chat_sap_nota_analise_4500123'),
        );
        expect(sapAnaliseFinder, findsOneWidget);
        await tester.ensureVisible(sapAnaliseFinder);
        await tester.pumpAndSettle();

        expect(
          tester.getRect(sapAnaliseFinder).overlaps(expandedScrollRect),
          isTrue,
        );
        await tester.tap(sapAnaliseFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(openedNota, isNotNull);
        expect(openedNota!.nota, '4500123');
      },
    );
  });

  group('ChatScreen — preservação da aparência dos outros temas', () {
    testWidgets('preserva layout legado no tema Escuro', (tester) async {
      await _pumpChatScreen(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.dark(),
      );

      expect(tester.takeException(), isNull);
      final chatContext = tester.element(find.byType(ChatScreen));
      expect(ChatScreen.shouldUseLightChatLayout(chatContext), isFalse);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, const Color(0xFF075E54));

      expect(find.byKey(const Key('chat_composer_container')), findsNothing);
      expect(find.byKey(const Key('chat_messages_viewport')), findsNothing);
      expect(
        find.byKey(const Key('chat_message_menu_btn_msg-1')),
        findsNothing,
      );
      expect(find.byIcon(Icons.emoji_emotions), findsOneWidget);
      expect(find.byIcon(Icons.emoji_emotions_outlined), findsNothing);
    });

    testWidgets('preserva layout legado no tema AXIA', (tester) async {
      await _pumpChatScreen(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.axia(),
      );

      expect(tester.takeException(), isNull);
      final chatContext = tester.element(find.byType(ChatScreen));
      expect(ChatScreen.shouldUseLightChatLayout(chatContext), isFalse);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor, const Color(0xFF075E54));

      expect(find.byKey(const Key('chat_composer_container')), findsNothing);
      expect(find.byKey(const Key('chat_messages_viewport')), findsNothing);
      expect(
        find.byKey(const Key('chat_message_menu_btn_msg-1')),
        findsNothing,
      );
      expect(find.byIcon(Icons.emoji_emotions), findsOneWidget);
      expect(find.byIcon(Icons.emoji_emotions_outlined), findsNothing);
    });
  });
}
