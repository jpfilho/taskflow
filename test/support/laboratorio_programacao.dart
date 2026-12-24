import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/main.dart' show MainScreen;
import 'package:task2026/models/task.dart';
import 'package:task2026/models/task_create_result.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/usuario_service.dart';

part 'laboratorio_programacao_persistencia.dart';

const _revisao = String.fromEnvironment('TASKFLOW_REVISAO_LAB');
const _usarPersistencia = bool.fromEnvironment('TASKFLOW_QA_PERSISTENTE');
const _testarPerfis = bool.fromEnvironment('TASKFLOW_QA_PERFIS');
const _rodada = String.fromEnvironment(
  'TASKFLOW_RODADA_LAB',
  defaultValue: 'Antes',
);

const _statusId = 'laboratorio-status';
const _regionalId = 'laboratorio-regional';
const _divisaoId = 'laboratorio-divisao';
const _segmentoId = 'laboratorio-segmento';
const _localId = 'laboratorio-local';
const _regionalNome = 'Regional fictícia';
const _divisaoNome = 'Divisão fictícia';
const _localNome = 'Unidade de teste';
const _emailCoordenador = 'coordenador@taskflow.invalid';
const _emailConsulta = 'consulta@taskflow.invalid';
const _regional = {
  'id': _regionalId,
  'regional': _regionalNome,
  'divisao': _divisaoNome,
  'empresa': 'Empresa fictícia',
};
const _segmento = {'id': _segmentoId, 'segmento': 'Segmento fictício'};
const _catalogos = <String, List<Map<String, Object>>>{
  'status': [
    {'id': _statusId, 'codigo': 'PROG', 'status': 'Programado'},
  ],
  'regionais': [_regional],
  'divisoes': [
    {
      'id': _divisaoId,
      'divisao': _divisaoNome,
      'regionais': _regional,
      'segmento_id': _segmentoId,
      'segmentos': _segmento,
    },
  ],
  'segmentos': [_segmento],
  'divisoes_segmentos': [
    {'divisao_id': _divisaoId, 'segmentos': _segmento},
  ],
  'executores': [
    {
      'id': 'laboratorio-coordenador',
      'nome': 'Coordenador fictício',
      'login': _emailCoordenador,
      'ativo': true,
      'funcoes': {'funcao': 'COORDENADOR'},
    },
  ],
  'tipos_atividade': [
    {
      'id': 'laboratorio-tipo',
      'codigo': 'INS',
      'descricao': 'Inspeção',
      'ativo': true,
    },
  ],
  'locais': [
    {
      'id': _localId,
      'local': _localNome,
      'regional_id': _regionalId,
      'divisao_id': _divisaoId,
      'segmento_id': _segmentoId,
      'regional': _regionalNome,
      'divisao': _divisaoNome,
      'segmento': 'Segmento fictício',
    },
  ],
};

TaskService criarTarefasLaboratorio() => _TarefasEmMemoria();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final perfil = _testarPerfis
      ? Uri.base.queryParameters['perfil'] ?? 'coordenador'
      : 'operador';
  if (_testarPerfis && !const {'coordenador', 'consulta'}.contains(perfil)) {
    throw StateError('Perfil fictício inválido. Use coordenador ou consulta.');
  }
  await prepararBackendLaboratorio(
    Uri.base.resolve('/backend-ficticio'),
    perfil: perfil,
  );
  _TarefasPersistentes? persistencia;
  if (_usarPersistencia) {
    final sessao = Uri.base.queryParameters['sessao'] ?? 'auditoria';
    final portaQA = _testarPerfis ? 8789 : 8788;
    if (Uri.base.port != portaQA ||
        !const {'localhost', '127.0.0.1'}.contains(Uri.base.host) ||
        !RegExp(r'^[a-z][a-z0-9-]{0,47}$').hasMatch(sessao)) {
      throw StateError(
        'A QA persistente exige uma sessão local na porta $portaQA.',
      );
    }
    persistencia = _TarefasPersistentes(
      Uri.base.resolve('/qa/$sessao/tarefas/'),
      perfil: _testarPerfis ? perfil : null,
    );
    if (perfil == 'consulta') {
      if (!await persistencia.sessaoExiste()) {
        runApp(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Text(
                  'Abra primeiro a mesma sessão no perfil coordenador fictício.',
                ),
              ),
            ),
          ),
        );
        return;
      }
    } else {
      await persistencia.inicializar();
    }
  }
  runApp(_Laboratorio(persistencia: persistencia, perfil: perfil));
}

Future<void> prepararBackendLaboratorio(
  Uri endereco, {
  String perfil = 'operador',
}) async {
  await Supabase.initialize(
    url: endereco.toString(),
    anonKey: 'taskflow-laboratorio-local',
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
      detectSessionInUri: false,
      localStorage: EmptyLocalStorage(),
    ),
    httpClient: MockClient(_responderEmMemoria),
    debug: false,
  );
  final usuario = switch (perfil) {
    'coordenador' || 'consulta' => Usuario(
      id: perfil == 'coordenador'
          ? '00000000-0000-4000-8000-000000000089'
          : '00000000-0000-4000-8000-000000000090',
      nome: perfil == 'coordenador'
          ? 'Coordenador fictício'
          : 'Consulta fictícia',
      email: perfil == 'coordenador' ? _emailCoordenador : _emailConsulta,
      regionalIds: const [_regionalId],
      divisaoIds: const [_divisaoId],
      segmentoIds: const [_segmentoId],
      regionais: const [_regionalNome],
      divisoes: const [_divisaoNome],
    ),
    _ => Usuario(
      id: '00000000-0000-4000-8000-000000000087',
      nome: 'Operador fictício',
      email: 'laboratorio@taskflow.invalid',
      isRoot: true,
    ),
  };
  await AuthServiceSimples().atualizarUsuarioAtual(usuario);
}

Future<http.Response> _responderEmMemoria(http.Request request) async {
  const headers = {'content-type': 'application/json', 'content-range': '*/0'};
  if (request.method == 'HEAD') {
    return http.Response('', 200, headers: headers, request: request);
  }
  final accept = request.headers.entries
      .where((item) => item.key.toLowerCase() == 'accept')
      .map((item) => item.value)
      .firstOrNull;
  final tabela = request.url.pathSegments.last;
  final filtros = request.url.queryParameters.entries.where(
    (filtro) =>
        filtro.value.startsWith('eq.') || filtro.value.startsWith('ilike.'),
  );
  final dados = request.method == 'GET'
      ? (_catalogos[tabela] ?? const <Map<String, Object>>[])
            .where(
              (item) => filtros.every((filtro) {
                final valor = item[filtro.key]?.toString();
                if (filtro.value.startsWith('ilike.')) {
                  return valor?.toLowerCase() ==
                      filtro.value.substring(6).toLowerCase();
                }
                return valor == filtro.value.substring(3);
              }),
            )
            .toList()
      : const <Map<String, Object>>[];
  if (accept?.contains('vnd.pgrst.object+json') ?? false) {
    if (dados.length == 1) {
      return http.Response(
        jsonEncode(dados.single),
        200,
        headers: headers,
        request: request,
      );
    }
    return http.Response(
      jsonEncode({'code': 'PGRST116', 'message': 'Sem registros fictícios'}),
      406,
      headers: headers,
      request: request,
    );
  }
  return http.Response(
    jsonEncode(dados),
    200,
    headers: headers,
    request: request,
  );
}

class _Laboratorio extends StatefulWidget {
  const _Laboratorio({required this.persistencia, required this.perfil});

  final _TarefasPersistentes? persistencia;
  final String perfil;

  @override
  State<_Laboratorio> createState() => _LaboratorioState();
}

class _LaboratorioState extends State<_Laboratorio> {
  late var _tarefas = widget.persistencia ?? criarTarefasLaboratorio();
  var _geracao = 0;
  var _reiniciando = false;

  Future<void> _reiniciar() async {
    if (_reiniciando) return;
    final persistencia = widget.persistencia;
    if (persistencia != null) {
      setState(() => _reiniciando = true);
      try {
        await persistencia.reiniciar();
      } finally {
        if (mounted) setState(() => _reiniciando = false);
      }
    }
    if (!mounted) return;
    setState(() {
      _tarefas = persistencia ?? criarTarefasLaboratorio();
      _geracao++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TaskFlow · Programação fictícia',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      theme: TaskFlowTheme.light(),
      home: Column(
        children: [
          Material(
            color: const Color(0xFFE8F1FC),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.persistencia == null
                          ? 'Dados fictícios · $_rodada · $_revisao'
                          : 'Dados fictícios · QA persistente · $_revisao'
                                '${_testarPerfis ? ' · ${widget.perfil}' : ''}',
                    ),
                  ),
                  if (widget.perfil != 'consulta')
                    TextButton(
                      onPressed: _reiniciando ? null : _reiniciar,
                      child: const Text('Reiniciar dados de teste'),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: MainScreen(key: ValueKey(_geracao), taskService: _tarefas),
          ),
        ],
      ),
    );
  }
}

class _TarefasEmMemoria implements TaskService {
  _TarefasEmMemoria()
    : _tarefas = {for (final tarefa in _tarefasIniciais()) tarefa.id: tarefa};

  final Map<String, Task> _tarefas;
  var _proximoId = 0;

  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async => _tarefas.values.toList();

  @override
  Future<List<Task>> filterTasks({
    List<String>? status,
    List<String>? regional,
    List<String>? divisao,
    List<String>? local,
    List<String>? tipo,
    List<String>? executor,
    List<String>? coordenador,
    List<String>? frota,
    DateTime? dataInicioMin,
    DateTime? dataFimMax,
    bool forceRefresh = false,
  }) async => (await getAllTasks()).where((task) {
    return (dataInicioMin == null ||
            !DateUtils.dateOnly(task.dataFim).isBefore(dataInicioMin)) &&
        (dataFimMax == null ||
            !DateUtils.dateOnly(task.dataInicio).isAfter(dataFimMax));
  }).toList();

  @override
  Future<Task?> getTaskById(String id) async => _tarefas[id];

  @override
  Future<Task> createTask(Task task) async {
    final id = 'laboratorio-nova-${++_proximoId}';
    final nova = task.copyWith(id: id);
    _tarefas[id] = nova;
    return nova;
  }

  @override
  Future<TaskCreateResult> createTaskWithResult(Task task) async {
    return TaskCreateResult(task: await createTask(task));
  }

  @override
  Future<Task?> updateTask(String id, Task updatedTask) async {
    if (!_tarefas.containsKey(id)) return null;
    return _tarefas[id] = updatedTask.copyWith(id: id);
  }

  @override
  Future<bool> deleteTask(String id) async => _tarefas.remove(id) != null;

  @override
  Future<List<Task>> getSubtasks(String parentId) async => (await getAllTasks())
      .where((tarefa) => tarefa.parentId == parentId)
      .toList();

  @override
  Future<Map<String, List<Task>>> getConcorrentesMesmoLocalPeriodo({
    required List<Task> minhasTarefas,
    required DateTime dataInicioMin,
    required DateTime dataFimMax,
  }) async => {};

  @override
  Future<
    ({
      Map<String, int> notasNaoEncerradas,
      Map<String, int> ordensNaoEncerradas,
      Map<String, int> atsNaoEncerradas,
    })
  >
  getEncerramentoSapPorTarefas(List<String> taskIds) async => (
    notasNaoEncerradas: <String, int>{},
    ordensNaoEncerradas: <String, int>{},
    atsNaoEncerradas: <String, int>{},
  );

  @override
  RealtimeChannel subscribeToTasks({
    required void Function(Task task) onUpsert,
    required void Function(String taskId) onDelete,
  }) => Supabase.instance.client.channel('laboratorio-sem-inscricao');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Task> _tarefasIniciais() {
  final now = DateTime.now();
  DateTime data(int dia) => DateTime(now.year, now.month, dia);
  GanttSegment periodo(String label, int inicio, int fim, String tipo) =>
      GanttSegment(
        label: label,
        dataInicio: data(inicio),
        dataFim: data(fim),
        tipo: tipo,
      );

  Task tarefa(
    String nome,
    String id,
    List<GanttSegment> periodos, {
    String? observacoes,
  }) {
    return Task(
      id: id,
      tarefa: nome,
      regional: _regionalNome,
      regionalId: _regionalId,
      divisao: _divisaoNome,
      divisaoId: _divisaoId,
      segmentoId: _segmentoId,
      localId: _localId,
      localIds: const [_localId],
      locais: const [_localNome],
      coordenador: 'Coordenação de teste',
      tipo: 'INS',
      status: 'PROG',
      statusId: _statusId,
      dataInicio: periodos.first.dataInicio,
      dataFim: periodos.last.dataFim,
      observacoes: observacoes,
      ganttSegments: periodos,
    );
  }

  return [
    tarefa('Inspeção fictícia A', 'laboratorio-tarefa-a', [
      periodo('A1', 2, 3, 'OUT'),
      periodo('A2', 5, 6, 'BSL'),
      periodo('A3', 9, 10, 'BEA'),
    ], observacoes: 'Observação exclusiva da tarefa original A.'),
    tarefa('Manutenção fictícia B', 'laboratorio-tarefa-b', [
      periodo('B1', 3, 4, 'OUT'),
      periodo('B2', 7, 8, 'BSL'),
    ]),
  ];
}
