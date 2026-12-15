import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/grupo_chat.dart';
import 'package:task2026/models/mensagem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/chat_service.dart';
import 'package:task2026/widgets/task_cards_view.dart';

import 'captura_r3.dart';

final _data = DateTime(2026, 6, 15);

class _FeedHttp extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method != 'GET') {
      throw StateError('Requisição fora do cenário de consulta');
    }
    final rows = request.url.path.endsWith('/mensagens')
        ? [
            if (request.url.queryParameters['deleted_at'] != 'is.null')
              {
                ..._mensagem('grupo-teste').toMap(),
                'id': 'mensagem-excluida',
                'deleted_at': _data.toIso8601String(),
              },
            _mensagem('grupo-teste').toMap(),
          ]
        : request.url.path.endsWith('/anexos') &&
              request.url.query.contains('com-anexo')
        ? [
            {
              'id': 'anexo-1',
              'task_id': 'com-anexo',
              'nome_arquivo': 'checklist.pdf',
              'tipo_arquivo': 'documento',
              'caminho_arquivo': 'ficticio/checklist.pdf',
              'tamanho_bytes': 100,
            },
          ]
        : [];
    final body = utf8.encode(jsonEncode(rows));
    return http.StreamedResponse(
      Stream.value(body),
      200,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }
}

class _ChatFeed extends ChatService {
  _ChatFeed() : super.forTesting();

  final Map<String, StreamController<List<Mensagem>>> streams = {};
  Future<List<GrupoChat>> Function(List<String>)? carregarGrupos;
  Future<List<Mensagem>> Function(String)? carregarMensagens;

  @override
  Future<List<GrupoChat>> obterGruposPorTarefasIds(
    List<String> ids, {
    bool propagarErro = false,
  }) {
    expect(propagarErro, isTrue);
    return carregarGrupos!(ids);
  }

  @override
  Future<List<Mensagem>> listarMensagens(
    String grupoId, {
    int? limit,
    bool apenasAtivas = false,
  }) {
    expect(apenasAtivas, isTrue);
    return carregarMensagens!(grupoId);
  }

  @override
  Stream<List<Mensagem>> streamMensagens(String grupoId) =>
      streams.putIfAbsent(grupoId, () => StreamController.broadcast()).stream;

  Future<void> close() async {
    await Future.wait(streams.values.map((stream) => stream.close()));
  }
}

Task _task(String id) => Task(
  id: id,
  tarefa: id == 'com-mensagem'
      ? 'Inspeção preventiva de teste'
      : 'Atividade fictícia $id',
  status: 'PROG',
  regional: 'Regional de teste',
  divisao: 'Divisão de teste',
  coordenador: 'Coordenação de teste',
  tipo: 'PMP',
  dataInicio: _data,
  dataFim: _data,
  dataAtualizacao: _data,
);

GrupoChat _grupo(String id, {String? grupoId, DateTime? dataCache}) =>
    GrupoChat(
      id: grupoId ?? 'grupo-$id',
      tarefaId: id,
      tarefaNome: 'Atividade fictícia $id',
      comunidadeId: 'comunidade-ficticia',
      ultimaMensagemAt: dataCache,
    );

Mensagem _mensagem(String grupoId) => Mensagem(
  id: 'mensagem-ficticia',
  grupoId: grupoId,
  usuarioId: 'operador-ficticio',
  usuarioNome: 'Equipe de teste',
  conteudo: 'Inspeção concluída',
  createdAt: _data.add(const Duration(hours: 1)),
);

Widget _app(_ChatFeed chat, List<String> ids) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: TaskFlowTheme.light(),
  home: Scaffold(
    body: TaskCardsView(tasks: ids.map(_task).toList(), chatService: chat),
  ),
);

TaskFeedListView _list(WidgetTester tester) =>
    tester.widget<TaskFeedListView>(find.byType(TaskFeedListView));

List<String> _cards(WidgetTester tester) =>
    _list(tester).tasks.map((task) => task.id).toList();

Future<void> _flush(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      anonKey: 'local-test-key',
      httpClient: _FeedHttp(),
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
  });

  testWidgets('aguarda confirmar mensagens antes de exibir os cartões', (
    tester,
  ) async {
    final chat = _ChatFeed();
    addTearDown(chat.close);
    final resposta = Completer<List<Mensagem>>();
    chat.carregarGrupos = (ids) async => [
      for (final id in ids)
        _grupo(id, dataCache: id == 'sem-data' ? null : _data),
    ];
    chat.carregarMensagens = (grupo) =>
        grupo == 'grupo-com-mensagem' ? resposta.future : Future.value([]);

    await tester.pumpWidget(
      _app(chat, ['com-mensagem', 'sem-data', 'vazio-1', 'vazio-2', 'vazio-3']),
    );
    await _flush(tester);
    expect(_list(tester).isLoading, isTrue);

    resposta.complete([_mensagem('grupo-com-mensagem')]);
    await _flush(tester);
    expect(_list(tester).isLoading, isFalse);
    expect(_cards(tester), ['com-mensagem']);
    expect(find.text('Inspeção preventiva de teste'), findsWidgets);

    for (final entry in chat.streams.entries) {
      entry.value.add(
        entry.key == 'grupo-com-mensagem' ? [_mensagem(entry.key)] : [],
      );
    }
    await _flush(tester);
    expect(_cards(tester), ['com-mensagem']);
  });

  testWidgets('resposta do filtro anterior não repõe um cartão', (
    tester,
  ) async {
    final chat = _ChatFeed();
    addTearDown(chat.close);
    final antiga = Completer<List<GrupoChat>>();
    chat.carregarGrupos = (ids) => ids.contains('anterior')
        ? antiga.future
        : Future.value([_grupo('comum', grupoId: 'grupo-atual')]);
    chat.carregarMensagens = (id) async =>
        id == 'grupo-antigo' ? [_mensagem(id)] : [];

    await tester.pumpWidget(_app(chat, ['comum', 'anterior']));
    await _flush(tester);
    await tester.pumpWidget(_app(chat, ['comum', 'com-anexo']));
    await _flush(tester);
    expect(_list(tester).isLoading, isFalse);
    expect(_cards(tester), ['com-anexo']);

    antiga.complete([
      _grupo('comum', grupoId: 'grupo-antigo', dataCache: _data),
    ]);
    await _flush(tester);
    expect(_cards(tester), ['com-anexo']);
    expect(chat.streams, isNot(contains('grupo-antigo')));
  });

  testWidgets('tempo real mantém a regra de mensagens e anexos', (
    tester,
  ) async {
    final chat = _ChatFeed();
    addTearDown(chat.close);
    chat.carregarGrupos = (ids) async => [_grupo('sem-anexo')];
    chat.carregarMensagens = (_) async => [];

    await tester.pumpWidget(_app(chat, ['sem-anexo', 'com-anexo']));
    await _flush(tester);
    expect(_cards(tester), ['com-anexo']);
    final stream = chat.streams['grupo-sem-anexo']!;
    stream.add([_mensagem('grupo-sem-anexo')]);
    await _flush(tester);
    expect(_cards(tester), ['sem-anexo', 'com-anexo']);

    stream.add([]);
    await _flush(tester);
    expect(_cards(tester), ['com-anexo']);
  });

  testWidgets(
    'falha de consulta oferece nova tentativa antes de declarar vazio',
    (tester) async {
      final chat = _ChatFeed();
      addTearDown(chat.close);
      var tentativas = 0;
      chat.carregarGrupos = (_) async => [_grupo('com-mensagem')];
      chat.carregarMensagens = (id) async {
        tentativas++;
        if (tentativas == 1) throw StateError('Falha de consulta fictícia');
        return [_mensagem(id)];
      };

      await tester.pumpWidget(_app(chat, ['com-mensagem']));
      await _flush(tester);
      expect(
        find.text('Não foi possível carregar o Feed Operacional.'),
        findsOne,
      );
      await tester.tap(find.text('Tentar novamente'));
      await _flush(tester);
      expect(tentativas, 2);
      expect(_cards(tester), ['com-mensagem']);
      expect(find.text('Tentar novamente'), findsNothing);
    },
  );

  test(
    'consulta do Feed usa o mesmo filtro de mensagens ativas do stream',
    () async {
      final chat = ChatService();
      expect(await chat.listarMensagens('grupo-teste'), hasLength(2));
      final ativas = await chat.listarMensagens(
        'grupo-teste',
        apenasAtivas: true,
      );
      expect(ativas.map((mensagem) => mensagem.id), ['mensagem-ficticia']);
    },
  );

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('carregamento confirmado em ${size.width.toInt()} px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await prepararCapturaR3(tester);
      final chat = _ChatFeed();
      addTearDown(chat.close);
      final resposta = Completer<List<Mensagem>>();
      chat.carregarGrupos = (ids) async => [
        _grupo('com-mensagem'),
        _grupo('vazio', dataCache: _data),
      ];
      chat.carregarMensagens = (id) =>
          id == 'grupo-com-mensagem' ? resposta.future : Future.value([]);

      await tester.pumpWidget(_app(chat, ['com-mensagem', 'vazio']));
      await _flush(tester);
      expect(_list(tester).isLoading, isTrue);
      await capturarR3(tester, 'feed-carregando', pasta: 'r4');

      resposta.complete([_mensagem('grupo-com-mensagem')]);
      await _flush(tester);
      expect(_cards(tester), ['com-mensagem']);
      expect(tester.takeException(), isNull);
      await capturarR3(tester, 'feed-confirmado', pasta: 'r4');
    });
  }
}
