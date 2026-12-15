import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/services/auth_cache_service.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/usuario_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chamadas = <http.Request>[];
  const headers = {'content-type': 'application/json'};
  String? erro;

  Map<String, dynamic> tarefa(String id, String regionalId) => {
    'id': id,
    'regional_id': regionalId,
    'divisao_id': 'divisao-ficticia',
    'segmento_id': 'segmento-ficticio',
    'status': {'codigo': 'PROG', 'status': 'Programada'},
    'regionais': {'regional': 'Regional de teste'},
    'divisoes': {'divisao': 'Engenharia'},
    'segmentos': {'segmento': 'Manutenção'},
    'tasks_locais': [
      {
        'locais': {'id': 'local-ficticio', 'local': 'Subestação de teste'},
      },
    ],
    'tasks_executores': [
      {
        'executores': {'id': 'executor-ficticio', 'nome': 'Executor de teste'},
      },
    ],
    'tipo': 'PMP',
    'ordem': '400000001',
    'tarefa': 'Inspeção fictícia',
    'coordenador': 'Equipe fictícia',
    'data_inicio': '2026-06-15T08:00:00',
    'data_fim': '2026-06-16T18:00:00',
  };

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'seletor-tarefas-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        chamadas.add(request);
        expect(request.method, 'GET');
        if (request.url.path == '/rest/v1/tasks') {
          final projection = request.url.queryParameters['select'];
          if (erro != null && projection != '*') {
            return http.Response(
              jsonEncode({'message': 'Falha simulada', 'code': erro}),
              400,
              headers: headers,
              request: request,
            );
          }
          if (projection == '*') {
            return http.Response(
              jsonEncode([
                {
                  ...tarefa('legada', 'regional-ficticia'),
                  'status': 'PROG',
                  'local': 'Subestação legada',
                  'executor': 'Executor legado',
                  'tasks_locais': null,
                  'tasks_executores': null,
                },
              ]),
              200,
              headers: headers,
              request: request,
            );
          }
          return http.Response(
            jsonEncode([
              tarefa('visivel', 'regional-ficticia'),
              tarefa('outro-perfil', 'regional-externa'),
            ]),
            200,
            headers: headers,
            request: request,
          );
        }
        expect(request.url.pathSegments.last, anyOf('gantt_segments', 'executor_periods', 'frota_periods'));
        return http.Response('[]', 200, headers: headers, request: request);
      }),
    );
    await AuthCacheService().saveUser(Usuario(
      id: 'usuario-ficticio',
      email: 'auditoria@example.invalid',
      regionalIds: ['regional-ficticia'],
      divisaoIds: ['divisao-ficticia'],
      segmentoIds: ['segmento-ficticio'],
    ));
    expect(await AuthServiceSimples().restoreSession(), isTrue);
    chamadas.clear();
  });

  setUp(() {
    chamadas.clear();
    erro = null;
  });

  test('a consulta geral enriquece as tarefas com três leituras de programação', () async {
    final tarefas = await TaskService().getAllTasks(ignoreCache: true);
    expect(tarefas.map((tarefa) => tarefa.id), ['visivel']);
    expect(tarefas.single.ganttSegments, isNotEmpty);
    expect(chamadas.map((r) => r.url.pathSegments.last), unorderedEquals([
      'tasks', 'gantt_segments', 'executor_periods', 'frota_periods',
    ]));
  });

  test('seletor usa um único GET e preserva perfil e campos de identificação', () async {
    final tarefas = await TaskService().getTasksForSelection();
    final chamada = chamadas.single;
    expect(chamada.url.path, '/rest/v1/tasks');
    expect(chamada.url.queryParameters['order'], 'data_inicio.asc.nullslast');
    final projection = chamada.url.queryParameters['select'];
    expect(projection, contains('tasks_locais!left(locais!inner(id,local))'));
    expect(projection, contains('tasks_executores!left(executores!inner(id,nome))'));
    expect(projection, isNot(contains('tasks_equipes')));
    expect(projection, isNot(contains('tasks_frotas')));
    final tarefa = tarefas.single;
    expect(tarefa.id, 'visivel');
    expect(tarefa.tarefa, 'Inspeção fictícia');
    expect(tarefa.status, 'PROG');
    expect(tarefa.locais, ['Subestação de teste']);
    expect(tarefa.executores, ['Executor de teste']);
    expect(tarefa.ordem, '400000001');
    expect(tarefa.dataInicio, DateTime(2026, 6, 15));
    expect(tarefa.dataFim, DateTime(2026, 6, 16));
  });

  test('relacionamento legado usa leitura simples e mapeia local e executor antigos', () async {
    erro = 'PGRST200';
    final tarefa = (await TaskService().getTasksForSelection()).single;
    expect(chamadas, hasLength(2));
    expect(chamadas.last.url.queryParameters['select'], '*');
    expect(tarefa.id, 'legada');
    expect(tarefa.locais, ['Subestação legada']);
    expect(tarefa.executores, ['Executor legado']);
  });

  test('falha de consulta chega ao seletor sem virar lista vazia', () async {
    erro = '57014';
    await expectLater(
      TaskService().getTasksForSelection(),
      throwsA(isA<PostgrestException>().having((e) => e.code, 'código', '57014')),
    );
    expect(chamadas, hasLength(1));
  });
}
