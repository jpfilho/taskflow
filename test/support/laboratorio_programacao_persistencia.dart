part of 'laboratorio_programacao.dart';

class _TarefasPersistentes extends _TarefasEmMemoria {
  _TarefasPersistentes(this._base, {required this.perfil});

  final Uri _base;
  final String? perfil;

  Future<http.Response> _enviar(
    String metodo,
    String caminho,
    Object? dados,
  ) async {
    final request = http.Request(metodo, _base.resolve(caminho));
    if (perfil != null) request.headers['X-TaskFlow-QA-Perfil'] = perfil!;
    if (dados != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(dados);
    }
    return http.Response.fromStream(await request.send());
  }

  Future<Object?> _requisitar(
    String metodo, [
    String caminho = '',
    Object? dados,
  ]) async {
    final resposta = await _enviar(metodo, caminho, dados);
    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw StateError('Serviço de QA retornou HTTP ${resposta.statusCode}.');
    }
    return jsonDecode(utf8.decode(resposta.bodyBytes));
  }

  Future<bool> sessaoExiste() async {
    final resposta = await _enviar('GET', '', null);
    if (resposta.statusCode == 200) return true;
    if (resposta.statusCode == 404) return false;
    throw StateError('Serviço de QA retornou HTTP ${resposta.statusCode}.');
  }

  Future<void> inicializar() => _preparar('inicializar');

  Future<void> reiniciar() => _preparar('reiniciar');

  Future<void> _preparar(String operacao) async {
    await _requisitar(
      'POST',
      operacao,
      _tarefasIniciais().map(_serializarTarefa).toList(),
    );
  }

  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async {
    final registros = await _requisitar('GET') as List<dynamic>;
    return registros.cast<Map<String, dynamic>>().map(_lerTarefa).toList();
  }

  @override
  Future<Task?> getTaskById(String id) async {
    final dados = await _requisitar('GET', id) as Map<String, dynamic>?;
    return dados == null ? null : _lerTarefa(dados);
  }

  @override
  Future<Task> createTask(Task task) async {
    final dados = await _requisitar('POST', '', _serializarTarefa(task));
    return _lerTarefa(dados as Map<String, dynamic>);
  }

  @override
  Future<Task?> updateTask(String id, Task updatedTask) async {
    final dados = await _requisitar('PUT', id, _serializarTarefa(updatedTask));
    return dados == null ? null : _lerTarefa(dados as Map<String, dynamic>);
  }

  @override
  Future<bool> deleteTask(String id) async =>
      await _requisitar('DELETE', id) as bool;
}

Map<String, Object?> _serializarTarefa(Task tarefa) => {
  'id': tarefa.id,
  'status_id': tarefa.statusId,
  'regional_id': tarefa.regionalId,
  'divisao_id': tarefa.divisaoId,
  'segmento_id': tarefa.segmentoId,
  'local_id': tarefa.localId,
  'equipe_id': tarefa.equipeId,
  'local_ids': tarefa.localIds,
  'executor_ids': tarefa.executorIds,
  'equipe_ids': tarefa.equipeIds,
  'frota_ids': tarefa.frotaIds,
  'status': tarefa.status,
  'status_nome': tarefa.statusNome,
  'regional': tarefa.regional,
  'divisao': tarefa.divisao,
  'locais': tarefa.locais,
  'segmento': tarefa.segmento,
  'equipes': tarefa.equipes,
  'equipe_executores': tarefa.equipeExecutores
      ?.map((membro) => {'nome': membro.executorNome, 'papel': membro.papel})
      .toList(),
  'tipo': tarefa.tipo,
  'ordem': tarefa.ordem,
  'tarefa': tarefa.tarefa,
  'executores': tarefa.executores,
  'executor': tarefa.executor,
  'frota': tarefa.frota,
  'coordenador': tarefa.coordenador,
  'si': tarefa.si,
  'inicio': tarefa.dataInicio.toIso8601String(),
  'fim': tarefa.dataFim.toIso8601String(),
  'criacao': tarefa.dataCriacao?.toIso8601String(),
  'atualizacao': tarefa.dataAtualizacao?.toIso8601String(),
  'periodos': tarefa.ganttSegments.map((periodo) => periodo.toMap()).toList(),
  'periodos_executor': tarefa.executorPeriods
      .map((periodo) => periodo.toMap())
      .toList(),
  'periodos_frota': tarefa.frotaPeriods
      .map((periodo) => periodo.toMap())
      .toList(),
  'observacoes': tarefa.observacoes,
  'horas_previstas': tarefa.horasPrevistas,
  'horas_executadas': tarefa.horasExecutadas,
  'prioridade': tarefa.prioridade,
  'parent_id': tarefa.parentId,
  'precisa_si': tarefa.precisaSi,
  'has_conflict': tarefa.hasConflict,
  'notas_ids': tarefa.notaSapIdsParaVincular,
};

Task _lerTarefa(Map<String, dynamic> dados) {
  List<String> rotulos(String chave) => (dados[chave] as List).cast<String>();
  Iterable<Map<String, dynamic>> registros(String chave) =>
      (dados[chave] as List).cast<Map<String, dynamic>>();
  DateTime? data(String chave) =>
      DateTime.tryParse(dados[chave] as String? ?? '');

  return Task(
    id: dados['id'] as String,
    statusId: dados['status_id'] as String?,
    regionalId: dados['regional_id'] as String?,
    divisaoId: dados['divisao_id'] as String?,
    segmentoId: dados['segmento_id'] as String?,
    localId: dados['local_id'] as String?,
    equipeId: dados['equipe_id'] as String?,
    localIds: rotulos('local_ids'),
    executorIds: rotulos('executor_ids'),
    equipeIds: rotulos('equipe_ids'),
    frotaIds: rotulos('frota_ids'),
    status: dados['status'] as String,
    statusNome: dados['status_nome'] as String,
    regional: dados['regional'] as String,
    divisao: dados['divisao'] as String,
    locais: rotulos('locais'),
    segmento: dados['segmento'] as String,
    equipes: rotulos('equipes'),
    equipeExecutores: dados['equipe_executores'] == null
        ? null
        : registros('equipe_executores')
              .map(
                (membro) => EquipeExecutorInfo(
                  executorNome: membro['nome'] as String,
                  papel: membro['papel'] as String,
                ),
              )
              .toList(),
    tipo: dados['tipo'] as String,
    ordem: dados['ordem'] as String?,
    tarefa: dados['tarefa'] as String,
    executores: rotulos('executores'),
    executor: dados['executor'] as String,
    frota: dados['frota'] as String,
    coordenador: dados['coordenador'] as String,
    si: dados['si'] as String,
    dataInicio: data('inicio')!,
    dataFim: data('fim')!,
    dataCriacao: data('criacao'),
    dataAtualizacao: data('atualizacao'),
    ganttSegments: registros('periodos').map(GanttSegment.fromMap).toList(),
    executorPeriods: registros(
      'periodos_executor',
    ).map(ExecutorPeriod.fromMap).toList(),
    frotaPeriods: registros('periodos_frota').map(FrotaPeriod.fromMap).toList(),
    observacoes: dados['observacoes'] as String?,
    horasPrevistas: (dados['horas_previstas'] as num?)?.toDouble(),
    horasExecutadas: (dados['horas_executadas'] as num?)?.toDouble(),
    prioridade: dados['prioridade'] as String?,
    parentId: dados['parent_id'] as String?,
    precisaSi: dados['precisa_si'] as bool,
    hasConflict: dados['has_conflict'] as bool,
    notaSapIdsParaVincular: rotulos('notas_ids'),
  );
}
