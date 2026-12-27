// activity_gantt_view.dart
//
// Widget que combina a tabela de atividades e o gráfico Gantt em um único
// ListView.builder vertical. Cada linha renderiza a célula da tabela (esquerda)
// e a barra/área do Gantt (direita) juntas, eliminando completamente a necessidade
// de sincronização de scroll entre dois widgets independentes.
//
// Estrutura:
//   Column
//   ├── Row (cabeçalho fixo)
//   │   ├── TableHeader (largura fixa, scroll horizontal interno)
//   │   └── GanttHeader (mês + dias, scroll horizontal compartilhado com linhas)
//   └── Expanded
//       └── ListView.builder (UM único ScrollController vertical)
//           └── Linha i → Row
//               ├── TableRowWidget (tabela, sem scroll horizontal)
//               └── GanttRowWidget (Gantt, scroll horizontal via _ganttHorizController)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../utils/clipboard_helper.dart';
import '../models/task.dart';
import 'conflict_acceptance_dialog.dart';
import 'sap_tolerancia_icon.dart';
import '../models/status.dart';
import 'package:task2026/widgets/common/taskflow_calendar_marker_tooltip.dart';
import '../models/feriado.dart';
import '../services/performance_monitor.dart';
import '../models/tipo_atividade.dart';
import '../models/grupo_chat.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/at.dart';
import '../models/si.dart';
import '../services/task_service.dart';
import '../services/status_service.dart';
import '../services/chat_service.dart';
import '../services/anexo_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../services/frota_service.dart';
import '../services/feriado_service.dart';
import '../services/tipo_atividade_service.dart';
import '../services/conflict_service.dart';
import '../services/sync_service.dart';
import '../utils/responsive.dart';
import '../utils/conflict_detection.dart';
import '../features/warnings/warnings.dart';
import '../features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_table_badge.dart';
import 'gantt_chart.dart' show GanttScale, GanttPeriod;
import 'gantt_segment_widget.dart';
import 'chat_view.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task_table_column.dart';
import 'common/task_table_column_picker_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'common/activity_table_style.dart';
import 'common/activity_split_layout.dart';
import '../services/theme_service.dart';
import '../providers/theme_provider.dart';
import 'notas_sap_vinculadas_dialog.dart';
import 'task_batch_date_shift_dialog.dart';
import '../utils/task_date_shift.dart';
import 'task_table.dart'
    show
        TaskTableFrotaDialog,
        TaskTableHierarchyTitle,
        TaskTableResourceCounterCell,
        TaskTableResourceTone,
        TaskTableRowKind;

/// Widget unificado: tabela de atividades + Gantt numa única rolagem vertical.
class ActivityGanttView extends StatefulWidget {
  final List<Task> tasks;
  final DateTime startDate;
  final DateTime endDate;
  final GanttScale scale;
  final ValueChanged<GanttScale>? onScaleChanged;
  final TaskService? taskService;
  final ConflictService? conflictService;
  final List<Task>? tasksForConflictDetection;
  final int tasksVersion; // Versão para detectar atualizações externas
  final bool? allSubtasksExpanded;
  final VoidCallback? onToggleAllSubtasks;
  final Set<String>? expandedTasks;
  final Function(String, bool)? onTaskExpanded;
  final String? sortColumn;
  final Function(Task)? getSortValue;
  final String? selectedTaskId;
  final String? lastDuplicatedFromTaskId;
  final int duplicationSelectionNonce;
  final Function(Task)? onTaskSelected;
  final void Function(Task, {String? executorIdToEdit})? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;
  final Map<String, List<TaskWarning>>? warningsByTaskId;
  final bool isLoading;
  final VoidCallback? onTasksUpdated;
  final FutureOr<void> Function(Task updatedTask)? onTaskUpdated;
  final VoidCallback? onConflictsLoaded;
  final Set<String>? conflictFilterTaskIds;
  final ValueChanged<Set<String>?>? onFilterConflictTasks;
  final TaskApoioUiController? apoioController;
  final String? currentUserId;
  final String? currentUserName;
  final bool canEdit;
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
  final Future<List<NotaSAP>> Function(String taskId)? notasByTaskLoader;
  final Future<List<Ordem>> Function(String taskId)? ordensByTaskLoader;
  final Future<List<AT>> Function(String taskId)? atsByTaskLoader;
  final Future<List<SI>> Function(String taskId)? sisByTaskLoader;

  const ActivityGanttView({
    super.key,
    required this.tasks,
    required this.startDate,
    required this.endDate,
    this.scale = GanttScale.daily,
    this.onScaleChanged,
    this.taskService,
    this.conflictService,
    this.tasksForConflictDetection,
    this.tasksVersion = 0,
    this.allSubtasksExpanded,
    this.onToggleAllSubtasks,
    this.expandedTasks,
    this.onTaskExpanded,
    this.sortColumn,
    this.getSortValue,
    this.selectedTaskId,
    this.lastDuplicatedFromTaskId,
    this.duplicationSelectionNonce = 0,
    this.onTaskSelected,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
    this.warningsByTaskId,
    this.isLoading = false,
    this.onTasksUpdated,
    this.onTaskUpdated,
    this.onConflictsLoaded,
    this.conflictFilterTaskIds,
    this.onFilterConflictTasks,
    this.apoioController,
    this.currentUserId,
    this.currentUserName,
    this.canEdit = true,
    this.canBatchShiftDates = false,
    this.onBatchDatesShifted,
    this.batchShiftExecutor,
    this.batchUndoExecutor,
    this.notasByTaskLoader,
    this.ordensByTaskLoader,
    this.atsByTaskLoader,
    this.sisByTaskLoader,
  });

  @override
  State<ActivityGanttView> createState() => _ActivityGanttViewState();
}

class _ActivityGanttViewState extends State<ActivityGanttView> {
  // ── Scroll ────────────────────────────────────────────────────────────────
  final ScrollController _verticalController = ScrollController();
  final ScrollController _ganttHorizController = ScrollController();
  final ScrollController _ganttBottomHorizController = ScrollController();
  final ScrollController _ganttHeaderHorizController = ScrollController();
  final ScrollController _tableHeaderHorizController = ScrollController();

  // ── ADD-01: divisão redimensionável Tabela | Gantt ──────────────────────────
  /// Largura preferida da tabela salva pelo usuário (null = padrão).
  double? _splitPreferred;
  /// Largura visível da tabela calculada no último build.
  double _tableViewportWidth = 0;
  /// Largura disponível (Tabela + Gantt) no último build.
  double _splitAvailable = 0;
  /// Posição-fantasma do divisor durante o arraste (null = sem arraste).
  final ValueNotifier<double?> _splitDragX = ValueNotifier<double?>(null);
  /// Deslocamento horizontal das colunas quando a tabela está mais estreita
  /// que o conjunto de colunas.
  final ValueNotifier<double> _tableHOffset = ValueNotifier<double>(0);
  final ScrollController _tableBottomHorizController = ScrollController();
  // ADD-06: hover sincronizado Tabela ↔ Gantt (sem rebuild global).
  final ValueNotifier<String?> _hoveredTaskId = ValueNotifier<String?>(null);
  // Modo opcional de ajuste temporal do Gantt (standard | fit | compact | expanded)
  String _ganttFitMode = 'standard';
  static const String _ganttFitPrefsKey = 'atividades_gantt_fit_mode_v1';

  final List<ScrollController> _rowScrollControllers = [];
  bool _isHorizScrolling = false;
  bool _isDragging = false;
  double _lastDragPosition = 0.0;
  bool _isDraggingFromEmptyArea = false;
  bool _isSegmentBeingDragged = false;

  // ── Estado de expansão ────────────────────────────────────────────────────
  Set<String> get _expandedTasks => widget.expandedTasks ?? _localExpandedTasks;
  final Set<String> _localExpandedTasks = {};
  final Map<String, List<Task>> _loadedSubtasks = {};

  // ── Serviços (estado partilhado, antes duplicado nos dois widgets) ─────────
  final StatusService _statusService = StatusService();
  final ChatService _chatService = ChatService();
  final AnexoService _anexoService = AnexoService();
  final NotaSAPService _notaSAPService = NotaSAPService();
  final OrdemService _ordemService = OrdemService();
  final ATService _atService = ATService();
  final SIService _siService = SIService();
  final FrotaService _frotaService = FrotaService();
  final FeriadoService _feriadoService = FeriadoService();
  final TipoAtividadeService _tipoAtividadeService = TipoAtividadeService();

  // ── Dados carregados ──────────────────────────────────────────────────────
  Map<String, Status> _statusMap = {};
  Map<String, int> _mensagensCount = {};
  Map<String, int> _anexosCount = {};
  Map<String, int> _notasSAPCount = {};
  Map<String, int> _ordensCount = {};
  Map<String, int> _atsCount = {};
  Map<String, int> _sisCount = {};
  Map<String, int> _notasNaoEncerradas = {};
  Map<String, int> _ordensNaoEncerradas = {};
  Map<String, DateTime> _notasMenorTolerancia = {};
  Map<String, DateTime> _ordensMenorTolerancia = {};
  Map<String, int> _atsNaoEncerradas = {};
  Map<String, int> _frotasCount = {};
  Map<String, String> _frotasNomes = {};
  Map<String, TipoAtividade> _tipoAtividadeMap = {};

  // ── Cache estático compartilhado entre montagens da tela ───────────────────
  static Map<DateTime, List<Feriado>> _staticFeriadosMap = {};
  static Map<String, ConflictInfo>? _staticConflictMapFromBackend;
  static Set<String> _staticDaysWithConflicts = {};
  static Map<String, List<ExecutionEventFromBackend>>? _staticEventsByDayFromBackend;
  static Map<String, ConflictInfo>? _staticConflictMapFrotaFromBackend;
  static Map<String, List<FleetExecutionEventFromBackend>>? _staticFleetEventsByDayFromBackend;

  Map<DateTime, List<Feriado>> _feriadosMap = Map.from(_staticFeriadosMap);

  // ── Conflitos ─────────────────────────────────────────────────────────────
  Map<String, ConflictInfo>? _conflictMapFromBackend = _staticConflictMapFromBackend;
  Set<String> _daysWithConflicts = Set.from(_staticDaysWithConflicts); // Otimização: dias que têm pelo menos um conflito
  Map<String, List<ExecutionEventFromBackend>>? _eventsByDayFromBackend = _staticEventsByDayFromBackend;
  Map<String, ConflictInfo>? _conflictMapFrotaFromBackend = _staticConflictMapFrotaFromBackend;
  Map<String, List<FleetExecutionEventFromBackend>>? _fleetEventsByDayFromBackend = _staticFleetEventsByDayFromBackend;
  List<ConflictAcceptance> _acceptedConflicts = [];
  bool _useBackendConflicts = _staticEventsByDayFromBackend != null;
  bool _useFleetConflictBackend = false;
  DateTime? _activeConflictFilterDay;
  List<String> _activeConflictFilterExecutorNames = [];
  Set<String> _activeConflictFilterExecutorIds = {};
  List<String> _activeConflictFilterDescriptions = [];
  bool _conflictPaintReady = true;
  int _conflictsVersion = 0;
  final ValueNotifier<int> _conflictsVersionNotifier = ValueNotifier<int>(0);
  bool _isFetchingConflicts = false; 
  Timer? _debounceConflictsTimer; 
  DateTime? _lastFetchStart;
  DateTime? _lastFetchEnd;
  String? _lastTasksSignature;
  StreamSubscription<bool>? _syncStreamSub;
  bool _wasSyncing = false;

  // ── Gantt: período de exibição ────────────────────────────────────────────
  DateTime _displayStartDate = DateTime.now();
  DateTime _displayEndDate = DateTime.now();
  bool _hasInitializedScroll = false;
  bool _isScrollingProgrammatically = false;

  // ── UI misc ───────────────────────────────────────────────────────────────
  Timer? _emptyTimer;
  bool _showEmptyMessage = false;
  bool _abrindoModalVinculos = false;
  bool _selectionMode = false;
  final Set<String> _selectedTaskIds = <String>{};
  String? _pendingSelectionFromDuplicationId;
  List<TaskDateSnapshot> _lastShiftSnapshots = const [];
  bool _isUndoingShift = false;
  StreamSubscription<String>? _statusChangeSubscription;

  // ── Seleção conjunta de barras e arraste coordenado (Item 5) ──────────────
  final Set<GanttSegmentSelectionKey> _selectedSegmentKeys =
      <GanttSegmentSelectionKey>{};
  int _activeGroupDragDeltaDays = 0;
  int? _pendingGroupDragDeltaDays;
  bool _isSavingGroupDrag = false;
  String? _groupPartialFailureBanner;
  final Map<String, GanttSegmentSelectionKey> _frontSegmentByTaskId =
      <String, GanttSegmentSelectionKey>{};

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  // ── Getters de conveniência ───────────────────────────────────────────────
  bool get _allSubtasksExpanded => widget.allSubtasksExpanded ?? false;
  List<Task> get _taskList => widget.tasksForConflictDetection ?? widget.tasks;

  // =========================================================================
  // Lifecycle
  // =========================================================================

  @override
  void initState() {
    super.initState();

    final start = widget.startDate.subtract(const Duration(days: 15));
    final end = widget.endDate.add(const Duration(days: 15));

    _displayStartDate = start;
    _displayEndDate = end;

    HardwareKeyboard.instance.addHandler(_handleGlobalEscapeKey);
    _ganttHorizController.addListener(_syncGanttHorizScroll);
    TaskTableColumnService.instance.columnsNotifier.addListener(_onColumnsChanged);
    unawaited(TaskTableColumnService.instance.loadColumns());
    _ganttBottomHorizController.addListener(() {
      if (_isHorizScrolling || !_ganttBottomHorizController.hasClients) return;
      final offset = _ganttBottomHorizController.offset;
      if (_ganttHorizController.hasClients && (_ganttHorizController.offset - offset).abs() > 1.0) {
        _ganttHorizController.jumpTo(offset.clamp(0.0, _ganttHorizController.position.maxScrollExtent));
      }
    });

    _loadStatus();
    _loadCounts();
    _loadAllSubtasks();
    _loadTiposAtividade();
    _loadFeriados();
    _prefillLocalConflicts();

    _tableBottomHorizController.addListener(_onTableHorizScroll);
    ActivitySplitLayout.loadPreferred().then((value) {
      if (mounted && value != null) setState(() => _splitPreferred = value);
    });
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getString(_ganttFitPrefsKey);
      if (mounted && saved != null && const {'standard', 'fit', 'compact', 'expanded'}.contains(saved)) {
        setState(() => _ganttFitMode = saved);
      }
    });

    if (widget.conflictService != null) {
      _loadBackendConflicts();
      _syncStreamSub = SyncService().syncingStream.listen((syncing) {
        if (_wasSyncing && !syncing && mounted) {
          _loadBackendConflicts();
        }
        _wasSyncing = syncing;
      });
    }

    _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
      _loadStatus();
    });

    _startEmptyTimer();
  }

  void _prefillLocalConflicts() {
    // Mantido vazio para evitar travar a renderização inicial no Flutter Web.
    // Os conflitos são carregados de forma assíncrona por _loadBackendConflicts().
  }

  @override
  void didUpdateWidget(ActivityGanttView oldWidget) {
    super.didUpdateWidget(oldWidget);

    final tasksChanged =
        oldWidget.tasks.length != widget.tasks.length ||
        oldWidget.tasks.map((t) => t.id).join(',') !=
            widget.tasks.map((t) => t.id).join(',') ||
        oldWidget.tasksVersion != widget.tasksVersion;
    
    final rangeChanged = oldWidget.startDate != widget.startDate || oldWidget.endDate != widget.endDate;

    if (tasksChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadCounts();
        _loadedSubtasks.clear();
        _loadAllSubtasks();
        
        if (widget.tasks.isEmpty) {
          _startEmptyTimer();
        } else {
          _emptyTimer?.cancel();
          _showEmptyMessage = false;
        }
      });
    }

    if (widget.duplicationSelectionNonce != oldWidget.duplicationSelectionNonce &&
        widget.selectedTaskId != null) {
      final newId = widget.selectedTaskId!;
      final fromId = widget.lastDuplicatedFromTaskId;
      final newIsVisible = widget.tasks.any(
        (t) =>
            t.id == newId &&
            !t.id.contains('_executor_') &&
            !t.id.contains('_frota_'),
      );
      if (_selectionMode) {
        setState(() {
          if (fromId != null) {
            _selectedTaskIds.remove(fromId);
          }
          if (newIsVisible) {
            _selectedTaskIds.add(newId);
          }
          _pendingSelectionFromDuplicationId = null;
        });
      } else {
        _pendingSelectionFromDuplicationId = newIsVisible ? newId : null;
      }
    } else if (oldWidget.selectedTaskId != widget.selectedTaskId) {
      _pendingSelectionFromDuplicationId = null;
    }

    if (oldWidget.conflictFilterTaskIds != null && widget.conflictFilterTaskIds == null) {
      _activeConflictFilterDay = null;
      _activeConflictFilterExecutorNames = [];
      _activeConflictFilterExecutorIds = {};
      _activeConflictFilterDescriptions = [];
    }

    if (oldWidget.canEdit && !widget.canEdit) {
      setState(() {
        _selectedSegmentKeys.clear();
        _frontSegmentByTaskId.clear();
        _activeGroupDragDeltaDays = 0;
        _pendingGroupDragDeltaDays = null;
        _groupPartialFailureBanner = null;
        _isSegmentBeingDragged = false;
        _selectionMode = false;
        _selectedTaskIds.clear();
        _pendingSelectionFromDuplicationId = null;
      });
    } else if (tasksChanged && _selectedSegmentKeys.isNotEmpty) {
      _reconcileSelectedSegments();
    }

    if (tasksChanged || rangeChanged) {
      if (widget.conflictService != null) {
        _debounceConflictsTimer?.cancel();
        _debounceConflictsTimer = Timer(const Duration(milliseconds: 300), () {
          _loadBackendConflicts();
        });
      }
    }

    // Sincronizar expansão global
    if (oldWidget.allSubtasksExpanded != widget.allSubtasksExpanded) {
      final mainTasks = widget.tasks.where((t) => t.parentId == null).toList();
      final toToggle = <String>[];
      for (var task in mainTasks) {
        final hasSubs = (_loadedSubtasks[task.id]?.isNotEmpty ?? false);
        final hasExec = task.executorPeriods.isNotEmpty;
        final hasFrota = task.frotaPeriods.isNotEmpty;
        if (hasSubs || hasExec || hasFrota) toToggle.add(task.id);
      }
      setState(() {
        if (widget.allSubtasksExpanded ?? false) {
          _expandedTasks.addAll(toToggle);
        } else {
          _expandedTasks.removeAll(toToggle);
        }
      });
    }

    // Recarregar conflitos quando datas ou escala mudarem
    if (rangeChanged || oldWidget.scale != widget.scale) {
      _hasInitializedScroll = false;
      _displayStartDate = widget.startDate.subtract(const Duration(days: 15));
      _displayEndDate = widget.endDate.add(const Duration(days: 15));
      _loadFeriados();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ganttHorizController.hasClients) {
          _ganttHorizController.jumpTo(0);
          _ganttHeaderHorizController.jumpTo(0);
          for (var ctrl in _rowScrollControllers) {
            if (ctrl.hasClients) ctrl.jumpTo(0);
          }
          _hasInitializedScroll = true;
        }
      });
    } else if (tasksChanged && _feriadosMap.isEmpty) {
      _loadFeriados();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalEscapeKey);
    _debounceConflictsTimer?.cancel();
    _conflictsVersionNotifier.dispose();
    _syncStreamSub?.cancel();
    _statusChangeSubscription?.cancel();
    _emptyTimer?.cancel();
    TaskTableColumnService.instance.columnsNotifier.removeListener(_onColumnsChanged);
    _verticalController.dispose();
    _ganttHorizController.removeListener(_syncGanttHorizScroll);
    _ganttHorizController.dispose();
    _ganttHeaderHorizController.dispose();
    _tableHeaderHorizController.dispose();
    _ganttBottomHorizController.dispose();
    _tableBottomHorizController.removeListener(_onTableHorizScroll);
    _tableBottomHorizController.dispose();
    _splitDragX.dispose();
    _tableHOffset.dispose();
    _hoveredTaskId.dispose();

    for (var ctrl in _rowScrollControllers) {
      ctrl.dispose();
    }
    super.dispose();
  }

  // =========================================================================
  // Seleção conjunta de barras e arraste coordenado no Gantt (Item 5)
  // =========================================================================

  bool _isSegmentSelectableForGroup(Task task) {
    return !task.id.contains('_executor_') && !task.id.contains('_frota_');
  }

  bool _handleGlobalEscapeKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.escape) return false;
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrentRoute) return false;

    if (_pendingGroupDragDeltaDays != null || _activeGroupDragDeltaDays != 0) {
      _cancelGroupDrag();
      return true;
    }
    if (_selectedSegmentKeys.isNotEmpty) {
      _clearSegmentSelection();
      return true;
    }
    return false;
  }

  Set<GanttSegmentSelectionKey> _filterValidVisibleSegmentKeys(
    Iterable<GanttSegmentSelectionKey> keys,
  ) {
    final tasksById = <String, Task>{
      for (final t in widget.tasks) t.id: t,
    };
    final valid = <GanttSegmentSelectionKey>{};
    for (final key in keys) {
      final task = tasksById[key.taskId];
      if (task != null &&
          _isSegmentSelectableForGroup(task) &&
          key.resolveSegmentIndex(task) != null) {
        valid.add(key);
      }
    }
    return valid;
  }

  void _pruneStaleFrontSegments() {
    final tasksById = <String, Task>{
      for (final t in widget.tasks) t.id: t,
    };
    _frontSegmentByTaskId.removeWhere((taskId, key) {
      final task = tasksById[taskId];
      return task == null || key.resolveSegmentIndex(task) == null;
    });
  }

  void _reconcileSelectedSegments() {
    final valid = _filterValidVisibleSegmentKeys(_selectedSegmentKeys);
    _pruneStaleFrontSegments();
    if (valid.length != _selectedSegmentKeys.length) {
      setState(() {
        _selectedSegmentKeys
          ..clear()
          ..addAll(valid);
        if (_selectedSegmentKeys.length < 2) {
          _activeGroupDragDeltaDays = 0;
          _pendingGroupDragDeltaDays = null;
        }
        if (_selectedSegmentKeys.isEmpty &&
            _groupPartialFailureBanner != null &&
            _groupPartialFailureBanner!.contains('retome ou selecione novamente')) {
          _groupPartialFailureBanner = _groupPartialFailureBanner!.replaceFirst(
            'retome ou selecione novamente os períodos na grade.',
            'selecione novamente os períodos na grade.',
          );
        }
      });
    }
  }

  void _toggleSegmentSelection(
    GanttSegmentSelectionKey key, {
    required bool additive,
  }) {
    if (!widget.canEdit || _isSavingGroupDrag) return;
    setState(() {
      _activeGroupDragDeltaDays = 0;
      _pendingGroupDragDeltaDays = null;
      if (additive) {
        if (_selectedSegmentKeys.contains(key)) {
          _selectedSegmentKeys.remove(key);
        } else {
          _selectedSegmentKeys.add(key);
          _frontSegmentByTaskId[key.taskId] = key;
        }
      } else {
        if (_selectedSegmentKeys.length == 1 &&
            _selectedSegmentKeys.contains(key)) {
          _selectedSegmentKeys.clear();
        } else {
          _selectedSegmentKeys
            ..clear()
            ..add(key);
          _frontSegmentByTaskId[key.taskId] = key;
        }
      }
    });
  }

  bool _segmentsOverlapCivil(GanttSegment a, GanttSegment b) {
    final aIni = DateTime(a.dataInicio.year, a.dataInicio.month, a.dataInicio.day);
    final aFim = DateTime(a.dataFim.year, a.dataFim.month, a.dataFim.day);
    final bIni = DateTime(b.dataInicio.year, b.dataInicio.month, b.dataInicio.day);
    final bFim = DateTime(b.dataFim.year, b.dataFim.month, b.dataFim.day);
    return !aFim.isBefore(bIni) && !bFim.isBefore(aIni);
  }

  List<GanttSegmentSelectionKey> _overlappingKeysFor(
    Task task,
    int segmentIndex,
  ) {
    if (!_isSegmentSelectableForGroup(task) ||
        segmentIndex < 0 ||
        segmentIndex >= task.ganttSegments.length) {
      return const [];
    }
    final target = task.ganttSegments[segmentIndex];
    final result = <GanttSegmentSelectionKey>[];
    for (var i = 0; i < task.ganttSegments.length; i++) {
      if (_segmentsOverlapCivil(target, task.ganttSegments[i])) {
        result.add(GanttSegmentSelectionKey.fromTaskSegment(task, i));
      }
    }
    return result;
  }

  void _bringSegmentToFront(GanttSegmentSelectionKey key) {
    setState(() {
      _frontSegmentByTaskId[key.taskId] = key;
    });
  }

  void _cycleOverlapFront(
    Task task,
    GanttSegmentSelectionKey currentKey,
    List<GanttSegmentSelectionKey> overlapping,
  ) {
    if (overlapping.length <= 1) return;
    final idx = overlapping.indexOf(currentKey);
    final next = overlapping[(idx + 1) % overlapping.length];
    _bringSegmentToFront(next);
  }

  List<({Task task, List<GanttSegmentSelectionKey> keys})>
      _selectedOverlappingGroups() {
    if (_selectedSegmentKeys.isEmpty) return const [];
    final tasksById = <String, Task>{for (final t in widget.tasks) t.id: t};
    final groups = <({Task task, List<GanttSegmentSelectionKey> keys})>[];
    final visitedSignatures = <String>{};

    for (final key in _selectedSegmentKeys) {
      final task = tasksById[key.taskId];
      if (task == null) continue;
      final segIdx = key.resolveSegmentIndex(task);
      if (segIdx == null) continue;
      final overlapping = _overlappingKeysFor(task, segIdx);
      if (overlapping.length <= 1) continue;
      final sig =
          '${task.id}:${overlapping.map((k) => '${k.label}@${k.dataInicio.toIso8601String()}@${k.occurrenceIndex}').join('|')}';
      if (visitedSignatures.add(sig)) {
        groups.add((task: task, keys: overlapping));
      }
    }
    return groups;
  }

  void _clearSegmentSelection() {
    if (_isSavingGroupDrag) return;
    setState(() {
      _selectedSegmentKeys.clear();
      _activeGroupDragDeltaDays = 0;
      _pendingGroupDragDeltaDays = null;
    });
  }

  void _handleEmptyGanttTap() {
    if (_pendingGroupDragDeltaDays != null || _activeGroupDragDeltaDays != 0) {
      return;
    }
    if (_selectedSegmentKeys.isNotEmpty) {
      _clearSegmentSelection();
    }
  }

  void _onGroupDragStart() {
    if (!widget.canBatchShiftDates) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Você não tem permissão para mover períodos nesta programação.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
      }
      return;
    }
    setState(() {
      _activeGroupDragDeltaDays = 0;
      _pendingGroupDragDeltaDays = null;
      _groupPartialFailureBanner = null;
    });
  }

  void _onGroupDragUpdate(int deltaDays) {
    if (!widget.canBatchShiftDates) return;
    final clamped = deltaDays.clamp(-365, 365);
    if (_activeGroupDragDeltaDays != clamped) {
      setState(() => _activeGroupDragDeltaDays = clamped);
    }
  }

  void _onGroupDragEnd(int deltaDays) {
    if (!widget.canBatchShiftDates) {
      setState(() {
        _activeGroupDragDeltaDays = 0;
        _pendingGroupDragDeltaDays = null;
      });
      return;
    }
    final clamped = deltaDays.clamp(-365, 365);
    setState(() {
      _activeGroupDragDeltaDays = 0;
      _pendingGroupDragDeltaDays = clamped != 0 ? clamped : null;
    });
  }

  void _cancelGroupDrag() {
    if (_isSavingGroupDrag) return;
    setState(() {
      _activeGroupDragDeltaDays = 0;
      _pendingGroupDragDeltaDays = null;
    });
  }

  String _formatFailureEntry(String taskId, String title, String? detail) {
    final cleanTitle = title.trim().isNotEmpty ? title.trim() : taskId;
    final base = '$cleanTitle ($taskId)';
    return (detail != null && detail.isNotEmpty) ? '$base: $detail' : base;
  }

  Future<void> _confirmGroupDrag() async {
    final rawDelta = _pendingGroupDragDeltaDays;
    final service = widget.taskService;
    if (rawDelta == null ||
        rawDelta == 0 ||
        service == null ||
        _isSavingGroupDrag) {
      return;
    }
    if (!widget.canEdit || !widget.canBatchShiftDates) {
      _cancelGroupDrag();
      return;
    }

    final deltaDays = rawDelta.clamp(-365, 365);

    setState(() {
      _isSavingGroupDrag = true;
      _groupPartialFailureBanner = null;
    });

    final keysByTask = <String, List<GanttSegmentSelectionKey>>{};
    for (final key in _selectedSegmentKeys) {
      keysByTask
          .putIfAbsent(key.taskId, () => <GanttSegmentSelectionKey>[])
          .add(key);
    }

    final visualTasksById = <String, Task>{
      for (final t in widget.tasks) t.id: t,
    };

    final savedTaskIds = <String>[];
    final savedKeysShifted = <GanttSegmentSelectionKey>{};
    final retriableFailedKeys = <GanttSegmentSelectionKey>{};
    final failedReasonsById = <String, String>{};
    var reloadFailed = false;

    try {
      for (final entry in keysByTask.entries) {
        final taskId = entry.key;
        final selectedKeys = entry.value;
        final fallbackTitle = visualTasksById[taskId]?.tarefa ?? taskId;

        Task? currentTask;
        try {
          // (1) Busca sempre a versão mais recente da tarefa no serviço
          currentTask = await service.getTaskById(taskId);
        } catch (e) {
          debugPrint('⚠️ Erro ao buscar versão atual da tarefa $taskId: $e');
          failedReasonsById[taskId] = _formatFailureEntry(
            taskId,
            fallbackTitle,
            'erro ao consultar versão atual',
          );
          continue;
        }

        if (currentTask == null) {
          failedReasonsById[taskId] = _formatFailureEntry(
            taskId,
            fallbackTitle,
            'tarefa não encontrada na versão atual',
          );
          continue;
        }

        // (1) Resolve e valida TODOS os segmentos selecionados antes de editar
        final resolvedIndices = <int>{};
        var missingOrAmbiguous = false;
        for (final k in selectedKeys) {
          final idx = k.resolveSegmentIndex(currentTask);
          if (idx == null || !resolvedIndices.add(idx)) {
            missingOrAmbiguous = true;
            break;
          }
        }
        if (missingOrAmbiguous || resolvedIndices.length != selectedKeys.length) {
          failedReasonsById[taskId] = _formatFailureEntry(
            taskId,
            currentTask.tarefa,
            'período alterado externamente antes da gravação',
          );
          continue;
        }

        final updatedSegments =
            List<GanttSegment>.from(currentTask.ganttSegments);
        for (final idx in resolvedIndices) {
          final seg = updatedSegments[idx];
          updatedSegments[idx] = seg.copyWith(
            dataInicio: TaskDateShiftPlanner.deslocarDataCivil(
              seg.dataInicio,
              deltaDays,
            ),
            dataFim: TaskDateShiftPlanner.deslocarDataCivil(
              seg.dataFim,
              deltaDays,
            ),
          );
        }

        final newTaskStart = updatedSegments
            .map((s) => s.dataInicio)
            .reduce((a, b) => a.isBefore(b) ? a : b);
        final newTaskEnd = updatedSegments
            .map((s) => s.dataFim)
            .reduce((a, b) => a.isAfter(b) ? a : b);

        final updatedTask = currentTask.copyWith(
          ganttSegments: updatedSegments,
          dataInicio: newTaskStart,
          dataFim: newTaskEnd,
          dataAtualizacao: DateTime.now(),
        );

        try {
          final persisted = await service.updateTask(taskId, updatedTask);
          if (persisted != null) {
            savedTaskIds.add(taskId);
            for (final k in selectedKeys) {
              savedKeysShifted.add(k.shiftedByDays(deltaDays));
            }
          } else {
            retriableFailedKeys.addAll(selectedKeys);
            failedReasonsById[taskId] = _formatFailureEntry(
              taskId,
              currentTask.tarefa,
              'gravação recusada',
            );
          }
        } catch (e) {
          debugPrint('⚠️ Erro ao mover períodos em conjunto na tarefa $taskId: $e');
          retriableFailedKeys.addAll(selectedKeys);
          failedReasonsById[taskId] = _formatFailureEntry(
            taskId,
            currentTask.tarefa,
            'erro ao salvar',
          );
        }
      }

      if (savedTaskIds.isNotEmpty) {
        try {
          if (widget.onBatchDatesShifted != null) {
            await widget.onBatchDatesShifted!();
          } else {
            widget.onTasksUpdated?.call();
          }
        } catch (e) {
          debugPrint('⚠️ Erro ao recarregar grade após arraste conjunto: $e');
          reloadFailed = true;
        }
        if (widget.conflictService != null) {
          unawaited(_loadBackendConflicts());
        }
        widget.onConflictsLoaded?.call();
      }
    } finally {
      // (3) Garante saída do estado de gravação mesmo em falha de busca ou recarga
      if (mounted) {
        setState(() {
          _isSavingGroupDrag = false;
          _pendingGroupDragDeltaDays = null;
          _activeGroupDragDeltaDays = 0;
        });
      } else {
        _isSavingGroupDrag = false;
        _pendingGroupDragDeltaDays = null;
        _activeGroupDragDeltaDays = 0;
      }
    }

    if (!mounted) return;

    if (failedReasonsById.isEmpty && savedTaskIds.isNotEmpty) {
      final movedCount = savedKeysShifted.length;
      setState(() {
        _selectedSegmentKeys
          ..clear()
          ..addAll(savedKeysShifted);
        for (final shifted in savedKeysShifted) {
          _frontSegmentByTaskId[shifted.taskId] = shifted;
        }
        if (reloadFailed) {
          _groupPartialFailureBanner =
              '$movedCount período(s) salvo(s) em ${savedTaskIds.length} tarefa(s), mas houve falha ao atualizar a grade. Use Atualizar dados.';
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              reloadFailed
                  ? 'Períodos salvos, mas houve falha ao atualizar a grade.'
                  : '$movedCount período${movedCount == 1 ? '' : 's'} movido${movedCount == 1 ? '' : 's'} com sucesso!',
            ),
            backgroundColor: reloadFailed ? Colors.orange.shade800 : Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
    } else if (savedTaskIds.isNotEmpty && failedReasonsById.isNotEmpty) {
      final failedSummary = failedReasonsById.values.join('; ');
      final validFailedKeys =
          _filterValidVisibleSegmentKeys(retriableFailedKeys);
      _pruneStaleFrontSegments();
      final guidance = validFailedKeys.isNotEmpty
          ? 'confira a tarefa com falha e retome ou selecione novamente os períodos na grade.'
          : 'confira a tarefa com falha e selecione novamente os períodos na grade.';
      final msg =
          'Falha parcial ao mover períodos: ${savedTaskIds.length} tarefa(s) salva(s) e ${failedReasonsById.length} com falha [$failedSummary]. A API atual não garante transação atômica entre tarefas; $guidance';
      setState(() {
        _groupPartialFailureBanner = msg;
        _selectedSegmentKeys
          ..clear()
          ..addAll(validFailedKeys);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 6),
          ),
        );
    } else {
      final failedSummary = failedReasonsById.values.join('; ');
      final validRemainingKeys =
          _filterValidVisibleSegmentKeys(retriableFailedKeys);
      _pruneStaleFrontSegments();
      final msg = failedReasonsById.isNotEmpty
          ? 'Não foi possível mover os períodos selecionados (${failedReasonsById.length} tarefa(s) com falha: $failedSummary). Confira a tarefa com falha e selecione novamente os períodos na grade.'
          : 'Não foi possível mover os períodos selecionados. Tente novamente.';
      setState(() {
        _groupPartialFailureBanner = msg;
        _selectedSegmentKeys
          ..clear()
          ..addAll(validRemainingKeys);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
    }
  }

  Widget _buildGroupSegmentSelectionBar() {
    final tf = context.tfColors;
    final count = _selectedSegmentKeys.length;
    final distinctTasks =
        _selectedSegmentKeys.map((k) => k.taskId).toSet().length;
    final pendingDelta = _pendingGroupDragDeltaDays;
    final activeDelta = _activeGroupDragDeltaDays;
    final deltaToDisplay = pendingDelta ?? activeDelta;
    final deltaText = deltaToDisplay > 0 ? '+$deltaToDisplay' : '$deltaToDisplay';

    return Container(
      key: const ValueKey('gantt-group-segment-selection-bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _groupPartialFailureBanner != null
            ? Colors.orange.withValues(alpha: 0.14)
            : tf.selected,
        border: Border(
          bottom: BorderSide(
            color: _groupPartialFailureBanner != null
                ? Colors.orange.shade700
                : tf.primary.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_groupPartialFailureBanner != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Colors.orange.shade900,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _groupPartialFailureBanner!,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: tf.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  key: const ValueKey('group-drag-dismiss-banner-btn'),
                  onPressed: () =>
                      setState(() => _groupPartialFailureBanner = null),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  child: const Text('Dispensar'),
                ),
              ],
            ),
          if (count > 0)
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(Icons.select_all_rounded, size: 16, color: tf.primary),
                    Text(
                      count == 1
                          ? '1 período selecionado'
                          : '$count períodos selecionados ($distinctTasks ${distinctTasks == 1 ? 'tarefa' : 'tarefas'})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tf.textPrimary,
                      ),
                    ),
                    if (pendingDelta != null)
                      Text(
                        'Deslocamento pendente: $deltaText dia${deltaToDisplay.abs() == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: tf.primary,
                        ),
                      )
                    else if (activeDelta != 0)
                      Text(
                        'Movendo juntos: $deltaText dia${deltaToDisplay.abs() == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: tf.primary,
                        ),
                      )
                    else
                      Text(
                        count == 1
                            ? 'Use Shift, Ctrl ou Cmd + clique em outras barras para mover em conjunto · Esc para limpar'
                            : 'Arraste qualquer barra selecionada pelo centro para mover juntas · Esc para limpar',
                        style: TextStyle(fontSize: 11, color: tf.textSecondary),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (pendingDelta != null) ...[
                      ElevatedButton(
                        key: const ValueKey('group-drag-confirm-btn'),
                        onPressed:
                            _isSavingGroupDrag ? null : _confirmGroupDrag,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tf.primary,
                          foregroundColor: tf.primaryForeground,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        child: Text(
                          _isSavingGroupDrag ? 'Salvando...' : 'Salvar',
                        ),
                      ),
                      OutlinedButton(
                        key: const ValueKey('group-drag-cancel-btn'),
                        onPressed:
                            _isSavingGroupDrag ? null : _cancelGroupDrag,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ],
                    OutlinedButton(
                      key: const ValueKey('group-select-clear-btn'),
                      onPressed:
                          _isSavingGroupDrag ? null : _clearSegmentSelection,
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Limpar seleção'),
                    ),
                  ],
                ),
              ],
            ),
          if (count > 0)
            Builder(
              builder: (context) {
                final overlapGroups = _selectedOverlappingGroups();
                if (overlapGroups.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.layers, size: 14, color: tf.primary),
                      Text(
                        'Sobreposição (clique para trazer à frente):',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tf.textSecondary,
                        ),
                      ),
                      for (final group in overlapGroups)
                        for (final itemKey in group.keys)
                          Builder(
                            builder: (context) {
                              final isFront =
                                  _frontSegmentByTaskId[group.task.id] == itemKey;
                              final isSel = _selectedSegmentKeys.contains(itemKey);
                              final suffix = itemKey.occurrenceIndex == 0
                                  ? ''
                                  : '_${itemKey.occurrenceIndex}';
                              return ActionChip(
                                key: ValueKey(
                                  'gantt-overlap-chip-${group.task.id}-${itemKey.label}$suffix',
                                ),
                                visualDensity: VisualDensity.compact,
                                avatar: Icon(
                                  isFront
                                      ? Icons.visibility
                                      : (isSel
                                          ? Icons.check_circle
                                          : Icons.layers_outlined),
                                  size: 14,
                                  color: isFront ? tf.primary : tf.textSecondary,
                                ),
                                label: Text(
                                  '${itemKey.label}${isSel ? ' (selecionado)' : ''}${isFront ? ' · frente' : ''}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isFront
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: tf.textPrimary,
                                  ),
                                ),
                                backgroundColor: isFront
                                    ? tf.primary.withValues(alpha: 0.16)
                                    : tf.surfaceElevated,
                                side: BorderSide(
                                  color: isFront ? tf.primary : tf.borderDefault,
                                ),
                                onPressed: () => _bringSegmentToFront(itemKey),
                              );
                            },
                          ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // =========================================================================
  // ADD-01 — Divisão redimensionável Tabela | Gantt
  // =========================================================================

  bool _splitEnabled(bool isMobile) => !isMobile;

  void _onTableHorizScroll() {
    if (!_tableBottomHorizController.hasClients) return;
    final offset = _tableBottomHorizController.offset;
    _tableHOffset.value = offset;
    if (_tableHeaderHorizController.hasClients) {
      _tableHeaderHorizController.jumpTo(
        offset.clamp(0.0, _tableHeaderHorizController.position.maxScrollExtent),
      );
    }
  }

  /// Rolagem horizontal das colunas com trackpad ou Shift + roda do mouse.
  void _onTablePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_tableBottomHorizController.hasClients) return;
    final dx = event.scrollDelta.dx != 0
        ? event.scrollDelta.dx
        : (HardwareKeyboard.instance.isShiftPressed ? event.scrollDelta.dy : 0.0);
    if (dx == 0) return;
    final pos = _tableBottomHorizController.position;
    _tableBottomHorizController.jumpTo(
      (pos.pixels + dx).clamp(0.0, pos.maxScrollExtent),
    );
  }

  /// Aplica nova largura (arraste, maximizar ou restaurar) e salva a preferência.
  void _commitSplit(double? preferred) {
    setState(() => _splitPreferred = preferred);
    ActivitySplitLayout.savePreferred(preferred);
    // Reajusta a rolagem horizontal das colunas ao novo espaço visível.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tableBottomHorizController.hasClients) {
        _tableHOffset.value = 0;
        if (_tableHeaderHorizController.hasClients) _tableHeaderHorizController.jumpTo(0);
        return;
      }
      final pos = _tableBottomHorizController.position;
      _tableBottomHorizController.jumpTo(pos.pixels.clamp(0.0, pos.maxScrollExtent));
      _onTableHorizScroll();
    });
  }

  /// Envolve o conteúdo (largura total das colunas) numa janela com a
  /// largura visível da tabela, deslocada conforme a rolagem horizontal.
  Widget _tablePane(bool isMobile, Widget fullWidthChild) {
    if (!_splitEnabled(isMobile)) return fullWidthChild;
    final full = _calcTableWidth(isMobile);
    if (_tableViewportWidth >= full - 0.5) {
      return SizedBox(width: _tableViewportWidth, child: Align(alignment: Alignment.topLeft, child: fullWidthChild));
    }
    return Listener(
      onPointerSignal: _onTablePointerSignal,
      child: SizedBox(
        width: _tableViewportWidth,
        child: ClipRect(
          child: ValueListenableBuilder<double>(
            valueListenable: _tableHOffset,
            child: fullWidthChild,
            builder: (_, offset, child) => OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: full,
              maxWidth: full,
              child: Transform.translate(offset: Offset(-offset, 0), child: child),
            ),
          ),
        ),
      ),
    );
  }

  /// Divisor arrastável + comandos compactos (maximizar Gantt, restaurar,
  /// maximizar tabela). Durante o arraste só a linha-guia se move; a nova
  /// largura é aplicada ao soltar (sem re-layout do Gantt a cada quadro).
  List<Widget> _buildSplitOverlay(bool isMobile) {
    if (!_splitEnabled(isMobile)) return const [];
    final full = _calcTableWidth(isMobile);
    final minW = ActivitySplitLayout.minTable;
    final maxW = ActivitySplitLayout.maxTableWidth(available: _splitAvailable, fullTable: full);
    final x = _tableViewportWidth;
    return [
      Positioned(
        left: x - 5,
        top: 0,
        bottom: 0,
        width: 11,
        child: _SplitDividerHandle(
          onDragStart: () => _splitDragX.value = x,
          onDragUpdate: (dx) {
            final cur = _splitDragX.value ?? x;
            _splitDragX.value = (cur + dx).clamp(minW, maxW);
          },
          onDragEnd: () {
            final v = _splitDragX.value;
            _splitDragX.value = null;
            if (v != null) _commitSplit(v);
          },
          onDoubleTap: () => _commitSplit(null),
        ),
      ),
      ValueListenableBuilder<double?>(
        valueListenable: _splitDragX,
        builder: (context, dragX, _) {
          if (dragX == null) return const SizedBox.shrink();
          final barColor = ThemeService.getBarBackgroundColorSync(ThemeProvider().currentTheme);
          return Positioned(
            left: dragX - 1,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(width: 2, color: barColor),
                  Container(
                    margin: const EdgeInsets.only(left: 6, top: 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: barColor, borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      'Tabela ${dragX.round()} px · Gantt ${(_splitAvailable - dragX).round()} px',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      Positioned(
        left: x + 6,
        top: (Responsive.kActivitiesHeaderTopHeight - 20) / 2,
        child: _SplitQuickActions(
          key: const ValueKey('gantt-split-quick-actions'),
          canShrink: x > minW + 1,
          canGrow: x < maxW - 1,
          isCustom: _splitPreferred != null,
          onMaximizeGantt: () => _commitSplit(minW),
          onRestore: () => _commitSplit(null),
          onMaximizeTable: () => _commitSplit(maxW),
          fitMode: _ganttFitMode,
          onFitModeChanged: (mode) {
            setState(() => _ganttFitMode = mode);
            SharedPreferences.getInstance().then((p) => p.setString(_ganttFitPrefsKey, mode));
          },
        ),
      ),
    ];
  }

  // =========================================================================
  // Scroll
  // =========================================================================

  void _syncGanttHorizScroll() {
    if (_isHorizScrolling || !_ganttHorizController.hasClients) return;
    final offset = _ganttHorizController.offset;

    _isHorizScrolling = true;
    try {
      if (_ganttHeaderHorizController.hasClients && (_ganttHeaderHorizController.offset - offset).abs() > 1.0) {
        _ganttHeaderHorizController.jumpTo(
          offset.clamp(0.0, _ganttHeaderHorizController.position.maxScrollExtent),
        );
      }
      for (var ctrl in _rowScrollControllers) {
        if (ctrl.hasClients && (ctrl.offset - offset).abs() > 1.0) {
          ctrl.jumpTo(offset.clamp(0.0, ctrl.position.maxScrollExtent));
        }
      }
      if (_ganttBottomHorizController.hasClients && (_ganttBottomHorizController.offset - offset).abs() > 1.0) {
        _ganttBottomHorizController.jumpTo(
          offset.clamp(0.0, _ganttBottomHorizController.position.maxScrollExtent),
        );
      }
    } catch (_) {
    } finally {
      _isHorizScrolling = false;
    }
  }

  ScrollController _getRowController(int index) {
    while (_rowScrollControllers.length <= index) {
      final ctrl = ScrollController();
      ctrl.addListener(() {
        if (_isHorizScrolling || !ctrl.hasClients) return;
        final offset = ctrl.offset;
        if (_ganttHorizController.hasClients && (_ganttHorizController.offset - offset).abs() > 1.0) {
          _ganttHorizController.jumpTo(
            offset.clamp(0.0, _ganttHorizController.position.maxScrollExtent),
          );
        }
      });
      _rowScrollControllers.add(ctrl);
    }
    return _rowScrollControllers[index];
  }

  // =========================================================================
  // Carregamento de dados
  // =========================================================================

  void _startEmptyTimer() {
    _emptyTimer?.cancel();
    _showEmptyMessage = false;
    _emptyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && widget.tasks.isEmpty && !widget.isLoading) {
        setState(() => _showEmptyMessage = true);
      }
    });
  }

  Future<void> _loadStatus() async {
    if (!mounted) return;
    try {
      final list = await _statusService.getAllStatus();
      if (mounted) {
        setState(() {
          _statusMap = {for (var s in list) s.codigo: s};
        });
      }
    } catch (e) {
      debugPrint('ActivityGanttView: erro ao carregar status: $e');
    }
  }

  Future<void> _loadTiposAtividade() async {
    try {
      final list = await _tipoAtividadeService.getTiposAtividadeAtivos();
      if (mounted) {
        setState(() {
          _tipoAtividadeMap = {for (var t in list) t.codigo: t};
        });
      }
    } catch (e) {
      debugPrint('ActivityGanttView: erro ao carregar tipos: $e');
    }
  }

  Future<void> _loadFeriados() async {
    try {
      final map = await _feriadoService.getFeriadosMapByDateRange(
        _displayStartDate,
        _displayEndDate,
      );
      if (mounted) {
        setState(() {
          _feriadosMap = map;
          _staticFeriadosMap = Map.from(map);
        });
      }
    } catch (e) {
      debugPrint('ActivityGanttView: erro ao carregar feriados: $e');
    }
  }

  Future<void> _loadAllSubtasks({bool forceReload = false}) async {
    if (widget.taskService == null) return;
    if (!forceReload && !_allSubtasksExpanded && _expandedTasks.isEmpty) return;

    final tasksToLoad = widget.tasks
        .where((t) => t.parentId == null && (forceReload || _allSubtasksExpanded || _expandedTasks.contains(t.id)))
        .where((t) => forceReload || !_loadedSubtasks.containsKey(t.id))
        .toList();

    if (tasksToLoad.isEmpty) return;

    final Map<String, List<Task>> newSubtasks = {};
    final Set<String> newExpanded = {};

    for (var task in tasksToLoad) {
      try {
        final subtasks = await widget.taskService!.getSubtasks(task.id);
        if (subtasks.isNotEmpty) {
          newSubtasks[task.id] = subtasks;
          if (_allSubtasksExpanded) newExpanded.add(task.id);
        }
      } catch (e) {
        debugPrint('ActivityGanttView: erro subtarefas ${task.id}: $e');
      }
    }

    if (mounted && newSubtasks.isNotEmpty) {
      setState(() {
        _loadedSubtasks.addAll(newSubtasks);
        _expandedTasks.addAll(newExpanded);
      });
    }
  }

  Future<void> _loadCounts() async {
    if (widget.tasks.isEmpty || !mounted) return;
    if (widget.apoioController != null &&
        TaskTableColumnService.instance.visibleColumns.contains(
          TaskTableColumn.apoios,
        )) {
      final taskIds = widget.tasks.map((t) => t.id).toList();
      widget.apoioController!.registrarTasksConhecidas(widget.tasks);
      unawaited(widget.apoioController!.carregarResumosEmLote(taskIds));
    }
    try {
      final ids = widget.tasks.map((t) => t.id).toList();
      final results = await Future.wait([
        _chatService.contarMensagensPorTarefas(ids).catchError((_) => <String, int>{}),
        _anexoService.contarAnexosPorTarefas(ids).catchError((_) => <String, int>{}),
        _notaSAPService.contarNotasPorTarefas(ids).catchError((_) => <String, int>{}),
        _ordemService.contarOrdensPorTarefas(ids).catchError((_) => <String, int>{}),
        _atService.contarATsPorTarefas(ids).catchError((_) => <String, int>{}),
        _siService.contarSIsPorTarefas(ids).catchError((_) => <String, int>{}),
        _frotaService.contarFrotasPorTarefas(ids).catchError((_) => <String, int>{}),
        widget.taskService != null
            ? widget.taskService!
                  .getEncerramentoSapPorTarefas(ids)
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
              )),
        _notaSAPService.obterMenorToleranciaPorTarefas(ids).catchError((_) => <String, DateTime>{}),
        _ordemService.obterMenorToleranciaPorTarefas(ids).catchError((_) => <String, DateTime>{}),
      ]);

      final enc = results[7];
      final notasNaoEnc = Map<String, int>.from((enc as dynamic).notasNaoEncerradas as Map);
      final ordensNaoEnc = Map<String, int>.from((enc as dynamic).ordensNaoEncerradas as Map);
      final atsNaoEnc = Map<String, int>.from((enc as dynamic).atsNaoEncerradas as Map);

      final frotasCountMap = results[6] as Map<String, int>;
      final frotasNomesMap = <String, String>{};
      for (var task in widget.tasks) {
        final fromPeriods = task.frotaPeriods
            .map((p) => p.frotaNome.trim())
            .where((n) => n.isNotEmpty && n != '-N/A-')
            .toSet()
            .join(', ');
        if (fromPeriods.isNotEmpty) {
          frotasNomesMap[task.id] = fromPeriods;
        } else if (task.frota.isNotEmpty && task.frota != '-N/A-') {
          frotasNomesMap[task.id] = task.frota;
        }
      }

      if (mounted) {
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
      }
    } catch (e) {
      debugPrint('ActivityGanttView: erro ao carregar contagens: $e');
    }
  }

  Future<void> _loadBackendConflicts({bool forceRefresh = false}) async {
    PerformanceMonitor.start('Gantt.loadBackendConflicts');
    final cs = widget.conflictService;
    if (!mounted || cs == null) {
      PerformanceMonitor.stop('Gantt.loadBackendConflicts');
      return;
    }

    if (forceRefresh) {
      cs.invalidateCache();
      _lastTasksSignature = null;
    }

    // Gerar uma assinatura das tarefas atuais para evitar recargas inúteis
    final currentSignature = widget.tasks.map((t) => t.id).join(',');
    if (!forceRefresh &&
        _lastFetchStart == widget.startDate && 
        _lastFetchEnd == widget.endDate && 
        _lastTasksSignature == currentSignature &&
        _useBackendConflicts) {
      return; // Já temos os dados para este cenário
    }

    if (_isFetchingConflicts) return; // Já existe uma busca em curso

    setState(() => _isFetchingConflicts = true);
    
    try {
      final start = widget.startDate;
      final end = widget.endDate;

      // Coletar os IDs de executores e frotas presentes nas tarefas visíveis
      final executorIds = <String>{};
      final frotaIds = <String>{};
      final allTasksForIds = <Task>[
        ...widget.tasks,
        ..._loadedSubtasks.values.expand((l) => l),
      ];
      for (final t in allTasksForIds) {
        for (final id in t.executorIds) {
          if (_uuidRegex.hasMatch(id.trim())) {
            executorIds.add(id.trim());
          }
        }
        for (final ep in t.executorPeriods) {
          if (_uuidRegex.hasMatch(ep.executorId.trim())) {
            executorIds.add(ep.executorId.trim());
          }
        }
        // Se o campo executor (nome) por acaso for um UUID, também incluímos
        if (t.executor.isNotEmpty && _uuidRegex.hasMatch(t.executor.trim())) {
          executorIds.add(t.executor.trim());
        }
        frotaIds.addAll(t.frotaIds);
      }

      // 1. Verificar disponibilidade em paralelo
      final availability = await Future.wait([
        cs.isBackendAvailable(),
        cs.isFleetConflictBackendAvailable(),
      ]);
      final ok = availability[0];
      final fleetOk = availability[1];

      final execIdList = executorIds.isNotEmpty ? executorIds.toList() : null;

      // 2. Buscar dados em paralelo para todo o período (filtrando por executorIds para não truncar em 1000 linhas)
      final results = await Future.wait([
        ok ? cs.getConflictsForRange(start, end, executorIds: execIdList) : Future.value(<String, ConflictInfo>{}),
        ok ? cs.getExecutionEventsForRange(start, end, executorIds: execIdList) : Future.value(<String, List<ExecutionEventFromBackend>>{}),
        fleetOk ? cs.getFleetConflictsForRange(start, end) : Future.value(<String, ConflictInfo>{}),
        fleetOk ? cs.getFleetExecutionEventsForRange(start, end) : Future.value(<String, List<FleetExecutionEventFromBackend>>{}),
        cs.getActiveAcceptances(),
      ]);

      if (!mounted) return;

      setState(() {
        _conflictMapFromBackend      = results[0] as Map<String, ConflictInfo>?;
        _eventsByDayFromBackend      = results[1] as Map<String, List<ExecutionEventFromBackend>>?;
        _conflictMapFrotaFromBackend = results[2] as Map<String, ConflictInfo>?;
        _fleetEventsByDayFromBackend = results[3] as Map<String, List<FleetExecutionEventFromBackend>>?;
        _acceptedConflicts           = results[4] as List<ConflictAcceptance>;
        _useBackendConflicts         = ok;
        _useFleetConflictBackend     = fleetOk;
        _conflictsVersion++;
        
        _lastFetchStart = start;
        _lastFetchEnd = end;
        _lastTasksSignature = currentSignature;

        // Otimização: Preencher o Set de dias com conflito apenas para tarefas visíveis (tarefas e subtarefas)
        _daysWithConflicts.clear();
        if (_conflictMapFromBackend != null && widget.tasks.isNotEmpty) {
          // Criar um mapa rápido de quais dias cada executor tem tarefas visíveis
          final Map<String, Set<String>> visibleDaysByExecutor = {};
          final allVisibleTasks = <Task>[
            ...widget.tasks,
            ..._loadedSubtasks.values.expand((list) => list),
          ];
          for (final t in allVisibleTasks) {
            final ids = _getExecutorIdsForTask(t);
            if (t.ganttSegments.isEmpty) {
              DateTime cur = DateTime(t.dataInicio.year, t.dataInicio.month, t.dataInicio.day);
              final taskEnd = DateTime(t.dataFim.year, t.dataFim.month, t.dataFim.day);
              while (!cur.isAfter(taskEnd)) {
                final dayKey = '${cur.year}-${cur.month.toString().padLeft(2, '0')}-${cur.day.toString().padLeft(2, '0')}';
                for (final id in ids) {
                  visibleDaysByExecutor.putIfAbsent(id.toLowerCase(), () => {}).add(dayKey);
                }
                cur = cur.add(const Duration(days: 1));
              }
            } else {
              for (final segment in t.ganttSegments) {
                final isDeslocamento = (segment.tipoPeriodo ?? '').toUpperCase() == 'DESLOCAMENTO';
                if (isDeslocamento) {
                  final days = [
                    segment.dataInicio,
                    if (segment.dataFim.isAfter(segment.dataInicio)) segment.dataFim,
                  ];
                  for (final d in days) {
                    final dayKey = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                    for (final id in ids) {
                      visibleDaysByExecutor.putIfAbsent(id.toLowerCase(), () => {}).add(dayKey);
                    }
                  }
                } else {
                  DateTime cur = DateTime(segment.dataInicio.year, segment.dataInicio.month, segment.dataInicio.day);
                  final segEnd = DateTime(segment.dataFim.year, segment.dataFim.month, segment.dataFim.day);
                  while (!cur.isAfter(segEnd)) {
                    final dayKey = '${cur.year}-${cur.month.toString().padLeft(2, '0')}-${cur.day.toString().padLeft(2, '0')}';
                    for (final id in ids) {
                      visibleDaysByExecutor.putIfAbsent(id.toLowerCase(), () => {}).add(dayKey);
                    }
                    cur = cur.add(const Duration(days: 1));
                  }
                }
              }
            }
          }

          if (_eventsByDayFromBackend != null) {
            final visibleExecDays = <String, Set<String>>{};
            for (final entry in visibleDaysByExecutor.entries) {
              for (final dk in entry.value) {
                visibleExecDays.putIfAbsent(dk, () => <String>{}).add(entry.key);
              }
            }
            for (final dayEntry in visibleExecDays.entries) {
              final dateKey = dayEntry.key;
              final execsVisibleNoDia = dayEntry.value;
              final dayEvents = _eventsByDayFromBackend![dateKey] ?? const [];
              if (dayEvents.length < 2) continue;

              final byExec = <String, List<ExecutionEventFromBackend>>{};
              for (final ev in dayEvents) {
                final ek = ev.executorId.trim().toLowerCase();
                if (ek.isEmpty || !execsVisibleNoDia.contains(ek)) continue;
                byExec.putIfAbsent(ek, () => []).add(ev);
              }

              bool dayHasUnacceptedConflict = false;
              for (final group in byExec.values) {
                if (group.length < 2) continue;
                for (int i = 0; i < group.length && !dayHasUnacceptedConflict; i++) {
                  for (int j = i + 1; j < group.length; j++) {
                    final ev1 = group[i];
                    final ev2 = group[j];
                    if (ev1.taskId == ev2.taskId) continue;
                    if (ev1.locationKey.trim().isEmpty || ev2.locationKey.trim().isEmpty) continue;
                    if (ConflictDetection.sameLocation(ev1.locationKey, ev2.locationKey)) continue;
                    if (ConflictService.isPairAccepted(
                      _acceptedConflicts,
                      resourceType: 'EXECUTOR',
                      resourceId: ev1.executorId,
                      taskA: ev1.taskId,
                      taskB: ev2.taskId,
                    )) {
                      continue;
                    }
                    dayHasUnacceptedConflict = true;
                    break;
                  }
                }
                if (dayHasUnacceptedConflict) break;
              }
              if (dayHasUnacceptedConflict) {
                _daysWithConflicts.add(dateKey);
              }
            }
          } else {
            for (var entry in _conflictMapFromBackend!.entries) {
              if (entry.value.hasConflict) {
                final lastUnderscore = entry.key.lastIndexOf('_');
                if (lastUnderscore != -1) {
                  final execId = entry.key.substring(0, lastUnderscore).toLowerCase();
                  final dateKey = entry.key.substring(lastUnderscore + 1);
                  
                  // Só adiciona se o executor tem uma tarefa VISÍVEL neste dia
                  if (visibleDaysByExecutor[execId]?.contains(dateKey) ?? false) {
                    _daysWithConflicts.add(dateKey);
                  }
                }
              }
            }
          }
          _staticConflictMapFromBackend = _conflictMapFromBackend;
          _staticEventsByDayFromBackend = _eventsByDayFromBackend;
          _staticConflictMapFrotaFromBackend = _conflictMapFrotaFromBackend;
          _staticFleetEventsByDayFromBackend = _fleetEventsByDayFromBackend;
          _staticDaysWithConflicts = Set.from(_daysWithConflicts);
        }
      });
      _conflictsVersionNotifier.value = _conflictsVersion;
      PerformanceMonitor.stop('Gantt.loadBackendConflicts');
    } catch (e) {
      debugPrint('Erro ao carregar conflitos do backend: $e');
      PerformanceMonitor.stop('Gantt.loadBackendConflicts');
    } finally {
      if (mounted) {
        setState(() => _isFetchingConflicts = false);
      }
    }
  }

  // =========================================================================
  // Lista hierárquica (única fonte de verdade)
  // =========================================================================

  List<Task> _buildHierarchicalTasks() {
    final List<Task> result = [];
    
    Set<String>? finalFilterIds;
    Set<String>? contextParentIds;
    if (widget.conflictFilterTaskIds != null) {
      finalFilterIds = Set<String>.from(widget.conflictFilterTaskIds!);
      contextParentIds = <String>{};
      // Separar conflictTaskIds (semântico) de contextParentIds (apenas estrutura de renderização - Itens 13-16)
      for (final t in widget.tasks) {
        if (widget.conflictFilterTaskIds!.contains(t.id) && t.parentId != null) {
          contextParentIds.add(t.parentId!);
        }
      }
      for (final sublist in _loadedSubtasks.values) {
        for (final sub in sublist) {
          if (widget.conflictFilterTaskIds!.contains(sub.id) && sub.parentId != null) {
            contextParentIds.add(sub.parentId!);
          }
        }
      }
    }
    
    final sourceTasks = finalFilterIds != null 
        ? widget.tasks.where((t) => finalFilterIds!.contains(t.id) || contextParentIds!.contains(t.id)).toList()
        : widget.tasks;
        
    final mainTasks = sourceTasks.where((t) => t.parentId == null).toList();

    for (final main in mainTasks) {
      result.add(main);
      
      // Auto-expansão transitória de tarefas no filtro de conflitos (Itens 17, 18, 19, 20):
      // Garante que se main for pai de subtarefa conflitante ou tarefa conflitante com linhas de executores,
      // fique aberto na tela sem alterar permanentemente _expandedTasks do usuário.
      final hasConflictActive = finalFilterIds != null &&
          (finalFilterIds.contains(main.id) || (contextParentIds != null && contextParentIds.contains(main.id)));
      final isExpanded = _expandedTasks.contains(main.id) || hasConflictActive;

      if (isExpanded && _loadedSubtasks.containsKey(main.id)) {
        final subs = _loadedSubtasks[main.id]!;
        if (finalFilterIds != null) {
          result.addAll(subs.where((s) => finalFilterIds!.contains(s.id)));
        } else {
          result.addAll(subs);
        }
      }

      if (isExpanded) {
        if (main.executorPeriods.isNotEmpty) {
          // Agrupar executores que possuem o mesmo período
          final Map<String, List<ExecutorPeriod>> groupedExecutors = {};
          final Map<String, ({DateTime minDate, DateTime maxDate})> groupDates = {};

          for (var ep in main.executorPeriods) {
            DateTime? minDate, maxDate;
            for (var p in ep.periods) {
              if (minDate == null || p.dataInicio.isBefore(minDate)) minDate = p.dataInicio;
              if (maxDate == null || p.dataFim.isAfter(maxDate)) maxDate = p.dataFim;
            }
            minDate ??= main.dataInicio;
            maxDate ??= main.dataFim;

            final periodKey =
                '${minDate.year}-${minDate.month.toString().padLeft(2, '0')}-${minDate.day.toString().padLeft(2, '0')}_'
                '${maxDate.year}-${maxDate.month.toString().padLeft(2, '0')}-${maxDate.day.toString().padLeft(2, '0')}';

            groupedExecutors.putIfAbsent(periodKey, () => []).add(ep);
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

            result.add(Task(
              id: '${main.id}_executor_${group.first.executorId}_${dates.minDate.millisecondsSinceEpoch}',
              parentId: main.id,
              statusId: main.statusId,
              regionalId: main.regionalId,
              divisaoId: main.divisaoId,
              segmentoId: main.segmentoId,
              localIds: main.localIds,
              executorIds: executorIds,
              equipeIds: main.equipeIds,
              frotaIds: main.frotaIds,
              localId: main.localId,
              equipeId: main.equipeId,
              status: main.status,
              statusNome: main.statusNome,
              regional: main.regional,
              divisao: main.divisao,
              locais: main.locais,
              tipo: main.tipo,
              ordem: main.ordem,
              tarefa: nomesJuntos,
              executores: executorNomes,
              equipes: main.equipes,
              executor: nomesJuntos,
              frota: main.frota,
              coordenador: main.coordenador,
              si: main.si,
              dataInicio: dates.minDate,
              dataFim: dates.maxDate,
              ganttSegments: combinedSegments,
              executorPeriods: const [],
              frotaPeriods: const [],
              observacoes: main.observacoes,
              horasPrevistas: main.horasPrevistas,
              horasExecutadas: main.horasExecutadas,
              prioridade: main.prioridade,
            ));
          }
        }

        if (main.frotaPeriods.isNotEmpty) {
          // Agrupar frotas que possuem o mesmo período
          final Map<String, List<FrotaPeriod>> groupedFrota = {};
          final Map<String, ({DateTime minDate, DateTime maxDate})> groupDates = {};

          for (var fp in main.frotaPeriods) {
            DateTime? minDate, maxDate;
            for (var p in fp.periods) {
              if (minDate == null || p.dataInicio.isBefore(minDate)) minDate = p.dataInicio;
              if (maxDate == null || p.dataFim.isAfter(maxDate)) maxDate = p.dataFim;
            }
            minDate ??= main.dataInicio;
            maxDate ??= main.dataFim;

            final periodKey =
                '${minDate.year}-${minDate.month.toString().padLeft(2, '0')}-${minDate.day.toString().padLeft(2, '0')}_'
                '${maxDate.year}-${maxDate.month.toString().padLeft(2, '0')}-${maxDate.day.toString().padLeft(2, '0')}';

            groupedFrota.putIfAbsent(periodKey, () => []).add(fp);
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

            result.add(Task(
              id: '${main.id}_frota_${group.first.frotaId}_${dates.minDate.millisecondsSinceEpoch}',
              parentId: main.id,
              statusId: main.statusId,
              regionalId: main.regionalId,
              divisaoId: main.divisaoId,
              segmentoId: main.segmentoId,
              localIds: main.localIds,
              executorIds: main.executorIds,
              equipeIds: main.equipeIds,
              frotaIds: frotaIds,
              localId: main.localId,
              equipeId: main.equipeId,
              status: main.status,
              statusNome: main.statusNome,
              regional: main.regional,
              divisao: main.divisao,
              locais: main.locais,
              tipo: main.tipo,
              ordem: main.ordem,
              tarefa: veiculosJuntos,
              executores: main.executores,
              equipes: main.equipes,
              executor: main.executor,
              frota: veiculosJuntos,
              coordenador: main.coordenador,
              si: main.si,
              dataInicio: dates.minDate,
              dataFim: dates.maxDate,
              ganttSegments: combinedSegments,
              executorPeriods: const [],
              frotaPeriods: const [],
              observacoes: main.observacoes,
              horasPrevistas: main.horasPrevistas,
              horasExecutadas: main.horasExecutadas,
              prioridade: main.prioridade,
            ));
          }
        }
      }
    }
    return result;
  }

  // =========================================================================
  // Helpers de Gantt (período, offset, largura de barra)
  // =========================================================================

  List<GanttPeriod> _getPeriods() {
    final scale = widget.scale == GanttScale.hourly ? GanttScale.daily : widget.scale;
    switch (scale) {
      case GanttScale.daily:
        return _getDaysAsPeriods(widget.startDate, widget.endDate);
      case GanttScale.weekly:
      case GanttScale.biweekly:
      case GanttScale.monthly:
      case GanttScale.quarterly:
      case GanttScale.semiAnnual:
        return _getPeriodsInRange(widget.startDate, widget.endDate, scale);
      default:
        return _getDaysAsPeriods(widget.startDate, widget.endDate);
    }
  }

  List<GanttPeriod> _getDaysAsPeriods(DateTime start, DateTime end) {
    final result = <GanttPeriod>[];
    var cur = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cur.isAfter(last)) {
      final month = _getMonthAbbr(cur.month);
      // end deve ser cur + 1 dia (exclusivo), igual à convenção do gantt_chart.dart.
      // Isso garante que o GanttSegmentWidget filtre corretamente todos os dias,
      // incluindo o último dia do segmento, evitando célula em branco no fim.
      final nextDay = cur.add(const Duration(days: 1));
      result.add(GanttPeriod(
        start: cur,
        end: nextDay,
        label: '${cur.day}',
        groupLabel: '$month/${cur.year}',
      ));
      cur = nextDay;
    }
    return result;
  }

  List<GanttPeriod> _getPeriodsInRange(DateTime start, DateTime end, GanttScale scale) {
    final result = <GanttPeriod>[];
    var cur = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cur.isAfter(last)) {
      final periodEnd = _getPeriodEnd(cur, scale);
      final label = _getPeriodLabel(cur, scale);
      final group = _getPeriodGroup(cur, scale);
      result.add(GanttPeriod(start: cur, end: periodEnd, label: label, groupLabel: group));
      cur = periodEnd.add(const Duration(days: 1));
    }
    return result;
  }

  DateTime _getPeriodEnd(DateTime start, GanttScale scale) {
    switch (scale) {
      case GanttScale.weekly:
        return start.add(const Duration(days: 6));
      case GanttScale.biweekly:
        return start.add(const Duration(days: 13));
      case GanttScale.monthly:
        return DateTime(start.year, start.month + 1, 0);
      case GanttScale.quarterly:
        final endMonth = ((start.month - 1) ~/ 3 + 1) * 3;
        return DateTime(start.year, endMonth + 1, 0);
      case GanttScale.semiAnnual:
        final endMonth = start.month <= 6 ? 6 : 12;
        return DateTime(start.year, endMonth + 1, 0);
      default:
        return start;
    }
  }

  String _getPeriodLabel(DateTime date, GanttScale scale) {
    switch (scale) {
      case GanttScale.weekly:
        return 'S${_weekOfYear(date)}';
      case GanttScale.biweekly:
        return 'Q${((date.day - 1) ~/ 14) + 1}';
      case GanttScale.monthly:
        return _getMonthAbbr(date.month);
      case GanttScale.quarterly:
        return 'T${((date.month - 1) ~/ 3) + 1}';
      case GanttScale.semiAnnual:
        return date.month <= 6 ? '1S' : '2S';
      case GanttScale.daily:
      default:
        return date.day.toString().padLeft(2, '0');
    }
  }

  String _getPeriodGroup(DateTime date, GanttScale scale) {
    switch (scale) {
      case GanttScale.weekly:
      case GanttScale.biweekly:
        return '${_getMonthAbbr(date.month)}/${date.year}';
      case GanttScale.monthly:
        return '${date.year}';
      case GanttScale.quarterly:
      case GanttScale.semiAnnual:
        return '${date.year}';
      default:
        return '${_getMonthAbbr(date.month)}/${date.year}';
    }
  }

  int _weekOfYear(DateTime date) {
    final startOfYear = DateTime(date.year, 1, 1);
    return ((date.difference(startOfYear).inDays) / 7).ceil() + 1;
  }

  String _getMonthAbbr(int month) {
    const abbrs = ['', 'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    return month >= 1 && month <= 12 ? abbrs[month] : '';
  }

  double _calcPeriodWidth(List<GanttPeriod> periods, double ganttWidth) {
    final scale = widget.scale == GanttScale.hourly ? GanttScale.daily : widget.scale;
    const min = 20.0, max = 80.0;
    final desired = switch (scale) {
      GanttScale.hourly => 24.0,
      GanttScale.daily => 30.0,
      GanttScale.weekly => 12.0,
      GanttScale.biweekly => 6.0,
      GanttScale.monthly => 12.0,
      GanttScale.quarterly => 4.0,
      GanttScale.semiAnnual => 2.0,
    };
    return periods.isEmpty ? 40.0 : ((ganttWidth / desired) * 0.7).clamp(min, max);
  }

  double _getDateOffsetFromPeriods(DateTime date, List<GanttPeriod> periods, double periodWidth) {
    final normalized = DateTime(date.year, date.month, date.day);
    for (int i = 0; i < periods.length; i++) {
      final ps = DateTime(periods[i].start.year, periods[i].start.month, periods[i].start.day);
      final pe = DateTime(periods[i].end.year, periods[i].end.month, periods[i].end.day);
      // pe é exclusivo (start + 1 dia): interval [ps, pe) → ps <= normalized < pe
      if (!normalized.isBefore(ps) && normalized.isBefore(pe)) {
        return i * periodWidth;
      }
    }
    return -1;
  }

  double _getBarWidthForRange(DateTime start, DateTime end, List<GanttPeriod> periods, double periodWidth) {
    int count = 0;
    // Converter end inclusive → end exclusivo para comparação uniforme com pe exclusivo
    final endExclusive = end.add(const Duration(days: 1));
    for (var p in periods) {
      final ps = DateTime(p.start.year, p.start.month, p.start.day);
      final pe = DateTime(p.end.year, p.end.month, p.end.day);
      // Sobreposição de intervalos semi-abertos [ps,pe) e [start, endExclusive):
      // ps < endExclusive  AND  pe > start
      if (ps.isBefore(endExclusive) && pe.isAfter(start)) count++;
    }

    return count * periodWidth;
  }

  double _getTodayOffset(List<GanttPeriod> periods, double periodWidth) {
    final today = DateTime.now();
    return _getDateOffsetFromPeriods(today, periods, periodWidth);
  }

  bool _isWeekend(DateTime date) => date.weekday == 6 || date.weekday == 7;
  bool _isFeriado(DateTime date) => _getGlobalHolidayColor(date) != null;

  Color? _getGlobalHolidayColor(DateTime date) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriados = _feriadosMap[n]!;
    if (feriados.isEmpty) return null;
    if (feriados.any((f) => f.tipo == 'EVENTO')) return Colors.orange[100];
    return Colors.purple[100];
  }

  String? _getGlobalHolidayTooltip(DateTime date) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriados = _feriadosMap[n]!;
    if (feriados.isEmpty) return null;
    return feriados.map((f) => '${f.tipo}: ${f.descricao}').join('\n');
  }
  
  bool _isFeriadoForTask(DateTime date, Task task) {
    return _getHolidayColorForTask(date, task) != null;
  }

  String? _getHolidayTooltipForTask(DateTime date, Task task) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriadosNoDia = _feriadosMap[n]!;
    if (feriadosNoDia.isEmpty) return null;

    final applicableFeriados = feriadosNoDia.where((feriado) {
      if (feriado.tipo == 'NACIONAL' || feriado.tipo == 'EVENTO') return true;
      if (feriado.localIds.isEmpty) return true;
      if (task.localIds.isNotEmpty) {
        return feriado.localIds.any((lId) => task.localIds.contains(lId));
      }
      return true;
    }).toList();

    if (applicableFeriados.isEmpty) return null;
    return applicableFeriados.map((f) => '${f.tipo}: ${f.descricao}').join('\n');
  }

  Color? _getHolidayColorForTask(DateTime date, Task task) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriadosNoDia = _feriadosMap[n]!;
    if (feriadosNoDia.isEmpty) return null;

    final applicableFeriados = feriadosNoDia.where((feriado) {
      if (feriado.tipo == 'NACIONAL' || feriado.tipo == 'EVENTO') return true;
      if (feriado.localIds.isEmpty) return true;
      if (task.localIds.isNotEmpty) {
        return feriado.localIds.any((lId) => task.localIds.contains(lId));
      }
      return true;
    }).toList();

    if (applicableFeriados.isEmpty) return null;

    // Priorizar EVENTO (laranja) sobre feriados normais (roxo) se houver ambos
    if (applicableFeriados.any((f) => f.tipo == 'EVENTO')) {
      return Colors.orange[100];
    }

    return Colors.purple[100];
  }

  DateTime _normalizeLegacyEndDate(Task task, DateTime start, DateTime end) {
    return end;
  }

  // =========================================================================
  // Cores
  // =========================================================================

  Color _getStatusBackgroundColor(String status) {
    final s = _statusMap[status];
    Color statusColor;
    if (status == 'PROG' || s?.codigo == 'PROG') {
      statusColor = s?.color ?? Colors.blue;
    } else if (s != null) {
      statusColor = s.color;
    } else {
      statusColor = switch (status) {
        'CONC' => Colors.green,
        'ANDA' => Colors.orange,
        _ => Colors.grey,
      };
    }
    return ActivityTableStyle.statusRowBackground(
      context,
      status: status,
      statusColor: statusColor,
    );
  }

  Color _getStatusBadgeColor(String status) {
    final s = _statusMap[status];
    return s?.color ?? Colors.grey;
  }

  Color _getSegmentColorByPeriod(GanttSegment segment, Task task, {Task? parentTask, bool isSubtask = false}) {
    switch (segment.tipoPeriodo.toUpperCase().trim()) {
      case 'PLANEJAMENTO':
        return Colors.orange[600]!;
      case 'DESLOCAMENTO':
        return Colors.blue[900]!;
      case 'EXECUCAO':
      default:
        if (isSubtask && parentTask != null) {
          final base = _getSegmentColorByPeriod(segment, parentTask, isSubtask: false);
          return Color.lerp(base, Colors.white, 0.4) ?? base;
        }
        if (task.tipo.isNotEmpty) {
          final tipo = _tipoAtividadeMap[task.tipo];
          if (tipo != null) {
            if (tipo.corSegmento != null && tipo.corSegmento!.isNotEmpty) {
              try { return tipo.segmentBackgroundColor; } catch (_) {}
            }
            if (tipo.cor != null && tipo.cor!.isNotEmpty) {
              try {
                final hex = tipo.cor!.replaceFirst('#', '');
                return Color(int.parse('FF$hex', radix: 16));
              } catch (_) {}
            }
          }
        }
        return Colors.grey[400]!;
    }
  }

  // =========================================================================
  // Conflitos
  // =========================================================================

  bool _hasConflictOnDayForExecutor(DateTime day, String executorId) {
    if (widget.conflictService != null) {
      if (_conflictMapFromBackend != null) {
        final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
        final info = _conflictMapFromBackend!['${executorId.toLowerCase()}_$key'] ??
            _conflictMapFromBackend!['${ConflictService.normalizeExecutorKey(executorId)}_$key'];
        return info?.hasConflict ?? false;
      }
      // Se _conflictMapFromBackend ainda não carregou do backend, não executa cálculos pesados no build da UI.
      // O carregamento assíncrono (_loadBackendConflicts) atualizará a UI assim que concluir.
      return false;
    }
    return false;
  }

  bool _hasConflictOnDayForFrota(DateTime day, String frotaId) {
    if (_conflictMapFrotaFromBackend == null) return false;
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final info = _conflictMapFrotaFromBackend!['${frotaId}_$key'] ??
        _conflictMapFrotaFromBackend!['${frotaId.toLowerCase()}_$key'];
    return info?.hasConflict ?? false;
  }

  bool _hasAnyExecutorConflictOnDay(DateTime day) {
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return _daysWithConflicts.contains(key);
  }

  List<String> _getExecutorIdsForTask(Task task) {
    final ids = <String>{};
    ids.addAll(task.executorIds);
    for (var ep in task.executorPeriods) {
      if (ep.executorId.isNotEmpty) ids.add(ep.executorId);
    }
    if (task.executor.isNotEmpty) ids.add(task.executor);
    return ids.toList();
  }

  List<String> _getFleetIdsForTask(Task task) => task.frotaIds;

  Set<DateTime> _getConflictDaysForSegment(Task task, DateTime start, DateTime end) {
    final executorIds = _getExecutorIdsForTask(task);
    final days = <DateTime>{};
    var cur = start;
    while (!cur.isAfter(end)) {
      bool hasDayConflict = false;
      for (final id in executorIds) {
        if (_hasConflictOnDayForExecutor(cur, id)) {
          hasDayConflict = true;
          break;
        }
      }
      if (hasDayConflict && _eventsByDayFromBackend != null) {
        hasDayConflict = _getDayConflictDetails(task, cur) != null;
      }
      if (hasDayConflict) {
        days.add(cur);
      }
      cur = cur.add(const Duration(days: 1));
    }
    return days;
  }

  bool _hasUnacceptedFleetConflictOnDay(Task task, DateTime day, List<String> frotaIds) {
    if (_fleetEventsByDayFromBackend == null) return true;
    final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final allEvents = _fleetEventsByDayFromBackend![key] ?? [];
    if (allEvents.isEmpty) return true;

    final realTaskId = (task.id.contains('_executor_') || task.id.contains('_frota_'))
        ? (task.parentId ?? task.id)
        : task.id;
    final frotaSet = frotaIds.map((id) => id.trim().toLowerCase()).toSet();

    for (final fid in frotaSet) {
      final group = allEvents.where((e) => e.frotaId.trim().toLowerCase() == fid).toList();
      if (group.length < 2) continue;
      for (int i = 0; i < group.length; i++) {
        for (int j = i + 1; j < group.length; j++) {
          final e1 = group[i];
          final e2 = group[j];
          if (e1.taskId == e2.taskId || ConflictDetection.sameLocation(e1.locationKey, e2.locationKey)) continue;
          if (e1.taskId != realTaskId && e2.taskId != realTaskId) continue;
          if (!ConflictService.isPairAccepted(
            _acceptedConflicts,
            resourceType: 'FROTA',
            resourceId: fid,
            taskA: e1.taskId,
            taskB: e2.taskId,
          )) {
            return true;
          }
        }
      }
    }
    return false;
  }

  Set<DateTime> _getConflictDaysForSegmentFrota(Task task, DateTime start, DateTime end) {
    final frotaIds = _getFleetIdsForTask(task);
    final days = <DateTime>{};
    var cur = start;
    while (!cur.isAfter(end)) {
      bool hasDayConflict = false;
      for (final id in frotaIds) {
        if (_hasConflictOnDayForFrota(cur, id)) {
          hasDayConflict = true;
          break;
        }
      }
      if (hasDayConflict && !_hasUnacceptedFleetConflictOnDay(task, cur, frotaIds)) {
        hasDayConflict = false;
      }
      if (hasDayConflict) {
        days.add(cur);
      }
      cur = cur.add(const Duration(days: 1));
    }
    return days;
  }

  /// Tooltip de conflito apenas para um dia (respeitando mesmo local e aceites).
  String? _getConflictDetailsMessageForSingleDay(Task task, DateTime day) {
    final details = _getDayConflictDetails(task, day);
    if (details == null || details.descriptions.isEmpty) return null;
    final dayStr = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}/${day.year}';
    return 'Conflito em $dayStr:\n\n${details.descriptions.map((d) => '• $d').join('\n')}';
  }

  Set<String> _getConflictTaskIdsForSingleDay(Task task, DateTime day) {
    return ConflictDetection.resolveConflictTaskIds(
      task: task,
      day: day,
      eventsByDayFromBackend: _eventsByDayFromBackend,
      useBackendConflicts: widget.conflictService != null &&
          (_useBackendConflicts || _eventsByDayFromBackend != null) &&
          _eventsByDayFromBackend != null,
      allTasks: widget.tasksForConflictDetection ?? widget.tasks,
      acceptedConflicts: _acceptedConflicts,
    );
  }

  /// Retorna os detalhes estruturados do conflito em [day] para [task],
  /// isolando apenas os executores que realmente estão em conflito naquele dia.
  DayConflictDetails? _getDayConflictDetails(Task task, DateTime day) {
    final realTaskId = (task.id.contains('_executor_') || task.id.contains('_frota_'))
        ? (task.parentId ?? task.id)
        : task.id;
    final dayKey =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

    final targetIds = <String>{};
    for (final id in task.executorIds) {
      if (id.trim().isNotEmpty) targetIds.add(id.trim().toLowerCase());
    }
    for (final ep in task.executorPeriods) {
      if (ep.executorId.trim().isNotEmpty) targetIds.add(ep.executorId.trim().toLowerCase());
    }
    if (task.executor.trim().isNotEmpty && !task.executor.contains(',')) {
      final t = task.executor.trim();
      if (_uuidRegex.hasMatch(t) || RegExp(r'^\d+$').hasMatch(t)) {
        targetIds.add(t.toLowerCase());
      }
    }

    final targetNames = <String>{};
    for (final n in task.executores) {
      final k = ConflictService.normalizeExecutorKey(n);
      if (k.isNotEmpty) targetNames.add(k);
    }
    for (final ep in task.executorPeriods) {
      final k = ConflictService.normalizeExecutorKey(ep.executorNome);
      if (k.isNotEmpty) targetNames.add(k);
    }
    if (task.executor.trim().isNotEmpty) {
      for (final part in task.executor.split(',')) {
        final k = ConflictService.normalizeExecutorKey(part);
        if (k.isNotEmpty) targetNames.add(k);
      }
    }

    final idToName = _executorIdToNameMap();
    final useIdOnly = targetIds.isNotEmpty;

    // 1. Tenta via eventos brutos do backend (fonte mais precisa)
    if (_eventsByDayFromBackend != null) {
      final allEvents = _eventsByDayFromBackend![dayKey] ?? [];
      final relevantEvents = allEvents.where((e) {
        if (useIdOnly) {
          return targetIds.contains(e.executorId.trim().toLowerCase());
        } else {
          return targetNames.contains(ConflictService.normalizeExecutorKey(e.executorNome));
        }
      }).toList();

      if (relevantEvents.isNotEmpty) {
        final eventsByExec = <String, List<ExecutionEventFromBackend>>{};
        for (final e in relevantEvents) {
          final groupKey = e.executorId.trim().isNotEmpty
              ? e.executorId.trim().toLowerCase()
              : ConflictService.normalizeExecutorKey(e.executorNome);
          eventsByExec.putIfAbsent(groupKey, () => []).add(e);
        }

        final conflictingExecIds = <String>{};
        final conflictingExecNames = <String>{};
        final conflictingTaskIds = <String>{};
        final descriptions = <String>{};

        for (final entry in eventsByExec.entries) {
          final group = entry.value;
          final unacceptedEvents = <ExecutionEventFromBackend>{};
          for (int i = 0; i < group.length; i++) {
            for (int j = i + 1; j < group.length; j++) {
              final ev1 = group[i];
              final ev2 = group[j];
              if (ev1.taskId == ev2.taskId) continue;
              if (ev1.locationKey.trim().isEmpty || ev2.locationKey.trim().isEmpty) continue;
              if (ConflictDetection.sameLocation(ev1.locationKey, ev2.locationKey)) continue;
              if (ev1.taskId != realTaskId && ev2.taskId != realTaskId) continue;
              if (ConflictService.isPairAccepted(
                _acceptedConflicts,
                resourceType: 'EXECUTOR',
                resourceId: ev1.executorId.isNotEmpty ? ev1.executorId : entry.key,
                taskA: ev1.taskId,
                taskB: ev2.taskId,
              )) {
                continue;
              }
              unacceptedEvents.add(ev1);
              unacceptedEvents.add(ev2);
            }
          }

          if (unacceptedEvents.isNotEmpty) {
            conflictingExecIds.add(entry.key);
            final sample = unacceptedEvents.first;
            final execNome = sample.executorNome.trim().isNotEmpty
                ? sample.executorNome.trim()
                : (idToName[sample.executorId] ??
                    idToName[sample.executorId.toLowerCase()] ??
                    sample.executorId);
            if (execNome.isNotEmpty) conflictingExecNames.add(execNome);

            for (final ev in unacceptedEvents) {
              if (ev.taskId.isNotEmpty) conflictingTaskIds.add(ev.taskId);
              final isCurrent = ev.taskId == realTaskId || ev.taskId == task.id;
              final suffix = isCurrent ? ' (esta tarefa)' : '';
              descriptions.add('$execNome • ${ev.description}$suffix');
            }
          }
        }

        if (conflictingExecNames.isNotEmpty || conflictingTaskIds.isNotEmpty) {
          conflictingTaskIds.add(realTaskId);
          final namesSorted = conflictingExecNames.toList()..sort();
          final descsSorted = descriptions.toList()..sort();
          final dayStr = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}/${day.year}';
          return DayConflictDetails(
            taskIds: conflictingTaskIds,
            executorIds: conflictingExecIds,
            executorNames: namesSorted,
            descriptions: descsSorted,
            reason:
                'Em $dayStr, ${namesSorted.length > 1 ? 'os executores abaixo estão alocados' : 'este executor está alocado'} em mais de um local simultaneamente.',
          );
        }
        // Quando há eventos do backend no dia e nenhum par distinto não aceito envolve esta tarefa,
        // encerra aqui sem cair no fallback resumido/local (impede falsos positivos para aceites ou mesmo local).
        return null;
      }
    }

    // 2. Fallback para mapa resumido do backend (_conflictMapFromBackend)
    final backendConflictingExecIds = <String>{};
    final backendConflictingExecNames = <String>{};
    final backendDescriptions = <String>{};
    if (_conflictMapFromBackend != null) {
      for (final eid in _getExecutorIdsForTask(task)) {
        final info = _conflictMapFromBackend!['${eid.toLowerCase()}_$dayKey'] ??
            _conflictMapFromBackend!['${ConflictService.normalizeExecutorKey(eid)}_$dayKey'];
        if (info != null && info.hasConflict) {
          backendConflictingExecIds.add(eid.toLowerCase());
          final nome = idToName[eid] ?? idToName[eid.toLowerCase()] ?? eid;
          backendConflictingExecNames.add(nome);
          for (final d in info.descriptions) {
            backendDescriptions.add('$nome • $d');
          }
        }
      }
      if (backendConflictingExecNames.isNotEmpty) {
        final idsFromFallback = _getConflictTaskIdsForSingleDay(task, day);
        idsFromFallback.add(realTaskId);
        // Só retorna aqui se já encontrou múltiplas tarefas; caso contrário, tenta o fallback local abaixo
        if (idsFromFallback.length > 1) {
          return DayConflictDetails(
            taskIds: idsFromFallback,
            executorIds: backendConflictingExecIds,
            executorNames: backendConflictingExecNames.toList()..sort(),
            descriptions: backendDescriptions.toList()..sort(),
          );
        }
      }
    }

    // 3. Fallback local completo (usando tasksForConflictDetection ?? tasks)
    final pool = <Task>[
      ...(widget.tasksForConflictDetection ?? widget.tasks),
      ..._loadedSubtasks.values.expand((l) => l),
    ];
    if (pool.isNotEmpty) {
      final localEvents = ConflictDetection.getExecutionEventsForDay(pool, day, pool);
      final relevant = localEvents.where((e) {
        final eIdLower = e.executorId.trim().toLowerCase();
        final eNameNorm = ConflictService.normalizeExecutorKey(
          idToName[e.executorId] ?? idToName[eIdLower] ?? e.executorId,
        );
        if (useIdOnly && targetIds.contains(eIdLower)) {
          return true;
        }
        return targetNames.contains(eNameNorm) ||
            targetNames.contains(ConflictService.normalizeExecutorKey(e.executorId));
      }).toList();

      final byExec = <String, List<ExecutionEvent>>{};
      for (final e in relevant) {
        final execKey = ConflictService.normalizeExecutorKey(
          idToName[e.executorId] ?? idToName[e.executorId.trim().toLowerCase()] ?? e.executorId,
        );
        byExec.putIfAbsent(execKey.isNotEmpty ? execKey : e.executorId.toLowerCase(), () => []).add(e);
      }

      final conflictingExecIds = <String>{...backendConflictingExecIds};
      final conflictingExecNames = <String>{...backendConflictingExecNames};
      final conflictingTaskIds = <String>{};
      final descriptions = <String>{...backendDescriptions};

      for (final entry in byExec.entries) {
        final group = entry.value;
        final collidedEvents = <ExecutionEvent>{};
        for (int i = 0; i < group.length; i++) {
          for (int j = i + 1; j < group.length; j++) {
            final ev1 = group[i];
            final ev2 = group[j];
            if (ev1.taskId == ev2.taskId || ConflictDetection.sameLocation(ev1.locationKey, ev2.locationKey)) continue;
            if (ev1.taskId != realTaskId && ev2.taskId != realTaskId) continue;
            if (ConflictService.isPairAccepted(
              _acceptedConflicts,
              resourceType: 'EXECUTOR',
              resourceId: ev1.executorId,
              taskA: ev1.taskId,
              taskB: ev2.taskId,
            )) {
              continue;
            }
            final s1 = ev1.startTime ?? DateTime(day.year, day.month, day.day, 0, 0);
            final e1 = ev1.endTime ?? DateTime(day.year, day.month, day.day, 23, 59, 59);
            final s2 = ev2.startTime ?? DateTime(day.year, day.month, day.day, 0, 0);
            final e2 = ev2.endTime ?? DateTime(day.year, day.month, day.day, 23, 59, 59);
            if (s1.isBefore(e2) && e1.isAfter(s2)) {
              collidedEvents.add(ev1);
              collidedEvents.add(ev2);
            }
          }
        }
        if (collidedEvents.isNotEmpty) {
          conflictingExecIds.add(group.first.executorId.toLowerCase());
          final execNome = idToName[group.first.executorId] ??
              idToName[group.first.executorId.toLowerCase()] ??
              group.first.executorId;
          conflictingExecNames.add(execNome);
          for (final ev in collidedEvents) {
            conflictingTaskIds.add(ev.taskId);
            final isCurrent = ev.taskId == realTaskId || ev.taskId == task.id;
            descriptions.add('$execNome • ${ev.description}${isCurrent ? ' (esta tarefa)' : ''}');
          }
        }
      }

      if (conflictingTaskIds.isNotEmpty || conflictingExecNames.isNotEmpty) {
        conflictingTaskIds.add(realTaskId);
        return DayConflictDetails(
          taskIds: conflictingTaskIds,
          executorIds: conflictingExecIds,
          executorNames: conflictingExecNames.toList()..sort(),
          descriptions: descriptions.toList()..sort(),
        );
      }
    }

    if (backendConflictingExecNames.isNotEmpty) {
      return DayConflictDetails(
        taskIds: {realTaskId},
        executorIds: backendConflictingExecIds,
        executorNames: backendConflictingExecNames.toList()..sort(),
        descriptions: backendDescriptions.toList()..sort(),
      );
    }

    return null;
  }

  String? _getFleetConflictDetailsMessageForSingleDay(Task task, DateTime day) {
    final frotaIds = _getFleetIdsForTask(task);
    if (frotaIds.isEmpty) return null;

    if (widget.conflictService != null && _useFleetConflictBackend && _fleetEventsByDayFromBackend != null) {
      final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final allEvents = _fleetEventsByDayFromBackend![key] ?? [];
      if (allEvents.isEmpty) return null;

      final relevantEvents = allEvents.where((e) => frotaIds.contains(e.frotaId)).toList();
      if (relevantEvents.isEmpty) return null;

      final nameToDescriptions = <String, Set<String>>{};
      for (final e in relevantEvents) {
        if (e.taskId == task.id) continue;
        nameToDescriptions.putIfAbsent(e.frotaNome, () => {}).add(e.description);
      }
      if (nameToDescriptions.isEmpty) return null;

      final dayStr = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}/${day.year}';
      final lines = <String>['Conflito de frota em $dayStr:', ''];
      for (final entry in nameToDescriptions.entries) {
        lines.add('• ${entry.key}: ${entry.value.join(' ; ')}');
      }
      return lines.join('\n');
    }

    final lines = <String>['Conflito de frota (dias em preto).', ''];
    for (final frotaId in frotaIds) {
      if (!_hasConflictOnDayForFrota(day, frotaId)) continue;
      // Detecção local de frota não implementada detalhadamente aqui
      lines.add('• Frota em conflito neste dia.');
    }
    if (lines.length <= 2) return null;
    return lines.join('\n');
  }

  Set<String> _getExecutorIdsForConflictLookup(Task task) {
    final nameToId = <String, String>{};
    for (final ep in task.executorPeriods) {
      if (ep.executorId.trim().isNotEmpty && _uuidRegex.hasMatch(ep.executorId.trim()) && ep.executorNome.trim().isNotEmpty) {
        final nome = ep.executorNome.trim();
        nameToId[nome] = ep.executorId.trim();
        nameToId[ConflictService.normalizeExecutorKey(nome)] = ep.executorId.trim();
      }
    }
    final resolved = <String>{};
    for (final id in ConflictDetection.getExecutorIdsForTask(task)) {
      final t = id.trim();
      if (t.isEmpty) continue;
      if (_uuidRegex.hasMatch(t)) {
        resolved.add(t);
      } else {
        final uuid = nameToId[t] ?? nameToId[ConflictService.normalizeExecutorKey(t)];
        if (uuid != null) resolved.add(uuid);
      }
    }
    return resolved;
  }

  Map<String, String> _executorIdToNameMap() {
    final map = <String, String>{};
    for (final task in _taskList) {
      for (final ep in task.executorPeriods) {
        if (ep.executorId.trim().isNotEmpty && ep.executorNome.trim().isNotEmpty) {
          map[ep.executorId] = ep.executorNome.trim();
          map[ep.executorNome.trim()] = ep.executorNome.trim();
        }
      }
      if (task.executorIds.isNotEmpty) {
        final nameList = task.executores.isNotEmpty ? task.executores : task.executor.split(',').map((e) => e.trim()).toList();
        for (var i = 0; i < task.executorIds.length && i < nameList.length; i++) {
          final eid = task.executorIds[i].trim();
          final nome = nameList[i];
          if (eid.isNotEmpty && nome.isNotEmpty) {
            map[eid] = nome;
            map[nome] = nome;
          }
        }
      }
    }
    return map;
  }

  String _executorIdToDisplayName(String execId, Map<String, String> idToName) {
    final t = execId.trim();
    if (t.isEmpty) return '';
    if (_uuidRegex.hasMatch(t)) return idToName[t] ?? '';
    return idToName[t] ?? t;
  }

  // =========================================================================
  // Builders de cabeçalho
  // =========================================================================

  Widget _buildTableHeader(
    bool isMobile, {
    int? visibleCount,
    int? totalCount,
    List<Task> selectableTasks = const [],
  }) {
    final colService = TaskTableColumnService.instance;
    final visibleCols = colService.visibleColumns;
    final w = _tableColWidths(isMobile);
    final tf = context.tfColors;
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Faixa superior alinhada com a linha de mês do cabeçalho do Gantt
        Container(
          height: Responsive.kActivitiesHeaderTopHeight,
          decoration: BoxDecoration(
            color: tf.surfaceSecondary,
            border: Border(
              bottom: BorderSide(color: tf.borderDefault, width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Builder(
                  builder: (context) {
                    final countLabel = visibleCount == null
                        ? null
                        : ((totalCount != null && totalCount != visibleCount)
                            ? '$visibleCount de $totalCount'
                            : '$visibleCount');
                    final fullSemanticLabel = countLabel != null
                        ? 'ATIVIDADES ($countLabel)'
                        : 'ATIVIDADES';
                    final titleWidget = Text(
                      'ATIVIDADES',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isMobile ? 9 : 10.5,
                        fontWeight: FontWeight.w700,
                        color: tf.textSecondary,
                        letterSpacing: 0.8,
                      ),
                    );
                    final Widget? badgeWidget = countLabel == null
                        ? null
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: tf.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: tf.borderDefault),
                            ),
                            child: Text(
                              countLabel,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: tf.textPrimary,
                              ),
                            ),
                          );
                    return Tooltip(
                      message: fullSemanticLabel,
                      child: Semantics(
                        label: fullSemanticLabel,
                        child: LayoutBuilder(
                          builder: (context, headerBox) {
                            if (headerBox.maxWidth < 110 && badgeWidget != null) {
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: badgeWidget,
                                ),
                              );
                            }
                            return Row(
                              children: [
                                Flexible(child: titleWidget),
                                if (badgeWidget != null) ...[
                                  const SizedBox(width: 6),
                                  Flexible(
                                    flex: 0,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: (headerBox.maxWidth * 0.45)
                                            .clamp(24.0, double.infinity),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: badgeWidget,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_scopedAcceptedConflicts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Gerenciar conflitos aceitos do período',
                    child: InkWell(
                      onTap: _openAcceptedConflictsDialog,
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.green[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fact_check_outlined, size: isMobile ? 12 : 14, color: Colors.green[800]),
                            const SizedBox(width: 4),
                            Text(
                              'Aceitos (${_scopedAcceptedConflicts.length})',
                              style: TextStyle(
                                fontSize: isMobile ? 9 : 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.green[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.canEdit && widget.canBatchShiftDates)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TaskBatchSelectHeaderButton(
                    isMobile: isMobile,
                    selectionMode: _selectionMode,
                    onTap: () {
                      setState(() {
                        _selectionMode = !_selectionMode;
                        if (!_selectionMode) {
                          _selectedTaskIds.clear();
                          _pendingSelectionFromDuplicationId = null;
                        } else if (_pendingSelectionFromDuplicationId != null &&
                            _pendingSelectionFromDuplicationId ==
                                widget.selectedTaskId &&
                            widget.tasks.any(
                              (t) =>
                                  t.id == _pendingSelectionFromDuplicationId &&
                                  !t.id.contains('_executor_') &&
                                  !t.id.contains('_frota_'),
                            )) {
                          _selectedTaskIds.add(
                            _pendingSelectionFromDuplicationId!,
                          );
                          _pendingSelectionFromDuplicationId = null;
                        }
                      });
                    },
                  ),
                ),
              Tooltip(
                message: 'Personalizar colunas (expandir área do Gantt)',
                child: InkWell(
                  onTap: () => TaskTableColumnPickerDialog.show(context, isMobile: isMobile),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.tune_rounded, size: isMobile ? 13 : 15, color: Colors.blue[800]),
                        const SizedBox(width: 4),
                        Text(
                          'Colunas',
                          style: TextStyle(
                            fontSize: isMobile ? 9 : 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Linha de colunas (alinhada com a linha de dias do Gantt)
        ActivityTableStyle.columnHeaderContainer(
          height: Responsive.kActivitiesHeaderRowHeight,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: _tableHeaderHorizController,
            physics: const NeverScrollableScrollPhysics(),
            child: SizedBox(
              width: _calcTableWidth(isMobile),
              child: Row(
                children: [
                  if (_selectionMode)
                    TaskBatchCheckboxHeaderCell(
                      tristateValue: masterCheckState,
                      onChanged: (_) => _toggleSelectAllTasks(selectableTasks),
                    ),
                  if (visibleCols.contains(TaskTableColumn.acoes))
                    _buildTableHeaderCell('AÇÕES', w.acoes, isMobile),
                  if (visibleCols.contains(TaskTableColumn.status))
                    _buildTableHeaderCell('STATUS', w.status, isMobile),
                  if (visibleCols.contains(TaskTableColumn.local))
                    _buildTableHeaderCell('LOCAL', w.local, isMobile),
                  if (visibleCols.contains(TaskTableColumn.tipo))
                    _buildTableHeaderCell('TIPO', w.tipo, isMobile),
                  if (visibleCols.contains(TaskTableColumn.tarefa))
                    _buildTableHeaderCell('TAREFA', w.tarefa, isMobile),
                  if (visibleCols.contains(TaskTableColumn.executor))
                    _buildTableHeaderCell('EXECUTOR', w.executor, isMobile),
                  if (visibleCols.contains(TaskTableColumn.coordenador))
                    _buildTableHeaderCell('COORDENADOR', w.coordenador, isMobile),
                  if (visibleCols.contains(TaskTableColumn.frota))
                    _buildTableHeaderCell('FROTA', w.frota, isMobile),
                  if (visibleCols.contains(TaskTableColumn.chat))
                    _buildTableHeaderCell('CHAT', w.chat, isMobile),
                  if (visibleCols.contains(TaskTableColumn.anexos))
                    _buildTableHeaderCell('ANEXOS', w.anexos, isMobile),
                  if (visibleCols.contains(TaskTableColumn.nota))
                    _buildTableHeaderCell('NOTA', w.notasSAP, isMobile),
                  if (visibleCols.contains(TaskTableColumn.ordem))
                    _buildTableHeaderCell('ORDEM', w.ordens, isMobile),
                  if (visibleCols.contains(TaskTableColumn.at))
                    _buildTableHeaderCell('AT', w.ats, isMobile),
                  if (visibleCols.contains(TaskTableColumn.si))
                    _buildTableHeaderCell('SI', w.sis, isMobile),
                  if (visibleCols.contains(TaskTableColumn.alertas))
                    _buildTableHeaderCell('ALERTAS', w.alertas, isMobile),
                  if (visibleCols.contains(TaskTableColumn.apoios))
                    _buildTableHeaderCell('APOIOS', w.apoios, isMobile),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTableHeaderCell(String text, double width, bool isMobile) {
    return SizedBox(
      width: width,
      child: Container(
        padding: ActivityTableStyle.headerCellPadding(isMobile),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: Colors.white.withOpacity(0.2), width: 1)),
        ),
        child: ActivityTableStyle.headerLabel(text, isMobile),
      ),
    );
  }

  Widget _buildGanttHeader(List<GanttPeriod> periods, double periodWidth, double totalWidth, double todayOffset) {
    final tf = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Linha 1: grupos (mês/ano)
        Container(
          height: Responsive.kActivitiesHeaderTopHeight,
          decoration: BoxDecoration(
            color: tf.surfaceSecondary,
            border: Border(
              bottom: BorderSide(color: tf.borderDefault, width: 1),
            ),
          ),
          child: Scrollbar(
            controller: _ganttHeaderHorizController,
            child: SingleChildScrollView(
              controller: _ganttHeaderHorizController,
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(
                width: totalWidth,
                height: Responsive.kActivitiesHeaderTopHeight,
                child: Stack(
                  children: _buildMergedGroupHeaders(periods, periodWidth),
                ),
              ),
            ),
          ),
        ),
        // Linha 2: períodos (dias / semanas etc.)
        Container(
          height: Responsive.kActivitiesHeaderRowHeight,
          decoration: BoxDecoration(
            color: Colors.grey[100],
            border: Border(bottom: BorderSide(color: Colors.grey[300]!, width: 1)),
          ),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (e) {
              if (e.kind == PointerDeviceKind.mouse) {
                _isDraggingFromEmptyArea = true;
                _isDragging = true;
                _lastDragPosition = e.localPosition.dx;
              }
            },
            onPointerMove: (e) {
              if (_isDragging && _isDraggingFromEmptyArea && e.kind == PointerDeviceKind.mouse) {
                final delta = (_lastDragPosition - e.localPosition.dx) * 0.2;
                _lastDragPosition = e.localPosition.dx;
                if (_ganttHorizController.hasClients) {
                  final newOff = (_ganttHorizController.offset + delta)
                      .clamp(0.0, _ganttHorizController.position.maxScrollExtent);
                  _ganttHorizController.jumpTo(newOff);
                }
              }
            },
            onPointerUp: (_) { _isDragging = false; _isDraggingFromEmptyArea = false; },
            onPointerCancel: (_) { _isDragging = false; _isDraggingFromEmptyArea = false; },
            child: Scrollbar(
              controller: _ganttHorizController,
              child: SingleChildScrollView(
                  controller: _ganttHorizController,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                  width: totalWidth,
                  height: Responsive.kActivitiesHeaderRowHeight,
                  child: Stack(
                    children: [
                      SizedBox(width: totalWidth, height: 1),
                      ...List.generate(periods.length, (i) {
                        final p = periods[i];
                        final isDay = widget.scale == GanttScale.daily;
                        final isWeekend = isDay && _isWeekend(p.start);
                        final holidayColor = isDay ? _getGlobalHolidayColor(p.start) : null;
                        final tooltip = isDay ? _getGlobalHolidayTooltip(p.start) : null;
                        final hasConflict = isDay && _hasAnyExecutorConflictOnDay(p.start);

                        final isWeekStart = isDay && p.start.weekday == DateTime.monday;
                        final dayBg = hasConflict
                            ? (isDark ? tf.dangerBackground : Colors.red[100])
                            : (holidayColor ?? (isWeekend ? tf.surfaceSecondary : tf.surface));
                        Widget cell = Container(
                          decoration: BoxDecoration(
                            color: dayBg,
                            border: Border(
                              right: BorderSide(
                                color: tf.borderSubtle.withValues(alpha: isDark ? 0.65 : 0.8),
                                width: 0.5,
                              ),
                              left: isWeekStart
                                  ? BorderSide(color: tf.borderStrong, width: 1.0)
                                  : BorderSide.none,
                              bottom: BorderSide(color: tf.borderDefault, width: 1),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Center(
                            child: Text(p.label, 
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: hasConflict
                                    ? FontWeight.bold
                                    : (!isWeekend ? FontWeight.w600 : FontWeight.normal),
                                color: hasConflict
                                    ? (isDark ? tf.dangerForeground : Colors.red[900])
                                    : (isWeekend ? tf.textMuted : tf.textPrimary),
                              ), 
                              overflow: TextOverflow.ellipsis
                            ),
                          ),
                        );

                        if (tooltip != null) {
                          final n = DateTime(p.start.year, p.start.month, p.start.day);
                          final feriados = _feriadosMap[n] ?? [];
                          
                          if (feriados.isNotEmpty) {
                            final f = feriados.first;
                            MarkerType mType = MarkerType.nationalHoliday;
                            if (f.tipo == 'ESTADUAL') mType = MarkerType.stateHoliday;
                            else if (f.tipo == 'MUNICIPAL') mType = MarkerType.cityHoliday;
                            else if (f.tipo == 'EVENTO') mType = MarkerType.specialEvent;

                            cell = TaskFlowCalendarMarkerTooltip(
                              data: CalendarMarkerData(
                                title: feriados.map((e) => e.descricao).join(' + '),
                                type: mType,
                                date: p.start,
                                observation: f.tipo == 'EVENTO' ? 'Evento Setor Elétrico' : 'Dia não útil',
                              ),
                              child: cell,
                            );
                          }
                        }

                        return Positioned(
                          left: i * periodWidth,
                          top: 0,
                          bottom: 0,
                          width: periodWidth,
                          child: cell,
                        );
                      }),
                      ..._buildGroupSeparators(periods, periodWidth),
                      if (todayOffset >= 0)
                        Positioned(
                          left: todayOffset + (periodWidth / 2) - 4,
                          top: 2,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Colors.red[600],
                              shape: BoxShape.circle,
                              border: Border.all(color: tf.surface, width: 1.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildMergedGroupHeaders(List<GanttPeriod> periods, double periodWidth) {
    final headers = <Widget>[];
    String? currentGroup;
    int startIndex = 0;
    for (int i = 0; i < periods.length; i++) {
      final g = periods[i].groupLabel ?? '';
      if (currentGroup == null || g != currentGroup) {
        if (currentGroup != null) {
          headers.add(_groupHeaderWidget(currentGroup, startIndex, i, periodWidth));
        }
        currentGroup = g;
        startIndex = i;
      }
    }
    if (currentGroup != null) {
      headers.add(_groupHeaderWidget(currentGroup, startIndex, periods.length, periodWidth));
    }
    return headers;
  }

  Widget _groupHeaderWidget(String label, int from, int to, double periodWidth) {
    return Positioned(
      left: from * periodWidth,
      top: 0,
      bottom: 0,
      width: (to - from) * periodWidth,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[100],
          border: Border(
            right: BorderSide(color: Colors.grey[300]!, width: 1),
            bottom: BorderSide(color: Colors.grey[300]!, width: 1),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey[700]),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupSeparators(List<GanttPeriod> periods, double periodWidth) {
    final seps = <Widget>[];
    String? prev;
    for (int i = 0; i < periods.length; i++) {
      final g = periods[i].groupLabel ?? '';
      if (prev != null && g != prev) {
        seps.add(Positioned(
          left: i * periodWidth,
          top: 0,
          bottom: 0,
          child: Container(
            width: 2,
            color: Colors.blue[700],
          ),
        ));
      }
      prev = g;
    }
    return seps;
  }

  // =========================================================================
  // Builder de linha unificada
  // =========================================================================

  Widget _buildUnifiedRow(
    BuildContext context,
    Task task,
    int index,
    List<Task> hierarchicalTasks,
    List<GanttPeriod> periods,
    double periodWidth,
    double totalWidth,
    double todayOffset,
    double ganttWidth,
    bool isMobile,
  ) {
    final isExecutorRow = task.id.contains('_executor_');
    final isFrotaRow = task.id.contains('_frota_');
    final isSubtask = task.parentId != null && !isExecutorRow && !isFrotaRow;
    final subtasksCount = _loadedSubtasks[task.id]?.length ?? 0;
    final hasSubtasks = subtasksCount > 0;
    final hasExecutorPeriods = !isSubtask && !isExecutorRow && !isFrotaRow && task.executorPeriods.isNotEmpty;
    final hasFrotaPeriods = !isSubtask && !isExecutorRow && !isFrotaRow && task.frotaPeriods.isNotEmpty;
    final isExpanded = _expandedTasks.contains(task.id);
    final statusBg = _getStatusBackgroundColor(task.status);

    // Separador de grupo (sortação)
    bool mudouGrupo = false;
    if (index > 0 && widget.sortColumn != null && widget.sortColumn != 'PERÍODO') {
      final prev = hierarchicalTasks[index - 1];
      if (prev.parentId == null && task.parentId == null &&
          !prev.id.contains('_executor_') && !prev.id.contains('_frota_') &&
          !isExecutorRow && !isFrotaRow && !isSubtask &&
          widget.getSortValue != null) {
        try {
          mudouGrupo = widget.getSortValue!(prev).trim() != widget.getSortValue!(task).trim();
        } catch (_) {}
      }
    }

    void toggleExpansion() {
      final newState = !isExpanded;
      if (widget.onTaskExpanded != null) {
        widget.onTaskExpanded!(task.id, newState);
      } else {
        setState(() {
          if (newState) _localExpandedTasks.add(task.id); else _localExpandedTasks.remove(task.id);
        });
      }
    }

    final rowController = _getRowController(index);

    // Sincronizar posição horizontal ao montar
    if (_hasInitializedScroll && _ganttHorizController.hasClients) {
      final target = _ganttHorizController.offset;
      if (rowController.hasClients) {
        if ((rowController.offset - target).abs() > 1.0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (rowController.hasClients) {
              try {
                rowController.jumpTo(target.clamp(0.0, rowController.position.maxScrollExtent));
              } catch (_) {}
            }
          });
        }
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (rowController.hasClients && mounted) {
            final targetPost = _ganttHorizController.hasClients ? _ganttHorizController.offset : target;
            if ((rowController.offset - targetPost).abs() > 1.0) {
              try {
                rowController.jumpTo(targetPost.clamp(0.0, rowController.position.maxScrollExtent));
              } catch (_) {}
            }
          }
        });
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mudouGrupo) ActivityTableStyle.groupDivider(context),
        SizedBox(
          height: 50,
          child: Row(
            children: [
              // ── Painel da tabela (largura fixa) ───────────────────────────
              _tablePane(
                isMobile,
                _buildTableRowPanel(
                  task, isMobile, isSubtask, hasSubtasks, isExecutorRow, isFrotaRow,
                  hasExecutorPeriods, hasFrotaPeriods, isExpanded, statusBg, subtasksCount, toggleExpansion,
                ),
              ),
              // ── Divisor visual ────────────────────────────────────────────
              Container(width: 1, color: Colors.grey[300]),
              // ── Painel do Gantt (scroll horizontal) ───────────────────────
              Expanded(
                child: _buildGanttRowPanel(
                  task, index, isSubtask, hasSubtasks, isExecutorRow, isFrotaRow,
                  hasExecutorPeriods, hasFrotaPeriods,
                  isExpanded, periods, periodWidth, totalWidth, todayOffset,
                  rowController, toggleExpansion, hierarchicalTasks,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // Painel da tabela (linha)
  // =========================================================================

  void _onColumnsChanged() {
    if (mounted) setState(() {});
  }

  _TableColWidths _tableColWidths(bool isMobile) => _TableColWidths(isMobile);
  double _calcTableWidth(bool isMobile) =>
      TaskTableColumnService.instance.calculateTotalWidth(isMobile) +
      (_selectionMode ? kTaskBatchSelectionColumnWidth : 0.0);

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
      onAfterApply: () async {
        if (widget.onBatchDatesShifted != null) {
          await widget.onBatchDatesShifted!();
        } else {
          widget.onTasksUpdated?.call();
        }
      },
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
        onAfterUndo: () async {
          if (widget.onBatchDatesShifted != null) {
            await widget.onBatchDatesShifted!();
          } else {
            widget.onTasksUpdated?.call();
          }
        },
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

  Widget _buildTaskTitleCell(
    Task task,
    double width,
    bool isMobile, {
    required bool isSubtask,
    required bool isExecutorRow,
    required bool isFrotaRow,
    required Color statusBg,
  }) {
    return ActivityGanttTaskTitleCell(
      task: task,
      width: width,
      isMobile: isMobile,
      isSubtask: isSubtask,
      isExecutorRow: isExecutorRow,
      isFrotaRow: isFrotaRow,
    );
  }

  Widget _buildTableRowPanel(
    Task task,
    bool isMobile,
    bool isSubtask,
    bool hasSubtasks,
    bool isExecutorRow,
    bool isFrotaRow,
    bool hasExecutorPeriods,
    bool hasFrotaPeriods,
    bool isExpanded,
    Color statusBg,
    int subtasksCount,
    VoidCallback toggleExpansion,
  ) {
    final w = _tableColWidths(isMobile);
    final visibleCols = TaskTableColumnService.instance.visibleColumns;
    final baseId = task.id.split('_executor_').first.split('_frota_').first;
    final taskWarnings = (widget.warningsByTaskId ?? {})[baseId] ?? [];

    final statusAccent = !isExecutorRow && !isFrotaRow && !isSubtask
        ? ActivityTableStyle.statusAccentLeftBorder(_getStatusBadgeColor(task.status))
        : null;
    final rowBox = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (_selectionMode) {
              _toggleTaskSelection(task);
            } else {
              widget.onTaskSelected?.call(task);
            }
          },
          hoverColor: Colors.transparent,
          child: ValueListenableBuilder<String?>(
            valueListenable: _hoveredTaskId,
            builder: (context, hoveredId, child) {
              final isHovered = hoveredId == task.id;
              final isSelectedRow = widget.selectedTaskId != null &&
                  !isExecutorRow &&
                  !isFrotaRow &&
                  task.id == widget.selectedTaskId;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final hoverTint = isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFF1E3A5F).withValues(alpha: 0.07);
              final selectedTint = isDark
                  ? const Color(0xFF3B82F6).withValues(alpha: 0.18)
                  : const Color(0xFF2563EB).withValues(alpha: 0.10);
              final selectedBorderColor =
                  isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
              var rowBg = isSelectedRow
                  ? Color.alphaBlend(selectedTint, statusBg)
                  : statusBg;
              if (isHovered) {
                rowBg = Color.alphaBlend(hoverTint, rowBg);
              }
              return Semantics(
                selected: isSelectedRow,
                child: Container(
                  key: isSelectedRow
                      ? ValueKey('selected_table_row_${task.id}')
                      : null,
                  height: 50,
                  decoration: BoxDecoration(
                    color: rowBg,
                    border: Border(
                      top: isSelectedRow
                          ? BorderSide(color: selectedBorderColor, width: 1.5)
                          : BorderSide.none,
                      bottom: isSelectedRow
                          ? BorderSide(color: selectedBorderColor, width: 1.5)
                          : ActivityTableStyle.taskRowHorizontalBorder(context),
                      left: isSelectedRow
                          ? BorderSide(color: selectedBorderColor, width: 4)
                          : isExecutorRow
                          ? BorderSide(color: Colors.orange[400]!, width: 4)
                          : isFrotaRow
                          ? BorderSide(color: Colors.green[500]!, width: 4)
                          : isSubtask
                          ? BorderSide(color: Colors.blue[400]!, width: 4)
                          : (statusAccent ?? BorderSide.none),
                    ),
                  ),
                  child: child,
                ),
              );
            },
            child: SizedBox(
                width: _calcTableWidth(isMobile),
                child: Row(
                  children: [
                    if (_selectionMode)
                      TaskBatchCheckboxRowCell(
                        taskId: task.id,
                        visible: !isExecutorRow && !isFrotaRow,
                        selected: _selectedTaskIds.contains(task.id),
                        onChanged: (_) => _toggleTaskSelection(task),
                      ),
                    if (visibleCols.contains(TaskTableColumn.acoes))
                      _buildActionsCell(task, w.acoes, isMobile),
                    if (visibleCols.contains(TaskTableColumn.status))
                      _buildStatusCell(task, w.status, isMobile, hasSubtasks, isSubtask,
                          isExecutorRow, isFrotaRow, hasExecutorPeriods, hasFrotaPeriods, isExpanded, subtasksCount, toggleExpansion),
                    if (visibleCols.contains(TaskTableColumn.local))
                      _buildCell(
                        task.locais.isNotEmpty ? task.locais.join(', ') : '',
                        w.local,
                        isMobile,
                        hasColoredBackground: statusBg != Colors.white,
                        isSubtask: isExecutorRow || isFrotaRow,
                        fontWeight: FontWeight.w600,
                      ),
                    if (visibleCols.contains(TaskTableColumn.tipo))
                      _buildCell(
                        task.tipo,
                        w.tipo,
                        isMobile,
                        hasColoredBackground: statusBg != Colors.white,
                        isSubtask: isExecutorRow || isFrotaRow,
                        secondary: true,
                      ),
                    if (visibleCols.contains(TaskTableColumn.tarefa))
                      _buildTaskTitleCell(
                        task,
                        w.tarefa,
                        isMobile,
                        isSubtask: isSubtask,
                        isExecutorRow: isExecutorRow,
                        isFrotaRow: isFrotaRow,
                        statusBg: statusBg,
                      ),
                    if (visibleCols.contains(TaskTableColumn.executor))
                      _buildExecutorTableCell(
                        task,
                        w.executor,
                        isMobile,
                        statusBg: statusBg,
                        isFrotaRow: isFrotaRow,
                        isExecutorRow: isExecutorRow,
                      ),
                    if (visibleCols.contains(TaskTableColumn.coordenador))
                      _buildCell(
                        task.coordenador,
                        w.coordenador,
                        isMobile,
                        hasColoredBackground: statusBg != Colors.white,
                        isSubtask: isExecutorRow || isFrotaRow,
                        secondary: true,
                      ),
                    if (visibleCols.contains(TaskTableColumn.frota))
                      isExecutorRow
                          ? _buildCell('—', w.frota, isMobile)
                          : _buildFrotaCell(task, w.frota, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.chat))
                      _buildChatCell(task, w.chat, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.anexos))
                      _buildIconCountCell(
                        Icons.attach_file,
                        _anexosCount[task.id] ?? 0,
                        w.anexos, isMobile, statusBg,
                      ),
                    if (visibleCols.contains(TaskTableColumn.nota))
                      _buildNotaSAPCell(task, w.notasSAP, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.ordem))
                      _buildOrdemCell(task, w.ordens, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.at))
                      _buildATCell(task, w.ats, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.si))
                      _buildSICell(task, w.sis, isMobile, statusBg),
                    if (visibleCols.contains(TaskTableColumn.alertas))
                      _buildAlertasCell(task, w.alertas, isMobile, statusBg, taskWarnings),
                    if (visibleCols.contains(TaskTableColumn.apoios))
                      SizedBox(
                        width: w.apoios,
                        height: 50,
                        child: Center(
                          child: isExecutorRow
                              ? const Text('—')
                              : AnimatedBuilder(
                                  animation: widget.apoioController ?? ChangeNotifier(),
                                  builder: (ctx, _) {
                                    final ctrl = widget.apoioController;
                                    if (ctrl == null) {
                                      return const Text('—');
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
          ),
        ),
      );
    return SizedBox(
      width: _calcTableWidth(isMobile),
      child: MouseRegion(
        onEnter: (_) => _hoveredTaskId.value = task.id,
        onExit: (_) {
          if (_hoveredTaskId.value == task.id) _hoveredTaskId.value = null;
        },
        child: rowBox,
      ),
    );
  }

  // ── Banner de filtro de conflito e célula de executores ───────────────────

  /// Filtra os aceites de conflito exibidos para mostrar apenas os que pertencem
  /// às atividades do recorte atual (Regional/Divisão/Segmento do usuário e período visível).
  List<ConflictAcceptance> get _scopedAcceptedConflicts {
    if (_acceptedConflicts.isEmpty) return const [];
    final scopedTasks = <Task>[
      ...widget.tasks,
      ..._loadedSubtasks.values.expand((l) => l),
    ];
    if (scopedTasks.isEmpty) return const [];

    final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
    final scopedIdsInPeriod = <String>{};
    for (final t in scopedTasks) {
      final tStart = DateTime(t.dataInicio.year, t.dataInicio.month, t.dataInicio.day);
      final tEnd = DateTime(t.dataFim.year, t.dataFim.month, t.dataFim.day);
      if (!tEnd.isBefore(periodStart) && !tStart.isAfter(periodEnd)) {
        scopedIdsInPeriod.add(t.id);
      }
    }
    if (scopedIdsInPeriod.isEmpty) return const [];

    return _acceptedConflicts
        .where((a) => scopedIdsInPeriod.contains(a.taskIdA) || scopedIdsInPeriod.contains(a.taskIdB))
        .toList();
  }

  Future<void> _openAcceptedConflictsDialog() async {
    final cs = widget.conflictService;
    if (cs == null) return;
    final list = await cs.getActiveAcceptances(forceRefresh: true);
    if (!mounted) return;
    setState(() => _acceptedConflicts = list);

    final scopedList = _scopedAcceptedConflicts;
    final allTasks = <Task>[
      ...(widget.tasksForConflictDetection ?? widget.tasks),
      ..._loadedSubtasks.values.expand((l) => l),
    ];

    await ConflictAcceptancesListDialog.show(
      context,
      acceptances: scopedList,
      allTasks: allTasks,
      onRevoke: (acceptance) async {
        await cs.revokeAcceptance(
          acceptance.id,
          revokedBy: widget.currentUserId,
        );
        TaskWarningsService.invalidateCache();
        await _loadBackendConflicts(forceRefresh: true);
        widget.onConflictsLoaded?.call();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Aceite revogado para ${acceptance.resourceNome.isNotEmpty ? acceptance.resourceNome : acceptance.resourceId}.'),
            ),
          );
        }
      },
    );
  }

  Future<void> _handleAcceptConflictForTask(
    Task task,
    DateTime day,
    DayConflictDetails? execDetails, {
    required bool hasExecutorConflict,
    required bool hasFrotaConflict,
  }) async {
    final cs = widget.conflictService;
    if (cs == null) return;

    final realTaskId = (task.id.contains('_executor_') || task.id.contains('_frota_'))
        ? (task.parentId ?? task.id)
        : task.id;
    final dayKey =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

    final candidates = <ConflictAcceptanceCandidate>[];
    final seenCandidateKeys = <String>{};

    void addCandidate(ConflictAcceptanceCandidate c) {
      final pair = ConflictAcceptance.canonicalPair(c.taskIdA, c.taskIdB);
      final key = '${c.resourceType}|${c.resourceId.toLowerCase()}|${pair.$1}|${pair.$2}';
      if (seenCandidateKeys.add(key)) {
        candidates.add(c);
      }
    }

    // 1. Candidatos de Executor
    if (hasExecutorConflict) {
      var dayEvents = _eventsByDayFromBackend?[dayKey] ?? [];
      if (dayEvents.isEmpty) {
        final execIds = _getExecutorIdsForConflictLookup(task);
        final fetched = await cs.getExecutionEventsForRange(
          day,
          day,
          executorIds: execIds.isNotEmpty ? execIds.toList() : null,
        );
        dayEvents = fetched[dayKey] ?? [];
      }

      final targetIds = <String>{
        for (final id in task.executorIds)
          if (id.trim().isNotEmpty) id.trim().toLowerCase(),
        for (final ep in task.executorPeriods)
          if (ep.executorId.trim().isNotEmpty) ep.executorId.trim().toLowerCase(),
      };
      if (execDetails != null) {
        for (final id in execDetails.executorIds) {
          if (id.trim().isNotEmpty) targetIds.add(id.trim().toLowerCase());
        }
      }

      final idToName = _executorIdToNameMap();
      final byExec = <String, List<ExecutionEventFromBackend>>{};
      for (final ev in dayEvents) {
        final eid = ev.executorId.trim().toLowerCase();
        if (targetIds.isNotEmpty && !targetIds.contains(eid)) continue;
        byExec.putIfAbsent(eid, () => []).add(ev);
      }

      for (final entry in byExec.entries) {
        final group = entry.value;
        final currentEvents = group.where((e) => e.taskId == realTaskId).toList();
        final otherEvents = group.where((e) => e.taskId != realTaskId && e.taskId.isNotEmpty).toList();
        if (otherEvents.isEmpty) continue;

        final curLocs = currentEvents.map((e) => e.locationKey.trim().toLowerCase()).toSet();
        for (final other in otherEvents) {
          final otherLoc = other.locationKey.trim().toLowerCase();
          if (curLocs.isNotEmpty && curLocs.contains(otherLoc)) continue;
          if (ConflictService.isPairAccepted(
            _acceptedConflicts,
            resourceType: 'EXECUTOR',
            resourceId: entry.key,
            taskA: realTaskId,
            taskB: other.taskId,
          )) {
            continue;
          }
          final execNome = other.executorNome.trim().isNotEmpty
              ? other.executorNome.trim()
              : (idToName[other.executorId] ?? idToName[entry.key] ?? entry.key);
          addCandidate(
            ConflictAcceptanceCandidate(
              resourceType: 'EXECUTOR',
              resourceId: other.executorId.trim().isNotEmpty ? other.executorId.trim() : entry.key,
              resourceNome: execNome,
              taskIdA: realTaskId,
              taskIdB: other.taskId,
              otherTaskDescription: other.description,
            ),
          );
        }
      }

      // Fallback local se backend não retornou eventos
      if (candidates.isEmpty) {
        final pool = <Task>[
          ...(widget.tasksForConflictDetection ?? widget.tasks),
          ..._loadedSubtasks.values.expand((l) => l),
        ];
        final localEvents = ConflictDetection.getExecutionEventsForDay(pool, day, pool);
        final currentEvents = localEvents.where((e) => e.taskId == realTaskId).toList();
        for (final curEv in currentEvents) {
          for (final otherEv in localEvents) {
            if (otherEv.taskId == realTaskId) continue;
            if (ConflictService.normalizeExecutorKey(curEv.executorId) !=
                ConflictService.normalizeExecutorKey(otherEv.executorId)) continue;
            if (curEv.locationKey == otherEv.locationKey) continue;
            if (ConflictService.isPairAccepted(
              _acceptedConflicts,
              resourceType: 'EXECUTOR',
              resourceId: curEv.executorId,
              taskA: realTaskId,
              taskB: otherEv.taskId,
            )) {
              continue;
            }
            final execNome = idToName[curEv.executorId] ??
                idToName[curEv.executorId.toLowerCase()] ??
                curEv.executorId;
            addCandidate(
              ConflictAcceptanceCandidate(
                resourceType: 'EXECUTOR',
                resourceId: curEv.executorId,
                resourceNome: execNome,
                taskIdA: realTaskId,
                taskIdB: otherEv.taskId,
                otherTaskDescription: otherEv.description,
              ),
            );
          }
        }
      }
    }

    // 2. Candidatos de Frota
    if (hasFrotaConflict) {
      var fleetEvents = _fleetEventsByDayFromBackend?[dayKey] ?? [];
      if (fleetEvents.isEmpty && task.frotaIds.isNotEmpty) {
        final fetched = await cs.getFleetExecutionEventsForRange(
          day,
          day,
          frotaIds: task.frotaIds,
        );
        fleetEvents = fetched[dayKey] ?? [];
      }
      final frotaSet = task.frotaIds.map((f) => f.trim().toLowerCase()).toSet();
      final byFrota = <String, List<FleetExecutionEventFromBackend>>{};
      for (final ev in fleetEvents) {
        final fid = ev.frotaId.trim().toLowerCase();
        if (frotaSet.isNotEmpty && !frotaSet.contains(fid)) continue;
        byFrota.putIfAbsent(fid, () => []).add(ev);
      }

      for (final entry in byFrota.entries) {
        final group = entry.value;
        final curLocs = group
            .where((e) => e.taskId == realTaskId)
            .map((e) => e.locationKey.trim().toLowerCase())
            .toSet();
        for (final other in group) {
          if (other.taskId == realTaskId || other.taskId.isEmpty) continue;
          if (curLocs.isNotEmpty && curLocs.contains(other.locationKey.trim().toLowerCase())) {
            continue;
          }
          if (ConflictService.isPairAccepted(
            _acceptedConflicts,
            resourceType: 'FROTA',
            resourceId: entry.key,
            taskA: realTaskId,
            taskB: other.taskId,
          )) {
            continue;
          }
          addCandidate(
            ConflictAcceptanceCandidate(
              resourceType: 'FROTA',
              resourceId: other.frotaId.trim().isNotEmpty ? other.frotaId.trim() : entry.key,
              resourceNome: other.frotaNome.trim().isNotEmpty ? other.frotaNome.trim() : entry.key,
              taskIdA: realTaskId,
              taskIdB: other.taskId,
              otherTaskDescription: other.description,
            ),
          );
        }
      }
    }

    if (!mounted) return;
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível identificar pares pendentes de conflito para aceitar.'),
        ),
      );
      return;
    }

    final result = await ConflictAcceptanceDialog.show(
      context,
      currentTaskTitle: task.tarefa,
      day: day,
      candidates: candidates,
    );
    if (result == null || result.selected.isEmpty || !mounted) return;

    try {
      await cs.acceptConflictPairs(
        result.selected.map((c) => c.toDraft()).toList(),
        reason: result.reason,
        acceptedBy: widget.currentUserId,
        acceptedByName: widget.currentUserName,
      );
      TaskWarningsService.invalidateCache();
      await _loadBackendConflicts(forceRefresh: true);
      widget.onConflictsLoaded?.call();
      if (!mounted) return;

      // Se estava no filtro de conflitos ativo, atualiza o banner/filtro imediatamente
      if (widget.conflictFilterTaskIds != null) {
        final remaining = _getDayConflictDetails(task, day);
        final frotaRemaining = _hasUnacceptedFleetConflictOnDay(task, day, _getFleetIdsForTask(task));
        if (remaining == null && (!hasFrotaConflict || !frotaRemaining)) {
          setState(() {
            _activeConflictFilterDay = null;
            _activeConflictFilterExecutorNames = [];
            _activeConflictFilterExecutorIds = {};
            _activeConflictFilterDescriptions = [];
          });
          widget.onFilterConflictTasks?.call(null);
        } else if (remaining != null) {
          setState(() {
            _activeConflictFilterExecutorNames = remaining.executorNames;
            _activeConflictFilterExecutorIds = remaining.executorIds;
            _activeConflictFilterDescriptions = remaining.descriptions;
          });
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.selected.length} ${result.selected.length == 1 ? 'conflito aceito' : 'conflitos aceitos'} com sucesso.',
          ),
          backgroundColor: Colors.green[700],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar aceite de conflito: $e'),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  Future<void> _enrichConflictFilterFromBackend(
    Set<String> initialTaskIds,
    DateTime day, {
    Set<String>? executorIds,
    List<String>? executorNames,
  }) async {
    final cs = widget.conflictService;
    if (cs == null) return;
    try {
      final execIdsParam = (executorIds != null && executorIds.isNotEmpty)
          ? executorIds.where((id) => _uuidRegex.hasMatch(id.trim())).toList()
          : null;
      final eventsByDay = await cs.getExecutionEventsForRange(
        day,
        day,
        executorIds: (execIdsParam != null && execIdsParam.isNotEmpty) ? execIdsParam : null,
      );
      if (!mounted || widget.conflictFilterTaskIds == null) return;

      final dayKey =
          '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final dayEvents = eventsByDay[dayKey] ?? [];
      if (dayEvents.isEmpty) return;

      final targetIds = (executorIds ?? {}).map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
      final targetNames = (executorNames ?? [])
          .map((n) => ConflictService.normalizeExecutorKey(n))
          .where((n) => n.isNotEmpty)
          .toSet();

      final matchedEvents = dayEvents.where((e) {
        if (targetIds.isNotEmpty && targetIds.contains(e.executorId.trim().toLowerCase())) {
          return true;
        }
        if (targetNames.isNotEmpty && targetNames.contains(ConflictService.normalizeExecutorKey(e.executorNome))) {
          return true;
        }
        return false;
      }).toList();

      if (matchedEvents.isEmpty) return;

      final enrichedIds = <String>{...initialTaskIds};
      final descs = <String>{};
      for (final ev in matchedEvents) {
        if (ev.taskId.isNotEmpty) enrichedIds.add(ev.taskId);
        final execNome = ev.executorNome.trim().isNotEmpty ? ev.executorNome.trim() : ev.executorId;
        descs.add('$execNome • ${ev.description}');
      }

      if (mounted && widget.conflictFilterTaskIds != null) {
        setState(() {
          if (descs.isNotEmpty) {
            _activeConflictFilterDescriptions = descs.toList()..sort();
          }
        });
        if (enrichedIds.length > initialTaskIds.length) {
          widget.onFilterConflictTasks?.call(enrichedIds);
        }
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao enriquecer filtro de conflito: $e');
    }
  }

  Widget _buildConflictFilterBanner(int visibleRowsCount) {
    final dayStr = _activeConflictFilterDay != null
        ? '${_activeConflictFilterDay!.day.toString().padLeft(2, '0')}/${_activeConflictFilterDay!.month.toString().padLeft(2, '0')}/${_activeConflictFilterDay!.year}'
        : null;
    final execNames = _activeConflictFilterExecutorNames;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        border: Border(
          bottom: BorderSide(color: Colors.red[200]!, width: 1),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: Colors.red[700]),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  dayStr != null
                      ? 'Conflito de agenda em $dayStr'
                      : 'Filtro de conflito de agenda ativo',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.red[900],
                  ),
                ),
                if (execNames.isNotEmpty) ...[
                  Text(
                    'Executor(es) em conflito:',
                    style: TextStyle(fontSize: 12, color: Colors.red[800]),
                  ),
                  ...execNames.map(
                    (name) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red[700],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
                Text(
                  '($visibleRowsCount ${visibleRowsCount == 1 ? 'linha exibida' : 'linhas exibidas'})',
                  style: TextStyle(fontSize: 11, color: Colors.red[700]),
                ),
                if (_activeConflictFilterDescriptions.isNotEmpty)
                  Text(
                    '• ${_activeConflictFilterDescriptions.join('  |  ')}',
                    style: TextStyle(fontSize: 11, color: Colors.red[900]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _activeConflictFilterDay = null;
                _activeConflictFilterExecutorNames = [];
                _activeConflictFilterExecutorIds = {};
                _activeConflictFilterDescriptions = [];
              });
              widget.onFilterConflictTasks?.call(null);
            },
            icon: Icon(Icons.close, size: 15, color: Colors.red[800]),
            label: Text(
              'Limpar filtro',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.red[800],
              ),
            ),
            style: TextButton.styleFrom(
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
                side: BorderSide(color: Colors.red[300]!),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Verifica quais executores da [task] têm conflito conhecido (respeitando aceites).
  Set<String> _getConflictingExecutorKeysForTask(Task task) {
    final keys = <String>{};

    if (_conflictMapFromBackend != null && widget.scale == GanttScale.daily) {
      final execIds = _getExecutorIdsForTask(task);
      final filterDay = _activeConflictFilterDay;

      if (widget.conflictFilterTaskIds != null && filterDay != null) {
        if (_acceptedConflicts.isNotEmpty || _eventsByDayFromBackend != null) {
          final details = _getDayConflictDetails(task, filterDay);
          if (details != null) {
            for (final eid in details.executorIds) {
              keys.add(eid.toLowerCase());
            }
            for (final name in details.executorNames) {
              keys.add(ConflictService.normalizeExecutorKey(name));
            }
          }
          return keys;
        }
        final dayKeyFilter =
            '${filterDay.year}-${filterDay.month.toString().padLeft(2, '0')}-${filterDay.day.toString().padLeft(2, '0')}';
        for (final eid in execIds) {
          final info = _conflictMapFromBackend!['${eid.toLowerCase()}_$dayKeyFilter'] ??
              _conflictMapFromBackend!['${ConflictService.normalizeExecutorKey(eid)}_$dayKeyFilter'];
          if (info?.hasConflict ?? false) {
            keys.add(eid.toLowerCase());
            keys.add(ConflictService.normalizeExecutorKey(eid));
          }
        }
        return keys;
      } else {
        // Verifica apenas os dias de EXECUÇÃO da tarefa (mesma regra do Gantt),
        // evitando marcar em vermelho executores cujo conflito está fora da execução desta tarefa.
        final execDays = <DateTime>[];
        if (task.ganttSegments.isEmpty) {
          var cur = DateTime(task.dataInicio.year, task.dataInicio.month, task.dataInicio.day);
          final endNorm = DateTime(task.dataFim.year, task.dataFim.month, task.dataFim.day);
          int guard = 0;
          while (!cur.isAfter(endNorm) && guard < 60) {
            execDays.add(cur);
            cur = cur.add(const Duration(days: 1));
            guard++;
          }
        } else {
          for (final seg in task.ganttSegments) {
            final tipo = (seg.tipoPeriodo ?? '').toUpperCase();
            if (tipo == 'PLANEJAMENTO' || tipo == 'DESLOCAMENTO') continue;
            var cur = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
            final segEnd = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
            int guard = 0;
            while (!cur.isAfter(segEnd) && guard < 60) {
              execDays.add(cur);
              cur = cur.add(const Duration(days: 1));
              guard++;
            }
          }
        }

        for (final cur in execDays) {
          if (_eventsByDayFromBackend != null) {
            final details = _getDayConflictDetails(task, cur);
            if (details != null) {
              for (final eid in details.executorIds) {
                keys.add(eid.toLowerCase());
              }
              for (final name in details.executorNames) {
                keys.add(ConflictService.normalizeExecutorKey(name));
              }
            }
          } else {
            final dk = '${cur.year}-${cur.month.toString().padLeft(2, '0')}-${cur.day.toString().padLeft(2, '0')}';
            for (final eid in execIds) {
              final info = _conflictMapFromBackend!['${eid.toLowerCase()}_$dk'] ??
                  _conflictMapFromBackend!['${ConflictService.normalizeExecutorKey(eid)}_$dk'];
              if (info?.hasConflict ?? false) {
                keys.add(eid.toLowerCase());
                keys.add(ConflictService.normalizeExecutorKey(eid));
              }
            }
          }
        }
      }
    }
    return keys;
  }

  Widget _buildExecutorTableCell(
    Task task,
    double width,
    bool isMobile, {
    required Color statusBg,
    required bool isFrotaRow,
    required bool isExecutorRow,
  }) {
    if (isFrotaRow || task.equipeExecutores?.isNotEmpty == true) {
      final text = isFrotaRow
          ? '—'
          : '${task.equipes.isNotEmpty ? task.equipes.join(', ') : ''} (${task.equipeExecutores!.length})';
      return _buildCell(
        text,
        width,
        isMobile,
        hasColoredBackground: statusBg != Colors.white,
        maxLines: 2,
        softWrap: true,
        overflow: TextOverflow.fade,
        fontWeight: isExecutorRow ? FontWeight.bold : null,
      );
    }

    final names = task.executores.isNotEmpty
        ? task.executores
        : (task.executor.trim().isNotEmpty
            ? task.executor.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
            : <String>[]);

    if (names.isEmpty) {
      return _buildCell(
        '',
        width,
        isMobile,
        hasColoredBackground: statusBg != Colors.white,
        fontWeight: isExecutorRow ? FontWeight.bold : null,
      );
    }

    final conflictingKeys = _getConflictingExecutorKeysForTask(task);
    if (conflictingKeys.isEmpty) {
      return _buildCell(
        names.join(', '),
        width,
        isMobile,
        hasColoredBackground: statusBg != Colors.white,
        maxLines: 2,
        softWrap: true,
        overflow: TextOverflow.fade,
        fontWeight: isExecutorRow ? FontWeight.bold : null,
      );
    }

    final baseColor = ActivityTableStyle.primaryCellColor(context);
    final fontSize = isMobile ? 10.0 : 11.5;

    final conflictingEntries = <String>[];
    final normalEntries = <String>[];

    for (var i = 0; i < names.length; i++) {
      final name = names[i];
      final normName = ConflictService.normalizeExecutorKey(name);
      final execId = i < task.executorIds.length ? task.executorIds[i].trim().toLowerCase() : '';
      final isConflicting = conflictingKeys.contains(normName) ||
          (execId.isNotEmpty && conflictingKeys.contains(execId));
      if (isConflicting) {
        conflictingEntries.add(name);
      } else {
        normalEntries.add(name);
      }
    }

    final orderedEntries = <({String name, bool isConflicting})>[
      ...conflictingEntries.map((n) => (name: n, isConflicting: true)),
      ...normalEntries.map((n) => (name: n, isConflicting: false)),
    ];

    final spans = <InlineSpan>[];
    for (var i = 0; i < orderedEntries.length; i++) {
      final entry = orderedEntries[i];
      if (i > 0) {
        spans.add(TextSpan(text: ', ', style: TextStyle(fontSize: fontSize, color: baseColor)));
      }
      if (entry.isConflicting) {
        spans.add(
          TextSpan(
            text: entry.name,
            style: TextStyle(
              fontSize: fontSize,
              color: Colors.red[700],
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: entry.name,
            style: TextStyle(
              fontSize: fontSize,
              color: baseColor,
              fontWeight: isExecutorRow ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        );
      }
    }

    return SizedBox(
      width: width,
      height: 50,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 6),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5)),
        ),
        alignment: Alignment.centerLeft,
        child: RichText(
          text: TextSpan(children: spans),
          maxLines: 2,
          overflow: TextOverflow.fade,
        ),
      ),
    );
  }

  // ── Células da tabela ─────────────────────────────────────────────────────

  Widget _buildCell(
    String text,
    double width,
    bool isMobile, {
    bool hasColoredBackground = false,
    bool isSubtask = false,
    int? maxLines,
    bool softWrap = false,
    TextOverflow overflow = TextOverflow.ellipsis,
    FontWeight? fontWeight,
    IconData? icon,
    Color? iconColor,
    bool secondary = false,
  }) {
    final baseTextColor = ActivityTableStyle.primaryCellColor(context);
    final cell = Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 6),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: isMobile ? 12 : 14, color: iconColor ?? ActivityTableStyle.inactiveIconColor(context, Colors.grey[400]!)),
            if (text.isNotEmpty) SizedBox(width: isMobile ? 2 : 4),
          ],
          if (text.isNotEmpty)
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: isMobile ? 10 : 11,
                  color: secondary
                      ? ActivityTableStyle.secondaryMetaColor(context)
                      : baseTextColor,
                  fontWeight: fontWeight,
                  fontStyle: isSubtask ? FontStyle.italic : FontStyle.normal,
                ),
                overflow: overflow,
                maxLines: maxLines,
                softWrap: softWrap,
              ),
            ),
        ],
      ),
    );
    if (width > 0) return SizedBox(width: width, child: cell);
    return cell;
  }

  Widget _buildIconCountCell(IconData icon, int count, double width, bool isMobile, Color statusBg) {
    return SizedBox(
      width: width,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isMobile ? 12 : 14, color: count > 0 ? Colors.green : ActivityTableStyle.inactiveIconColor(context, Colors.grey[400]!)),
            if (count > 0)
              Padding(
                padding: EdgeInsets.only(left: isMobile ? 2 : 4),
                child: Text('$count', style: TextStyle(fontSize: isMobile ? 9 : 10, color: statusBg != Colors.white ? Colors.grey[800] : Colors.black87)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCell(Task task, double width, bool isMobile) {
    return SizedBox(
      width: width,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
        child: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onSelected: (val) {
            final baseId = task.id.split('_executor_').first.split('_frota_').first;
            final originalTask = widget.tasks
                    .where((t) => t.id == baseId)
                    .firstOrNull ??
                task.copyWith(id: baseId);
            
            // Extract executor ID if it's an executor row
            String? executorId;
            if (task.id.contains('_executor_')) {
              final parts = task.id.split('_executor_');
              if (parts.length > 1) {
                executorId = parts[1];
              }
            }
            
            switch (val) {
              case 'view': widget.onTaskSelected?.call(originalTask); break;
              case 'edit': if (widget.canEdit) widget.onEdit?.call(originalTask, executorIdToEdit: executorId); break;
              case 'delete': if (widget.canEdit) widget.onDelete?.call(originalTask); break;
              case 'duplicate': if (widget.canEdit) widget.onDuplicate?.call(originalTask); break;
              case 'subtask': if (widget.canEdit) widget.onCreateSubtask?.call(originalTask); break;
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'view', child: Row(children: [Icon(Icons.visibility, size: 18, color: Colors.blue), SizedBox(width: 8), Text('Visualizar')])),
            if (widget.canEdit) ...[
              const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18, color: Colors.blue), SizedBox(width: 8), Text('Editar')])),
              const PopupMenuItem(value: 'duplicate', child: Row(children: [Icon(Icons.copy, size: 18, color: Colors.orange), SizedBox(width: 8), Text('Duplicar')])),
              if (task.isMainTask) const PopupMenuItem(value: 'subtask', child: Row(children: [Icon(Icons.add_task, size: 18, color: Colors.green), SizedBox(width: 8), Text('Inserir Subtarefa')])),
              const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, size: 18, color: Colors.red), SizedBox(width: 8), Text('Excluir')])),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCell(
    Task task, double width, bool isMobile, bool hasSubtasks, bool isSubtask,
    bool isExecutorRow, bool isFrotaRow, bool hasExecutorPeriods, bool hasFrotaPeriods,
    bool isExpanded, int subtasksCount, VoidCallback toggleExpansion,
  ) {
    final badge = _getStatusBadgeColor(task.status);
    final hasChildren = hasSubtasks || hasExecutorPeriods || hasFrotaPeriods;
    final isChildRow = isSubtask || isExecutorRow || isFrotaRow;

    return SizedBox(
      width: width,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 2 : 4, vertical: isMobile ? 4 : 8),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasChildren)
              IconButton(
                icon: Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: isMobile ? 16 : 18,
                  color: Colors.blue[700],
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: toggleExpansion,
              )
            else if (isChildRow)
              Padding(
                padding: EdgeInsets.only(left: isMobile ? 10 : 14),
                child: Icon(Icons.subdirectory_arrow_right, size: isMobile ? 13 : 15, color: Colors.grey[600]),
              )
            else
              const SizedBox(width: 8),
            const SizedBox(width: 4),
            Tooltip(
              message: _statusMap[task.status]?.status ?? task.status,
              child: Container(
                width: isMobile ? 10 : 12,
                height: isMobile ? 10 : 12,
                decoration: BoxDecoration(
                  color: (isExecutorRow || isFrotaRow) ? badge.withValues(alpha: 0.6) : badge,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrotaCell(Task task, double width, bool isMobile, Color statusBg) {
    final count = _frotasCount[task.id] ?? 0;
    final fallback = task.frotaIds.isNotEmpty ? task.frotaIds.length : (task.frota.isNotEmpty && task.frota != '-N/A-' ? 1 : 0);
    final computed = count > 0 ? count : fallback;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: computed > 0 ? () => _mostrarFrotas(task) : null,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
          decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.local_shipping, size: isMobile ? 12 : 14, color: computed > 0 ? Colors.green : ActivityTableStyle.inactiveIconColor(context, Colors.grey[400]!)),
            if (computed > 0) Padding(padding: EdgeInsets.only(left: isMobile ? 2 : 4), child: Text('$computed', style: TextStyle(fontSize: isMobile ? 9 : 10))),
          ]),
        ),
      ),
    );
  }

  Widget _buildChatCell(Task task, double width, bool isMobile, Color statusBg) {
    final count = _mensagensCount[task.id] ?? 0;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () => _abrirChatTarefa(task),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
          decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.chat, size: isMobile ? 12 : 14, color: count > 0 ? Colors.green : ActivityTableStyle.inactiveIconColor(context, Colors.grey[400]!)),
            if (count > 0) Padding(padding: EdgeInsets.only(left: isMobile ? 2 : 4), child: Text('$count', style: TextStyle(fontSize: isMobile ? 9 : 10))),
          ]),
        ),
      ),
    );
  }

  Widget _buildNotaSAPCell(Task task, double width, bool isMobile, Color statusBg) {
    return ActivityGanttSapCounterCell(
      task: task,
      width: width,
      isMobile: isMobile,
      icon: Icons.description,
      count: _notasSAPCount[task.id] ?? 0,
      openCount: _notasNaoEncerradas[task.id] ?? 0,
      onTap: () => _mostrarNotasSAP(task),
      useTolerance: true,
      menorTolerancia: _notasMenorTolerancia[task.id],
    );
  }

  Widget _buildOrdemCell(Task task, double width, bool isMobile, Color statusBg) {
    return ActivityGanttSapCounterCell(
      task: task,
      width: width,
      isMobile: isMobile,
      icon: Icons.list_alt,
      count: _ordensCount[task.id] ?? 0,
      openCount: _ordensNaoEncerradas[task.id] ?? 0,
      onTap: () => _mostrarOrdens(task),
      useTolerance: true,
      menorTolerancia: _ordensMenorTolerancia[task.id],
    );
  }

  Widget _buildATCell(Task task, double width, bool isMobile, Color statusBg) {
    return ActivityGanttSapCounterCell(
      task: task,
      width: width,
      isMobile: isMobile,
      icon: Icons.assignment,
      count: _atsCount[task.id] ?? 0,
      openCount: _atsNaoEncerradas[task.id] ?? 0,
      onTap: () => _mostrarATs(task),
    );
  }

  Widget _buildSICell(Task task, double width, bool isMobile, Color statusBg) {
    final count = _sisCount[task.id] ?? 0;
    final needs = task.precisaSi;
    final color = needs && count == 0
        ? Colors.redAccent
        : count > 0
            ? Colors.teal
            : ActivityTableStyle.inactiveIconColor(context, Colors.grey[400]!);
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () => _mostrarSIs(task),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
          decoration: BoxDecoration(border: Border(right: BorderSide(color: Colors.grey[300]!, width: 0.5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.description, size: isMobile ? 12 : 14, color: color),
            if (count > 0) Padding(padding: EdgeInsets.only(left: isMobile ? 2 : 4), child: Text('$count', style: TextStyle(fontSize: isMobile ? 9 : 10))),
          ]),
        ),
      ),
    );
  }

  Widget _buildAlertasCell(Task task, double width, bool isMobile, Color statusBg, List<TaskWarning> warnings) {
    return ActivityGanttAlertasCell(
      width: width,
      isMobile: isMobile,
      statusBg: statusBg,
      warnings: warnings,
      onTap: () {
        if (warnings.isEmpty) return;
        showWarningsPanel(
          context: context,
          taskTarefaLabel: task.tarefa,
          warnings: warnings,
          task: task,
          allTasks: widget.tasks,
          debugTaskId: task.id,
          debugTaskStatus: task.status,
          debugTaskStatusId: task.statusId,
          onUpdateStatus: () { if (context.mounted) { Navigator.of(context).pop(); widget.onEdit?.call(task); } },
          onAdjustDates: () { if (context.mounted) { Navigator.of(context).pop(); widget.onEdit?.call(task); } },
        );
      },
    );
  }

  // =========================================================================
  // Painel do Gantt (linha)
  // =========================================================================

  Widget _buildGanttRowPanel(
    Task task,
    int index,
    bool isSubtask,
    bool hasSubtasks,
    bool isExecutorRow,
    bool isFrotaRow,
    bool hasExecutorPeriods,
    bool hasFrotaPeriods,
    bool isExpanded,
    List<GanttPeriod> periods,
    double periodWidth,
    double totalWidth,
    double todayOffset,
    ScrollController rowController,
    VoidCallback toggleExpansion,
    List<Task> hierarchicalTasks,
  ) {
    final ganttStack = SizedBox(
      height: 50,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isSubtask
                  ? Colors.blue.withValues(alpha: 0.02)
                  : isExecutorRow
                  ? Colors.orange.withValues(alpha: 0.03)
                  : isFrotaRow
                  ? Colors.green.withValues(alpha: 0.03)
                  : context.tfColors.surface,
              border: Border(
                bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
                left: isExecutorRow
                    ? BorderSide(color: Colors.orange[400]!, width: 4)
                    : isFrotaRow
                    ? BorderSide(color: Colors.green[500]!, width: 4)
                    : isSubtask
                    ? BorderSide(color: Colors.blue[400]!, width: 4)
                    : (hasSubtasks || hasExecutorPeriods || hasFrotaPeriods)
                    ? BorderSide(color: Colors.blue[200]!, width: 2)
                    : BorderSide.none,
              ),
            ),
          ),
          if ((hasSubtasks || hasExecutorPeriods || hasFrotaPeriods) && !isSubtask && !isExecutorRow && !isFrotaRow)
            Positioned(
              left: 4,
              top: 4,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: toggleExpansion,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      border: Border.all(color: Colors.blue[300]!, width: 1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(isExpanded ? Icons.expand_less : Icons.expand_more, size: 16, color: Colors.blue[700]),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.deferToChild,
              onPointerDown: (e) {
                if (e.kind != PointerDeviceKind.mouse) return;
                if (_isSegmentBeingDragged) { _isDraggingFromEmptyArea = false; _isDragging = false; return; }
                bool onSeg = _isClickOnSegment(e.localPosition.dx, task, periods, periodWidth);
                if (!onSeg) { _isDraggingFromEmptyArea = true; _isDragging = true; _lastDragPosition = e.localPosition.dx; }
                else { _isDraggingFromEmptyArea = false; _isDragging = false; }
              },
              onPointerMove: (e) {
                if (_isSegmentBeingDragged) { _isDragging = false; _isDraggingFromEmptyArea = false; return; }
                if (_isDragging && _isDraggingFromEmptyArea && e.kind == PointerDeviceKind.mouse) {
                  final delta = (_lastDragPosition - e.localPosition.dx) * 0.2;
                  _lastDragPosition = e.localPosition.dx;
                  if (rowController.hasClients) {
                    final newOff = (rowController.offset + delta).clamp(0.0, rowController.position.maxScrollExtent);
                    _isHorizScrolling = true;
                    rowController.jumpTo(newOff);
                    if (_ganttHorizController.hasClients) _ganttHorizController.jumpTo(newOff);
                    for (var ctrl in _rowScrollControllers) {
                      if (ctrl != rowController && ctrl.hasClients) ctrl.jumpTo(newOff);
                    }
                    _isHorizScrolling = false;
                  }
                }
              },
              onPointerUp: (_) { _isDragging = false; _isDraggingFromEmptyArea = false; },
              onPointerCancel: (_) { _isDragging = false; _isDraggingFromEmptyArea = false; },
              child: SingleChildScrollView(
                controller: rowController,
                scrollDirection: Axis.horizontal,
                physics: (_isDragging && _isDraggingFromEmptyArea) ? const NeverScrollableScrollPhysics() : const ClampingScrollPhysics(),
                child: SizedBox(
                  width: totalWidth,
                  height: 50,
                  child: Stack(
                    alignment: Alignment.topLeft,
                    fit: StackFit.loose,
                    children: [
                      // Grid de dias
                      ...List.generate(periods.length, (i) {
                        final p = periods[i];
                        final isDay = widget.scale == GanttScale.daily;
                        final isWknd = isDay && _isWeekend(p.start);
                        final isWeekStart = isDay && p.start.weekday == DateTime.monday;
                        final tf = context.tfColors;
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        final ferColor = isDay ? _getHolidayColorForTask(p.start, task) : null;
                        final ferTooltip = isDay ? _getHolidayTooltipForTask(p.start, task) : null;
                        Widget dayCell = Container(
                          decoration: BoxDecoration(
                            color: ferColor ?? (isWknd ? tf.surfaceSecondary : tf.surface),
                            border: Border(
                              right: BorderSide(
                                color: tf.borderSubtle.withValues(alpha: isDark ? 0.5 : 0.65),
                                width: 0.5,
                              ),
                              left: isWeekStart
                                  ? BorderSide(color: tf.borderStrong.withValues(alpha: 0.8), width: 1.0)
                                  : BorderSide.none,
                              bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
                            ),
                          ),
                        );
                        if (ferTooltip != null) {
                          dayCell = Tooltip(
                            message: ferTooltip,
                            child: dayCell,
                          );
                        }
                        return Positioned(
                          left: i * periodWidth,
                          top: 0,
                          bottom: 0,
                          width: periodWidth,
                          child: dayCell,
                        );
                      }),
                      ..._buildGroupSeparators(periods, periodWidth),
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _handleEmptyGanttTap,
                        ),
                      ),
                      // Segmentos (barras), ordenados para manter selecionados e frente visíveis acima de sobreposições
                      ...(() {
                        final rawItems = _getRenderSegments(task);
                        if (!_isSegmentSelectableForGroup(task) ||
                            rawItems.length <= 1) {
                          return rawItems;
                        }
                        final indexed = rawItems.asMap().entries.toList();
                        int priorityFor(int segIdx, int subIdx) {
                          final key = GanttSegmentSelectionKey.fromTaskSegment(
                            task,
                            segIdx,
                            subSegmentIndex: subIdx,
                          );
                          if (_frontSegmentByTaskId[task.id] == key) return 2;
                          if (_selectedSegmentKeys.contains(key)) return 1;
                          return 0;
                        }
                        indexed.sort((a, b) {
                          final pa = priorityFor(
                            a.value.segmentIndex,
                            a.value.subIndex,
                          );
                          final pb = priorityFor(
                            b.value.segmentIndex,
                            b.value.subIndex,
                          );
                          if (pa != pb) return pa.compareTo(pb);
                          return a.key.compareTo(b.key);
                        });
                        return indexed.map((e) => e.value).toList();
                      })().map((item) {
                        final segIdx = item.segmentIndex;
                        final seg = item.segment;
                        final overlappingKeys = _overlappingKeysFor(task, segIdx);
                        final currentSegKey = _isSegmentSelectableForGroup(task)
                            ? GanttSegmentSelectionKey.fromTaskSegment(
                                task,
                                segIdx,
                                subSegmentIndex: item.subIndex,
                              )
                            : null;
                        final start = item.start;
                        final end = item.end;

                        if (end.isBefore(widget.startDate) || start.isAfter(widget.endDate)) {
                          return const SizedBox.shrink();
                        }

                        double startOff, barW;
                        if (start.isBefore(widget.startDate)) {
                          startOff = 0;
                          final adjEnd = end.isAfter(widget.endDate) ? widget.endDate : end;
                          barW = _getBarWidthForRange(widget.startDate, adjEnd, periods, periodWidth);
                        } else {
                          startOff = _getDateOffsetFromPeriods(start, periods, periodWidth);
                          final adjEnd = end.isAfter(widget.endDate) ? widget.endDate : end;
                          barW = _getBarWidthForRange(start, adjEnd, periods, periodWidth);
                        }
                        if (startOff < 0 || barW <= 0) return const SizedBox.shrink();

                        Task? parentTask;
                        if (isSubtask && task.parentId != null) {
                          try { parentTask = hierarchicalTasks.firstWhere((t) => t.id == task.parentId); } catch (_) {}
                        }

                        final segColor = _getSegmentColorByPeriod(seg, task, parentTask: parentTask, isSubtask: isSubtask);
                        final conflictListReady = widget.tasksForConflictDetection?.isNotEmpty ?? false;
                        final backendExecReady = widget.conflictService != null && _conflictMapFromBackend != null;
                        final conflictDays = (widget.scale == GanttScale.daily && (backendExecReady || (conflictListReady && _conflictPaintReady)))
                            ? _getConflictDaysForSegment(task, start, end).toList()
                            : null;
                        final conflictDaysFrota = (widget.scale == GanttScale.daily && _conflictMapFrotaFromBackend != null)
                            ? _getConflictDaysForSegmentFrota(task, start, end).toList()
                            : null;

                        final conflictTooltipMessageByDay = <DateTime, String>{};
                        final conflictTaskIdsByDay = <DateTime, Set<String>>{};
                        final conflictDetailsByDay = <DateTime, DayConflictDetails>{};
                        if (conflictDays != null) {
                          for (final d in conflictDays) {
                            final dayNorm = DateTime(d.year, d.month, d.day);
                            final details = _getDayConflictDetails(task, dayNorm);
                            if (details != null) {
                              conflictDetailsByDay[dayNorm] = details;
                              if (details.taskIds.isNotEmpty) {
                                conflictTaskIdsByDay[dayNorm] = details.taskIds;
                              }
                              if (details.reason != null && details.reason!.isNotEmpty) {
                                conflictTooltipMessageByDay[dayNorm] = details.reason!;
                              }
                            } else {
                              final msg = _getConflictDetailsMessageForSingleDay(task, dayNorm);
                              if (msg != null && msg.isNotEmpty) {
                                conflictTooltipMessageByDay[dayNorm] = msg;
                              }
                              final ids = _getConflictTaskIdsForSingleDay(task, dayNorm);
                              if (ids.isNotEmpty) {
                                conflictTaskIdsByDay[dayNorm] = ids;
                              }
                            }
                          }
                        }

                        final conflictTooltipMessageByDayFrota = <DateTime, String>{};
                        if (conflictDaysFrota != null) {
                          for (final d in conflictDaysFrota) {
                            final dayNorm = DateTime(d.year, d.month, d.day);
                            final msg = _getFleetConflictDetailsMessageForSingleDay(task, dayNorm);
                            if (msg != null && msg.isNotEmpty) {
                              conflictTooltipMessageByDayFrota[dayNorm] = msg;
                            }
                          }
                        }

                        return Positioned(
                          left: startOff,
                          top: 0,
                          bottom: 0,
                          child: GanttSegmentWidget(
                            key: ValueKey('seg_${task.id}_${segIdx}_${item.subIndex}_cv$_conflictsVersion'),
                            task: task,
                            segmentIndex: segIdx,
                            subSegmentIndex: item.subIndex,
                            segment: seg,
                            normalizedStartDate: start,
                            normalizedEndDate: end,
                            barWidth: barW,
                            dayWidth: periodWidth,
                            periods: periods,
                            color: segColor,
                            textColor: segColor.computeLuminance() > 0.5 ? Colors.black87 : Colors.white,
                            conflictDays: conflictDays,
                            conflictTooltipMessage: null,
                            conflictTooltipMessageByDay: conflictTooltipMessageByDay.isEmpty ? null : conflictTooltipMessageByDay,
                            conflictTaskIdsByDay: conflictTaskIdsByDay.isEmpty ? null : conflictTaskIdsByDay,
                            conflictDetailsByDay: conflictDetailsByDay.isEmpty ? null : conflictDetailsByDay,
                            allTasksForConflict: widget.tasksForConflictDetection ?? widget.tasks,
                            conflictDaysFrota: conflictDaysFrota,
                            conflictTooltipMessageFrota: null,
                            conflictTooltipMessageByDayFrota: conflictTooltipMessageByDayFrota.isEmpty ? null : conflictTooltipMessageByDayFrota,
                            taskService: widget.taskService,
                            onTasksUpdated: widget.onTasksUpdated,
                            onTaskUpdated: widget.onTaskUpdated,
                            onDragStart: _onSegmentDragStart,
                            onDragEnd: _onSegmentDragEnd,
                            conflictsVersionNotifier: _conflictsVersionNotifier,
                            onFilterConflictTasks: (Set<String>? taskIds) {
                              if (widget.onFilterConflictTasks != null) {
                                widget.onFilterConflictTasks!(taskIds);
                              }
                            },
                            onFilterConflictWithContext: (
                              Set<String>? taskIds, {
                              DateTime? day,
                              List<String>? executorNames,
                              Set<String>? executorIds,
                              List<String>? descriptions,
                            }) {
                              setState(() {
                                _activeConflictFilterDay = taskIds == null ? null : day;
                                _activeConflictFilterExecutorNames =
                                    taskIds == null ? [] : (executorNames ?? []);
                                _activeConflictFilterExecutorIds =
                                    taskIds == null ? {} : (executorIds ?? {});
                                _activeConflictFilterDescriptions =
                                    taskIds == null ? [] : (descriptions ?? []);
                              });
                              if (taskIds != null && taskIds.length <= 1 && day != null) {
                                unawaited(_enrichConflictFilterFromBackend(
                                  taskIds,
                                  day,
                                  executorIds: executorIds,
                                  executorNames: executorNames,
                                ));
                              }
                            },
                            onAcceptConflict: widget.conflictService != null
                                ? (day, details, {required hasExecutorConflict, required hasFrotaConflict}) {
                                    unawaited(_handleAcceptConflictForTask(
                                      task,
                                      day,
                                      details,
                                      hasExecutorConflict: hasExecutorConflict,
                                      hasFrotaConflict: hasFrotaConflict,
                                    ));
                                  }
                                : null,
                            isConflictFilterActive: widget.conflictFilterTaskIds != null,
                            isMultiSelected: _isSegmentSelectableForGroup(task) &&
                                _selectedSegmentKeys.contains(
                                  GanttSegmentSelectionKey.fromTaskSegment(
                                    task,
                                    segIdx,
                                    subSegmentIndex: item.subIndex,
                                  ),
                                ),
                            isInMultiDragGroup: _isSegmentSelectableForGroup(task) &&
                                _selectedSegmentKeys.length >= 2 &&
                                _selectedSegmentKeys.contains(
                                  GanttSegmentSelectionKey.fromTaskSegment(
                                    task,
                                    segIdx,
                                    subSegmentIndex: item.subIndex,
                                  ),
                                ),
                            groupDragPreviewDeltaDays:
                                _pendingGroupDragDeltaDays ?? _activeGroupDragDeltaDays,
                            multiSelectionKeySuffix: _isSegmentSelectableForGroup(task)
                                ? () {
                                    final k = GanttSegmentSelectionKey.fromTaskSegment(
                                      task,
                                      segIdx,
                                      subSegmentIndex: item.subIndex,
                                    );
                                    return k.occurrenceIndex == 0
                                        ? null
                                        : '${k.occurrenceIndex}';
                                  }()
                                : null,
                            onToggleMultiSelect: widget.canEdit &&
                                    _isSegmentSelectableForGroup(task)
                                ? (additive) => _toggleSegmentSelection(
                                      GanttSegmentSelectionKey.fromTaskSegment(
                                        task,
                                        segIdx,
                                        subSegmentIndex: item.subIndex,
                                      ),
                                      additive: additive,
                                    )
                                : null,
                            canEdit: widget.canEdit,
                            onGroupDragStart: widget.canEdit ? _onGroupDragStart : null,
                            onGroupDragUpdate: widget.canEdit ? _onGroupDragUpdate : null,
                            onGroupDragEnd: widget.canEdit ? _onGroupDragEnd : null,
                            overlapCount: overlappingKeys.length,
                            onOverlapBadgeTap: (currentSegKey != null &&
                                    overlappingKeys.length > 1)
                                ? () => _cycleOverlapFront(
                                      task,
                                      currentSegKey,
                                      overlappingKeys,
                                    )
                                : null,
                          ),
                        );
                      }),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Container(
                            height: ActivityTableStyle.taskRowHorizontalBorder(context).width,
                            color: ActivityTableStyle.taskRowHorizontalBorder(context).color,
                          ),
                        ),
                      ),
                      // Linha do dia atual
                      if (todayOffset >= 0)
                        Positioned(
                          left: todayOffset + (periodWidth / 2),
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            ignoring: true,
                            child: Container(width: 1.5, color: Colors.red[600]),
                          ),
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ValueListenableBuilder<String?>(
                            valueListenable: _hoveredTaskId,
                            builder: (context, hoveredId, _) {
                              final isSelectedRow = widget.selectedTaskId != null &&
                                  !task.id.contains('_executor_') &&
                                  !task.id.contains('_frota_') &&
                                  task.id == widget.selectedTaskId;
                              final isHovered = hoveredId == task.id;
                              if (!isHovered && !isSelectedRow) {
                                return const SizedBox.shrink();
                              }
                              final isDark = Theme.of(context).brightness == Brightness.dark;
                              final selectedBorderColor = isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF2563EB);
                              final bg = isSelectedRow
                                  ? (isDark
                                      ? const Color(0xFF3B82F6).withValues(alpha: 0.14)
                                      : const Color(0xFF2563EB).withValues(alpha: 0.08))
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : const Color(0xFF1E3A5F).withValues(alpha: 0.06));
                              return Container(
                                key: isSelectedRow
                                    ? ValueKey('selected_gantt_row_${task.id}')
                                    : null,
                                decoration: BoxDecoration(
                                  color: bg,
                                  border: isSelectedRow
                                      ? Border.symmetric(
                                          horizontal: BorderSide(
                                            color: selectedBorderColor,
                                            width: 1.5,
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return MouseRegion(
      onEnter: (_) => _hoveredTaskId.value = task.id,
      onExit: (_) {
        if (_hoveredTaskId.value == task.id) _hoveredTaskId.value = null;
      },
      child: ganttStack,
    );
  }

  List<_ActivityRenderSegment> _getRenderSegments(Task task) {
    final List<_ActivityRenderSegment> items = [];
    for (int i = 0; i < task.ganttSegments.length; i++) {
      final seg = task.ganttSegments[i];
      final tipoPeriodo = (seg.tipoPeriodo ?? '').toUpperCase();
      if (tipoPeriodo == 'DESLOCAMENTO') {
        final startDay = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
        final endDay = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
        items.add(_ActivityRenderSegment(
          segmentIndex: i,
          subIndex: 0,
          segment: seg,
          start: startDay,
          end: startDay,
        ));
        if (endDay.isAfter(startDay)) {
          items.add(_ActivityRenderSegment(
            segmentIndex: i,
            subIndex: 1,
            segment: seg,
            start: endDay,
            end: endDay,
          ));
        }
      } else {
        final start = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
        var end = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
        end = _normalizeLegacyEndDate(task, start, end);
        items.add(_ActivityRenderSegment(
          segmentIndex: i,
          subIndex: 0,
          segment: seg,
          start: start,
          end: end,
        ));
      }
    }
    return items;
  }

  bool _isClickOnSegment(double clickX, Task task, List<GanttPeriod> periods, double periodWidth) {
    for (final item in _getRenderSegments(task)) {
      final off = _getDateOffsetFromPeriods(item.start, periods, periodWidth);
      final w = _getBarWidthForRange(item.start, item.end, periods, periodWidth);
      if (clickX >= off && clickX <= off + w) return true;
    }
    return false;
  }

  void _onSegmentDragStart() => setState(() => _isSegmentBeingDragged = true);
  void _onSegmentDragEnd() => setState(() => _isSegmentBeingDragged = false);

  // =========================================================================
  // Ações das células
  // =========================================================================

  Future<void> _mostrarFrotas(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
    try {
      String nome = (_frotasNomes[task.id] ?? '').trim();
      if (nome.isEmpty || nome == '-N/A-') {
        final fromPeriods = task.frotaPeriods
            .map((p) => p.frotaNome.trim())
            .where((n) => n.isNotEmpty && n != '-N/A-')
            .toSet()
            .join(', ');
        if (fromPeriods.isNotEmpty) {
          nome = fromPeriods;
        } else if (task.frota.trim().isNotEmpty &&
            task.frota.trim() != '-N/A-') {
          nome = task.frota.trim();
        } else {
          final lookupId = (task.parentId?.isNotEmpty == true)
              ? task.parentId!
              : task.id;
          final fetched = await _frotaService.getFrotaNomePorTarefa(lookupId);
          if (fetched != null && fetched.trim().isNotEmpty) {
            nome = fetched.trim();
            if (mounted) {
              setState(() => _frotasNomes[task.id] = nome);
            }
          }
        }
      }
      if (!mounted) return;
      if (nome.isEmpty || nome == '-N/A-') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma frota vinculada')),
        );
        return;
      }
      await TaskTableFrotaDialog.mostrar(
        context,
        frotaNome: nome,
        task: task,
      );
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
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarNotasSAP(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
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
      final loader = widget.notasByTaskLoader ?? _notaSAPService.getNotasPorTarefa;
      final notas = await loader(task.id);
      fecharCarregamento();
      if (!mounted) return;
      setState(() => _notasSAPCount[task.id] = notas.length);
      if (notas.isNotEmpty) {
        _mostrarDialogNotasSAP(notas, task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma nota SAP vinculada')),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar notas SAP vinculadas: $e');
      fecharCarregamento();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Não foi possível carregar as notas SAP vinculadas. Tente novamente.',
          ),
          action: SnackBarAction(
            label: 'Tentar novamente',
            onPressed: () => _mostrarNotasSAP(task),
          ),
        ),
      );
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarOrdens(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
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
      setState(() => _ordensCount[task.id] = ordens.length);
      if (ordens.isNotEmpty) {
        _mostrarDialogOrdens(ordens, task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma ordem vinculada')),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar ordens vinculadas: $e');
      fecharCarregamento();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Não foi possível carregar as ordens vinculadas. Tente novamente.',
          ),
          action: SnackBarAction(
            label: 'Tentar novamente',
            onPressed: () => _mostrarOrdens(task),
          ),
        ),
      );
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarATs(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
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
      setState(() => _atsCount[task.id] = ats.length);
      if (ats.isNotEmpty) {
        _mostrarDialogATs(ats, task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma AT vinculada')),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar ATs vinculadas: $e');
      fecharCarregamento();
      if (!mounted) return;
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
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _mostrarSIs(Task task) async {
    if (_abrindoModalVinculos) return;
    _abrindoModalVinculos = true;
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
      setState(() => _sisCount[task.id] = sis.length);
      if (sis.isNotEmpty) {
        _mostrarDialogSIs(sis, task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma SI vinculada')),
        );
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar SIs vinculadas: $e');
      fecharCarregamento();
      if (!mounted) return;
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
    } finally {
      fecharCarregamento();
      _abrindoModalVinculos = false;
    }
  }

  Future<void> _abrirChatTarefa(Task task) async {
    try {
      final chatService = ChatService();
      GrupoChat? grupoChat = await chatService.obterGrupoPorTarefaId(task.id);
      if (grupoChat == null) {
        if (task.divisaoId != null && task.segmentoId != null) {
          final comunidade = await chatService.criarOuObterComunidade(
            task.regionalId ?? '', task.regional,
            task.divisaoId!, task.divisao.isNotEmpty ? task.divisao : 'Divisão',
            task.segmentoId!, task.segmento.isNotEmpty ? task.segmento : 'Segmento',
          );
          if (comunidade.id != null) {
            grupoChat = await chatService.criarOuObterGrupo(task.id, task.tarefa, comunidade.id!);
          }
        } else {
          if (mounted) {
            final colors = context.tfColors;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Tarefa precisa ter divisão e segmento para abrir chat.',
                  style: TextStyle(color: colors.warningForeground),
                ),
                backgroundColor: colors.warning,
              ),
            );
          }
          return;
        }
      }
      if (mounted && grupoChat != null && grupoChat.id != null) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => ChatView(initialGrupoId: grupoChat!.id!, initialComunidadeId: grupoChat.comunidadeId),
          fullscreenDialog: true,
        ));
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
    }
  }

  // =========================================================================
  // Build principal
  // =========================================================================

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final ganttWidth = screenWidth * 0.5;

    final periods = _getPeriods();
    final periodWidth = _calcPeriodWidth(periods, ganttWidth);
    final totalWidth = periods.length * periodWidth;
    final todayOffset = _getTodayOffset(periods, periodWidth);

    // Inicializar scroll para o período selecionado na primeira vez
    if (!_hasInitializedScroll && periods.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = _getDateOffsetFromPeriods(widget.startDate, periods, periodWidth);
        if (target >= 0 && _ganttHorizController.hasClients) {
          final scrollTo = (target - periodWidth * 2).clamp(0.0, _ganttHorizController.position.maxScrollExtent);
          _ganttHorizController.jumpTo(scrollTo);
        }
        _hasInitializedScroll = true;
      });
    }

    final hierarchicalTasks = _buildHierarchicalTasks();
    print('📊 [DEBUG-GANTT-VIEW] build: widget.tasks=${widget.tasks.length}, isLoading=${widget.isLoading}, hierarchicalTasks=${hierarchicalTasks.length}, showEmpty=$_showEmptyMessage, periods=${periods.length}, totalWidth=$totalWidth');

    if (hierarchicalTasks.isEmpty) {
      print('⚠️ [DEBUG-GANTT-VIEW] hierarchicalTasks está VAZIO! Exibindo loading? (${!_showEmptyMessage || widget.isLoading})');
      if (!_showEmptyMessage || widget.isLoading) {
        return const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(height: 8),
            Text('Carregando tarefas...'),
          ]),
        );
      }
      return const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('Nenhuma tarefa encontrada')));
    }

    print('🚀 [DEBUG-GANTT-VIEW] Montando Column com Row (Header) e ListView (${hierarchicalTasks.length} linhas)...');

    return LayoutBuilder(builder: (context, constraints) {
    // ADD-01: largura visível da tabela (preferência do usuário ou padrão).
    final fullTableWidth = _calcTableWidth(isMobile);
    _splitAvailable = constraints.maxWidth - 1; // 1px do divisor
    _tableViewportWidth = _splitEnabled(isMobile)
        ? ActivitySplitLayout.resolve(
            available: _splitAvailable,
            fullTable: fullTableWidth,
            preferred: _splitPreferred,
          )
        : fullTableWidth;
    final tableW = _tableViewportWidth;
    final tableOverflows = _splitEnabled(isMobile) && tableW < fullTableWidth - 0.5;
    final actualGanttW = (_splitAvailable - tableW).clamp(ActivitySplitLayout.minGantt, constraints.maxWidth);
    final double effectivePeriodWidth = switch (_ganttFitMode) {
      'fit' => periods.isEmpty ? periodWidth : (actualGanttW / periods.length).clamp(20.0, 96.0),
      'compact' => 22.0,
      'expanded' => 52.0,
      _ => periodWidth,
    };
    final effectiveTotalWidth = periods.length * effectivePeriodWidth;
    final effectiveTodayOffset = _getTodayOffset(periods, effectivePeriodWidth);

    final selectableTasks = filtrarTarefasSelecionaveisLote(hierarchicalTasks);
    final selectedSelectableCount = selectableTasks
        .where((t) => _selectedTaskIds.contains(t.id))
        .length;

    return Column(
      children: [
        // ── Barra de progresso de carregamento ──────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: widget.isLoading
              ? SizedBox(
                  key: const ValueKey('loading'),
                  height: 3,
                  child: LinearProgressIndicator(
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                )
              : const SizedBox(key: ValueKey('idle'), height: 3),
        ),
        // ── Barra de seleção e deslocamento em lote ──────────────────────────
        if (widget.canEdit &&
            widget.canBatchShiftDates &&
            (_selectionMode || _lastShiftSnapshots.isNotEmpty))
          TaskBatchSelectionBar(
            selectionMode: _selectionMode,
            selectedCount: selectedSelectableCount,
            totalSelectableCount: selectableTasks.length,
            undoCount: _lastShiftSnapshots.length,
            isUndoing: _isUndoingShift,
            onSelectAllToggle: () => _toggleSelectAllTasks(selectableTasks),
            onOpenShiftDialog: () => _abrirModalDeslocamento(selectableTasks),
            onExitSelectionMode: () => setState(() {
              _selectionMode = false;
              _selectedTaskIds.clear();
              _pendingSelectionFromDuplicationId = null;
            }),
            onUndoLastShift: _desfazerUltimoDeslocamento,
            onDismissUndo: () => setState(() => _lastShiftSnapshots = const []),
          ),
        // ── Banner de filtro de conflito ativo ───────────────────────────────
        if (widget.conflictFilterTaskIds != null)
          _buildConflictFilterBanner(hierarchicalTasks.length),
        // ── Barra contextual de seleção conjunta de períodos (Item 5) ────────
        if (_selectedSegmentKeys.isNotEmpty || _groupPartialFailureBanner != null)
          _buildGroupSegmentSelectionBar(),
        // ── Área dividida Tabela | Gantt (overlay do split alinhado abaixo dos banners) ─
        Expanded(
          child: Stack(
            children: [
              Column(
                children: [
                  // ── Cabeçalho unificado ──────────────────────────────────────────────
                  Row(
                    children: [
                      // Cabeçalho da tabela
                      SizedBox(
                        width: tableW,
                        child: _buildTableHeader(
                          isMobile,
                          visibleCount: hierarchicalTasks.where((t) => t.parentId == null && !t.id.contains('_executor_') && !t.id.contains('_frota_')).length,
                          totalCount: widget.tasks.where((t) => t.parentId == null).length,
                          selectableTasks: selectableTasks,
                        ),
                      ),
                      Container(width: 1, color: Colors.grey[300]),
                      // Cabeçalho do Gantt
                      Expanded(child: _buildGanttHeader(periods, effectivePeriodWidth, effectiveTotalWidth, effectiveTodayOffset)),
                    ],
                  ),
                  // ── Corpo: único ListView vertical ───────────────────────────────────
                  Expanded(
                    child: ListView.builder(
                      controller: _verticalController,
                      itemCount: hierarchicalTasks.length,
                      itemBuilder: (ctx, index) {
                        if (index == 0) {
                          print('🛠️ [DEBUG-GANTT-VIEW] Renderizando primeiro item do ListView (index 0): ${hierarchicalTasks[0].tarefa}');
                        }
                        return RepaintBoundary(
                          child: _buildUnifiedRow(
                            ctx, hierarchicalTasks[index], index, hierarchicalTasks,
                            periods, effectivePeriodWidth, effectiveTotalWidth, effectiveTodayOffset, actualGanttW, isMobile,
                          ),
                        );
                      },
                    ),
                  ),
                  // ── Barra de Rolagem Horizontal Inferior (Sincronizada) ──────────────
                  if (hierarchicalTasks.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: Colors.grey[300]!, width: 1)),
                      ),
                      child: Row(
                        children: [
                          // ADD-01: rolagem horizontal própria da tabela quando ela está
                          // mais estreita que o conjunto de colunas.
                          tableOverflows
                              ? SizedBox(
                                  width: tableW,
                                  height: 18,
                                  child: Container(
                                    color: Colors.grey[50],
                                    child: Scrollbar(
                                      controller: _tableBottomHorizController,
                                      thumbVisibility: true,
                                      thickness: 10,
                                      radius: const Radius.circular(5),
                                      child: SingleChildScrollView(
                                        controller: _tableBottomHorizController,
                                        scrollDirection: Axis.horizontal,
                                        physics: const ClampingScrollPhysics(),
                                        child: SizedBox(width: fullTableWidth, height: 18),
                                      ),
                                    ),
                                  ),
                                )
                              : SizedBox(width: tableW),
                          if (_splitEnabled(isMobile))
                            Container(width: 1, height: 18, color: Colors.grey[300]),
                          Expanded(
                            child: Container(
                              height: 18,
                              color: Colors.grey[50],
                              child: Scrollbar(
                                controller: _ganttBottomHorizController,
                                thickness: 10,
                                radius: const Radius.circular(5),
                                child: SingleChildScrollView(
                                  controller: _ganttBottomHorizController,
                                  scrollDirection: Axis.horizontal,
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  child: SizedBox(width: effectiveTotalWidth, height: 18),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              ..._buildSplitOverlay(isMobile),
            ],
          ),
        ),
      ],
    );
    });
  }
  void _mostrarDialogNotasSAP(List<NotaSAP> notas, Task task) {
    NotasSapVinculadasDialog.mostrar(context, notas: notas, task: task);
  }

  Future<void> _copiarParaAreaTransferencia(String texto, String mensagemSucesso) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: mensagemSucesso,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  Color _getStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.grey;
    final status = statusUsuario.toUpperCase();
    if (status.contains('CONC')) return Colors.green;
    if (status.contains('CADU') || status.contains('CAIM')) return Colors.grey;
    if (status.contains('REGI')) return Colors.orange;
    if (status.contains('EMAM')) return Colors.yellow[700] ?? Colors.amber;
    if (status.contains('ANLS')) return Colors.blue;
    return Colors.grey;
  }

  Color _getStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;
    final status = statusUsuario.toUpperCase();
    if (status.contains('EMAM')) return Colors.black;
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

  Widget _buildNotaSAPCard(NotaSAP nota, int index) {
    final statusSis = nota.statusSistema?.trim();
    final statusUsu = nota.statusUsuario?.trim();
    final sala = nota.sala?.trim();
    final descricao = nota.descricao?.trim();
    final local = nota.localInstalacao?.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.blue.withOpacity(0.2)),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF1E3A5F).withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.description_outlined, color: Color(0xFF1E3A5F), size: 20),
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
                      'Nota: ${nota.nota}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF1E3A5F),
                      ),
                    ),
                    if (nota.tipo != null && nota.tipo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          nota.tipo!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                      ),
                    if (statusSis != null && statusSis.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusSistemaColor(statusSis).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getStatusSistemaColor(statusSis).withOpacity(0.4),
                          ),
                        ),
                        child: Text(
                          statusSis,
                          style: TextStyle(
                            color: _getStatusSistemaColor(statusSis),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (statusUsu != null && statusUsu.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.indigo.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.indigo.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.meeting_room_outlined, size: 13, color: Colors.indigo),
                            const SizedBox(width: 4),
                            Text(
                              'Sala: $sala',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.indigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (descricao != null && descricao.isNotEmpty)
                      Text(
                        descricao,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[850],
                        ),
                      ),
                    if (local != null && local.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[700]),
                            const SizedBox(width: 4),
                            Text(
                              local,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18, color: Colors.blue),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _copiarParaAreaTransferencia(nota.nota, 'Nota copiada!'),
                tooltip: 'Copiar nota',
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
                const Divider(height: 1),
                const SizedBox(height: 12),
                _buildInfoRowModern('Tipo', nota.tipo),
                _buildInfoRowModern('Status Sistema', nota.statusSistema),
                _buildInfoRowModern('Status Usuário', nota.statusUsuario),
                _buildInfoRowModern('Descrição', nota.descricao),
                _buildInfoRowModern('Detalhes', nota.detalhes),
                _buildInfoRowModern('Local Instalação', nota.localInstalacao),
                _buildInfoRowModern('Sala', nota.sala),
                _buildInfoRowModern('Ordem', nota.ordem),
                _buildInfoRowModern('GPM', nota.gpm),
                _buildInfoRowModern('Centro Trabalho', nota.centroTrabalhoResponsavel),
                if (nota.inicioDesejado != null)
                  _buildInfoRowModern('Início Desejado', _formatDate(nota.inicioDesejado!)),
                if (nota.conclusaoDesejada != null)
                  _buildInfoRowModern('Conclusão Desejada', _formatDate(nota.conclusaoDesejada!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogOrdens(List<Ordem> ordens, Task task) {
    ActivityGanttOrdensDialog.mostrar(
      context,
      ordens: ordens,
      task: task,
      onCopy: _copiarParaAreaTransferencia,
    );
  }

  void _mostrarDialogATs(List<AT> ats, Task task) {
    ActivityGanttATsDialog.mostrar(
      context,
      ats: ats,
      task: task,
      onCopy: _copiarParaAreaTransferencia,
    );
  }

  void _mostrarDialogSIs(List<SI> sis, Task task) {
    ActivityGanttSIsDialog.mostrar(
      context,
      sis: sis,
      task: task,
      onCopy: _copiarParaAreaTransferencia,
    );
  }

  Widget _buildInfoRowModern(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black87,
                height: 1.4,
              ),
              maxLines: label == 'Detalhes' ? null : 3,
              overflow: label == 'Detalhes' ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }


  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

}

/// Larguras das colunas da tabela (centralizado).
class _TableColWidths {
  final double acoes;
  final double status;
  final double local;
  final double tipo;
  final double tarefa;
  final double executor;
  final double coordenador;
  final double frota;
  final double chat;
  final double anexos;
  final double notasSAP;
  final double ordens;
  final double ats;
  final double sis;
  final double alertas;
  final double apoios;

  _TableColWidths(bool isMobile)
      : acoes = TaskTableColumn.acoes.width(isMobile),
        status = TaskTableColumn.status.width(isMobile),
        local = TaskTableColumn.local.width(isMobile),
        tipo = TaskTableColumn.tipo.width(isMobile),
        tarefa = TaskTableColumn.tarefa.width(isMobile),
        executor = TaskTableColumn.executor.width(isMobile),
        coordenador = TaskTableColumn.coordenador.width(isMobile),
        frota = TaskTableColumn.frota.width(isMobile),
        chat = TaskTableColumn.chat.width(isMobile),
        anexos = TaskTableColumn.anexos.width(isMobile),
        notasSAP = TaskTableColumn.nota.width(isMobile),
        ordens = TaskTableColumn.ordem.width(isMobile),
        ats = TaskTableColumn.at.width(isMobile),
        sis = TaskTableColumn.si.width(isMobile),
        alertas = TaskTableColumn.alertas.width(isMobile),
        apoios = TaskTableColumn.apoios.width(isMobile);

  double get total => TaskTableColumnService.instance.calculateTotalWidth(false);
}

class _ActivityRenderSegment {
  final int segmentIndex;
  final int subIndex;
  final GanttSegment segment;
  final DateTime start;
  final DateTime end;

  const _ActivityRenderSegment({
    required this.segmentIndex,
    required this.subIndex,
    required this.segment,
    required this.start,
    required this.end,
  });
}


// ===========================================================================
// ADD-01 — Divisor Tabela | Gantt
// ===========================================================================

/// Faixa invisível de 11px sobre a linha divisória: cursor de redimensionar,
/// destaque discreto ao passar o mouse, arraste e duplo clique (restaurar).
class _SplitDividerHandle extends StatefulWidget {
  final VoidCallback onDragStart;
  final ValueChanged<double> onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDoubleTap;

  const _SplitDividerHandle({
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDoubleTap,
  });

  @override
  State<_SplitDividerHandle> createState() => _SplitDividerHandleState();
}

class _SplitDividerHandleState extends State<_SplitDividerHandle> {
  bool _hover = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final active = _hover || _dragging;
    final barColor = ThemeService.getBarBackgroundColorSync(ThemeProvider().currentTheme);
    return Tooltip(
      message: 'Arraste para ajustar Tabela | Gantt · duplo clique restaura o padrão',
      waitDuration: const Duration(milliseconds: 700),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            setState(() => _dragging = true);
            widget.onDragStart();
          },
          onHorizontalDragUpdate: (d) => widget.onDragUpdate(d.delta.dx),
          onHorizontalDragEnd: (_) {
            setState(() => _dragging = false);
            widget.onDragEnd();
          },
          onHorizontalDragCancel: () {
            setState(() => _dragging = false);
            widget.onDragEnd();
          },
          onDoubleTap: widget.onDoubleTap,
          child: Center(
            child: Container(
              width: active ? 3 : 0,
              color: active ? barColor.withValues(alpha: 0.85) : Colors.transparent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Comandos compactos junto ao divisor, na faixa superior do Gantt:
/// maximizar Gantt · restaurar padrão · maximizar tabela.
class _SplitQuickActions extends StatelessWidget {
  final bool canShrink;
  final bool canGrow;
  final bool isCustom;
  final VoidCallback onMaximizeGantt;
  final VoidCallback onRestore;
  final VoidCallback onMaximizeTable;
  final String fitMode;
  final ValueChanged<String> onFitModeChanged;

  const _SplitQuickActions({
    super.key,
    required this.canShrink,
    required this.canGrow,
    required this.isCustom,
    required this.onMaximizeGantt,
    required this.onRestore,
    required this.onMaximizeTable,
    required this.fitMode,
    required this.onFitModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    Widget btn(IconData icon, String tip, VoidCallback? onTap, {bool highlight = false}) {
      final enabled = onTap != null;
      return Tooltip(
        message: tip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            width: 22,
            height: 20,
            child: Icon(
              icon,
              size: 15,
              color: !enabled
                  ? colors.textDisabled
                  : (highlight ? colors.primary : colors.textSecondary),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 20,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.keyboard_double_arrow_left, 'Maximizar Gantt', canShrink ? onMaximizeGantt : null),
          btn(Icons.vertical_split_outlined, 'Restaurar divisão padrão', isCustom ? onRestore : null,
              highlight: isCustom),
          btn(Icons.keyboard_double_arrow_right, 'Maximizar tabela', canGrow ? onMaximizeTable : null),
          Container(width: 1, height: 12, color: colors.borderDefault),
          PopupMenuButton<String>(
            tooltip: 'Ajuste temporal do Gantt',
            padding: EdgeInsets.zero,
            onSelected: onFitModeChanged,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'standard', child: Text('Escala padrão')),
              PopupMenuItem(value: 'fit', child: Text('Ajustar período à tela')),
              PopupMenuItem(value: 'compact', child: Text('Visualização compacta')),
              PopupMenuItem(value: 'expanded', child: Text('Visualização ampliada')),
            ],
            child: SizedBox(
              width: 22,
              height: 20,
              child: Icon(
                Icons.fit_screen_outlined,
                size: 14,
                color: fitMode != 'standard' ? colors.primary : colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Célula real da coluna `TAREFA` do painel esquerdo de [ActivityGanttView].
///
/// Reaproveita [TaskTableHierarchyTitle] e [TaskTableRowKind] garantindo
/// legibilidade nos 3 temas TFDS, mantendo todos os textos, fallbacks de
/// executor/frota, altura fixa de 50 px, largura, recuo dos níveis, tooltips de
/// hierarquia e o [Tooltip] de 550 ms em títulos principais com mais de 34 caracteres.
class ActivityGanttTaskTitleCell extends StatelessWidget {
  static const int mainTitleTooltipThreshold = 34;
  static const Duration mainTitleTooltipWaitDuration = Duration(
    milliseconds: 550,
  );

  final Task task;
  final double width;
  final bool isMobile;
  final bool isSubtask;
  final bool isExecutorRow;
  final bool isFrotaRow;

  const ActivityGanttTaskTitleCell({
    super.key,
    required this.task,
    required this.width,
    this.isMobile = false,
    this.isSubtask = false,
    this.isExecutorRow = false,
    this.isFrotaRow = false,
  });

  static String formatDateRange(DateTime start, DateTime end) {
    final sDay = start.day.toString().padLeft(2, '0');
    final sMonth = start.month.toString().padLeft(2, '0');
    final eDay = end.day.toString().padLeft(2, '0');
    final eMonth = end.month.toString().padLeft(2, '0');
    final days = end.difference(start).inDays + 1;
    return '$sDay/$sMonth a $eDay/$eMonth (${days}d)';
  }

  TaskTableRowKind get rowKind {
    if (isExecutorRow) return TaskTableRowKind.executor;
    if (isFrotaRow) return TaskTableRowKind.frota;
    if (isSubtask) return TaskTableRowKind.subtask;
    return TaskTableRowKind.main;
  }

  String get resolvedTitle => switch (rowKind) {
    TaskTableRowKind.executor =>
      task.executor.isNotEmpty ? task.executor : task.tarefa,
    TaskTableRowKind.frota =>
      task.frota.isNotEmpty ? task.frota : task.tarefa,
    TaskTableRowKind.subtask || TaskTableRowKind.main => task.tarefa,
  };

  String? get resolvedPeriodText =>
      (rowKind == TaskTableRowKind.executor ||
          rowKind == TaskTableRowKind.frota)
      ? formatDateRange(task.dataInicio, task.dataFim)
      : null;

  @override
  Widget build(BuildContext context) {
    final kind = rowKind;
    final titleCell = TaskTableHierarchyTitle(
      title: resolvedTitle,
      status: task.status,
      kind: kind,
      isMobile: isMobile,
      width: width,
      periodText: resolvedPeriodText,
    );

    if (kind == TaskTableRowKind.main &&
        task.tarefa.length > mainTitleTooltipThreshold) {
      return Tooltip(
        message: task.tarefa,
        waitDuration: mainTitleTooltipWaitDuration,
        child: titleCell,
      );
    }

    return titleCell;
  }
}

/// Célula real da coluna `ALERTAS` do painel esquerdo de [ActivityGanttView].
///
/// Usa [WarningsBadge] com altura fixa de 50 px e `useThemeColors: true`,
/// permitindo montagem offline em testes sem inicializar serviços.
class ActivityGanttAlertasCell extends StatelessWidget {
  final double width;
  final bool isMobile;
  final Color statusBg;
  final List<TaskWarning> warnings;
  final VoidCallback onTap;

  const ActivityGanttAlertasCell({
    super.key,
    required this.width,
    this.isMobile = false,
    required this.statusBg,
    required this.warnings,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 50,
      child: WarningsBadge(
        warnings: warnings,
        isMobile: isMobile,
        rowBackgroundColor: statusBg,
        useThemeColors: true,
        onTap: onTap,
      ),
    );
  }
}

/// Célula real das colunas `NOTA`, `ORDEM` e `AT` do painel esquerdo de
/// [ActivityGanttView].
///
/// Reaproveita [TaskTableResourceCounterCell], [TaskTableResourceTone] e
/// [TaskTableResourceCounterCell.resolveIconColor] nos 3 temas TFDS,
/// preservando [SapToleranciaIcon] (Nota SAP e Ordem), regras de status `CONC`,
/// larguras, números dimensionados e cliques inclusive sem vínculo.
class ActivityGanttSapCounterCell extends StatelessWidget {
  final Task task;
  final double width;
  final bool isMobile;
  final IconData icon;
  final int count;
  final int openCount;
  final VoidCallback? onTap;
  final bool useTolerance;
  final DateTime? menorTolerancia;

  const ActivityGanttSapCounterCell({
    super.key,
    required this.task,
    required this.width,
    this.isMobile = false,
    required this.icon,
    this.count = 0,
    this.openCount = 0,
    this.onTap,
    this.useTolerance = false,
    this.menorTolerancia,
  });

  static TaskTableResourceTone resolveTone({
    required String status,
    required int count,
    required int openCount,
  }) {
    final hasLinks = count > 0;
    final isConc = status.toUpperCase().trim() == 'CONC';
    if (!isConc) {
      return hasLinks
          ? TaskTableResourceTone.neutralActive
          : TaskTableResourceTone.inactive;
    }
    if (!hasLinks) return TaskTableResourceTone.inactive;
    return openCount > 0
        ? TaskTableResourceTone.danger
        : TaskTableResourceTone.positive;
  }

  TaskTableResourceTone get resolvedTone => resolveTone(
    status: task.status,
    count: count,
    openCount: openCount,
  );

  @override
  Widget build(BuildContext context) {
    final hasLinks = count > 0;
    final tone = resolvedTone;
    final Widget? customIcon = useTolerance
        ? SapToleranciaIcon(
            task: task,
            icon: icon,
            size: isMobile ? 12 : 14,
            color: TaskTableResourceCounterCell.resolveIconColor(context, tone),
            menorTolerancia: menorTolerancia,
            hasVinculos: hasLinks,
            isMobile: isMobile,
          )
        : null;

    return TaskTableResourceCounterCell(
      width: width,
      isMobile: isMobile,
      icon: useTolerance ? null : icon,
      customIcon: customIcon,
      tone: tone,
      count: count,
      showCount: hasLinks,
      onTap: onTap,
    );
  }
}

// ===========================================================================
// UI-ATIV-001.01 — Submodais SAP do Gantt (Ordens, ATs e SIs)
// ===========================================================================

/// Submodal de Ordens Vinculadas disparado por `_mostrarDialogOrdens`.
///
/// No tema Claro aplica a variante TFDS navy responsiva; nos temas Escuro e
/// AXIA preserva exatamente a composição, cores e comportamento legados.
class ActivityGanttOrdensDialog extends StatefulWidget {
  final List<Ordem> ordens;
  final Task task;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const ActivityGanttOrdensDialog({
    super.key,
    required this.ordens,
    required this.task,
    this.onCopy,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required List<Ordem> ordens,
    required Task task,
    Future<void> Function(String texto, String mensagemSucesso)? onCopy,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ActivityGanttOrdensDialog(
        ordens: ordens,
        task: task,
        onCopy: onCopy,
      ),
    );
  }

  @override
  State<ActivityGanttOrdensDialog> createState() =>
      _ActivityGanttOrdensDialogState();
}

class _ActivityGanttOrdensDialogState extends State<ActivityGanttOrdensDialog> {
  FiltroStatusVinculadas _filtro = FiltroStatusVinculadas.todas;

  @override
  Widget build(BuildContext context) {
    final ordensFiltradas = filtrarVinculadasPorStatus(
      widget.ordens,
      _filtro,
      (o) => o.estaAberta,
    );
    final emAberto = widget.ordens.where((o) => o.estaAberta).length;
    final concluidas = widget.ordens.where((o) => o.estaConcluida).length;
    final filtroVazioWidget =
        widget.ordens.isNotEmpty && ordensFiltradas.isEmpty
            ? VinculadasFiltroVazioState(
                mensagem: _filtro == FiltroStatusVinculadas.abertas
                    ? 'Nenhuma ordem em aberto vinculada.'
                    : 'Nenhuma ordem concluída vinculada.',
                onMostrarTodas: () => setState(
                  () => _filtro = FiltroStatusVinculadas.todas,
                ),
              )
            : null;

    if (!_SapModalVisualRules.isTemaClaroExclusivo(context)) {
      return _LegacySapModalShell(
        gradientColors: [Colors.orange[600]!, Colors.orange[400]!],
        icon: Icons.receipt_long,
        taskName: widget.task.tarefa,
        titleContent: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Ordens Vinculadas',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            VinculadasStatusBadges(
              total: widget.ordens.length,
              emAberto: emAberto,
              concluidas: concluidas,
              filtroAtivo: _filtro,
              onFiltroChanged: (f) => setState(() => _filtro = f),
            ),
          ],
        ),
        itemCount: ordensFiltradas.length,
        emptyState: filtroVazioWidget,
        itemBuilder: (context, index) => _LegacyOrdemCard(
          ordem: ordensFiltradas[index],
          task: widget.task,
          onCopy: widget.onCopy,
        ),
      );
    }

    return _ActivityGanttSapModalShell(
      title: 'Ordens Vinculadas',
      taskName: widget.task.tarefa,
      icon: Icons.receipt_long,
      headerBadges: VinculadasStatusBadges(
        total: widget.ordens.length,
        emAberto: emAberto,
        concluidas: concluidas,
        filtroAtivo: _filtro,
        onFiltroChanged: (f) => setState(() => _filtro = f),
      ),
      itemCount: ordensFiltradas.length,
      emptyMessage: 'Nenhuma ordem vinculada.',
      emptyState: filtroVazioWidget,
      itemBuilder: (context, index) => _ActivityGanttOrdemCard(
        ordem: ordensFiltradas[index],
        task: widget.task,
        onCopy: widget.onCopy,
      ),
    );
  }
}

/// Submodal de ATs Vinculadas disparado por `_mostrarDialogATs`.
///
/// No tema Claro aplica a variante TFDS navy responsiva; nos temas Escuro e
/// AXIA preserva exatamente a composição, cores e comportamento legados.
class ActivityGanttATsDialog extends StatelessWidget {
  final List<AT> ats;
  final Task task;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const ActivityGanttATsDialog({
    super.key,
    required this.ats,
    required this.task,
    this.onCopy,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required List<AT> ats,
    required Task task,
    Future<void> Function(String texto, String mensagemSucesso)? onCopy,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ActivityGanttATsDialog(
        ats: ats,
        task: task,
        onCopy: onCopy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_SapModalVisualRules.isTemaClaroExclusivo(context)) {
      return _LegacySapModalShell(
        gradientColors: [Colors.purple[600]!, Colors.purple[400]!],
        icon: Icons.assignment,
        taskName: task.tarefa,
        titleContent: const Text(
          'ATs Vinculadas',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        itemCount: ats.length,
        itemBuilder: (context, index) => _LegacyATCard(
          at: ats[index],
          onCopy: onCopy,
        ),
      );
    }

    return _ActivityGanttSapModalShell(
      title: 'ATs Vinculadas',
      taskName: task.tarefa,
      icon: Icons.assignment,
      itemCount: ats.length,
      emptyMessage: 'Nenhuma AT vinculada.',
      itemBuilder: (context, index) => _ActivityGanttATCard(
        at: ats[index],
        onCopy: onCopy,
      ),
    );
  }
}

/// Submodal de SIs Vinculadas disparado por `_mostrarDialogSIs`.
///
/// No tema Claro aplica a variante TFDS navy responsiva; nos temas Escuro e
/// AXIA preserva exatamente a composição, cores e comportamento legados.
class ActivityGanttSIsDialog extends StatelessWidget {
  final List<SI> sis;
  final Task task;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const ActivityGanttSIsDialog({
    super.key,
    required this.sis,
    required this.task,
    this.onCopy,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required List<SI> sis,
    required Task task,
    Future<void> Function(String texto, String mensagemSucesso)? onCopy,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ActivityGanttSIsDialog(
        sis: sis,
        task: task,
        onCopy: onCopy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_SapModalVisualRules.isTemaClaroExclusivo(context)) {
      return _LegacySapModalShell(
        gradientColors: [Colors.teal[600]!, Colors.teal[400]!],
        icon: Icons.info,
        taskName: task.tarefa,
        titleContent: const Text(
          'SIs Vinculadas',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        itemCount: sis.length,
        itemBuilder: (context, index) => _LegacySICard(
          si: sis[index],
          onCopy: onCopy,
        ),
      );
    }

    return _ActivityGanttSapModalShell(
      title: 'SIs Vinculadas',
      taskName: task.tarefa,
      icon: Icons.info_outline_rounded,
      itemCount: sis.length,
      emptyMessage: 'Nenhuma SI vinculada.',
      itemBuilder: (context, index) => _ActivityGanttSICard(
        si: sis[index],
        onCopy: onCopy,
      ),
    );
  }
}

class _ActivityGanttSapModalShell extends StatefulWidget {
  final String title;
  final String taskName;
  final IconData icon;
  final Widget? headerBadges;
  final int itemCount;
  final String emptyMessage;
  final Widget? emptyState;
  final IndexedWidgetBuilder itemBuilder;

  const _ActivityGanttSapModalShell({
    required this.title,
    required this.taskName,
    required this.icon,
    this.headerBadges,
    required this.itemCount,
    required this.emptyMessage,
    this.emptyState,
    required this.itemBuilder,
  });

  @override
  State<_ActivityGanttSapModalShell> createState() =>
      _ActivityGanttSapModalShellState();
}

class _ActivityGanttSapModalShellState
    extends State<_ActivityGanttSapModalShell> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final screenSize = MediaQuery.sizeOf(context);
    final isNarrow = screenSize.width < TFBreakpoints.sm;
    final horizontalInset = isNarrow ? spacing.md : spacing.xl;
    final verticalInset = isNarrow ? spacing.md : spacing.xl;
    final availableWidth = (screenSize.width - horizontalInset * 2).clamp(
      0.0,
      screenSize.width,
    );
    final maxDialogWidth = isNarrow
        ? availableWidth.clamp(0.0, 760.0)
        : (availableWidth < 760.0 ? availableWidth : 760.0);
    final availableHeight = (screenSize.height - verticalInset * 2).clamp(
      0.0,
      screenSize.height,
    );
    final maxDialogHeight = availableHeight < screenSize.height * 0.90
        ? availableHeight
        : screenSize.height * 0.90;
    final maxHeaderHeight = (maxDialogHeight * 0.40).clamp(0.0, 260.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: verticalInset,
      ),
      child: Container(
        width: maxDialogWidth,
        constraints: BoxConstraints(
          maxWidth: maxDialogWidth,
          maxHeight: maxDialogHeight,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusLg,
          border: Border.all(color: colors.borderDefault),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: TFPrimitiveColors.navy800,
              padding: EdgeInsets.fromLTRB(
                isNarrow ? spacing.md : spacing.xl,
                isNarrow ? spacing.md : spacing.lg,
                isNarrow ? spacing.xs : spacing.sm,
                isNarrow ? spacing.md : spacing.lg,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(isNarrow ? 6 : spacing.sm),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: TFRadius.borderRadiusSm,
                    ),
                    child: Icon(
                      widget.icon,
                      color: Colors.white,
                      size: isNarrow ? 20 : 22,
                    ),
                  ),
                  SizedBox(width: isNarrow ? spacing.sm : spacing.md),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxHeaderHeight),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              style: typography.sectionTitle.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                              softWrap: true,
                            ),
                            if (widget.headerBadges != null) ...[
                              SizedBox(height: spacing.xs),
                              widget.headerBadges!,
                            ],
                            SizedBox(height: spacing.xs),
                            Tooltip(
                              message: 'Tarefa: ${widget.taskName}',
                              child: Text(
                                'Tarefa: ${widget.taskName}',
                                style: typography.bodySmall.copyWith(
                                  color: Colors.white.withValues(alpha: 0.92),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(TFIcons.close, color: Colors.white),
                    tooltip: 'Fechar',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: widget.itemCount == 0
                  ? Padding(
                      padding: EdgeInsets.all(spacing.xl),
                      child: Center(
                        heightFactor: 1.0,
                        child: widget.emptyState ??
                            Text(
                              widget.emptyMessage,
                              style: typography.bodyMedium.copyWith(
                                color: colors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                      ),
                    )
                  : Scrollbar(
                      controller: _scrollController,
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.all(
                          isNarrow ? spacing.md : spacing.lg,
                        ),
                        itemCount: widget.itemCount,
                        itemBuilder: widget.itemBuilder,
                      ),
                    ),
            ),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            Container(
              color: colors.surfaceSecondary,
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? spacing.md : spacing.lg,
                vertical: spacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: TFButton(
                      label: 'Fechar',
                      variant: TFButtonVariant.secondary,
                      size: TFButtonSize.medium,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityGanttOrdemCard extends StatelessWidget {
  final Ordem ordem;
  final Task task;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _ActivityGanttOrdemCard({
    required this.ordem,
    required this.task,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final foraTolerancia =
        SapToleranciaRegras.ordemForaTolerancia(task, ordem);
    final tipo = ordem.tipo?.trim();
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

    final statusSisColor = _SapModalVisualRules.statusSistemaColor(statusSis);
    final (statusUsuBg, statusUsuFg) =
        _SapModalVisualRules.statusUsuarioColors(statusUsu);

    return _SapModalCardShell(
      borderColor: foraTolerancia ? colors.danger : colors.borderDefault,
      borderWidth: foraTolerancia ? 1.5 : 1.0,
      leadingIcon: Icons.receipt_long_outlined,
      leadingIconColor: TFPrimitiveColors.amber700,
      leadingBgColor: TFPrimitiveColors.amber50,
      title: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Ordem: ${ordem.ordem}',
                    style: typography.cardTitle.copyWith(
                      color: TFPrimitiveColors.navy800,
                      fontWeight: FontWeight.w700,
                    ),
                    softWrap: true,
                  ),
                  if (foraTolerancia)
                    _SapForaToleranciaBadge(
                      tolerancia: ordem.tolerancia!,
                      fimTarefa: task.dataFim,
                    ),
                  if (!foraTolerancia && ordem.tolerancia != null)
                    _SapModalInlineChip(
                      text:
                          'Tolerância: ${SapToleranciaRegras.formatarData(ordem.tolerancia!)}',
                      icon: Icons.event_outlined,
                      backgroundColor: ordem.estaConcluida
                          ? colors.surfaceSecondary
                          : TFPrimitiveColors.navy50,
                      foregroundColor: ordem.estaConcluida
                          ? colors.textSecondary
                          : TFPrimitiveColors.navy800,
                      borderColor: ordem.estaConcluida
                          ? colors.borderDefault
                          : TFPrimitiveColors.navy100,
                    ),
                  if (tipo != null && tipo.isNotEmpty)
                    _SapModalInlineChip(
                      text: tipo,
                      backgroundColor: colors.surfaceSecondary,
                      foregroundColor: colors.textPrimary,
                      borderColor: colors.borderDefault,
                      fontWeight: FontWeight.w700,
                    ),
                  if (statusSis != null && statusSis.isNotEmpty)
                    _SapModalInlineChip(
                      text: statusSis,
                      backgroundColor: statusSisColor.withValues(alpha: 0.10),
                      foregroundColor: statusSisColor,
                      borderColor: statusSisColor.withValues(alpha: 0.35),
                    ),
                  if (statusUsu != null && statusUsu.isNotEmpty)
                    _SapModalInlineChip(
                      text: statusUsu,
                      backgroundColor: statusUsuBg,
                      foregroundColor: statusUsuFg,
                      fontWeight: FontWeight.w700,
                    ),
                  if (sala != null && sala.isNotEmpty)
                    _SapModalInlineChip(
                      text: 'Sala: $sala',
                      icon: Icons.meeting_room_outlined,
                      backgroundColor: TFPrimitiveColors.navy50,
                      foregroundColor: TFPrimitiveColors.navy800,
                      borderColor: TFPrimitiveColors.navy100,
                    ),
                  if (descricao != null && descricao.isNotEmpty)
                    Text(
                      descricao,
                      style: typography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      softWrap: true,
                    ),
                  if (local != null && local.isNotEmpty)
                    _SapModalInlineChip(
                      text: local,
                      icon: Icons.location_on_outlined,
                      backgroundColor: colors.surfaceSecondary,
                      foregroundColor: colors.textSecondary,
                      borderColor: colors.borderDefault,
                      fontWeight: FontWeight.w500,
                    ),
                ],
              ),
            ),
            SizedBox(width: spacing.xs),
            IconButton(
              icon: Icon(Icons.copy_rounded, size: 18, color: colors.primary),
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              visualDensity: VisualDensity.compact,
              onPressed: () => _SapModalVisualRules.dispatchCopy(
                context,
                ordem.ordem,
                'Ordem copiada!',
                onCopy: onCopy,
              ),
              tooltip: 'Copiar ordem',
            ),
          ],
        ),
      ),
      detailChildren: [
        _SapModalInfoRow(label: 'Tipo', value: ordem.tipo),
        _SapModalInfoRow(label: 'Status Sistema', value: ordem.statusSistema),
        _SapModalInfoRow(label: 'Status Usuário', value: ordem.statusUsuario),
        _SapModalInfoRow(label: 'Texto Breve', value: ordem.textoBreve),
        _SapModalInfoRow(
          label: 'Denominação Local',
          value: ordem.denominacaoLocalInstalacao,
        ),
        _SapModalInfoRow(
          label: 'Denominação Objeto',
          value: ordem.denominacaoObjeto,
        ),
        _SapModalInfoRow(
          label: 'Local Instalação',
          value: ordem.localInstalacao,
        ),
        _SapModalInfoRow(label: 'Sala', value: ordem.sala),
        _SapModalInfoRow(label: 'Local', value: ordem.local),
        _SapModalInfoRow(label: 'Código SI', value: ordem.codigoSI),
        _SapModalInfoRow(label: 'GPM', value: ordem.gpm),
        if (ordem.inicioBase != null)
          _SapModalInfoRow(
            label: 'Início Base',
            value: SapToleranciaRegras.formatarData(ordem.inicioBase!),
          ),
        if (ordem.fimBase != null)
          _SapModalInfoRow(
            label: 'Fim Base',
            value: SapToleranciaRegras.formatarData(ordem.fimBase!),
          ),
        if (ordem.tolerancia != null)
          _SapModalInfoRow(
            label: 'Tolerância',
            value: SapToleranciaRegras.formatarData(ordem.tolerancia!),
          ),
      ],
    );
  }
}

class _ActivityGanttATCard extends StatelessWidget {
  final AT at;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _ActivityGanttATCard({required this.at, this.onCopy});

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final statusSistema = at.statusSistema?.trim();

    return _SapModalCardShell(
      borderColor: colors.borderDefault,
      leadingIcon: Icons.assignment,
      leadingIconColor: TFPrimitiveColors.navy800,
      leadingBgColor: TFPrimitiveColors.navy50,
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: spacing.xs),
              child: Text(
                'AT: ${at.autorzTrab}',
                style: typography.cardTitle.copyWith(
                  color: TFPrimitiveColors.navy800,
                  fontWeight: FontWeight.w700,
                ),
                softWrap: true,
              ),
            ),
          ),
          SizedBox(width: spacing.xs),
          IconButton(
            icon: Icon(Icons.copy_rounded, size: 18, color: colors.primary),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            visualDensity: VisualDensity.compact,
            onPressed: () => _SapModalVisualRules.dispatchCopy(
              context,
              at.autorzTrab,
              'AT copiada!',
              onCopy: onCopy,
            ),
            tooltip: 'Copiar AT',
          ),
        ],
      ),
      subtitle: (statusSistema != null && statusSistema.isNotEmpty)
          ? Padding(
              padding: EdgeInsets.only(top: spacing.xxs, bottom: spacing.xs),
              child: Text(
                'Status: $statusSistema',
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
            )
          : null,
      detailChildren: [
        _SapModalInfoRow(label: 'Edificação', value: at.edificacao),
        _SapModalInfoRow(label: 'Status Sistema', value: at.statusSistema),
        _SapModalInfoRow(label: 'Status Usuário', value: at.statusUsuario),
        _SapModalInfoRow(label: 'Texto Breve', value: at.textoBreve),
        _SapModalInfoRow(label: 'Local Instalação', value: at.localInstalacao),
        _SapModalInfoRow(label: 'Centro Trabalho', value: at.cntrTrab),
        _SapModalInfoRow(label: 'Cen', value: at.cen),
        _SapModalInfoRow(label: 'SI', value: at.si),
        if (at.dataInicio != null)
          _SapModalInfoRow(
            label: 'Data Início',
            value: SapToleranciaRegras.formatarData(at.dataInicio!),
          ),
        if (at.dataFim != null)
          _SapModalInfoRow(
            label: 'Data Fim',
            value: SapToleranciaRegras.formatarData(at.dataFim!),
          ),
      ],
    );
  }
}

class _ActivityGanttSICard extends StatelessWidget {
  final SI si;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _ActivityGanttSICard({required this.si, this.onCopy});

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final tipo = si.tipo?.trim();
    final resumoPeriodo = si.resumoPeriodo?.trim();
    final subtitleParts = <String>[
      if (tipo != null && tipo.isNotEmpty) 'Tipo: $tipo',
      if (resumoPeriodo != null && resumoPeriodo.isNotEmpty) resumoPeriodo,
    ];

    return _SapModalCardShell(
      borderColor: colors.borderDefault,
      leadingIcon: Icons.info_outline_rounded,
      leadingIconColor: TFPrimitiveColors.navy800,
      leadingBgColor: TFPrimitiveColors.navy50,
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: spacing.xs),
              child: Text(
                'SI: ${si.solicitacao}',
                style: typography.cardTitle.copyWith(
                  color: TFPrimitiveColors.navy800,
                  fontWeight: FontWeight.w700,
                ),
                softWrap: true,
              ),
            ),
          ),
          SizedBox(width: spacing.xs),
          IconButton(
            icon: Icon(Icons.copy_rounded, size: 18, color: colors.primary),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            visualDensity: VisualDensity.compact,
            onPressed: () => _SapModalVisualRules.dispatchCopy(
              context,
              si.solicitacao,
              'SI copiada!',
              onCopy: onCopy,
            ),
            tooltip: 'Copiar SI',
          ),
        ],
      ),
      subtitle: subtitleParts.isNotEmpty
          ? Padding(
              padding: EdgeInsets.only(top: spacing.xxs, bottom: spacing.xs),
              child: Text(
                subtitleParts.join(' · '),
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
            )
          : null,
      detailChildren: [
        _SapModalInfoRow(label: 'Tipo', value: si.tipo),
        _SapModalInfoRow(label: 'Status Sistema', value: si.statusSistema),
        _SapModalInfoRow(label: 'Status Usuário', value: si.statusUsuario),
        _SapModalInfoRow(label: 'Texto Breve', value: si.textoBreve),
        _SapModalInfoRow(label: 'Local Instalação', value: si.localInstalacao),
        _SapModalInfoRow(label: 'Criado Por', value: si.criadoPor),
        _SapModalInfoRow(label: 'Centro Trabalho', value: si.cntrTrab),
        _SapModalInfoRow(label: 'Cen', value: si.cen),
        _SapModalInfoRow(label: 'Atrib AT', value: si.atribAT),
        if (si.dataInicio != null)
          _SapModalInfoRow(
            label: 'Data Início',
            value: SapToleranciaRegras.formatarData(si.dataInicio!),
          ),
        if (si.horaInicioFormatada != null)
          _SapModalInfoRow(
            label: 'Hora Início',
            value: si.horaInicioFormatada,
          ),
        if (si.dataFim != null)
          _SapModalInfoRow(
            label: 'Data Fim',
            value: SapToleranciaRegras.formatarData(si.dataFim!),
          ),
        if (si.horaFimFormatada != null)
          _SapModalInfoRow(
            label: 'Hora Fim',
            value: si.horaFimFormatada,
          ),
      ],
    );
  }
}

class _SapModalCardShell extends StatelessWidget {
  final Color borderColor;
  final double borderWidth;
  final IconData leadingIcon;
  final Color leadingIconColor;
  final Color leadingBgColor;
  final Widget title;
  final Widget? subtitle;
  final List<Widget> detailChildren;

  const _SapModalCardShell({
    required this.borderColor,
    this.borderWidth = 1.0,
    required this.leadingIcon,
    required this.leadingIconColor,
    required this.leadingBgColor,
    required this.title,
    this.subtitle,
    required this.detailChildren,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 400;

        return Container(
          margin: EdgeInsets.only(bottom: spacing.md),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: TFRadius.borderRadiusMd,
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: colors.textSecondary,
            collapsedIconColor: colors.textSecondary,
            tilePadding: EdgeInsets.symmetric(
              horizontal: isCompact ? spacing.md : spacing.lg,
              vertical: spacing.xs,
            ),
            childrenPadding: EdgeInsets.zero,
            leading: isCompact
                ? null
                : Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: leadingBgColor,
                      borderRadius: TFRadius.borderRadiusSm,
                    ),
                    child: Icon(
                      leadingIcon,
                      color: leadingIconColor,
                      size: 20,
                    ),
                  ),
            title: title,
            subtitle: subtitle,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? spacing.md : spacing.lg,
                  spacing.xs,
                  isCompact ? spacing.md : spacing.lg,
                  spacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Divider(height: 1, color: colors.borderSubtle),
                    SizedBox(height: spacing.md),
                    ...detailChildren,
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SapModalInlineChip extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final double borderWidth;
  final IconData? icon;
  final FontWeight fontWeight;

  const _SapModalInlineChip({
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.borderWidth = 1.0,
    this.icon,
    this.fontWeight = FontWeight.w600,
  });

  @override
  Widget build(BuildContext context) {
    final textWidget = Text(
      text,
      style: TextStyle(
        color: foregroundColor,
        fontSize: 11,
        fontWeight: fontWeight,
        height: 1.25,
      ),
      softWrap: true,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: borderWidth)
            : null,
      ),
      child: icon == null
          ? textWidget
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 13, color: foregroundColor),
                ),
                const SizedBox(width: 4),
                Flexible(child: textWidget),
              ],
            ),
    );
  }
}

class _SapForaToleranciaBadge extends StatelessWidget {
  final DateTime tolerancia;
  final DateTime fimTarefa;

  const _SapForaToleranciaBadge({
    required this.tolerancia,
    required this.fimTarefa,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final dias = DateTime(fimTarefa.year, fimTarefa.month, fimTarefa.day)
        .difference(DateTime(tolerancia.year, tolerancia.month, tolerancia.day))
        .inDays;

    return Tooltip(
      message:
          'Fim da tarefa (${SapToleranciaRegras.formatarData(fimTarefa)}) é $dias dia(s) após a tolerância',
      child: _SapModalInlineChip(
        text:
            'Após tolerância (${SapToleranciaRegras.formatarData(tolerancia)}) +$dias d',
        icon: Icons.event_busy,
        backgroundColor: colors.dangerBackground,
        foregroundColor: TFPrimitiveColors.red700,
        borderColor: colors.danger,
        borderWidth: 1.2,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _SapModalInfoRow extends StatelessWidget {
  final String label;
  final String? value;

  const _SapModalInfoRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledFont = MediaQuery.textScalerOf(context).scale(13);
        final stackVertically = constraints.maxWidth < 380 || scaledFont >= 17.5;

        if (stackVertically) {
          return Padding(
            padding: EdgeInsets.only(bottom: spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: typography.labelMedium.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  softWrap: true,
                ),
                SizedBox(height: spacing.xxs),
                Text(
                  trimmed,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    height: 1.4,
                  ),
                  softWrap: true,
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 148,
                child: Text(
                  label,
                  style: typography.labelMedium.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  softWrap: true,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  trimmed,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    height: 1.4,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SapModalVisualRules {
  const _SapModalVisualRules._();

  static bool isTemaClaroExclusivo(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia =
        colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  static Future<void> dispatchCopy(
    BuildContext context,
    String text,
    String successMessage, {
    Future<void> Function(String texto, String mensagemSucesso)? onCopy,
  }) {
    if (onCopy != null) {
      return onCopy(text, successMessage);
    }
    return copyCode(context, text, successMessage);
  }

  static Future<void> copyCode(
    BuildContext context,
    String text,
    String successMessage,
  ) {
    return ClipboardHelper.copyAndNotify(
      context,
      text,
      successMessage: successMessage,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  static Color statusSistemaColor(String? statusSistema) {
    if (statusSistema == null || statusSistema.isEmpty) {
      return TFPrimitiveColors.slate600;
    }
    final status = statusSistema.toUpperCase();
    if (status.contains('MSPR')) return TFPrimitiveColors.amber700;
    if (status.contains('MSPN')) return TFPrimitiveColors.blue700;
    if (status.contains('MECE') || status.contains('CONC')) {
      return TFPrimitiveColors.green700;
    }
    return TFPrimitiveColors.navy800;
  }

  static (Color bg, Color fg) statusUsuarioColors(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) {
      return (TFPrimitiveColors.slate600, Colors.white);
    }
    final status = statusUsuario.toUpperCase();
    if (status.contains('CONC')) {
      return (TFPrimitiveColors.green700, Colors.white);
    }
    if (status.contains('CADU') || status.contains('CAIM')) {
      return (TFPrimitiveColors.slate600, Colors.white);
    }
    if (status.contains('REGI')) {
      return (TFPrimitiveColors.amber700, Colors.white);
    }
    if (status.contains('EMAM')) {
      return (TFPrimitiveColors.amber400, TFPrimitiveColors.slate900);
    }
    if (status.contains('ANLS')) {
      return (TFPrimitiveColors.blue700, Colors.white);
    }
    return (TFPrimitiveColors.slate600, Colors.white);
  }

  static Color legacyWithOpacity(Color color, double opacity) {
    return color.withAlpha((255 * opacity).round());
  }

  static Color legacyStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.grey;
    final status = statusUsuario.toUpperCase();
    if (status.contains('CONC')) return Colors.green;
    if (status.contains('CADU') || status.contains('CAIM')) return Colors.grey;
    if (status.contains('REGI')) return Colors.orange;
    if (status.contains('EMAM')) return Colors.yellow[700] ?? Colors.amber;
    if (status.contains('ANLS')) return Colors.blue;
    return Colors.grey;
  }

  static Color legacyStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;
    final status = statusUsuario.toUpperCase();
    if (status.contains('EMAM')) return Colors.black;
    return Colors.white;
  }

  static Color legacyStatusSistemaColor(String? statusSistema) {
    if (statusSistema == null || statusSistema.isEmpty) return Colors.grey;
    final status = statusSistema.toUpperCase();
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    if (status.contains('MECE') || status.contains('CONC')) return Colors.green;
    return const Color(0xFF1E3A5F);
  }
}

class _LegacySapModalShell extends StatelessWidget {
  final List<Color> gradientColors;
  final IconData icon;
  final Widget titleContent;
  final String taskName;
  final int itemCount;
  final Widget? emptyState;
  final IndexedWidgetBuilder itemBuilder;

  const _LegacySapModalShell({
    required this.gradientColors,
    required this.icon,
    required this.titleContent,
    required this.taskName,
    required this.itemCount,
    this.emptyState,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: gradientColors,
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
                      color: _SapModalVisualRules.legacyWithOpacity(
                        Colors.white,
                        0.2,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleContent,
                        Text(
                          'Tarefa: $taskName',
                          style: TextStyle(
                            color: _SapModalVisualRules.legacyWithOpacity(
                              Colors.white,
                              0.9,
                            ),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: itemCount == 0 && emptyState != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: emptyState!,
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: itemCount,
                      itemBuilder: itemBuilder,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegacyOrdemCard extends StatelessWidget {
  final Ordem ordem;
  final Task task;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _LegacyOrdemCard({
    required this.ordem,
    required this.task,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final foraTolerancia =
        SapToleranciaRegras.ordemForaTolerancia(task, ordem);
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.black, 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: foraTolerancia
            ? Border.all(color: Colors.red.shade600, width: 1.5)
            : Border.all(
                color: _SapModalVisualRules.legacyWithOpacity(
                  Colors.orange,
                  0.25,
                ),
              ),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.orange, 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.receipt_long_outlined,
            color: Colors.orange,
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
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFFE65100),
                      ),
                    ),
                    if (foraTolerancia)
                      ForaToleranciaBadge(
                        tolerancia: ordem.tolerancia!,
                        fimTarefa: task.dataFim,
                      ),
                    if (!foraTolerancia && ordem.tolerancia != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _SapModalVisualRules.legacyWithOpacity(
                            Colors.blueGrey,
                            0.10,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _SapModalVisualRules.legacyWithOpacity(
                              Colors.blueGrey,
                              0.28,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.event_outlined,
                              size: 13,
                              color: Colors.blueGrey[800],
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Tolerância: ${SapToleranciaRegras.formatarData(ordem.tolerancia!)}',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.blueGrey[800],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (ordem.tipo != null && ordem.tipo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          ordem.tipo!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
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
                          color: _SapModalVisualRules.legacyWithOpacity(
                            _SapModalVisualRules.legacyStatusSistemaColor(
                              statusSis,
                            ),
                            0.12,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _SapModalVisualRules.legacyWithOpacity(
                              _SapModalVisualRules.legacyStatusSistemaColor(
                                statusSis,
                              ),
                              0.4,
                            ),
                          ),
                        ),
                        child: Text(
                          statusSis,
                          style: TextStyle(
                            color: _SapModalVisualRules.legacyStatusSistemaColor(
                              statusSis,
                            ),
                            fontSize: 11,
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
                          color: _SapModalVisualRules.legacyStatusUsuarioColor(
                            statusUsu,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusUsu,
                          style: TextStyle(
                            color:
                                _SapModalVisualRules.legacyStatusUsuarioTextColor(
                                  statusUsu,
                                ),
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
                          color: _SapModalVisualRules.legacyWithOpacity(
                            Colors.indigo,
                            0.08,
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _SapModalVisualRules.legacyWithOpacity(
                              Colors.indigo,
                              0.25,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.meeting_room_outlined,
                              size: 13,
                              color: Colors.indigo,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Sala: $sala',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.indigo,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (descricao != null && descricao.isNotEmpty)
                      Text(
                        descricao,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[850],
                        ),
                      ),
                    if (local != null && local.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: Colors.grey[700],
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                local,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey[700],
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
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: Colors.blue,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _SapModalVisualRules.dispatchCopy(
                  context,
                  ordem.ordem,
                  'Ordem copiada!',
                  onCopy: onCopy,
                ),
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
                const Divider(height: 1),
                const SizedBox(height: 12),
                _LegacySapInfoRow(label: 'Tipo', value: ordem.tipo),
                _LegacySapInfoRow(
                  label: 'Status Sistema',
                  value: ordem.statusSistema,
                ),
                _LegacySapInfoRow(
                  label: 'Status Usuário',
                  value: ordem.statusUsuario,
                ),
                _LegacySapInfoRow(
                  label: 'Texto Breve',
                  value: ordem.textoBreve,
                ),
                _LegacySapInfoRow(
                  label: 'Denominação Local',
                  value: ordem.denominacaoLocalInstalacao,
                ),
                _LegacySapInfoRow(
                  label: 'Denominação Objeto',
                  value: ordem.denominacaoObjeto,
                ),
                _LegacySapInfoRow(
                  label: 'Local Instalação',
                  value: ordem.localInstalacao,
                ),
                _LegacySapInfoRow(label: 'Sala', value: ordem.sala),
                _LegacySapInfoRow(label: 'Local', value: ordem.local),
                _LegacySapInfoRow(label: 'Código SI', value: ordem.codigoSI),
                _LegacySapInfoRow(label: 'GPM', value: ordem.gpm),
                if (ordem.inicioBase != null)
                  _LegacySapInfoRow(
                    label: 'Início Base',
                    value: SapToleranciaRegras.formatarData(ordem.inicioBase!),
                  ),
                if (ordem.fimBase != null)
                  _LegacySapInfoRow(
                    label: 'Fim Base',
                    value: SapToleranciaRegras.formatarData(ordem.fimBase!),
                  ),
                if (ordem.tolerancia != null)
                  _LegacySapInfoRow(
                    label: 'Tolerância',
                    value: SapToleranciaRegras.formatarData(ordem.tolerancia!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegacyATCard extends StatelessWidget {
  final AT at;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _LegacyATCard({required this.at, this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.black, 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: _SapModalVisualRules.legacyWithOpacity(Colors.purple, 0.2),
        ),
      ),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.purple, 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.assignment, color: Colors.purple, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'AT: ${at.autorzTrab}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black87,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.blue),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _SapModalVisualRules.dispatchCopy(
                context,
                at.autorzTrab,
                'AT copiada!',
                onCopy: onCopy,
              ),
              tooltip: 'Copiar AT',
            ),
          ],
        ),
        subtitle: at.statusSistema != null
            ? Text(
                'Status: ${at.statusSistema}',
                style: const TextStyle(color: Colors.black54),
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegacySapInfoRow(label: 'Edificação', value: at.edificacao),
                _LegacySapInfoRow(
                  label: 'Status Sistema',
                  value: at.statusSistema,
                ),
                _LegacySapInfoRow(
                  label: 'Status Usuário',
                  value: at.statusUsuario,
                ),
                _LegacySapInfoRow(label: 'Texto Breve', value: at.textoBreve),
                _LegacySapInfoRow(
                  label: 'Local Instalação',
                  value: at.localInstalacao,
                ),
                _LegacySapInfoRow(
                  label: 'Centro Trabalho',
                  value: at.cntrTrab,
                ),
                _LegacySapInfoRow(label: 'Cen', value: at.cen),
                _LegacySapInfoRow(label: 'SI', value: at.si),
                if (at.dataInicio != null)
                  _LegacySapInfoRow(
                    label: 'Data Início',
                    value: SapToleranciaRegras.formatarData(at.dataInicio!),
                  ),
                if (at.dataFim != null)
                  _LegacySapInfoRow(
                    label: 'Data Fim',
                    value: SapToleranciaRegras.formatarData(at.dataFim!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegacySICard extends StatelessWidget {
  final SI si;
  final Future<void> Function(String texto, String mensagemSucesso)? onCopy;

  const _LegacySICard({required this.si, this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.black, 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: _SapModalVisualRules.legacyWithOpacity(Colors.teal, 0.2),
        ),
      ),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _SapModalVisualRules.legacyWithOpacity(Colors.teal, 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.info, color: Colors.teal, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'SI: ${si.solicitacao}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black87,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.blue),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _SapModalVisualRules.dispatchCopy(
                context,
                si.solicitacao,
                'SI copiada!',
                onCopy: onCopy,
              ),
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
                style: const TextStyle(color: Colors.black54),
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LegacySapInfoRow(label: 'Tipo', value: si.tipo),
                _LegacySapInfoRow(
                  label: 'Status Sistema',
                  value: si.statusSistema,
                ),
                _LegacySapInfoRow(
                  label: 'Status Usuário',
                  value: si.statusUsuario,
                ),
                _LegacySapInfoRow(label: 'Texto Breve', value: si.textoBreve),
                _LegacySapInfoRow(
                  label: 'Local Instalação',
                  value: si.localInstalacao,
                ),
                _LegacySapInfoRow(label: 'Criado Por', value: si.criadoPor),
                _LegacySapInfoRow(
                  label: 'Centro Trabalho',
                  value: si.cntrTrab,
                ),
                _LegacySapInfoRow(label: 'Cen', value: si.cen),
                _LegacySapInfoRow(label: 'Atrib AT', value: si.atribAT),
                if (si.dataInicio != null)
                  _LegacySapInfoRow(
                    label: 'Data Início',
                    value: SapToleranciaRegras.formatarData(si.dataInicio!),
                  ),
                if (si.horaInicioFormatada != null)
                  _LegacySapInfoRow(
                    label: 'Hora Início',
                    value: si.horaInicioFormatada,
                  ),
                if (si.dataFim != null)
                  _LegacySapInfoRow(
                    label: 'Data Fim',
                    value: SapToleranciaRegras.formatarData(si.dataFim!),
                  ),
                if (si.horaFimFormatada != null)
                  _LegacySapInfoRow(
                    label: 'Hora Fim',
                    value: si.horaFimFormatada,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegacySapInfoRow extends StatelessWidget {
  final String label;
  final String? value;

  const _LegacySapInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value!,
              style: const TextStyle(
                fontSize: 13,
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
}
