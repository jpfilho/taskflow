import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/clipboard_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/task.dart';
import '../models/executor.dart';
import '../models/equipe.dart';
import '../models/tipo_atividade.dart';
import '../models/divisao.dart';
import 'package:task2026/widgets/common/taskflow_calendar_marker_tooltip.dart';
import '../models/feriado.dart';
import '../models/status.dart';
import '../services/task_service.dart';
import '../services/executor_service.dart';
import '../services/equipe_service.dart';
import '../services/status_service.dart';
import '../services/performance_monitor.dart';
import '../services/tipo_atividade_service.dart';
import '../services/auth_service_simples.dart';
import '../services/divisao_service.dart';
import '../services/feriado_service.dart';
import '../services/anexo_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../services/tab_sync_service.dart';
import '../services/conflict_service.dart';
import '../utils/responsive.dart';
import '../utils/conflict_detection.dart';
import 'common/taskflow_tooltip.dart';
import 'common/activity_table_style.dart';
import 'common/activity_split_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../design_system/taskflow_design_system.dart';

class TeamScheduleView extends StatefulWidget {
  final TaskService taskService;
  final ExecutorService executorService;
  final DateTime startDate;
  final DateTime endDate;
  /// Conflitos identificados no backend (v_conflict_por_dia_executor / v_conflict_execution_events).
  /// Quando fornecido, a tela usa as mesmas regras da tela de atividades (Gantt).
  final ConflictService? conflictService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  final int tasksVersion; // Versão para detectar atualizações externas
  /// Filtros da barra da tela Equipes: divisao, empresa, funcao, matricula, nome (valores separados por vírgula).
  final Map<String, String?>? teamFilters;
  /// Callback com opções para os dropdowns da barra (divisoes, empresas, funcoes, matriculas, nomes) — mesmos dados da tabela.
  final void Function(Map<String, List<String>>)? onTeamDataLoaded;
  final VoidCallback? onTasksUpdated; // Callback para notificar quando tarefas são atualizadas
  final void Function(Task, {String? executorIdToEdit})? onEdit; // Callback para editar tarefa
  final Function(Task)? onDelete; // Callback para deletar tarefa
  final Function(Task)? onDuplicate; // Callback para duplicar tarefa
  final Function(Task)? onCreateSubtask; // Callback para criar subtarefa

  const TeamScheduleView({
    super.key,
    required this.taskService,
    required this.executorService,
    required this.startDate,
    required this.endDate,
    this.conflictService,
    this.filteredTasks,
    this.tasksVersion = 0,
    this.teamFilters,
    this.onTeamDataLoaded,
    this.onTasksUpdated,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
  });

  /// Helper canônico de checagem se uma tarefa está atribuída ao executor (por UUID)
  static bool isTaskAssignedToExecutor(Task task, Executor executor) {
    final execId = executor.id.trim().toLowerCase();
    if (execId.isEmpty) return false;

    if (task.executorIds.any((id) => id.trim().toLowerCase() == execId)) {
      return true;
    }
    if (task.executorPeriods.any((ep) => ep.executorId.trim().toLowerCase() == execId)) {
      return true;
    }
    return false;
  }

  /// Helper canônico de checagem se qualquer executor da tarefa pertence à equipe selecionada
  static bool taskMatchesSelectedTeam(Task task, Set<String> teamExecutorIds) {
    if (teamExecutorIds.isEmpty) return false;

    final taskExecutorIds = <String>{
      ...task.executorIds
          .map((id) => id.trim().toLowerCase())
          .where((id) => id.isNotEmpty),
      ...task.executorPeriods
          .map((p) => p.executorId.trim().toLowerCase())
          .where((id) => id.isNotEmpty),
    };

    return taskExecutorIds.any(teamExecutorIds.contains);
  }

  static const Key claroCompactToolbarKey = Key('team_schedule_compact_toolbar');
  static const Key claroDesktopCommandsKey = Key('team_schedule_desktop_gantt_commands');
  static const Key claroTableHorizontalScrollKey = Key('team_schedule_table_horizontal_scroll');
  static const Key claroMainHorizontalScrollKey = Key('team_schedule_main_horizontal_scroll');
  static const Key claroEmptyStateKey = Key('team_schedule_empty_state');

  /// Contraste WCAG AA (~5.8:1) para destaque de conflito no tema Claro.
  static const Color claroConflictRowBackground = TFPrimitiveColors.red50;
  static const Color claroConflictTextColor = TFPrimitiveColors.red700;

  /// Indica se o tema atual está em transição animada (cores interpoladas pelo
  /// `AnimatedTheme` entre Claro, Escuro ou AXIA).
  static bool isThemeTransitioning(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<TaskFlowThemeExtension>();
    final colors = ext?.colors;
    if (colors == null) return false;
    final settledLight = theme.brightness == Brightness.light &&
        colors.primary == TFPrimitiveColors.blue600 &&
        colors.background == TFPrimitiveColors.slate50 &&
        colors.textPrimary == TFPrimitiveColors.slate900;
    final settledDark = theme.brightness == Brightness.dark &&
        colors.primary == TFPrimitiveColors.blue500 &&
        colors.background == TFPrimitiveColors.slate950 &&
        colors.textPrimary == TFPrimitiveColors.slate50;
    final settledAxia = theme.brightness == Brightness.light &&
        colors.primary == TFPrimitiveColors.axiaBlue &&
        colors.background == TFPrimitiveColors.axiaOffWhite &&
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !(settledLight || settledDark || settledAxia);
  }

  /// Identifica exclusivamente o tema Claro assentado (preserva Escuro, AXIA e
  /// estados intermediários de transição no caminho original).
  static bool isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final ext = theme.extension<TaskFlowThemeExtension>();
    final colors = ext?.colors;
    if (colors != null) {
      return colors.primary == TFPrimitiveColors.blue600 &&
          colors.background == TFPrimitiveColors.slate50 &&
          colors.textPrimary == TFPrimitiveColors.slate900;
    }
    final isAxia = theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  @override
  State<TeamScheduleView> createState() => _TeamScheduleViewState();
}

class ExecutorTaskRow {
  final Executor executor;
  final List<Task> tasks;

  ExecutorTaskRow({
    required this.executor,
    required this.tasks,
  });
}

class _TeamScheduleViewState extends State<TeamScheduleView> {
  List<Task> _tasks = [];
  List<Executor> _executores = [];
  bool _isLoading = true;
  List<ExecutorTaskRow> _executorRows = [];
  List<Executor> _coordenadoresPerfil = [];
  Map<String, Set<DateTime>> _conflictDaysByExecutor = {};
  List<Task> _cachedTasksForConflict = [];
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _ganttVerticalScrollController = ScrollController();
  final ScrollController _ganttHorizontalScrollController = ScrollController();
  final ScrollController _ganttBottomHorizontalScrollController = ScrollController();
  final ScrollController _mainHorizontalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final ScrollController _ganttMonthHorizontalScrollController = ScrollController();
  
  // Controle de scroll horizontal das linhas (um controller por linha para evitar assertion error)
  final List<ScrollController> _rowScrollControllers = [];
  bool _isHorizScrolling = false;

  Set<String>? _conflictFilterTaskIds;
  String? _conflictFilterExecutorId;

  ScrollController _getRowController(int index) {
    while (_rowScrollControllers.length <= index) {
      _rowScrollControllers.add(ScrollController());
    }
    return _rowScrollControllers[index];
  }

  void _syncTeamHorizScroll(ScrollController source) {
    if (_isHorizScrolling) return;
    _isHorizScrolling = true;
    final offset = source.offset;

    try {
      // 1. Sincronizar cabeçalho
      if (_ganttHorizontalScrollController.hasClients && _ganttHorizontalScrollController != source) {
        if ((_ganttHorizontalScrollController.offset - offset).abs() > 1.0) {
          _ganttHorizontalScrollController.jumpTo(offset.clamp(0.0, _ganttHorizontalScrollController.position.maxScrollExtent));
        }
      }
      // 1.1 Sincronizar cabeçalho de meses
      if (_ganttMonthHorizontalScrollController.hasClients && _ganttMonthHorizontalScrollController != source) {
        if ((_ganttMonthHorizontalScrollController.offset - offset).abs() > 1.0) {
          _ganttMonthHorizontalScrollController.jumpTo(offset.clamp(0.0, _ganttMonthHorizontalScrollController.position.maxScrollExtent));
        }
      }
      // 2. Sincronizar barra inferior
      if (_ganttBottomHorizontalScrollController.hasClients && _ganttBottomHorizontalScrollController != source) {
        if ((_ganttBottomHorizontalScrollController.offset - offset).abs() > 1.0) {
          _ganttBottomHorizontalScrollController.jumpTo(offset.clamp(0.0, _ganttBottomHorizontalScrollController.position.maxScrollExtent));
        }
      }
      // 3. Sincronizar todas as linhas
      for (var controller in _rowScrollControllers) {
        if (controller.hasClients && controller != source) {
          if ((controller.offset - offset).abs() > 1.0) {
            controller.jumpTo(offset.clamp(0.0, controller.position.maxScrollExtent));
          }
        }
      }
    } catch (_) {}

    _isHorizScrolling = false;
  }

  final double _rowHeight = 30.0;
  static const double _kTeamFullTableWidth = 630.0;
  static const double _kClaroDesktopCommandsWidth = 136.0;
  static const String _prefSplitWidthKey = 'team_split_table_width_v1';
  static const String _prefGanttFitKey = 'team_gantt_fit_mode_v1';
  double? _preferredTableWidth;
  bool _isDraggingSplit = false;
  String _ganttFitMode = 'standard'; // standard | fit | compact | expanded
  final ValueNotifier<int?> _hoveredRowIndex = ValueNotifier<int?>(null);

  double _claroTextScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
  }

  double _effectiveRowHeight(BuildContext context, bool isClaro) {
    if (!isClaro) return _rowHeight;
    final scale = _claroTextScale(context);
    return (32.0 + (scale - 1.0) * 16.0).roundToDouble();
  }

  double _effectiveMonthHeaderHeight(
    BuildContext context,
    bool isClaro,
    bool isCompact,
  ) {
    if (!isClaro) return isCompact ? 0.0 : Responsive.kActivitiesHeaderTopHeight;
    final scale = _claroTextScale(context);
    return (28.0 + (scale - 1.0) * 8.0).roundToDouble();
  }

  double _effectiveDayHeaderHeight(BuildContext context, bool isClaro) {
    if (!isClaro) return Responsive.kActivitiesHeaderRowHeight;
    final scale = _claroTextScale(context);
    return (Responsive.kActivitiesHeaderRowHeight + (scale - 1.0) * 8.0)
        .roundToDouble();
  }

  ({
    double divisao,
    double empresa,
    double funcao,
    double matricula,
    double tarefas,
    double nome,
    double total,
  }) _tableColumnWidths(
    BuildContext context, {
    required bool isClaro,
    required bool isCompact,
  }) {
    if (!isClaro || !isCompact) {
      return (
        divisao: 100.0,
        empresa: 100.0,
        funcao: 100.0,
        matricula: 100.0,
        tarefas: 80.0,
        nome: 150.0,
        total: _kTeamFullTableWidth,
      );
    }
    return (
      divisao: 74.0,
      empresa: 78.0,
      funcao: 84.0,
      matricula: 82.0,
      tarefas: 66.0,
      nome: 136.0,
      total: 520.0,
    );
  }

  double _compactClaroDayWidth(int daysCount, double viewportWidth) {
    final safeDays = daysCount > 0 ? daysCount : 1;
    switch (_ganttFitMode) {
      case 'compact':
        return 26.0;
      case 'expanded':
        return 52.0;
      case 'fit':
        return ((viewportWidth - 16.0) / safeDays).clamp(24.0, 64.0);
      case 'standard':
      default:
        return 32.0;
    }
  }

  Future<void> _loadSplitPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedWidth = prefs.getDouble(_prefSplitWidthKey);
      final savedFit = prefs.getString(_prefGanttFitKey);
      if (!mounted) return;
      setState(() {
        if (savedWidth != null && savedWidth >= ActivitySplitLayout.minTable) {
          _preferredTableWidth = savedWidth;
        }
        if (savedFit != null && const {'standard', 'fit', 'compact', 'expanded'}.contains(savedFit)) {
          _ganttFitMode = savedFit;
        }
      });
    } catch (_) {}
  }

  Future<void> _saveSplitWidth(double? width) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (width == null) {
        await prefs.remove(_prefSplitWidthKey);
      } else {
        await prefs.setDouble(_prefSplitWidthKey, width);
      }
    } catch (_) {}
  }

  Future<void> _setGanttFitMode(String mode) async {
    setState(() => _ganttFitMode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefGanttFitKey, mode);
    } catch (_) {}
  }

  bool _isScrolling = false;
  bool _showSegmentTexts = true; // exibe textos por padrão
  bool _showOnlyLocalText = true; // padrão: mostrar só local; botão alterna para local+tarefa
  // Controle de verbosidade de logs desta tela (apenas em debug)
  final bool _verboseLogs = false;
  void _v(Object message) {
    if (kDebugMode && _verboseLogs) {
      // ignore: avoid_print
      print(message);
    }
  }
  
  // Variáveis para tipos de atividade e cores (inicialização preguiçosa para tolerar modo offline/testes)
  TipoAtividadeService? _tipoAtividadeService;
  Map<String, TipoAtividade> _tipoAtividadeMap = {}; // Mapa de código de tipo -> TipoAtividade
  
  // Variáveis para feriados
  FeriadoService? _feriadoService;
  Map<DateTime, List<Feriado>> _feriadosMap = {}; // Mapa de data -> Lista de feriados
  
  // Serviço de autenticação para obter perfil do usuário
  AuthServiceSimples? _authService;
  
  // Serviço de sincronização entre abas
  StreamSubscription<Map<String, dynamic>>? _tabSyncSubscription;
  
  // Subscription do Supabase Realtime
  RealtimeChannel? _realtimeChannel;

  // Conflitos do backend (v_conflict_por_dia_executor / v_conflict_execution_events) — mesma regra da tela de atividades
  Map<String, ConflictInfo>? _conflictMapFromBackend;
  Map<String, List<ExecutionEventFromBackend>>? _eventsByDayFromBackend;
  bool _useBackendConflicts = false;

  // Normalização simples para comparações de nomes/logins (sem acentos e caixa-baixa)
  String _normalizeText(String input) {
    var normalized = input.toLowerCase().trim();
    const withDiacritics = 'áàâãäåçéèêëíìîïñóòôõöúùûüýÿÁÀÂÃÄÅÇÉÈÊËÍÌÎÏÑÓÒÔÕÖÚÙÛÜÝ';
    const without =        'aaaaaaceeeeiiiinooooouuuuyyAAAAAACEEEEIIIINOOOOOUUUUY';
    for (var i = 0; i < withDiacritics.length && i < without.length; i++) {
      normalized = normalized.replaceAll(withDiacritics[i], without[i]);
    }
    // Remover pontuação e espaços para comparar nomes compostos
    normalized = normalized.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return normalized;
  }
  
  // Serviços para modal de atividades
  StatusService? _statusService;
  Map<String, Status> _statusMap = {}; // Mapa de código de status -> Status

  // Serviço de equipes e mapeamentos de membros
  EquipeService? _equipeService;
  List<Equipe> _todasEquipes = [];
  Map<String, Set<String>> _equipesPorExecutorId = {};
  
  // Mapas para armazenar contagens do SAP por tarefa
  Map<String, int> _notasSAPCount = {};
  Map<String, int> _ordensCount = {};
  Map<String, int> _atsCount = {};
  Map<String, int> _sisCount = {};
  bool _isRefreshing = false; // Indicador de atualização manual

  AuthServiceSimples? _resolveAuthService() {
    try {
      return _authService ??= AuthServiceSimples();
    } catch (_) {
      return null;
    }
  }

  Future<List<TipoAtividade>> _loadTiposAtividadeSafe() async {
    try {
      return await (_tipoAtividadeService ??= TipoAtividadeService())
          .getAllTiposAtividade();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Status>> _loadStatusesSafe() async {
    try {
      return await (_statusService ??= StatusService()).getAllStatus();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Equipe>> _loadEquipesSafe({
    required bool isRestrictedUser,
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  }) async {
    try {
      final equipeService = _equipeService ??= EquipeService();
      if (isRestrictedUser) {
        return await equipeService.getEquipesPorPerfilUsuario(
          regionalIds: regionalIds,
          divisaoIds: divisaoIds,
          segmentoIds: segmentoIds,
        );
      }
      return await equipeService.getEquipesAtivas();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Divisao>> _loadDivisoesSafe(bool shouldLoad) async {
    if (!shouldLoad) return const [];
    try {
      return await DivisaoService().getAllDivisoes();
    } catch (_) {
      return const [];
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSplitPreferences();
    print('🚀 TeamScheduleView: initState');
    
    // Sincronizar scroll vertical (tabela e Gantt)
    _tableVerticalScrollController.addListener(() {
      if (!_isScrolling && _ganttVerticalScrollController.hasClients) {
        _isScrolling = true;
        _ganttVerticalScrollController.jumpTo(_tableVerticalScrollController.offset);
        _isScrolling = false;
      }
    });
    
    _ganttVerticalScrollController.addListener(() {
      if (!_isScrolling && _tableVerticalScrollController.hasClients) {
        _isScrolling = true;
        _tableVerticalScrollController.jumpTo(_ganttVerticalScrollController.offset);
        _isScrolling = false;
      }
    });

    // Sincronizar scroll horizontal (Cabeçalho -> Outros)
    _ganttHorizontalScrollController.addListener(() {
      _syncTeamHorizScroll(_ganttHorizontalScrollController);
    });

    // Sincronizar scroll horizontal (Barra Inferior -> Outros)
    _ganttBottomHorizontalScrollController.addListener(() {
      _syncTeamHorizScroll(_ganttBottomHorizontalScrollController);
    });

    // Sincronizar scroll horizontal (Cabeçalho Meses -> Outros)
    _ganttMonthHorizontalScrollController.addListener(() {
      _syncTeamHorizScroll(_ganttMonthHorizontalScrollController);
    });
    
    // Inicializar sincronização entre abas (apenas no web)
    if (kIsWeb) {
      try {
        TabSyncService().initialize();
        _tabSyncSubscription = TabSyncService().events.listen((event) {
          final type = event['type']?.toString() ?? 'null';
          print('📡 TeamScheduleView: Evento recebido via BroadcastChannel: $type');
          
          if (type == 'task_created' || type == 'task_updated' || type == 'task_deleted' || type == 'tasks_reload') {
            // Forçar atualização da view materializada e recarregar dados
            print('🔄 TeamScheduleView: Recarregando dados devido a evento de outra aba: $type');
            if (mounted) {
              _reloadWithViewRefresh(showLoading: false);
              // Notificar o callback se existir
              if (widget.onTasksUpdated != null) {
                widget.onTasksUpdated!();
              }
            }
          }
        });
        print('✅ TeamScheduleView: Sincronização entre abas inicializada');
      } catch (e) {
        print('⚠️ Erro ao inicializar sincronização entre abas: $e');
      }
    }
    
    // Inicializar Supabase Realtime para escutar mudanças na tabela tasks
    try {
      _realtimeChannel = widget.taskService.subscribeToTasks(
        onUpsert: (task) {
          print('📡 TeamScheduleView: Tarefa criada/atualizada via Supabase Realtime: ${task.id}');
          // Forçar atualização da view materializada e recarregar dados
          if (mounted) {
            _reloadWithViewRefresh(showLoading: false);
            // Notificar o callback se existir
            if (widget.onTasksUpdated != null) {
              widget.onTasksUpdated!();
            }
          }
        },
        onDelete: (taskId) {
          print('📡 TeamScheduleView: Tarefa deletada via Supabase Realtime: $taskId');
          // Forçar atualização da view materializada e recarregar dados
          if (mounted) {
            _reloadWithViewRefresh(showLoading: false);
            // Notificar o callback se existir
            if (widget.onTasksUpdated != null) {
              widget.onTasksUpdated!();
            }
          }
        },
      );
      print('✅ TeamScheduleView: Subscription Supabase Realtime ativada');
    } catch (e) {
      print('⚠️ Erro ao inicializar Supabase Realtime: $e');
    }
    
    _loadData();
    _loadSAPCounts();
  }

  /// Carrega conflitos do backend (v_conflict_por_dia_executor / v_conflict_execution_events).
  /// Mesma fonte da tela de atividades (Gantt).
  Future<void> _loadBackendConflicts({bool rebuildRows = true}) async {
    final cs = widget.conflictService;
    if (cs == null) return;
    
    // Otimização: Só buscar se tivermos executores carregados
    if (_executores.isEmpty) return;
    
    // Filtrar apenas executores ativos que de fato possuem tarefas no período (relevantes)
    final activeExecutorIds = _executores.map((e) => e.id.trim().toLowerCase()).toSet();
    final relevantExecutorIds = <String>{};
    for (final task in _tasks) {
      for (final id in task.executorIds) {
        final lower = id.trim().toLowerCase();
        if (lower.isNotEmpty && activeExecutorIds.contains(lower)) {
          relevantExecutorIds.add(id.trim());
        }
      }
      for (final ep in task.executorPeriods) {
        final lower = ep.executorId.trim().toLowerCase();
        if (lower.isNotEmpty && activeExecutorIds.contains(lower)) {
          relevantExecutorIds.add(ep.executorId.trim());
        }
      }
    }

    // Se não houver executores com tarefas no período, não há conflitos a buscar
    if (relevantExecutorIds.isEmpty) {
      if (mounted && _useBackendConflicts) {
        setState(() {
          _useBackendConflicts = false;
          _conflictMapFromBackend = null;
          _eventsByDayFromBackend = null;
          _conflictFilterTaskIds = null;
          _conflictFilterExecutorId = null;
        });
      }
      return;
    }

    final ok = await cs.isBackendAvailable();
    if (!ok) {
      if (mounted && _useBackendConflicts) {
        setState(() {
          _useBackendConflicts = false;
          _conflictMapFromBackend = null;
          _eventsByDayFromBackend = null;
          _conflictFilterTaskIds = null;
          _conflictFilterExecutorId = null;
        });
      }
      return;
    }
    final start = widget.startDate;
    final end = widget.endDate;
    final targetExecutorIds = relevantExecutorIds.toList();

    // Paralelizar consultas independentes de conflitos e eventos de execução
    final results = await Future.wait([
      cs.getConflictsForRange(start, end, executorIds: targetExecutorIds),
      cs.getExecutionEventsForRange(start, end, executorIds: targetExecutorIds),
    ]);
    final map = results[0] as Map<String, ConflictInfo>;
    final events = results[1] as Map<String, List<ExecutionEventFromBackend>>;

    if (!mounted) return;
    setState(() {
      _conflictMapFromBackend = map;
      _eventsByDayFromBackend = events;
      _conflictFilterTaskIds = null;
      _conflictFilterExecutorId = null;
      _useBackendConflicts = true;
    });
    if (rebuildRows) {
      await _buildExecutorRowsFromView();
    }
  }

  Future<void> _loadSAPCounts() async {
    if (_tasks.isEmpty) return;
    try {
      final taskIds = _tasks.map((t) => t.id).toList();
      final notaSAPService = NotaSAPService();
      final ordemService = OrdemService();
      final atService = ATService();
      final siService = SIService();

      final notasSAPFuture = notaSAPService.contarNotasPorTarefas(taskIds);
      final ordensFuture = ordemService.contarOrdensPorTarefas(taskIds);
      final atsFuture = atService.contarATsPorTarefas(taskIds);
      final sisFuture = siService.contarSIsPorTarefas(taskIds);
      
      final results = await Future.wait([
        notasSAPFuture,
        ordensFuture,
        atsFuture,
        sisFuture,
      ]);
      
      if (mounted) {
        setState(() {
          _notasSAPCount = results[0];
          _ordensCount = results[1];
          _atsCount = results[2];
          _sisCount = results[3];
        });
      }
    } catch (e) {
      print('Erro ao carregar contagens SAP: $e');
    }
  }

  @override
  void didUpdateWidget(TeamScheduleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reconstruir quando o período mudar
    if (oldWidget.startDate != widget.startDate || oldWidget.endDate != widget.endDate) {
      print('🔄 Período mudou, reconstruindo dados...');
      _loadFeriados(); // Recarregar feriados para o novo período
      if (widget.conflictService != null) _loadBackendConflicts();
      _buildExecutorRows();
    }
    if (oldWidget.tasksVersion != widget.tasksVersion) {
      print('🔄 Versão das tarefas mudou de ${oldWidget.tasksVersion} para ${widget.tasksVersion}, recarregando dados...');
      _loadData(showLoading: false);
    }
    if (oldWidget.teamFilters != widget.teamFilters) {
      setState(() {
        _conflictFilterTaskIds = null;
        _conflictFilterExecutorId = null;
      });
    }
  }

  /// Linhas de executores após aplicar filtros da barra e o filtro de conflito local
  List<ExecutorTaskRow> get _displayExecutorRows {
    var rows = _applyTeamFilters(_executorRows);
    if (_conflictFilterTaskIds != null && _conflictFilterExecutorId != null) {
      rows = rows.map((row) {
        if (row.executor.id != _conflictFilterExecutorId) return null;
        final filteredTasks = row.tasks.where((t) => _conflictFilterTaskIds!.contains(t.id)).toList();
        if (filteredTasks.isEmpty) return null;
        return ExecutorTaskRow(executor: row.executor, tasks: filteredTasks);
      }).whereType<ExecutorTaskRow>().toList();
    }
    return rows;
  }

  List<ExecutorTaskRow> _applyTeamFilters(List<ExecutorTaskRow> rows) {
    final filters = widget.teamFilters;
    if (filters == null || filters.isEmpty) return rows;
    Set<String>? divisaoSet;
    Set<String>? empresaSet;
    Set<String>? equipeSet;
    Set<String>? executorSet;
    Set<String>? funcaoSet;
    Set<String>? matriculaSet;
    Set<String>? nomeSet;
    Set<String>? coordenadorSet;

    if (filters['divisao'] != null && filters['divisao']!.trim().isNotEmpty) {
      divisaoSet = filters['divisao']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['empresa'] != null && filters['empresa']!.trim().isNotEmpty) {
      empresaSet = filters['empresa']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['equipe'] != null && filters['equipe']!.trim().isNotEmpty) {
      equipeSet = filters['equipe']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['executor'] != null && filters['executor']!.trim().isNotEmpty) {
      executorSet = filters['executor']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['funcao'] != null && filters['funcao']!.trim().isNotEmpty) {
      funcaoSet = filters['funcao']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['matricula'] != null && filters['matricula']!.trim().isNotEmpty) {
      matriculaSet = filters['matricula']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['nome'] != null && filters['nome']!.trim().isNotEmpty) {
      nomeSet = filters['nome']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['coordenador'] != null && filters['coordenador']!.trim().isNotEmpty) {
      coordenadorSet = filters['coordenador']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (divisaoSet == null &&
        empresaSet == null &&
        equipeSet == null &&
        executorSet == null &&
        funcaoSet == null &&
        matriculaSet == null &&
        nomeSet == null &&
        coordenadorSet == null) {
      return rows;
    }

    // Obter os IDs dos executores membros das equipes selecionadas
    Set<String>? selectedEquipeExecutorIds;
    if (equipeSet != null && !equipeSet.contains('todos')) {
      selectedEquipeExecutorIds = {};
      for (final eq in _todasEquipes) {
        final eqId = eq.id.trim().toLowerCase();
        final eqNome = eq.nome.trim().toLowerCase();
        if (equipeSet.contains(eqId) || equipeSet.contains(eqNome)) {
          for (final ee in eq.executores) {
            final execId = ee.executorId.trim().toLowerCase();
            if (execId.isNotEmpty) {
              selectedEquipeExecutorIds.add(execId);
            }
          }
        }
      }
    }

    // Expandir keywords dos coordenadores selecionados a partir de _coordenadoresPerfil
    Set<String>? targetCoordKeywords;
    if (coordenadorSet != null) {
      targetCoordKeywords = {};
      for (final sel in coordenadorSet) {
        targetCoordKeywords.add(sel);
        for (final cp in _coordenadoresPerfil) {
          final n = cp.nome.trim().toLowerCase();
          final nc = (cp.nomeCompleto ?? '').trim().toLowerCase();
          final l = (cp.login ?? '').trim().toLowerCase();
          if ((n.isNotEmpty && (n == sel || sel.contains(n) || n.contains(sel))) ||
              (nc.isNotEmpty && (nc == sel || sel.contains(nc) || nc.contains(sel))) ||
              (l.isNotEmpty && l == sel)) {
            if (n.isNotEmpty) targetCoordKeywords.add(n);
            if (nc.isNotEmpty) targetCoordKeywords.add(nc);
            if (l.isNotEmpty) targetCoordKeywords.add(l);
          }
        }
      }
    }

    return rows.map((row) {
      final e = row.executor;
      final execId = e.id.trim().toLowerCase();

      // 1. Filtro de Equipe: mostrar apenas executores membros da equipe selecionada
      if (selectedEquipeExecutorIds != null && !selectedEquipeExecutorIds.contains(execId)) {
        return null;
      }

      if (divisaoSet != null) {
        final d = (e.divisao ?? '').trim().toLowerCase();
        if (d.isEmpty || !divisaoSet.contains(d)) return null;
      }
      if (empresaSet != null) {
        final em = (e.empresa ?? '').trim().toLowerCase();
        if (em.isEmpty || !empresaSet.contains(em)) return null;
      }
      if (executorSet != null) {
        final n = (e.nomeCompleto ?? e.nome).trim().toLowerCase();
        final shortName = e.nome.trim().toLowerCase();
        final matchesExec = executorSet.any((sel) =>
            n == sel || shortName == sel || n.contains(sel) || sel.contains(n) || shortName.contains(sel) || sel.contains(shortName));
        if (!matchesExec) return null;
      }
      if (funcaoSet != null) {
        final f = (e.funcao ?? '').trim().toLowerCase();
        if (f.isEmpty || !funcaoSet.contains(f)) return null;
      }
      if (matriculaSet != null) {
        final m = (e.matricula ?? '').trim().toLowerCase();
        if (m.isEmpty || !matriculaSet.contains(m)) return null;
      }
      if (nomeSet != null) {
        final n = (e.nomeCompleto ?? e.nome).trim().toLowerCase();
        if (n.isEmpty || !nomeSet.contains(n)) return null;
      }

      // 2. Filtro de Coordenador nas tarefas da linha
      if (targetCoordKeywords != null) {
        final matchingTasks = row.tasks.where((t) {
          final coord = t.coordenador.trim().toLowerCase();
          if (coord.isEmpty) return false;
          return targetCoordKeywords!.any((keyword) =>
              coord == keyword || coord.contains(keyword) || keyword.contains(coord));
        }).toList();

        if (matchingTasks.isEmpty) return null;

        return ExecutorTaskRow(executor: row.executor, tasks: matchingTasks);
      }

      return row;
    }).whereType<ExecutorTaskRow>().toList();
  }

  void _notifyTeamFilterOptions(List<ExecutorTaskRow> rows) {
    widget.onTeamDataLoaded?.call(_buildTeamFilterOptions(rows));
  }

  Map<String, List<String>> _buildTeamFilterOptions(List<ExecutorTaskRow> rows) {
    final divisoes = <String>{};
    final empresas = <String>{};
    final equipes = <String>{};
    final executores = <String>{};
    final funcoes = <String>{};
    final matriculas = <String>{};
    final nomes = <String>{};
    final coordenadores = <String>{};
    for (final row in rows) {
      final e = row.executor;
      final d = (e.divisao ?? '').trim();
      if (d.isNotEmpty) divisoes.add(d);
      final em = (e.empresa ?? '').trim();
      if (em.isNotEmpty) empresas.add(em);
      final f = (e.funcao ?? '').trim();
      if (f.isNotEmpty) funcoes.add(f);
      final m = (e.matricula ?? '').trim();
      if (m.isNotEmpty) matriculas.add(m);
      final n = (e.nomeCompleto ?? e.nome).trim();
      if (n.isNotEmpty) {
        nomes.add(n);
        executores.add(n);
      }
    }
    // Equipes: estritamente as autorizadas para o perfil do usuário
    for (final eq in _todasEquipes) {
      final eqName = eq.nome.trim();
      if (eqName.isNotEmpty) equipes.add(eqName);
    }
    for (final e in _executores) {
      final n = (e.nomeCompleto ?? e.nome).trim();
      if (n.isNotEmpty) {
        nomes.add(n);
        executores.add(n);
      }
    }
    // Coordenadores: estritamente de acordo com o perfil do usuário (regional/divisão/segmento)
    for (final c in _coordenadoresPerfil) {
      final name = (c.nomeCompleto ?? c.nome).trim();
      if (name.isNotEmpty) coordenadores.add(name);
    }
    return {
      'divisoes': divisoes.toList(),
      'empresas': empresas.toList(),
      'equipes': equipes.toList(),
      'executores': executores.toList(),
      'funcoes': funcoes.toList(),
      'matriculas': matriculas.toList(),
      'nomes': nomes.toList(),
      'coordenadores': coordenadores.toList(),
    };
  }

  @override
  void dispose() {
    _tabSyncSubscription?.cancel();
    _realtimeChannel?.unsubscribe();
    _tableVerticalScrollController.dispose();
    _ganttVerticalScrollController.dispose();
    _ganttHorizontalScrollController.dispose();
    _ganttBottomHorizontalScrollController.dispose();
    _ganttMonthHorizontalScrollController.dispose();
    _mainHorizontalScrollController.dispose();
    _tableHorizontalScrollController.dispose();
    _hoveredRowIndex.dispose();
    for (var c in _rowScrollControllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// [showLoading] quando false (ex.: refresh em background por realtime/aba), não ativa o spinner
  /// para não esconder os dados já exibidos.
  Future<void> _loadData({bool showLoading = true}) async {
    print('📥 TeamScheduleView: Iniciando carregamento de dados... (showLoading=$showLoading)');
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final usuarioLogado = _resolveAuthService()?.currentUser;
      final isRestrictedUser = usuarioLogado != null && !usuarioLogado.isRoot && usuarioLogado.temPerfilConfigurado();

      // Tarefas: reutilizar widget.filteredTasks se disponível, evitando query redundante
      final Future<List<Task>> tasksFuture;
      if (widget.filteredTasks != null && widget.filteredTasks!.isNotEmpty) {
        print('📦 TeamScheduleView: Reutilizando ${widget.filteredTasks!.length} tarefas fornecidas pelo componente pai (sem re-query)');
        tasksFuture = Future.value(widget.filteredTasks!);
      } else {
        PerformanceMonitor.start('TeamScheduleView.getTasksForRange');
        tasksFuture = widget.taskService.getTasksForRange(
          startDate: widget.startDate,
          endDate: widget.endDate,
          aplicarPerfil: false,
        ).whenComplete(() => PerformanceMonitor.stop('TeamScheduleView.getTasksForRange'));
      }

      // Equipes
      final Future<List<Equipe>> equipesFuture = _loadEquipesSafe(
        isRestrictedUser: isRestrictedUser,
        regionalIds: usuarioLogado?.regionalIds ?? const [],
        divisaoIds: usuarioLogado?.divisaoIds ?? const [],
        segmentoIds: usuarioLogado?.segmentoIds ?? const [],
      );

      // Divisões (apenas se o perfil restrito tiver regionais para obter divisões dessas regionais)
      final Future<List<Divisao>> divisoesFuture = _loadDivisoesSafe(
        isRestrictedUser && usuarioLogado.regionalIds.isNotEmpty,
      );

      // Coordenadores
      final Future<List<Executor>> coordenadoresFuture = isRestrictedUser
          ? widget.executorService.getCoordenadoresPorPerfilUsuario(
              regionalIds: usuarioLogado.regionalIds,
              divisaoIds: usuarioLogado.divisaoIds,
              segmentoIds: usuarioLogado.segmentoIds,
            )
          : widget.executorService.getCoordenadores();

      // Executar todas as cargas independentes em paralelo
      final results = await Future.wait<dynamic>([
        _loadTiposAtividadeSafe(),
        _loadStatusesSafe(),
        equipesFuture,
        tasksFuture,
        widget.executorService.getAllExecutores(),
        divisoesFuture,
        coordenadoresFuture,
      ]);

      final tiposAtividade = (results[0] as List).cast<TipoAtividade>();
      final statuses = (results[1] as List).cast<Status>();
      _todasEquipes = (results[2] as List).cast<Equipe>();
      final tasks = (results[3] as List).cast<Task>();
      final executores = (results[4] as List).cast<Executor>();
      final todasDivisoes = (results[5] as List).cast<Divisao>();
      final coordenadoresPerfil = (results[6] as List).cast<Executor>();

      // Mapas de tipos de atividade e status
      _tipoAtividadeMap = {for (var tipo in tiposAtividade) tipo.codigo: tipo};
      _statusMap = {for (var status in statuses) status.codigo: status};

      // Mapear equipes por executor
      _equipesPorExecutorId = {};
      for (final eq in _todasEquipes) {
        final eqNome = eq.nome.trim();
        if (eqNome.isEmpty) continue;
        for (final ee in eq.executores) {
          if (ee.executorId.isNotEmpty) {
            _equipesPorExecutorId.putIfAbsent(ee.executorId, () => {}).add(eqNome);
          }
        }
      }

      // Definir tarefas na memória para feriados e filtragem
      _tasks = tasks;

      // Carregar feriados (depende de _tasks para allLocalIds)
      await _loadFeriados();

      final executoresAtivos = executores.where((e) => e.ativo).toList();

      // Filtrar executores pelo perfil do usuário
      List<Executor> executoresFiltrados = executoresAtivos;
      if (isRestrictedUser) {
        final Set<String> divisaoIdsPermitidas = Set.from(usuarioLogado.divisaoIds);
        if (usuarioLogado.regionalIds.isNotEmpty) {
          for (var regionalId in usuarioLogado.regionalIds) {
            final divisoesDaRegional = todasDivisoes.where((d) => d.atuaNaRegional(regionalId));
            divisaoIdsPermitidas.addAll(divisoesDaRegional.map((d) => d.id));
          }
        }

        executoresFiltrados = executoresAtivos.where((executor) {
          final temDivisaoPermitida = divisaoIdsPermitidas.isEmpty ||
              (executor.divisaoId != null && divisaoIdsPermitidas.contains(executor.divisaoId));

          final temSegmentoPermitido = usuarioLogado.segmentoIds.isEmpty ||
              executor.segmentoIds.any((segmentoId) => usuarioLogado.segmentoIds.contains(segmentoId));

          return temDivisaoPermitida && temSegmentoPermitido;
        }).toList();
      }

      _coordenadoresPerfil = coordenadoresPerfil;

      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _executores = executoresFiltrados;
      });

      // Conflitos do backend (rebuildRows: false evita montagem duplicada de linhas)
      if (widget.conflictService != null) {
        await _loadBackendConflicts(rebuildRows: false);
      }

      // Manter loading até as linhas (view) estarem prontas, montando uma única vez
      await _buildExecutorRowsFromView();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar dados: $e');
      print('📚 StackTrace: $stackTrace');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _buildExecutorRows() {
    _buildExecutorRowsFromView();
  }

  /// Recarrega tarefas do banco e reconstrói linhas/segmentos a partir da view,
  /// útil após exclusão/atualização para evitar conflitos stale.
  Future<void> _reloadTasksAndRows() async {
    try {
      PerformanceMonitor.start('TeamScheduleView.reloadTasks');
      final tasks = await widget.taskService.getTasksForRange(
        startDate: widget.startDate,
        endDate: widget.endDate,
        aplicarPerfil: false,
      );
      if (!mounted) {
        PerformanceMonitor.stop('TeamScheduleView.reloadTasks');
        return;
      }
      setState(() {
        _tasks = tasks;
      });
      await _buildExecutorRowsFromView();
      PerformanceMonitor.stop('TeamScheduleView.reloadTasks');
    } catch (e, st) {
      PerformanceMonitor.stop('TeamScheduleView.reloadTasks');
      print('⚠️ Erro ao recarregar tarefas/linhas: $e');
      print(st);
    }
  }

  /// Recarrega dados
  /// Se estiver usando view normal (v_execucoes_dia_completa), não precisa de refresh - atualiza automaticamente
  /// Se estiver usando view materializada, força o refresh primeiro
  Future<void> _reloadWithViewRefresh({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _isRefreshing = true;
      });
    }
    
    print('🔄 TeamScheduleView: Recarregando dados...');
    try {
      // Tentar atualizar view materializada (se existir)
      // Se estiver usando view normal, isso não faz nada e a view já está atualizada automaticamente
      try {
        await widget.taskService.refreshMvExecucoesDia();
        // Aguardar um pouco apenas se for view materializada (view normal não precisa)
        await Future.delayed(const Duration(milliseconds: 200));
      } catch (e) {
        // Se falhar, pode ser porque está usando view normal (que não precisa de refresh)
        print('ℹ️ View materializada não encontrada ou erro (pode ser normal se estiver usando view normal): $e');
      }
      
      // Recarregar todos os dados (view normal já está atualizada automaticamente).
      // showLoading: false para não exibir spinner e não esconder os dados já carregados.
      await _loadData(showLoading: showLoading);
      
      // Recarregar contagens SAP também
      await _loadSAPCounts();
      
      print('✅ TeamScheduleView: Dados recarregados com sucesso');
    } catch (e, stackTrace) {
      print('❌ TeamScheduleView: Erro ao recarregar dados: $e');
      print('   Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar dados: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (showLoading && mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  /// Atualização manual via botão
  Future<void> _manualRefresh() async {
    await _reloadWithViewRefresh(showLoading: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dados atualizados'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }



  Future<void> _buildExecutorRowsFromView() async {
    final totalSw = Stopwatch()..start();
    print('⏱ [TeamScheduleView] _buildExecutorRowsFromView iniciado');
    try {
      final executorIds = _executores.map((e) => e.id).toList();
      print('⏱ [TeamScheduleView] Buscando execuções | executores=${executorIds.length} | período=${widget.startDate.toString().substring(0, 10)} até ${widget.endDate.toString().substring(0, 10)}');

      final querySw = Stopwatch()..start();
      final rows = await widget.taskService.getExecucoesDia(
        executorIds: executorIds,
        startDate: widget.startDate,
        endDate: widget.endDate,
      );
      querySw.stop();
      print('⏱ [TeamScheduleView] Query getExecucoesDia concluída em ${querySw.elapsedMilliseconds}ms | registros=${rows.length}');

      // Índices pré-computados para acesso O(1):
      // 1. Lookup de tarefas por ID (elimina 1.000.000+ buscas lineares)
      final tasksByIdIndex = <String, Task>{
        for (final t in _tasks) t.id: t,
      };

      // 2. Lookup de tarefas por Executor UUID canônico (elimina varredura O(E x T) e 240.000+ scans)
      final tasksByExecutorId = <String, List<Task>>{};
      for (final task in _tasks) {
        final execIds = <String>{
          ...task.executorIds.map((id) => id.trim().toLowerCase()),
          ...task.executorPeriods.map((p) => p.executorId.trim().toLowerCase()),
        }..remove('');

        for (final execId in execIds) {
          tasksByExecutorId.putIfAbsent(execId, () => []).add(task);
        }
      }

      final byExecutor = <String, List<Map<String, dynamic>>>{};
      var conflictDaysByExecutor = <String, Set<DateTime>>{};

      // Helper canônico: associação estrita por ID canônico de executor (UUID)
      // ignore: unused_element
      bool isTaskAssignedToExecutor(Task task, Executor executor) {
        final execId = executor.id.trim().toLowerCase();
        if (execId.isEmpty) return false;

        // 1. Vínculo estruturado por executorIds (UUID)
        if (task.executorIds.any((id) => id.trim().toLowerCase() == execId)) {
          return true;
        }

        // 2. Vínculo estruturado por executorPeriods via executorId (UUID)
        if (task.executorPeriods.any((ep) => ep.executorId.trim().toLowerCase() == execId)) {
          return true;
        }

        return false;
      }

      List<GanttSegment> nonExecSegmentsForExecutor(Task task, Executor executor) {
        final List<GanttSegment> allNonExecSegments = [];
        final Set<String> segmentosJaIncluidos = {};
        final execId = executor.id.trim().toLowerCase();
        
        // 1. Buscar em executorPeriods (períodos específicos do executor por UUID)
        _v('   🔍 Buscando em executorPeriods (${task.executorPeriods.length} períodos por executor)...');
        for (final ep in task.executorPeriods) {
          if (ep.executorId.trim().toLowerCase() == execId) {
            _v('     ✅ Período encontrado para executor ${executor.nome}');
            for (final seg in ep.periods) {
              final tipo = (seg.tipoPeriodo ?? '').toUpperCase();
              if (tipo != 'EXECUCAO' && tipo.isNotEmpty) {
                final key = '${tipo}_${seg.dataInicio}_${seg.dataFim}';
                if (!segmentosJaIncluidos.contains(key)) {
                  allNonExecSegments.add(seg);
                  segmentosJaIncluidos.add(key);
                  _v('       ✅ Segmento $tipo: ${seg.dataInicio} até ${seg.dataFim}');
                }
              }
            }
          }
        }
        
        // 2. Buscar em ganttSegments (períodos gerais da tarefa)
        // SEMPRE incluir segmentos gerais, mesmo que já existam períodos específicos
        _v('   🔍 Buscando em ganttSegments (total: ${task.ganttSegments.length})...');
        for (final seg in task.ganttSegments) {
          final tipo = (seg.tipoPeriodo ?? '').toUpperCase();
          if (tipo != 'EXECUCAO' && tipo.isNotEmpty) {
            final key = '${tipo}_${seg.dataInicio}_${seg.dataFim}';
            if (!segmentosJaIncluidos.contains(key)) {
              allNonExecSegments.add(seg);
              segmentosJaIncluidos.add(key);
              _v('     ✅ Segmento $tipo: ${seg.dataInicio} até ${seg.dataFim}');
            }
          }
        }
        
        if (allNonExecSegments.isEmpty) {
          _v('   ⚠️ Nenhum segmento não-EXECUÇÃO encontrado');
          return [];
        } else {
          _v('   ✅ Total de ${allNonExecSegments.length} segmentos não-EXECUÇÃO encontrados');
        }
        
        // Normalizar deslocamento: apenas dia de ida (início) e dia de volta (fim)
        final List<GanttSegment> normalized = [];
        for (final s in allNonExecSegments) {
          final tipoPeriodo = (s.tipoPeriodo ?? '').toUpperCase();
          if (tipoPeriodo == 'DESLOCAMENTO') {
            final startDay = DateTime(s.dataInicio.year, s.dataInicio.month, s.dataInicio.day);
            final endDay = DateTime(s.dataFim.year, s.dataFim.month, s.dataFim.day);
            normalized.add(GanttSegment(
              dataInicio: startDay,
              dataFim: startDay,
              label: s.label,
              tipo: s.tipo,
              tipoPeriodo: s.tipoPeriodo,
            ));
            if (endDay.isAfter(startDay)) {
              normalized.add(GanttSegment(
                dataInicio: endDay,
                dataFim: endDay,
                label: s.label,
                tipo: s.tipo,
                tipoPeriodo: s.tipoPeriodo,
              ));
            }
          } else {
            normalized.add(s);
          }
        }
        
        return normalized;
      }

      final groupSw = Stopwatch()..start();
      for (final r in rows) {
        final execId = r['executor_id']?.toString() ?? '';
        if (execId.isEmpty) continue;
        byExecutor.putIfAbsent(execId, () => []).add(r);
        // Conflitos: preferir backend (v_conflict_por_dia_executor); senão usar has_conflict da view de execuções
        if (!_useBackendConflicts) {
          final dayStr = r['day']?.toString();
          if (dayStr != null && r['has_conflict'] == true) {
            final d = DateTime.parse(dayStr);
            final dayKey = DateTime(d.year, d.month, d.day);
            conflictDaysByExecutor.putIfAbsent(execId, () => <DateTime>{}).add(dayKey);
          }
        }
      }
      if (_useBackendConflicts && _conflictMapFromBackend != null) {
        final map = _conflictMapFromBackend!;
        conflictDaysByExecutor = {};
        final daysInPeriod = _getDaysInPeriod();
        final relevantExecIds = tasksByExecutorId.keys.toSet();
        for (final exec in _executores) {
          if (!relevantExecIds.contains(exec.id.trim().toLowerCase())) continue;
          for (final day in daysInPeriod) {
            final dayKey = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
            final k1 = '${exec.id.toLowerCase()}_$dayKey';
            final info = map[k1];
            if (info != null && info.hasConflict) {
              conflictDaysByExecutor.putIfAbsent(exec.id, () => <DateTime>{}).add(day);
            }
          }
        }
        print('⏱ [TeamScheduleView] Conflitos via backend: ${conflictDaysByExecutor.length} executores com dias em conflito');
      }
      groupSw.stop();
      print('⏱ [TeamScheduleView] Agrupamento por executor concluído em ${groupSw.elapsedMilliseconds}ms | registros=${rows.length} | executores=${byExecutor.length}');

      final executorRows = <ExecutorTaskRow>[];
      final sortedExecutores = _getSortedExecutores();
      print('⏱ [TeamScheduleView] Processando ${sortedExecutores.length} executores... | TOTAL _tasks: ${_tasks.length}');

      // Detectar uma única vez se a view retorna tipo_periodo (usando a lista global de rows)
      // Evita false-negative para executores com lista vazia (0 tarefas no período)
      final hasTipoPeriodoInView = rows.isNotEmpty && rows.first.containsKey('tipo_periodo');

      final processSw = Stopwatch()..start();
      int executorCount = 0;
      int totalTasksProcessed = 0;
      for (final executor in sortedExecutores) {
        executorCount++;
        final executorSw = Stopwatch()..start();
        final list = byExecutor[executor.id] ?? [];
        final tasksById = <String, Task>{};
        // Agrupar dias por task_id e tipo_periodo
        final taskDaysByTipo = <String, Map<String, List<DateTime>>>{};

        final parseSw = Stopwatch()..start();
        for (final r in list) {
          final taskId = r['task_id']?.toString() ?? '';
          if (taskId.isEmpty) continue;
          final dayStr = r['day']?.toString();
          if (dayStr == null) continue;
          final day = DateTime.parse(dayStr);
          // Obter tipo_periodo da view (se disponível)
          final tipoPeriodo = (r['tipo_periodo']?.toString() ?? 'EXECUCAO').toUpperCase();
          
          // Preferir nome do local (quando enviado pela view), caindo para local do próprio tasks/local_id
          final locName = (r['local_nome'] ?? r['local'] ?? r['loc'] ?? '').toString();
          final locKey = (r['loc_key'] ?? '').toString();
          final locs = locName.isNotEmpty ? locName.split(RegExp(r'\s*\|\s*')).where((e) => e.isNotEmpty).toList() : <String>[];
          final locIds = locKey.isNotEmpty ? locKey.split('|').where((e) => e.isNotEmpty).toList() : <String>[];
          // Status: view retorna task_status; API pode retornar taskStatus (camelCase). Normalizar para detecção de REPR/CANC.
          final taskStatus = ((r['task_status'] ?? r['taskStatus'] ?? '').toString()).trim();
          final taskTipo = r['task_tipo']?.toString() ?? '';
          final taskLabel = (r['task_tarefa'] ?? r['task_tipo'] ?? '').toString();
          final hasConflict = (r['has_conflict'] == true);

          // Agrupar por tipo_periodo
          taskDaysByTipo.putIfAbsent(taskId, () => {});
          taskDaysByTipo[taskId]!.putIfAbsent(tipoPeriodo, () => []).add(day);

          final existing = tasksById[taskId];
          if (existing != null) {
            final cod = taskStatus.toUpperCase();
            final isExcludedStatus = cod == 'RPGR' || cod == 'REPR' || cod == 'CANC' || cod == 'RPAR' ||
                cod == 'REPROGRAMADA' || cod == 'CANCELADA' || cod == 'CANCELADO' || cod.contains('RPGR') || cod.contains('REPR') || cod.contains('CANC');
            // Sempre preferir status de exclusão (RPGR, CANC, etc.) quando aparecer em qualquer linha, para refletir o estado real da tarefa
            if (taskStatus.isNotEmpty && (existing.status.trim().isEmpty || isExcludedStatus)) {
              tasksById[taskId] = existing.copyWith(status: taskStatus);
            }
          } else {
            final originalTask = tasksByIdIndex[taskId];
            final baseTask = originalTask ?? Task(
              id: taskId,
              status: taskStatus,
              statusNome: '',
              regional: '',
              divisao: '',
              locais: locs,
              segmento: '',
              equipes: const [],
              tipo: taskTipo,
              tarefa: taskLabel,
              executores: const [],
              executor: '',
              frota: '',
              coordenador: (r['task_coordenador'] ?? r['coordenador'] ?? '').toString(),
              si: '',
              dataInicio: day,
              dataFim: day,
              ganttSegments: const [],
              executorPeriods: const [],
              frotaPeriods: const [],
              precisaSi: false,
              executorIds: const [],
              equipeIds: const [],
              frotaIds: const [],
              localIds: locIds,
              hasConflict: hasConflict,
            );
            tasksById[taskId] = baseTask.copyWith(
              id: taskId,
              status: taskStatus.isNotEmpty ? taskStatus : baseTask.status,
              locais: locs.isNotEmpty ? locs : baseTask.locais,
              localIds: locIds.isNotEmpty ? locIds : baseTask.localIds,
              tipo: taskTipo.isNotEmpty ? taskTipo : baseTask.tipo,
              tarefa: taskLabel.isNotEmpty ? taskLabel : baseTask.tarefa,
              dataInicio: day,
              dataFim: day,
              hasConflict: hasConflict,
            );
          }
        }
        parseSw.stop();

        // --- ENRIQUECIMENTO: Complementar com tarefas estruturadas por ID canônico de executor (UUID) via índice O(1) ---
        // Isso resolve o problema de executores que aparecem na tela de atividades mas não no Gantt de equipes
        final assignedTasks = tasksByExecutorId[executor.id.trim().toLowerCase()] ?? const <Task>[];
        for (final task in assignedTasks) {
          final cod = task.status.toUpperCase().trim();
          final isStatusExcluded = cod == 'CANC' ||
              cod == 'REPR' ||
              cod == 'RPGR' ||
              cod == 'REPROGRAMADA' ||
              cod == 'CANCELADA' ||
              cod == 'CANCELADO' ||
              cod.contains('CANC') ||
              cod.contains('REPR') ||
              cod.contains('RPGR');
          if (isStatusExcluded) continue;

          // Verificar se a tarefa cruza o período visível
          final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
          final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
          
          bool inRange = false;
          if (task.ganttSegments.isNotEmpty) {
            for (final seg in task.ganttSegments) {
              if (!(seg.dataInicio.isAfter(periodEnd) || seg.dataFim.isBefore(periodStart))) {
                inRange = true;
                break;
              }
            }
          } else {
            inRange = !(task.dataInicio.isAfter(periodEnd) || task.dataFim.isBefore(periodStart));
          }

          if (inRange) {
            // Adicionar ao mapa de tarefas se não estiver lá
            tasksById.putIfAbsent(task.id, () => task);
            final daysByTipo = taskDaysByTipo.putIfAbsent(task.id, () => {});
            
            // "Explodir" a tarefa em dias e mesclar com o que já existe
            if (task.ganttSegments.isNotEmpty) {
              for (final seg in task.ganttSegments) {
                final tipo = (seg.tipoPeriodo ?? 'EXECUCAO').toUpperCase();
                final daysList = daysByTipo.putIfAbsent(tipo, () => []);
                
                DateTime d = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
                final end = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
                int loopGuard1 = 0;
                while (!d.isAfter(end)) {
                  loopGuard1++;
                  if (loopGuard1 > 1000) {
                    print('⚠️ [TeamScheduleView] loopGuard atingido em _buildExecutorRowsFromView (segmentos)');
                    break;
                  }
                  if (!(d.isAfter(periodEnd) || d.isBefore(periodStart))) {
                    // Mesclar apenas se o dia ainda não estiver na lista
                    if (!daysList.any((existingDay) => 
                        existingDay.year == d.year && 
                        existingDay.month == d.month && 
                        existingDay.day == d.day)) {
                      daysList.add(d);
                    }
                  }
                  d = DateTime(d.year, d.month, d.day + 1);
                }
              }
            } else {
              final daysList = daysByTipo.putIfAbsent('EXECUCAO', () => []);
              DateTime d = DateTime(task.dataInicio.year, task.dataInicio.month, task.dataInicio.day);
              final end = DateTime(task.dataFim.year, task.dataFim.month, task.dataFim.day);
              int loopGuard2 = 0;
              while (!d.isAfter(end)) {
                loopGuard2++;
                if (loopGuard2 > 1000) {
                  print('⚠️ [TeamScheduleView] loopGuard atingido em _buildExecutorRowsFromView (tarefa simples)');
                  break;
                }
                if (!(d.isAfter(periodEnd) || d.isBefore(periodStart))) {
                  if (!daysList.any((existingDay) => 
                      existingDay.year == d.year && 
                      existingDay.month == d.month && 
                      existingDay.day == d.day)) {
                    daysList.add(d);
                  }
                }
                d = DateTime(d.year, d.month, d.day + 1);
              }
            }
          }
        }

        // Enriquecer com _tasks: status (RPGR/CANC) e executorPeriods (período específico por executor)
        // Quando a tarefa tem executorPeriods, a detecção de conflito usa só esses dias — evita contar dias em que o executor não está programado (ex.: EDMUNDO na TSD só a partir da 2ª semana)
        for (final entry in tasksById.entries.toList()) {
          final taskId = entry.key;
          final fromView = entry.value;
          final fromList = tasksByIdIndex[taskId];
          if (fromList != null) {
            var updated = fromView;
            final cod = fromList.status.trim().toUpperCase();
            final isExcluded = cod == 'REPR' || cod == 'CANC' ||
                cod.contains('REPR') || cod.contains('CANC');
            if (isExcluded && (fromList.status != fromView.status || fromList.statusNome != fromView.statusNome)) {
              updated = updated.copyWith(status: fromList.status, statusNome: fromList.statusNome);
            }
            if (fromList.executorPeriods.isNotEmpty) {
              updated = updated.copyWith(executorPeriods: fromList.executorPeriods);
            }
            if (fromList.coordenador.isNotEmpty && (updated.coordenador.isEmpty || updated.coordenador != fromList.coordenador)) {
              updated = updated.copyWith(coordenador: fromList.coordenador);
            }
            if (updated != fromView) tasksById[taskId] = updated;
          }
        }
        totalTasksProcessed += tasksById.length;
        if (executorCount % 10 == 0 || executorCount == sortedExecutores.length) {
          print('⏱ [TeamScheduleView] Executor $executorCount/${sortedExecutores.length} (${executor.nome}): parse=${parseSw.elapsedMilliseconds}ms | tarefas=${tasksById.length}');
        }

        // Montar segmentos do Gantt a partir das datas, agrupados por tipo_periodo
        final segmentSw = Stopwatch()..start();
        for (final entry in tasksById.entries.toList()) {
          final taskId = entry.key;
          final task = entry.value;
          final daysByTipo = taskDaysByTipo[taskId] ?? {};
          
          if (daysByTipo.isEmpty) continue;
          
          final segments = <GanttSegment>[];
          DateTime? minStart;
          DateTime? maxEnd;
          
          // Processar cada tipo de período separadamente
          for (final tipoPeriodoEntry in daysByTipo.entries) {
            final tipoPeriodo = tipoPeriodoEntry.key;
            final days = tipoPeriodoEntry.value;
            if (days.isEmpty) continue;
            
            days.sort();
            DateTime? segStart;
            DateTime? segEnd;
            
            for (final d in days) {
              final dDate = DateTime(d.year, d.month, d.day);
              if (segStart == null) {
                segStart = dDate;
                segEnd = dDate;
                continue;
              }
              if (dDate.difference(segEnd!).inDays <= 1) {
                segEnd = dDate;
              } else {
                segments.add(GanttSegment(
                  dataInicio: segStart,
                  dataFim: segEnd,
                  label: '',
                  tipo: 'ADM',
                  tipoPeriodo: tipoPeriodo,
                ));
                if (minStart == null || segStart.isBefore(minStart)) minStart = segStart;
                if (maxEnd == null || segEnd.isAfter(maxEnd)) maxEnd = segEnd;
                segStart = dDate;
                segEnd = dDate;
              }
            }
            
            if (segStart != null) {
              segments.add(GanttSegment(
                dataInicio: segStart,
                dataFim: segEnd!,
                label: '',
                tipo: 'ADM',
                tipoPeriodo: tipoPeriodo,
              ));
              if (minStart == null || segStart.isBefore(minStart)) minStart = segStart;
              if (maxEnd == null || segEnd.isAfter(maxEnd)) maxEnd = segEnd;
            }
          }

          if (segments.isNotEmpty && minStart != null && maxEnd != null) {
            tasksById[taskId] = task.copyWith(
              ganttSegments: segments,
              dataInicio: minStart,
              dataFim: maxEnd,
            );
          }
        }
        segmentSw.stop();

        // hasTipoPeriodoInView já computado fora do loop com a lista global de rows
        
        final complementSw = Stopwatch()..start();
        if (!hasTipoPeriodoInView) {
          // Fallback: buscar segmentos de planejamento/deslocamento das tarefas originais
          // (caso esteja usando a view antiga que não tem tipo_periodo)
          print('⚠️ View antiga detectada, complementando com dados das tarefas originais...');
          for (final task in assignedTasks) {
            if (ConflictDetection.isTaskExcludedFromConflict(task)) continue;

            final nonExecSegments = nonExecSegmentsForExecutor(task, executor);
            if (nonExecSegments.isEmpty) continue;

            final existing = tasksById[task.id];
            if (existing == null) continue;
            
            // Adicionar segmentos não-EXECUÇÃO às tarefas existentes
            final mergedSegments = <GanttSegment>[];
            final Set<String> segmentosJaIncluidos = {};
            
            // Adicionar segmentos existentes
            for (final seg in existing.ganttSegments) {
              mergedSegments.add(seg);
              final key = '${seg.tipoPeriodo}_${seg.dataInicio}_${seg.dataFim}';
              segmentosJaIncluidos.add(key);
            }
            
            // Adicionar segmentos não-EXECUÇÃO
            for (final seg in nonExecSegments) {
              final key = '${seg.tipoPeriodo}_${seg.dataInicio}_${seg.dataFim}';
              if (!segmentosJaIncluidos.contains(key)) {
                mergedSegments.add(seg);
                segmentosJaIncluidos.add(key);
              }
            }
            
            if (mergedSegments.isEmpty) continue;

            DateTime minStart = mergedSegments.first.dataInicio;
            DateTime maxEnd = mergedSegments.first.dataFim;
            for (final seg in mergedSegments.skip(1)) {
              if (seg.dataInicio.isBefore(minStart)) minStart = seg.dataInicio;
              if (seg.dataFim.isAfter(maxEnd)) maxEnd = seg.dataFim;
            }

            tasksById[task.id] = existing.copyWith(
              ganttSegments: mergedSegments,
              dataInicio: minStart,
              dataFim: maxEnd,
            );
          }
        } else {
          // print('✅ Usando view completa com tipo_periodo - todos os períodos já incluídos');
        }
        complementSw.stop();
        
        executorSw.stop();
        if (executorCount % 10 == 0 || executorCount == sortedExecutores.length) {
          print('⏱ [TeamScheduleView] Executor $executorCount/${sortedExecutores.length} (${executor.nome}): total=${executorSw.elapsedMilliseconds}ms | segmentos=${segmentSw.elapsedMilliseconds}ms | complemento=${complementSw.elapsedMilliseconds}ms');
        }

        executorRows.add(ExecutorTaskRow(
          executor: executor,
          tasks: tasksById.values.toList(),
        ));
      }

      // Pré-computar as tarefas usadas para detecção de conflitos
      final cachedTasks = <String, Task>{};
      for (final row in executorRows) {
        for (final task in row.tasks) {
          cachedTasks[task.id] = task;
        }
      }
      for (final t in _tasks) {
        cachedTasks.putIfAbsent(t.id, () => t);
      }
      final cachedTasksList = cachedTasks.values.toList();


      processSw.stop();
      print('⏱ [TeamScheduleView] Processamento de executores concluído em ${processSw.elapsedMilliseconds}ms | executores=$executorCount | tarefas=$totalTasksProcessed');

      final setStateSw = Stopwatch()..start();
      if (!mounted) return;
      setState(() {
        _executorRows = executorRows;
        _cachedTasksForConflict = cachedTasksList;
        _conflictDaysByExecutor = conflictDaysByExecutor;
      });
      _notifyTeamFilterOptions(executorRows);
      setStateSw.stop();
      totalSw.stop();
      print('⏱ [TeamScheduleView] setState concluído em ${setStateSw.elapsedMilliseconds}ms');
      print('⏱ [TeamScheduleView] _buildExecutorRowsFromView TOTAL: ${totalSw.elapsedMilliseconds}ms | linhas=${executorRows.length}');
      print('✅ Dados via view: ${executorRows.length} executores');
    } catch (e, st) {
      print('❌ Erro ao construir executor rows via view: $e');
      print(st);
      if (mounted) {
        setState(() {
          _executorRows = [];
          _cachedTasksForConflict = [];
          _conflictDaysByExecutor = {};
        });
      }
    }
  }


  List<Executor> _getSortedExecutores() {
    final sorted = List<Executor>.from(_executores);
    sorted.sort((a, b) {
      // Primeiro: ordenar por função (Executor < Coordenador < Gerente)
      final funcaoA = (a.funcao ?? '').toUpperCase();
      final funcaoB = (b.funcao ?? '').toUpperCase();
      
      int funcaoOrderA = _getFuncaoOrder(funcaoA);
      int funcaoOrderB = _getFuncaoOrder(funcaoB);
      
      if (funcaoOrderA != funcaoOrderB) {
        return funcaoOrderA.compareTo(funcaoOrderB);
      }
      
      // Se a função for a mesma, ordenar alfabeticamente pelo nome
      final nomeA = (a.nomeCompleto ?? a.nome).toUpperCase();
      final nomeB = (b.nomeCompleto ?? b.nome).toUpperCase();
      return nomeA.compareTo(nomeB);
    });
    return sorted;
  }
  
  int _getFuncaoOrder(String funcao) {
    // Ordem: Executor (1) < Coordenador (2) < Gerente (3)
    // Outras funções ficam no final (4)
    if (funcao.contains('EXECUTOR')) {
      return 1;
    } else if (funcao.contains('COORDENADOR')) {
      return 2;
    } else if (funcao.contains('GERENTE')) {
      return 3;
    } else {
      return 4;
    }
  }

  List<DateTime> _getDaysInPeriod() {
    final days = <DateTime>[];
    var currentDate = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final endDate = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
    
    int loopGuard = 0;
    while (!currentDate.isAfter(endDate)) {
      loopGuard++;
      if (loopGuard > 1000) {
        print('⚠️ [TeamScheduleView] loopGuard atingido em _getDaysInPeriod');
        break;
      }
      days.add(currentDate);
      currentDate = DateTime(currentDate.year, currentDate.month, currentDate.day + 1);
    }
    return days;
  }

  double _getDayOffset(DateTime date, List<DateTime> days, double dayWidth) {
    final index = days.indexWhere((d) => 
      d.year == date.year && d.month == date.month && d.day == date.day
    );
    return index >= 0 ? index * dayWidth : 0;
  }

  double _getTodayOffset(List<DateTime> days, double dayWidth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final index = days.indexWhere((d) => 
      d.year == today.year && d.month == today.month && d.day == today.day
    );
    return index >= 0 ? index * dayWidth : -1.0;
  }

  // Método para construir o conteúdo do segmento (texto ou ícone)
  Widget _buildSegmentContent(GanttSegment segment, Task task, double barWidth) {
    // Se os textos estão desabilitados, retornar widget vazio
    if (!_showSegmentTexts) {
      return const SizedBox.shrink();
    }
    
    final tipoPeriodo = segment.tipoPeriodo.toUpperCase();
    
    // Segmentos de planejamento e deslocamento não exibem ícone nem texto —
    // apenas a cor da barra é suficiente para identificá-los visualmente.
    if (tipoPeriodo == 'PLANEJAMENTO' || tipoPeriodo == 'DESLOCAMENTO') {
      return const SizedBox.shrink();
    }
    
    // Para EXECUCAO: texto padrão = LOCAL. Botão pin alterna só local vs local+tarefa; Tt alterna visibilidade.
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final fontSize = _getOptimalFontSize(barWidth);
    final effectiveRowHeight = _effectiveRowHeight(context, isClaro);
    final rawTextScale = MediaQuery.textScalerOf(context).scale(1.0);
    final availableHeight = isClaro
        ? effectiveRowHeight - 5.2 // Desconta divisória de grupo, borda horizontal e margem da barra
        : effectiveRowHeight - 4; // Descontar padding
    final textColor = _getSegmentTextColor(task);
    final rawLocalText = task.locais.isNotEmpty ? task.locais.join(', ') : '-';
    final rawTaskText = task.tarefa;

    final double claroFontSize = rawTextScale >= 1.8
        ? 9.0
        : (rawTextScale >= 1.4 ? 9.5 : fontSize.clamp(9.0, 10.5));
    final double claroLineHeight = rawTextScale > 1.2 ? 1.10 : 1.12;

    TextStyle segmentTextStyle({required FontWeight weight}) => TextStyle(
          color: textColor,
          fontSize: isClaro ? claroFontSize : fontSize.clamp(9.0, 10.0),
          fontWeight: weight,
          height: isClaro ? claroLineHeight : null,
          shadows: [
            Shadow(
              offset: const Offset(0.5, 0.5),
              blurRadius: 1.0,
              color: Colors.black.withValues(alpha: isClaro ? 0.45 : 0.5),
            ),
          ],
        );

    final localText = isClaro ? rawLocalText : _getTruncatedText(rawLocalText, barWidth);
    final taskText = isClaro ? rawTaskText : _getTruncatedText(rawTaskText, barWidth);
    final twoLineRequiredHeight = claroFontSize * rawTextScale * claroLineHeight * 2.0;
    final singleLine = isClaro
        ? (_showOnlyLocalText || availableHeight < twoLineRequiredHeight)
        : (availableHeight < 20 || _showOnlyLocalText);

    // Linha única se altura pequena ou modo "só local"
    if (singleLine) {
      final singleLineText = isClaro && !_showOnlyLocalText
          ? (localText.isNotEmpty && taskText.isNotEmpty
              ? '$localText · $taskText'
              : (taskText.isNotEmpty ? taskText : localText))
          : (localText.isNotEmpty ? localText : taskText);
      final textWidget = Text(
        singleLineText,
        style: segmentTextStyle(weight: FontWeight.w600),
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        maxLines: 1,
        textAlign: TextAlign.center,
      );
      if (!isClaro) return textWidget;
      return Center(child: textWidget);
    }

    // Duas linhas: local e tarefa
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (localText.isNotEmpty)
          Flexible(
            child: Text(
              localText,
              style: segmentTextStyle(weight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
        if (taskText.isNotEmpty)
          Flexible(
            child: Text(
              taskText,
              style: segmentTextStyle(weight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
  
  String _getTruncatedText(String text, double barWidth) {
    // Calcular tamanho aproximado do texto
    final fontSize = _getOptimalFontSize(barWidth);
    final charWidth = fontSize * 0.6; // Aproximação: cada caractere ocupa ~60% do tamanho da fonte
    final maxChars = (barWidth / charWidth).floor();
    
    if (text.length <= maxChars) {
      return text;
    }

    if (maxChars <= 3) {
      return maxChars > 0 ? text.substring(0, maxChars) : '';
    }

    // Truncar e adicionar "..."
    return '${text.substring(0, maxChars - 3)}...';
  }
  
  double _getOptimalFontSize(double barWidth) {
    // Tamanho mínimo elevado para melhor legibilidade; máximo mantém 10px (clamp aplicado no uso)
    if (barWidth < 30) {
      return 9.0;
    } else if (barWidth < 60) {
      return 9.5;
    } else if (barWidth < 100) {
      return 10.0;
    } else {
      return 10.0;
    }
  }

  Future<void> _loadFeriados() async {
    try {
      final allLocalIds = _tasks.expand((t) => t.localIds).toSet().toList();
      final feriadoService = _feriadoService ??= FeriadoService();
      final feriadosMap = await feriadoService.getFeriadosMapByDateRangeAndLocais(
        widget.startDate,
        widget.endDate,
        allLocalIds,
      );
      if (mounted) {
        setState(() {
          _feriadosMap = feriadosMap;
        });
      }
    } catch (e) {
      print('Erro ao carregar feriados no Gantt de equipes: $e');
    }
  }

  // Verificar se uma data é feriado (usado globalmente no cabeçalho)
  bool _isFeriado(DateTime date) {
    return _getHolidayColor(date) != null;
  }

  Color? _getHolidayColor(DateTime date) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(normalizedDate)) return null;
    final feriados = _feriadosMap[normalizedDate]!;
    if (feriados.isEmpty) return null;
    
    // Priorizar EVENTO (laranja)
    if (feriados.any((f) => f.tipo == 'EVENTO')) {
      return Colors.orange[100];
    }
    return Colors.purple[100];
  }

  String? _getGlobalHolidayTooltip(DateTime date) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriados = _feriadosMap[n]!;
    if (feriados.isEmpty) return null;
    return feriados.map((f) => '${f.tipo}: ${f.descricao}').join('\n');
  }
  
  // Verificar se é feriado para a linha (executor) baseando-se nas tarefas dele
  bool _isFeriadoForTaskRow(DateTime date, ExecutorTaskRow row) {
    return _getHolidayColorForTaskRow(date, row) != null;
  }

  Color? _getHolidayColorForTaskRow(DateTime date, ExecutorTaskRow row) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriadosNoDia = _feriadosMap[n]!;
    if (feriadosNoDia.isEmpty) return null;
    
    final rowLocalIds = row.tasks.expand((t) => t.localIds).toSet();
    if (rowLocalIds.isEmpty) return null; // Sem local definido na linha, sem feriado local
    
    final applicableFeriados = feriadosNoDia.where((feriado) => 
       feriado.localIds.any((lId) => rowLocalIds.contains(lId))
    ).toList();

    if (applicableFeriados.isEmpty) return null;

    // Priorizar EVENTO (laranja)
    if (applicableFeriados.any((f) => f.tipo == 'EVENTO')) {
      return Colors.orange[100];
    }
    
    return Colors.purple[100];
  }

  Color _getSegmentColor(GanttSegment segment, Task task) {
    // PRIORIDADE 1: Verificar o tipo de período
    // DESLOCAMENTO e PLANEJAMENTO sempre usam suas cores específicas, independente do tipo de atividade
    switch (segment.tipoPeriodo.toUpperCase()) {
      case 'PLANEJAMENTO':
        return Colors.orange[600]!; // Laranja para planejamento (sempre)
      case 'DESLOCAMENTO':
        return Colors.blue[900]!; // Azul escuro para deslocamento (sempre)
      case 'EXECUCAO':
      default:
        // PRIORIDADE 2: Verificar se o tipo de atividade tem cor de segmento definida
        if (task.tipo.isNotEmpty) {
          final tipoAtividade = _tipoAtividadeMap[task.tipo];
          if (tipoAtividade != null && tipoAtividade.corSegmento != null && tipoAtividade.corSegmento!.isNotEmpty) {
            try {
              final color = tipoAtividade.segmentBackgroundColor;
              return color;
            } catch (e) {
              print('⚠️ Erro ao converter cor de segmento do tipo de atividade "${tipoAtividade.corSegmento}": $e');
            }
          }
          // PRIORIDADE 3: Se não houver cor de segmento, usar cor principal do tipo de atividade
          if (tipoAtividade != null && tipoAtividade.cor != null && tipoAtividade.cor!.isNotEmpty) {
            try {
              // Converter hexadecimal para Color
              final hexColor = tipoAtividade.cor!.replaceFirst('#', '');
              final color = Color(int.parse('FF$hexColor', radix: 16));
              return color;
            } catch (e) {
              print('⚠️ Erro ao converter cor do tipo de atividade "${tipoAtividade.cor}": $e');
            }
          }
        }
        // Se não houver cor definida, usar cinza padrão
        return Colors.grey[400]!;
    }
  }

  Color _getSegmentTextColor(Task task) {
    // Verificar se o tipo de atividade tem cor de texto do segmento definida
    if (task.tipo.isNotEmpty) {
      final tipoAtividade = _tipoAtividadeMap[task.tipo];
      if (tipoAtividade != null && tipoAtividade.corTextoSegmento != null && tipoAtividade.corTextoSegmento!.isNotEmpty) {
        try {
          return tipoAtividade.segmentTextColor;
        } catch (e) {
          print('⚠️ Erro ao converter cor do texto do segmento: $e');
        }
      }
    }
    // Cor padrão branca
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: TFLoading(message: 'Carregando equipe...'));
    }

    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final days = _getDaysInPeriod();

    // Para mobile e tablet, usar layout com scroll horizontal e vertical
    if (isMobile || isTablet) {
      return _buildMobileTabletView(days);
    } else {
      return _buildCombinedView(days);
    }
  }

  Widget _buildMobileTabletView(List<DateTime> days) {
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final colWidths = _tableColumnWidths(
      context,
      isClaro: isClaro,
      isCompact: true,
    );
    final tableWidth = isClaro ? colWidths.total : 650.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Usar a altura disponível das constraints, garantindo que seja válida
        final availableHeight = constraints.maxHeight;
        final screenSize = MediaQuery.of(context).size;
        final orientation = MediaQuery.of(context).orientation;
        final viewportWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : screenSize.width;
        final dayWidth = isClaro
            ? _compactClaroDayWidth(days.length, viewportWidth)
            : 32.0;
        final totalGanttWidth = (days.isEmpty ? 1 : days.length) * dayWidth;

        // Em portrait, usar altura mais conservadora
        final calculatedHeight = availableHeight.isFinite && availableHeight > 0
            ? availableHeight
            : (orientation == Orientation.portrait
                    ? screenSize.height * 0.6
                    : screenSize.height * 0.7)
                .clamp(200.0, screenSize.height * 0.9);

        return SizedBox(
          height: calculatedHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Slot fixo 0: barra compacta apenas no tema Claro (estabiliza árvore na troca de tema)
              isClaro ? _buildClaroCompactToolbar() : const SizedBox.shrink(),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bodyConstraints) {
                    final bodyHeight = bodyConstraints.maxHeight.isFinite &&
                            bodyConstraints.maxHeight > 0
                        ? bodyConstraints.maxHeight
                        : calculatedHeight;
                    return Scrollbar(
                      controller: _mainHorizontalScrollController,
                      thumbVisibility: isClaro,
                      thickness: isClaro ? 8 : null,
                      radius: isClaro ? const Radius.circular(4) : null,
                      child: SingleChildScrollView(
                        key: TeamScheduleView.claroMainHorizontalScrollKey,
                        controller: _mainHorizontalScrollController,
                        scrollDirection: Axis.horizontal,
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          width: tableWidth + totalGanttWidth,
                          height: bodyHeight,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Tabela de executores (largura fixa com scroll vertical)
                              SizedBox(
                                width: tableWidth,
                                height: bodyHeight,
                                child: _buildExecutorTable(),
                              ),
                              // Gantt (largura dinâmica baseada nos dias com scroll vertical)
                              SizedBox(
                                width: totalGanttWidth,
                                height: bodyHeight,
                                child: _buildGanttView(
                                  days,
                                  dayWidth,
                                  showCommandsInMonthBar: !isClaro,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCombinedView(List<DateTime> days) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final safeDayCount = days.isEmpty ? 1 : days.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        const dividerW = 6.0;
        final available = (constraints.maxWidth - dividerW).clamp(400.0, 10000.0);
        final tableWidth = ActivitySplitLayout.resolve(
          available: available,
          fullTable: _kTeamFullTableWidth,
          preferred: _preferredTableWidth,
        );
        final ganttWidth = (available - tableWidth).clamp(ActivitySplitLayout.minGantt, available);
        final fitDayWidth = ((ganttWidth - 8) / safeDayCount).clamp(16.0, 100.0);
        final double calculatedDayWidth;
        switch (_ganttFitMode) {
          case 'fit':
            calculatedDayWidth = fitDayWidth;
            break;
          case 'compact':
            calculatedDayWidth = 28.0;
            break;
          case 'expanded':
            calculatedDayWidth = 52.0;
            break;
          default:
            calculatedDayWidth = ((ganttWidth - 16) / safeDayCount).clamp(22.0, 100.0);
        }

        return Row(
          children: [
            SizedBox(
              width: tableWidth,
              child: _buildExecutorTable(
                availableWidth: available,
                currentTableWidth: tableWidth,
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => setState(() => _isDraggingSplit = true),
                onHorizontalDragUpdate: (details) {
                  final next = ActivitySplitLayout.resolve(
                    available: available,
                    fullTable: _kTeamFullTableWidth,
                    preferred: tableWidth + details.delta.dx,
                  );
                  if (next != _preferredTableWidth) {
                    setState(() => _preferredTableWidth = next);
                  }
                },
                onHorizontalDragEnd: (_) {
                  setState(() => _isDraggingSplit = false);
                  _saveSplitWidth(_preferredTableWidth);
                },
                onDoubleTap: () {
                  setState(() => _preferredTableWidth = null);
                  _saveSplitWidth(null);
                },
                child: Tooltip(
                  message: 'Arraste para ajustar Tabela | Gantt · duplo clique restaura o padrão',
                  child: Container(
                    width: dividerW,
                    color: _isDraggingSplit
                        ? colors.primary
                        : (isClaro
                            ? colors.borderDefault
                            : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1))),
                    child: Center(
                      child: Container(
                        width: 2,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _isDraggingSplit
                              ? Colors.white
                              : colors.textSecondary.withValues(alpha: isClaro ? 0.72 : 0.6),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _buildGanttView(days, calculatedDayWidth),
            ),
          ],
        );
      },
    );
  }


  Widget _buildExecutorTable({
    double? availableWidth,
    double? currentTableWidth,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final isCompact = Responsive.isMobile(context) || Responsive.isTablet(context);
    final colWidths = _tableColumnWidths(
      context,
      isClaro: isClaro,
      isCompact: isCompact,
    );
    final monthHeaderHeight =
        _effectiveMonthHeaderHeight(context, isClaro, isCompact);
    final dayHeaderHeight = _effectiveDayHeaderHeight(context, isClaro);
    final rowHeight = _effectiveRowHeight(context, isClaro);
    final rows = _displayExecutorRows;

    if (rows.isEmpty && !isClaro) {
      return Center(
        child: Text(
          'Nenhum executor encontrado',
          style: context.tfTypography.bodyMedium.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final showRightBorder = !isClaro || isCompact;
        final requiredContentWidth = colWidths.total;
        final needsHorizontalScroll = constraints.maxWidth.isFinite &&
            constraints.maxWidth + 0.5 < requiredContentWidth;
        final tableGrid = Column(
          children: [
            // Slot fixo 1: Cabeçalho fixo - padrão navy corporativo consolidado (ActivityTableStyle)
            ActivityTableStyle.columnHeaderContainer(
              height: dayHeaderHeight,
              child: Row(
                crossAxisAlignment: isClaro
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.center,
                children: [
                  _buildHeaderCell(
                    'DIVISÃO',
                    colWidths.divisao,
                    isClaro: isClaro,
                    showRightDivider: isClaro,
                  ),
                  _buildHeaderCell(
                    'EMPRESA',
                    colWidths.empresa,
                    isClaro: isClaro,
                    showRightDivider: isClaro,
                  ),
                  _buildHeaderCell(
                    'FUNÇÃO',
                    colWidths.funcao,
                    isClaro: isClaro,
                    showRightDivider: isClaro,
                  ),
                  _buildHeaderCell(
                    'MATRÍCULA',
                    colWidths.matricula,
                    isClaro: isClaro,
                    showRightDivider: isClaro,
                  ),
                  _buildHeaderCell(
                    'TAREFAS',
                    colWidths.tarefas,
                    textAlign: isClaro ? TextAlign.center : null,
                    isClaro: isClaro,
                    showRightDivider: isClaro,
                  ),
                  _buildHeaderCell(
                    'NOME',
                    colWidths.nome,
                    textAlign: TextAlign.right,
                    isClaro: isClaro,
                    showRightDivider: false,
                  ),
                ],
              ),
            ),
            // Slot fixo 2: Corpo com scroll sincronizado (ou estado vazio alinhado no tema Claro)
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      key: TeamScheduleView.claroEmptyStateKey,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.group_off_outlined,
                              size: 28,
                              color: colors.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Nenhum executor encontrado',
                              style: context.tfTypography.bodyMedium
                                  .copyWith(color: colors.textSecondary),
                              textAlign: TextAlign.center,
                              softWrap: true,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _tableVerticalScrollController,
                      itemCount: rows.length,
                      itemExtent: rowHeight,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        final previousRow = index > 0 ? rows[index - 1] : null;

                        // Verificar se mudou a função para adicionar separador
                        final mudouFuncao = previousRow != null &&
                            (previousRow.executor.funcao ?? 'EXECUTOR') !=
                                (row.executor.funcao ?? 'EXECUTOR');

                        return MouseRegion(
                          onEnter: (_) => _hoveredRowIndex.value = index,
                          onExit: (_) {
                            if (_hoveredRowIndex.value == index) {
                              _hoveredRowIndex.value = null;
                            }
                          },
                          child: Stack(
                            children: [
                              // Linha separadora se mudou a função (padrão ADD-09)
                              if (mudouFuncao)
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  child: ActivityTableStyle.groupDivider(context),
                                ),
                              // Linha da tabela com hover sincronizado
                              Positioned(
                                top: mudouFuncao ? 2 : 0,
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: ValueListenableBuilder<int?>(
                                  valueListenable: _hoveredRowIndex,
                                  builder: (context, hoveredIdx, _) =>
                                      _ExecutorTableRow(
                                    row: row,
                                    hasConflict:
                                        _hasConflictForExecutor(row.executor.id),
                                    isHovered: hoveredIdx == index,
                                    isClaro: isClaro,
                                    divisaoWidth: colWidths.divisao,
                                    empresaWidth: colWidths.empresa,
                                    funcaoWidth: colWidths.funcao,
                                    matriculaWidth: colWidths.matricula,
                                    tarefasWidth: colWidths.tarefas,
                                    nomeWidth: colWidths.nome,
                                    buildCell: (text, width,
                                            {textAlign, hasConflict = false}) =>
                                        _buildCell(
                                      text,
                                      width,
                                      textAlign: textAlign,
                                      hasConflict: hasConflict,
                                      isClaro: isClaro,
                                    ),
                                    buildTasksCell: (taskCount, r, width,
                                            {hasConflict = false}) =>
                                        _buildTasksCell(
                                      taskCount,
                                      r,
                                      width,
                                      hasConflict: hasConflict,
                                      isClaro: isClaro,
                                    ),
                                    buildExecutorNameCell: (executor, width,
                                            {hasConflict = false}) =>
                                        _buildExecutorNameCell(
                                      executor,
                                      width,
                                      hasConflict: hasConflict,
                                      isClaro: isClaro,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
          ),
          foregroundDecoration: showRightBorder
              ? BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: isClaro
                          ? colors.borderDefault
                          : (isDark ? colors.borderDefault : const Color(0xFFCBD5E1)),
                    ),
                  ),
                )
              : null,
          child: Column(
            children: [
              // Slot fixo 0: Barra de contexto fixa na largura visível da tabela
              // (mantém atalhos de split alcançáveis mesmo quando a tabela é estreitada)
              monthHeaderHeight > 0
                  ? _buildTableContextBar(
                      height: monthHeaderHeight,
                      isClaro: isClaro,
                      isDark: isDark,
                      isCompact: isCompact,
                      rowCount: rows.length,
                      availableWidth: availableWidth,
                    )
                  : const SizedBox.shrink(),
              Expanded(
                child: needsHorizontalScroll
                    ? Scrollbar(
                        controller: _tableHorizontalScrollController,
                        thumbVisibility: isClaro,
                        thickness: isClaro ? 8 : null,
                        radius: isClaro ? const Radius.circular(4) : null,
                        child: SingleChildScrollView(
                          key: TeamScheduleView.claroTableHorizontalScrollKey,
                          controller: _tableHorizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const ClampingScrollPhysics(),
                          child: SizedBox(
                            width: requiredContentWidth,
                            child: tableGrid,
                          ),
                        ),
                      )
                    : tableGrid,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEquipeTitleBadge({
    required bool isClaro,
    required bool isDark,
    required int rowCount,
  }) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            'EQUIPE',
            style: TextStyle(
              fontSize: isClaro ? 11 : 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: colors.textSecondary,
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: EdgeInsets.symmetric(horizontal: isClaro ? 7 : 6, vertical: 1),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.10)
                : TFPrimitiveColors.navy800.withValues(alpha: 0.10),
            borderRadius: isClaro ? radius.borderFull : BorderRadius.circular(10),
            border: isClaro
                ? Border.all(
                    color: TFPrimitiveColors.navy800.withValues(alpha: 0.18),
                    width: 0.8,
                  )
                : null,
          ),
          child: Text(
            '$rowCount',
            style: TextStyle(
              fontSize: isClaro ? 10.5 : 10,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : TFPrimitiveColors.navy800,
              fontFeatures: isClaro ? const [FontFeature.tabularFigures()] : null,
            ),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ],
    );
  }

  Widget _buildTableContextBar({
    required double height,
    required bool isClaro,
    required bool isDark,
    required bool isCompact,
    required int rowCount,
    double? availableWidth,
  }) {
    final colors = context.tfColors;

    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: isClaro ? 10 : 8),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(
            color: isClaro ? colors.borderDefault : colors.borderSubtle,
            width: 1,
          ),
        ),
      ),
      child: isClaro && isCompact
          ? Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'EXECUTORES',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: colors.textSecondary,
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildEquipeTitleBadge(
                      isClaro: isClaro,
                      isDark: isDark,
                      rowCount: rowCount,
                    ),
                  ),
                ),
                if (availableWidth != null) ...[
                  _buildSplitControlButton(
                    tooltip: 'Maximizar Gantt',
                    icon: Icons.keyboard_double_arrow_left,
                    iconSize: isClaro ? 16 : 15,
                    isClaro: isClaro,
                    onTap: () {
                      final next = ActivitySplitLayout.minTable;
                      setState(() => _preferredTableWidth = next);
                      _saveSplitWidth(next);
                    },
                  ),
                  _buildSplitControlButton(
                    tooltip: 'Restaurar divisão padrão',
                    icon: Icons.vertical_split_outlined,
                    iconSize: isClaro ? 15 : 14,
                    isClaro: isClaro,
                    onTap: () {
                      setState(() => _preferredTableWidth = null);
                      _saveSplitWidth(null);
                    },
                  ),
                  _buildSplitControlButton(
                    tooltip: 'Maximizar tabela',
                    icon: Icons.keyboard_double_arrow_right,
                    iconSize: isClaro ? 16 : 15,
                    isClaro: isClaro,
                    onTap: () {
                      final next = ActivitySplitLayout.resolve(
                        available: availableWidth,
                        fullTable: _kTeamFullTableWidth,
                        preferred: _kTeamFullTableWidth,
                      );
                      setState(() => _preferredTableWidth = next);
                      _saveSplitWidth(next);
                    },
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildSplitControlButton({
    required String tooltip,
    required IconData icon,
    required double iconSize,
    required bool isClaro,
    required VoidCallback onTap,
  }) {
    final colors = context.tfColors;
    final button = Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: isClaro ? context.tfRadius.borderXs : null,
          hoverColor: isClaro ? colors.hover : null,
          focusColor: isClaro ? colors.focus : null,
          onTap: onTap,
          child: Padding(
            padding: isClaro
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 3)
                : const EdgeInsets.symmetric(horizontal: 3),
            child: Icon(icon, size: iconSize, color: colors.textSecondary),
          ),
        ),
      ),
    );
    return isClaro ? Semantics(button: true, label: tooltip, child: button) : button;
  }

  Widget _buildClaroCompactToolbar() {
    final colors = context.tfColors;

    return Container(
      key: TeamScheduleView.claroCompactToolbarKey,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          _buildEquipeTitleBadge(
            isClaro: true,
            isDark: false,
            rowCount: _displayExecutorRows.length,
          ),
          _buildGanttCommandCluster(isClaro: true, compact: true),
        ],
      ),
    );
  }

  Widget _buildGanttCommandCluster({
    required bool isClaro,
    required bool compact,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = context.tfRadius;
    final double iconSize = isClaro ? (compact ? 18.0 : 16.5) : 17.0;
    final BoxConstraints buttonConstraints = isClaro
        ? (compact
            ? const BoxConstraints.tightFor(width: 32, height: 32)
            : const BoxConstraints.tightFor(width: 28, height: 24))
        : const BoxConstraints(minWidth: 28, minHeight: 24);
    final ButtonStyle? iconButtonStyle = isClaro
        ? IconButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: compact ? const Size(32, 32) : const Size(28, 24),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          )
        : null;
    final double gap = isClaro ? 2.0 : 4.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          tooltip: 'Ajuste temporal do Gantt',
          padding: EdgeInsets.zero,
          initialValue: _ganttFitMode,
          onSelected: _setGanttFitMode,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'standard', child: Text('Escala padrão')),
            PopupMenuItem(value: 'fit', child: Text('Ajustar período à tela')),
            PopupMenuItem(value: 'compact', child: Text('Visualização compacta')),
            PopupMenuItem(value: 'expanded', child: Text('Visualização ampliada')),
          ],
          child: isClaro
              ? Container(
                  width: compact ? 32 : 28,
                  height: compact ? 32 : 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _ganttFitMode != 'standard'
                        ? colors.infoBackground
                        : Colors.transparent,
                    borderRadius: radius.borderXs,
                  ),
                  child: Icon(
                    Icons.fit_screen_outlined,
                    size: iconSize,
                    color: _ganttFitMode == 'standard'
                        ? colors.textSecondary
                        : TFPrimitiveColors.navy800,
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.fit_screen_outlined,
                    size: 16,
                    color: _ganttFitMode == 'standard'
                        ? colors.textSecondary
                        : (isDark
                            ? const Color(0xFF60A5FA)
                            : TFPrimitiveColors.navy800),
                  ),
                ),
        ),
        SizedBox(width: gap),
        Tooltip(
          message: 'Atualizar dados',
          child: _isRefreshing
              ? SizedBox(
                  width: isClaro ? (compact ? 32 : 28) : 18,
                  height: isClaro ? (compact ? 32 : 24) : 18,
                  child: Center(
                    child: SizedBox(
                      width: isClaro ? 16 : 18,
                      height: isClaro ? 16 : 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isClaro ? colors.primary : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(Icons.refresh, size: iconSize),
                  color: colors.textSecondary,
                  padding: EdgeInsets.zero,
                  style: iconButtonStyle,
                  constraints: buttonConstraints,
                  onPressed: _isRefreshing ? null : _manualRefresh,
                ),
        ),
        SizedBox(width: gap),
        Tooltip(
          message: _showOnlyLocalText ? 'Mostrar local e tarefa' : 'Mostrar só local',
          child: IconButton(
            icon: Icon(
              _showOnlyLocalText ? Icons.location_on : Icons.location_on_outlined,
              size: iconSize,
              color: isClaro && _showOnlyLocalText
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
            padding: EdgeInsets.zero,
            style: iconButtonStyle,
            constraints: buttonConstraints,
            onPressed: () {
              setState(() {
                _showOnlyLocalText = !_showOnlyLocalText;
              });
            },
          ),
        ),
        SizedBox(width: gap),
        Tooltip(
          message: _showSegmentTexts ? 'Ocultar textos' : 'Mostrar textos',
          child: IconButton(
            icon: Icon(
              _showSegmentTexts ? Icons.text_fields : Icons.text_fields_outlined,
              size: iconSize,
              color: isClaro && _showSegmentTexts
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
            padding: EdgeInsets.zero,
            style: iconButtonStyle,
            constraints: buttonConstraints,
            onPressed: () {
              setState(() {
                _showSegmentTexts = !_showSegmentTexts;
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExecutorTableRow(ExecutorTaskRow row, int index) {
    final executor = row.executor;
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Verificar se este executor tem conflito em qualquer dia do período
    final hasConflict = _hasConflictForExecutor(executor.id);

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
        color: hasConflict
            ? (isDark ? colors.danger.withValues(alpha: 0.22) : Colors.red[100])
            : (row.tasks.isNotEmpty ? colors.surface : colors.surfaceSecondary),
      ),
      child: Row(
        children: [
          _buildCell(executor.divisao ?? '-', 100, hasConflict: hasConflict),
          _buildCell(executor.empresa ?? '-', 100, hasConflict: hasConflict),
          _buildCell(executor.funcao ?? 'EXECUTOR', 100, hasConflict: hasConflict),
          _buildCell(executor.matricula ?? '-', 100, hasConflict: hasConflict),
          _buildTasksCell(row.tasks.length, row, 80, hasConflict: hasConflict),
          _buildExecutorNameCell(executor, 150, hasConflict: hasConflict),
        ],
      ),
    );
  }

// (movido para final do arquivo)

  CalendarMarkerData? _buildHolidayMarkerData(DateTime day) {
    final normalized = DateTime(day.year, day.month, day.day);
    final feriados = _feriadosMap[normalized];
    if (feriados == null || feriados.isEmpty) return null;
    final first = feriados.first;
    final MarkerType type;
    if (first.tipo == 'ESTADUAL') {
      type = MarkerType.stateHoliday;
    } else if (first.tipo == 'MUNICIPAL') {
      type = MarkerType.cityHoliday;
    } else if (first.tipo == 'EVENTO') {
      type = MarkerType.specialEvent;
    } else {
      type = MarkerType.nationalHoliday;
    }
    return CalendarMarkerData(
      title: feriados.map((e) => e.descricao).join(' + '),
      type: type,
      date: day,
      observation: first.tipo == 'EVENTO' ? 'Evento Setor Elétrico' : 'Dia não útil',
    );
  }

  Widget _buildGanttView(
    List<DateTime> days,
    double dayWidth, {
    bool showCommandsInMonthBar = true,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final isCompact = Responsive.isMobile(context) || Responsive.isTablet(context);
    final monthHeaderHeight =
        _effectiveMonthHeaderHeight(context, isClaro, isCompact);
    final dayHeaderHeight = _effectiveDayHeaderHeight(context, isClaro);
    final rowHeight = _effectiveRowHeight(context, isClaro);
    final rows = _displayExecutorRows;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = days.length * dayWidth;
        final ganttAvailableWidth = constraints.maxWidth;
        final needsScroll = totalWidth > ganttAvailableWidth + 0.5;
        final todayOffset = _getTodayOffset(days, dayWidth);
        final dayBottomBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
        final dayInnerHeight = isClaro
            ? (dayHeaderHeight - dayBottomBorder.width).clamp(1.0, double.infinity)
            : dayHeaderHeight;

        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
          ),
          child: Column(
            children: [
              // Cabeçalho do Gantt (meses mesclados + dias) - padrão consolidado de Atividades
              Column(
                children: [
                  // Slot fixo 0: Linha de meses mesclados
                  monthHeaderHeight > 0
                      ? Container(
                          width: isClaro && !showCommandsInMonthBar
                              ? double.infinity
                              : null,
                          height: monthHeaderHeight,
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            border: Border(
                              bottom: BorderSide(
                                color: isClaro
                                    ? colors.borderDefault
                                    : colors.borderSubtle,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                left: 0,
                                top: 0,
                                bottom: 0,
                                right: (isClaro && showCommandsInMonthBar)
                                    ? _kClaroDesktopCommandsWidth
                                    : 0,
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: SingleChildScrollView(
                                    controller: _ganttMonthHorizontalScrollController,
                                    scrollDirection: Axis.horizontal,
                                    physics: needsScroll
                                        ? const AlwaysScrollableScrollPhysics()
                                        : const NeverScrollableScrollPhysics(),
                                    padding: EdgeInsets.zero,
                                    child: SizedBox(
                                      width: totalWidth,
                                      height: isClaro
                                          ? (monthHeaderHeight - 1.0)
                                              .clamp(1.0, double.infinity)
                                          : monthHeaderHeight,
                                      child: Stack(
                                        alignment: Alignment.topLeft,
                                        fit: StackFit.loose,
                                        children: [
                                          // Meses mesclados
                                          ..._buildMergedMonthHeaders(
                                            days,
                                            dayWidth,
                                            isClaro: isClaro,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Botões de escala temporal, atualizar, pin e Tt
                              showCommandsInMonthBar
                                  ? Positioned(
                                      right: isClaro ? 0 : 8,
                                      top: 0,
                                      bottom: 0,
                                      width: isClaro
                                          ? _kClaroDesktopCommandsWidth
                                          : null,
                                      child: isClaro
                                          ? Container(
                                              key: TeamScheduleView
                                                  .claroDesktopCommandsKey,
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.surfaceSecondary,
                                                border: Border(
                                                  left: BorderSide(
                                                    color: colors.borderDefault,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: _buildGanttCommandCluster(
                                                isClaro: true,
                                                compact: false,
                                              ),
                                            )
                                          : _buildGanttCommandCluster(
                                              isClaro: false,
                                              compact: false,
                                            ),
                                    )
                                  : const SizedBox.shrink(),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                  // Slot fixo 1: Linha de dias
                  Container(
                    height: dayHeaderHeight,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border(
                        bottom: dayBottomBorder,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Builder(
                        builder: (context) {
                          final dayHeaderContent = SizedBox(
                            width: totalWidth,
                            height: dayInnerHeight,
                            child: Stack(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  textDirection: TextDirection.ltr,
                                  mainAxisSize: MainAxisSize.min,
                                  children: days.map((day) {
                                    final isWeekend = day.weekday == 6 || day.weekday == 7;
                                    final isWeekEndBorder = day.weekday == 7;
                                    final holidayColor = _getHolidayColor(day);
                                    final isFeriado = holidayColor != null;
                                    final markerData = _buildHolidayMarkerData(day);
                                    final weekendBg = isDark
                                        ? const Color(0xFF162032)
                                        : TFPrimitiveColors.slate100;
                                    final vBorderColor = isClaro
                                        ? (isWeekEndBorder
                                            ? colors.borderDefault
                                            : colors.borderSubtle)
                                        : (isWeekEndBorder
                                            ? (isDark
                                                ? const Color(0xFF475569)
                                                : const Color(0xFFCBD5E1))
                                            : (isDark
                                                ? const Color(0xFF263244)
                                                : const Color(0xFFE2E8F0)));

                                    final dayText = Text(
                                      day.day.toString().padLeft(2, '0'),
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: isClaro ? 11.5 : 11,
                                        fontWeight: isFeriado
                                            ? FontWeight.bold
                                            : (isWeekend
                                                ? FontWeight.w500
                                                : FontWeight.w600),
                                        color: isFeriado
                                            ? (holidayColor == Colors.orange[100]
                                                ? Colors.orange[900]
                                                : Colors.purple[900])
                                            : (isWeekend
                                                ? colors.textSecondary
                                                : colors.textPrimary),
                                        fontFeatures: isClaro
                                            ? const [FontFeature.tabularFigures()]
                                            : null,
                                      ),
                                    );
                                    final dayLabel = isClaro
                                        ? Padding(
                                            padding: EdgeInsets.only(
                                              top: todayOffset >= 0 ? 9 : 2,
                                              bottom: 2,
                                              left: 1,
                                              right: 1,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: dayText,
                                            ),
                                          )
                                        : dayText;

                                    return Container(
                                      width: dayWidth,
                                      height: dayInnerHeight,
                                      decoration: BoxDecoration(
                                        color: holidayColor ??
                                            (isWeekend ? weekendBg : colors.surface),
                                        border: Border(
                                          right: BorderSide(
                                            color: vBorderColor,
                                            width: isWeekEndBorder ? 1.0 : 0.5,
                                          ),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: markerData != null
                                          ? TaskFlowCalendarMarkerTooltip(
                                              data: markerData,
                                              child: dayLabel,
                                            )
                                          : dayLabel,
                                    );
                                  }).toList(),
                                ),
                                if (todayOffset >= 0)
                                  Positioned(
                                    left: todayOffset + (dayWidth / 2) - 4,
                                    top: 3,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: TFPrimitiveColors.red500,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );

                          return Scrollbar(
                            controller: _ganttHorizontalScrollController,
                            thumbVisibility: false,
                            thickness: 10,
                            radius: const Radius.circular(5),
                            child: SingleChildScrollView(
                              controller: _ganttHorizontalScrollController,
                              scrollDirection: Axis.horizontal,
                              physics: needsScroll
                                  ? const AlwaysScrollableScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              child: dayHeaderContent,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              // Corpo do Gantt com scroll sincronizado
              Expanded(
                child: ListView.builder(
                  controller: _ganttVerticalScrollController,
                  itemCount: rows.length,
                  itemExtent: rowHeight,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final previousRow = index > 0 ? rows[index - 1] : null;

                    // Verificar se mudou a função para adicionar separador
                    final mudouFuncao = previousRow != null &&
                        (previousRow.executor.funcao ?? 'EXECUTOR') !=
                            (row.executor.funcao ?? 'EXECUTOR');

                    return MouseRegion(
                      onEnter: (_) => _hoveredRowIndex.value = index,
                      onExit: (_) {
                        if (_hoveredRowIndex.value == index) {
                          _hoveredRowIndex.value = null;
                        }
                      },
                      child: Stack(
                        children: [
                          // Linha separadora se mudou a função (padrão ADD-09)
                          if (mudouFuncao)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: ActivityTableStyle.groupDivider(context),
                            ),
                          // Linha do Gantt
                          Positioned(
                            top: mudouFuncao ? 2 : 0,
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _buildGanttRow(
                              row,
                              days,
                              dayWidth,
                              index,
                              needsScroll,
                              todayOffset,
                              rowHeight,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              // ── Barra de Rolagem Horizontal Inferior (Sincronizada) ──────────────
              needsScroll
                  ? Container(
                      height: 18,
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        border: Border(
                          top: BorderSide(
                            color: isClaro
                                ? colors.borderDefault
                                : colors.borderSubtle,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Scrollbar(
                        controller: _ganttBottomHorizontalScrollController,
                        thumbVisibility: isClaro,
                        thickness: 10,
                        radius: const Radius.circular(5),
                        child: SingleChildScrollView(
                          controller: _ganttBottomHorizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: SizedBox(width: totalWidth, height: 18),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGanttRow(
    ExecutorTaskRow row,
    List<DateTime> days,
    double dayWidth,
    int index,
    bool needsScroll, [
    double todayOffset = -1.0,
    double? effectiveRowHeight,
  ]) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = TeamScheduleView.isClaroTheme(context);
    final rowHeight = effectiveRowHeight ?? _rowHeight;
    final totalWidth = days.length * dayWidth;
    final hasConflict = _hasConflictForExecutor(row.executor.id);
    final rowHBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
    final weekendBg = isDark ? const Color(0xFF162032) : const Color(0xFFF1F5F9);
    final baseRowBg = isClaro
        ? (hasConflict
            ? TeamScheduleView.claroConflictRowBackground
            : (row.tasks.isEmpty ? colors.background : colors.surface))
        : (hasConflict
            ? colors.danger.withValues(alpha: isDark ? 0.18 : 0.10)
            : (row.tasks.isEmpty
                ? colors.surfaceSecondary.withValues(alpha: isDark ? 0.45 : 0.35)
                : colors.surface));

    return SizedBox(
      height: rowHeight,
      child: ValueListenableBuilder<int?>(
        valueListenable: _hoveredRowIndex,
        builder: (context, hoveredIdx, child) {
          final isHovered = hoveredIdx == index;
          return Container(
            decoration: BoxDecoration(
              border: Border(bottom: rowHBorder),
              color: isHovered
                  ? (isClaro
                      ? Color.alphaBlend(
                          TFPrimitiveColors.navy800.withValues(alpha: 0.06),
                          baseRowBg,
                        )
                      : (isDark
                          ? const Color(0xFF1E3A5F).withValues(alpha: 0.35)
                          : const Color(0xFF1E3A5F).withValues(alpha: 0.06)))
                  : baseRowBg,
            ),
            child: child,
          );
        },
        child: SingleChildScrollView(
            controller: _getRowController(index),
            scrollDirection: Axis.horizontal,
            physics: needsScroll 
              ? const AlwaysScrollableScrollPhysics() 
              : const NeverScrollableScrollPhysics(),
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollUpdateNotification && notification.depth == 0) {
                  _syncTeamHorizScroll(_getRowController(index));
                }
                return false;
              },
              child: SizedBox(
              width: totalWidth,
              child: Stack(
                children: [
                  // Grid de dias (divisórias verticais suaves, semanais diferenciadas, horizontal GANTT-H06 no container pai)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    textDirection: TextDirection.ltr,
                    mainAxisSize: MainAxisSize.min,
                    children: days.map((day) {
                      final isWeekend = day.weekday == 6 || day.weekday == 7;
                      final isWeekEndBorder = day.weekday == 7;
                      final ferColor = _getHolidayColorForTaskRow(day, row);
                      final vBorderColor = isWeekEndBorder
                          ? (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1))
                          : (isDark ? const Color(0xFF263244) : const Color(0xFFE2E8F0));
                      return Container(
                        width: dayWidth,
                        height: rowHeight,
                        decoration: BoxDecoration(
                          color: ferColor ?? (isWeekend ? weekendBg : Colors.transparent),
                          border: Border(
                            right: BorderSide(
                              color: vBorderColor,
                              width: isWeekEndBorder ? 1.0 : 0.5,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  // Segmentos das tarefas (usar períodos por executor se disponível)
                  ...row.tasks.expand((task) {
                    // Verificar se há períodos específicos para este executor exclusivamente por UUID
                    ExecutorPeriod? executorPeriod;
                    final rowExecutorId = row.executor.id.trim().toLowerCase();
                    for (final ep in task.executorPeriods) {
                      final periodExecutorId = ep.executorId.trim().toLowerCase();
                      if (periodExecutorId.isNotEmpty && periodExecutorId == rowExecutorId) {
                        executorPeriod = ep;
                        break;
                      }
                    }
                    
                    // Usar períodos do executor se disponível, senão usar segmentos gerais
                    // SEMPRE garantir inclusão de PLANEJAMENTO/DESLOCAMENTO dos ganttSegments
                    final List<GanttSegment> segmentsToUse = [];
                    final Set<String> segmentosJaIncluidos = {};
                    
                    // Primeiro, adicionar períodos específicos do executor (se houver)
                    if (executorPeriod != null && executorPeriod.periods.isNotEmpty) {
                      for (final period in executorPeriod.periods) {
                        segmentsToUse.add(period);
                        final key = '${period.tipoPeriodo.toUpperCase()}_${period.dataInicio}_${period.dataFim}';
                        segmentosJaIncluidos.add(key);
                      }
                    }
                    
                    // SEMPRE adicionar segmentos de PLANEJAMENTO e DESLOCAMENTO dos ganttSegments
                    // (mesmo que já existam no executorPeriod, para garantir que apareçam)
                    for (final seg in task.ganttSegments) {
                      final tipoPeriodo = (seg.tipoPeriodo ?? '').toUpperCase();
                      if (tipoPeriodo == 'PLANEJAMENTO' || tipoPeriodo == 'DESLOCAMENTO') {
                        final key = '${tipoPeriodo}_${seg.dataInicio}_${seg.dataFim}';
                        // Adicionar apenas se não estiver duplicado
                        if (!segmentosJaIncluidos.contains(key)) {
                          segmentsToUse.add(seg);
                          segmentosJaIncluidos.add(key);
                        }
                      }
                    }
                    
                    // Se não há períodos específicos do executor, adicionar todos os segmentos gerais
                    if (executorPeriod == null || executorPeriod.periods.isEmpty) {
                      // Adicionar segmentos de EXECUÇÃO que não foram incluídos
                      for (final seg in task.ganttSegments) {
                        final tipoPeriodo = (seg.tipoPeriodo ?? '').toUpperCase();
                        if (tipoPeriodo == 'EXECUCAO' || tipoPeriodo.isEmpty) {
                          final key = '${tipoPeriodo}_${seg.dataInicio}_${seg.dataFim}';
                          if (!segmentosJaIncluidos.contains(key)) {
                            segmentsToUse.add(seg);
                            segmentosJaIncluidos.add(key);
                          }
                        }
                      }
                    }
                    
                    return segmentsToUse.map((segment) {
                      // Normalizar datas do segmento
                      final rawStart = DateTime(
                        segment.dataInicio.year,
                        segment.dataInicio.month,
                        segment.dataInicio.day,
                      );
                      final rawEnd = DateTime(
                        segment.dataFim.year,
                        segment.dataFim.month,
                        segment.dataFim.day,
                      );
                      
                      // Período visível da tela
                      final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
                      final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
                      
                      // Se está totalmente fora do range, descartar
                      if (rawStart.isAfter(periodEnd) || rawEnd.isBefore(periodStart)) {
                        return null;
                      }
                      
                      // Clampar para o range visível (garante inclusive no último dia)
                      final visibleStart = rawStart.isBefore(periodStart) ? periodStart : rawStart;
                      final visibleEnd = rawEnd.isAfter(periodEnd) ? periodEnd : rawEnd;
                      
                      // Se por algum motivo ficou inválido, descartar
                      if (visibleEnd.isBefore(visibleStart)) return null;
                      
                      final startOffset = _getDayOffset(visibleStart, days, dayWidth);
                      final duration = visibleEnd.difference(visibleStart).inDays + 1; // inclusive
                      final barWidth = duration * dayWidth;
                      
                      // Avaliar conflito por dia: se a view sinalizou conflito para o executor no dia,
                      // e o segmento cobre o dia, marcamos como conflito (independente de outras checagens locais).
                      List<DateTime> conflictDays = [];
                      var currentDay = visibleStart;
                      int loopGuard = 0;
                      while (!currentDay.isAfter(visibleEnd)) {
                        loopGuard++;
                        if (loopGuard > 1000) {
                          print('⚠️ [TeamScheduleView] loopGuard atingido em _buildGanttRow');
                          break;
                        }
                        final hasConflictThisExecutor = _hasConflictOnDayForExecutor(currentDay, row.executor.id);
                        if (hasConflictThisExecutor) {
                          conflictDays.add(currentDay);
                        }
                        currentDay = DateTime(currentDay.year, currentDay.month, currentDay.day + 1);
                      }
                      final conflictTooltipMessage = conflictDays.isNotEmpty
                          ? _getConflictDetailsMessageForSegment(task, row.executor.id, conflictDays)
                          : null;

                      // Cor base do segmento
                      final segmentColor = _getSegmentColor(segment, task);
                      
                      // Encontrar o índice do segmento
                      final segmentIndex = segmentsToUse.indexOf(segment);
                      
                      return Positioned(
                        left: startOffset,
                        top: 1,
                        bottom: 1,
                        child: _DraggableExecutorSegment(
                          task: task,
                          executorId: row.executor.id,
                          executorPeriod: executorPeriod,
                          segmentIndex: segmentIndex,
                          segment: segment,
                          barWidth: barWidth,
                          dayWidth: dayWidth,
                          days: days,
                          color: segmentColor,
                          conflictDays: conflictDays,
                          conflictTooltipMessage: conflictTooltipMessage,
                          taskService: widget.taskService,
                          onTasksUpdated: () async {
                            // Recarregar tarefas do banco para garantir que as alterações sejam refletidas
                            print('🔄 _DraggableExecutorSegment onTasksUpdated: Recarregando tarefas do banco...');
                            try {
                              // Sempre recarregar do banco para garantir que as alterações sejam refletidas
                              PerformanceMonitor.start('TeamScheduleView.dragUpdate');
                              final tasks = await widget.taskService.getTasksForRange(
                                startDate: widget.startDate,
                                endDate: widget.endDate,
                                aplicarPerfil: false,
                              );
                              
                              if (mounted) {
                                setState(() {
                                  _tasks = tasks;
                                });
                                _buildExecutorRows();
                                print('✅ Tarefas recarregadas no TeamScheduleView: ${tasks.length} tarefas');
                                PerformanceMonitor.stop('TeamScheduleView.dragUpdate');
                                
                                // Notificar callback global (main.dart) para atualizar todas as views
                                if (widget.onTasksUpdated != null) {
                                  print('🔄 Notificando callback global do TeamScheduleView...');
                                  widget.onTasksUpdated!();
                                  print('✅ Callback global do TeamScheduleView chamado');
                                }
                              }
                            } catch (e) {
                              print('⚠️ Erro ao atualizar tarefas após arrasto no TeamScheduleView: $e');
                            }
                          },
                          onDragStart: () {
                            // Callback quando o arrasto começa
                          },
                          onDragEnd: () {
                            // Callback quando o arrasto termina
                          },
                          buildSegmentContent: (segment, task, barWidth) => _buildSegmentContent(segment, task, barWidth),
                        ),
                      );
                    }).whereType<Widget>();
                  }),
                  // OVERLAY de conflito desenhado NA FRENTE de todas as tarefas
                  if (hasConflict)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      textDirection: TextDirection.ltr,
                      mainAxisSize: MainAxisSize.min,
                      children: days.map((day) {
                        final hasConflictOnDay = _hasConflictOnDayForExecutor(day, row.executor.id);
                        
                        Widget dayCell = Container(
                          width: dayWidth,
                          height: rowHeight,
                          decoration: BoxDecoration(
                            color: hasConflictOnDay ? Colors.red[500]!.withOpacity(0.4) : Colors.transparent,
                            border: hasConflictOnDay ? Border(
                              right: BorderSide(
                                color: Colors.red[700]!,
                                width: 2,
                              ),
                            ) : null,
                          ),
                        );
                        
                        if (hasConflictOnDay) {
                          final tasksInConflict = _getConflictTaskDescriptionsForDay(day, row.executor.id);
                          final taskIdsInConflict = _getConflictTaskIdsForDay(day, row.executor.id);
                          return TaskFlowTooltip(
                            adaptiveClaroLayout: isClaro,
                            content: TooltipContent(
                              title: 'Conflito de agenda',
                              severity: TooltipSeverity.danger,
                              executor: row.executor.nome,
                              reason: 'Mesmo executor alocado em mais de um local/tarefa neste dia.',
                              tasks: tasksInConflict.toList()..sort(),
                              actionLabel: _conflictFilterTaskIds != null ? 'Remover Filtro' : 'Filtrar Conflitos',
                              onAction: () {
                                setState(() {
                                  if (_conflictFilterTaskIds != null) {
                                    _conflictFilterTaskIds = null;
                                    _conflictFilterExecutorId = null;
                                  } else {
                                    _conflictFilterExecutorId = row.executor.id;
                                    _conflictFilterTaskIds = taskIdsInConflict.toSet();
                                  }
                                });
                              },
                            ),
                            child: dayCell,
                          );
                        }
                        
                        return IgnorePointer(child: dayCell); // Empty cells should not intercept clicks
                      }).toList(),
                    ),
                  // Linha do dia atual (idêntica à de atividades)
                  if (todayOffset >= 0)
                    Positioned(
                      left: todayOffset + (dayWidth / 2),
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        ignoring: true,
                        child: Container(
                          width: 3,
                          decoration: BoxDecoration(
                            color: Colors.red[600],
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.withValues(alpha: 0.7),
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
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

  Widget _buildHeaderCell(
    String text,
    double width, {
    TextAlign? textAlign,
    bool isClaro = false,
    bool showRightDivider = false,
  }) {
    if (!isClaro) {
      return SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            text,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 11,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign ?? TextAlign.left,
          ),
        ),
      );
    }

    final Alignment alignment = switch (textAlign) {
      TextAlign.right => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => Alignment.centerLeft,
    };

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: showRightDivider
          ? BoxDecoration(
              border: Border(
                right: BorderSide(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 1,
                ),
              ),
            )
          : null,
      child: Align(
        alignment: alignment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11,
              color: Colors.white,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCell(
    String text,
    double width, {
    TextAlign? textAlign,
    bool hasConflict = false,
    bool isClaro = false,
  }) {
    final colors = context.tfColors;
    final trimmed = text.trim();
    Widget textWidget = Text(
      text,
      style: TextStyle(
        fontSize: isClaro ? 11.5 : 11,
        height: isClaro ? 1.2 : null,
        fontWeight: hasConflict ? FontWeight.w700 : FontWeight.normal,
        color: hasConflict
            ? (isClaro ? TeamScheduleView.claroConflictTextColor : colors.danger)
            : colors.textPrimary,
        fontFeatures: isClaro ? const [FontFeature.tabularFigures()] : null,
      ),
      maxLines: 1,
      softWrap: !isClaro ? null : false,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign ?? TextAlign.left,
    );
    if (isClaro && trimmed.isNotEmpty && trimmed != '-') {
      textWidget = Tooltip(
        message: trimmed,
        waitDuration: const Duration(milliseconds: 450),
        child: textWidget,
      );
    }

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: isClaro ? 6 : 8),
      decoration: isClaro
          ? BoxDecoration(
              border: Border(
                right: BorderSide(color: colors.borderSubtle, width: 0.5),
              ),
            )
          : null,
      alignment: isClaro ? Alignment.centerLeft : null,
      child: textWidget,
    );
  }

  Widget _buildTasksCell(
    int taskCount,
    ExecutorTaskRow row,
    double width, {
    bool hasConflict = false,
    bool isClaro = false,
  }) {
    final colors = context.tfColors;
    final textColor = hasConflict
        ? (isClaro ? TeamScheduleView.claroConflictTextColor : colors.danger)
        : colors.textPrimary;
    final iconColor = hasConflict && isClaro
        ? TeamScheduleView.claroConflictTextColor
        : colors.primary;

    Widget buildViewAction() {
      final inkWell = InkWell(
        borderRadius: isClaro ? context.tfRadius.borderXs : null,
        hoverColor: isClaro ? colors.hover : null,
        focusColor: isClaro ? colors.focus : null,
        onTap: () => _showExecutorTasks(row.executor, row.tasks),
        child: Padding(
          padding: isClaro ? const EdgeInsets.all(3) : EdgeInsets.zero,
          child: Icon(Icons.visibility, size: 16, color: iconColor),
        ),
      );
      final action = Tooltip(
        message: 'Ver atividades',
        child: isClaro
            ? Material(color: Colors.transparent, child: inkWell)
            : inkWell,
      );
      return isClaro
          ? Semantics(
              button: true,
              label: 'Ver atividades de ${row.executor.nome}',
              child: action,
            )
          : action;
    }

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: isClaro
          ? BoxDecoration(
              border: Border(
                right: BorderSide(color: colors.borderSubtle, width: 0.5),
              ),
            )
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              taskCount.toString(),
              style: TextStyle(
                fontSize: isClaro ? 11.5 : 11,
                height: isClaro ? 1.2 : null,
                fontWeight: hasConflict
                    ? FontWeight.w700
                    : (isClaro ? FontWeight.w600 : FontWeight.normal),
                color: textColor,
                fontFeatures:
                    isClaro ? const [FontFeature.tabularFigures()] : null,
              ),
              maxLines: 1,
              softWrap: !isClaro ? null : false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (taskCount > 0) ...[
            const SizedBox(width: 4),
            buildViewAction(),
          ],
        ],
      ),
    );
  }

  Widget _buildExecutorNameCell(
    Executor executor,
    double width, {
    bool hasConflict = false,
    bool isClaro = false,
  }) {
    final colors = context.tfColors;
    final textColor = hasConflict
        ? (isClaro ? TeamScheduleView.claroConflictTextColor : colors.danger)
        : colors.textPrimary;
    final iconColor = hasConflict && isClaro
        ? TeamScheduleView.claroConflictTextColor
        : colors.primary;

    Widget nameText = Text(
      executor.nome,
      style: TextStyle(
        fontSize: isClaro ? 11.5 : 11,
        height: isClaro ? 1.2 : null,
        fontWeight: hasConflict
            ? FontWeight.w700
            : (isClaro ? FontWeight.w600 : FontWeight.normal),
        color: textColor,
      ),
      textAlign: TextAlign.right,
      maxLines: 1,
      softWrap: !isClaro ? null : false,
      overflow: TextOverflow.ellipsis,
    );
    if (isClaro) {
      nameText = Tooltip(
        message: (executor.nomeCompleto ?? executor.nome).trim(),
        waitDuration: const Duration(milliseconds: 450),
        child: nameText,
      );
    }

    final detailsInkWell = InkWell(
      borderRadius: isClaro ? context.tfRadius.borderXs : null,
      hoverColor: isClaro ? colors.hover : null,
      focusColor: isClaro ? colors.focus : null,
      onTap: () => _showExecutorDetails(executor),
      child: Padding(
        padding: isClaro ? const EdgeInsets.all(3) : EdgeInsets.zero,
        child: Icon(Icons.visibility, size: 16, color: iconColor),
      ),
    );
    final detailsAction = Tooltip(
      message: 'Ver dados do executor',
      child: isClaro
          ? Material(color: Colors.transparent, child: detailsInkWell)
          : detailsInkWell,
    );

    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(child: nameText),
            const SizedBox(width: 4),
            isClaro
                ? Semantics(
                    button: true,
                    label: 'Ver dados do executor ${executor.nome}',
                    child: detailsAction,
                  )
                : detailsAction,
          ],
        ),
      ),
    );
  }

  void _showExecutorDetails(Executor executor) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _ExecutorDetailsModal(executor: executor),
    );
  }

  void _shareTaskInfo(BuildContext context, Task task) {
    final buffer = StringBuffer();
    buffer.writeln('📋 Detalhes da Tarefa\n');
    buffer.writeln('📝 Tarefa: ${task.tarefa}');
    if (task.tipo.isNotEmpty) {
      buffer.writeln('🏷️ Tipo: ${task.tipo}');
    }
    if (task.status.isNotEmpty) {
      buffer.writeln('📊 Status: ${task.status}');
    }
    if (task.executor.isNotEmpty) {
      buffer.writeln('👤 Executor: ${task.executor}');
    }
    if (task.coordenador.isNotEmpty) {
      buffer.writeln('👔 Coordenador: ${task.coordenador}');
    }
    if (task.locais.isNotEmpty) {
      buffer.writeln('📍 Local: ${task.locais.join(', ')}');
    }
    if (task.frota.isNotEmpty) {
      buffer.writeln('🚗 Frota: ${task.frota}');
    }
    buffer.writeln('\n📅 Período:');
    buffer.writeln('   Início: ${_formatTaskDate(task.dataInicio)}');
    buffer.writeln('   Fim: ${_formatTaskDate(task.dataFim)}');
    if (task.observacoes != null && task.observacoes!.isNotEmpty) {
      buffer.writeln('\n📄 Observações:');
      buffer.writeln('   ${task.observacoes}');
    }

    Share.share(
      buffer.toString(),
      subject: 'Tarefa - ${task.tarefa}',
    ).catchError((error) {
      // Ignorar erro se o usuário cancelar o compartilhamento
      print('Erro ao compartilhar: $error');
    });
  }

  String _formatTaskDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _showExecutorTasks(Executor executor, List<Task> tasks) {
    // Filtrar tarefas que cruzam o período (segmentos gerais ou por executor; fallback datas gerais)
    final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);

    bool cruzaPeriodo(Task task) {
      // Segmentos gerais
      for (var segment in task.ganttSegments) {
        final s = DateTime(segment.dataInicio.year, segment.dataInicio.month, segment.dataInicio.day);
        final e = DateTime(segment.dataFim.year, segment.dataFim.month, segment.dataFim.day);
        if (!(s.isAfter(periodEnd) || e.isBefore(periodStart))) return true;
      }
      // Segmentos por executor
      for (var ep in task.executorPeriods) {
        for (var segment in ep.periods) {
          final s = DateTime(segment.dataInicio.year, segment.dataInicio.month, segment.dataInicio.day);
          final e = DateTime(segment.dataFim.year, segment.dataFim.month, segment.dataFim.day);
          if (!(s.isAfter(periodEnd) || e.isBefore(periodStart))) return true;
        }
      }
      // Fallback datas gerais se não houver segmentos
      final semSegmentos = task.ganttSegments.isEmpty &&
          (task.executorPeriods.isEmpty || task.executorPeriods.every((ep) => ep.periods.isEmpty));
      if (semSegmentos) {
        return !(task.dataInicio.isAfter(periodEnd) || task.dataFim.isBefore(periodStart));
      }
      return false;
    }

    final tasksNoPeriodo = tasks.where(cruzaPeriodo).toList()
      ..sort((a, b) => a.dataInicio.compareTo(b.dataInicio));

    if (tasksNoPeriodo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${executor.nome} não possui atividades no período selecionado'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _ExecutorTasksModal(
        executor: executor,
        tasks: tasksNoPeriodo,
        startDate: widget.startDate,
        endDate: widget.endDate,
        buildTaskCard: _buildTaskCard,
        getStatusColor: _getStatusColor,
        onEdit: widget.onEdit,
        onDelete: widget.onDelete,
        onDuplicate: widget.onDuplicate,
        onCreateSubtask: widget.onCreateSubtask,
      ),
    );
  }

  Color _getStatusColor(String status) {
    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      return statusObj.color;
    }
    
    // Fallback para cores padrão se não encontrar
    switch (status) {
      case 'ANDA':
        return Colors.orange;
      case 'CONC':
        return Colors.green;
      case 'PROG':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Widget _buildTaskCard(Task task, {
    List<String>? imagens,
    void Function(Task, {String? executorIdToEdit})? onEdit,
    Function(Task)? onDelete,
    Function(Task)? onDuplicate,
    Function(Task)? onCreateSubtask,
    Map<String, PageController>? imagePageControllers,
    Map<String, int>? currentImageIndex,
    VoidCallback? onImagePageChanged,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceElevated : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.borderSubtle,
          width: 1,
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _getStatusColor(task.status),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.tarefa,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${task.tipo} • ${task.executor}',
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(task.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    task.status,
                    style: TextStyle(
                      color: _getStatusColor(task.status),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                // Botão de compartilhar
                IconButton(
                  icon: Icon(
                    Icons.share,
                    size: 18,
                    color: Colors.blue[600],
                  ),
                  onPressed: () => _shareTaskInfo(context, task),
                  tooltip: 'Compartilhar tarefa',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                if (onEdit != null || onDelete != null || onDuplicate != null || onCreateSubtask != null)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onSelected: (value) async {
                      switch (value) {
                        case 'edit':
                          onEdit?.call(task); // We can pass executorId here if needed, but it's not the executor modal here. This is general. Wait, in _buildTaskCard we do have executor? No, _buildTaskCard does not have executor directly. Wait, _ExecutorTasksModal has executor.
                          break;
                        case 'delete':
                          final res = onDelete?.call(task);
                          if (res is Future) await res;
                          await _reloadTasksAndRows();
                          break;
                        case 'duplicate':
                          onDuplicate?.call(task);
                          break;
                        case 'subtask':
                          onCreateSubtask?.call(task);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      if (onEdit != null)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 18, color: Colors.blue),
                              SizedBox(width: 8),
                              Text('Editar'),
                            ],
                          ),
                        ),
                      if (onDuplicate != null)
                        const PopupMenuItem(
                          value: 'duplicate',
                          child: Row(
                            children: [
                              Icon(Icons.copy, size: 18, color: Colors.orange),
                              SizedBox(width: 8),
                              Text('Duplicar'),
                            ],
                          ),
                        ),
                      if (onCreateSubtask != null && task.isMainTask)
                        const PopupMenuItem(
                          value: 'subtask',
                          child: Row(
                            children: [
                              Icon(Icons.add_task, size: 18, color: Colors.green),
                              SizedBox(width: 8),
                              Text('Inserir Subtarefa'),
                            ],
                          ),
                        ),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, size: 18, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Excluir'),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            // Carrossel de anexos (imagens)
            if (imagens != null && imagens.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: imagePageControllers?[task.id],
                      itemCount: imagens.length,
                      onPageChanged: (index) {
                        if (currentImageIndex != null) {
                          currentImageIndex[task.id] = index;
                        }
                        // Notificar mudança de página para atualizar os botões
                        onImagePageChanged?.call();
                      },
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              imagens[index],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.grey[200],
                                  child: const Center(
                                    child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                    // Botões de navegação (apenas se houver múltiplas imagens)
                    if (imagens.length > 1) ...[
                      // Botão anterior (esquerda)
                      if ((currentImageIndex?[task.id] ?? 0) > 0)
                        Positioned(
                          left: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Material(
                              color: Colors.black.withOpacity(0.3),
                              shape: const CircleBorder(),
                              child: InkWell(
                                onTap: () {
                                  final controller = imagePageControllers?[task.id];
                                  if (controller != null && controller.hasClients) {
                                    controller.previousPage(
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeInOut,
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.chevron_left,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Botão próximo (direita)
                      if ((currentImageIndex?[task.id] ?? 0) < imagens.length - 1)
                        Positioned(
                          right: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Material(
                              color: Colors.black.withOpacity(0.3),
                              shape: const CircleBorder(),
                              child: InkWell(
                                onTap: () {
                                  final controller = imagePageControllers?[task.id];
                                  if (controller != null && controller.hasClients) {
                                    controller.nextPage(
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeInOut,
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.chevron_right,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Indicadores de página (dots)
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            imagens.length,
                            (index) => GestureDetector(
                              onTap: () {
                                final controller = imagePageControllers?[task.id];
                                if (controller != null && controller.hasClients) {
                                  controller.animateToPage(
                                    index,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                }
                              },
                              child: Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: (currentImageIndex?[task.id] ?? 0) == index
                                      ? Colors.blue
                                      : Colors.white.withOpacity(0.8),
                                  border: Border.all(
                                    color: Colors.grey[400]!,
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            // Informações adicionais
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (task.locais.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        task.locais.join(', '),
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text(
                      '${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ],
                ),
                // Informações do SAP
                if ((_notasSAPCount[task.id] ?? 0) > 0 ||
                    (_ordensCount[task.id] ?? 0) > 0 ||
                    (_atsCount[task.id] ?? 0) > 0 ||
                    (_sisCount[task.id] ?? 0) > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inventory_2, size: 16, color: Colors.blue[600]),
                      const SizedBox(width: 4),
                      Text(
                        'SAP: ${(_notasSAPCount[task.id] ?? 0) + (_ordensCount[task.id] ?? 0) + (_atsCount[task.id] ?? 0) + (_sisCount[task.id] ?? 0)}',
                        style: TextStyle(fontSize: 12, color: Colors.blue[700], fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year.toString().substring(2)}';
  }

  List<Widget> _buildMergedMonthHeaders(
    List<DateTime> days,
    double dayWidth, {
    bool isClaro = false,
  }) {
    final List<Widget> monthHeaders = [];
    DateTime? currentMonthDate;
    int startIndex = 0;
    final colors = context.tfColors;

    void addMonthSegment(
      DateTime monthDate,
      int start,
      int endExclusive, {
      required bool isLast,
    }) {
      final monthWidth = (endExclusive - start) * dayWidth;
      final monthOffset = start * dayWidth;
      final label = _getMonthFullName(monthDate);
      Widget labelWidget = Text(
        label,
        style: TextStyle(
          fontSize: isClaro ? 11.5 : 11,
          fontWeight: FontWeight.w600,
          color: isClaro
              ? colors.textSecondary
              : (isLast ? Colors.grey[700] : colors.textSecondary),
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      );
      if (isClaro && monthWidth < 96) {
        labelWidget = Tooltip(message: label, child: labelWidget);
      }

      monthHeaders.add(
        Positioned(
          left: monthOffset,
          top: 0,
          bottom: 0,
          width: monthWidth,
          child: Container(
            padding: isClaro ? const EdgeInsets.symmetric(horizontal: 6) : null,
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                right: BorderSide(
                  color: isClaro ? colors.borderDefault : colors.borderSubtle,
                  width: 1,
                ),
                bottom: isClaro
                    ? BorderSide.none
                    : BorderSide(
                        color: colors.borderSubtle,
                        width: 1,
                      ),
              ),
            ),
            alignment: Alignment.center,
            child: labelWidget,
          ),
        ),
      );
    }

    for (int i = 0; i < days.length; i++) {
      final day = days[i];

      // Se mudou de mês/ano ou é o primeiro dia
      if (currentMonthDate == null ||
          day.month != currentMonthDate.month ||
          day.year != currentMonthDate.year) {
        if (currentMonthDate != null) {
          addMonthSegment(currentMonthDate, startIndex, i, isLast: false);
        }

        currentMonthDate = day;
        startIndex = i;
      }
    }

    // Adicionar o último mês
    if (currentMonthDate != null && startIndex < days.length) {
      addMonthSegment(currentMonthDate, startIndex, days.length, isLast: true);
    }

    return monthHeaders;
  }

  String _getMonthFullName(DateTime date) {
    const months = [
      '',
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    
    if (date.month >= 1 && date.month <= 12) {
      return '${months[date.month]} ${date.year}';
    }
    return '';
  }

  /// Lista de tarefas para detecção de conflito: tarefas de todos os executores + _tasks (para pai e enriquecimento).
  List<Task> get _tasksForConflictDetection {
    if (_cachedTasksForConflict.isNotEmpty) {
      return _cachedTasksForConflict;
    }
    final byId = <String, Task>{};
    for (final row in _displayExecutorRows) {
      for (final task in row.tasks) {
        byId[task.id] = task;
      }
    }
    for (final t in _tasks) {
      byId.putIfAbsent(t.id, () => t);
    }
    return byId.values.toList();
  }

  bool _hasConflictOnDayForExecutor(DateTime day, String executorId) {
    final dayKey = DateTime(day.year, day.month, day.day);
    final days = _conflictDaysByExecutor[executorId];
    return days != null && days.contains(dayKey);
  }


  // Verificar se um executor tem conflito em qualquer dia do período
  bool _hasConflictForExecutor(String executorId) {
    final days = _conflictDaysByExecutor[executorId];
    return days != null && days.isNotEmpty;
  }

  List<String> _getConflictTaskDescriptionsForDay(DateTime day, String executorId, {String? excludeTaskId}) {
    if (_useBackendConflicts && _eventsByDayFromBackend != null) {
      final dayKey = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final events = _eventsByDayFromBackend![dayKey];
      if (events == null) return [];
      final list = events
          .where((e) => e.executorId.toLowerCase() == executorId.toLowerCase())
          .where((e) => excludeTaskId == null || e.taskId != excludeTaskId)
          .map((e) => e.description)
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      list.sort();
      return list;
    }
    return ConflictDetection.getConflictDescriptionsForDay(
      _tasksForConflictDetection,
      day,
      executorId,
      excludeTaskId: excludeTaskId,
      allTasks: _tasksForConflictDetection,
    );
  }

  List<String> _getConflictTaskIdsForDay(DateTime day, String executorId, {String? excludeTaskId}) {
    if (_useBackendConflicts && _eventsByDayFromBackend != null) {
      final dayKey = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final events = _eventsByDayFromBackend![dayKey];
      if (events == null) return [];
      final list = events
          .where((e) => e.executorId.toLowerCase() == executorId.toLowerCase())
          .where((e) => excludeTaskId == null || e.taskId != excludeTaskId)
          .map((e) => e.taskId)
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      list.sort();
      return list;
    }
    final events = ConflictDetection.getExecutionEventsForDay(
      _tasksForConflictDetection, 
      day, 
      _tasksForConflictDetection,
    );
    return events
        .where((e) => e.executorId.toLowerCase() == executorId.toLowerCase())
        .where((e) => excludeTaskId == null || e.taskId != excludeTaskId)
        .map((e) => e.taskId)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Monta mensagem do tooltip de conflito: executor(es) e motivo (outros locais/tarefas).
  String? _getConflictDetailsMessageForSegment(Task task, String executorId, List<DateTime> conflictDays) {
    if (conflictDays.isEmpty) return null;
    ExecutorTaskRow? row;
    for (final r in _displayExecutorRows) {
      if (r.executor.id == executorId) {
        row = r;
        break;
      }
    }
    if (row == null) return null;
    final executorNome = row.executor.nome.isNotEmpty ? row.executor.nome : row.executor.nomeCompleto ?? executorId;
    final allDescriptions = <String>{};
    // Listar TODOS os locais/tarefas que entram na regra de conflito (mesma lista usada em _hasConflictOnDayForExecutor)
    for (final day in conflictDays) {
      for (final s in _getConflictTaskDescriptionsForDay(day, executorId)) {
        if (s.isNotEmpty) allDescriptions.add(s);
      }
    }
    if (allDescriptions.isEmpty) return null;
    final otherTasks = allDescriptions.toList()..sort();
    final reason = otherTasks.join('\n• ');
    return 'Conflito de agenda nos dias em vermelho.\n\nExecutor(es) em conflito: $executorNome\n\nMotivo: mesmo executor alocado em mais de um local/tarefa nesses dias:\n• $reason';
  }

}

// Widget para barras arrastáveis no TeamScheduleView (suporta ExecutorPeriods)
class _DraggableExecutorSegment extends StatefulWidget {
  final Task task;
  final String executorId;
  final ExecutorPeriod? executorPeriod;
  final int segmentIndex;
  final GanttSegment segment;
  final double barWidth;
  final double dayWidth;
  final List<DateTime> days;
  final Color color;
  final List<DateTime>? conflictDays;
  /// Mensagem completa do tooltip (motivo do conflito: executor e outros locais/tarefas).
  final String? conflictTooltipMessage;
  final TaskService? taskService;
  final Function()? onTasksUpdated;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;
  final Widget Function(GanttSegment segment, Task task, double barWidth) buildSegmentContent;

  const _DraggableExecutorSegment({
    required this.task,
    required this.executorId,
    this.executorPeriod,
    required this.segmentIndex,
    required this.segment,
    required this.barWidth,
    required this.dayWidth,
    required this.days,
    required this.color,
    this.conflictDays,
    this.conflictTooltipMessage,
    this.taskService,
    this.onTasksUpdated,
    this.onDragStart,
    this.onDragEnd,
    required this.buildSegmentContent,
  });

  @override
  State<_DraggableExecutorSegment> createState() => _DraggableExecutorSegmentState();
}

enum _ExecutorDragMode { move, resizeStart, resizeEnd }

class _DraggableExecutorSegmentState extends State<_DraggableExecutorSegment> {
  double? _dragStartX;
  DateTime? _originalStartDate;
  DateTime? _originalEndDate;
  DateTime? _currentStartDate;
  DateTime? _currentEndDate;
  bool _isDragging = false;
  _ExecutorDragMode? _dragMode;
  static const double _resizeHandleWidth = 8.0;
  int _lastAppliedDaysDelta = 0; // Rastrear o último delta aplicado para evitar saltos

  @override
  void didUpdateWidget(_DraggableExecutorSegment oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && 
        (oldWidget.segment.dataInicio != widget.segment.dataInicio ||
         oldWidget.segment.dataFim != widget.segment.dataFim)) {
      setState(() {
        _currentStartDate = null;
        _currentEndDate = null;
      });
    }
  }

  _ExecutorDragMode _getDragMode(double x) {
    if (x < _resizeHandleWidth) {
      return _ExecutorDragMode.resizeStart;
    } else if (x > widget.barWidth - _resizeHandleWidth) {
      return _ExecutorDragMode.resizeEnd;
    } else {
      return _ExecutorDragMode.move;
    }
  }

  void _onPanStart(DragStartDetails details) {
    final dragMode = _getDragMode(details.localPosition.dx);
    setState(() {
      _dragStartX = details.localPosition.dx;
      _originalStartDate = widget.segment.dataInicio;
      _originalEndDate = widget.segment.dataFim;
      _isDragging = true;
      _dragMode = dragMode;
      _lastAppliedDaysDelta = 0; // Resetar o último delta aplicado
    });
    widget.onDragStart?.call();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_dragStartX == null || _dragMode == null || widget.taskService == null) return;

    final deltaX = details.localPosition.dx - _dragStartX!;
    final daysDelta = deltaX / widget.dayWidth;
    
    // Calcular o delta total arredondado
    final totalDaysDelta = daysDelta.round();
    
    // Calcular o delta incremental desde o último aplicado
    final incrementalDelta = totalDaysDelta - _lastAppliedDaysDelta;
    
    int roundedDaysDelta;
    
    // CASO ESPECIAL: Verificar PRIMEIRO se está tentando voltar para a posição original
    // Isso deve ser verificado ANTES de qualquer threshold para não ser bloqueado
    // Detecta quando está próximo da posição original (daysDelta próximo de 0) 
    // e há um delta aplicado anteriormente na direção oposta
    // Usar margem maior (0.5 dias) para ser mais permissivo ao detectar retorno à posição original
    final isReturningToOriginal = _lastAppliedDaysDelta != 0 &&
                                   daysDelta.abs() < 0.5 &&
                                   ((daysDelta <= 0 && _lastAppliedDaysDelta > 0) || 
                                    (daysDelta >= 0 && _lastAppliedDaysDelta < 0));
    
    if (isReturningToOriginal) {
      // Permitir voltar completamente para a posição original
      roundedDaysDelta = -_lastAppliedDaysDelta;
      _lastAppliedDaysDelta = 0;
      print('🔄 Retornando para posição original: delta aplicado = $roundedDaysDelta, daysDelta = $daysDelta');
    } else {
      // Para movimentação, só processar se houver mudança de pelo menos meio dia
      if (_dragMode == _ExecutorDragMode.move && daysDelta.abs() < 0.5) return;
      
      // Para redimensionamento, ser mais sensível (>= 0.3 dias)
      // Para movimentação, ser mais restritivo (>= 0.5 dias)
      final threshold = (_dragMode == _ExecutorDragMode.resizeStart || _dragMode == _ExecutorDragMode.resizeEnd) 
          ? 0.3 
          : 0.5;
      
      // Verificar se o movimento total é significativo
      if (daysDelta.abs() < threshold) {
        return; // Movimento muito pequeno, não processar
      }
      
      if (incrementalDelta.abs() >= 1) {
        // Aplicar apenas 1 dia por vez (na direção do movimento)
        roundedDaysDelta = incrementalDelta > 0 ? 1 : -1;
        _lastAppliedDaysDelta = totalDaysDelta; // Atualizar o último delta aplicado
      } else {
        // Se o movimento incremental for menor que 1 dia, não aplicar ainda
        return; // Ainda não chegou a 1 dia completo desde o último movimento
      }
    }
    
    // Se ainda não houver mudança, não processar
    if (roundedDaysDelta == 0) return;

    DateTime? newStartDate = _originalStartDate;
    DateTime? newEndDate = _originalEndDate;

    switch (_dragMode!) {
      case _ExecutorDragMode.move:
        // Mover: ambas as datas mudam, mas mantendo a duração (tamanho) constante
        newStartDate = _originalStartDate!.add(Duration(days: roundedDaysDelta));
        // Calcular a duração original e aplicar à nova data de início
        final duration = _originalEndDate!.difference(_originalStartDate!);
        newEndDate = newStartDate.add(duration);
        if (newStartDate.isBefore(widget.days.first) ||
            newEndDate.isAfter(widget.days.last.add(const Duration(days: 1)))) {
          return;
        }
        print('🔄 MOVE: $_originalStartDate -> $newStartDate, $_originalEndDate -> $newEndDate (duração mantida: ${duration.inDays} dias)');
        break;
      case _ExecutorDragMode.resizeStart:
        // Redimensionar pela borda esquerda: APENAS a data de início muda
        newStartDate = _originalStartDate!.add(Duration(days: roundedDaysDelta));
        // Permitir retrair até a data de fim, mas não além (manter pelo menos 1 dia)
        if (newStartDate.isAfter(_originalEndDate!)) {
          newStartDate = _originalEndDate!.subtract(const Duration(days: 1));
        }
        // Permitir expandir até o primeiro dia disponível
        if (newStartDate.isBefore(widget.days.first)) {
          newStartDate = widget.days.first;
        }
        // CRÍTICO: Não alterar newEndDate ao redimensionar pela esquerda
        newEndDate = _originalEndDate;
        print('🔧 RESIZE_START: início $_originalStartDate -> $newStartDate, fim mantido: $_originalEndDate');
        break;
      case _ExecutorDragMode.resizeEnd:
        // Redimensionar pela borda direita: APENAS a data de fim muda
        newEndDate = _originalEndDate!.add(Duration(days: roundedDaysDelta));
        // Permitir retrair até a data de início, mas não antes (manter pelo menos 1 dia)
        if (newEndDate.isBefore(_originalStartDate!)) {
          newEndDate = _originalStartDate!.add(const Duration(days: 1));
        }
        // Permitir expandir até o último dia disponível
        final maxDate = widget.days.last.add(const Duration(days: 1));
        if (newEndDate.isAfter(maxDate)) {
          newEndDate = maxDate;
        }
        // CRÍTICO: Não alterar newStartDate ao redimensionar pela direita
        newStartDate = _originalStartDate;
        print('🔧 RESIZE_END: início mantido: $_originalStartDate, fim $_originalEndDate -> $newEndDate');
        break;
    }

    setState(() {
      _currentStartDate = newStartDate;
      _currentEndDate = newEndDate;
    });
  }

  void _onPanEnd(DragEndDetails details) async {
    if (_currentStartDate != null && _currentEndDate != null && widget.taskService != null) {
      print('💾 _onPanEnd: Salvando alterações...');
      print('   - ExecutorPeriod: ${widget.executorPeriod != null}');
      print('   - ExecutorId: ${widget.executorId}');
      print('   - SegmentIndex: ${widget.segmentIndex}');
      print('   - Data início: $_currentStartDate');
      print('   - Data fim: $_currentEndDate');
      
      Task updatedTask;
      
      if (widget.executorPeriod != null) {
        // Atualizar ExecutorPeriod
        print('📝 Atualizando ExecutorPeriod para executor ${widget.executorId}');
        final updatedPeriods = List<GanttSegment>.from(widget.executorPeriod!.periods);
        print('   - Períodos antes: ${updatedPeriods.length}');
        print('   - Segmento ${widget.segmentIndex} antes: ${updatedPeriods[widget.segmentIndex].dataInicio} até ${updatedPeriods[widget.segmentIndex].dataFim}');
        
        updatedPeriods[widget.segmentIndex] = GanttSegment(
          label: widget.segment.label,
          tipo: widget.segment.tipo,
          tipoPeriodo: widget.segment.tipoPeriodo,
          dataInicio: _currentStartDate!,
          dataFim: _currentEndDate!,
        );
        
        print('   - Segmento ${widget.segmentIndex} depois: ${updatedPeriods[widget.segmentIndex].dataInicio} até ${updatedPeriods[widget.segmentIndex].dataFim}');
        
        final updatedExecutorPeriods = List<ExecutorPeriod>.from(widget.task.executorPeriods);
        final executorPeriodIndex = updatedExecutorPeriods.indexWhere(
          (ep) => ep.executorId == widget.executorId,
        );
        
        print('   - ExecutorPeriodIndex encontrado: $executorPeriodIndex');
        
        if (executorPeriodIndex >= 0) {
          print('   - Atualizando ExecutorPeriod existente no índice $executorPeriodIndex');
          updatedExecutorPeriods[executorPeriodIndex] = ExecutorPeriod(
            executorId: widget.executorPeriod!.executorId,
            executorNome: widget.executorPeriod!.executorNome,
            periods: updatedPeriods,
          );
          print('   - ExecutorPeriod atualizado com ${updatedPeriods.length} períodos');
          print('   - Períodos atualizados:');
          for (var i = 0; i < updatedPeriods.length; i++) {
            print('     [$i] ${updatedPeriods[i].dataInicio.toString().substring(0, 10)} até ${updatedPeriods[i].dataFim.toString().substring(0, 10)}');
          }
        } else {
          print('   ⚠️ ExecutorPeriod não encontrado! Criando novo...');
          print('   - ExecutorId procurado: ${widget.executorId}');
          print('   - ExecutorPeriods existentes: ${updatedExecutorPeriods.length}');
          for (var i = 0; i < updatedExecutorPeriods.length; i++) {
            print('     [$i] executorId: ${updatedExecutorPeriods[i].executorId}');
          }
          // Se não encontrou, criar um novo ExecutorPeriod
          updatedExecutorPeriods.add(ExecutorPeriod(
            executorId: widget.executorId,
            executorNome: widget.executorPeriod!.executorNome,
            periods: updatedPeriods,
          ));
          print('   - Novo ExecutorPeriod adicionado com ${updatedPeriods.length} períodos');
        }
        
        updatedTask = widget.task.copyWith(
          executorPeriods: updatedExecutorPeriods,
          dataAtualizacao: DateTime.now(),
        );
        
        // debug silenciado
      } else {
        // Atualizar segmentos gerais da tarefa
        print('📝 Atualizando segmentos gerais da tarefa');
        final updatedSegments = List<GanttSegment>.from(widget.task.ganttSegments);
        updatedSegments[widget.segmentIndex] = GanttSegment(
          label: widget.segment.label,
          tipo: widget.segment.tipo,
          tipoPeriodo: widget.segment.tipoPeriodo,
          dataInicio: _currentStartDate!,
          dataFim: _currentEndDate!,
        );
        
        updatedTask = widget.task.copyWith(
          ganttSegments: updatedSegments,
          dataInicio: updatedSegments
              .map((s) => s.dataInicio)
              .reduce((a, b) => a.isBefore(b) ? a : b),
          dataFim: updatedSegments
              .map((s) => s.dataFim)
              .reduce((a, b) => a.isAfter(b) ? a : b),
          dataAtualizacao: DateTime.now(),
        );
      }

      print('💾 Chamando updateTask...');
      await widget.taskService!.updateTask(widget.task.id, updatedTask);
      print('✅ updateTask concluído');
      
      // Notificar callback local (atualiza apenas o TeamScheduleView)
      final localOnTasksUpdated = widget.onTasksUpdated;
      if (localOnTasksUpdated != null) {
        print('🔄 Chamando onTasksUpdated local do TeamScheduleView...');
        localOnTasksUpdated();
        print('✅ onTasksUpdated local do TeamScheduleView concluído');
      }
      
      // Notificar callback global (atualiza todas as views no main.dart)
      // Isso é feito através do callback do _DraggableExecutorSegment que já chama o onTasksUpdated
      // que por sua vez recarrega as tarefas do banco
    } else {
      print('⚠️ _onPanEnd: Não salvou - dados incompletos');
      print('   - _currentStartDate: $_currentStartDate');
      print('   - _currentEndDate: $_currentEndDate');
      print('   - taskService: ${widget.taskService != null}');
    }

    setState(() {
      _dragStartX = null;
      _originalStartDate = null;
      _originalEndDate = null;
      _isDragging = false;
      _dragMode = null;
      _lastAppliedDaysDelta = 0; // Resetar o último delta aplicado
    });
    widget.onDragEnd?.call();
  }

  // Calcular largura da barra usando datas temporárias durante arrasto ou após salvar
  double _getCurrentBarWidth() {
    // Usar datas temporárias se existirem (durante arrasto ou após salvar, antes da atualização)
    if (_currentStartDate != null && _currentEndDate != null) {
      final duration = _currentEndDate!.difference(_currentStartDate!).inDays + 1;
      return duration * widget.dayWidth;
    }
    return widget.barWidth;
  }

  // Calcular offset para ajustar posição durante arrasto ou após salvar
  double _getCurrentOffset() {
    // Usar datas temporárias se existirem (durante arrasto ou após salvar, antes da atualização)
    if (_currentStartDate != null) {
      // Calcular posição da nova data de início
      final newStartOffset = _getDayOffset(_currentStartDate!, widget.days, widget.dayWidth);
      // Calcular posição da data de início original do widget
      final originalStartOffset = _getDayOffset(widget.segment.dataInicio, widget.days, widget.dayWidth);
      // Retornar diferença
      return newStartOffset - originalStartOffset;
    }
    return 0.0;
  }

  double _getDayOffset(DateTime date, List<DateTime> days, double dayWidth) {
    // Normalizar a data para comparar apenas ano, mês e dia
    final normalizedDate = DateTime(date.year, date.month, date.day);
    
    for (int i = 0; i < days.length; i++) {
      final day = days[i];
      final normalizedDay = DateTime(day.year, day.month, day.day);
      
      if (normalizedDay.year == normalizedDate.year &&
          normalizedDay.month == normalizedDate.month &&
          normalizedDay.day == normalizedDate.day) {
        return i * dayWidth;
      }
    }
    
    // Se não encontrou, retornar 0
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final currentOffset = _getCurrentOffset();
    final currentBarWidth = _getCurrentBarWidth();
    final effectiveStartDate = _currentStartDate ?? widget.segment.dataInicio;
    final effectiveEndDate = _currentEndDate ?? widget.segment.dataFim;
    
    // Determinar o cursor e estilo baseado no modo de arrasto
    final isResizing = _dragMode == _ExecutorDragMode.resizeStart || _dragMode == _ExecutorDragMode.resizeEnd;

    // Usar Transform.translate para ajustar a posição durante o arrasto
    // O Positioned já posiciona o widget na posição original, então só precisamos
    // ajustar a diferença durante o arrasto
    final hasConflict = widget.conflictDays != null && widget.conflictDays!.isNotEmpty;
    final tooltipMessage = widget.conflictTooltipMessage?.isNotEmpty == true
        ? widget.conflictTooltipMessage!
        : (hasConflict ? 'Conflito de agenda nos dias em vermelho.' : '');
    Widget segmentContent = Transform.translate(
      offset: Offset(currentOffset, 0),
      child: Stack(
        children: [
          // Barra principal (área central para movimento)
          MouseRegion(
            cursor: _isDragging 
                ? (isResizing ? SystemMouseCursors.resizeLeftRight : SystemMouseCursors.move)
                : SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.deferToChild, // Não interceptar eventos das bordas
              onPanStart: (details) {
                // Só definir como move se realmente estiver na área central (não nas bordas)
                final barWidth = currentBarWidth;
                final resizeHandleWidth = 8.0;
                final x = details.localPosition.dx;
                
                // Se não estiver nas bordas, é movimento
                if (x > resizeHandleWidth && x < barWidth - resizeHandleWidth) {
                  _dragMode = _ExecutorDragMode.move;
                  print('🔧 Área central clicada - MOVE');
                  _onPanStart(details);
                }
                // Se estiver nas bordas, deixar as áreas de redimensionamento tratarem
              },
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              child: SizedBox(
                width: currentBarWidth,
                child: ClipRect(
                  child: Container(
                    decoration: BoxDecoration(
                      // Mudar cor e adicionar borda durante o arrasto para feedback visual claro
                      color: _isDragging 
                          ? widget.color.withOpacity(0.7)
                          : widget.color,
                      borderRadius: BorderRadius.circular(3),
                      border: _isDragging
                          ? Border.all(
                              color: isResizing ? Colors.orange : Colors.blue,
                              width: 2,
                            )
                          : null,
                      boxShadow: _isDragging
                          ? [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      children: [
                        // Cor base do segmento
                        Container(
                          decoration: BoxDecoration(
                            color: widget.color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        // Conteúdo do segmento (texto) acima de tudo
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 0),
                            child: widget.buildSegmentContent(
                              GanttSegment(
                                dataInicio: effectiveStartDate,
                                dataFim: effectiveEndDate,
                                label: widget.segment.label,
                                tipo: widget.segment.tipo,
                                tipoPeriodo: widget.segment.tipoPeriodo,
                              ),
                              widget.task,
                              currentBarWidth,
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
          // Área de redimensionamento esquerda (início) - invisível mas clicável
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 8, // Aumentada para melhor detecção
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque, // Interceptar eventos primeiro
                onPanStart: (details) {
                  _dragMode = _ExecutorDragMode.resizeStart;
                  print('🔧 Área esquerda clicada - RESIZE_START');
                  _onPanStart(details);
                },
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: Container(
                  color: Colors.transparent,
                ),
              ),
            ),
          ),
          // Área de redimensionamento direita (fim) - invisível mas clicável
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 8, // Aumentada para melhor detecção
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque, // Interceptar eventos primeiro
                onPanStart: (details) {
                  _dragMode = _ExecutorDragMode.resizeEnd;
                  print('🔧 Área direita clicada - RESIZE_END');
                  _onPanStart(details);
                },
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: Container(
                  color: Colors.transparent,
                ),
              ),
            ),
          ),
          // Indicadores visuais nas bordas (quando não está arrastando)
          if (!_isDragging) ...[
            // Indicador esquerdo
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 2,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.4),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(3),
                    bottomLeft: Radius.circular(3),
                  ),
                ),
              ),
            ),
            // Indicador direito
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 2,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.4),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(3),
                    bottomRight: Radius.circular(3),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final isClaro = TeamScheduleView.isClaroTheme(context);
    if (isClaro) {
      final localLabel = widget.task.locais.join(', ').trim();
      final taskLabel = widget.task.tarefa.trim();
      final baseTooltip = localLabel.isNotEmpty && taskLabel.isNotEmpty
          ? '$localLabel — $taskLabel'
          : (taskLabel.isNotEmpty ? taskLabel : localLabel);
      final claroTooltipMessage = hasConflict && tooltipMessage.isNotEmpty
          ? (baseTooltip.isNotEmpty
              ? '$baseTooltip\n\n$tooltipMessage'
              : tooltipMessage)
          : baseTooltip;
      if (claroTooltipMessage.isNotEmpty) {
        return Tooltip(
          message: claroTooltipMessage,
          triggerMode: TooltipTriggerMode.tap,
          preferBelow: false,
          child: segmentContent,
        );
      }
      return segmentContent;
    }
    if (hasConflict && tooltipMessage.isNotEmpty) {
      return Tooltip(
        message: tooltipMessage,
        preferBelow: false,
        child: segmentContent,
      );
    }
    return segmentContent;
  }
}

// Widget modal para exibir tarefas do executor no período
class _ExecutorTasksModal extends StatefulWidget {
  final Executor executor;
  final List<Task> tasks;
  final DateTime startDate;
  final DateTime endDate;
  final Widget Function(Task, {List<String>? imagens, void Function(Task, {String? executorIdToEdit})? onEdit, Function(Task)? onDelete, Function(Task)? onDuplicate, Function(Task)? onCreateSubtask, Map<String, PageController>? imagePageControllers, Map<String, int>? currentImageIndex, VoidCallback? onImagePageChanged}) buildTaskCard;
  final Color Function(String) getStatusColor;
  final void Function(Task, {String? executorIdToEdit})? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;

  const _ExecutorTasksModal({
    required this.executor,
    required this.tasks,
    required this.startDate,
    required this.endDate,
    required this.buildTaskCard,
    required this.getStatusColor,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
  });

  @override
  State<_ExecutorTasksModal> createState() => _ExecutorTasksModalState();
}

class _ExecutorTasksModalState extends State<_ExecutorTasksModal> {
  late PageController _pageController;
  int _currentIndex = 0;
  final Map<String, List<String>> _imagensPorTarefa = {};
  final Map<String, PageController> _imagePageControllers = {};
  final Map<String, int> _currentImageIndex = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _loadAnexos();
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (var controller in _imagePageControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAnexos() async {
    try {
      final anexoService = AnexoService();
      for (var task in widget.tasks) {
        try {
          final anexos = await anexoService.getAnexosByTaskId(task.id);
          final imagens = anexos
              .where((anexo) => anexo.tipoArquivo == 'imagem')
              .map((img) => anexoService.getPublicUrl(img))
              .toList();

          if (!mounted) return;
          setState(() {
            _imagensPorTarefa[task.id] = imagens;
            if (imagens.length > 1) {
              _currentImageIndex[task.id] = 0;
              _imagePageControllers[task.id] = PageController();
            }
          });
        } catch (e) {
          print('Erro ao carregar anexos da tarefa ${task.id}: $e');
          if (!mounted) return;
          setState(() {
            _imagensPorTarefa[task.id] = [];
          });
        }
      }
    } catch (e) {
      print('Erro ao carregar anexos: $e');
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year.toString().substring(2)}';
  }

  List<GanttSegment> _executorExecPeriods(Task task) {
    for (var executorPeriod in task.executorPeriods) {
      if (executorPeriod.executorId == widget.executor.id) {
        return executorPeriod.periods
            .where((p) => p.tipoPeriodo.toUpperCase() == 'EXECUCAO')
            .toList();
      }
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header com título e contador
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Atividades de ${widget.executor.nome}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      'Período: ${_formatDate(widget.startDate)} a ${_formatDate(widget.endDate)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.tasks.length > 1)
                Text(
                  '${_currentIndex + 1} de ${widget.tasks.length}',
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Ordenar tarefas por início/fim antes de renderizar
          if (widget.tasks.length > 1)
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.tasks.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  final sortedTasks = [...widget.tasks]..sort((a, b) {
                    final cmpInicio = a.dataInicio.compareTo(b.dataInicio);
                    if (cmpInicio != 0) return cmpInicio;
                    return a.dataFim.compareTo(b.dataFim);
                  });
                  final task = sortedTasks[index];
                  final imagens = _imagensPorTarefa[task.id] ?? [];
                  final execPeriods = _executorExecPeriods(task);
                  final hasExecPeriods = execPeriods.isNotEmpty;
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Período da tarefa', style: TextStyle(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                                const SizedBox(height: 4),
                                Text('${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}'),
                                if (hasExecPeriods) ...[
                                  const SizedBox(height: 10),
                                  Text('Período(s) do executor', style: TextStyle(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: execPeriods
                                        .map((p) => Chip(
                                              label: Text('${_formatDate(p.dataInicio)} - ${_formatDate(p.dataFim)}'),
                                              backgroundColor: isDark
                                                  ? colors.primary.withValues(alpha: 0.22)
                                                  : Colors.blue[50],
                                            ))
                                        .toList(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        widget.buildTaskCard(
                          task,
                          imagens: imagens,
                          onEdit: widget.onEdit != null ? (t, {executorIdToEdit}) => widget.onEdit!(t, executorIdToEdit: executorIdToEdit ?? widget.executor.id) : null,
                          onDelete: widget.onDelete,
                          onDuplicate: widget.onDuplicate,
                          onCreateSubtask: widget.onCreateSubtask,
                          imagePageControllers: _imagePageControllers,
                          currentImageIndex: _currentImageIndex,
                          onImagePageChanged: () {
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            Expanded(
              child: SingleChildScrollView(
                child: (() {
                  final sortedTasks = [...widget.tasks]..sort((a, b) {
                    final cmpInicio = a.dataInicio.compareTo(b.dataInicio);
                    if (cmpInicio != 0) return cmpInicio;
                    return a.dataFim.compareTo(b.dataFim);
                  });
                  final task = sortedTasks.first;
                  final execPeriods = _executorExecPeriods(task);
                  final hasExecPeriods = execPeriods.isNotEmpty;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Período da tarefa', style: TextStyle(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                              const SizedBox(height: 4),
                              Text('${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}'),
                              if (hasExecPeriods) ...[
                                const SizedBox(height: 10),
                                Text('Período(s) do executor', style: TextStyle(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: execPeriods
                                      .map((p) => Chip(
                                            label: Text('${_formatDate(p.dataInicio)} - ${_formatDate(p.dataFim)}'),
                                            backgroundColor: isDark
                                                ? colors.primary.withValues(alpha: 0.22)
                                                : Colors.blue[50],
                                          ))
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      widget.buildTaskCard(
                        task,
                        imagens: _imagensPorTarefa[task.id] ?? [],
                        onEdit: widget.onEdit != null ? (t, {executorIdToEdit}) => widget.onEdit!(t, executorIdToEdit: executorIdToEdit ?? widget.executor.id) : null,
                        onDelete: widget.onDelete,
                        onDuplicate: widget.onDuplicate,
                        onCreateSubtask: widget.onCreateSubtask,
                        imagePageControllers: _imagePageControllers,
                        currentImageIndex: _currentImageIndex,
                        onImagePageChanged: () {
                          setState(() {});
                        },
                      ),
                    ],
                  );
                })(),
              ),
            ),
          // Indicadores e navegação (apenas se houver múltiplas tarefas)
          if (widget.tasks.length > 1) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Botão anterior
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _currentIndex > 0
                      ? () {
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      : null,
                ),
                // Indicadores de página
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        widget.tasks.length,
                        (index) => Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _currentIndex == index
                                ? Colors.blue
                                : Colors.grey[300],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Botão próximo
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _currentIndex < widget.tasks.length - 1
                      ? () {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      : null,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// Widget modal para exibir dados do executor
class _ExecutorDetailsModal extends StatelessWidget {
  final Executor executor;

  const _ExecutorDetailsModal({
    required this.executor,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final screenHeight = MediaQuery.of(context).size.height;
    final colors = context.tfColors;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.9,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header com avatar e nome
            Row(
              children: [
                Container(
                  width: isMobile ? 50 : 60,
                  height: isMobile ? 50 : 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.blue[400]!,
                        Colors.blue[600]!,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      executor.nome.isNotEmpty
                          ? executor.nome[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontSize: isMobile ? 20 : 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        executor.nomeCompleto ?? executor.nome,
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (executor.funcao != null) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.blue[200]!),
                          ),
                          child: Text(
                            executor.funcao!,
                            style: TextStyle(
                              fontSize: isMobile ? 11 : 12,
                              color: Colors.blue[700],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Botão de compartilhar
                IconButton(
                  icon: Icon(
                    Icons.share,
                    size: isMobile ? 20 : 22,
                    color: Colors.blue[600],
                  ),
                  onPressed: () => _shareExecutorInfo(context),
                  tooltip: 'Compartilhar informações',
                ),
              ],
            ),
            SizedBox(height: isMobile ? 12 : 16),
            // Cards de informações
            _buildInfoSection(
              context,
              'Informações Pessoais',
              [
                _buildInfoItem(
                  context,
                  Icons.badge,
                  'Matrícula',
                  executor.matricula ?? 'Não informado',
                  isMobile,
                  showCopyButton: true,
                ),
                _buildInfoItem(
                  context,
                  Icons.person,
                  'Login',
                  executor.login ?? 'Não informado',
                  isMobile,
                  showCopyButton: true,
                ),
                _buildInfoItem(
                  context,
                  Icons.phone,
                  'Telefone',
                  executor.telefone ?? 'Não informado',
                  isMobile,
                  showCopyButton: true,
                ),
                _buildInfoItem(
                  context,
                  Icons.phone_in_talk,
                  'Ramal',
                  executor.ramal ?? 'Não informado',
                  isMobile,
                  showCopyButton: true,
                ),
              ],
              isMobile,
            ),
            SizedBox(height: isMobile ? 10 : 12),
            _buildInfoSection(
              context,
              'Organizacional',
              [
                _buildInfoItem(
                  context,
                  Icons.business,
                  'Empresa',
                  executor.empresa ?? 'Não informado',
                  isMobile,
                ),
                _buildInfoItem(
                  context,
                  Icons.account_tree,
                  'Divisão',
                  executor.divisao ?? 'Não informado',
                  isMobile,
                ),
                if (executor.segmentos.isNotEmpty)
                  _buildInfoItem(
                    context,
                    Icons.category,
                    'Segmentos',
                    executor.segmentos.join(', '),
                    isMobile,
                  ),
              ],
              isMobile,
            ),
            SizedBox(height: isMobile ? 10 : 12),
            _buildInfoSection(
              context,
              'Status',
              [
                _buildInfoItem(
                  context,
                  executor.ativo ? Icons.check_circle : Icons.cancel,
                  'Status',
                  executor.ativo ? 'Ativo' : 'Inativo',
                  isMobile,
                  valueColor: executor.ativo ? Colors.green : Colors.red,
                ),
                if (executor.createdAt != null)
                  _buildInfoItem(
                    context,
                    Icons.calendar_today,
                    'Cadastrado em',
                    _formatDate(executor.createdAt!),
                    isMobile,
                  ),
                if (executor.updatedAt != null)
                  _buildInfoItem(
                    context,
                    Icons.update,
                    'Atualizado em',
                    _formatDate(executor.updatedAt!),
                    isMobile,
                  ),
              ],
              isMobile,
            ),
            SizedBox(height: isMobile ? 12 : 16),
            // Botão de fechar
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: Colors.blue[600],
                  foregroundColor: Colors.white,
                  elevation: 2,
                ),
                child: Text(
                  'Fechar',
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoSection(
    BuildContext context,
    String title,
    List<Widget> items,
    bool isMobile,
  ) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 14 : 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: isMobile ? 8 : 10),
          ...items,
        ],
      ),
    );
  }

  Widget _buildInfoItem(
    BuildContext context,
    IconData icon,
    String label,
    String value,
    bool isMobile, {
    Color? valueColor,
    bool showCopyButton = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isMobile ? 8 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 6 : 7),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              size: isMobile ? 16 : 18,
              color: Colors.blue[700],
            ),
          ),
          SizedBox(width: isMobile ? 10 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isMobile ? 11 : 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: isMobile ? 2 : 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isMobile ? 13 : 14,
                    color: valueColor ?? Colors.grey[800],
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (showCopyButton && value != 'Não informado')
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: InkWell(
                onTap: () async { await _copyToClipboard(context, value, label); },
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.copy,
                    size: isMobile ? 16 : 18,
                    color: Colors.blue[600],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _copyToClipboard(BuildContext context, String text, String label) async {
    await ClipboardHelper.copyAndNotify(
      context,
      text,
      successMessage: '$label copiado para a área de transferência',
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 2),
    );
  }

  void _shareExecutorInfo(BuildContext context) {
    final buffer = StringBuffer();
    buffer.writeln('📋 Dados do Executor\n');
    buffer.writeln('👤 Nome: ${executor.nomeCompleto ?? executor.nome}');
    if (executor.funcao != null) {
      buffer.writeln('💼 Função: ${executor.funcao}');
    }
    buffer.writeln('\n📝 Informações Pessoais:');
    if (executor.matricula != null && executor.matricula!.isNotEmpty) {
      buffer.writeln('• Matrícula: ${executor.matricula}');
    }
    if (executor.login != null && executor.login!.isNotEmpty) {
      buffer.writeln('• Login: ${executor.login}');
    }
    if (executor.telefone != null && executor.telefone!.isNotEmpty) {
      buffer.writeln('• Telefone: ${executor.telefone}');
    }
    if (executor.ramal != null && executor.ramal!.isNotEmpty) {
      buffer.writeln('• Ramal: ${executor.ramal}');
    }
    buffer.writeln('\n🏢 Organizacional:');
    if (executor.empresa != null && executor.empresa!.isNotEmpty) {
      buffer.writeln('• Empresa: ${executor.empresa}');
    }
    if (executor.divisao != null && executor.divisao!.isNotEmpty) {
      buffer.writeln('• Divisão: ${executor.divisao}');
    }
    if (executor.segmentos.isNotEmpty) {
      buffer.writeln('• Segmentos: ${executor.segmentos.join(', ')}');
    }
    buffer.writeln('\n📊 Status: ${executor.ativo ? 'Ativo' : 'Inativo'}');

    Share.share(
      buffer.toString(),
      subject: 'Dados do Executor - ${executor.nome}',
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

// Subwidget: Linha da tabela de executores (reduz rebuild e isola layout)
class _ExecutorTableRow extends StatelessWidget {
  final ExecutorTaskRow row;
  final bool hasConflict;
  final bool isHovered;
  final bool isClaro;
  final double divisaoWidth;
  final double empresaWidth;
  final double funcaoWidth;
  final double matriculaWidth;
  final double tarefasWidth;
  final double nomeWidth;
  final Widget Function(String, double, {TextAlign? textAlign, bool hasConflict}) buildCell;
  final Widget Function(int, ExecutorTaskRow, double, {bool hasConflict}) buildTasksCell;
  final Widget Function(Executor, double, {bool hasConflict}) buildExecutorNameCell;

  const _ExecutorTableRow({
    required this.row,
    required this.hasConflict,
    this.isHovered = false,
    this.isClaro = false,
    this.divisaoWidth = 100.0,
    this.empresaWidth = 100.0,
    this.funcaoWidth = 100.0,
    this.matriculaWidth = 100.0,
    this.tarefasWidth = 80.0,
    this.nomeWidth = 150.0,
    required this.buildCell,
    required this.buildTasksCell,
    required this.buildExecutorNameCell,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final executor = row.executor;
    final baseBg = isClaro
        ? (hasConflict
            ? TeamScheduleView.claroConflictRowBackground
            : (row.tasks.isNotEmpty ? colors.surface : colors.background))
        : (hasConflict
            ? colors.danger.withValues(alpha: isDark ? 0.20 : 0.12)
            : (row.tasks.isNotEmpty
                ? colors.surface
                : colors.surfaceSecondary.withValues(alpha: isDark ? 0.45 : 0.40)));
    final bg = isHovered
        ? (isClaro
            ? Color.alphaBlend(
                TFPrimitiveColors.navy800.withValues(alpha: 0.06),
                baseBg,
              )
            : (isDark
                ? const Color(0xFF1E3A5F).withValues(alpha: 0.35)
                : const Color(0xFF1E3A5F).withValues(alpha: 0.06)))
        : baseBg;

    final cellsRow = Row(
      crossAxisAlignment: isClaro
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        buildCell(executor.divisao ?? '-', divisaoWidth, hasConflict: hasConflict),
        buildCell(executor.empresa ?? '-', empresaWidth, hasConflict: hasConflict),
        buildCell(executor.funcao ?? 'EXECUTOR', funcaoWidth, hasConflict: hasConflict),
        buildCell(executor.matricula ?? '-', matriculaWidth, hasConflict: hasConflict),
        buildTasksCell(row.tasks.length, row, tarefasWidth, hasConflict: hasConflict),
        buildExecutorNameCell(executor, nomeWidth, hasConflict: hasConflict),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
          left: !isClaro && hasConflict
              ? BorderSide(color: colors.danger, width: 3)
              : BorderSide.none,
        ),
        color: bg,
      ),
      child: isClaro
          ? Stack(
              fit: StackFit.expand,
              children: [
                cellsRow,
                if (hasConflict)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 3,
                    child: IgnorePointer(
                      child: ColoredBox(color: colors.danger),
                    ),
                  ),
              ],
            )
          : cellsRow,
    );
  }
}
