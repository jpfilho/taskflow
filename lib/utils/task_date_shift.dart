import '../models/task.dart';

/// Instantâneo das datas originais de uma atividade para permitir reversão em 1 clique.
class TaskDateSnapshot {
  final String taskId;
  final String tarefa;
  final DateTime dataInicio;
  final DateTime dataFim;
  final List<GanttSegment> ganttSegments;
  final List<ExecutorPeriod> executorPeriods;
  final List<FrotaPeriod> frotaPeriods;

  const TaskDateSnapshot({
    required this.taskId,
    required this.tarefa,
    required this.dataInicio,
    required this.dataFim,
    required this.ganttSegments,
    required this.executorPeriods,
    required this.frotaPeriods,
  });

  factory TaskDateSnapshot.fromTask(Task task) {
    return TaskDateSnapshot(
      taskId: task.id,
      tarefa: task.tarefa,
      dataInicio: task.dataInicio,
      dataFim: task.dataFim,
      ganttSegments: List<GanttSegment>.unmodifiable(task.ganttSegments),
      executorPeriods: List<ExecutorPeriod>.unmodifiable(task.executorPeriods),
      frotaPeriods: List<FrotaPeriod>.unmodifiable(task.frotaPeriods),
    );
  }
}

/// Resultado planejado de deslocamento de datas para uma atividade.
class TaskDateShiftResult {
  final Task original;
  final Task shifted;
  final int deltaDiasSolicitado;
  final bool ajustouFimDeSemana;

  const TaskDateShiftResult({
    required this.original,
    required this.shifted,
    required this.deltaDiasSolicitado,
    required this.ajustouFimDeSemana,
  });

  int get totalSegmentos => original.ganttSegments.length;

  int get totalExecutorPeriods =>
      original.executorPeriods.fold(0, (acc, ep) => acc + ep.periods.length);

  int get totalFrotaPeriods =>
      original.frotaPeriods.fold(0, (acc, fp) => acc + fp.periods.length);
}

/// Resultado consolidado de uma operação de deslocamento em lote.
class TaskBatchShiftOutcome {
  final List<TaskDateSnapshot> snapshotsAplicados;
  final List<({String taskId, String tarefa})> falhas;

  const TaskBatchShiftOutcome({
    required this.snapshotsAplicados,
    required this.falhas,
  });

  int get totalAplicadas => snapshotsAplicados.length;
  int get totalFalhas => falhas.length;
  bool get teveFalha => falhas.isNotEmpty;
}

/// Motor puro e determinístico para deslocar atividades no tempo preservando
/// horários, duração relativa, segmentos do Gantt, períodos de executores e de frotas.
class TaskDateShiftPlanner {
  const TaskDateShiftPlanner._();

  /// Desloca [dt] em [deltaDias] usando aritmética de calendário civil (imune a DST).
  static DateTime deslocarDataCivil(DateTime dt, int deltaDias) {
    return DateTime(
      dt.year,
      dt.month,
      dt.day + deltaDias,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    );
  }

  /// Calcula a diferença em dias corridos entre a menor `dataInicio` de [tasks]
  /// e [novaDataInicio].
  static int calcularDeltaPorNovaDataInicio(
    List<Task> tasks,
    DateTime novaDataInicio,
  ) {
    if (tasks.isEmpty) return 0;
    var menorInicio = tasks.first.dataInicio;
    for (final t in tasks.skip(1)) {
      final diaT = DateTime(t.dataInicio.year, t.dataInicio.month, t.dataInicio.day);
      final diaMenor = DateTime(menorInicio.year, menorInicio.month, menorInicio.day);
      if (diaT.isBefore(diaMenor)) {
        menorInicio = t.dataInicio;
      }
    }
    final baseUtc = DateTime.utc(menorInicio.year, menorInicio.month, menorInicio.day);
    final novaUtc = DateTime.utc(novaDataInicio.year, novaDataInicio.month, novaDataInicio.day);
    return novaUtc.difference(baseUtc).inDays;
  }

  static int _ajusteDiaUtil(int weekday, int direcao) {
    if (weekday != DateTime.saturday && weekday != DateTime.sunday) return 0;
    if (direcao >= 0) {
      // Sábado (6) -> +2 (segunda); Domingo (7) -> +1 (segunda).
      return 8 - weekday;
    }
    // Ao antecipar: Sábado (6) -> -1 (sexta); Domingo (7) -> -2 (sexta).
    return weekday == DateTime.saturday ? -1 : -2;
  }

  /// Desloca o par `[inicio, fim]` em [deltaDias] dias corridos.
  /// Quando [ajustarFimDeSemana] é `true`, ajusta início e/ou fim que caírem em
  /// sábado/domingo para o próximo/anterior dia útil na direção do deslocamento.
  static ({DateTime inicio, DateTime fim, bool ajustouFimDeSemana})
      deslocarIntervalo(
    DateTime inicio,
    DateTime fim,
    int deltaDias, {
    bool ajustarFimDeSemana = false,
  }) {
    if (deltaDias == 0) {
      return (inicio: inicio, fim: fim, ajustouFimDeSemana: false);
    }

    var novoInicio = deslocarDataCivil(inicio, deltaDias);
    var novoFim = deslocarDataCivil(fim, deltaDias);
    var ajustou = false;

    if (ajustarFimDeSemana) {
      final ajusteInicio = _ajusteDiaUtil(novoInicio.weekday, deltaDias);
      if (ajusteInicio != 0) {
        novoInicio = deslocarDataCivil(novoInicio, ajusteInicio);
        novoFim = deslocarDataCivil(novoFim, ajusteInicio);
        ajustou = true;
      }

      final ajusteFim = _ajusteDiaUtil(novoFim.weekday, deltaDias);
      if (ajusteFim != 0) {
        novoFim = deslocarDataCivil(novoFim, ajusteFim);
        ajustou = true;
      }

      if (novoFim.isBefore(novoInicio)) {
        final candidato = DateTime(
          novoInicio.year,
          novoInicio.month,
          novoInicio.day,
          novoFim.hour,
          novoFim.minute,
          novoFim.second,
          novoFim.millisecond,
          novoFim.microsecond,
        );
        novoFim = candidato.isBefore(novoInicio) ? novoInicio : candidato;
      }
    }

    return (inicio: novoInicio, fim: novoFim, ajustouFimDeSemana: ajustou);
  }

  static List<GanttSegment> _deslocarListaSegmentos(
    List<GanttSegment> segments,
    int deltaDias, {
    required bool ajustarFimDeSemana,
    required void Function() onAjustouFimDeSemana,
  }) {
    return segments.map((seg) {
      final res = deslocarIntervalo(
        seg.dataInicio,
        seg.dataFim,
        deltaDias,
        ajustarFimDeSemana: ajustarFimDeSemana,
      );
      if (res.ajustouFimDeSemana) {
        onAjustouFimDeSemana();
      }
      return seg.copyWith(dataInicio: res.inicio, dataFim: res.fim);
    }).toList();
  }

  /// Planeja o deslocamento completo de [task] em [deltaDias] sem mutar [task].
  static TaskDateShiftResult planejarDeslocamentoTarefa(
    Task task,
    int deltaDias, {
    bool ajustarFimDeSemana = false,
  }) {
    var ajustou = false;

    final intervaloPrincipal = deslocarIntervalo(
      task.dataInicio,
      task.dataFim,
      deltaDias,
      ajustarFimDeSemana: ajustarFimDeSemana,
    );
    if (intervaloPrincipal.ajustouFimDeSemana) {
      ajustou = true;
    }

    var novoInicio = intervaloPrincipal.inicio;
    var novoFim = intervaloPrincipal.fim;

    final novosSegmentos = _deslocarListaSegmentos(
      task.ganttSegments,
      deltaDias,
      ajustarFimDeSemana: ajustarFimDeSemana,
      onAjustouFimDeSemana: () => ajustou = true,
    );

    if (novosSegmentos.isNotEmpty) {
      for (final seg in novosSegmentos) {
        if (seg.dataInicio.isBefore(novoInicio)) {
          novoInicio = seg.dataInicio;
        }
        if (seg.dataFim.isAfter(novoFim)) {
          novoFim = seg.dataFim;
        }
      }
    }

    final novosExecutorPeriods = task.executorPeriods
        .map(
          (ep) => ep.copyWith(
            periods: _deslocarListaSegmentos(
              ep.periods,
              deltaDias,
              ajustarFimDeSemana: ajustarFimDeSemana,
              onAjustouFimDeSemana: () => ajustou = true,
            ),
          ),
        )
        .toList();

    final novosFrotaPeriods = task.frotaPeriods
        .map(
          (fp) => fp.copyWith(
            periods: _deslocarListaSegmentos(
              fp.periods,
              deltaDias,
              ajustarFimDeSemana: ajustarFimDeSemana,
              onAjustouFimDeSemana: () => ajustou = true,
            ),
          ),
        )
        .toList();

    final shiftedTask = task.copyWith(
      dataInicio: novoInicio,
      dataFim: novoFim,
      ganttSegments: novosSegmentos,
      executorPeriods: novosExecutorPeriods,
      frotaPeriods: novosFrotaPeriods,
    );

    return TaskDateShiftResult(
      original: task,
      shifted: shiftedTask,
      deltaDiasSolicitado: deltaDias,
      ajustouFimDeSemana: ajustou,
    );
  }

  /// Planeja o deslocamento para todas as atividades de [tasks].
  static List<TaskDateShiftResult> planejarLote(
    List<Task> tasks,
    int deltaDias, {
    bool ajustarFimDeSemana = false,
  }) {
    return tasks
        .map(
          (t) => planejarDeslocamentoTarefa(
            t,
            deltaDias,
            ajustarFimDeSemana: ajustarFimDeSemana,
          ),
        )
        .toList();
  }

  /// Verifica se o dia civil de [novoFim] ultrapassa [menorTolerancia] SAP.
  static bool excedeToleranciaSap(DateTime novoFim, DateTime? menorTolerancia) {
    if (menorTolerancia == null) return false;
    final diaFim = DateTime(novoFim.year, novoFim.month, novoFim.day);
    final diaTol = DateTime(
      menorTolerancia.year,
      menorTolerancia.month,
      menorTolerancia.day,
    );
    return diaFim.isAfter(diaTol);
  }
}
