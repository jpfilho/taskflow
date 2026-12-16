import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../models/task.dart';
import '../models/status.dart';
import '../services/task_service.dart';
import '../services/status_service.dart';
import '../services/chat_service.dart';
import '../services/anexo_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../services/frota_service.dart';
import '../models/grupo_chat.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/at.dart';
import '../models/si.dart';
import 'chat_view.dart';
import '../utils/responsive.dart';
import '../features/warnings/warnings.dart';
import '../design_system/taskflow_design_system.dart';
import '../utils/clipboard_helper.dart';
import '../models/task_table_column.dart';
import 'common/task_table_column_picker_dialog.dart';
import 'common/activity_table_style.dart';
import 'common/sap_table_style.dart';
import 'notas_sap_vinculadas_dialog.dart';
import 'sap_tolerancia_icon.dart';
import '../features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_table_badge.dart';
import 'task_batch_date_shift_dialog.dart';
import '../utils/task_date_shift.dart';

class TaskTable extends StatefulWidget {
  final List<Task> tasks;
  final ScrollController scrollController;
  final ScrollController? horizontalController;
  final TaskService? taskService;
  final Function(Task)? onTaskSelected;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;
  final bool? allSubtasksExpanded; // Estado compartilhado
  final VoidCallback? onToggleAllSubtasks; // Callback compartilhado
  final Set<String>?
  expandedTasks; // Estado compartilhado de tarefas expandidas
  final Function(String, bool)?
  onTaskExpanded; // Callback quando uma tarefa é expandida/colapsada
  final String? sortColumn; // Coluna de ordenação atual
  final Function(Task)? getSortValue; // Função para obter valor de ordenação
  /// Chamado quando o carregamento de contagens (notas, ordens, ícones etc.) termina (para feedback visual de loading na tela de Atividades).
  final VoidCallback? onCountsLoaded;

  /// Mapa taskId -> lista de alertas. Se null, usa mock para UI.
  final Map<String, List<TaskWarning>>? warningsByTaskId;

  /// Indica se as tarefas ainda estão sendo carregadas (evita mostrar 'Nenhuma tarefa encontrada' prematuramente).
  final bool isLoading;

  /// Controller opcional de Apoios Operacionais (carregamento em lote desacoplado).
  final TaskApoioUiController? apoioController;
  final String? currentUserId;
  final String? currentUserName;
  final Future<Map<String, int>> Function(List<String> taskIds)? notasCountLoader;
  final Future<Map<String, int>> Function(List<String> taskIds)? ordensCountLoader;
  final Future<List<NotaSAP>> Function(String taskId)? notasByTaskLoader;
  final Future<List<Ordem>> Function(String taskId)? ordensByTaskLoader;
  final Future<List<AT>> Function(String taskId)? atsByTaskLoader;
  final Future<List<SI>> Function(String taskId)? sisByTaskLoader;
  final bool canBatchShiftDates;
  final Future<void> Function()? onBatchDatesShifted;
  final Future<TaskBatchShiftOutcome> Function(
    List<Task> tarefas,
    int deltaDias,
    bool ajustarFimDeSemana,
    void Function(int processadas, int total) onProgress,
  )?
  batchShiftExecutor;
  final Future<({int restauradas, List<({String taskId, String tarefa})> falhas})>
  Function(
    List<TaskDateSnapshot> snapshots,
    void Function(int processadas, int total) onProgress,
  )?
  batchUndoExecutor;

  const TaskTable({
    super.key,
    required this.tasks,
    required this.scrollController,
    this.horizontalController,
    this.taskService,
    this.onTaskSelected,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
    this.allSubtasksExpanded,
    this.onToggleAllSubtasks,
    this.expandedTasks,
    this.onTaskExpanded,
    this.sortColumn,
    this.getSortValue,
    this.onCountsLoaded,
    this.warningsByTaskId,
    this.isLoading = false,
    this.apoioController,
    this.currentUserId,
    this.currentUserName,
    this.notasCountLoader,
    this.ordensCountLoader,
    this.notasByTaskLoader,
    this.ordensByTaskLoader,
    this.atsByTaskLoader,
    this.sisByTaskLoader,
    this.canBatchShiftDates = false,
    this.onBatchDatesShifted,
    this.batchShiftExecutor,
    this.batchUndoExecutor,
  });

  @override
  State<TaskTable> createState() => _TaskTableState();
}

class _TaskTableState extends State<TaskTable> {
  Timer? _emptyTimer;
  bool _showEmptyMessage = false;
  bool _selectionMode = false;
  final Set<String> _selectedTaskIds = <String>{};
  List<TaskDateSnapshot> _lastShiftSnapshots = const [];
  bool _isUndoingShift = false;

  Set<String> get _expandedTasks {
    if (widget.expandedTasks != null) {
      return widget.expandedTasks!;
    }
    return _localExpandedTasks;
  }

  final Set<String> _localExpandedTasks =
      {}; // IDs das tarefas expandidas (fallback local)
  final Map<String, List<Task>> _loadedSubtasks =
      {}; // Cache de subtarefas carregadas
  final StatusService _statusService = StatusService();
  final ChatService _chatService = ChatService();
  final AnexoService _anexoService = AnexoService();
  final NotaSAPService _notaSAPService = NotaSAPService();
  final OrdemService _ordemService = OrdemService();
  final ATService _atService = ATService();
  final SIService _siService = SIService();
  final FrotaService _frotaService = FrotaService();
  Map<String, Status> _statusMap = {}; // Mapa de código de status -> Status
  Map<String, int> _mensagensCount =
      {}; // Mapa de taskId -> quantidade de mensagens
  Map<String, int> _anexosCount = {}; // Mapa de taskId -> quantidade de anexos
  Map<String, int> _notasSAPCount =
      {}; // Mapa de taskId -> quantidade de notas SAP
  Map<String, int> _ordensCount = {}; // Mapa de taskId -> quantidade de ordens
  Map<String, int> _atsCount = {}; // Mapa de taskId -> quantidade de ATs
  Map<String, int> _sisCount = {}; // Mapa de taskId -> quantidade de SIs
  Map<String, int> _notasNaoEncerradas =
      {}; // taskId -> qtd notas com status não encerrado
  Map<String, int> _ordensNaoEncerradas =
      {}; // taskId -> qtd ordens não encerradas
  Map<String, DateTime> _notasMenorTolerancia = {};
  Map<String, DateTime> _ordensMenorTolerancia = {};
  Map<String, int> _atsNaoEncerradas = {}; // taskId -> qtd ATs não encerradas
  Map<String, int> _frotasCount = {}; // Mapa de taskId -> quantidade de frotas
  Map<String, String> _frotasNomes = {}; // Mapa de taskId -> nome da frota
  bool get _allSubtasksExpanded =>
      widget.allSubtasksExpanded ?? false; // Estado compartilhado ou local

  StreamSubscription<String>? _statusChangeSubscription;

  int _countsLoadSeq = 0;
  int _subtasksLoadSeq = 0;
  final Set<String> _loadingSubtasksIds = <String>{};
  bool _openingDetailModal = false;

  // Controladores separados: corpo (rolagem principal) e cabeçalho (seguidor)
  late ScrollController _bodyHorizontalController;
  late ScrollController _headerHorizontalController;
  bool _ownsBodyController = true;
  bool _isSyncingHorizontal = false;

  void _syncHeaderHorizontalScroll() {
    if (_isSyncingHorizontal || !_headerHorizontalController.hasClients) return;
    _isSyncingHorizontal = true;
    try {
      final max = _headerHorizontalController.position.maxScrollExtent;
      final target = _bodyHorizontalController.offset.clamp(0.0, max);
      if (_headerHorizontalController.offset != target) {
        _headerHorizontalController.jumpTo(target);
      }
    } catch (_) {
    } finally {
      _isSyncingHorizontal = false;
    }
  }

  void _syncBodyHorizontalScroll() {
    if (_isSyncingHorizontal || !_bodyHorizontalController.hasClients) return;
    _isSyncingHorizontal = true;
    try {
      final max = _bodyHorizontalController.position.maxScrollExtent;
      final target = _headerHorizontalController.offset.clamp(0.0, max);
      if (_bodyHorizontalController.offset != target) {
        _bodyHorizontalController.jumpTo(target);
      }
    } catch (_) {
    } finally {
      _isSyncingHorizontal = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _startEmptyTimer();
    _bodyHorizontalController =
        widget.horizontalController ?? ScrollController();
    _ownsBodyController = widget.horizontalController == null;
    _headerHorizontalController = ScrollController();
    TaskTableColumnService.instance.columnsNotifier.addListener(_onColumnsChanged);
    unawaited(TaskTableColumnService.instance.loadColumns());
    // Sincronização bidirecional entre corpo e cabeçalho
    _bodyHorizontalController.addListener(_syncHeaderHorizontalScroll);
    _headerHorizontalController.addListener(_syncBodyHorizontalScroll);
    _loadStatus();
    _loadCounts();
    _loadAllSubtasks();
    // Escutar mudanças nos status
    _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
      _loadStatus(); // Recarregar quando houver mudança
    });
  }

  void _onColumnsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _emptyTimer?.cancel();
    _statusChangeSubscription?.cancel();
    TaskTableColumnService.instance.columnsNotifier.removeListener(_onColumnsChanged);
    _bodyHorizontalController.removeListener(_syncHeaderHorizontalScroll);
    _headerHorizontalController.removeListener(_syncBodyHorizontalScroll);
    if (_ownsBodyController) {
      _bodyHorizontalController.dispose();
    }
    _headerHorizontalController.dispose();
    super.dispose();
  }

  // Carregar subtarefas sob demanda (apenas se allSubtasksExpanded for true ou se já estiverem em _expandedTasks)
  Future<void> _loadAllSubtasks() async {
    if (widget.taskService == null) return;
    final bool expandAll = widget.allSubtasksExpanded ?? false;
    if (!expandAll && _expandedTasks.isEmpty) return;

    final mySeq = _subtasksLoadSeq;
    try {
      final tasksToLoad = widget.tasks
          .where((t) => t.parentId == null && (expandAll || _expandedTasks.contains(t.id)))
          .where((t) => !_loadedSubtasks.containsKey(t.id))
          .toList();

      if (tasksToLoad.isEmpty) return;

      final Map<String, List<Task>> newSubtasks = {};
      final Set<String> newExpanded = {};

      for (var mainTask in tasksToLoad) {
        try {
          final subtasks = await widget.taskService!.getSubtasks(mainTask.id);
          if (!mounted || mySeq != _subtasksLoadSeq) return;
          if (subtasks.isNotEmpty) {
            newSubtasks[mainTask.id] = subtasks;
            if (expandAll) {
              newExpanded.add(mainTask.id);
            }
          }
        } catch (e) {
          debugPrint('Erro ao carregar subtarefas de ${mainTask.id}: $e');
        }
      }

      if (mounted && mySeq == _subtasksLoadSeq && newSubtasks.isNotEmpty) {
        setState(() {
          _loadedSubtasks.addAll(newSubtasks);
          _expandedTasks.addAll(newExpanded);
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar subtarefas: $e');
    }
  }

  @override
  void didUpdateWidget(TaskTable oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.horizontalController != widget.horizontalController) {
      _bodyHorizontalController.removeListener(_syncHeaderHorizontalScroll);
      if (_ownsBodyController) {
        _bodyHorizontalController.dispose();
      }
      _bodyHorizontalController =
          widget.horizontalController ?? ScrollController();
      _ownsBodyController = widget.horizontalController == null;
      _bodyHorizontalController.addListener(_syncHeaderHorizontalScroll);
    }

    // Sincronizar estado de expansão quando allSubtasksExpanded mudar
    if (oldWidget.allSubtasksExpanded != widget.allSubtasksExpanded) {
      // Obter todas as tarefas principais que têm subtarefas OU períodos por executor
      final mainTasks = widget.tasks.where((t) => t.parentId == null).toList();
      final tasksToToggle = <String>[];

      for (var task in mainTasks) {
        final hasSubtasks =
            _loadedSubtasks.containsKey(task.id) &&
            _loadedSubtasks[task.id]!.isNotEmpty;
        final hasExecutorPeriods = task.executorPeriods.isNotEmpty;
        final hasFrotaPeriods = task.frotaPeriods.isNotEmpty;

        if (hasSubtasks || hasExecutorPeriods || hasFrotaPeriods) {
          tasksToToggle.add(task.id);
        }
      }

      if (mounted) {
        setState(() {
          if (widget.allSubtasksExpanded ?? false) {
            // Expandir todas
            _expandedTasks.addAll(tasksToToggle);
          } else {
            // Colapsar todas
            _expandedTasks.removeAll(tasksToToggle);
          }
        });
      }
    }

    // Sincronizar estado de expansão quando expandedTasks mudar externamente
    if (oldWidget.expandedTasks != widget.expandedTasks &&
        widget.expandedTasks != null) {
      if (mounted) {
        setState(() {
          // O estado já está sincronizado através do getter _expandedTasks
        });
      }
    }

    // Sincronizar estado vazio/carregamento quando isLoading mudar
    if (oldWidget.isLoading != widget.isLoading) {
      if (widget.isLoading) {
        _emptyTimer?.cancel();
        _showEmptyMessage = false;
      } else if (widget.tasks.isEmpty) {
        _emptyTimer?.cancel();
        _showEmptyMessage = true;
      }
    }

    // Recarregar contagens e subtarefas se as tarefas mudaram
    // Usar WidgetsBinding para evitar setState durante build
    final tasksChanged =
        oldWidget.tasks.length != widget.tasks.length ||
        oldWidget.tasks.map((t) => t.id).join(',') !=
            widget.tasks.map((t) => t.id).join(',');

    if (tasksChanged && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          if (widget.tasks.isEmpty) {
            _startEmptyTimer();
          } else {
            _emptyTimer?.cancel();
            _showEmptyMessage = false;
          }
          _loadCounts();
          // Limpar cache de subtarefas para forçar recarregamento
          ++_subtasksLoadSeq;
          _loadedSubtasks.clear();
          _loadingSubtasksIds.clear();
          _loadAllSubtasks();

          // Se todas as subtarefas devem estar colapsadas por padrão, garantir isso
          if (!(widget.allSubtasksExpanded ?? false) && mounted) {
            setState(() {
              // Remover todas as tarefas expandidas que têm subtarefas
              final mainTasksWithSubtasks = widget.tasks
                  .where(
                    (t) =>
                        t.parentId == null &&
                        _loadedSubtasks.containsKey(t.id) &&
                        _loadedSubtasks[t.id]!.isNotEmpty,
                  )
                  .map((t) => t.id)
                  .toList();
              _expandedTasks.removeWhere(
                (id) => mainTasksWithSubtasks.contains(id),
              );
            });
          }
        }
      });
    }
  }

  void _startEmptyTimer() {
    _emptyTimer?.cancel();
    _showEmptyMessage = false;
    _emptyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && widget.tasks.isEmpty && !widget.isLoading) {
        setState(() {
          _showEmptyMessage = true;
        });
      }
    });
  }

  Future<void> _loadCounts() async {
    if (!mounted) return;
    final mySeq = ++_countsLoadSeq;
    if (widget.tasks.isEmpty) {
      final hadCounts = _mensagensCount.isNotEmpty ||
          _anexosCount.isNotEmpty ||
          _notasSAPCount.isNotEmpty ||
          _ordensCount.isNotEmpty ||
          _atsCount.isNotEmpty ||
          _sisCount.isNotEmpty ||
          _frotasCount.isNotEmpty ||
          _frotasNomes.isNotEmpty ||
          _notasNaoEncerradas.isNotEmpty ||
          _ordensNaoEncerradas.isNotEmpty ||
          _atsNaoEncerradas.isNotEmpty ||
          _notasMenorTolerancia.isNotEmpty ||
          _ordensMenorTolerancia.isNotEmpty;
      if (hadCounts) {
        setState(() {
          _mensagensCount = {};
          _anexosCount = {};
          _notasSAPCount = {};
          _ordensCount = {};
          _atsCount = {};
          _sisCount = {};
          _frotasCount = {};
          _frotasNomes = {};
          _notasNaoEncerradas = {};
          _ordensNaoEncerradas = {};
          _atsNaoEncerradas = {};
          _notasMenorTolerancia = {};
          _ordensMenorTolerancia = {};
        });
      }
      widget.onCountsLoaded?.call();
      return;
    }

    try {
      final taskIds = widget.tasks.map((t) => t.id).toList();

      // Carregamento em lote desacoplado de Apoios Operacionais (sem N+1 e sem bloquear a tabela)
      if (widget.apoioController != null &&
          TaskTableColumnService.instance.visibleColumns.contains(
            TaskTableColumn.apoios,
          )) {
        widget.apoioController!.registrarTasksConhecidas(widget.tasks);
        unawaited(widget.apoioController!.carregarResumosEmLote(taskIds));
      }

      // Carregar contagens em paralelo
      final mensagensFuture = _chatService
          .contarMensagensPorTarefas(taskIds)
          .catchError((_) => <String, int>{});
      final anexosFuture = _anexoService
          .contarAnexosPorTarefas(taskIds)
          .catchError((_) => <String, int>{});
      final notasLoader =
          widget.notasCountLoader ?? _notaSAPService.contarNotasPorTarefas;
      final notasSAPFuture = notasLoader(taskIds)
          .catchError((_) => <String, int>{});
      final ordensLoader =
          widget.ordensCountLoader ?? _ordemService.contarOrdensPorTarefas;
      final ordensFuture = ordensLoader(taskIds)
          .catchError((_) => <String, int>{});
      final atsFuture = _atService
          .contarATsPorTarefas(taskIds)
          .catchError((_) => <String, int>{});
      final sisFuture = _siService
          .contarSIsPorTarefas(taskIds)
          .catchError((_) => <String, int>{});
      final frotasFuture = _frotaService
          .contarFrotasPorTarefas(taskIds)
          .catchError((_) => <String, int>{});
      final encerramentoFuture = widget.taskService != null
          ? widget.taskService!
                .getEncerramentoSapPorTarefas(taskIds)
                .catchError(
                  (_) => (
                    notasNaoEncerradas: <String, int>{},
                    ordensNaoEncerradas: <String, int>{},
                    atsNaoEncerradas: <String, int>{},
                  ),
                )
          : Future.value((
              notasNaoEncerradas: <String, int>{},
              ordensNaoEncerradas: <String, int>{},
              atsNaoEncerradas: <String, int>{},
            ));

      final notasToleranciaFuture = _notaSAPService
          .obterMenorToleranciaPorTarefas(taskIds)
          .catchError((_) => <String, DateTime>{});
      final ordensToleranciaFuture = _ordemService
          .obterMenorToleranciaPorTarefas(taskIds)
          .catchError((_) => <String, DateTime>{});

      final results = await Future.wait([
        mensagensFuture,
        anexosFuture,
        notasSAPFuture,
        ordensFuture,
        atsFuture,
        sisFuture,
        frotasFuture,
        encerramentoFuture,
        notasToleranciaFuture,
        ordensToleranciaFuture,
      ]);

      if (!mounted || mySeq != _countsLoadSeq) return;

      // Carregar nomes das frotas (nome - placa - modelo): preferir task.frota das tasks já carregadas (inclui marca)
      final frotasCountMap = results[6] as Map<String, int>;
      final frotasNomesMap = <String, String>{};
      for (var task in widget.tasks) {
        if (frotasCountMap[task.id] != null && frotasCountMap[task.id]! > 0) {
          if (task.frota.isNotEmpty && task.frota != '-N/A-') {
            frotasNomesMap[task.id] = task.frota;
          }
        }
      }

      final enc = results.length > 7 ? results[7] : null;
      final notasNaoEnc = enc != null
          ? Map<String, int>.from((enc as dynamic).notasNaoEncerradas as Map)
          : <String, int>{};
      final ordensNaoEnc = enc != null
          ? Map<String, int>.from((enc as dynamic).ordensNaoEncerradas as Map)
          : <String, int>{};
      final atsNaoEnc = enc != null
          ? Map<String, int>.from((enc as dynamic).atsNaoEncerradas as Map)
          : <String, int>{};

      setState(() {
        _mensagensCount = results[0] as Map<String, int>;
        _anexosCount = results[1] as Map<String, int>;
        _notasSAPCount = results[2] as Map<String, int>;
        _ordensCount = results[3] as Map<String, int>;
        _atsCount = results[4] as Map<String, int>;
        _sisCount = results[5] as Map<String, int>;
        _frotasCount = frotasCountMap;
        _frotasNomes = frotasNomesMap;
        _notasNaoEncerradas = notasNaoEnc;
        _ordensNaoEncerradas = ordensNaoEnc;
        _atsNaoEncerradas = atsNaoEnc;
        _notasMenorTolerancia = results[8] as Map<String, DateTime>;
        _ordensMenorTolerancia = results[9] as Map<String, DateTime>;
      });
      widget.onCountsLoaded?.call();
    } catch (e) {
      print('Erro ao carregar contagens: $e');
      if (mounted && mySeq == _countsLoadSeq) {
        widget.onCountsLoaded?.call();
      }
    }
  }

  Future<void> _fallbackLoadCountsPerTask() async {
    // Evitar rodadas concorrentes
    if (!mounted || widget.tasks.isEmpty) return;

    // Limitar paralelismo para não sobrecarregar
    const int batchSize = 12;
    final tasks = widget.tasks;

    Future<void> processTask(Task t) async {
      try {
        // NOTAS
        if ((_notasSAPCount[t.id] ?? 0) == 0) {
          final notas = await _notaSAPService.getNotasPorTarefa(t.id);
          if (notas.isNotEmpty && mounted) {
            setState(() => _notasSAPCount[t.id] = notas.length);
          }
        }
        // ORDENS
        if ((_ordensCount[t.id] ?? 0) == 0) {
          final ordens = await _ordemService.getOrdensPorTarefa(t.id);
          if (ordens.isNotEmpty && mounted) {
            setState(() => _ordensCount[t.id] = ordens.length);
          }
        }
        // ATs
        if ((_atsCount[t.id] ?? 0) == 0) {
          final ats = await _atService.getATsPorTarefa(t.id);
          if (ats.isNotEmpty && mounted) {
            setState(() => _atsCount[t.id] = ats.length);
          }
        }
        // SIs
        if ((_sisCount[t.id] ?? 0) == 0) {
          final sis = await _siService.getSIsPorTarefa(t.id);
          if (sis.isNotEmpty && mounted) {
            setState(() => _sisCount[t.id] = sis.length);
          }
        }
        // FROTAS (nome por tarefa já tratado; aqui só count)
        if ((_frotasCount[t.id] ?? 0) == 0) {
          // Se a task já traz frotaIds/frota, refletir como contagem mínima
          final fallback = t.frotaIds.isNotEmpty
              ? t.frotaIds.length
              : ((t.frota.isNotEmpty && t.frota != '-N/A-') ? 1 : 0);
          if (fallback > 0 && mounted) {
            setState(() => _frotasCount[t.id] = fallback);
          }
        }
      } catch (_) {
        // Silenciar erros de rede pontuais
      }
    }

    for (int i = 0; i < tasks.length; i += batchSize) {
      final slice = tasks.sublist(
        i,
        i + batchSize > tasks.length ? tasks.length : i + batchSize,
      );
      await Future.wait(slice.map(processTask));
      if (!mounted) break;
    }
  }

  Future<void> _loadStatus() async {
    if (!mounted) return;
    try {
      final statusList = await _statusService.getAllStatus();
      if (mounted) {
        setState(() {
          _statusMap = {for (var status in statusList) status.codigo: status};
        });
      }
    } catch (e) {
      print('Erro ao carregar status: $e');
    }
  }

  Color _getStatusBackgroundColor(String status) {
    final statusObj = _statusMap[status];
    final effectiveCode = statusObj?.codigo ?? status;
    final effectiveColor =
        statusObj?.color ?? TaskTableRowSurface.fallbackStatusColor(status);
    return TaskTableRowSurface.resolveBackgroundColor(
      context,
      status: effectiveCode,
      statusColor: effectiveColor,
    );
  }

  Color _getStatusBadgeColor(String status) {
    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      // Usar a cor do status para o badge
      return statusObj.color;
    }

    // Fallback para cores padrão se não encontrar
    return TaskTableRowSurface.fallbackStatusColor(status);
  }

  // Organizar tarefas em hierarquia
  List<Task> _buildHierarchicalTasks() {
    final List<Task> hierarchicalTasks = [];
    final mainTasks = widget.tasks.where((t) => t.parentId == null).toList();

    for (final mainTask in mainTasks) {
      hierarchicalTasks.add(mainTask);
      final isExpanded = _expandedTasks.contains(mainTask.id);

      // Subtarefas vindas diretamente da lista de tasks (carregadas no pai)
      final subtasksFromWidget = widget.tasks
          .where((t) => t.parentId == mainTask.id)
          .toList();

      // Se a tarefa está expandida e tem subtarefas (do pai ou carregadas aqui), adicionar
      if (isExpanded) {
        if (subtasksFromWidget.isNotEmpty) {
          hierarchicalTasks.addAll(subtasksFromWidget);
        } else if (_loadedSubtasks.containsKey(mainTask.id)) {
          hierarchicalTasks.addAll(_loadedSubtasks[mainTask.id]!);
        }
      }

      // Se a tarefa está expandida, criar linhas virtuais agrupadas por período para executores e frota
      if (isExpanded) {
        if (mainTask.executorPeriods.isNotEmpty) {
          // Agrupar executores que possuem o mesmo período
          final Map<String, List<ExecutorPeriod>> groupedExecutors = {};
          final Map<String, ({DateTime minDate, DateTime maxDate})> groupDates = {};

          for (var executorPeriod in mainTask.executorPeriods) {
            DateTime? minDate;
            DateTime? maxDate;
            for (var period in executorPeriod.periods) {
              if (minDate == null || period.dataInicio.isBefore(minDate)) {
                minDate = period.dataInicio;
              }
              if (maxDate == null || period.dataFim.isAfter(maxDate)) {
                maxDate = period.dataFim;
              }
            }
            minDate ??= mainTask.dataInicio;
            maxDate ??= mainTask.dataFim;

            final periodKey =
                '${minDate.year}-${minDate.month.toString().padLeft(2, '0')}-${minDate.day.toString().padLeft(2, '0')}_'
                '${maxDate.year}-${maxDate.month.toString().padLeft(2, '0')}-${maxDate.day.toString().padLeft(2, '0')}';

            groupedExecutors.putIfAbsent(periodKey, () => []).add(executorPeriod);
            groupDates[periodKey] = (minDate: minDate, maxDate: maxDate);
          }

          for (var entry in groupedExecutors.entries) {
            final periodKey = entry.key;
            final group = entry.value;
            final dates = groupDates[periodKey]!;

            final executorNomes = group
                .map((e) => e.executorNome.trim())
                .where((n) => n.isNotEmpty)
                .toSet()
                .toList();
            final nomesJuntos = executorNomes.join(', ');
            final executorIds = group.map((e) => e.executorId).toList();

            // Combinar períodos de gantt evitando duplicatas
            final List<GanttSegment> combinedSegments = [];
            for (var ep in group) {
              for (var seg in ep.periods) {
                final exists = combinedSegments.any((s) =>
                    s.dataInicio.isAtSameMomentAs(seg.dataInicio) &&
                    s.dataFim.isAtSameMomentAs(seg.dataFim));
                if (!exists) {
                  combinedSegments.add(seg);
                }
              }
            }
            if (combinedSegments.isEmpty) {
              combinedSegments.add(GanttSegment(
                dataInicio: dates.minDate,
                dataFim: dates.maxDate,
                label: 'EXECUCAO',
                tipo: 'EXECUCAO',
              ));
            }

            final virtualTaskId =
                '${mainTask.id}_executor_${group.first.executorId}_${dates.minDate.millisecondsSinceEpoch}';

            final virtualTask = Task(
              id: virtualTaskId,
              parentId: mainTask.id,
              statusId: mainTask.statusId,
              regionalId: mainTask.regionalId,
              divisaoId: mainTask.divisaoId,
              segmentoId: mainTask.segmentoId,
              localIds: mainTask.localIds,
              executorIds: executorIds,
              equipeIds: mainTask.equipeIds,
              frotaIds: mainTask.frotaIds,
              localId: mainTask.localId,
              equipeId: mainTask.equipeId,
              status: mainTask.status,
              statusNome: mainTask.statusNome,
              regional: mainTask.regional,
              divisao: mainTask.divisao,
              locais: mainTask.locais,
              tipo: mainTask.tipo,
              ordem: mainTask.ordem,
              tarefa: nomesJuntos,
              executores: executorNomes,
              equipes: mainTask.equipes,
              executor: nomesJuntos,
              frota: mainTask.frota,
              coordenador: mainTask.coordenador,
              si: mainTask.si,
              dataInicio: dates.minDate,
              dataFim: dates.maxDate,
              ganttSegments: combinedSegments,
              executorPeriods: const [],
              frotaPeriods: const [],
              observacoes: mainTask.observacoes,
              horasPrevistas: mainTask.horasPrevistas,
              horasExecutadas: mainTask.horasExecutadas,
              prioridade: mainTask.prioridade,
            );

            hierarchicalTasks.add(virtualTask);
          }
        }

        if (mainTask.frotaPeriods.isNotEmpty) {
          // Agrupar frotas que possuem o mesmo período
          final Map<String, List<FrotaPeriod>> groupedFrota = {};
          final Map<String, ({DateTime minDate, DateTime maxDate})> groupDates = {};

          for (var frotaPeriod in mainTask.frotaPeriods) {
            DateTime? minDate;
            DateTime? maxDate;
            for (var period in frotaPeriod.periods) {
              if (minDate == null || period.dataInicio.isBefore(minDate)) {
                minDate = period.dataInicio;
              }
              if (maxDate == null || period.dataFim.isAfter(maxDate)) {
                maxDate = period.dataFim;
              }
            }
            minDate ??= mainTask.dataInicio;
            maxDate ??= mainTask.dataFim;

            final periodKey =
                '${minDate.year}-${minDate.month.toString().padLeft(2, '0')}-${minDate.day.toString().padLeft(2, '0')}_'
                '${maxDate.year}-${maxDate.month.toString().padLeft(2, '0')}-${maxDate.day.toString().padLeft(2, '0')}';

            groupedFrota.putIfAbsent(periodKey, () => []).add(frotaPeriod);
            groupDates[periodKey] = (minDate: minDate, maxDate: maxDate);
          }

          for (var entry in groupedFrota.entries) {
            final periodKey = entry.key;
            final group = entry.value;
            final dates = groupDates[periodKey]!;

            final frotaNomes = group
                .map((f) => f.frotaNome.trim())
                .where((n) => n.isNotEmpty)
                .toSet()
                .toList();
            final veiculosJuntos = frotaNomes.join(', ');
            final frotaIds = group.map((f) => f.frotaId).toList();

            // Combinar períodos de gantt evitando duplicatas
            final List<GanttSegment> combinedSegments = [];
            for (var fp in group) {
              for (var seg in fp.periods) {
                final exists = combinedSegments.any((s) =>
                    s.dataInicio.isAtSameMomentAs(seg.dataInicio) &&
                    s.dataFim.isAtSameMomentAs(seg.dataFim));
                if (!exists) {
                  combinedSegments.add(seg);
                }
              }
            }
            if (combinedSegments.isEmpty) {
              combinedSegments.add(GanttSegment(
                dataInicio: dates.minDate,
                dataFim: dates.maxDate,
                label: 'EXECUCAO',
                tipo: 'EXECUCAO',
              ));
            }

            final virtualTaskId =
                '${mainTask.id}_frota_${group.first.frotaId}_${dates.minDate.millisecondsSinceEpoch}';

            final virtualTask = Task(
              id: virtualTaskId,
              parentId: mainTask.id,
              statusId: mainTask.statusId,
              regionalId: mainTask.regionalId,
              divisaoId: mainTask.divisaoId,
              segmentoId: mainTask.segmentoId,
              localIds: mainTask.localIds,
              executorIds: mainTask.executorIds,
              equipeIds: mainTask.equipeIds,
              frotaIds: frotaIds,
              localId: mainTask.localId,
              equipeId: mainTask.equipeId,
              status: mainTask.status,
              statusNome: mainTask.statusNome,
              regional: mainTask.regional,
              divisao: mainTask.divisao,
              locais: mainTask.locais,
              tipo: mainTask.tipo,
              ordem: mainTask.ordem,
              tarefa: veiculosJuntos,
              executores: mainTask.executores,
              equipes: mainTask.equipes,
              executor: mainTask.executor,
              frota: veiculosJuntos,
              coordenador: mainTask.coordenador,
              si: mainTask.si,
              dataInicio: dates.minDate,
              dataFim: dates.maxDate,
              ganttSegments: combinedSegments,
              executorPeriods: const [],
              frotaPeriods: const [],
              observacoes: mainTask.observacoes,
              horasPrevistas: mainTask.horasPrevistas,
              horasExecutadas: mainTask.horasExecutadas,
              prioridade: mainTask.prioridade,
            );

            hierarchicalTasks.add(virtualTask);
          }
        }
      }
    }

    return hierarchicalTasks;
  }

  void _toggleAllSubtasks() {
    // Se há callback compartilhado, usar ele; senão, usar lógica local
    if (widget.onToggleAllSubtasks != null) {
      widget.onToggleAllSubtasks!();
    } else {
      setState(() {
        final newState = !_allSubtasksExpanded;

        // Obter todas as tarefas principais que têm subtarefas
        final mainTasksWithSubtasks = widget.tasks
            .where(
              (t) =>
                  t.parentId == null &&
                  _loadedSubtasks.containsKey(t.id) &&
                  _loadedSubtasks[t.id]!.isNotEmpty,
            )
            .map((t) => t.id)
            .toList();

        if (newState) {
          // Expandir todas
          _expandedTasks.addAll(mainTasksWithSubtasks);
        } else {
          // Colapsar todas
          _expandedTasks.removeWhere(
            (id) => mainTasksWithSubtasks.contains(id),
          );
        }
      });
    }
  }

  Future<void> _toggleExpand(String taskId) async {
    final isCurrentlyExpanded = _expandedTasks.contains(taskId);
    final newExpandedState = !isCurrentlyExpanded;

    print('   Estado atual: ${_expandedTasks.toList()}');
    print('   onTaskExpanded disponível: ${widget.onTaskExpanded != null}');

    // Notificar o callback compartilhado se existir
    if (widget.onTaskExpanded != null) {
      print('   Chamando onTaskExpanded...');
      widget.onTaskExpanded!(taskId, newExpandedState);
    } else {
      // Fallback para estado local
      print('   Usando estado local...');
      setState(() {
        if (newExpandedState) {
          _localExpandedTasks.add(taskId);
        } else {
          _localExpandedTasks.remove(taskId);
        }
      });
    }

    // Carregar subtarefas se ainda não foram carregadas
    if (newExpandedState &&
        widget.taskService != null &&
        !_loadedSubtasks.containsKey(taskId)) {
      if (_loadingSubtasksIds.contains(taskId)) return;
      _loadingSubtasksIds.add(taskId);
      final mySeq = _subtasksLoadSeq;
      try {
        final subtasks = await widget.taskService!.getSubtasks(taskId);
        if (!mounted || mySeq != _subtasksLoadSeq) return;
        setState(() {
          _loadedSubtasks[taskId] = subtasks;
        });
      } catch (e) {
        print('Erro ao carregar subtarefas: $e');
        if (mounted && mySeq == _subtasksLoadSeq) {
          if (widget.onTaskExpanded == null) {
            setState(() {
              _localExpandedTasks.remove(taskId);
            });
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Não foi possível carregar as subtarefas. Tente novamente.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        _loadingSubtasksIds.remove(taskId);
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    final colors = context.tfColors;
    final hierarchicalTasks = _buildHierarchicalTasks();
    print('📋 [DEBUG-TASK-TABLE] build: widget.tasks=${widget.tasks.length}, isLoading=${widget.isLoading}, hierarchicalTasks=${hierarchicalTasks.length}, showEmpty=$_showEmptyMessage');

    if (hierarchicalTasks.isEmpty) {
      print('⚠️ [DEBUG-TASK-TABLE] hierarchicalTasks está VAZIO! Exibindo loading? (${!_showEmptyMessage || widget.isLoading})');
      if (!_showEmptyMessage || widget.isLoading) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: TFLoading(
              message: 'Carregando tarefas...',
            ),
          ),
        );
      } else {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: TFEmptyState(
              icon: Icons.assignment_outlined,
              title: 'Nenhuma tarefa encontrada',
              description: 'Nenhuma tarefa corresponde aos filtros aplicados.',
            ),
          ),
        );
      }
    }

    final selectableTasks = filtrarTarefasSelecionaveisLote(hierarchicalTasks);
    final selectedSelectableCount = selectableTasks
        .where((t) => _selectedTaskIds.contains(t.id))
        .length;

    // Em qualquer dispositivo: faixa superior fixa (mesma altura da linha de mês do Gantt)
    // para o cabeçalho da tabela e o cabeçalho dos dias do Gantt iniciarem e terminarem na mesma altura.
    return Container(
      decoration: BoxDecoration(border: Border.all(color: colors.borderSubtle)),
      child: Column(
        children: [
          if (widget.canBatchShiftDates &&
              (_selectionMode || _lastShiftSnapshots.isNotEmpty))
            TaskBatchSelectionBar(
              selectionMode: _selectionMode,
              selectedCount: selectedSelectableCount,
              totalSelectableCount: selectableTasks.length,
              undoCount: _lastShiftSnapshots.length,
              isUndoing: _isUndoingShift,
              onSelectAllToggle: () => _toggleSelectAllTasks(selectableTasks),
              onOpenShiftDialog: () =>
                  _abrirModalDeslocamento(selectableTasks),
              onExitSelectionMode: () => setState(() {
                _selectionMode = false;
                _selectedTaskIds.clear();
              }),
              onUndoLastShift: _desfazerUltimoDeslocamento,
              onDismissUndo: () =>
                  setState(() => _lastShiftSnapshots = const []),
            ),
          TaskTableHeaderBar(
            isMobile: isMobile,
            onConfigureColumns: () =>
                TaskTableColumnPickerDialog.show(context, isMobile: isMobile),
            canBatchSelect: widget.canBatchShiftDates,
            isSelectionMode: _selectionMode,
            onToggleSelectionMode: () {
              setState(() {
                _selectionMode = !_selectionMode;
                if (!_selectionMode) _selectedTaskIds.clear();
              });
            },
          ),
          // Cabeçalho da tabela: mesma altura que a linha de dias do Gantt (kActivitiesHeaderRowHeight)
          ActivityTableStyle.columnHeaderContainer(
            height: Responsive.kActivitiesHeaderRowHeight,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const AlwaysScrollableScrollPhysics(),
              controller: _headerHorizontalController,
              child: SizedBox(
                width: _calculateTotalTableWidth(isMobile),
                child: _buildHeaderRow(
                  isMobile,
                  selectableTasks: selectableTasks,
                ),
              ),
            ),
          ),
          // Corpo scrollável (vertical e horizontal)
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableHeight = constraints.maxHeight;
                if (availableHeight.isInfinite || availableHeight <= 0) {
                  return const Center(child: CircularProgressIndicator());
                }
                // Usar a mesma largura do cabeçalho (já inclui folga de segurança)
                final minWidth = _calculateTotalTableWidth(isMobile);
                final effectiveWarnings = widget.warningsByTaskId ?? {};

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const AlwaysScrollableScrollPhysics(),
                  controller: _bodyHorizontalController,
                  child: SizedBox(
                    width: minWidth,
                    child: ListView.builder(
                      controller: widget.scrollController,
                      shrinkWrap: false,
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: hierarchicalTasks.length,
                      itemBuilder: (context, index) {
                        final task = hierarchicalTasks[index];
                        final previousTask = index > 0
                            ? hierarchicalTasks[index - 1]
                            : null;

                        final isExecutorRow = task.id.contains('_executor_');
                        final isFrotaRow = task.id.contains('_frota_');
                        final isSubtask = task.parentId != null && !isExecutorRow && !isFrotaRow;
                        final hasSubtasks =
                            (_loadedSubtasks.containsKey(task.id) &&
                                _loadedSubtasks[task.id]!.isNotEmpty) ||
                            widget.tasks.any((t) => t.parentId == task.id);

                        // Verificar se mudou o grupo (apenas se não for PERÍODO e se não for subtarefa/executor)
                        bool mudouGrupo = false;
                        if (widget.sortColumn != null &&
                            widget.sortColumn != 'PERÍODO' &&
                            previousTask != null &&
                            !previousTask.id.contains('_executor_') &&
                            !previousTask.id.contains('_frota_') &&
                            previousTask.parentId == null &&
                            !isSubtask &&
                            !isExecutorRow &&
                            !isFrotaRow &&
                            widget.getSortValue != null) {
                          try {
                            final previousValue = widget.getSortValue!(
                              previousTask,
                            );
                            final currentValue = widget.getSortValue!(task);
                            mudouGrupo =
                                previousValue.trim() != currentValue.trim();
                          } catch (e, stackTrace) {
                            print('❌ Erro ao verificar mudança de grupo: $e');
                            print('Stack trace: $stackTrace');
                            mudouGrupo = false;
                          }
                        }

                        final hasExecutorPeriods =
                            !isSubtask &&
                            !isExecutorRow &&
                            !isFrotaRow &&
                            task.executorPeriods.isNotEmpty;
                        final hasFrotaPeriods =
                            !isSubtask &&
                            !isExecutorRow &&
                            !isFrotaRow &&
                            task.frotaPeriods.isNotEmpty;
                        final statusObj = _statusMap[task.status];
                        final effectiveStatusCode =
                            statusObj?.codigo ?? task.status;
                        final effectiveStatusColor =
                            statusObj?.color ??
                            TaskTableRowSurface.fallbackStatusColor(
                              task.status,
                            );
                        final statusBackgroundColor = _getStatusBackgroundColor(
                          task.status,
                        );
                        final rowKind = isExecutorRow
                            ? TaskTableRowKind.executor
                            : isFrotaRow
                            ? TaskTableRowKind.frota
                            : isSubtask
                            ? TaskTableRowKind.subtask
                            : TaskTableRowKind.main;

                        return TaskTableRowSurface(
                          status: effectiveStatusCode,
                          statusColor: effectiveStatusColor,
                          kind: rowKind,
                          showGroupDivider: mudouGrupo,
                          onTap: () {
                            if (_selectionMode) {
                              _toggleTaskSelection(task);
                            } else {
                              widget.onTaskSelected?.call(task);
                            }
                          },
                          child: _buildDataRow(
                            task,
                            isMobile,
                            index,
                            isSubtask,
                            hasSubtasks,
                            isExecutorRow,
                            isFrotaRow,
                            hasExecutorPeriods,
                            hasFrotaPeriods,
                            statusBackgroundColor,
                            minWidth,
                            effectiveWarnings,
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  double _resolveColumnWidth(TaskTableColumn column, bool isMobile) {
    if (column == TaskTableColumn.tarefa) {
      return TaskTableHierarchyTitle.resolveColumnWidth(
        context,
        isMobile: isMobile,
      );
    }
    return column.width(isMobile);
  }

  double _calculateTotalTableWidth(bool isMobile) {
    final selectionExtra =
        _selectionMode ? kTaskBatchSelectionColumnWidth : 0.0;
    final baseWidth = TaskTableColumnService.instance.calculateTotalWidth(
      isMobile,
    );
    final visibleCols = TaskTableColumnService.instance.visibleColumns;
    if (!visibleCols.contains(TaskTableColumn.tarefa)) {
      return baseWidth + selectionExtra;
    }
    final extraTarefaWidth =
        _resolveColumnWidth(TaskTableColumn.tarefa, isMobile) -
        TaskTableColumn.tarefa.width(isMobile);
    return baseWidth + extraTarefaWidth + selectionExtra;
  }

  void _toggleSelectAllTasks(List<Task> selectableTasks) {
    setState(() {
      final allSelected =
          selectableTasks.isNotEmpty &&
          selectableTasks.every((t) => _selectedTaskIds.contains(t.id));
      if (allSelected) {
        _selectedTaskIds.clear();
      } else {
        _selectedTaskIds
          ..clear()
          ..addAll(selectableTasks.map((t) => t.id));
      }
    });
  }

  void _toggleTaskSelection(Task task) {
    if (task.id.contains('_executor_') || task.id.contains('_frota_')) return;
    setState(() {
      if (_selectedTaskIds.contains(task.id)) {
        _selectedTaskIds.remove(task.id);
      } else {
        _selectedTaskIds.add(task.id);
      }
    });
  }

  Future<void> _abrirModalDeslocamento(List<Task> selectableTasks) async {
    final selecionadas = selectableTasks
        .where((t) => _selectedTaskIds.contains(t.id))
        .toList();
    if (selecionadas.isEmpty) return;

    final service = widget.taskService ?? TaskService();
    final tolerancias = combinarMenoresToleranciasPorTarefa(
      _notasMenorTolerancia,
      _ordensMenorTolerancia,
    );

    final snapshots = await executarFluxoDeslocamentoEmLote(
      context,
      tarefasSelecionadas: selecionadas,
      menorToleranciaPorTarefa: tolerancias,
      onApply:
          widget.batchShiftExecutor ??
          (tarefas, deltaDias, ajustarFimDeSemana, onProgress) =>
              service.deslocarDatasEmLote(
                tarefas,
                deltaDias: deltaDias,
                ajustarFimDeSemana: ajustarFimDeSemana,
                onProgress: onProgress,
              ),
      onAfterApply: widget.onBatchDatesShifted,
    );
    if (!mounted || snapshots == null) return;
    setState(() {
      if (snapshots.isNotEmpty) {
        _lastShiftSnapshots = snapshots;
      }
      _selectionMode = false;
      _selectedTaskIds.clear();
    });
  }

  Future<void> _desfazerUltimoDeslocamento() async {
    if (_lastShiftSnapshots.isEmpty || _isUndoingShift) return;
    setState(() => _isUndoingShift = true);
    final service = widget.taskService ?? TaskService();
    try {
      final ok = await executarDesfazerDeslocamentoLote(
        context,
        snapshots: _lastShiftSnapshots,
        onUndo:
            widget.batchUndoExecutor ??
            (snaps, onProgress) => service.restaurarDatasEmLote(
              snaps,
              onProgress: onProgress,
            ),
        onAfterUndo: widget.onBatchDatesShifted,
      );
      if (mounted && ok) {
        setState(() => _lastShiftSnapshots = const []);
      }
    } finally {
      if (mounted) {
        setState(() => _isUndoingShift = false);
      }
    }
  }

  Widget _buildHeaderRow(
    bool isMobile, {
    List<Task> selectableTasks = const [],
  }) {
    final visibleCols = TaskTableColumnService.instance.visibleColumns;
    final bool? masterCheckState = !_selectionMode || selectableTasks.isEmpty
        ? false
        : () {
            final count = selectableTasks
                .where((t) => _selectedTaskIds.contains(t.id))
                .length;
            if (count == 0) return false;
            if (count >= selectableTasks.length) return true;
            return null;
          }();

    return Row(
      children: [
        if (_selectionMode)
          TaskBatchCheckboxHeaderCell(
            tristateValue: masterCheckState,
            onChanged: (_) => _toggleSelectAllTasks(selectableTasks),
          ),
        if (visibleCols.contains(TaskTableColumn.acoes))
          _buildHeaderCell('AÇÕES', TaskTableColumn.acoes.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.status))
          _buildHeaderCell('STATUS', TaskTableColumn.status.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.local))
          _buildHeaderCell('LOCAL', TaskTableColumn.local.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.tipo))
          _buildHeaderCell('TIPO', TaskTableColumn.tipo.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.tarefa))
          _buildHeaderCell(
            'TAREFA',
            _resolveColumnWidth(TaskTableColumn.tarefa, isMobile),
            isMobile,
          ),
        if (visibleCols.contains(TaskTableColumn.executor))
          _buildHeaderCell('EXECUTOR', TaskTableColumn.executor.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.coordenador))
          _buildHeaderCell('COORDENADOR', TaskTableColumn.coordenador.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.frota))
          _buildHeaderCell('FROTA', TaskTableColumn.frota.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.chat))
          _buildHeaderCell('CHAT', TaskTableColumn.chat.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.anexos))
          _buildHeaderCell('ANEXOS', TaskTableColumn.anexos.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.nota))
          _buildHeaderCell('NOTA', TaskTableColumn.nota.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.ordem))
          _buildHeaderCell('ORDEM', TaskTableColumn.ordem.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.at))
          _buildHeaderCell('AT', TaskTableColumn.at.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.si))
          _buildHeaderCell('SI', TaskTableColumn.si.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.alertas))
          _buildHeaderCell('ALERTAS', TaskTableColumn.alertas.width(isMobile), isMobile),
        if (visibleCols.contains(TaskTableColumn.apoios))
          _buildHeaderCell('APOIOS', TaskTableColumn.apoios.width(isMobile), isMobile),
      ],
    );
  }

  String _formatDateRange(DateTime start, DateTime end) {
    final sDay = start.day.toString().padLeft(2, '0');
    final sMonth = start.month.toString().padLeft(2, '0');
    final eDay = end.day.toString().padLeft(2, '0');
    final eMonth = end.month.toString().padLeft(2, '0');
    final days = end.difference(start).inDays + 1;
    return '$sDay/$sMonth a $eDay/$eMonth (${days}d)';
  }

  Widget _buildTaskTitleCell(
    Task task,
    double width,
    bool isMobile, {
    required bool isSubtask,
    required bool isExecutorRow,
    required bool isFrotaRow,
    required Color statusBg,
  }) {
    final TaskTableRowKind kind = isExecutorRow
        ? TaskTableRowKind.executor
        : isFrotaRow
        ? TaskTableRowKind.frota
        : isSubtask
        ? TaskTableRowKind.subtask
        : TaskTableRowKind.main;

    final String title = switch (kind) {
      TaskTableRowKind.executor =>
        task.executor.isNotEmpty ? task.executor : task.tarefa,
      TaskTableRowKind.frota =>
        task.frota.isNotEmpty ? task.frota : task.tarefa,
      TaskTableRowKind.subtask || TaskTableRowKind.main => task.tarefa,
    };

    final String? periodText =
        (kind == TaskTableRowKind.executor || kind == TaskTableRowKind.frota)
            ? _formatDateRange(task.dataInicio, task.dataFim)
            : null;

    return TaskTableHierarchyTitle(
      title: title,
      status: task.status,
      kind: kind,
      isMobile: isMobile,
      width: width,
      periodText: periodText,
    );
  }

  Widget _buildDataRow(
    Task task,
    bool isMobile,
    int index,
    bool isSubtask,
    bool hasSubtasks,
    bool isExecutorRow,
    bool isFrotaRow,
    bool hasExecutorPeriods,
    bool hasFrotaPeriods,
    Color statusBackgroundColor,
    double rowMinWidth,
    Map<String, List<TaskWarning>> effectiveWarnings,
  ) {
    final baseTaskId = task.id.split('_executor_').first.split('_frota_').first;
    final taskWarnings = effectiveWarnings[baseTaskId] ?? const <TaskWarning>[];

    // Usar as mesmas larguras do cabeçalho (fonte única: TaskTableColumn)
    final acoesWidth = TaskTableColumn.acoes.width(isMobile);
    final statusWidth = TaskTableColumn.status.width(isMobile);
    final localWidth = TaskTableColumn.local.width(isMobile);
    final tipoWidth = TaskTableColumn.tipo.width(isMobile);
    final tarefaWidth = _resolveColumnWidth(TaskTableColumn.tarefa, isMobile);
    final executorWidth = TaskTableColumn.executor.width(isMobile);
    final coordenadorWidth = TaskTableColumn.coordenador.width(isMobile);
    final frotaWidth = TaskTableColumn.frota.width(isMobile);
    final chatWidth = TaskTableColumn.chat.width(isMobile);
    final anexosWidth = TaskTableColumn.anexos.width(isMobile);
    final notasSAPWidth = TaskTableColumn.nota.width(isMobile);
    final ordensWidth = TaskTableColumn.ordem.width(isMobile);
    final atsWidth = TaskTableColumn.at.width(isMobile);
    final sisWidth = TaskTableColumn.si.width(isMobile);
    final alertasWidth = TaskTableColumn.alertas.width(isMobile);
    final apoiosWidth = TaskTableColumn.apoios.width(isMobile);

    final visibleCols = TaskTableColumnService.instance.visibleColumns;

    return SizedBox(
      width: _calculateTotalTableWidth(isMobile),
      height: 50,
      child: ClipRect(
        child: Row(
          children: [
            if (_selectionMode)
              TaskBatchCheckboxRowCell(
                taskId: task.id,
                visible: !isExecutorRow && !isFrotaRow,
                selected: _selectedTaskIds.contains(task.id),
                onChanged: (_) => _toggleTaskSelection(task),
              ),
            // Coluna de AÇÕES (primeira coluna)
            if (visibleCols.contains(TaskTableColumn.acoes))
              _buildActionsCell(task, acoesWidth, isMobile),
            // Coluna de STATUS com ícone de expansão
            if (visibleCols.contains(TaskTableColumn.status))
              _buildStatusCell(
                task.status,
                statusWidth,
                isMobile,
                task,
                hasSubtasks,
                isSubtask,
                isExecutorRow,
                isFrotaRow,
                hasExecutorPeriods,
                hasFrotaPeriods,
              ),
            if (visibleCols.contains(TaskTableColumn.local))
              _buildCell(
                task.locais.isNotEmpty ? task.locais.join(', ') : '',
                localWidth,
                isMobile,
                hasColoredBackground: statusBackgroundColor != Colors.white,
                isSubtask: isExecutorRow || isFrotaRow,
                fontWeight: (task.status == 'PROG' || task.status == 'ANDA')
                    ? FontWeight.w600
                    : null,
              ),
            if (visibleCols.contains(TaskTableColumn.tipo))
              _buildCell(
                task.tipo,
                tipoWidth,
                isMobile,
                hasColoredBackground: statusBackgroundColor != Colors.white,
                isSubtask: isExecutorRow || isFrotaRow,
                secondary: true,
              ),
            // Coluna TAREFA com largura fixa e apresentação limpa
            if (visibleCols.contains(TaskTableColumn.tarefa))
              _buildTaskTitleCell(
                task,
                tarefaWidth,
                isMobile,
                isSubtask: isSubtask,
                isExecutorRow: isExecutorRow,
                isFrotaRow: isFrotaRow,
                statusBg: statusBackgroundColor,
              ),
            // Coluna EXECUTOR com largura fixa
            if (visibleCols.contains(TaskTableColumn.executor))
              isFrotaRow
                  ? _buildCell('—', executorWidth, isMobile)
                  : SizedBox(
                      width: executorWidth,
                      child: Tooltip(
                        message:
                            task.equipeExecutores != null &&
                                    task.equipeExecutores!.isNotEmpty
                                ? 'Equipe: ${task.equipes.isNotEmpty ? task.equipes.join(', ') : ''}\n\nExecutores:\n${task.equipeExecutores!.map((e) => '• ${e.executorNome} (${_getPapelLabel(e.papel)})').join('\n')}'
                                : task.executores.isNotEmpty
                                ? task.executores.join(', ')
                                : task.executor,
                        child: _buildCell(
                          task.equipeExecutores != null &&
                                  task.equipeExecutores!.isNotEmpty
                              ? '${task.equipes.isNotEmpty ? task.equipes.join(', ') : ''} (${task.equipeExecutores!.length})'
                              : task.executores.isNotEmpty
                              ? task.executores.join(', ')
                              : task.executor,
                          0,
                          isMobile,
                          hasColoredBackground: statusBackgroundColor != Colors.white,
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.fade,
                          fontWeight: isExecutorRow ? FontWeight.bold : null,
                        ),
                      ),
                    ),
            // Coluna COORDENADOR com largura fixa
            if (visibleCols.contains(TaskTableColumn.coordenador))
              SizedBox(
                width: coordenadorWidth,
                child: _buildCell(
                  task.coordenador,
                  0,
                  isMobile,
                  hasColoredBackground: statusBackgroundColor != Colors.white,
                  isSubtask: isExecutorRow || isFrotaRow,
                  secondary: true,
                ),
              ),
            // Coluna de FROTA (clicável)
            if (visibleCols.contains(TaskTableColumn.frota))
              isExecutorRow
                  ? _buildCell('—', frotaWidth, isMobile)
                  : _buildFrotaCell(task, frotaWidth, isMobile, statusBackgroundColor),
            // Coluna de CHAT (clicável)
            if (visibleCols.contains(TaskTableColumn.chat))
              _buildChatCell(task, chatWidth, isMobile, statusBackgroundColor),
            // Coluna de ANEXOS
            if (visibleCols.contains(TaskTableColumn.anexos))
              _buildCell(
                _anexosCount[task.id] != null && _anexosCount[task.id]! > 0
                    ? '${_anexosCount[task.id]}'
                    : '',
                anexosWidth,
                isMobile,
                icon: Icons.attach_file,
                iconColor: TaskTableResourceCounterCell.resolveIconColor(
                  context,
                  _anexosCount[task.id] != null && _anexosCount[task.id]! > 0
                      ? TaskTableResourceTone.positive
                      : TaskTableResourceTone.inactive,
                ),
                hasColoredBackground: statusBackgroundColor != Colors.white,
              ),
            // Coluna de NOTAS SAP (clicável)
            if (visibleCols.contains(TaskTableColumn.nota))
              _buildNotaSAPCell(
                task,
                notasSAPWidth,
                isMobile,
                statusBackgroundColor,
              ),
            // Coluna de ORDENS (clicável)
            if (visibleCols.contains(TaskTableColumn.ordem))
              _buildOrdemCell(task, ordensWidth, isMobile, statusBackgroundColor),
            // Coluna de ATs (clicável)
            if (visibleCols.contains(TaskTableColumn.at))
              _buildATCell(task, atsWidth, isMobile, statusBackgroundColor),
            // Coluna de SIs (clicável)
            if (visibleCols.contains(TaskTableColumn.si))
              _buildSICell(task, sisWidth, isMobile, statusBackgroundColor),
            // Coluna de ALERTAS (badge + drawer/bottom sheet)
            if (visibleCols.contains(TaskTableColumn.alertas))
              _buildAlertasCell(
                task,
                alertasWidth,
                isMobile,
                statusBackgroundColor,
                taskWarnings,
              ),
            // Coluna de APOIOS (indicador discreto em lote)
            if (visibleCols.contains(TaskTableColumn.apoios))
              SizedBox(
                width: apoiosWidth,
                height: 50,
                child: Center(
                  child: isExecutorRow
                      ? Text(
                          '—',
                          style: TextStyle(color: context.tfColors.textSecondary),
                        )
                      : AnimatedBuilder(
                          animation: widget.apoioController ?? ChangeNotifier(),
                          builder: (ctx, _) {
                            final ctrl = widget.apoioController;
                            if (ctrl == null) {
                              return Text(
                                '—',
                                style: TextStyle(
                                  color: ctx.tfColors.textSecondary,
                                ),
                              );
                            }
                            return TaskApoioTableBadge(
                              task: task,
                              resumo: ctrl.resumoParaTask(task.id),
                              controller: ctrl,
                              usuarioAtualId: widget.currentUserId ?? '',
                              usuarioAtualNome: widget.currentUserName,
                            );
                          },
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertasCell(
    Task task,
    double width,
    bool isMobile,
    Color rowBackgroundColor,
    List<TaskWarning> taskWarnings,
  ) {
    return SizedBox(
      width: width,
      height: 50,
      child: WarningsBadge(
        warnings: taskWarnings,
        isMobile: isMobile,
        rowBackgroundColor: rowBackgroundColor,
        useThemeColors: true,
        onTap: () {
          if (taskWarnings.isEmpty) return;
          showWarningsPanel(
            context: context,
            taskTarefaLabel: task.tarefa,
            warnings: taskWarnings,
            task: task,
            allTasks: widget.tasks,
            debugTaskId: task.id,
            debugTaskStatus: task.status,
            debugTaskStatusId: task.statusId,
            onUpdateStatus: () {
              if (!context.mounted) return;
              Navigator.of(context).pop();
              widget.onEdit?.call(task);
            },
            onAdjustDates: () {
              if (!context.mounted) return;
              Navigator.of(context).pop();
              widget.onEdit?.call(task);
            },
          );
        },
      ),
    );
  }

  String _buildTooltipText(Task task) {
    final List<String> parts = [];

    if (task.regional.isNotEmpty) {
      parts.add('Regional: ${task.regional}');
    }
    if (task.divisao.isNotEmpty) {
      parts.add('Divisão: ${task.divisao}');
    }
    if (task.ordem != null && task.ordem!.isNotEmpty) {
      parts.add('Ordem: ${task.ordem!}');
    }
    // Adicionar informações da equipe se houver
    if (task.equipeExecutores != null && task.equipeExecutores!.isNotEmpty) {
      parts.add(
        '\nEquipe: ${task.equipes.isNotEmpty ? task.equipes.join(', ') : ''}',
      );
      parts.add('Executores:');
      for (var executor in task.equipeExecutores!) {
        parts.add(
          '  • ${executor.executorNome} (${_getPapelLabel(executor.papel)})',
        );
      }
    } else if (task.executores.isNotEmpty) {
      parts.add('Executores: ${task.executores.join(', ')}');
    } else if (task.executor.isNotEmpty) {
      parts.add('Executor: ${task.executor}');
    }
    if (task.frota.isNotEmpty) {
      parts.add('Frota: ${task.frota}');
    }
    if (task.si.isNotEmpty) {
      parts.add('SI: ${task.si}');
    }

    return parts.isEmpty ? 'Sem informações adicionais' : parts.join('\n');
  }

  String _getPapelLabel(String papel) {
    switch (papel) {
      case 'FISCAL':
        return 'Fiscal';
      case 'TST':
        return 'TST';
      case 'ENCARREGADO':
        return 'Encarregado';
      case 'EXECUTOR':
        return 'Executor';
      default:
        return papel;
    }
  }

  Widget _buildActionsCell(Task task, double width, bool isMobile) {
    final colors = context.tfColors;
    return SizedBox(
      width: width,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 3 : 6,
          vertical: isMobile ? 4 : 8,
        ),
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(color: colors.borderSubtle, width: 0.5),
          ),
        ),
        child: PopupMenuButton<String>(
          icon: Icon(Icons.more_vert, size: 18, color: colors.textSecondary),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onSelected: (value) {
            switch (value) {
              case 'view':
                widget.onTaskSelected?.call(task);
                break;
              case 'edit':
                widget.onEdit?.call(task);
                break;
              case 'delete':
                widget.onDelete?.call(task);
                break;
              case 'duplicate':
                widget.onDuplicate?.call(task);
                break;
              case 'subtask':
                widget.onCreateSubtask?.call(task);
                break;
            }
          },
          itemBuilder: (context) {
            final menuColors = context.tfColors;
            return [
              PopupMenuItem(
                value: 'view',
                child: Row(
                  children: [
                    Icon(Icons.visibility, size: 18, color: menuColors.info),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Visualizar',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit, size: 18, color: menuColors.info),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Editar',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'duplicate',
                child: Row(
                  children: [
                    Icon(Icons.copy, size: 18, color: menuColors.warning),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Duplicar',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (task.isMainTask)
                PopupMenuItem(
                  value: 'subtask',
                  child: Row(
                    children: [
                      Icon(Icons.add_task, size: 18, color: menuColors.success),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'Inserir Subtarefa',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 18, color: menuColors.danger),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Excluir',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text, double width, bool isMobile) {
    final bool scaleDownMobileHeader =
        isMobile && TaskTableFrotaDialog.isClaroTheme(context);
    final Widget headerLabel = ActivityTableStyle.headerLabel(text, isMobile);
    final cellWidget = Container(
      padding: ActivityTableStyle.headerCellPadding(isMobile),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: Colors.white.withOpacity(0.2), width: 1),
        ),
      ),
      child: scaleDownMobileHeader
          ? Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: headerLabel,
              ),
            )
          : headerLabel,
    );

    if (width > 0) {
      return SizedBox(width: width, child: cellWidget);
    }
    return cellWidget;
  }

  Widget _buildStatusCell(
    String status,
    double width,
    bool isMobile,
    Task task,
    bool hasSubtasks,
    bool isSubtask,
    bool isExecutorRow,
    bool isFrotaRow,
    bool hasExecutorPeriods,
    bool hasFrotaPeriods,
  ) {
    final colors = context.tfColors;
    final badgeColor = _getStatusBadgeColor(status);
    final subtasksCount = _loadedSubtasks[task.id]?.length ?? 0;
    final hasSubs = subtasksCount > 0 || hasSubtasks;
    final hasChildren = hasSubs || hasExecutorPeriods || hasFrotaPeriods;
    final isExpanded = _expandedTasks.contains(task.id);
    final isChildRow = isSubtask || isExecutorRow || isFrotaRow;
    final expandColor = TaskTableResourceCounterCell.resolveIconColor(
      context,
      TaskTableResourceTone.info,
    );

    final cellWidget = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 2 : 4,
        vertical: isMobile ? 4 : 8,
      ),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: colors.borderSubtle, width: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Ícone de expandir/colapsar
          if (hasChildren)
            IconButton(
              icon: Icon(
                isExpanded ? Icons.expand_less : Icons.expand_more,
                size: isMobile ? 16 : 18,
                color: expandColor,
              ),
              tooltip: isExpanded ? 'Recolher subtarefas' : 'Expandir subtarefas',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              style: const ButtonStyle(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _toggleExpand(task.id),
            )
          else if (isChildRow)
            Padding(
              padding: EdgeInsets.only(left: isMobile ? 10 : 14),
              child: Icon(
                Icons.subdirectory_arrow_right,
                size: isMobile ? 14 : 16,
                color: colors.textSecondary,
              ),
            )
          else
            const SizedBox(width: 8),
          const SizedBox(width: 4),
          // Bolinha de status
          Tooltip(
            message: _getStatusLabel(status),
            child: Container(
              width: isMobile ? 11 : 13,
              height: isMobile ? 11 : 13,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );

    if (width > 0) {
      return SizedBox(width: width, child: cellWidget);
    }
    return cellWidget;
  }

  double _getStatusLegendHeight() {
    // Altura fixa de 50px para alinhar com o cabeçalho de dias do Gantt (50px)
    // Total: Legenda (50px) + Cabeçalho (25px) = 75px = Gantt Mês (25px) + Gantt Dias (50px)
    return 50.0;
  }

  Widget _buildStatusLegend(bool isMobile) {
    if (_statusMap.isEmpty) {
      return SizedBox(height: _getStatusLegendHeight());
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      height:
          50, // Altura fixa de 50px para alinhar com o cabeçalho de dias do Gantt
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 8 : 12,
        vertical: isMobile ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(bottom: BorderSide(color: colors.borderSubtle, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: isMobile ? 8 : 12,
              runSpacing: isMobile ? 4 : 6,
              children: _statusMap.values.map((status) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: isMobile ? 10 : 12,
                      height: isMobile ? 10 : 12,
                      decoration: BoxDecoration(
                        color: status.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.surface, width: 1.5),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      status.status,
                      style: typography.caption.copyWith(
                        fontSize: isMobile ? 10 : 11,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          // Botão para expandir/colapsar todas as subtarefas (na legenda)
          IconButton(
            icon: Icon(
              _allSubtasksExpanded ? Icons.unfold_less : Icons.unfold_more,
              size: isMobile ? 18 : 20,
              color: colors.textSecondary,
            ),
            tooltip: _allSubtasksExpanded
                ? 'Colapsar todas as subtarefas'
                : 'Expandir todas as subtarefas',
            onPressed: widget.onToggleAllSubtasks ?? _toggleAllSubtasks,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(bool isMobile) {
    final colors = context.tfColors;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 8 : 12,
        vertical: isMobile ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(bottom: BorderSide(color: colors.borderSubtle, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
            icon: Icon(
              _allSubtasksExpanded ? Icons.unfold_less : Icons.unfold_more,
              size: isMobile ? 18 : 20,
              color: colors.textSecondary,
            ),
            tooltip: _allSubtasksExpanded
                ? 'Colapsar todas as subtarefas'
                : 'Expandir todas as subtarefas',
            onPressed: widget.onToggleAllSubtasks ?? _toggleAllSubtasks,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  String _getStatusLabel(String status) {
    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      return '${statusObj.codigo} - ${statusObj.status}';
    }

    // Fallback para labels padrão
    switch (status) {
      case 'ANDA':
        return 'ANDA - Em Andamento';
      case 'CONC':
        return 'CONC - Concluído';
      case 'PROG':
        return 'PROG - Em Progresso';
      case 'CANC':
        return 'CANC - Cancelado';
      case 'RPAR':
        return 'RPAR - Reparado';
      default:
        return status;
    }
  }

  Widget _buildFrotaCell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    // Fallback robusto: considerar também dados da própria task
    final frotasCountService = _frotasCount[task.id] ?? 0;
    final frotaIdsFallback = task.frotaIds.isNotEmpty
        ? task.frotaIds.length
        : 0;
    final frotaTextFallback = (task.frota.isNotEmpty && task.frota != '-N/A-')
        ? 1
        : 0;
    final computedCount = frotasCountService > 0
        ? frotasCountService
        : (frotaIdsFallback > 0 ? frotaIdsFallback : frotaTextFallback);
    final hasFrota = computedCount > 0;

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      icon: Icons.local_shipping,
      tone: hasFrota
          ? TaskTableResourceTone.positive
          : TaskTableResourceTone.inactive,
      count: computedCount,
      showCount: hasFrota,
      // Permitir clicar quando há indício de frota (service ou fallback)
      onTap: hasFrota ? () => _mostrarFrotas(task) : null,
    );
  }

  Widget _buildChatCell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    final mensagensCount = _mensagensCount[task.id] ?? 0;
    final hasMessages = mensagensCount > 0;

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      icon: Icons.chat,
      tone: hasMessages
          ? TaskTableResourceTone.positive
          : TaskTableResourceTone.inactive,
      count: mensagensCount,
      showCount: hasMessages,
      onTap: () => _abrirChatTarefa(task),
    );
  }

  Widget _buildNotaSAPCell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    final notasCount = _notasSAPCount[task.id] ?? 0;
    final hasNotas = notasCount > 0;
    final isConc = task.status.toUpperCase().trim() == 'CONC';
    final notasNaoEnc = _notasNaoEncerradas[task.id] ?? 0;
    final notaTone = !isConc
        ? (hasNotas
              ? TaskTableResourceTone.neutralActive
              : TaskTableResourceTone.inactive)
        : (!hasNotas
              ? TaskTableResourceTone.inactive
              : notasNaoEnc > 0
              ? TaskTableResourceTone.danger
              : TaskTableResourceTone.positive);
    final notaColor = TaskTableResourceCounterCell.resolveIconColor(
      context,
      notaTone,
    );

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      tone: notaTone,
      count: notasCount,
      showCount: hasNotas,
      onTap: () => _mostrarNotasSAP(task),
      customIcon: SapToleranciaIcon(
        task: task,
        icon: Icons.description,
        size: isMobile ? 12 : 14,
        color: notaColor,
        menorTolerancia: _notasMenorTolerancia[task.id],
        hasVinculos: hasNotas,
        isMobile: isMobile,
      ),
    );
  }

  Widget _buildOrdemCell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    final ordensCount = _ordensCount[task.id] ?? 0;
    final hasOrdens = ordensCount > 0;
    final isConc = task.status.toUpperCase().trim() == 'CONC';
    final ordensNaoEnc = _ordensNaoEncerradas[task.id] ?? 0;
    final ordemTone = !isConc
        ? (hasOrdens
              ? TaskTableResourceTone.neutralActive
              : TaskTableResourceTone.inactive)
        : (!hasOrdens
              ? TaskTableResourceTone.inactive
              : ordensNaoEnc > 0
              ? TaskTableResourceTone.danger
              : TaskTableResourceTone.positive);
    final ordemColor = TaskTableResourceCounterCell.resolveIconColor(
      context,
      ordemTone,
    );

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      tone: ordemTone,
      count: ordensCount,
      showCount: hasOrdens,
      onTap: hasOrdens ? () => _mostrarOrdens(task) : null,
      customIcon: SapToleranciaIcon(
        task: task,
        icon: Icons.list_alt,
        size: isMobile ? 12 : 14,
        color: ordemColor,
        menorTolerancia: _ordensMenorTolerancia[task.id],
        hasVinculos: hasOrdens,
        isMobile: isMobile,
      ),
    );
  }

  Widget _buildATCell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    final atsCount = _atsCount[task.id] ?? 0;
    final hasATs = atsCount > 0;
    final isConc = task.status.toUpperCase().trim() == 'CONC';
    final atsNaoEnc = _atsNaoEncerradas[task.id] ?? 0;
    final atTone = !isConc
        ? (hasATs
              ? TaskTableResourceTone.neutralActive
              : TaskTableResourceTone.inactive)
        : (!hasATs
              ? TaskTableResourceTone.inactive
              : atsNaoEnc > 0
              ? TaskTableResourceTone.danger
              : TaskTableResourceTone.positive);

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      icon: Icons.assignment,
      tone: atTone,
      count: atsCount,
      showCount: hasATs,
      onTap: hasATs ? () => _mostrarATs(task) : null,
    );
  }

  Widget _buildSICell(
    Task task,
    double width,
    bool isMobile,
    Color statusBackgroundColor,
  ) {
    final sisCount = _sisCount[task.id] ?? 0;
    final hasSIs = sisCount > 0;
    final hasSiField = task.si.isNotEmpty && task.si != '-N/A-';
    final needsSi = task.precisaSi;
    final hasAnySi = hasSIs || hasSiField;
    final siTone = needsSi && !hasAnySi
        ? TaskTableResourceTone.danger
        : hasAnySi
        ? TaskTableResourceTone.info
        : TaskTableResourceTone.inactive;

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      icon: Icons.description,
      tone: siTone,
      count: sisCount,
      showCount: hasSIs,
      onTap: hasAnySi ? () => _mostrarSIs(task) : null,
    );
  }

  Future<void> _mostrarFrotas(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;
    try {
      final frotaNome = _frotasNomes[task.id] ?? task.frota;
      if (!mounted) return;

      if (frotaNome.isEmpty || frotaNome == '-N/A-') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma frota vinculada')),
        );
        return;
      }

      _mostrarDialogFrotas(frotaNome, task);
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar frota: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar a frota vinculada. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      _openingDetailModal = false;
    }
  }

  Future<void> _mostrarNotasSAP(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;

    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'nota SAP vinculada',
        plural: 'notas SAP vinculadas',
        quantidade: _notasSAPCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );

    try {
      final loader =
          widget.notasByTaskLoader ?? _notaSAPService.getNotasPorTarefa;
      final notas = await loader(task.id);
      fecharCarregamento();
      if (!mounted) return;

      setState(() {
        _notasSAPCount[task.id] = notas.length;
      });

      if (notas.isEmpty) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Aviso'),
            content: const Text('Nenhuma nota SAP vinculada (ou você não tem permissão para vê-las).'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      _mostrarDialogNotasSAP(notas, task);
    } catch (e) {
      fecharCarregamento();
      debugPrint('⚠️ Erro ao carregar notas SAP: $e');
      if (mounted) {
        showDialog(
          context: context,
          builder: (dlgContext) => AlertDialog(
            title: const Text('Erro ao carregar notas'),
            content: const Text(
              'Não foi possível carregar as notas SAP vinculadas. Tente novamente.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dlgContext).pop();
                  _mostrarNotasSAP(task);
                },
                child: const Text('Tentar novamente'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dlgContext).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _openingDetailModal = false;
    }
  }

  Future<void> _mostrarOrdens(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'ordem vinculada',
        plural: 'ordens vinculadas',
        quantidade: _ordensCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final loader =
          widget.ordensByTaskLoader ??
          (String id) => _ordemService.getOrdensPorTarefa(
            id,
            propagarErro: true,
          );
      final ordens = await loader(task.id);
      fecharCarregamento();
      if (!mounted) return;

      setState(() {
        _ordensCount[task.id] = ordens.length;
      });

      if (ordens.isEmpty) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Aviso'),
            content: const Text('Nenhuma ordem vinculada (ou sem permissão).'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      _mostrarDialogOrdens(ordens, task);
    } catch (e) {
      fecharCarregamento();
      debugPrint('⚠️ Erro ao carregar ordens vinculadas: $e');
      if (mounted) {
        showDialog(
          context: context,
          builder: (dlgContext) => AlertDialog(
            title: const Text('Erro ao carregar ordens'),
            content: const Text(
              'Não foi possível carregar as ordens vinculadas. Tente novamente.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dlgContext).pop();
                  _mostrarOrdens(task);
                },
                child: const Text('Tentar novamente'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dlgContext).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _openingDetailModal = false;
    }
  }

  Future<void> _mostrarATs(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'AT vinculada',
        plural: 'ATs vinculadas',
        quantidade: _atsCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final loader =
          widget.atsByTaskLoader ??
          (String id) => _atService.getATsPorTarefa(id, propagarErro: true);
      final ats = await loader(task.id);
      fecharCarregamento();
      if (!mounted) return;

      setState(() {
        _atsCount[task.id] = ats.length;
      });

      if (ats.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Nenhuma AT vinculada')));
        return;
      }

      _mostrarDialogATs(ats, task);
    } catch (e) {
      fecharCarregamento();
      debugPrint('⚠️ Erro ao carregar ATs vinculadas: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Não foi possível carregar as ATs vinculadas. Tente novamente.',
            ),
            action: SnackBarAction(
              label: 'Tentar novamente',
              onPressed: () => _mostrarATs(task),
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _openingDetailModal = false;
    }
  }

  Future<void> _mostrarSIs(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;
    final fecharCarregamento = mostrarCarregamentoVinculosSap(
      context,
      titulo: formatarTituloCarregamentoVinculos(
        singular: 'SI vinculada',
        plural: 'SIs vinculadas',
        quantidade: _sisCount[task.id] ?? 0,
      ),
      subtitulo: task.tarefa,
    );
    try {
      final loader =
          widget.sisByTaskLoader ??
          (String id) => _siService.getSIsPorTarefa(id, propagarErro: true);
      final sis = await loader(task.id);
      fecharCarregamento();
      if (!mounted) return;

      setState(() {
        _sisCount[task.id] = sis.length;
      });

      if (sis.isEmpty) {
        // Se existir texto de SI na task, mostrar painel simples com o valor
        if (task.si.isNotEmpty && task.si != '-N/A-') {
          _mostrarDialogSiTexto(task.si, task);
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Nenhuma SI vinculada')));
        }
        return;
      }

      _mostrarDialogSIs(sis, task);
    } catch (e) {
      fecharCarregamento();
      debugPrint('⚠️ Erro ao carregar SIs vinculadas: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Não foi possível carregar as SIs vinculadas. Tente novamente.',
            ),
            action: SnackBarAction(
              label: 'Tentar novamente',
              onPressed: () => _mostrarSIs(task),
            ),
          ),
        );
      }
    } finally {
      fecharCarregamento();
      _openingDetailModal = false;
    }
  }

  void _mostrarDialogSiTexto(String si, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        final size = MediaQuery.of(context).size;
        final isMobile = Responsive.isMobile(context);
        final width = isMobile
            ? size.width * 0.92
            : (size.width * 0.6).clamp(360.0, 560.0);
        return Dialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: SizedBox(
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: size.height * 0.72,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: SapTableStyle.headerNavy(context),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description, color: Colors.white),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'SI da Tarefa',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fechar',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SI: ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              si,
                              style: TextStyle(color: colors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _mostrarDialogFrotas(String frotaNome, Task task) {
    TaskTableFrotaDialog.mostrar(
      context,
      frotaNome: frotaNome,
      task: task,
    );
  }

  void _mostrarDialogNotasSAP(List<NotaSAP> notas, Task task) {
    NotasSapVinculadasDialog.mostrar(context, notas: notas, task: task);
  }

  Future<void> _copiarParaAreaTransferencia(
    String texto,
    String mensagemSucesso,
  ) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: mensagemSucesso,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildNotaSAPCard(NotaSAP nota, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.blue.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar com cor baseada no status de usuário
            CircleAvatar(
              backgroundColor: _getStatusUsuarioColor(nota.statusUsuario),
              radius: 20,
              child: Text(
                nota.tipo ?? '?',
                style: TextStyle(
                  color: _getStatusUsuarioTextColor(nota.statusUsuario),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Informações principais
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Número da nota, descrição e ações
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nota: ${nota.nota}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF1E3A5F),
                              ),
                            ),
                            if (nota.descricao != null &&
                                nota.descricao!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  nota.descricao!,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[700],
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.visibility,
                          size: 18,
                          color: Colors.purple,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _mostrarDetalhesNotaCompleta(nota),
                        tooltip: 'Visualizar detalhes',
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.copy,
                          size: 18,
                          color: Colors.blue,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _copiarParaAreaTransferencia(
                          nota.nota,
                          'Nota copiada!',
                        ),
                        tooltip: 'Copiar nota',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Status do sistema, Status do usuário, Sala e Prazo na mesma linha (desktop) ou separados (mobile)
                  if (Responsive.isDesktop(context))
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Status do sistema
                        if (nota.statusSistema != null &&
                            nota.statusSistema!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _getStatusSistemaColor(nota.statusSistema).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _getStatusSistemaColor(nota.statusSistema).withOpacity(0.4),
                              ),
                            ),
                            child: Text(
                              nota.statusSistema!,
                              style: TextStyle(
                                color: _getStatusSistemaColor(nota.statusSistema),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        // Status do usuário
                        if (nota.statusUsuario != null &&
                            nota.statusUsuario!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _getStatusUsuarioColor(nota.statusUsuario),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              nota.statusUsuario!,
                              style: TextStyle(
                                color: _getStatusUsuarioTextColor(
                                  nota.statusUsuario,
                                ),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        // Sala
                        if (nota.sala != null && nota.sala!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.room,
                                  size: 14,
                                  color: Colors.grey[700],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Sala: ${nota.sala}',
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Prazo
                        if (nota.dataVencimento != null &&
                            nota.diasRestantes != null)
                          _buildPrazoBadgeNota(nota),
                      ],
                    )
                  else
                    // Mobile: Status, Sala e Prazo
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            // Status do sistema
                            if (nota.statusSistema != null &&
                                nota.statusSistema!.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusSistemaColor(nota.statusSistema).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _getStatusSistemaColor(nota.statusSistema).withOpacity(0.4),
                                  ),
                                ),
                                child: Text(
                                  nota.statusSistema!,
                                  style: TextStyle(
                                    color: _getStatusSistemaColor(nota.statusSistema),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            // Status do usuário
                            if (nota.statusUsuario != null &&
                                nota.statusUsuario!.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusUsuarioColor(nota.statusUsuario),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  nota.statusUsuario!,
                                  style: TextStyle(
                                    color: _getStatusUsuarioTextColor(
                                      nota.statusUsuario,
                                    ),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        // Sala
                        if (nota.sala != null && nota.sala!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.room,
                                  size: 14,
                                  color: Colors.grey[700],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Sala: ${nota.sala}',
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Prazo
                        if (nota.dataVencimento != null &&
                            nota.diasRestantes != null) ...[
                          const SizedBox(height: 6),
                          _buildPrazoBadgeNota(nota),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Construir badge de prazo (mesmo padrão da tabela)
  Widget _buildPrazoBadgeNota(NotaSAP nota) {
    if (nota.dataVencimento == null || nota.diasRestantes == null) {
      return const SizedBox.shrink();
    }

    final diasRestantes = nota.diasRestantes!;
    final dataVencimento = nota.dataVencimento!;

    // Determinar cor baseado nos dias restantes
    Color badgeColor;
    Color textColor;

    if (diasRestantes <= 0) {
      // Preto: já passou da data ou vence hoje
      badgeColor = Colors.black;
      textColor = Colors.white;
    } else if (diasRestantes <= 30) {
      // Vermelho: vence em até 30 dias
      badgeColor = Colors.red;
      textColor = Colors.white;
    } else if (diasRestantes <= 90) {
      // Amarelo: vence em até 90 dias
      badgeColor = Colors.yellow[700] ?? Colors.amber;
      textColor = Colors.black;
    } else {
      // Azul: mais de 90 dias
      badgeColor = Colors.blue;
      textColor = Colors.white;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.calendar_today, size: 14, color: textColor),
          const SizedBox(width: 4),
          Text(
            _formatDateNota(dataVencimento),
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              diasRestantes < 0
                  ? '$diasRestantes dias' // Mostrar valor negativo quando vencido
                  : diasRestantes == 0
                  ? 'Vence hoje'
                  : diasRestantes == 1
                  ? '1 dia'
                  : '$diasRestantes dias',
              style: const TextStyle(
                color: Colors.black,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Funções auxiliares para cores baseadas no status de usuário
  Color _getStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.grey;

    final status = statusUsuario.toUpperCase();

    // CONC - Verde
    if (status.contains('CONC')) return Colors.green;

    // CADU ou CAIM - Cinza
    if (status.contains('CADU') || status.contains('CAIM')) return Colors.grey;

    // REGI - Laranja
    if (status.contains('REGI')) return Colors.orange;

    // EMAM - Amarelo
    if (status.contains('EMAM')) return Colors.yellow[700] ?? Colors.amber;

    // ANLS - Azul
    if (status.contains('ANLS')) return Colors.blue;

    // Padrão - Cinza
    return Colors.grey;
  }

  Color _getStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;

    final status = statusUsuario.toUpperCase();

    // Para EMAM (amarelo), usar texto preto para melhor contraste
    if (status.contains('EMAM')) return Colors.black;

    // Para os outros, usar texto branco
    return Colors.white;
  }

  Color _getStatusSistemaColor(String? statusSistema) {
    if (statusSistema == null || statusSistema.isEmpty) return Colors.grey;
    final status = statusSistema.toUpperCase();
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    if (status.contains('MECE') || status.contains('CONC')) return Colors.green;
    return const Color(0xFF1E3A5F);
  }

  void _mostrarDialogOrdens(List<Ordem> ordens, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        var filtro = FiltroStatusVinculadas.todas;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final colors = context.tfColors;
            final typo = context.tfTypography;
            final size = MediaQuery.of(context).size;
            final headerColor = SapTableStyle.headerNavy(context);
            final ordensFiltradas = filtrarVinculadasPorStatus(
              ordens,
              filtro,
              (o) => o.estaAberta,
            );
            return Dialog(
              backgroundColor: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: TFRadius.borderRadiusLg,
                side: BorderSide(color: colors.borderSubtle),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 720,
                  maxHeight: size.height * 0.85,
                ),
                child: SizedBox(
                  width: size.width * 0.9,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: headerColor,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(12),
                            topRight: Radius.circular(12),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.list_alt,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Ordens Vinculadas',
                                        style: typo.cardTitle.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      VinculadasStatusBadges(
                                        total: ordens.length,
                                        emAberto: ordens
                                            .where((o) => o.estaAberta)
                                            .length,
                                        concluidas: ordens
                                            .where((o) => o.estaConcluida)
                                            .length,
                                        filtroAtivo: filtro,
                                        onFiltroChanged: (f) =>
                                            setDialogState(() => filtro = f),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tarefa: ${task.tarefa}',
                                    style: typo.bodySmall.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Fechar',
                              icon: const Icon(Icons.close, color: Colors.white),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ordens.isNotEmpty && ordensFiltradas.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: VinculadasFiltroVazioState(
                                    mensagem:
                                        filtro ==
                                            FiltroStatusVinculadas.abertas
                                        ? 'Nenhuma ordem em aberto vinculada.'
                                        : 'Nenhuma ordem concluída vinculada.',
                                    onMostrarTodas: () => setDialogState(
                                      () =>
                                          filtro = FiltroStatusVinculadas.todas,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: ordensFiltradas.length,
                                itemBuilder: (ctx, index) {
                                  final ordem = ordensFiltradas[index];
                                  return _buildOrdemCard(
                                    ctx,
                                    ordem,
                                    index,
                                    task: task,
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOrdemCard(
    BuildContext context,
    Ordem ordem,
    int index, {
    Task? task,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final foraTolerancia =
        task != null && SapToleranciaRegras.ordemForaTolerancia(task, ordem);
    final statusSis = ordem.statusSistema?.trim();
    final statusUsu = ordem.statusUsuario?.trim();
    final sala = ordem.sala?.trim();
    final descricao = (ordem.textoBreve?.trim().isNotEmpty == true)
        ? ordem.textoBreve!.trim()
        : ordem.denominacaoObjeto?.trim();
    final local = (ordem.localInstalacao?.trim().isNotEmpty == true)
        ? ordem.localInstalacao!.trim()
        : (ordem.denominacaoLocalInstalacao?.trim().isNotEmpty == true
              ? ordem.denominacaoLocalInstalacao!.trim()
              : ordem.local?.trim());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: TFRadius.borderRadiusLg,
        border: foraTolerancia
            ? Border.all(color: colors.danger, width: 1.5)
            : Border.all(color: colors.borderSubtle),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: EdgeInsets.zero,
          leading: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.warningBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              color: colors.warning,
              size: 20,
            ),
          ),
          title: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Ordem: ${ordem.ordem}',
                        style: typo.bodyMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (foraTolerancia)
                        ForaToleranciaBadge(
                          tolerancia: ordem.tolerancia!,
                          fimTarefa: task.dataFim,
                        ),
                      if (ordem.tipo != null && ordem.tipo!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            ordem.tipo!,
                            style: typo.micro.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      if (statusSis != null && statusSis.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getStatusSistemaColor(
                              statusSis,
                            ).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _getStatusSistemaColor(
                                statusSis,
                              ).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            statusSis,
                            style: typo.micro.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (statusUsu != null && statusUsu.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getStatusUsuarioColor(statusUsu),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusUsu,
                            style: TextStyle(
                              color: _getStatusUsuarioTextColor(statusUsu),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      if (sala != null && sala.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.infoBackground,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: colors.info.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.meeting_room_outlined,
                                size: 13,
                                color: colors.info,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Sala: $sala',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: typo.micro.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (descricao != null && descricao.isNotEmpty)
                        Text(
                          descricao,
                          style: typo.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      if (local != null && local.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  local,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: typo.micro.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.copy_rounded, size: 18, color: colors.primary),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () =>
                      _copiarParaAreaTransferencia(ordem.ordem, 'Ordem copiada!'),
                  tooltip: 'Copiar ordem',
                ),
              ],
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(height: 1, color: colors.borderSubtle),
                  const SizedBox(height: 12),
                  _buildInfoRowModern(context, 'Tipo', ordem.tipo),
                  _buildInfoRowModern(
                    context,
                    'Status Sistema',
                    ordem.statusSistema,
                  ),
                  _buildInfoRowModern(
                    context,
                    'Status Usuário',
                    ordem.statusUsuario,
                  ),
                  _buildInfoRowModern(context, 'Texto Breve', ordem.textoBreve),
                  _buildInfoRowModern(
                    context,
                    'Denominação Local',
                    ordem.denominacaoLocalInstalacao,
                  ),
                  _buildInfoRowModern(
                    context,
                    'Denominação Objeto',
                    ordem.denominacaoObjeto,
                  ),
                  _buildInfoRowModern(
                    context,
                    'Local Instalação',
                    ordem.localInstalacao,
                  ),
                  _buildInfoRowModern(context, 'Sala', ordem.sala),
                  _buildInfoRowModern(context, 'Local', ordem.local),
                  _buildInfoRowModern(context, 'Código SI', ordem.codigoSI),
                  _buildInfoRowModern(context, 'GPM', ordem.gpm),
                  if (ordem.inicioBase != null)
                    _buildInfoRowModern(
                      context,
                      'Início Base',
                      _formatDate(ordem.inicioBase!),
                    ),
                  if (ordem.fimBase != null)
                    _buildInfoRowModern(
                      context,
                      'Fim Base',
                      _formatDate(ordem.fimBase!),
                    ),
                  if (ordem.tolerancia != null)
                    _buildInfoRowModern(
                      context,
                      'Tolerância',
                      _formatDate(ordem.tolerancia!),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogATs(List<AT> ats, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        final typo = context.tfTypography;
        final size = MediaQuery.of(context).size;
        final headerColor = SapTableStyle.headerNavy(context);
        return Dialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: TFRadius.borderRadiusLg,
            side: BorderSide(color: colors.borderSubtle),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 720,
              maxHeight: size.height * 0.85,
            ),
            child: SizedBox(
              width: size.width * 0.9,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: headerColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.assignment,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ATs Vinculadas',
                                style: typo.cardTitle.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tarefa: ${task.tarefa}',
                                style: typo.bodySmall.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fechar',
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: ats.length,
                      itemBuilder: (ctx, index) =>
                          _buildATCard(ctx, ats[index], index),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildATCard(BuildContext context, AT at, int index) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: TFRadius.borderRadiusLg,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.infoBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.assignment, color: colors.info, size: 20),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'AT: ${at.autorzTrab}',
                  style: typo.bodyMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy, size: 18, color: colors.primary),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () =>
                    _copiarParaAreaTransferencia(at.autorzTrab, 'AT copiada!'),
                tooltip: 'Copiar AT',
              ),
            ],
          ),
          subtitle: at.statusSistema != null
              ? Text(
                  'Status: ${at.statusSistema}',
                  style: typo.bodySmall.copyWith(color: colors.textSecondary),
                )
              : null,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRowModern(context, 'Status Sistema', at.statusSistema),
                  _buildInfoRowModern(context, 'Status Usuário', at.statusUsuario),
                  _buildInfoRowModern(context, 'Texto Breve', at.textoBreve),
                  _buildInfoRowModern(context, 'Edificação', at.edificacao),
                  _buildInfoRowModern(
                    context,
                    'Local Instalação',
                    at.localInstalacao,
                  ),
                  _buildInfoRowModern(context, 'Centro Trabalho', at.cntrTrab),
                  _buildInfoRowModern(context, 'Cen', at.cen),
                  _buildInfoRowModern(context, 'SI', at.si),
                  if (at.dataInicio != null)
                    _buildInfoRowModern(
                      context,
                      'Data Início',
                      _formatDate(at.dataInicio!),
                    ),
                  if (at.dataFim != null)
                    _buildInfoRowModern(
                      context,
                      'Data Fim',
                      _formatDate(at.dataFim!),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogSIs(List<SI> sis, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        final colors = context.tfColors;
        final typo = context.tfTypography;
        final size = MediaQuery.of(context).size;
        final headerColor = SapTableStyle.headerNavy(context);
        return Dialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: TFRadius.borderRadiusLg,
            side: BorderSide(color: colors.borderSubtle),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 720,
              maxHeight: size.height * 0.85,
            ),
            child: SizedBox(
              width: size.width * 0.9,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: headerColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.description,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SIs Vinculadas',
                                style: typo.cardTitle.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tarefa: ${task.tarefa}',
                                style: typo.bodySmall.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fechar',
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: sis.length,
                      itemBuilder: (ctx, index) =>
                          _buildSICard(ctx, sis[index], index),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSICard(BuildContext context, SI si, int index) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: TFRadius.borderRadiusLg,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.infoBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.description, color: colors.info, size: 20),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'SI: ${si.solicitacao}',
                  style: typo.bodyMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy, size: 18, color: colors.primary),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () =>
                    _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
                tooltip: 'Copiar SI',
              ),
            ],
          ),
          subtitle: (si.tipo != null || si.resumoPeriodo != null)
              ? Text(
                  [
                    if (si.tipo != null) 'Tipo: ${si.tipo}',
                    if (si.resumoPeriodo != null) si.resumoPeriodo!,
                  ].join(' · '),
                  style: typo.bodySmall.copyWith(color: colors.textSecondary),
                )
              : null,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRowModern(context, 'Tipo', si.tipo),
                  _buildInfoRowModern(context, 'Status Sistema', si.statusSistema),
                  _buildInfoRowModern(context, 'Status Usuário', si.statusUsuario),
                  _buildInfoRowModern(context, 'Texto Breve', si.textoBreve),
                  _buildInfoRowModern(
                    context,
                    'Local Instalação',
                    si.localInstalacao,
                  ),
                  _buildInfoRowModern(context, 'Criado Por', si.criadoPor),
                  _buildInfoRowModern(context, 'Centro Trabalho', si.cntrTrab),
                  _buildInfoRowModern(context, 'Cen', si.cen),
                  _buildInfoRowModern(context, 'Atrib AT', si.atribAT),
                  if (si.dataInicio != null)
                    _buildInfoRowModern(
                      context,
                      'Data Início',
                      _formatDate(si.dataInicio!),
                    ),
                  if (si.horaInicioFormatada != null)
                    _buildInfoRowModern(
                      context,
                      'Hora Início',
                      si.horaInicioFormatada,
                    ),
                  if (si.dataFim != null)
                    _buildInfoRowModern(
                      context,
                      'Data Fim',
                      _formatDate(si.dataFim!),
                    ),
                  if (si.horaFimFormatada != null)
                    _buildInfoRowModern(
                      context,
                      'Hora Fim',
                      si.horaFimFormatada,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRowModern(BuildContext context, String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final colors = context.tfColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 2,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: colors.textPrimary,
                height: 1.4,
              ),
              maxLines: label == 'Detalhes' ? null : 3,
              overflow: label == 'Detalhes'
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDetalhesNotaCompleta(NotaSAP nota) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header modernizado
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue[700]!, Colors.blue[500]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.description,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nota SAP: ${nota.nota}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (nota.tipo != null)
                            Text(
                              'Tipo: ${nota.tipo}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.copy,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: () => _copiarParaAreaTransferencia(
                        nota.nota,
                        'Nota copiada!',
                      ),
                      tooltip: 'Copiar nota',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 24,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Fechar',
                    ),
                  ],
                ),
              ),
              // Conteúdo
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRowDialog('Tipo', nota.tipo),
                      _buildInfoRowDialog('Descrição', nota.descricao),
                      _buildInfoRowDialog('Detalhes', nota.detalhes),
                      _buildInfoRowDialog('Status Sistema', nota.statusSistema),
                      _buildInfoRowDialog('Status Usuário', nota.statusUsuario),
                      _buildInfoRowDialog('Prioridade', nota.textPrioridade),
                      _buildInfoRowDialog('Ordem', nota.ordem),
                      _buildInfoRowDialog(
                        'Local de Instalação',
                        nota.localInstalacao,
                      ),
                      _buildInfoRowDialog('Local', nota.local),
                      _buildInfoRowDialog('Sala', nota.sala),
                      _buildInfoRowDialog('Equipamento', nota.equipamento),
                      _buildInfoRowDialog('Centro', nota.centro),
                      _buildInfoRowDialog(
                        'Centro Trabalho Responsável',
                        nota.centroTrabalhoResponsavel,
                      ),
                      _buildInfoRowDialog('Executor', nota.denominacaoExecutor),
                      _buildInfoRowDialog('GPM', nota.gpm),
                      if (nota.criadoEm != null)
                        _buildInfoRowDialog(
                          'Criado em',
                          _formatDateNota(nota.criadoEm!),
                        ),
                      if (nota.inicioDesejado != null)
                        _buildInfoRowDialog(
                          'Início Desejado',
                          _formatDateNota(nota.inicioDesejado!),
                        ),
                      if (nota.conclusaoDesejada != null)
                        _buildInfoRowDialog(
                          'Conclusão Desejada',
                          _formatDateNota(nota.conclusaoDesejada!),
                        ),
                      if (nota.dataReferencia != null)
                        _buildInfoRowDialog(
                          'Data Referência',
                          _formatDateNota(nota.dataReferencia!),
                        ),
                      if (nota.inicioAvaria != null)
                        _buildInfoRowDialog(
                          'Início Avaria',
                          _formatDateNota(nota.inicioAvaria!),
                        ),
                      if (nota.fimAvaria != null)
                        _buildInfoRowDialog(
                          'Fim Avaria',
                          _formatDateNota(nota.fimAvaria!),
                        ),
                      if (nota.encerramento != null)
                        _buildInfoRowDialog(
                          'Encerramento',
                          _formatDateNota(nota.encerramento!),
                        ),
                      if (nota.modificadoEm != null)
                        _buildInfoRowDialog(
                          'Modificado em',
                          _formatDateNota(nota.modificadoEm!),
                        ),
                    ],
                  ),
                ),
              ),
              // Footer
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  border: Border(
                    top: BorderSide(color: Colors.grey[200]!, width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Fechar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey[200],
                        foregroundColor: Colors.grey[800],
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRowDialog(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 180,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: Colors.black87,
                height: 1.4,
              ),
              maxLines: label == 'Detalhes' ? null : 3,
              overflow: label == 'Detalhes'
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateNota(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _abrirChatTarefa(Task task) async {
    if (_openingDetailModal) return;
    _openingDetailModal = true;
    try {
      // Buscar ou criar grupo de chat para a tarefa
      GrupoChat? grupoChat;

      // Primeiro, tentar obter grupo existente
      grupoChat = await _chatService.obterGrupoPorTarefaId(task.id);

      // Se não existir, criar um novo grupo
      if (grupoChat == null) {
        // Obter ou criar comunidade baseada na divisão e segmento da tarefa
        if (task.divisaoId != null && task.segmentoId != null) {
          final divisaoNome = task.divisao.isNotEmpty
              ? task.divisao
              : 'Divisão';
          final segmentoNome = task.segmento.isNotEmpty
              ? task.segmento
              : 'Segmento';

          final comunidade = await _chatService.criarOuObterComunidade(
            task.regionalId ?? '',
            task.regional,
            task.divisaoId!,
            divisaoNome,
            task.segmentoId!,
            segmentoNome,
          );

          if (comunidade.id != null) {
            grupoChat = await _chatService.criarOuObterGrupo(
              task.id,
              task.tarefa,
              comunidade.id!,
            );
          }
        } else {
          // Se não tiver divisão/segmento, mostrar mensagem
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Não é possível criar chat: tarefa precisa ter divisão e segmento configurados.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }

      // Abrir tela de chat em uma nova rota
      if (mounted && grupoChat != null && grupoChat.id != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ChatView(
              initialGrupoId: grupoChat!.id!,
              initialComunidadeId: grupoChat.comunidadeId,
            ),
            fullscreenDialog: true,
          ),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao abrir chat da tarefa: $e');
      if (mounted) {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível abrir o chat da tarefa.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      _openingDetailModal = false;
    }
  }

  Widget _buildCell(
    String text,
    double width,
    bool isMobile, {
    bool isSubtask = false,
    IconData? icon,
    Color? iconColor,
    bool hasColoredBackground = false,
    int maxLines = 1,
    bool softWrap = false,
    TextOverflow overflow = TextOverflow.ellipsis,
    FontWeight? fontWeight,
    bool secondary = false,
  }) {
    final colors = context.tfColors;
    final bool compactScaledMultiLine =
        maxLines > 1 &&
        TaskTableFrotaDialog.isClaroTheme(context) &&
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.5;

    final cellWidget = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 3 : 6,
        vertical: compactScaledMultiLine ? 2 : (isMobile ? 4 : 8),
      ),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: colors.borderSubtle, width: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Padding(
              padding: EdgeInsets.only(right: isMobile ? 2 : 4),
              child: Icon(
                icon,
                size: isMobile ? 12 : 14,
                color: iconColor ?? colors.textMuted,
              ),
            ),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: isMobile ? 9 : 10,
                color: secondary
                    ? ActivityTableStyle.secondaryMetaColor(context)
                    : (isSubtask ? colors.textSecondary : colors.textPrimary),
                fontStyle: isSubtask ? FontStyle.italic : FontStyle.normal,
                fontWeight: fontWeight,
                height: compactScaledMultiLine ? 1.1 : null,
              ),
              overflow: overflow,
              maxLines: maxLines, // permitir quebra controlada quando pedido
              softWrap: softWrap,
            ),
          ),
        ],
      ),
    );

    if (width > 0) {
      return SizedBox(width: width, child: cellWidget);
    }
    return cellWidget;
  }
}

/// Faixa superior fixa da tabela de atividades (`ATIVIDADES` + comando `Colunas`).
///
/// Preserva altura exata de [Responsive.kActivitiesHeaderTopHeight] (25 px) para
/// alinhamento contínuo com a faixa de mês do GanttChart, utilizando tokens TFDS
/// legíveis nos temas Light, Dark e AXIA.
class TaskTableHeaderBar extends StatefulWidget {
  static const String titleText = 'ATIVIDADES';
  static const String columnsLabel = 'Colunas';
  static const String columnsTooltip =
      'Personalizar colunas (expandir área do Gantt)';
  static const Key columnsButtonKey = Key('task_table_header_columns_button');

  final bool isMobile;
  final VoidCallback? onConfigureColumns;
  final FocusNode? columnsFocusNode;
  final bool canBatchSelect;
  final bool isSelectionMode;
  final VoidCallback? onToggleSelectionMode;

  const TaskTableHeaderBar({
    super.key,
    required this.isMobile,
    required this.onConfigureColumns,
    this.columnsFocusNode,
    this.canBatchSelect = false,
    this.isSelectionMode = false,
    this.onToggleSelectionMode,
  });

  @override
  State<TaskTableHeaderBar> createState() => _TaskTableHeaderBarState();
}

class _TaskTableHeaderBarState extends State<TaskTableHeaderBar> {
  bool _isHovered = false;
  bool _isFocused = false;
  bool _isPressed = false;

  bool get _isEnabled => widget.onConfigureColumns != null;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color barBackground = colors.surfaceSecondary;
    final Color barBottomBorder = colors.borderDefault;
    final Color titleColor = colors.textSecondary;

    final Color actionForeground = !_isEnabled
        ? colors.textDisabled
        : (_isHovered || _isFocused || _isPressed)
            ? (isDark ? colors.textPrimary : colors.primaryPressed)
            : colors.primaryHover;

    final Color actionBackground = !_isEnabled
        ? Colors.transparent
        : (_isPressed
            ? colors.selected
            : (_isHovered || _isFocused ? colors.hover : Colors.transparent));

    final Border actionBorder = _isFocused
        ? Border.all(
            color: colors.borderFocus,
            width: borders.widthDefault,
          )
        : Border.all(
            color: Colors.transparent,
            width: borders.widthDefault,
          );

    return Container(
      height: Responsive.kActivitiesHeaderTopHeight,
      decoration: BoxDecoration(
        color: barBackground,
        border: Border(
          bottom: BorderSide(
            color: barBottomBorder,
            width: borders.widthSubtle,
          ),
        ),
      ),
      padding: EdgeInsets.symmetric(horizontal: spacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              child: Center(
                child: Text(
                  TaskTableHeaderBar.titleText,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: widget.isMobile ? 9 : 10,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                    letterSpacing: 1.0,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: spacing.xs),
          Semantics(
            container: true,
            button: true,
            enabled: _isEnabled,
            child: Tooltip(
              message: TaskTableHeaderBar.columnsTooltip,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: TaskTableHeaderBar.columnsButtonKey,
                  focusNode: widget.columnsFocusNode,
                  canRequestFocus: _isEnabled,
                  mouseCursor: _isEnabled
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic,
                  onTap: widget.onConfigureColumns,
                  onHover: (hovered) {
                    if (_isHovered != hovered) {
                      setState(() => _isHovered = hovered);
                    }
                  },
                  onFocusChange: (focused) {
                    if (_isFocused != focused) {
                      setState(() => _isFocused = focused);
                    }
                  },
                  onHighlightChanged: (pressed) {
                    if (_isPressed != pressed) {
                      setState(() => _isPressed = pressed);
                    }
                  },
                  borderRadius: radius.borderXs,
                  hoverColor: Colors.transparent,
                  focusColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  splashColor: colors.selected,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: actionBackground,
                      borderRadius: radius.borderXs,
                      border: actionBorder,
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: widget.isMobile ? 13 : 15,
                          color: actionForeground,
                        ),
                        SizedBox(width: spacing.xs),
                        Text(
                          TaskTableHeaderBar.columnsLabel,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: widget.isMobile ? 9 : 11,
                            fontWeight: FontWeight.bold,
                            color: actionForeground,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.canBatchSelect && widget.onToggleSelectionMode != null) ...[
            SizedBox(width: spacing.xs),
            TaskBatchSelectHeaderButton(
              isMobile: widget.isMobile,
              selectionMode: widget.isSelectionMode,
              onTap: widget.onToggleSelectionMode!,
            ),
          ],
        ],
      ),
    );
  }
}

/// Tipo hierárquico de uma linha exibida na [TaskTable].
enum TaskTableRowKind { main, subtask, executor, frota }

/// Superfície visual de uma linha da [TaskTable] (50 px fixos + divisória opcional de agrupamento).
///
/// Reaproveita [ActivityTableStyle.statusRowBackground] com a cor semântica do status
/// (cadastrado ou fallback) garantindo fundo opaco nos temas Light, Dark e AXIA,
/// diferenciação lateral por hierarquia e estados de hover/foco/seleção com tokens TFDS.
class TaskTableRowSurface extends StatefulWidget {
  static const double rowHeight = 50.0;
  static const double groupDividerHeight = 1.0;

  final String status;
  final Color statusColor;
  final TaskTableRowKind kind;
  final bool showGroupDivider;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final Widget child;

  const TaskTableRowSurface({
    super.key,
    required this.status,
    required this.statusColor,
    this.kind = TaskTableRowKind.main,
    this.showGroupDivider = false,
    this.onTap,
    this.focusNode,
    required this.child,
  });

  /// Resolve a cor de fundo opaca da linha delegando para [ActivityTableStyle.statusRowBackground].
  static Color resolveBackgroundColor(
    BuildContext context, {
    required String status,
    required Color statusColor,
  }) {
    return ActivityTableStyle.statusRowBackground(
      context,
      status: status,
      statusColor: statusColor,
    );
  }

  /// Resolve a cor de fallback padrão de status quando o mapa cadastrado não possui entrada.
  static Color fallbackStatusColor(String status) {
    switch (status) {
      case 'ANDA':
        return Colors.orange[400]!;
      case 'CONC':
        return Colors.green[500]!;
      case 'PROG':
        return Colors.blue[500]!;
      default:
        return Colors.grey[500]!;
    }
  }

  /// Resolve a cor da borda lateral (4 px) de diferenciação hierárquica via tokens TFDS.
  static Color? hierarchyAccentColor(
    BuildContext context,
    TaskTableRowKind kind,
  ) {
    final colors = context.tfColors;
    switch (kind) {
      case TaskTableRowKind.executor:
        return colors.warning;
      case TaskTableRowKind.frota:
        return colors.success;
      case TaskTableRowKind.subtask:
        return colors.info;
      case TaskTableRowKind.main:
        return null;
    }
  }

  @override
  State<TaskTableRowSurface> createState() => _TaskTableRowSurfaceState();
}

class _TaskTableRowSurfaceState extends State<TaskTableRowSurface> {
  bool _isHovered = false;
  bool _isFocused = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final borders = context.tfBorders;
    final baseBackground = TaskTableRowSurface.resolveBackgroundColor(
      context,
      status: widget.status,
      statusColor: widget.statusColor,
    );

    final Color effectiveBackground = _isPressed
        ? Color.alphaBlend(colors.selected, baseBackground)
        : (_isHovered || _isFocused
              ? Color.alphaBlend(colors.hover, baseBackground)
              : baseBackground);

    final Color? accentColor = TaskTableRowSurface.hierarchyAccentColor(
      context,
      widget.kind,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showGroupDivider)
          Container(
            height: TaskTableRowSurface.groupDividerHeight,
            width: double.infinity,
            color: colors.borderStrong,
          ),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, event) {
            if (_isFocused &&
                event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              _CompactTitleTooltipWrapperState.clearActiveKeyboardTooltip();
              if (Tooltip.dismissAllToolTips()) {
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              focusNode: widget.focusNode,
              onTap: widget.onTap == null
                  ? null
                  : () {
                      _CompactTitleTooltipWrapperState
                          .clearActiveKeyboardTooltip();
                      Tooltip.dismissAllToolTips();
                      widget.onTap!();
                    },
              onHover: (hovered) {
                if (_isHovered != hovered) {
                  setState(() => _isHovered = hovered);
                }
              },
              onFocusChange: (focused) {
                if (_isFocused != focused) {
                  setState(() => _isFocused = focused);
                }
              },
              onHighlightChanged: (pressed) {
                if (_isPressed != pressed) {
                  setState(() => _isPressed = pressed);
                }
              },
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              highlightColor: Colors.transparent,
              splashColor: colors.selected,
              child: Container(
                height: TaskTableRowSurface.rowHeight,
                decoration: BoxDecoration(
                  color: effectiveBackground,
                  border: Border(
                    bottom: BorderSide(color: colors.borderSubtle, width: 0.5),
                    left: accentColor != null
                        ? BorderSide(color: accentColor, width: 4)
                        : BorderSide.none,
                  ),
                ),
                foregroundDecoration: _isFocused
                    ? BoxDecoration(
                        border: Border.all(
                          color: colors.borderFocus,
                          width: borders.widthDefault,
                        ),
                      )
                    : null,
                child: _TaskTableRowFocusScope(
                  isFocused: _isFocused,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TaskTableRowFocusScope extends InheritedWidget {
  final bool isFocused;

  const _TaskTableRowFocusScope({
    required this.isFocused,
    required super.child,
  });

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_TaskTableRowFocusScope>()
            ?.isFocused ??
        false;
  }

  @override
  bool updateShouldNotify(_TaskTableRowFocusScope oldWidget) =>
      isFocused != oldWidget.isFocused;
}

class _CompactTitleTooltipWrapper extends StatefulWidget {
  final String fullTitle;
  final Widget child;

  const _CompactTitleTooltipWrapper({
    required this.fullTitle,
    required this.child,
  });

  @override
  State<_CompactTitleTooltipWrapper> createState() =>
      _CompactTitleTooltipWrapperState();
}

class _CompactTitleTooltipWrapperState
    extends State<_CompactTitleTooltipWrapper> {
  static _CompactTitleTooltipWrapperState? _activeKeyboardTooltip;

  static void clearActiveKeyboardTooltip() {
    _activeKeyboardTooltip = null;
  }

  final GlobalKey<TooltipState> _tooltipKey = GlobalKey<TooltipState>();
  bool _wasRowFocused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isRowFocused = _TaskTableRowFocusScope.of(context);
    if (isRowFocused != _wasRowFocused) {
      _wasRowFocused = isRowFocused;
      if (isRowFocused) {
        _activeKeyboardTooltip = this;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _wasRowFocused && _activeKeyboardTooltip == this) {
            _tooltipKey.currentState?.ensureTooltipVisible();
          }
        });
      } else if (_activeKeyboardTooltip == this) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_activeKeyboardTooltip == this) {
            _activeKeyboardTooltip = null;
            Tooltip.dismissAllToolTips();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    if (_activeKeyboardTooltip == this) {
      _activeKeyboardTooltip = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;

    return Tooltip(
      key: _tooltipKey,
      message: widget.fullTitle,
      excludeFromSemantics: true,
      triggerMode: TooltipTriggerMode.longPress,
      waitDuration: TaskTableHierarchyTitle.fullTitleTooltipWaitDuration,
      showDuration: TaskTableHierarchyTitle.fullTitleTooltipShowDuration,
      preferBelow: true,
      verticalOffset: 18,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy800,
        borderRadius: radius.borderSm,
        border: Border.all(
          color: colors.borderStrong.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      textStyle: TextStyle(
        color: colors.textInverse,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        height: 1.3,
      ),
      child: widget.child,
    );
  }
}

/// Apresentação da célula `TAREFA` com diferenciação hierárquica
/// (principal, subtarefa, período por executor e período por frota) usando tokens TFDS.
class TaskTableHierarchyTitle extends StatelessWidget {
  /// Largura compacta ampliada da coluna `TAREFA` na [TaskTable] no tema Claro
  /// sob ampliação de texto em celular (`320×640 @ 200%` e `390×844 @ 160%`),
  /// preservando a coluna integralmente visível dentro de 320 px e sincronizada
  /// entre cabeçalho e corpo, sem alterar desktop nem demais temas.
  static const double compactScaledMobileWidth = 260.0;

  /// Tempo de espera do tooltip no ponteiro (alinhado ao Gantt).
  static const Duration fullTitleTooltipWaitDuration = Duration(
    milliseconds: 550,
  );

  /// Duração de exibição do tooltip de título integral após toque longo ou foco.
  static const Duration fullTitleTooltipShowDuration = Duration(seconds: 4);

  final String title;
  final String status;
  final TaskTableRowKind kind;
  final bool isMobile;
  final double? width;
  final String? periodText;

  const TaskTableHierarchyTitle({
    super.key,
    required this.title,
    required this.status,
    required this.kind,
    required this.isMobile,
    this.width,
    this.periodText,
  });

  /// Indica o escopo compacto escalado no tema Claro em celular
  /// (`320×640 @ 200%` e `390×844 @ 160%`), sem afetar desktop ou demais temas.
  static bool isCompactScaledClaroMobile(
    BuildContext context, {
    required bool isMobile,
  }) {
    return isMobile &&
        TaskTableFrotaDialog.isClaroTheme(context) &&
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.5;
  }

  /// Resolve a largura sincronizada da coluna `TAREFA` na [TaskTable].
  ///
  /// Amplia para [compactScaledMobileWidth] exclusivamente no escopo compacto
  /// escalado do tema Claro em celular, preservando `184 px` no desktop e
  /// `150 px` nos demais contextos.
  static double resolveColumnWidth(
    BuildContext context, {
    required bool isMobile,
  }) {
    if (isCompactScaledClaroMobile(context, isMobile: isMobile)) {
      return compactScaledMobileWidth;
    }
    return TaskTableColumn.tarefa.width(isMobile);
  }

  /// Formata [title] para leitura compacta escalada preservando início e sufixo
  /// distintivo (`início … fim`) somente quando o texto excede [maxLines].
  ///
  /// Nomes curtos que cabem integralmente em [maxLines] são preservados sem
  /// alteração (`isTruncated: false`).
  static ({String text, bool isTruncated}) formatCompactDisplayTitle({
    required String title,
    required TextStyle style,
    required double maxWidth,
    required int maxLines,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    if (title.isEmpty ||
        maxWidth <= 0 ||
        !maxWidth.isFinite ||
        maxLines <= 0) {
      return (text: title, isTruncated: false);
    }

    bool fits(String candidate, {int? lines}) {
      final painter = TextPainter(
        text: TextSpan(text: candidate, style: style),
        maxLines: lines ?? maxLines,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout(maxWidth: maxWidth);
      return !painter.didExceedMaxLines;
    }

    if (fits(title)) {
      return (text: title, isTruncated: false);
    }

    final clean = title.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty || fits(clean)) {
      return (text: clean.isEmpty ? title : clean, isTruncated: false);
    }

    final runes = clean.runes.toList(growable: false);
    final totalRunes = runes.length;
    if (totalRunes <= 3) {
      return (text: clean, isTruncated: true);
    }

    String slice(int start, int end) =>
        String.fromCharCodes(runes.sublist(start, end));

    const String ellipsis = '…';
    final bool hasSpaces = clean.contains(' ');

    String normalizeHead(String raw) {
      final trimmed = raw.trimRight();
      if (!hasSpaces) return trimmed;
      final cleaned = trimmed.replaceFirst(RegExp(r'[\s\-—–:,;/]+$'), '');
      return cleaned.isNotEmpty ? cleaned : trimmed;
    }

    String normalizeTail(String raw) {
      final trimmed = raw.trimLeft();
      if (!hasSpaces) return trimmed;
      final cleaned = trimmed.replaceFirst(RegExp(r'^[\s\-—–:,;/]+'), '');
      return cleaned.isNotEmpty ? cleaned : trimmed;
    }

    // 1) Máximo de code points que cabem em 1 linha com '…'.
    int singleLineMax = 1;
    {
      int low = 1;
      int high = totalRunes - 1;
      while (low <= high) {
        final mid = (low + high) >> 1;
        if (fits('${slice(0, mid)}$ellipsis', lines: 1)) {
          singleLineMax = mid;
          low = mid + 1;
        } else {
          high = mid - 1;
        }
      }
    }

    final String sep =
        hasSpaces && maxLines >= 2 && singleLineMax >= 16
            ? ' $ellipsis '
            : ellipsis;

    String compose(String head, String tail) {
      if (head.isEmpty) return '$ellipsis$tail';
      if (tail.isEmpty) return '$head$ellipsis';
      return '$head$sep$tail';
    }

    // 2) Orçamento alvo do início: ~85% de 1 linha em 2 linhas (deixa a 2ª linha
    // inteira para o sufixo distintivo) e ~42% em 1 linha.
    int headLen = maxLines >= 2
        ? (singleLineMax * 0.85).floor()
        : (singleLineMax * 0.42).floor();
    headLen = headLen.clamp(1, totalRunes - 2);
    headLen = _snapHeadToWordBoundary(
      runes,
      headLen,
      minLen: (headLen * 0.55).floor().clamp(1, headLen),
    );

    int findMaxTailLen(int effectiveHeadLen) {
      final headPart = normalizeHead(slice(0, effectiveHeadLen));
      int best = 0;
      int low = 1;
      int high = totalRunes - effectiveHeadLen;
      while (low <= high) {
        final mid = (low + high) >> 1;
        final tailPart = normalizeTail(slice(totalRunes - mid, totalRunes));
        if (tailPart.isNotEmpty && fits(compose(headPart, tailPart))) {
          best = mid;
          low = mid + 1;
        } else {
          high = mid - 1;
        }
      }
      return best;
    }

    // 3) Busca binária pelo maior sufixo que cabe em [maxLines] junto com o início.
    int bestTailLen = findMaxTailLen(headLen);

    if (bestTailLen == 0) {
      final reducedHead = (headLen * 0.6).floor().clamp(1, headLen);
      final retryTail = findMaxTailLen(reducedHead);
      if (retryTail > 0) {
        headLen = reducedHead;
        bestTailLen = retryTail;
      }
    }

    if (bestTailLen <= 0) {
      return (
        text: '${normalizeHead(slice(0, singleLineMax))}$ellipsis',
        isTruncated: true,
      );
    }

    final int rawTailStart = totalRunes - bestTailLen;
    final int snappedTailStart = _snapTailToWordBoundary(
      runes,
      rawTailStart,
      maxStart: totalRunes - (bestTailLen * 0.6).floor().clamp(1, bestTailLen),
    );

    final String finalHead = normalizeHead(slice(0, headLen));
    final String finalTail = normalizeTail(slice(snappedTailStart, totalRunes));
    final String candidate = compose(finalHead, finalTail);

    if (finalTail.isNotEmpty && fits(candidate)) {
      return (text: candidate, isTruncated: true);
    }

    final String fallbackTail = normalizeTail(slice(rawTailStart, totalRunes));
    return (text: compose(finalHead, fallbackTail), isTruncated: true);
  }

  static int _snapHeadToWordBoundary(
    List<int> runes,
    int targetLen, {
    required int minLen,
  }) {
    if (targetLen >= runes.length || runes[targetLen] == 0x20) {
      return targetLen;
    }
    for (int i = targetLen - 1; i >= minLen; i--) {
      if (runes[i] == 0x20) {
        return i;
      }
    }
    return targetLen;
  }

  static int _snapTailToWordBoundary(
    List<int> runes,
    int targetStart, {
    required int maxStart,
  }) {
    if (targetStart <= 0 || runes[targetStart - 1] == 0x20) {
      return targetStart;
    }
    for (int i = targetStart; i <= maxStart; i++) {
      if (runes[i] == 0x20 && i + 1 < runes.length) {
        return i + 1;
      }
    }
    return targetStart;
  }

  /// Resolve as cores do badge lateral de hierarquia garantindo contraste nos 3 temas TFDS.
  static ({Color background, Color border, Color icon}) resolveBadgeColors(
    BuildContext context,
    TaskTableRowKind kind,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (kind) {
      case TaskTableRowKind.executor:
        return (
          background: colors.warningBackground,
          border: colors.warning,
          icon: isDark
              ? colors.warning
              : Color.lerp(colors.warning, colors.textPrimary, 0.55)!,
        );
      case TaskTableRowKind.frota:
        return (
          background: colors.successBackground,
          border: colors.success,
          icon: isDark
              ? colors.success
              : Color.lerp(colors.success, colors.textPrimary, 0.35)!,
        );
      case TaskTableRowKind.subtask:
        return (
          background: colors.infoBackground,
          border: colors.info,
          icon: isDark ? colors.info : colors.primaryHover,
        );
      case TaskTableRowKind.main:
        return (
          background: Colors.transparent,
          border: Colors.transparent,
          icon: colors.textPrimary,
        );
    }
  }

  Widget _buildCompactReadableText(
    BuildContext context, {
    required TextStyle style,
    required int maxLines,
    required bool softWrap,
    required bool expandHitArea,
  }) {
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final hasAncestorTooltip =
        context.findAncestorWidgetOfExactType<Tooltip>() != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final formatted = formatCompactDisplayTitle(
          title: title,
          style: style,
          maxWidth: constraints.maxWidth,
          maxLines: maxLines,
          textDirection: textDirection,
          textScaler: textScaler,
        );

        final textWidget = Text(
          formatted.text,
          semanticsLabel: formatted.isTruncated ? title : null,
          style: style,
          maxLines: maxLines,
          softWrap: softWrap,
          overflow: TextOverflow.ellipsis,
        );

        if (!formatted.isTruncated || hasAncestorTooltip) {
          return textWidget;
        }

        final bool fillHeight = expandHitArea && constraints.hasBoundedHeight;
        return _CompactTitleTooltipWrapper(
          fullTitle: title,
          child: Container(
            color: Colors.transparent,
            width: double.infinity,
            height: fillHeight ? double.infinity : null,
            alignment: Alignment.centerLeft,
            child: textWidget,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final bool isClaro = TaskTableFrotaDialog.isClaroTheme(context);
    final bool compactScaledTitle = isClaro && textScale >= 1.5;
    final bool compactScaledClaroMobile = isCompactScaledClaroMobile(
      context,
      isMobile: isMobile,
    );
    final bool compactScaledHierarchy =
        isClaro &&
        (kind == TaskTableRowKind.executor || kind == TaskTableRowKind.frota) &&
        textScale > 1.6;
    final double hierarchyLineHeight = compactScaledHierarchy ? 1.05 : 1.15;
    final double twoLineTitleHeight = textScale > 1.6 ? 1.05 : 1.10;

    Widget content;

    if (kind == TaskTableRowKind.executor || kind == TaskTableRowKind.frota) {
      final badgeColors = resolveBadgeColors(context, kind);
      final isExecutor = kind == TaskTableRowKind.executor;
      final hierarchyTitleStyle = TextStyle(
        fontSize: isMobile ? 10 : 11.5,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
        height: hierarchyLineHeight,
      );
      content = Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: badgeColors.background,
              borderRadius: radius.borderXs,
              border: Border.all(color: badgeColors.border, width: 0.8),
            ),
            child: Tooltip(
              message: isExecutor ? 'Período por executor' : 'Período por frota',
              child: Icon(
                isExecutor ? Icons.person : Icons.directions_car,
                size: isMobile ? 12 : 14,
                color: badgeColors.icon,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (compactScaledClaroMobile)
                  _buildCompactReadableText(
                    context,
                    style: hierarchyTitleStyle,
                    maxLines: 1,
                    softWrap: false,
                    expandHitArea: false,
                  )
                else
                  Text(
                    title,
                    style: hierarchyTitleStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (periodText != null && periodText!.isNotEmpty)
                  Text(
                    'Período: $periodText',
                    style: TextStyle(
                      fontSize: isMobile ? 8.5 : 9.5,
                      color: colors.textSecondary,
                      height: hierarchyLineHeight,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      );
    } else if (kind == TaskTableRowKind.subtask) {
      final badgeColors = resolveBadgeColors(context, kind);
      final subtaskTitleStyle = TextStyle(
        fontSize: isMobile ? 10.5 : 11.5,
        fontWeight: FontWeight.w500,
        color: colors.textPrimary,
        height: compactScaledTitle ? twoLineTitleHeight : 1.15,
      );
      content = Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: badgeColors.background,
              borderRadius: radius.borderXs,
              border: Border.all(color: badgeColors.border, width: 0.8),
            ),
            child: Tooltip(
              message: 'Subtarefa',
              child: Icon(
                Icons.subdirectory_arrow_right,
                size: isMobile ? 12 : 14,
                color: badgeColors.icon,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: compactScaledClaroMobile
                ? _buildCompactReadableText(
                    context,
                    style: subtaskTitleStyle,
                    maxLines: 2,
                    softWrap: true,
                    expandHitArea: true,
                  )
                : Text(
                    title,
                    style: subtaskTitleStyle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ],
      );
    } else {
      final baseStyle = ActivityTableStyle.taskTitleStyle(
        context,
        isMobile: isMobile,
        status: status,
      );
      final mainTitleStyle = compactScaledTitle
          ? baseStyle.copyWith(height: twoLineTitleHeight)
          : baseStyle;
      content = compactScaledClaroMobile
          ? _buildCompactReadableText(
              context,
              style: mainTitleStyle,
              maxLines: 2,
              softWrap: true,
              expandHitArea: true,
            )
          : Text(
              title,
              style: mainTitleStyle,
              maxLines: 2,
              softWrap: true,
              overflow: ActivityTableStyle.taskTitleOverflow,
            );
    }

    return Container(
      width: width,
      height: TaskTableRowSurface.rowHeight,
      padding: EdgeInsets.only(
        left: kind != TaskTableRowKind.main
            ? (isMobile ? 10 : 14)
            : (isMobile ? 4 : 6),
        right: isMobile ? 4 : 6,
        top: compactScaledTitle ? 2 : 4,
        bottom: compactScaledTitle ? 2 : 4,
      ),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: colors.borderSubtle, width: 0.5)),
      ),
      child: content,
    );
  }
}

/// Tom semântico de um indicador de recurso em célula da [TaskTable].
enum TaskTableResourceTone { inactive, neutralActive, positive, danger, info }

/// Célula de contador de recurso (`Frota`, `Chat`, `Nota`, `Ordem`, `AT`, `SI`)
/// com cores semânticas TFDS e números legíveis sobre as superfícies de linha nos 3 temas.
class TaskTableResourceCounterCell extends StatelessWidget {
  final double width;
  final bool isMobile;
  final IconData? icon;
  final Widget? customIcon;
  final TaskTableResourceTone tone;
  final int count;
  final bool showCount;
  final VoidCallback? onTap;

  const TaskTableResourceCounterCell({
    super.key,
    required this.width,
    required this.isMobile,
    this.icon,
    this.customIcon,
    required this.tone,
    this.count = 0,
    this.showCount = false,
    this.onTap,
  }) : assert(icon != null || customIcon != null);

  /// Resolve a cor do ícone de recurso conforme o tom semântico nos 3 temas TFDS.
  static Color resolveIconColor(
    BuildContext context,
    TaskTableResourceTone tone,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (tone) {
      case TaskTableResourceTone.inactive:
        return ActivityTableStyle.inactiveIconColor(context, colors.textMuted);
      case TaskTableResourceTone.neutralActive:
        return colors.textPrimary;
      case TaskTableResourceTone.positive:
        return isDark
            ? colors.success
            : Color.lerp(colors.success, colors.textPrimary, 0.25)!;
      case TaskTableResourceTone.danger:
        return colors.danger;
      case TaskTableResourceTone.info:
        return isDark ? colors.info : colors.primaryHover;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final iconColor = resolveIconColor(context, tone);
    final Widget iconWidget =
        customIcon ?? Icon(icon!, size: isMobile ? 12 : 14, color: iconColor);

    return SizedBox(
      width: width,
      height: TaskTableRowSurface.rowHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.hover,
          focusColor: colors.focus,
          splashColor: colors.selected,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 3 : 6,
              vertical: isMobile ? 4 : 8,
            ),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: colors.borderSubtle, width: 0.5),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconWidget,
                  if (showCount)
                    Padding(
                      padding: EdgeInsets.only(left: isMobile ? 2 : 4),
                      child: Text(
                        '$count',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: isMobile ? 9 : 10,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          height: 1.15,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal de Frota Vinculada aberto a partir da célula `FROTA` da [TaskTable].
///
/// No tema Claro aplica tokens TFDS, cabeçalho navy corporativo com contraste
/// WCAG AA/AAA, corpo rolável para nomes longos, foco/teclado e ação de fechar
/// com rótulo/tooltip `Fechar`. Nos temas Escuro e AXIA preserva a apresentação
/// prévia.
class TaskTableFrotaDialog extends StatelessWidget {
  static const Key dialogKey = Key('task_table_frota_dialog');
  static const Key headerKey = Key('task_table_frota_dialog_header');
  static const Key closeIconButtonKey = Key('task_table_frota_dialog_close_icon');
  static const Key closeActionButtonKey =
      Key('task_table_frota_dialog_close_action');
  static const Key taskContextKey = Key('task_table_frota_dialog_task_context');
  static const Key taskTextKey = Key('task_table_frota_dialog_task_text');
  static const Key vehicleCardKey = Key('task_table_frota_dialog_vehicle_card');
  static const Key vehicleTextKey = Key('task_table_frota_dialog_vehicle_text');
  static const Key scrollViewKey = Key('task_table_frota_dialog_scroll_view');

  final String frotaNome;
  final Task task;

  const TaskTableFrotaDialog({
    super.key,
    required this.frotaNome,
    required this.task,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required String frotaNome,
    required Task task,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => TaskTableFrotaDialog(
        frotaNome: frotaNome,
        task: task,
      ),
    );
  }

  static bool isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue;
    return !isAxia;
  }

  @override
  Widget build(BuildContext context) {
    if (!isClaroTheme(context)) {
      return _buildLegacyDialog(context);
    }
    return _buildClaroDialog(context);
  }

  Widget _buildClaroDialog(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;

    final mediaQuery = MediaQuery.of(context);
    final size = mediaQuery.size;
    final viewInsets = mediaQuery.viewInsets;
    final isMobile = Responsive.isMobile(context);
    final availableHeight = size.height - viewInsets.bottom;
    final isCompactHeight = availableHeight < 520;

    final horizontalInset = isMobile ? spacing.md : spacing.xl;
    final verticalInset = isCompactHeight ? spacing.sm : spacing.lg;
    final usableHeight = availableHeight - verticalInset * 2;
    final maxDialogHeight = usableHeight > 0
        ? usableHeight * (isCompactHeight ? 0.96 : 0.88)
        : size.height * 0.85;

    const Color headerBackground = TFPrimitiveColors.navy800;

    return Dialog(
      key: dialogKey,
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: verticalInset,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderLg,
        side: BorderSide(
          color: colors.borderDefault,
          width: borders.widthSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560.0,
          maxHeight: maxDialogHeight,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho navy corporativo compacto (contraste 11,50:1)
              Container(
                key: headerKey,
                padding: EdgeInsets.fromLTRB(
                  isMobile ? spacing.md : spacing.xl,
                  isMobile ? spacing.md : spacing.lg,
                  isMobile ? spacing.sm : spacing.md,
                  isMobile ? spacing.md : spacing.lg,
                ),
                decoration: BoxDecoration(
                  color: headerBackground,
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: borders.widthSubtle,
                    ),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: EdgeInsets.all(spacing.sm),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: radius.borderSm,
                      ),
                      child: Icon(
                        Icons.local_shipping,
                        color: colors.textInverse,
                        size: isMobile ? 20 : 22,
                      ),
                    ),
                    SizedBox(width: isMobile ? spacing.sm : spacing.md),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Frota Vinculada',
                          style: (isMobile
                                  ? typography.sectionTitle
                                  : typography.sectionTitle.copyWith(
                                      fontSize: 18,
                                    ))
                              .copyWith(
                            color: colors.textInverse,
                            fontWeight: FontWeight.w700,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    IconButton(
                      key: closeIconButtonKey,
                      icon: Icon(
                        Icons.close,
                        color: colors.textInverse,
                        size: 20,
                      ),
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.of(context).pop(),
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      padding: EdgeInsets.all(spacing.sm),
                      style: ButtonStyle(
                        foregroundColor: WidgetStateProperty.all(
                          colors.textInverse,
                        ),
                        overlayColor: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.pressed)) {
                            return Colors.white.withValues(alpha: 0.24);
                          }
                          if (states.contains(WidgetState.hovered) ||
                              states.contains(WidgetState.focused)) {
                            return Colors.white.withValues(alpha: 0.16);
                          }
                          return null;
                        }),
                        side: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return BorderSide(
                              color: colors.textInverse,
                              width: borders.widthFocus,
                            );
                          }
                          return BorderSide.none;
                        }),
                        shape: WidgetStateProperty.all(
                          RoundedRectangleBorder(borderRadius: radius.borderSm),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Conteúdo rolável com nome completo da tarefa e veículo(s) vinculado(s)
              Flexible(
                child: SingleChildScrollView(
                  key: scrollViewKey,
                  padding: EdgeInsets.all(isMobile ? spacing.md : spacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        key: taskContextKey,
                        padding: EdgeInsets.all(
                          isMobile ? spacing.md : spacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: radius.borderMd,
                          border: Border.all(
                            color: colors.borderSubtle,
                            width: borders.widthSubtle,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.assignment_outlined,
                                color: colors.textSecondary,
                                size: isMobile ? 18 : 20,
                              ),
                            ),
                            SizedBox(width: spacing.sm),
                            Expanded(
                              child: Text(
                                'Tarefa: ${task.tarefa}',
                                key: taskTextKey,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                  height: 1.4,
                                ),
                                softWrap: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: isMobile ? spacing.md : spacing.lg),
                      Container(
                        key: vehicleCardKey,
                        padding: EdgeInsets.all(
                          isMobile ? spacing.md : spacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: colors.background,
                          borderRadius: radius.borderMd,
                          border: Border.all(
                            color: colors.borderSubtle,
                            width: borders.widthSubtle,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: EdgeInsets.all(spacing.sm),
                              decoration: BoxDecoration(
                                color: colors.infoBackground,
                                borderRadius: radius.borderSm,
                                border: Border.all(
                                  color: colors.primary.withValues(alpha: 0.2),
                                  width: borders.widthSubtle,
                                ),
                              ),
                              child: Icon(
                                Icons.local_shipping,
                                color: colors.primaryHover,
                                size: isMobile ? 22 : 24,
                              ),
                            ),
                            SizedBox(width: isMobile ? spacing.md : spacing.lg),
                            Expanded(
                              child: Text(
                                frotaNome,
                                key: vehicleTextKey,
                                style: typography.bodyLarge.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                ),
                                softWrap: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Rodapé com ação explícita Fechar (alinhada ao padrão FleetSchedule/TFDS)
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Container(
                color: colors.surface,
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? spacing.md : spacing.xl,
                  vertical: spacing.md,
                ),
                child: Align(
                  alignment:
                      isMobile ? Alignment.center : Alignment.centerRight,
                  child: SizedBox(
                    width: isMobile ? double.infinity : null,
                    child: ElevatedButton(
                      key: closeActionButtonKey,
                      onPressed: () => Navigator.of(context).pop(),
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith((
                          states,
                        ) {
                          if (states.contains(WidgetState.pressed)) {
                            return colors.primaryPressed;
                          }
                          if (states.contains(WidgetState.hovered)) {
                            return colors.primaryHover;
                          }
                          return colors.primary;
                        }),
                        foregroundColor: WidgetStateProperty.all(
                          colors.primaryForeground,
                        ),
                        elevation: WidgetStateProperty.all(0),
                        minimumSize: WidgetStateProperty.all(
                          const Size(96, 44),
                        ),
                        padding: WidgetStateProperty.all(
                          EdgeInsets.symmetric(
                            horizontal: spacing.lg,
                            vertical: spacing.sm,
                          ),
                        ),
                        shape: WidgetStateProperty.all(
                          RoundedRectangleBorder(borderRadius: radius.borderSm),
                        ),
                        side: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.focused)) {
                            return BorderSide(
                              color: colors.textPrimary,
                              width: borders.widthFocus,
                            );
                          }
                          return BorderSide.none;
                        }),
                      ),
                      child: Text(
                        'Fechar',
                        style: typography.labelLarge.copyWith(
                          color: colors.primaryForeground,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    return Dialog(
      key: dialogKey,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: headerKey,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange[600]!, Colors.orange[400]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.local_shipping,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Frota Vinculada',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Tarefa: ${task.tarefa}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: closeIconButtonKey,
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: scrollViewKey,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      key: vehicleCardKey,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange[200]!),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.local_shipping,
                            color: Colors.orange[700],
                            size: 32,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              frotaNome,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.orange[900],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
