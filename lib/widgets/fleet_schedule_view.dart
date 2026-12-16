import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/clipboard_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'dart:async';
import '../models/task.dart';
import '../models/frota.dart';
import '../models/tipo_atividade.dart';
import 'package:task2026/widgets/common/taskflow_calendar_marker_tooltip.dart';
import '../models/equipe.dart';
import '../models/feriado.dart';
import '../models/status.dart';
import '../services/task_service.dart';
import '../services/frota_service.dart';
import '../services/equipe_service.dart';
import '../services/tipo_atividade_service.dart';
import '../services/auth_service_simples.dart';
import '../services/feriado_service.dart';
import '../services/status_service.dart';
import '../services/segmento_service.dart';
import '../services/tab_sync_service.dart';
import '../services/conflict_service.dart';
import '../services/performance_monitor.dart';
import '../utils/responsive.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/activity_table_style.dart';
import 'common/activity_split_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FleetScheduleView extends StatefulWidget {
  final TaskService taskService;
  final FrotaService frotaService;
  final ConflictService? conflictService;
  final DateTime startDate;
  final DateTime endDate;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  /// Filtros da barra da tela Frota: regional, divisao, segmento, frota (valores separados por vírgula)
  final Map<String, String?>? fleetFilters;
  /// Callback com opções para os dropdowns da barra (regionais, divisoes, segmentos, frotas) — mesmos dados da tabela.
  final void Function(Map<String, List<String>>)? onFleetDataLoaded;
  final VoidCallback? onTasksUpdated;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;

  const FleetScheduleView({
    super.key,
    required this.taskService,
    required this.frotaService,
    this.conflictService,
    required this.startDate,
    required this.endDate,
    this.filteredTasks,
    this.fleetFilters,
    this.onFleetDataLoaded,
    this.onTasksUpdated,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
  });

  @override
  State<FleetScheduleView> createState() => _FleetScheduleViewState();
}

class FleetTaskRow {
  final Frota frota;
  final List<Task> tasks;

  FleetTaskRow({
    required this.frota,
    required this.tasks,
  });
}

class _FleetScheduleViewState extends State<FleetScheduleView> {
  List<Task> _tasks = [];
  List<Frota> _frotas = [];
  /// Frotas após filtro de perfil (antes do filtro da barra Regional/Divisão/Frota/Local)
  List<Frota> _frotasAfterProfileFilter = [];
  bool _isLoading = true;
  List<FleetTaskRow> _fleetRows = [];
  /// Dias com conflito por frota (v_conflict_por_dia_frota). Exibição em preto com letras brancas.
  Map<String, Set<DateTime>> _conflictDaysByFrota = {};
  /// Conflitos de frota do backend (v_conflict_por_dia_frota).
  Map<String, ConflictInfo>? _conflictMapFrotaFromBackend;
  /// Eventos de execução por frota (v_conflict_execution_events_frota) para tooltip com todos os locais/tarefas.
  Map<String, List<FleetExecutionEventFromBackend>>? _fleetEventsByDayFromBackend;
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _ganttVerticalScrollController = ScrollController();
  final ScrollController _ganttHorizontalScrollController = ScrollController();
  final ScrollController _ganttMonthHorizontalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final ScrollController _mobileHorizontalScrollController = ScrollController();
  final double _rowHeight = 28.0;
  static const double _kFleetFullTableWidth = 720.0;
  static const String _prefSplitWidthKey = 'fleet_split_table_width_v1';
  static const String _prefGanttFitKey = 'fleet_gantt_fit_mode_v1';
  double? _preferredTableWidth;
  bool _isDraggingSplit = false;
  String _ganttFitMode = 'standard'; // standard | fit | compact | expanded
  final ValueNotifier<int?> _hoveredRowIndex = ValueNotifier<int?>(null);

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
  bool _isSyncingGanttHorizontal = false;
  bool _showSegmentTexts = true; // agora exibe por padrão
  bool _showOnlyLocalText = true; // mostra apenas o local por padrão
  
  // Variáveis para tipos de atividade e cores
  final TipoAtividadeService _tipoAtividadeService = TipoAtividadeService();
  Map<String, TipoAtividade> _tipoAtividadeMap = {}; // Mapa de código de tipo -> TipoAtividade
  
  // Variáveis para feriados
  final FeriadoService _feriadoService = FeriadoService();
  Map<DateTime, List<Feriado>> _feriadosMap = {}; // Mapa de data -> Lista de feriados
  
  // Serviço de autenticação para obter perfil do usuário
  final AuthServiceSimples _authService = AuthServiceSimples();
  final SegmentoService _segmentoService = SegmentoService();
  /// ID do segmento "Frota" (quando usuário tem este segmento, vê todas as frotas da regional)
  String? _segmentoFrotaId;

  // Serviço de equipes para resolução de membros no filtro
  final EquipeService _equipeService = EquipeService();
  List<Equipe> _todasEquipes = [];
  
  // Serviços para modal de atividades
  final StatusService _statusService = StatusService();
  Map<String, Status> _statusMap = {}; // Mapa de código de status -> Status
  
  // Serviço de sincronização entre abas
  StreamSubscription<Map<String, dynamic>>? _tabSyncSubscription;
  
  // Subscription do Supabase Realtime
  RealtimeChannel? _realtimeChannel;
  
  // Indicador de atualização manual
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _loadSplitPreferences();
    print('🚀 FleetScheduleView: initState');
    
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

    // Sincronizar faixa de meses e corpo horizontal do Gantt no tema Claro
    _ganttHorizontalScrollController.addListener(() {
      if (!_isSyncingGanttHorizontal &&
          _ganttHorizontalScrollController.positions.length == 1 &&
          _ganttMonthHorizontalScrollController.positions.length == 1 &&
          _ganttHorizontalScrollController.position.hasContentDimensions &&
          _ganttMonthHorizontalScrollController.position.hasContentDimensions) {
        _isSyncingGanttHorizontal = true;
        try {
          final maxExtent =
              _ganttMonthHorizontalScrollController.position.maxScrollExtent;
          final target =
              _ganttHorizontalScrollController.offset.clamp(0.0, maxExtent);
          if ((_ganttMonthHorizontalScrollController.offset - target).abs() >
              0.5) {
            _ganttMonthHorizontalScrollController.jumpTo(target);
          }
        } finally {
          _isSyncingGanttHorizontal = false;
        }
      }
    });

    _ganttMonthHorizontalScrollController.addListener(() {
      if (!_isSyncingGanttHorizontal &&
          _ganttMonthHorizontalScrollController.positions.length == 1 &&
          _ganttHorizontalScrollController.positions.length == 1 &&
          _ganttMonthHorizontalScrollController.position.hasContentDimensions &&
          _ganttHorizontalScrollController.position.hasContentDimensions) {
        _isSyncingGanttHorizontal = true;
        try {
          final maxExtent =
              _ganttHorizontalScrollController.position.maxScrollExtent;
          final target =
              _ganttMonthHorizontalScrollController.offset.clamp(0.0, maxExtent);
          if ((_ganttHorizontalScrollController.offset - target).abs() > 0.5) {
            _ganttHorizontalScrollController.jumpTo(target);
          }
        } finally {
          _isSyncingGanttHorizontal = false;
        }
      }
    });
    
    // Inicializar sincronização entre abas (apenas no web)
    if (kIsWeb) {
      try {
        TabSyncService().initialize();
        _tabSyncSubscription = TabSyncService().events.listen((event) {
          final type = event['type']?.toString() ?? 'null';
          print('📡 FleetScheduleView: Evento recebido via BroadcastChannel: $type');
          
          if (type == 'task_created' || type == 'task_updated' || type == 'task_deleted' || type == 'tasks_reload') {
            // Forçar atualização e recarregar dados
            print('🔄 FleetScheduleView: Recarregando dados devido a evento de outra aba: $type');
            if (mounted) {
              _reloadWithViewRefresh(showLoading: false);
              // Notificar o callback se existir
              if (widget.onTasksUpdated != null) {
                widget.onTasksUpdated!();
              }
            }
          }
        });
        print('✅ FleetScheduleView: Sincronização entre abas inicializada');
      } catch (e) {
        print('⚠️ Erro ao inicializar sincronização entre abas: $e');
      }
    }
    
    // Inicializar Supabase Realtime para escutar mudanças na tabela tasks
    try {
      _realtimeChannel = widget.taskService.subscribeToTasks(
        onUpsert: (task) {
          print('📡 FleetScheduleView: Tarefa criada/atualizada via Supabase Realtime: ${task.id}');
          // Forçar atualização e recarregar dados
          if (mounted) {
            _reloadWithViewRefresh(showLoading: false);
            // Notificar o callback se existir
            if (widget.onTasksUpdated != null) {
              widget.onTasksUpdated!();
            }
          }
        },
        onDelete: (taskId) {
          print('📡 FleetScheduleView: Tarefa deletada via Supabase Realtime: $taskId');
          // Forçar atualização e recarregar dados
          if (mounted) {
            _reloadWithViewRefresh(showLoading: false);
            // Notificar o callback se existir
            if (widget.onTasksUpdated != null) {
              widget.onTasksUpdated!();
            }
          }
        },
      );
      print('✅ FleetScheduleView: Subscription Supabase Realtime ativada');
    } catch (e) {
      print('⚠️ Erro ao inicializar Supabase Realtime: $e');
    }
    
    _loadData();
  }

  @override
  void didUpdateWidget(FleetScheduleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate || oldWidget.endDate != widget.endDate) {
      print('🔄 Período mudou, reconstruindo dados...');
      _loadFeriados();
      _buildFleetRowsFromView();
    } else if (oldWidget.fleetFilters != widget.fleetFilters) {
      final filtered = _applyFleetFiltersToFrotas(_frotasAfterProfileFilter);
      setState(() => _frotas = filtered);
      _buildFleetRowsFromView();
    } else if (oldWidget.conflictService != widget.conflictService) {
      _loadFleetBackendConflicts();
    }
  }

  @override
  void dispose() {
    _tabSyncSubscription?.cancel();
    _realtimeChannel?.unsubscribe();
    _tableVerticalScrollController.dispose();
    _ganttVerticalScrollController.dispose();
    _ganttHorizontalScrollController.dispose();
    _ganttMonthHorizontalScrollController.dispose();
    _tableHorizontalScrollController.dispose();
    _mobileHorizontalScrollController.dispose();
    _hoveredRowIndex.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    print('📥 FleetScheduleView: Iniciando carregamento de dados...');
    setState(() {
      _isLoading = true;
    });

    try {
      // Carregar tipos de atividade primeiro
      final tiposAtividade = await _tipoAtividadeService.getAllTiposAtividade();
      _tipoAtividadeMap = {};
      for (var tipo in tiposAtividade) {
        _tipoAtividadeMap[tipo.codigo] = tipo;
      }
      print('✅ Tipos de atividade carregados: ${_tipoAtividadeMap.length}');
      
      // Carregar status
      final statuses = await _statusService.getAllStatus();
      _statusMap = {};
      for (var status in statuses) {
        _statusMap[status.codigo] = status;
      }
      // debug silenciado
      
      // Carregar feriados
      await _loadFeriados();
      
      // Carregar tarefas
      // Carregar tarefas apenas do período visível (otimização)
      PerformanceMonitor.start('FleetScheduleView.getTasksForRange');
      final tasks = widget.filteredTasks ?? await widget.taskService.getTasksForRange(
        startDate: widget.startDate,
        endDate: widget.endDate,
      );
      PerformanceMonitor.stop('FleetScheduleView.getTasksForRange');
      // debug silenciado
      
      // Carregar frotas
      final frotas = await widget.frotaService.getAllFrotas();
      print('✅ Frotas carregadas: ${frotas.length}');
      
      // Resolver ID do segmento "Frota" (usuário com este segmento vê todas as frotas da regional)
      if (_segmentoFrotaId == null) {
        final segmentos = await _segmentoService.getAllSegmentos();
        try {
          final frotaSeg = segmentos.firstWhere(
            (s) => s.segmento.toLowerCase().trim() == 'frota',
          );
          _segmentoFrotaId = frotaSeg.id;
        } catch (_) {
          // Nenhum segmento chamado "Frota" cadastrado
        }
      }
      
      // Filtrar frotas pelo perfil do usuário (se não for root)
      var frotasFiltradas = frotas;
      var usuario = _authService.currentUser;
      // Se o perfil não tem regionais (ex.: cache antigo ou sessão restaurada sem perfil), recarregar do backend
      if (usuario != null && !usuario.isRoot && usuario.regionalIds.isEmpty) {
        usuario = await _authService.refreshCurrentUser();
      }
      if (usuario != null && !usuario.isRoot) {
        print('🔒 Filtrando frotas pelo perfil do usuário...');
        print('   Regionais do perfil: ${usuario.regionalIds.length}');
        print('   Divisões do perfil: ${usuario.divisaoIds.length}');
        print('   Segmentos do perfil: ${usuario.segmentoIds.length}');
        
        final usuarioTemSegmentoFrota = _segmentoFrotaId != null &&
            usuario.segmentoIds.contains(_segmentoFrotaId);
        
        if (usuarioTemSegmentoFrota) {
          // Perfil Frota: acesso a todas as frotas da regional do perfil (sem filtrar por divisão/segmento)
          final regionalIdsLower = usuario.regionalIds.map((id) => id.toString().toLowerCase()).toSet();
          frotasFiltradas = frotas.where((frota) {
            if (frota.regionalId == null || frota.regionalId!.isEmpty) return true;
            return regionalIdsLower.contains(frota.regionalId!.toLowerCase());
          }).toList();
          print('✅ Perfil Frota: mostrando todas as frotas da(s) regional(is): ${frotasFiltradas.length} de ${frotas.length}');
        } else {
          final regionalIdsLower = usuario.regionalIds.map((id) => id.toString().toLowerCase()).toSet();
          final divisaoIdsLower = usuario.divisaoIds.map((id) => id.toString().toLowerCase()).toSet();
          final segmentoIdsLower = usuario.segmentoIds.map((id) => id.toString().toLowerCase()).toSet();
          frotasFiltradas = frotas.where((frota) {
            final temRegionalPermitida = frota.regionalId == null || frota.regionalId!.isEmpty ||
                regionalIdsLower.contains(frota.regionalId!.toLowerCase());
            final temDivisaoPermitida = frota.divisaoId == null || frota.divisaoId!.isEmpty ||
                divisaoIdsLower.contains(frota.divisaoId!.toLowerCase());
            final temSegmentoPermitido = frota.segmentoId == null || frota.segmentoId!.isEmpty ||
                segmentoIdsLower.contains(frota.segmentoId!.toLowerCase());
            return temRegionalPermitida && temDivisaoPermitida && temSegmentoPermitido;
          }).toList();
          print('✅ Frotas filtradas: ${frotasFiltradas.length} de ${frotas.length}');
        }
      } else if (usuario != null && usuario.isRoot) {
        print('👑 Usuário root: mostrando todas as frotas');
      } else {
        print('⚠️ Usuário sem perfil configurado: mostrando todas as frotas');
      }

      // Carregar equipes (estritamente autorizadas para o perfil do usuário, mesma regra da tela Equipe)
      try {
        final isRestrictedUser = usuario != null && !usuario.isRoot;
        final equipes = isRestrictedUser
            ? await _equipeService.getEquipesPorPerfilUsuario(
                regionalIds: usuario.regionalIds,
                divisaoIds: usuario.divisaoIds,
                segmentoIds: usuario.segmentoIds,
              )
            : await _equipeService.getEquipesAtivas();
        _todasEquipes = equipes;
      } catch (e) {
        print('Erro ao carregar equipes na tela de frota: $e');
        _todasEquipes = [];
      }

      _frotasAfterProfileFilter = frotasFiltradas;
      final frotasComFiltroBarra = _applyFleetFiltersToFrotas(frotasFiltradas);
      
      setState(() {
        _tasks = tasks;
        _frotas = frotasComFiltroBarra;
      });
      _notifyFleetFilterOptions(frotasFiltradas, tasks);
      await _buildFleetRowsFromView();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar dados: $e');
      print('📚 StackTrace: $stackTrace');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadFeriados() async {
    try {
      final allLocalIds = _tasks.expand((t) => t.localIds).toSet().toList();
      final feriadosMap = await _feriadoService.getFeriadosMapByDateRangeAndLocais(
        widget.startDate,
        widget.endDate,
        allLocalIds,
      );
      setState(() {
        _feriadosMap = feriadosMap;
      });
      print('✅ Feriados carregados: ${_feriadosMap.length}');
    } catch (e) {
      print('⚠️ Erro ao carregar feriados: $e');
    }
  }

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
  
  bool _isFeriadoForTaskRow(DateTime date, FleetTaskRow row) {
    return _getHolidayColorForTaskRow(date, row) != null;
  }

  Color? _getHolidayColorForTaskRow(DateTime date, FleetTaskRow row) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriadosNoDia = _feriadosMap[n]!;
    if (feriadosNoDia.isEmpty) return null;
    
    final rowLocalIds = row.tasks.expand((t) => t.localIds).toSet();
    if (rowLocalIds.isEmpty) return null;
    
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

  String? _getGlobalHolidayTooltip(DateTime date) {
    final n = DateTime(date.year, date.month, date.day);
    if (!_feriadosMap.containsKey(n)) return null;
    final feriados = _feriadosMap[n]!;
    if (feriados.isEmpty) return null;
    return feriados.map((f) => '${f.tipo}: ${f.descricao}').join('\n');
  }

  /// Aplica filtros da barra da tela Frota (Regional, Divisão, Segmento, Frota, Propriedade, Tipo, Local não aplicado aqui).
  List<Frota> _applyFleetFiltersToFrotas(List<Frota> frotas) {
    final filters = widget.fleetFilters;
    if (filters == null || filters.isEmpty) return frotas;
    Set<String>? regionalSet;
    Set<String>? divisaoSet;
    Set<String>? segmentoSet;
    Set<String>? frotaSet;
    Set<String>? propriedadeSet;
    Set<String>? tipoSet;
    if (filters['regional'] != null && filters['regional']!.trim().isNotEmpty) {
      regionalSet = filters['regional']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['divisao'] != null && filters['divisao']!.trim().isNotEmpty) {
      divisaoSet = filters['divisao']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['segmento'] != null && filters['segmento']!.trim().isNotEmpty) {
      segmentoSet = filters['segmento']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['frota'] != null && filters['frota']!.trim().isNotEmpty) {
      frotaSet = filters['frota']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['propriedade'] != null && filters['propriedade']!.trim().isNotEmpty) {
      propriedadeSet = filters['propriedade']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['tipo'] != null && filters['tipo']!.trim().isNotEmpty) {
      tipoSet = filters['tipo']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (regionalSet == null && divisaoSet == null && segmentoSet == null && frotaSet == null && propriedadeSet == null && tipoSet == null) return frotas;
    return frotas.where((f) {
      if (regionalSet != null) {
        final r = (f.regional ?? '').trim().toLowerCase();
        if (r.isEmpty || !regionalSet.contains(r)) return false;
      }
      if (divisaoSet != null) {
        final d = (f.divisao ?? '').trim().toLowerCase();
        if (d.isEmpty || !divisaoSet.contains(d)) return false;
      }
      if (segmentoSet != null) {
        final s = (f.segmento ?? '').trim().toLowerCase();
        if (s.isEmpty || !segmentoSet.contains(s)) return false;
      }
      if (propriedadeSet != null) {
        final p = Frota.getPropriedadeLabel(f.propriedade).toLowerCase();
        final rawP = f.propriedade.toLowerCase();
        if (!propriedadeSet.contains(p) && !propriedadeSet.contains(rawP)) return false;
      }
      if (tipoSet != null) {
        final t = _getTipoVeiculoLabel(f.tipoVeiculo).toLowerCase();
        final rawT = f.tipoVeiculo.toLowerCase();
        if (!tipoSet.contains(t) && !tipoSet.contains(rawT)) return false;
      }
      if (frotaSet != null) {
        final nome = (f.nome).trim().toLowerCase();
        final placa = (f.placa).trim().toLowerCase();
        final match = frotaSet.any((x) => nome == x || placa == x || nome.contains(x) || placa.contains(x));
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  /// Notifica as opções dos filtros da frota (mesmos dados da tabela) para a barra de filtros.
  void _notifyFleetFilterOptions(List<Frota> frotas, List<Task> tasks) {
    widget.onFleetDataLoaded?.call(_buildFleetFilterOptions(frotas, tasks));
  }

  /// Constrói o mapa de opções: regionals, divisoes, segmentos, frotas, propriedades, tipos, equipes, executores, coordenadores.
  Map<String, List<String>> _buildFleetFilterOptions(List<Frota> frotas, List<Task> tasks) {
    final regionais = <String>{};
    final divisoes = <String>{};
    final segmentos = <String>{};
    final frotasNomes = <String>{};
    final propriedades = <String>{};
    final tipos = <String>{};
    final equipes = <String>{};
    final executores = <String>{};
    final coordenadores = <String>{};

    for (final f in frotas) {
      final r = (f.regional ?? '').trim();
      if (r.isNotEmpty) regionais.add(r);
      final d = (f.divisao ?? '').trim();
      if (d.isNotEmpty) divisoes.add(d);
      final s = (f.segmento ?? '').trim();
      if (s.isNotEmpty) segmentos.add(s);
      final nome = f.nome.trim();
      final placa = (f.placa).trim();
      frotasNomes.add(placa.isNotEmpty ? '$nome - $placa' : nome);
      propriedades.add(Frota.getPropriedadeLabel(f.propriedade));
      tipos.add(_getTipoVeiculoLabel(f.tipoVeiculo));
    }

    // Equipes: estritamente as autorizadas para o perfil do usuário (mesmo padrão do TeamSchedule)
    for (final eq in _todasEquipes) {
      final eqName = eq.nome.trim();
      if (eqName.isNotEmpty) equipes.add(eqName);
    }

    for (final t in tasks) {
      if (t.coordenador.trim().isNotEmpty) {
        for (final c in t.coordenador.split(',')) {
          final trimmed = c.trim();
          if (trimmed.isNotEmpty) coordenadores.add(trimmed);
        }
      }
      for (final eq in t.equipes) {
        final trimmed = eq.trim();
        if (trimmed.isNotEmpty) equipes.add(trimmed);
      }
      if (t.executor.trim().isNotEmpty) {
        for (final ex in t.executor.split(',')) {
          final trimmed = ex.trim();
          if (trimmed.isNotEmpty) executores.add(trimmed);
        }
      }
      for (final ex in t.executores) {
        final trimmed = ex.trim();
        if (trimmed.isNotEmpty) executores.add(trimmed);
      }
    }

    List<String> sortList(Set<String> s) {
      final list = s.toList();
      list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return list;
    }

    return {
      'regionals': sortList(regionais),
      'divisoes': sortList(divisoes),
      'segmentos': sortList(segmentos),
      'frotas': sortList(frotasNomes),
      'propriedades': sortList(propriedades),
      'tipos': sortList(tipos),
      'equipes': sortList(equipes),
      'executores': sortList(executores),
      'coordenadores': sortList(coordenadores),
    };
  }

  /// Filtra as linhas de frota e suas atividades com base nos filtros de atividades (Equipe, Executor, Coordenador).
  List<FleetTaskRow> _applyActivityFiltersToFleetRows(List<FleetTaskRow> rows) {
    final filters = widget.fleetFilters;
    if (filters == null || filters.isEmpty) return rows;

    Set<String>? equipeSet;
    Set<String>? executorSet;
    Set<String>? coordenadorSet;

    if (filters['equipe'] != null && filters['equipe']!.trim().isNotEmpty) {
      equipeSet = filters['equipe']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['executor'] != null && filters['executor']!.trim().isNotEmpty) {
      executorSet = filters['executor']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }
    if (filters['coordenador'] != null && filters['coordenador']!.trim().isNotEmpty) {
      coordenadorSet = filters['coordenador']!.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    }

    if (equipeSet == null && executorSet == null && coordenadorSet == null) {
      return rows;
    }

    // Obter os IDs e Nomes dos executores membros das equipes selecionadas e IDs/Nomes das equipes selecionadas
    Set<String>? selectedEquipeExecutorIds;
    Set<String>? selectedEquipeExecutorNomes;
    Set<String>? selectedEquipeIds;
    Set<String>? selectedEquipeNomes;
    if (equipeSet != null && !equipeSet.contains('todos')) {
      selectedEquipeExecutorIds = {};
      selectedEquipeExecutorNomes = {};
      selectedEquipeIds = {};
      selectedEquipeNomes = {};
      for (final eq in _todasEquipes) {
        final eqId = eq.id.trim().toLowerCase();
        final eqNome = eq.nome.trim().toLowerCase();
        if (equipeSet.contains(eqId) ||
            equipeSet.contains(eqNome) ||
            equipeSet.any((sel) => eqNome == sel || eqNome.contains(sel) || sel.contains(eqNome))) {
          selectedEquipeIds.add(eqId);
          selectedEquipeNomes.add(eqNome);
          for (final ee in eq.executores) {
            final execId = ee.executorId.trim().toLowerCase();
            if (execId.isNotEmpty) {
              selectedEquipeExecutorIds.add(execId);
            }
            final execNome = ee.executorNome.trim().toLowerCase();
            if (execNome.isNotEmpty) {
              selectedEquipeExecutorNomes.add(execNome);
            }
          }
        }
      }
    }

    final activeEquipeSet = equipeSet;
    final activeSelectedEquipeIds = selectedEquipeIds;
    final activeSelectedEquipeNomes = selectedEquipeNomes;
    final activeSelectedExecIds = selectedEquipeExecutorIds;
    final activeSelectedExecNomes = selectedEquipeExecutorNomes;

    return rows.map((row) {
      final matchingTasks = row.tasks.where((t) {
        if (coordenadorSet != null) {
          final coord = t.coordenador.trim().toLowerCase();
          if (coord.isEmpty) return false;
          final matchesCoord = coordenadorSet.any((sel) =>
              coord == sel || coord.contains(sel) || sel.contains(coord));
          if (!matchesCoord) return false;
        }

        if (activeEquipeSet != null && !activeEquipeSet.contains('todos')) {
          // 1. Associação direta à equipe (por ID ou nome)
          final matchesDirectEquipe = (activeSelectedEquipeIds != null && t.equipeIds.any((id) => activeSelectedEquipeIds.contains(id.trim().toLowerCase()))) ||
              t.equipes.any((eq) {
                final eqLower = eq.trim().toLowerCase();
                return activeEquipeSet.contains(eqLower) ||
                    (activeSelectedEquipeNomes != null && activeSelectedEquipeNomes.contains(eqLower)) ||
                    activeEquipeSet.any((sel) => eqLower == sel || eqLower.contains(sel) || sel.contains(eqLower));
              });

          // 2. Associação indireta: qualquer executor da tarefa pertence à equipe selecionada (mesma semântica da tela Equipe)
          final matchesTeamMember = (activeSelectedExecIds != null && (
              t.executorIds.any((id) => activeSelectedExecIds.contains(id.trim().toLowerCase())) ||
              t.executorPeriods.any((ep) => activeSelectedExecIds.contains(ep.executorId.trim().toLowerCase()))
          )) || (activeSelectedExecNomes != null && activeSelectedExecNomes.isNotEmpty && (
              t.executores.any((ex) => activeSelectedExecNomes.contains(ex.trim().toLowerCase())) ||
              (t.executor.isNotEmpty && activeSelectedExecNomes.any((en) => t.executor.toLowerCase().contains(en)))
          ));

          if (!matchesDirectEquipe && !matchesTeamMember) return false;
        }

        if (executorSet != null) {
          final execs = <String>[];
          if (t.executor.trim().isNotEmpty) {
            execs.addAll(t.executor.split(',').map((e) => e.trim().toLowerCase()));
          }
          execs.addAll(t.executores.map((e) => e.trim().toLowerCase()));
          final matchesExec = executorSet.any((sel) =>
              execs.any((ex) => ex == sel || ex.contains(sel) || sel.contains(ex)));
          if (!matchesExec) return false;
        }

        return true;
      }).toList();

      if (matchingTasks.isEmpty) return null;

      return FleetTaskRow(frota: row.frota, tasks: matchingTasks);
    }).whereType<FleetTaskRow>().toList();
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
    
    print('🔄 FleetScheduleView: Recarregando dados...');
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
      
      // Recarregar todos os dados (view normal já está atualizada automaticamente)
      await _loadData();
      
      print('✅ FleetScheduleView: Dados recarregados com sucesso');
    } catch (e, stackTrace) {
      print('❌ FleetScheduleView: Erro ao recarregar dados: $e');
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

  /// Carrega conflitos de frota do backend (v_conflict_por_dia_frota).
  Future<void> _loadFleetBackendConflicts() async {
    final cs = widget.conflictService;
    if (cs == null) {
      if (_conflictMapFrotaFromBackend != null) {
        setState(() {
          _conflictMapFrotaFromBackend = null;
          _fleetEventsByDayFromBackend = null;
          _conflictDaysByFrota = {};
        });
      }
      return;
    }
    final ok = await cs.isFleetConflictBackendAvailable();
    if (!ok) {
      if (_conflictMapFrotaFromBackend != null) {
        setState(() {
          _conflictMapFrotaFromBackend = null;
          _fleetEventsByDayFromBackend = null;
          _conflictDaysByFrota = {};
        });
      }
      return;
    }
    final start = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final end = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
    
    // Otimização: Filtrar por frotas visíveis
    final frotaIds = _frotas.map((f) => f.id).toList();
    
    final map = await cs.getFleetConflictsForRange(start, end, frotaIds: frotaIds);
    final events = await cs.getFleetExecutionEventsForRange(start, end, frotaIds: frotaIds);
    if (!mounted) return;
    final conflictDaysByFrota = <String, Set<DateTime>>{};
    for (final entry in map.entries) {
      if (!entry.value.hasConflict) continue;
      final key = entry.key;
      final idx = key.lastIndexOf('_');
      if (idx <= 0) continue;
      final frotaId = key.substring(0, idx);
      final dayStr = key.substring(idx + 1);
      DateTime? day;
      try {
        day = DateTime.parse(dayStr);
      } catch (_) {
        continue;
      }
      final dayKey = DateTime(day.year, day.month, day.day);
      conflictDaysByFrota.putIfAbsent(frotaId, () => <DateTime>{}).add(dayKey);
    }
    setState(() {
      _conflictMapFrotaFromBackend = map;
      _fleetEventsByDayFromBackend = events;
      _conflictDaysByFrota = conflictDaysByFrota;
    });
  }

  /// Constrói linhas a partir da view v_execucoes_dia_frota (exclui CANC e REPR).
  /// Conflitos de frota vêm de v_conflict_por_dia_frota (carregados em _loadFleetBackendConflicts).
  Future<void> _buildFleetRowsFromView() async {
    if (_frotas.isEmpty) {
      setState(() => _fleetRows = []);
      return;
    }
    final frotaIds = _frotas.map((e) => e.id).toList();
    try {
      final rows = await widget.taskService.getExecucoesDiaFrota(
        frotaIds: frotaIds,
        startDate: widget.startDate,
        endDate: widget.endDate,
      );
      if (!mounted) return;
      final byFrota = <String, List<Map<String, dynamic>>>{};
      for (final r in rows) {
        final fid = r['frota_id']?.toString() ?? '';
        if (fid.isEmpty) continue;
        byFrota.putIfAbsent(fid, () => []).add(r);
      }
      // Mapa task_id -> Task completa (tabela tasks) para enriquecer executor, datas, etc.
      final taskFromDb = <String, Task>{};
      for (final t in _tasks) {
        taskFromDb[t.id] = t;
      }
      final fleetRows = <FleetTaskRow>[];
      final sortedFrotas = _getSortedFrotas();
      for (final frota in sortedFrotas) {
        final list = byFrota[frota.id] ?? [];
        final tasksById = <String, Task>{};
        final taskDaysByTipo = <String, Map<String, List<DateTime>>>{};
        for (final r in list) {
          final taskId = r['task_id']?.toString() ?? '';
          if (taskId.isEmpty) continue;
          final dayStr = r['day']?.toString();
          if (dayStr == null) continue;
          final day = DateTime.parse(dayStr);
          final tipoPeriodo = (r['tipo_periodo']?.toString() ?? 'EXECUCAO').toUpperCase();
          final locName = (r['local_nome'] ?? r['local'] ?? r['loc'] ?? '').toString();
          final locKey = (r['loc_key'] ?? '').toString();
          final locs = locName.isNotEmpty ? locName.split(RegExp(r'\s*\|\s*')).where((e) => e.isNotEmpty).toList() : <String>[];
          final locIds = locKey.isNotEmpty ? locKey.split('|').where((e) => e.isNotEmpty).toList() : <String>[];
          final taskStatus = r['task_status']?.toString() ?? '';
          final taskTipo = r['task_tipo']?.toString() ?? '';
          final taskLabel = (r['task_tarefa'] ?? r['task_tipo'] ?? '').toString();
          taskDaysByTipo.putIfAbsent(taskId, () => {});
          taskDaysByTipo[taskId]!.putIfAbsent(tipoPeriodo, () => []).add(day);
          final fullTask = taskFromDb[taskId];
          tasksById.putIfAbsent(
            taskId,
            () => Task(
              id: taskId,
              status: taskStatus,
              statusNome: fullTask?.statusNome ?? '',
              regional: fullTask?.regional ?? '',
              divisao: fullTask?.divisao ?? '',
              locais: locs.isNotEmpty ? locs : (fullTask?.locais ?? []),
              segmento: fullTask?.segmento ?? '',
              equipes: fullTask?.equipes ?? const [],
              tipo: taskTipo,
              tarefa: taskLabel,
              executores: fullTask?.executores ?? const [],
              executor: fullTask?.executor ?? '',
              frota: frota.nome + (frota.placa.isNotEmpty ? ' - ${frota.placa}' : ''),
              coordenador: fullTask?.coordenador ?? '',
              si: fullTask?.si ?? '',
              dataInicio: fullTask?.dataInicio ?? day,
              dataFim: fullTask?.dataFim ?? day,
              ganttSegments: const [],
              executorPeriods: fullTask?.executorPeriods ?? const [],
              frotaPeriods: const [],
              precisaSi: fullTask?.precisaSi ?? false,
              executorIds: fullTask?.executorIds ?? const [],
              equipeIds: fullTask?.equipeIds ?? const [],
              frotaIds: const [],
              localIds: locIds.isNotEmpty ? locIds : (fullTask?.localIds ?? []),
            ),
          );
        }
        // Montar segmentos do Gantt a partir dos dias (agrupados por tipo_periodo)
        for (final entry in tasksById.entries.toList()) {
          final taskId = entry.key;
          final task = entry.value;
          final daysByTipo = taskDaysByTipo[taskId] ?? {};
          if (daysByTipo.isEmpty) continue;
          final segments = <GanttSegment>[];
          DateTime? minStart;
          DateTime? maxEnd;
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
                segments.add(GanttSegment(dataInicio: segStart, dataFim: segEnd, label: '', tipo: 'ADM', tipoPeriodo: tipoPeriodo));
                if (minStart == null || segStart.isBefore(minStart)) minStart = segStart;
                if (maxEnd == null || segEnd.isAfter(maxEnd)) maxEnd = segEnd;
                segStart = dDate;
                segEnd = dDate;
              }
            }
            if (segStart != null) {
              segments.add(GanttSegment(dataInicio: segStart, dataFim: segEnd ?? segStart, label: '', tipo: 'ADM', tipoPeriodo: tipoPeriodo));
              if (minStart == null || segStart.isBefore(minStart)) minStart = segStart;
              if (maxEnd == null || (segEnd ?? segStart).isAfter(maxEnd)) maxEnd = segEnd ?? segStart;
            }
          }
          if (segments.isNotEmpty && minStart != null && maxEnd != null) {
            tasksById[taskId] = task.copyWith(ganttSegments: segments, dataInicio: minStart, dataFim: maxEnd);
          }
        }
        fleetRows.add(FleetTaskRow(frota: frota, tasks: tasksById.values.toList()));
      }
      if (!mounted) return;
      final filteredRows = _applyActivityFiltersToFleetRows(fleetRows);
      setState(() => _fleetRows = filteredRows);
      await _loadFleetBackendConflicts();
      print('✅ FleetScheduleView: Dados via view v_execucoes_dia_frota: ${filteredRows.length} frotas');
    } catch (e, st) {
      print('⚠️ FleetScheduleView: View indisponível, usando fallback: $e');
      print(st);
      setState(() => _conflictDaysByFrota = {});
      _buildFleetRows();
      await _loadFleetBackendConflicts();
    }
  }

  void _buildFleetRows() {
    print('🔨 _buildFleetRows: Iniciando construção (fallback)');
    print('   Período: ${widget.startDate} a ${widget.endDate}');
    
    // Criar mapa de frotas por nome e placa
    final frotaByNome = <String, Frota>{};
    final frotaByPlaca = <String, Frota>{};
    
    for (var frota in _frotas) {
      if (frota.nome.isNotEmpty) {
        frotaByNome[frota.nome.toUpperCase()] = frota;
      }
      if (frota.placa.isNotEmpty) {
        frotaByPlaca[frota.placa.toUpperCase()] = frota;
      }
    }
    
    // Criar mapa de frota -> lista de tarefas
    final fleetTasksMap = <String, List<Task>>{};
    for (var frota in _frotas) {
      fleetTasksMap[frota.id] = [];
    }
    
    final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);

    // Desconsiderar CANC (cancelados) e REPR (reprogramados)
    const statusExcluidos = ['CANC', 'REPR'];
    final tasksFiltradas = _tasks.where((t) {
      final s = (t.status).toUpperCase().trim();
      return s.isEmpty || !statusExcluidos.contains(s);
    }).toList();

    // Processar tarefas e vincular às frotas
    for (var task in tasksFiltradas) {
      // Verificar se a tarefa tem segmentos no período selecionado
      bool hasSegmentInPeriod = false;
      for (var segment in task.ganttSegments) {
        final startDate = DateTime(segment.dataInicio.year, segment.dataInicio.month, segment.dataInicio.day);
        final endDate = DateTime(segment.dataFim.year, segment.dataFim.month, segment.dataFim.day);
        
        if (!(startDate.isAfter(periodEnd) || endDate.isBefore(periodStart))) {
          hasSegmentInPeriod = true;
          break;
        }
      }
      
      if (!hasSegmentInPeriod && task.ganttSegments.isEmpty) {
        if (task.dataInicio.isAfter(periodEnd) || task.dataFim.isBefore(periodStart)) {
          continue;
        }
      }
      
      // Coletar frotas vinculadas
      final frotasVinculadas = <Frota>{};
      
      // Verificar campo frota da tarefa
      if (task.frota.isNotEmpty && task.frota != '-N/A-') {
        // Tentar encontrar por nome
        final frotaNome = task.frota.toUpperCase();
        var frota = frotaByNome[frotaNome];
        
        // Se não encontrou por nome, tentar extrair placa (formato: "Nome - Placa")
        if (frota == null && task.frota.contains(' - ')) {
          final parts = task.frota.split(' - ');
          if (parts.length >= 2) {
            final placa = parts[1].trim().toUpperCase();
            frota = frotaByPlaca[placa];
          }
        }
        
        // Se ainda não encontrou, tentar buscar por placa diretamente
        frota ??= frotaByPlaca[frotaNome];
        
        if (frota != null) {
          frotasVinculadas.add(frota);
        }
      }
      
      // Adicionar tarefa às frotas
      for (var frota in frotasVinculadas) {
        if (!fleetTasksMap.containsKey(frota.id)) {
          fleetTasksMap[frota.id] = [];
        }
        fleetTasksMap[frota.id]!.add(task);
      }
    }

    // Criar lista ordenada
    final fleetRows = <FleetTaskRow>[];
    final sortedFrotas = _getSortedFrotas();
    
    for (var frota in sortedFrotas) {
      final tasks = fleetTasksMap[frota.id] ?? [];
      fleetRows.add(FleetTaskRow(
        frota: frota,
        tasks: tasks,
      ));
    }

    final filteredRows = _applyActivityFiltersToFleetRows(fleetRows);
    print('✅ Dados construídos: ${filteredRows.length} frotas');
    setState(() {
      _fleetRows = filteredRows;
      _conflictDaysByFrota = {};
    });
  }

  /// Verifica se o segmento cobre o dia (mesma lógica da tela de equipes).
  bool _overlapsDay(DateTime segStart, DateTime segEnd, DateTime dayStart, DateTime dayEnd) {
    final s = DateTime(segStart.year, segStart.month, segStart.day);
    final e = DateTime(segEnd.year, segEnd.month, segEnd.day);
    return s.isBefore(dayEnd) && e.isAfter(dayStart);
  }

  /// Chave de local para comparar conflitos (múltiplos locais no mesmo dia = conflito).
  String _taskLocationKey(Task task) {
    if (task.localIds.isNotEmpty) {
      return task.localIds.join('|');
    }
    if (task.locais.isNotEmpty) {
      return task.locais.join('|');
    }
    return '';
  }

  /// Conflito em um dia para uma frota: view sinalizou ou múltiplos locais distintos (EXECUÇÃO).
  bool _hasConflictOnDayForFrota(DateTime day, String frotaId) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    bool backendConflict = false;
    final conflicts = _conflictDaysByFrota[frotaId];
    if (conflicts != null && conflicts.contains(dayStart)) {
      backendConflict = true;
    }

    FleetTaskRow? row;
    for (final r in _fleetRows) {
      if (r.frota.id == frotaId) {
        row = r;
        break;
      }
    }
    if (row == null || row.tasks.isEmpty) return backendConflict;

    final Set<String> locationsWithSegmentsOnDay = {};
    for (final task in row.tasks) {
      if (task.status.toUpperCase().trim() == 'CANC' || task.status.toUpperCase().trim() == 'REPR') {
        continue;
      }
      bool taskHasExecSegmentOnDay = false;
      
      // Se não há segmentos específicos, olhar para a data da tarefa
      if (task.ganttSegments.isEmpty) {
        if (_overlapsDay(task.dataInicio, task.dataFim, dayStart, dayEnd)) {
          taskHasExecSegmentOnDay = true;
        }
      } else {
        for (final segment in task.ganttSegments) {
          if (segment.tipoPeriodo.toUpperCase() != 'EXECUCAO') continue;
          if (_overlapsDay(segment.dataInicio, segment.dataFim, dayStart, dayEnd)) {
            taskHasExecSegmentOnDay = true;
            break;
          }
        }
      }
      
      if (taskHasExecSegmentOnDay) {
        final locKey = _taskLocationKey(task);
        locationsWithSegmentsOnDay.add(locKey.isNotEmpty ? locKey : 'task-${task.id}');
      }
    }
    final localConflict = locationsWithSegmentsOnDay.length > 1;

    return backendConflict || localConflict;
  }

  /// Se a frota tem conflito em algum dia do período.
  bool _hasConflictForFrota(String frotaId) {
    final days = _getDaysInPeriod();
    for (final day in days) {
      if (_hasConflictOnDayForFrota(day, frotaId)) return true;
    }
    return false;
  }

  /// Mensagem do tooltip de conflito de frota para um segmento: TODOS os locais/tarefas (eventos), igual ao conflito de executores.
  String _getFleetConflictTooltipMessage(String frotaId, List<DateTime> conflictDays) {
    if (conflictDays.isEmpty) {
      return 'Conflito de frota: mesma frota em mais de um local nestes dias.';
    }
    final lines = <String>['Conflito de frota (dias em preto): mesma frota alocada em mais de um local nestes dias.', ''];
    final added = <String>{};
    // Usar eventos (v_conflict_execution_events_frota) para listar TODOS os locais e tarefas, como no conflito de executores
    if (_fleetEventsByDayFromBackend != null) {
      for (final day in conflictDays) {
        final dayStr = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
        final events = _fleetEventsByDayFromBackend![dayStr];
        if (events != null) {
          for (final e in events) {
            if (e.frotaId != frotaId || e.description.isEmpty) continue;
            if (added.add(e.description)) {
              lines.add('• ${e.description}');
            }
          }
        }
      }
    }
    // Fallback: descriptions do resumo (v_conflict_por_dia_frota)
    if (lines.length <= 2 && _conflictMapFrotaFromBackend != null) {
      for (final day in conflictDays) {
        final dayKey = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
        final info = _conflictMapFrotaFromBackend!['${frotaId}_$dayKey'];
        if (info != null && info.descriptions.isNotEmpty) {
          for (final d in info.descriptions) {
            if (d.trim().isNotEmpty && added.add(d)) {
              lines.add('• $d');
            }
          }
        }
      }
    }
    if (lines.length <= 2) return lines.first;
    return lines.join('\n');
  }

  List<Frota> _getSortedFrotas() {
    final sorted = List<Frota>.from(_frotas);
    sorted.sort((a, b) {
      // Primeiro: ordenar por tipo de veículo
      final tipoA = a.tipoVeiculo.toUpperCase();
      final tipoB = b.tipoVeiculo.toUpperCase();
      
      if (tipoA != tipoB) {
        return tipoA.compareTo(tipoB);
      }
      
      // Se o tipo for o mesmo, ordenar alfabeticamente pelo nome
      final nomeA = a.nome.toUpperCase();
      final nomeB = b.nome.toUpperCase();
      return nomeA.compareTo(nomeB);
    });
    return sorted;
  }

  List<DateTime> _getDaysInPeriod() {
    final days = <DateTime>[];
    var currentDate = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
    final endDate = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
    
    while (currentDate.isBefore(endDate) || currentDate.isAtSameMomentAs(endDate)) {
      days.add(currentDate);
      currentDate = currentDate.add(const Duration(days: 1));
    }
    
    return days;
  }

  double _getDayOffset(DateTime date, List<DateTime> days, double dayWidth) {
    final dateKey = DateTime(date.year, date.month, date.day);
    final index = days.indexWhere((d) => 
      d.year == dateKey.year && 
      d.month == dateKey.month && 
      d.day == dateKey.day
    );
    
    if (index == -1) {
      return 0;
    }
    
    return index * dayWidth;
  }

  double _getTodayOffset(List<DateTime> days, double dayWidth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final index = days.indexWhere((d) => 
      d.year == today.year && 
      d.month == today.month && 
      d.day == today.day
    );
    return index >= 0 ? index * dayWidth : -1.0;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    
    if (_isLoading) {
      return const Center(child: TFLoading(message: 'Carregando frota...'));
    }
    
    final days = _getDaysInPeriod();
    
    if (isMobile || isTablet) {
      return _buildMobileTabletView(days);
    } else {
      return _buildCombinedView(days);
    }
  }

  Widget _buildMobileTabletView(List<DateTime> days) {
    if (FleetScheduleLightPresentation.isClaroTheme(context)) {
      return _buildClaroMobileTabletView(days);
    }

    final screenHeight = MediaQuery.of(context).size.height;
    final minDayWidth = 30.0;
    final calculatedHeight = (screenHeight * 0.6).clamp(200.0, screenHeight * 0.9);
    // Largura da tabela: REGIONAL(100) + DIVISÃO(100) + PROPRIEDADE(95) + TIPO(100) + PLACA(95) + TAREFAS(80) + NOME(150) = 720px
    // Adicionar margem para garantir que todas as colunas sejam visíveis
    final tableWidth = 740.0;
    
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            width: tableWidth + (days.length * minDayWidth),
            height: calculatedHeight,
            child: Row(
              children: [
                SizedBox(
                  width: tableWidth,
                  child: _buildFleetTable(),
                ),
                SizedBox(
                  width: days.length * minDayWidth,
                  child: _buildGanttView(days, minDayWidth),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaroMobileTabletView(List<DateTime> days) {
    final colors = context.tfColors;
    final columnWidths = FleetScheduleLightPresentation.columnWidths(
      context,
      isCompact: true,
    );
    final tableWidth = columnWidths.total;
    final screenHeight = MediaQuery.of(context).size.height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBoundedHeight =
            constraints.maxHeight.isFinite && constraints.maxHeight > 0;
        final effectiveHeight = hasBoundedHeight
            ? constraints.maxHeight
            : (screenHeight * 0.6).clamp(200.0, screenHeight * 0.9);

        return Container(
          height: effectiveHeight,
          color: colors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FleetScheduleCompactToolbar(
                fleetCount: _fleetRows.length,
                ganttFitMode: _ganttFitMode,
                isRefreshing: _isRefreshing,
                showOnlyLocalText: _showOnlyLocalText,
                showSegmentTexts: _showSegmentTexts,
                onSelectFitMode: _setGanttFitMode,
                onRefresh: _manualRefresh,
                onToggleOnlyLocalText: () {
                  setState(() {
                    _showOnlyLocalText = !_showOnlyLocalText;
                  });
                },
                onToggleSegmentTexts: () {
                  setState(() {
                    _showSegmentTexts = !_showSegmentTexts;
                  });
                },
              ),
              Expanded(
                child: _fleetRows.isEmpty
                    ? const FleetScheduleEmptyState()
                    : LayoutBuilder(
                        builder: (context, bodyConstraints) {
                          final bodyHeight = bodyConstraints.maxHeight.isFinite &&
                                  bodyConstraints.maxHeight > 0
                              ? bodyConstraints.maxHeight
                              : (effectiveHeight - 44.0)
                                  .clamp(120.0, effectiveHeight);
                          final viewportWidth =
                              bodyConstraints.maxWidth.isFinite &&
                                      bodyConstraints.maxWidth > 0
                                  ? bodyConstraints.maxWidth
                                  : MediaQuery.of(context).size.width;
                          final dayWidth =
                              FleetScheduleLightPresentation.compactDayWidth(
                            context,
                            fitMode: _ganttFitMode,
                            daysCount: days.length,
                            viewportWidth: viewportWidth,
                          );
                          final ganttWidth =
                              (days.isEmpty ? 1 : days.length) * dayWidth;

                          return Scrollbar(
                            controller: _mobileHorizontalScrollController,
                            thumbVisibility: true,
                            thickness: 8,
                            radius: const Radius.circular(4),
                            child: SingleChildScrollView(
                              key: FleetScheduleLightPresentation
                                  .mainHorizontalScrollKey,
                              controller: _mobileHorizontalScrollController,
                              scrollDirection: Axis.horizontal,
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: SizedBox(
                                width: tableWidth + ganttWidth,
                                height: bodyHeight,
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: tableWidth,
                                      height: bodyHeight,
                                      child: _buildFleetTable(
                                        showCompactTopSpacer: true,
                                      ),
                                    ),
                                    SizedBox(
                                      width: ganttWidth,
                                      height: bodyHeight,
                                      child: _buildGanttView(
                                        days,
                                        dayWidth,
                                        showCommandsInMonthBar: false,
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
    final isClaro = FleetScheduleLightPresentation.isClaroTheme(context);
    final safeDaysCount = days.isEmpty ? 1 : days.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        const dividerW = 6.0;
        final available = (constraints.maxWidth - dividerW).clamp(400.0, 10000.0);
        final tableWidth = ActivitySplitLayout.resolve(
          available: available,
          fullTable: _kFleetFullTableWidth,
          preferred: _preferredTableWidth,
        );
        final ganttWidth = (available - tableWidth).clamp(ActivitySplitLayout.minGantt, available);
        final fitDayWidth = ((ganttWidth - 8) / safeDaysCount).clamp(16.0, 100.0);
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
            calculatedDayWidth = ((ganttWidth - 16) / safeDaysCount).clamp(22.0, 100.0);
        }

        final rowWidget = Row(
          children: [
            SizedBox(
              width: tableWidth,
              child: _buildFleetTable(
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
                    fullTable: _kFleetFullTableWidth,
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

        if (isClaro && (!constraints.maxHeight.isFinite || constraints.maxHeight <= 0)) {
          final screenHeight = MediaQuery.of(context).size.height;
          return SizedBox(
            height: (screenHeight * 0.7).clamp(240.0, screenHeight * 0.9),
            child: rowWidget,
          );
        }
        return rowWidget;
      },
    );
  }

  Widget _buildFleetTable({
    double? availableWidth,
    double? currentTableWidth,
    bool showCompactTopSpacer = false,
  }) {
    if (FleetScheduleLightPresentation.isClaroTheme(context)) {
      return _buildClaroFleetTable(
        availableWidth: availableWidth,
        showCompactTopSpacer: showCompactTopSpacer,
      );
    }

    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_fleetRows.isEmpty) {
      return Center(
        child: Text(
          'Nenhuma frota encontrada',
          style: context.tfTypography.bodyMedium.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final needsHorizontalScroll = constraints.maxWidth.isFinite && constraints.maxWidth < _kFleetFullTableWidth;
        final content = Container(
          width: needsHorizontalScroll ? _kFleetFullTableWidth : null,
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              right: BorderSide(color: isDark ? colors.borderDefault : const Color(0xFFCBD5E1)),
            ),
          ),
          child: Column(
            children: [
          // Barra de contexto (25px) alinhada à linha de meses do Gantt
          Container(
            height: 25,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                bottom: BorderSide(
                  color: colors.borderSubtle,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  'FROTA',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : const Color(0xFF1E3A5F).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_fleetRows.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF1E3A5F),
                    ),
                  ),
                ),
                const Spacer(),
                if (availableWidth != null) ...[
                  Tooltip(
                    message: 'Maximizar Gantt',
                    child: InkWell(
                      onTap: () {
                        final next = ActivitySplitLayout.minTable;
                        setState(() => _preferredTableWidth = next);
                        _saveSplitWidth(next);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(Icons.keyboard_double_arrow_left, size: 15, color: colors.textSecondary),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Restaurar divisão padrão',
                    child: InkWell(
                      onTap: () {
                        setState(() => _preferredTableWidth = null);
                        _saveSplitWidth(null);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(Icons.vertical_split_outlined, size: 14, color: colors.textSecondary),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Maximizar tabela',
                    child: InkWell(
                      onTap: () {
                        final next = ActivitySplitLayout.resolve(
                          available: availableWidth,
                          fullTable: _kFleetFullTableWidth,
                          preferred: _kFleetFullTableWidth,
                        );
                        setState(() => _preferredTableWidth = next);
                        _saveSplitWidth(next);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(Icons.keyboard_double_arrow_right, size: 15, color: colors.textSecondary),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Cabeçalho fixo - padrão navy corporativo consolidado (ActivityTableStyle)
          ActivityTableStyle.columnHeaderContainer(
            height: 50,
            child: Row(
              children: [
                _buildHeaderCell('REGIONAL', 100),
                _buildHeaderCell('DIVISÃO', 100),
                _buildHeaderCell('PROPRIEDADE', 95),
                _buildHeaderCell('TIPO', 100),
                _buildHeaderCell('PLACA', 95),
                _buildHeaderCell('TAREFAS', 80),
                _buildHeaderCell('NOME', 150, textAlign: TextAlign.right),
              ],
            ),
          ),
          // Corpo com scroll sincronizado
          Expanded(
            child: ListView.builder(
              controller: _tableVerticalScrollController,
              itemCount: _fleetRows.length,
              itemExtent: _rowHeight,
              itemBuilder: (context, index) {
                final row = _fleetRows[index];
                final previousRow = index > 0 ? _fleetRows[index - 1] : null;
                
                // Verificar se mudou o tipo para adicionar separador
                final mudouTipo = previousRow != null && 
                    previousRow.frota.tipoVeiculo != row.frota.tipoVeiculo;
                
                return MouseRegion(
                  onEnter: (_) => _hoveredRowIndex.value = index,
                  onExit: (_) {
                    if (_hoveredRowIndex.value == index) _hoveredRowIndex.value = null;
                  },
                  child: Stack(
                    children: [
                      // Linha separadora se mudou o tipo (padrão ADD-09)
                      if (mudouTipo)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: ActivityTableStyle.groupDivider(context),
                        ),
                      // Linha da tabela com hover sincronizado
                      Positioned(
                        top: mudouTipo ? 2 : 0,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ValueListenableBuilder<int?>(
                          valueListenable: _hoveredRowIndex,
                          builder: (context, hoveredIdx, _) =>
                              _buildFleetTableRow(row, index, isHovered: hoveredIdx == index),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
        if (needsHorizontalScroll) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: content,
          );
        }
        return content;
      },
    );
  }

  Widget _buildClaroFleetTable({
    double? availableWidth,
    bool showCompactTopSpacer = false,
  }) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    final isCompact = Responsive.isMobile(context) || Responsive.isTablet(context);
    final columnWidths = FleetScheduleLightPresentation.columnWidths(
      context,
      isCompact: isCompact,
    );
    final monthHeaderHeight =
        FleetScheduleLightPresentation.monthHeaderHeight(context);
    final dayHeaderHeight =
        FleetScheduleLightPresentation.dayHeaderHeight(context);
    final rowHeight = FleetScheduleLightPresentation.rowHeight(context);

    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: ColoredBox(
        color: colors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: monthHeaderHeight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderDefault, width: 1),
                ),
              ),
              child: showCompactTopSpacer
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'TABELA DE FROTAS',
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'FROTA',
                                  style: TextStyle(
                                    fontSize: 11,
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: TFPrimitiveColors.navy800
                                      .withValues(alpha: 0.10),
                                  borderRadius: radius.borderFull,
                                  border: Border.all(
                                    color: TFPrimitiveColors.navy800
                                        .withValues(alpha: 0.18),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  '${_fleetRows.length}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: TFPrimitiveColors.navy800,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (availableWidth != null) ...[
                          const SizedBox(width: 4),
                          _buildSplitControlIcon(
                            tooltip: 'Maximizar Gantt',
                            icon: Icons.keyboard_double_arrow_left,
                            iconSize: 16,
                            onTap: () {
                              final next = ActivitySplitLayout.minTable;
                              setState(() => _preferredTableWidth = next);
                              _saveSplitWidth(next);
                            },
                          ),
                          _buildSplitControlIcon(
                            tooltip: 'Restaurar divisão padrão',
                            icon: Icons.vertical_split_outlined,
                            iconSize: 15,
                            onTap: () {
                              setState(() => _preferredTableWidth = null);
                              _saveSplitWidth(null);
                            },
                          ),
                          _buildSplitControlIcon(
                            tooltip: 'Maximizar tabela',
                            icon: Icons.keyboard_double_arrow_right,
                            iconSize: 16,
                            onTap: () {
                              final next = ActivitySplitLayout.resolve(
                                available: availableWidth,
                                fullTable: _kFleetFullTableWidth,
                                preferred: _kFleetFullTableWidth,
                              );
                              setState(() => _preferredTableWidth = next);
                              _saveSplitWidth(next);
                            },
                          ),
                        ],
                      ],
                    ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bodyConstraints) {
                  final fullWidth = columnWidths.total;
                  final needsHorizontalScroll = !showCompactTopSpacer &&
                      bodyConstraints.maxWidth.isFinite &&
                      bodyConstraints.maxWidth < fullWidth;
                  final contentWidth = needsHorizontalScroll
                      ? fullWidth
                      : (bodyConstraints.maxWidth.isFinite
                          ? bodyConstraints.maxWidth
                          : fullWidth);

                  final tableBody = SizedBox(
                    width: contentWidth,
                    height: bodyConstraints.maxHeight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FleetScheduleHeaderBar(
                          height: dayHeaderHeight,
                          columnWidths: columnWidths,
                        ),
                        Expanded(
                          child: _fleetRows.isEmpty
                              ? const FleetScheduleEmptyState()
                              : ListView.builder(
                                  controller: _tableVerticalScrollController,
                                  padding: EdgeInsets.zero,
                                  itemCount: _fleetRows.length,
                                  itemExtent: rowHeight,
                                  itemBuilder: (context, index) {
                                    final row = _fleetRows[index];
                                    final previousRow = index > 0
                                        ? _fleetRows[index - 1]
                                        : null;
                                    final mudouTipo = previousRow != null &&
                                        previousRow.frota.tipoVeiculo !=
                                            row.frota.tipoVeiculo;

                                    return MouseRegion(
                                      onEnter: (_) =>
                                          _hoveredRowIndex.value = index,
                                      onExit: (_) {
                                        if (_hoveredRowIndex.value == index) {
                                          _hoveredRowIndex.value = null;
                                        }
                                      },
                                      child: Stack(
                                        children: [
                                          if (mudouTipo)
                                            Positioned(
                                              top: 0,
                                              left: 0,
                                              right: 0,
                                              child: ActivityTableStyle
                                                  .groupDivider(context),
                                            ),
                                          Positioned(
                                            top: mudouTipo ? 2 : 0,
                                            left: 0,
                                            right: 0,
                                            bottom: 0,
                                            child: ValueListenableBuilder<int?>(
                                              valueListenable: _hoveredRowIndex,
                                              builder: (context, hoveredIdx, _) =>
                                                  FleetScheduleTableRow(
                                                row: row,
                                                columnWidths: columnWidths,
                                                hasConflict: _hasConflictForFrota(
                                                  row.frota.id,
                                                ),
                                                hasOficinaToday:
                                                    _fleetHasOficinaOnCurrentDay(
                                                  row,
                                                ),
                                                isHovered: hoveredIdx == index,
                                                onShowTasks: () =>
                                                    _showFleetTasks(
                                                  row.frota,
                                                  row.tasks,
                                                ),
                                                onShowDetails: () =>
                                                    _showFleetDetails(row.frota),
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
                    ),
                  );

                  if (needsHorizontalScroll) {
                    return Scrollbar(
                      controller: _tableHorizontalScrollController,
                      thumbVisibility: true,
                      thickness: 8,
                      radius: const Radius.circular(4),
                      child: SingleChildScrollView(
                        key: FleetScheduleLightPresentation
                            .tableHorizontalScrollKey,
                        controller: _tableHorizontalScrollController,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: tableBody,
                      ),
                    );
                  }
                  return tableBody;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitControlIcon({
    required String tooltip,
    required IconData icon,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius.borderXs,
            hoverColor: colors.hover,
            focusColor: colors.focus,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Icon(icon, size: iconSize, color: colors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFleetTableRow(FleetTaskRow row, int index, {bool isHovered = false}) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final frota = row.frota;
    final hasConflict = _hasConflictForFrota(frota.id);
    final baseBg = hasConflict
        ? Colors.black87
        : (row.tasks.isNotEmpty
            ? colors.surface
            : colors.surfaceSecondary.withValues(alpha: isDark ? 0.45 : 0.40));
    final bg = (!hasConflict && isHovered)
        ? (isDark ? const Color(0xFF1E3A5F).withValues(alpha: 0.35) : const Color(0xFF1E3A5F).withValues(alpha: 0.06))
        : baseBg;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
          left: hasConflict ? BorderSide(color: colors.danger, width: 3) : BorderSide.none,
        ),
        color: bg,
      ),
      child: Row(
        children: [
          _buildCell(frota.regional ?? '-', 100, hasConflict: hasConflict),
          _buildCell(frota.divisao ?? '-', 100, hasConflict: hasConflict),
          _buildCell(Frota.getPropriedadeLabel(frota.propriedade), 95, hasConflict: hasConflict),
          _buildCell(_getTipoVeiculoLabel(frota.tipoVeiculo), 100, hasConflict: hasConflict),
          _buildCell(frota.placa, 95, hasConflict: hasConflict),
          _buildTasksCell(row.tasks.length, row, 80, hasConflict: hasConflict),
          _buildFleetNameCell(frota, 150, hasConflict: hasConflict, row: row),
        ],
      ),
    );
  }

  String _getTipoVeiculoLabel(String tipo) {
    return FleetScheduleLightPresentation.tipoVeiculoLabel(tipo);
  }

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
      observation:
          first.tipo == 'EVENTO' ? 'Evento Setor Elétrico' : 'Dia não útil',
    );
  }

  Widget _buildGanttView(
    List<DateTime> days,
    double dayWidth, {
    bool showCommandsInMonthBar = true,
  }) {
    if (FleetScheduleLightPresentation.isClaroTheme(context)) {
      return _buildClaroGanttView(
        days,
        dayWidth,
        showCommandsInMonthBar: showCommandsInMonthBar,
      );
    }

    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = days.length * dayWidth;
        final ganttAvailableWidth = constraints.maxWidth;
        final needsScroll = totalWidth > ganttAvailableWidth;
        final todayOffset = _getTodayOffset(days, dayWidth);
        
        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
          ),
          child: Column(
            children: [
              // Cabeçalho do Gantt (meses mesclados + dias)
              Column(
                children: [
                  // Linha de meses mesclados
                  Container(
                    height: 25,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border(
                        bottom: BorderSide(
                          color: colors.borderSubtle,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: SingleChildScrollView(
                            controller: _ganttHorizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            physics: needsScroll 
                              ? const AlwaysScrollableScrollPhysics() 
                              : const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            child: SizedBox(
                              width: totalWidth,
                              height: 25,
                              child: Stack(
                                alignment: Alignment.topLeft,
                                fit: StackFit.loose,
                                children: [
                                  // Meses mesclados
                                  ..._buildMergedMonthHeaders(days, dayWidth),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Botões de escala temporal, atualizar, pin e Tt
                        Positioned(
                          right: 8,
                          top: 0,
                          bottom: 0,
                          child: Row(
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
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Icon(
                                    Icons.fit_screen_outlined,
                                    size: 16,
                                    color: _ganttFitMode == 'standard'
                                        ? colors.textSecondary
                                        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E3A5F)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              // Botão de atualizar
                              Tooltip(
                                message: 'Atualizar dados',
                                child: _isRefreshing
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation<Color>(colors.textSecondary),
                                        ),
                                      )
                                    : IconButton(
                                        icon: const Icon(Icons.refresh, size: 17),
                                        color: colors.textSecondary,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 24,
                                        ),
                                        onPressed: _isRefreshing ? null : _manualRefresh,
                                      ),
                              ),
                              const SizedBox(width: 4),
                              Tooltip(
                                message: _showOnlyLocalText ? 'Mostrar local e tarefa' : 'Mostrar só local',
                                child: IconButton(
                                  icon: Icon(
                                    _showOnlyLocalText ? Icons.location_on : Icons.location_on_outlined,
                                    size: 17,
                                    color: colors.textSecondary,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 24,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _showOnlyLocalText = !_showOnlyLocalText;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 4),
                              Tooltip(
                            message: _showSegmentTexts ? 'Ocultar textos' : 'Mostrar textos',
                            child: IconButton(
                              icon: Icon(
                                _showSegmentTexts ? Icons.text_fields : Icons.text_fields_outlined,
                                size: 17,
                                color: colors.textSecondary,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 24,
                              ),
                              onPressed: () {
                                setState(() {
                                  _showSegmentTexts = !_showSegmentTexts;
                                });
                              },
                            ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Linha de dias
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border(
                        bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: SingleChildScrollView(
                        controller: _ganttHorizontalScrollController,
                        scrollDirection: Axis.horizontal,
                        physics: needsScroll 
                          ? const AlwaysScrollableScrollPhysics() 
                          : const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        child: SizedBox(
                          width: totalWidth,
                          height: 50,
                          child: Stack(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: days.map((day) {
                                  final isWeekend = day.weekday == 6 || day.weekday == 7;
                                  final isWeekEndBorder = day.weekday == 7;
                                  final holidayColor = _getHolidayColor(day);
                                  final tooltip = _getGlobalHolidayTooltip(day);
                                  final isFeriado = holidayColor != null;
                                  final weekendBg = isDark ? const Color(0xFF162032) : const Color(0xFFF1F5F9);
                                  final vBorderColor = isWeekEndBorder
                                      ? (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1))
                                      : (isDark ? const Color(0xFF263244) : const Color(0xFFE2E8F0));

                                  Widget cell = Container(
                                    width: dayWidth,
                                    height: 50,
                                    padding: EdgeInsets.zero,
                                    margin: EdgeInsets.zero,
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
                                    child: Text(
                                      day.day.toString().padLeft(2, '0'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: isFeriado ? FontWeight.bold : (isWeekend ? FontWeight.w500 : FontWeight.w600),
                                        color: isFeriado
                                            ? (holidayColor == Colors.orange[100] ? Colors.orange[900] : Colors.purple[800])
                                            : (isWeekend ? colors.textSecondary : colors.textPrimary),
                                      ),
                                    ),
                                  );

                                  if (tooltip != null) {
                                    final n = DateTime(day.year, day.month, day.day);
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
                                          date: day,
                                          observation: f.tipo == 'EVENTO' ? 'Evento Setor Elétrico' : 'Dia não útil',
                                        ),
                                        child: cell,
                                      );
                                    }
                                  }

                                  return cell;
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
                                      color: const Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 1.5),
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
              // Corpo do Gantt com scroll sincronizado
              Expanded(
                child: ListView.builder(
                  controller: _ganttVerticalScrollController,
                  itemCount: _fleetRows.length,
                  itemExtent: _rowHeight,
                  itemBuilder: (context, index) {
                    final row = _fleetRows[index];
                    final previousRow = index > 0 ? _fleetRows[index - 1] : null;
                    
                    // Verificar se mudou o tipo para adicionar separador
                    final mudouTipo = previousRow != null && 
                        previousRow.frota.tipoVeiculo != row.frota.tipoVeiculo;
                    
                    return MouseRegion(
                      onEnter: (_) => _hoveredRowIndex.value = index,
                      onExit: (_) {
                        if (_hoveredRowIndex.value == index) _hoveredRowIndex.value = null;
                      },
                      child: Stack(
                        children: [
                          // Linha separadora se mudou o tipo (padrão ADD-09)
                          if (mudouTipo)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: ActivityTableStyle.groupDivider(context),
                            ),
                        // Linha do Gantt
                        Positioned(
                          top: mudouTipo ? 2 : 0,
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildGanttRow(row, days, dayWidth, index, needsScroll, todayOffset),
                        ),
                      ],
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

  Widget _buildClaroGanttView(
    List<DateTime> days,
    double dayWidth, {
    bool showCommandsInMonthBar = true,
  }) {
    final colors = context.tfColors;
    final monthHeaderHeight =
        FleetScheduleLightPresentation.monthHeaderHeight(context);
    final dayHeaderHeight =
        FleetScheduleLightPresentation.dayHeaderHeight(context);
    final rowHeight = FleetScheduleLightPresentation.rowHeight(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = days.length * dayWidth;
        final ganttAvailableWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : totalWidth;
        final canvasWidth =
            totalWidth > ganttAvailableWidth ? totalWidth : ganttAvailableWidth;
        final needsScroll =
            showCommandsInMonthBar && totalWidth > ganttAvailableWidth;
        final todayOffset = _getTodayOffset(days, dayWidth);

        final dayAndRows = SizedBox(
          width: showCommandsInMonthBar ? canvasWidth : totalWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FleetScheduleDayHeaderStrip(
                days: days,
                dayWidth: dayWidth,
                height: dayHeaderHeight,
                todayOffset: todayOffset,
                canvasWidth: showCommandsInMonthBar ? canvasWidth : totalWidth,
                holidayColorForDay: _getHolidayColor,
                holidayMarkerForDay: _buildHolidayMarkerData,
              ),
              Expanded(
                child: ListView.builder(
                  controller: _ganttVerticalScrollController,
                  padding: EdgeInsets.zero,
                  itemCount: _fleetRows.length,
                  itemExtent: rowHeight,
                  itemBuilder: (context, index) {
                    final row = _fleetRows[index];
                    final previousRow =
                        index > 0 ? _fleetRows[index - 1] : null;
                    final mudouTipo = previousRow != null &&
                        previousRow.frota.tipoVeiculo !=
                            row.frota.tipoVeiculo;

                    return MouseRegion(
                      onEnter: (_) => _hoveredRowIndex.value = index,
                      onExit: (_) {
                        if (_hoveredRowIndex.value == index) {
                          _hoveredRowIndex.value = null;
                        }
                      },
                      child: Stack(
                        children: [
                          if (mudouTipo)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: ActivityTableStyle.groupDivider(context),
                            ),
                          Positioned(
                            top: mudouTipo ? 2 : 0,
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _buildGanttRow(
                              row,
                              days,
                              dayWidth,
                              index,
                              false,
                              todayOffset,
                              rowHeight,
                              false,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );

        return ColoredBox(
          color: colors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FleetScheduleMonthHeaderStrip(
                days: days,
                dayWidth: dayWidth,
                height: monthHeaderHeight,
                horizontalScrollController: showCommandsInMonthBar
                    ? _ganttMonthHorizontalScrollController
                    : null,
                needsScroll: needsScroll,
                trailingCommands: showCommandsInMonthBar
                    ? Container(
                        key: FleetScheduleLightPresentation
                            .desktopGanttCommandClusterKey,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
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
                        child: FleetScheduleCommandCluster(
                          ganttFitMode: _ganttFitMode,
                          isRefreshing: _isRefreshing,
                          showOnlyLocalText: _showOnlyLocalText,
                          showSegmentTexts: _showSegmentTexts,
                          onSelectFitMode: _setGanttFitMode,
                          onRefresh: _manualRefresh,
                          onToggleOnlyLocalText: () {
                            setState(() {
                              _showOnlyLocalText = !_showOnlyLocalText;
                            });
                          },
                          onToggleSegmentTexts: () {
                            setState(() {
                              _showSegmentTexts = !_showSegmentTexts;
                            });
                          },
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: showCommandsInMonthBar
                    ? LayoutBuilder(
                        builder: (context, bodyConstraints) {
                          return Scrollbar(
                            controller: _ganttHorizontalScrollController,
                            thumbVisibility: needsScroll,
                            thickness: 8,
                            radius: const Radius.circular(4),
                            child: SingleChildScrollView(
                              controller: _ganttHorizontalScrollController,
                              scrollDirection: Axis.horizontal,
                              physics: needsScroll
                                  ? const AlwaysScrollableScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              child: SizedBox(
                                width: canvasWidth,
                                height: bodyConstraints.maxHeight,
                                child: dayAndRows,
                              ),
                            ),
                          );
                        },
                      )
                    : dayAndRows,
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildMergedMonthHeaders(List<DateTime> days, double dayWidth) {
    final List<Widget> monthHeaders = [];
    DateTime? currentMonthDate;
    int startIndex = 0;
    final colors = context.tfColors;
    
    for (int i = 0; i < days.length; i++) {
      final day = days[i];
      
      // Se mudou de mês/ano ou é o primeiro dia
      if (currentMonthDate == null || 
          day.month != currentMonthDate.month || 
          day.year != currentMonthDate.year) {
        // Se havia um mês anterior, criar o header mesclado
        if (currentMonthDate != null) {
          final monthWidth = (i - startIndex) * dayWidth;
          final monthOffset = startIndex * dayWidth;
          
          monthHeaders.add(
            Positioned(
              left: monthOffset,
              top: 0,
              bottom: 0,
              width: monthWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  border: Border(
                    right: BorderSide(
                      color: colors.borderSubtle,
                      width: 1,
                    ),
                    bottom: BorderSide(
                      color: colors.borderSubtle,
                      width: 1,
                    ),
                  ),
                ),
                child: Center(
                  child: Text(
                    _getMonthFullName(currentMonthDate),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        
        // Iniciar novo mês
        currentMonthDate = DateTime(day.year, day.month);
        startIndex = i;
      }
    }
    
    // Adicionar o último mês
    if (currentMonthDate != null) {
      final monthWidth = (days.length - startIndex) * dayWidth;
      final monthOffset = startIndex * dayWidth;
      
      monthHeaders.add(
        Positioned(
          left: monthOffset,
          top: 0,
          bottom: 0,
          width: monthWidth,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                right: BorderSide(
                  color: colors.borderSubtle,
                  width: 1,
                ),
                bottom: BorderSide(
                  color: colors.borderSubtle,
                  width: 1,
                ),
              ),
            ),
            child: Center(
              child: Text(
                _getMonthFullName(currentMonthDate),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }
    
    return monthHeaders;
  }

  String _getMonthFullName(DateTime date) {
    return FleetScheduleLightPresentation.formatMonthFullName(date);
  }


  Widget _buildGanttRow(
    FleetTaskRow row,
    List<DateTime> days,
    double dayWidth,
    int index,
    bool needsScroll, [
    double todayOffset = -1.0,
    double? effectiveRowHeight,
    bool embedHorizontalScroll = true,
  ]) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = FleetScheduleLightPresentation.isClaroTheme(context);
    final rowH = effectiveRowHeight ?? _rowHeight;
    final totalWidth = days.length * dayWidth;
    final rowHBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
    final weekendBg = isClaro
        ? TFPrimitiveColors.slate100
        : (isDark ? const Color(0xFF162032) : const Color(0xFFF1F5F9));
    final baseRowBg = isClaro
        ? (row.tasks.isEmpty ? colors.background : colors.surface)
        : (row.tasks.isEmpty
            ? colors.surfaceSecondary.withValues(alpha: isDark ? 0.45 : 0.35)
            : colors.surface);

    final rowStack = SizedBox(
      width: totalWidth,
      child: Stack(
        children: [
          // Grid de dias (divisórias verticais suaves, semanais diferenciadas, horizontal GANTT-H06)
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: days.map((day) {
              final isWeekend = day.weekday == 6 || day.weekday == 7;
              final isWeekEndBorder = day.weekday == 7;
              final ferColor = _getHolidayColorForTaskRow(day, row);
              final vBorderColor = isClaro
                  ? (isWeekEndBorder ? colors.borderDefault : colors.borderSubtle)
                  : (isWeekEndBorder
                      ? (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1))
                      : (isDark ? const Color(0xFF263244) : const Color(0xFFE2E8F0)));
              return Container(
                width: dayWidth,
                height: rowH,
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
          // Segmentos das tarefas (com overlay de conflito por dia, igual à tela de equipes)
          ...row.tasks.expand((task) {
            return task.ganttSegments.map((segment) {
              final startDate = DateTime(
                segment.dataInicio.year,
                segment.dataInicio.month,
                segment.dataInicio.day,
              );
              final endDate = DateTime(
                segment.dataFim.year,
                segment.dataFim.month,
                segment.dataFim.day,
              );
              
              final periodEnd = DateTime(widget.endDate.year, widget.endDate.month, widget.endDate.day);
              final periodStart = DateTime(widget.startDate.year, widget.startDate.month, widget.startDate.day);
              
              if (startDate.isAfter(periodEnd) || endDate.isBefore(periodStart)) {
                return null;
              }

              final visibleStart = isClaro && startDate.isBefore(periodStart) ? periodStart : startDate;
              final visibleEnd = isClaro && endDate.isAfter(periodEnd) ? periodEnd : endDate;
              final startOffset = _getDayOffset(visibleStart, days, dayWidth);
              final duration = visibleEnd.difference(visibleStart).inDays + 1;
              final barWidth = duration * dayWidth;
              final safeBarWidth = (barWidth - 1).clamp(1.0, double.infinity);
              
              // Dias de conflito neste segmento (mesma lógica da tela de equipes)
              List<DateTime> conflictDays = [];
              var currentDay = startDate.isBefore(periodStart) ? periodStart : startDate;
              final lastDay = endDate.isAfter(periodEnd) ? periodEnd : endDate;
              while (!currentDay.isAfter(lastDay)) {
                if (_hasConflictOnDayForFrota(currentDay, row.frota.id)) {
                  conflictDays.add(DateTime(currentDay.year, currentDay.month, currentDay.day));
                }
                currentDay = currentDay.add(const Duration(days: 1));
              }
              
              final segmentColor = _getSegmentColor(segment, task);
              final conflictTooltipMessage = conflictDays.isNotEmpty
                  ? _getFleetConflictTooltipMessage(row.frota.id, conflictDays)
                  : null;
              final barHeight = (rowH - (isClaro ? 4 : 2)).clamp(16.0, double.infinity);
              
              Widget segmentChild = SizedBox(
                width: safeBarWidth,
                height: barHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: safeBarWidth,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: segmentColor,
                        borderRadius: BorderRadius.circular(isClaro ? 3 : 2),
                        border: Border.all(
                          color: segmentColor.withValues(alpha: isClaro ? 0.45 : 0.3),
                          width: 1,
                        ),
                      ),
                      child: _buildSegmentContent(
                        segment,
                        task,
                        barWidth,
                        rowH,
                        segmentColor,
                      ),
                    ),
                    // Overlay de conflito por dia (acima de tudo), só nos dias conflitantes.
                    if (conflictDays.isNotEmpty) ...[
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Row(
                            mainAxisSize: MainAxisSize.max,
                            children: () {
                              final segmentDays = <DateTime>[];
                              var d = startDate.isBefore(periodStart) ? periodStart : startDate;
                              final last = endDate.isAfter(periodEnd) ? periodEnd : endDate;
                              while (!d.isAfter(last)) {
                                segmentDays.add(DateTime(d.year, d.month, d.day));
                                d = d.add(const Duration(days: 1));
                              }
                              return segmentDays.map((day) {
                                final isConflictDay = conflictDays.any((cd) =>
                                    cd.year == day.year && cd.month == day.month && cd.day == day.day);
                                return Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isConflictDay ? Colors.black : Colors.transparent,
                                      borderRadius: isConflictDay ? BorderRadius.circular(2) : null,
                                      border: isConflictDay ? Border.all(color: Colors.black, width: 2) : null,
                                    ),
                                  ),
                                );
                              }).toList();
                            }(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
              if (conflictTooltipMessage != null && conflictTooltipMessage.isNotEmpty) {
                segmentChild = Tooltip(
                  message: conflictTooltipMessage,
                  preferBelow: true,
                  child: segmentChild,
                );
              }
              return Positioned(
                left: startOffset,
                top: isClaro ? 2 : 1,
                bottom: isClaro ? 2 : 1,
                child: segmentChild,
              );
            }).whereType<Widget>();
          }),
          // Linha do dia atual (idêntica à de equipes e atividades)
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
    );

    final Widget rowContent = embedHorizontalScroll
        ? NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              // Sincronizar scroll horizontal de todas as linhas
              if (notification is ScrollUpdateNotification) {
                if (!_isScrolling) {
                  _isScrolling = true;
                  // O scroll já está sincronizado pelo controller compartilhado
                  _isScrolling = false;
                }
              }
              return false;
            },
            child: SingleChildScrollView(
              controller: _ganttHorizontalScrollController,
              scrollDirection: Axis.horizontal,
              physics: needsScroll
                  ? const AlwaysScrollableScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              child: rowStack,
            ),
          )
        : Align(
            alignment: Alignment.topLeft,
            child: rowStack,
          );

    return SizedBox(
      height: rowH,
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
        child: rowContent,
      ),
    );
  }

  Widget _buildSegmentContent(
    GanttSegment segment,
    Task task,
    double barWidth, [
    double? effectiveRowHeight,
    Color? segmentColor,
  ]) {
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

    final isClaro = FleetScheduleLightPresentation.isClaroTheme(context);
    if (isClaro) {
      if (barWidth < 18) {
        return const SizedBox.shrink();
      }
      final bg = segmentColor ?? _getSegmentColor(segment, task);
      final textColor = bg.computeLuminance() > 0.52
          ? TFPrimitiveColors.slate900
          : Colors.white;
      const double fontSize = 9.5;
      final innerWidth = (barWidth - 8).clamp(0.0, double.infinity);
      final localText = task.locais.isNotEmpty ? task.locais.join(', ') : '-';
      final taskText = task.tarefa.isNotEmpty
          ? task.tarefa
          : (segment.label.isNotEmpty ? segment.label : '');
      final scaledLineHeight =
          MediaQuery.textScalerOf(context).scale(fontSize) * 1.18;
      final rowH = effectiveRowHeight ?? _rowHeight;
      final innerHeight = (rowH - 8).clamp(0.0, double.infinity);

      Widget line(String text, {FontWeight weight = FontWeight.w600}) => SizedBox(
            width: innerWidth,
            child: Text(
              text,
              style: TextStyle(
                fontSize: fontSize,
                height: 1.1,
                color: textColor,
                fontWeight: weight,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
            ),
          );

      if (_showOnlyLocalText || taskText.isEmpty) {
        return Center(child: line(localText));
      }
      if (innerHeight < scaledLineHeight * 2.0) {
        return Center(child: line('$localText · $taskText'));
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: line(localText)),
            Flexible(child: line(taskText, weight: FontWeight.w500)),
          ],
        ),
      );
    }
    
    // Para EXECUCAO: mostrar texto (local e tarefa) seguindo a lógica da tela de equipes
    final textColor = Colors.white;
    final fontSize = 9.0;
    final availableHeight = _rowHeight - 4;
    final localText = task.locais.isNotEmpty ? task.locais.join(', ') : '-';
    final taskText = task.tarefa.isNotEmpty ? task.tarefa : (segment.label.isNotEmpty ? segment.label : '-');

    Widget line(String text) => SizedBox(
          width: barWidth - 6,
          child: Text(
            text,
            style: TextStyle(
              fontSize: fontSize,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            textAlign: TextAlign.center,
        ),
      );

    if (availableHeight < 20 || _showOnlyLocalText) {
      return Center(child: line(localText));
    }
    
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        line(localText),
        if (taskText.isNotEmpty) line(taskText),
      ],
    );
  }

  Color _getSegmentColor(GanttSegment segment, Task task) {
    // PRIORIDADE 1: Verificar o tipo de período
    switch (segment.tipoPeriodo.toUpperCase()) {
      case 'PLANEJAMENTO':
        return Colors.orange[600]!;
      case 'DESLOCAMENTO':
        return Colors.blue[400]!;
      case 'EXECUCAO':
        // Continuar para verificar cor do tipo de atividade
        break;
      default:
        break;
    }
    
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
          final corStr = tipoAtividade.cor!.replaceFirst('#', '0xFF');
          return Color(int.parse(corStr));
        } catch (e) {
          print('⚠️ Erro ao parsear cor do tipo de atividade: $e');
        }
      }
    }
    
    // PRIORIDADE 4: Atividade de manutenção da frota → vermelho (frota indisponível no período)
    final tipoUpper = task.tipo.toUpperCase();
    if (tipoUpper.contains('MANUT') || tipoUpper == 'R&M') {
      return Colors.red;
    }
    
    // PRIORIDADE 5: Cores padrão baseadas no tipo
    switch (tipoUpper) {
      case 'COMP':
        return Colors.brown[400]!;
      case 'FER':
        return Colors.cyan[400]!;
      case 'MP':
        return Colors.yellow[600]!;
      case 'NM':
        return Colors.yellow[400]!;
      case 'OBRA':
        return Colors.grey[500]!;
      default:
        return Colors.grey[400]!;
    }
  }

  Widget _buildHeaderCell(String text, double width, {TextAlign? textAlign}) {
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

  Widget _buildCell(String text, double width, {TextAlign? textAlign, bool hasConflict = false}) {
    final colors = context.tfColors;
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: hasConflict ? FontWeight.bold : FontWeight.normal,
            color: hasConflict ? Colors.white : colors.textPrimary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign ?? TextAlign.left,
        ),
      ),
    );
  }

  Widget _buildTasksCell(int taskCount, FleetTaskRow row, double width, {bool hasConflict = false}) {
    final colors = context.tfColors;
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              taskCount.toString(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: hasConflict ? FontWeight.bold : FontWeight.normal,
                color: hasConflict ? Colors.white : colors.textPrimary,
              ),
            ),
            if (taskCount > 0) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: 'Ver atividades',
                child: InkWell(
                  onTap: () => _showFleetTasks(row.frota, row.tasks),
                  child: Icon(
                    Icons.visibility,
                    size: 16,
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Retorna true se a frota tem alguma tarefa do tipo OFICINA no dia atual.
  bool _fleetHasOficinaOnCurrentDay(FleetTaskRow row) {
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    for (final task in row.tasks) {
      final tipoUpper = task.tipo.toUpperCase().trim();
      if (tipoUpper != 'OFICINA' && !tipoUpper.contains('OFICINA')) continue;
      if (task.ganttSegments.isNotEmpty) {
        for (final seg in task.ganttSegments) {
          final start = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
          final end = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
          if (today.isAfter(end) || today.isBefore(start)) continue;
          return true;
        }
      } else {
        final start = DateTime(task.dataInicio.year, task.dataInicio.month, task.dataInicio.day);
        final end = DateTime(task.dataFim.year, task.dataFim.month, task.dataFim.day);
        if (today.isBefore(start) || today.isAfter(end)) continue;
        return true;
      }
    }
    return false;
  }

  Widget _buildFleetNameCell(Frota frota, double width, {bool hasConflict = false, FleetTaskRow? row}) {
    final colors = context.tfColors;
    final hasOficinaToday = row != null && _fleetHasOficinaOnCurrentDay(row);
    final useOficinaStyle = hasOficinaToday;
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: useOficinaStyle
                    ? BoxDecoration(color: colors.danger, borderRadius: BorderRadius.circular(4))
                    : null,
                child: Text(
                  frota.nome,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: (hasConflict || useOficinaStyle) ? FontWeight.bold : FontWeight.normal,
                    color: useOficinaStyle ? Colors.white : (hasConflict ? Colors.white : colors.textPrimary),
                  ),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: 'Ver dados da frota',
              child: InkWell(
                onTap: () => _showFleetDetails(frota),
                child: Icon(
                  Icons.visibility,
                  size: 16,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFleetDetails(Frota frota) {
    final isLight = _isLightOnlyTheme(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isLight ? context.tfColors.surface : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isLight ? context.tfRadius.lg : 20),
        ),
      ),
      builder: (context) => _FleetDetailsModal(frota: frota),
    );
  }

  void _showFleetTasks(Frota frota, List<Task> tasks) {
    // Filtrar tarefas que estão no período
    var tasksNoPeriodo = tasks.where((task) {
      // Verificar se a tarefa tem segmentos no período
      if (task.ganttSegments.isNotEmpty) {
        return task.ganttSegments.any((segment) {
          return (segment.dataInicio.isBefore(widget.endDate.add(const Duration(days: 1))) &&
                  segment.dataFim.isAfter(widget.startDate.subtract(const Duration(days: 1))));
        });
      }
      // Fallback: verificar dataInicio e dataFim
      return (task.dataInicio.isBefore(widget.endDate.add(const Duration(days: 1))) &&
              task.dataFim.isAfter(widget.startDate.subtract(const Duration(days: 1))));
    }).toList();
    // Ordem crescente: primeiro por data de início, depois por data de fim
    tasksNoPeriodo = tasksNoPeriodo.toList()
      ..sort((a, b) {
        final cmpInicio = a.dataInicio.compareTo(b.dataInicio);
        if (cmpInicio != 0) return cmpInicio;
        return a.dataFim.compareTo(b.dataFim);
      });

    if (tasksNoPeriodo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${frota.nome} não possui atividades no período selecionado'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final isLight = _isLightOnlyTheme(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isLight ? context.tfColors.surface : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isLight ? context.tfRadius.lg : 20),
        ),
      ),
      builder: (context) => _FleetTasksModal(
        frota: frota,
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

    return _defaultFleetTaskStatusColor(status);
  }

  Widget _buildTaskCard(Task task) {
    return _FleetTaskCard(
      task: task,
      statusColor: _getStatusColor(task.status),
      onShare: () => _shareTaskInfo(context, task),
      onEdit: widget.onEdit,
      onDelete: widget.onDelete,
      onDuplicate: widget.onDuplicate,
      onCreateSubtask: widget.onCreateSubtask,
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
      print('Erro ao compartilhar: $error');
    });
  }

  String _formatTaskDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

bool _isLightOnlyTheme(BuildContext context) =>
    FleetScheduleLightPresentation.isClaroTheme(context);

Color _defaultFleetTaskStatusColor(String status) {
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

Color _readableLightStatusTextColor(Color statusColor) {
  final hsl = HSLColor.fromColor(statusColor);
  final targetLightness = hsl.lightness > 0.34 ? 0.30 : hsl.lightness;
  return hsl.withLightness(targetLightness).toColor();
}

Widget _buildLightModalShell(
  BuildContext context, {
  required Widget header,
  required Widget body,
  Widget? footer,
}) {
  final colors = context.tfColors;
  final spacing = context.tfSpacing;
  final radius = context.tfRadius;
  final screenHeight = MediaQuery.of(context).size.height;

  return Material(
    color: colors.surface,
    borderRadius: BorderRadius.vertical(top: Radius.circular(radius.lg)),
    clipBehavior: Clip.antiAlias,
    child: SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: EdgeInsets.only(top: spacing.sm),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderDefault,
                  borderRadius: radius.borderFull,
                ),
              ),
            ),
            header,
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            body,
            if (footer != null) ...[
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              footer,
            ],
          ],
        ),
      ),
    ),
  );
}

@visibleForTesting
Widget buildFleetDetailsModalForTesting({
  required Frota frota,
}) {
  return _FleetDetailsModal(frota: frota);
}

@visibleForTesting
Widget buildFleetTasksModalForTesting({
  required Frota frota,
  required List<Task> tasks,
  required DateTime startDate,
  required DateTime endDate,
  Color Function(String status)? getStatusColor,
  VoidCallback Function(Task task)? onShareBuilder,
  Function(Task)? onEdit,
  Function(Task)? onDelete,
  Function(Task)? onDuplicate,
  Function(Task)? onCreateSubtask,
}) {
  final resolveStatusColor = getStatusColor ?? _defaultFleetTaskStatusColor;
  return _FleetTasksModal(
    frota: frota,
    tasks: tasks,
    startDate: startDate,
    endDate: endDate,
    buildTaskCard: (task) => _FleetTaskCard(
      task: task,
      statusColor: resolveStatusColor(task.status),
      onShare: onShareBuilder?.call(task) ?? () {},
      onEdit: onEdit,
      onDelete: onDelete,
      onDuplicate: onDuplicate,
      onCreateSubtask: onCreateSubtask,
    ),
    getStatusColor: resolveStatusColor,
    onEdit: onEdit,
    onDelete: onDelete,
    onDuplicate: onDuplicate,
    onCreateSubtask: onCreateSubtask,
  );
}

class _FleetTaskCard extends StatelessWidget {
  final Task task;
  final Color statusColor;
  final VoidCallback onShare;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;

  const _FleetTaskCard({
    required this.task,
    required this.statusColor,
    required this.onShare,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
  });

  bool get _hasActions =>
      onEdit != null ||
      onDelete != null ||
      onDuplicate != null ||
      onCreateSubtask != null;

  void _handleActionSelected(String value) {
    switch (value) {
      case 'edit':
        onEdit?.call(task);
        break;
      case 'delete':
        onDelete?.call(task);
        break;
      case 'duplicate':
        onDuplicate?.call(task);
        break;
      case 'subtask':
        onCreateSubtask?.call(task);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = _isLightOnlyTheme(context);
    final infoRows = _buildInfoRows(context, isLight);
    final statusBadge = _buildStatusBadge(context, isLight);
    final shareButton = _buildShareButton(context, isLight);
    final actionsMenu = _hasActions ? _buildActionsMenu(context, isLight) : null;

    if (!isLight) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.grey[300]!,
            width: 1,
          ),
        ),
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
                    color: statusColor,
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
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...infoRows,
                    ],
                  ),
                ),
                statusBadge,
                shareButton,
                if (actionsMenu != null) actionsMenu,
              ],
            ),
          ],
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final isMobile = Responsive.isMobile(context);
    final lightSubtitle = [
      if (task.tipo.trim().isNotEmpty) task.tipo,
      if (task.executor.trim().isNotEmpty) task.executor,
    ].join(' • ');

    return Container(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: radius.borderMd,
        border: Border.all(color: colors.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: statusColor, width: 4),
          ),
        ),
        padding: EdgeInsets.all(isMobile ? spacing.md : spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: statusBadge,
                  ),
                ),
                SizedBox(width: spacing.sm),
                shareButton,
                if (actionsMenu != null) actionsMenu,
              ],
            ),
            SizedBox(height: spacing.sm),
            Text(
              task.tarefa,
              style: typography.sectionTitle.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              softWrap: true,
            ),
            if (lightSubtitle.isNotEmpty) ...[
              SizedBox(height: spacing.xs),
              Text(
                lightSubtitle,
                style: typography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
            ],
            SizedBox(height: spacing.md),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            SizedBox(height: spacing.sm),
            ...infoRows,
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, bool isLight) {
    if (!isLight) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          task.status,
          style: TextStyle(
            color: statusColor,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          statusColor.withValues(alpha: 0.12),
          colors.surface,
        ),
        borderRadius: radius.borderSm,
        border: Border.all(
          color: statusColor.withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        task.status,
        style: typography.labelMedium.copyWith(
          color: _readableLightStatusTextColor(statusColor),
          fontWeight: FontWeight.w700,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        softWrap: true,
      ),
    );
  }

  Widget _buildShareButton(BuildContext context, bool isLight) {
    final colors = isLight ? context.tfColors : null;
    final spacing = isLight ? context.tfSpacing : null;

    return IconButton(
      icon: Icon(
        Icons.share,
        size: 18,
        color: isLight ? colors!.primary : Colors.blue[600],
      ),
      onPressed: onShare,
      tooltip: 'Compartilhar tarefa',
      visualDensity: isLight ? VisualDensity.compact : null,
      padding: isLight ? EdgeInsets.all(spacing!.xs) : EdgeInsets.zero,
      constraints: isLight
          ? const BoxConstraints(minWidth: 36, minHeight: 36)
          : const BoxConstraints(),
    );
  }

  Widget _buildActionsMenu(BuildContext context, bool isLight) {
    final colors = isLight ? context.tfColors : null;
    final spacing = isLight ? context.tfSpacing : null;

    PopupMenuItem<String> buildMenuItem({
      required String value,
      required IconData icon,
      required Color iconColor,
      required String label,
    }) {
      return PopupMenuItem<String>(
        value: value,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: iconColor),
            SizedBox(width: spacing?.sm ?? 8),
            Flexible(
              child: Text(
                label,
                softWrap: true,
              ),
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      icon: Icon(
        Icons.more_vert,
        size: 18,
        color: isLight ? colors!.textSecondary : Colors.grey,
      ),
      tooltip: isLight ? 'Mais ações' : null,
      padding: isLight ? EdgeInsets.all(spacing!.xs) : EdgeInsets.zero,
      constraints: isLight ? null : const BoxConstraints(),
      onSelected: _handleActionSelected,
      itemBuilder: (context) => [
        if (onEdit != null)
          buildMenuItem(
            value: 'edit',
            icon: Icons.edit,
            iconColor: isLight ? colors!.primary : Colors.blue,
            label: 'Editar',
          ),
        if (onDuplicate != null)
          buildMenuItem(
            value: 'duplicate',
            icon: Icons.copy,
            iconColor: isLight ? colors!.warning : Colors.orange,
            label: 'Duplicar',
          ),
        if (onCreateSubtask != null && task.isMainTask)
          buildMenuItem(
            value: 'subtask',
            icon: Icons.add_task,
            iconColor: isLight ? colors!.success : Colors.green,
            label: 'Inserir Subtarefa',
          ),
        if (onDelete != null)
          buildMenuItem(
            value: 'delete',
            icon: Icons.delete,
            iconColor: isLight ? colors!.danger : Colors.red,
            label: 'Excluir',
          ),
      ],
    );
  }

  List<Widget> _buildInfoRows(BuildContext context, bool isLight) {
    final executorDisplay = task.executor.isNotEmpty
        ? task.executor
        : (task.executores.isNotEmpty ? task.executores.join(', ') : '—');
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');

    return [
      _buildInfoRow(
        context,
        Icons.calendar_today_outlined,
        'Início',
        dateFmt.format(task.dataInicio),
        isLight,
      ),
      _buildInfoRow(
        context,
        Icons.calendar_today,
        'Fim',
        dateFmt.format(task.dataFim),
        isLight,
      ),
      if (task.locais.isNotEmpty)
        _buildInfoRow(
          context,
          Icons.place_outlined,
          'Local',
          task.locais.join(', '),
          isLight,
        ),
      _buildInfoRow(
        context,
        Icons.person_outline,
        'Executor',
        executorDisplay,
        isLight,
      ),
    ];
  }

  Widget _buildInfoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
    bool isLight,
  ) {
    if (!isLight) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14, color: Colors.grey[600]),
            const SizedBox(width: 6),
            Text(
              '$label: ',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ),
          ],
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(top: spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: colors.textSecondary),
          ),
          SizedBox(width: spacing.xs + 2),
          Expanded(
            child: Wrap(
              spacing: 0,
              runSpacing: spacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '$label: ',
                  style: typography.bodyMedium.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  value,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Modal para mostrar detalhes da frota
class _FleetDetailsModal extends StatelessWidget {
  final Frota frota;

  const _FleetDetailsModal({required this.frota});

  @override
  Widget build(BuildContext context) {
    final isLight = _isLightOnlyTheme(context);
    final isMobile = Responsive.isMobile(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final sections = _buildSections(context, isMobile, isLight);
    final closeButton = _buildCloseButton(context, isMobile, isLight);

    if (!isLight) {
      return Container(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildLegacyHeader(context, isMobile),
              SizedBox(height: isMobile ? 12 : 16),
              ...sections,
              SizedBox(height: isMobile ? 12 : 16),
              closeButton,
            ],
          ),
        ),
      );
    }

    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return _buildLightModalShell(
      context,
      header: _buildLightHeader(context, isMobile),
      body: Flexible(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? spacing.md : spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: sections,
          ),
        ),
      ),
      footer: Container(
        color: colors.surface,
        padding: EdgeInsets.fromLTRB(
          isMobile ? spacing.md : spacing.lg,
          spacing.sm,
          isMobile ? spacing.md : spacing.lg,
          spacing.md,
        ),
        child: closeButton,
      ),
    );
  }

  Widget _buildLightHeader(BuildContext context, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? spacing.md : spacing.lg,
        spacing.sm,
        spacing.sm,
        spacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: isMobile ? 40 : 44,
            height: isMobile ? 40 : 44,
            decoration: BoxDecoration(
              color: colors.infoBackground,
              borderRadius: radius.borderMd,
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Icon(
              Icons.directions_car,
              color: colors.primary,
              size: isMobile ? 22 : 24,
            ),
          ),
          SizedBox(width: isMobile ? spacing.sm : spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  frota.nome.trim().isNotEmpty
                      ? frota.nome
                      : 'Frota sem identificação',
                  style: (isMobile
                          ? typography.sectionTitle
                          : typography.sectionTitle.copyWith(fontSize: 18))
                      .copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  softWrap: true,
                ),
                SizedBox(height: spacing.xs),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.sm,
                    vertical: spacing.xxs + 1,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: radius.borderSm,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Text(
                    _getTipoVeiculoLabel(frota.tipoVeiculo),
                    style: typography.labelSmall.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: spacing.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  Icons.share,
                  color: colors.textSecondary,
                  size: 20,
                ),
                tooltip: 'Compartilhar dados da frota',
                onPressed: () => _shareFleetInfo(context),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                padding: EdgeInsets.all(spacing.xs),
              ),
              IconButton(
                icon: Icon(
                  Icons.close,
                  color: colors.textSecondary,
                  size: 20,
                ),
                tooltip: 'Fechar',
                onPressed: () => Navigator.of(context).pop(),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                padding: EdgeInsets.all(spacing.xs),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyHeader(BuildContext context, bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue[600]!, Colors.blue[400]!],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: isMobile ? 25 : 30,
            backgroundColor: Colors.white,
            child: Icon(
              Icons.directions_car,
              color: Colors.blue[600],
              size: isMobile ? 28 : 32,
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  frota.nome,
                  style: TextStyle(
                    fontSize: isMobile ? 16 : 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: isMobile ? 4 : 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _getTipoVeiculoLabel(frota.tipoVeiculo),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.share, color: Colors.white),
            onPressed: () => _shareFleetInfo(context),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSections(BuildContext context, bool isMobile, bool isLight) {
    final colors = isLight ? context.tfColors : null;
    final typography = isLight ? context.tfTypography : null;
    final spacing = isLight ? context.tfSpacing : null;
    final radius = isLight ? context.tfRadius : null;
    final sectionGap = isLight
        ? (isMobile ? spacing!.md : spacing!.lg)
        : (isMobile ? 12.0 : 16.0);

    final hasPlaca = frota.placa.trim().isNotEmpty;
    final placaDisplay = isLight && !hasPlaca ? 'Não informado' : frota.placa;
    final hasMarca = frota.marca != null &&
        (isLight ? frota.marca!.trim().isNotEmpty : frota.marca!.isNotEmpty);
    final hasRegional = frota.regional != null &&
        (!isLight || frota.regional!.trim().isNotEmpty);
    final hasDivisao = frota.divisao != null &&
        (!isLight || frota.divisao!.trim().isNotEmpty);
    final hasSegmento = frota.segmento != null &&
        (!isLight || frota.segmento!.trim().isNotEmpty);
    final hasObservacoes = frota.observacoes != null &&
        (isLight
            ? frota.observacoes!.trim().isNotEmpty
            : frota.observacoes!.isNotEmpty);

    final orgItems = <Widget>[
      if (hasRegional)
        _buildInfoItem(
          context,
          Icons.location_city,
          'Regional',
          frota.regional!,
          isMobile,
          isLight: isLight,
        ),
      if (hasDivisao)
        _buildInfoItem(
          context,
          Icons.business_center,
          'Divisão',
          frota.divisao!,
          isMobile,
          isLight: isLight,
        ),
      if (hasSegmento)
        _buildInfoItem(
          context,
          Icons.category,
          'Segmento',
          frota.segmento!,
          isMobile,
          isLight: isLight,
        ),
    ];

    return [
      _buildInfoSection(
        context,
        'Informações do Veículo',
        [
          _buildInfoItem(
            context,
            Icons.badge,
            'Placa',
            placaDisplay,
            isMobile,
            isLight: isLight,
            showCopyButton: isLight ? hasPlaca : true,
          ),
          if (hasMarca)
            _buildInfoItem(
              context,
              Icons.business,
              'Marca',
              frota.marca!,
              isMobile,
              isLight: isLight,
              showCopyButton: true,
            ),
          _buildInfoItem(
            context,
            Icons.directions_car,
            'Tipo',
            _getTipoVeiculoLabel(frota.tipoVeiculo),
            isMobile,
            isLight: isLight,
          ),
        ],
        isMobile,
        isLight,
      ),
      SizedBox(height: sectionGap),
      _buildInfoSection(
        context,
        'Organizacional',
        orgItems.isNotEmpty || !isLight
            ? orgItems
            : [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(spacing!.md),
                  decoration: BoxDecoration(
                    color: colors!.surfaceSecondary,
                    borderRadius: radius!.borderSm,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      SizedBox(width: spacing.sm),
                      Expanded(
                        child: Text(
                          'Nenhuma informação organizacional cadastrada',
                          style: typography!.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
        isMobile,
        isLight,
      ),
      SizedBox(height: sectionGap),
      _buildInfoSection(
        context,
        'Status',
        [
          _buildInfoItem(
            context,
            isLight && !frota.ativo ? Icons.cancel_outlined : Icons.check_circle,
            'Status',
            frota.ativo ? 'Ativo' : 'Inativo',
            isMobile,
            isLight: isLight,
            valueColor: frota.ativo ? Colors.green : Colors.red,
            iconBgColor: isLight
                ? (frota.ativo
                    ? colors!.successBackground
                    : colors!.dangerBackground)
                : null,
            iconColor: isLight
                ? (frota.ativo
                    ? TFPrimitiveColors.green700
                    : TFPrimitiveColors.red700)
                : null,
            customValue: isLight
                ? _buildLightStatusPill(
                    context,
                    label: frota.ativo ? 'Ativo' : 'Inativo',
                    bgColor: frota.ativo
                        ? colors!.successBackground
                        : colors!.dangerBackground,
                    fgColor: frota.ativo
                        ? TFPrimitiveColors.green700
                        : TFPrimitiveColors.red700,
                    borderColor: (frota.ativo ? colors.success : colors.danger)
                        .withValues(alpha: 0.35),
                  )
                : null,
          ),
          if (frota.emManutencao)
            _buildInfoItem(
              context,
              Icons.build,
              'Manutenção',
              'Em Manutenção',
              isMobile,
              isLight: isLight,
              valueColor: Colors.orange,
              iconBgColor: isLight ? colors!.warningBackground : null,
              iconColor: isLight ? TFPrimitiveColors.amber700 : null,
              customValue: isLight
                  ? _buildLightStatusPill(
                      context,
                      label: 'Em Manutenção',
                      bgColor: colors!.warningBackground,
                      fgColor: colors.warningForeground,
                      borderColor: colors.warning.withValues(alpha: 0.45),
                    )
                  : null,
            ),
        ],
        isMobile,
        isLight,
      ),
      if (hasObservacoes) ...[
        SizedBox(height: sectionGap),
        _buildInfoSection(
          context,
          'Observações',
          [
            if (isLight)
              Text(
                frota.observacoes!,
                style: typography!.bodyMedium.copyWith(
                  color: colors!.textPrimary,
                  height: 1.45,
                ),
                softWrap: true,
              )
            else
              Padding(
                padding: EdgeInsets.all(isMobile ? 8 : 10),
                child: Text(
                  frota.observacoes!,
                  style: TextStyle(
                    fontSize: isMobile ? 13 : 14,
                    color: Colors.grey[700],
                  ),
                ),
              ),
          ],
          isMobile,
          isLight,
        ),
      ],
    ];
  }

  Widget _buildCloseButton(BuildContext context, bool isMobile, bool isLight) {
    final colors = isLight ? context.tfColors : null;
    final typography = isLight ? context.tfTypography : null;
    final spacing = isLight ? context.tfSpacing : null;
    final radius = isLight ? context.tfRadius : null;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () => Navigator.of(context).pop(),
        style: ElevatedButton.styleFrom(
          padding: isLight
              ? EdgeInsets.symmetric(
                  vertical: isMobile ? spacing!.md : spacing!.md + 2,
                  horizontal: spacing.lg,
                )
              : EdgeInsets.symmetric(vertical: isMobile ? 12 : 14),
          shape: RoundedRectangleBorder(
            borderRadius:
                isLight ? radius!.borderSm : BorderRadius.circular(10),
          ),
          backgroundColor: isLight ? colors!.primary : Colors.blue[600],
          foregroundColor: isLight ? colors!.primaryForeground : Colors.white,
          elevation: isLight ? 0 : 2,
        ),
        child: Text(
          'Fechar',
          style: isLight
              ? typography!.labelLarge.copyWith(color: colors!.primaryForeground)
              : TextStyle(
                  fontSize: isMobile ? 14 : 16,
                  fontWeight: FontWeight.w600,
                ),
        ),
      ),
    );
  }

  Widget _buildLightStatusPill(
    BuildContext context, {
    required String label,
    required Color bgColor,
    required Color fgColor,
    required Color borderColor,
  }) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius.borderSm,
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: typography.labelMedium.copyWith(
          color: fgColor,
          fontWeight: FontWeight.w700,
        ),
        softWrap: true,
      ),
    );
  }

  String _getTipoVeiculoLabel(String tipo) {
    switch (tipo) {
      case 'CARRO_LEVE':
        return 'Carro Leve';
      case 'MUNCK':
        return 'Munck';
      case 'TRATOR':
        return 'Trator';
      case 'CAMINHAO':
        return 'Caminhão';
      case 'PICKUP':
        return 'Pickup';
      case 'VAN':
        return 'Van';
      case 'MOTO':
        return 'Moto';
      case 'ONIBUS':
        return 'Ônibus';
      case 'OUTRO':
        return 'Outro';
      default:
        return tipo;
    }
  }

  Widget _buildInfoSection(
    BuildContext context,
    String title,
    List<Widget> items,
    bool isMobile,
    bool isLight,
  ) {
    final colors = isLight ? context.tfColors : null;
    final typography = isLight ? context.tfTypography : null;
    final spacing = isLight ? context.tfSpacing : null;
    final radius = isLight ? context.tfRadius : null;

    return Container(
      padding: EdgeInsets.all(
        isLight
            ? (isMobile ? spacing!.md : spacing!.lg)
            : (isMobile ? 12 : 14),
      ),
      decoration: BoxDecoration(
        color: isLight
            ? colors!.background
            : (Theme.of(context).brightness == Brightness.dark
                ? context.tfColors.surfaceElevated
                : Colors.white),
        borderRadius: isLight ? radius!.borderMd : BorderRadius.circular(12),
        boxShadow: isLight
            ? null
            : [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
        border: Border.all(
          color: isLight
              ? colors!.borderSubtle
              : (Theme.of(context).brightness == Brightness.dark
                  ? context.tfColors.borderSubtle
                  : Colors.grey[200]!),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: isLight
                ? typography!.cardTitle.copyWith(
                    color: colors!.textPrimary,
                    fontWeight: FontWeight.w700,
                  )
                : TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
          ),
          SizedBox(
            height: isLight
                ? (isMobile ? spacing!.sm : spacing!.md)
                : (isMobile ? 8 : 10),
          ),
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
    required bool isLight,
    Color? valueColor,
    bool showCopyButton = false,
    Widget? customValue,
    Color? iconBgColor,
    Color? iconColor,
  }) {
    final colors = isLight ? context.tfColors : null;
    final typography = isLight ? context.tfTypography : null;
    final spacing = isLight ? context.tfSpacing : null;
    final radius = isLight ? context.tfRadius : null;
    final canCopy = showCopyButton &&
        value != 'Não informado' &&
        (!isLight || value.trim().isNotEmpty);

    return Padding(
      padding: EdgeInsets.only(
        bottom: isLight
            ? (isMobile ? spacing!.sm : spacing!.md)
            : (isMobile ? 8 : 10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(
              isLight
                  ? (isMobile ? spacing!.xs + 2 : spacing!.sm - 1)
                  : (isMobile ? 6 : 7),
            ),
            decoration: BoxDecoration(
              color: isLight
                  ? (iconBgColor ?? colors!.infoBackground)
                  : Colors.blue[50],
              borderRadius:
                  isLight ? radius!.borderSm : BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              size: isMobile ? 16 : 18,
              color: isLight
                  ? (iconColor ?? colors!.primary)
                  : Colors.blue[700],
            ),
          ),
          SizedBox(
            width: isLight
                ? (isMobile ? spacing!.sm + 2 : spacing!.md)
                : (isMobile ? 10 : 12),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: isLight
                      ? typography!.labelSmall.copyWith(
                          color: colors!.textSecondary,
                          fontWeight: FontWeight.w600,
                        )
                      : TextStyle(
                          fontSize: isMobile ? 11 : 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                ),
                SizedBox(height: isLight ? spacing!.xxs : (isMobile ? 2 : 3)),
                customValue ??
                    Text(
                      value,
                      style: isLight
                          ? typography!.bodyLarge.copyWith(
                              color: colors!.textPrimary,
                              fontWeight: FontWeight.w600,
                            )
                          : TextStyle(
                              fontSize: isMobile ? 13 : 14,
                              color: valueColor ?? Colors.grey[800],
                              fontWeight: FontWeight.w600,
                            ),
                      softWrap: isLight ? true : null,
                      maxLines: isLight ? null : 2,
                      overflow: isLight ? null : TextOverflow.ellipsis,
                    ),
              ],
            ),
          ),
          if (canCopy)
            Padding(
              padding: EdgeInsets.only(left: isLight ? spacing!.xs : 8),
              child: Builder(
                builder: (context) {
                  final copyControl = InkWell(
                    onTap: () async {
                      await _copyToClipboard(context, value, label);
                    },
                    borderRadius:
                        isLight ? radius!.borderSm : BorderRadius.circular(4),
                    child: isLight
                        ? Container(
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.copy,
                              size: isMobile ? 16 : 18,
                              color: colors!.primary,
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.copy,
                              size: isMobile ? 16 : 18,
                              color: Colors.blue[600],
                            ),
                          ),
                  );
                  return isLight
                      ? Tooltip(message: 'Copiar $label', child: copyControl)
                      : copyControl;
                },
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

  void _shareFleetInfo(BuildContext context) {
    final buffer = StringBuffer();
    buffer.writeln('🚗 Dados da Frota\n');
    buffer.writeln('📝 Nome: ${frota.nome}');
    if (frota.marca != null && frota.marca!.isNotEmpty) {
      buffer.writeln('🏭 Marca: ${frota.marca}');
    }
    buffer.writeln('🔢 Placa: ${frota.placa}');
    buffer.writeln('🚙 Tipo: ${_getTipoVeiculoLabel(frota.tipoVeiculo)}');
    if (frota.regional != null) {
      buffer.writeln('📍 Regional: ${frota.regional}');
    }
    if (frota.divisao != null) {
      buffer.writeln('🏢 Divisão: ${frota.divisao}');
    }
    if (frota.segmento != null) {
      buffer.writeln('📂 Segmento: ${frota.segmento}');
    }
    buffer.writeln('✅ Status: ${frota.ativo ? 'Ativo' : 'Inativo'}');
    if (frota.emManutencao) {
      buffer.writeln('🔧 Manutenção: Em Manutenção');
    }
    if (frota.observacoes != null && frota.observacoes!.isNotEmpty) {
      buffer.writeln('\n📄 Observações:');
      buffer.writeln('   ${frota.observacoes}');
    }

    Share.share(
      buffer.toString(),
      subject: 'Frota - ${frota.nome}',
    ).catchError((error) {
      print('Erro ao compartilhar: $error');
    });
  }
}

// Modal para mostrar tarefas da frota
class _FleetTasksModal extends StatefulWidget {
  final Frota frota;
  final List<Task> tasks;
  final DateTime startDate;
  final DateTime endDate;
  final Widget Function(Task) buildTaskCard;
  final Color Function(String) getStatusColor;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;

  const _FleetTasksModal({
    required this.frota,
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
  State<_FleetTasksModal> createState() => _FleetTasksModalState();
}

class _FleetTasksModalState extends State<_FleetTasksModal> {
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPreviousPage() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _goToNextPage() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildPageView({EdgeInsets? pagePadding}) {
    return PageView.builder(
      controller: _pageController,
      itemCount: widget.tasks.length,
      onPageChanged: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      itemBuilder: (context, index) {
        return SingleChildScrollView(
          padding: pagePadding,
          child: widget.buildTaskCard(widget.tasks[index]),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isMobile, bool isLight) {
    final emptyDescription =
        '${widget.frota.nome} não possui atividades no período selecionado';
    if (!isLight) {
      return Center(
        child: Text(emptyDescription, textAlign: TextAlign.center),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? spacing.lg : spacing.xl),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: radius.borderMd,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_busy_outlined,
              size: 24,
              color: colors.textSecondary,
            ),
          ),
          SizedBox(height: spacing.sm),
          Text(
            'Nenhuma atividade no período',
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: spacing.xs),
          Text(
            emptyDescription,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationRow(
    BuildContext context,
    bool isLight,
    int safeIndex,
  ) {
    final tasks = widget.tasks;
    final colors = isLight ? context.tfColors : null;
    final radius = isLight ? context.tfRadius : null;

    final dots = List.generate(
      tasks.length,
      (index) => Container(
        width: isLight && index == safeIndex ? 16 : 8,
        height: 8,
        margin: EdgeInsets.symmetric(horizontal: isLight ? 3 : 4),
        decoration: isLight
            ? BoxDecoration(
                borderRadius: radius!.borderFull,
                color: index == safeIndex
                    ? colors!.primary
                    : colors!.borderDefault,
              )
            : BoxDecoration(
                shape: BoxShape.circle,
                color:
                    index == safeIndex ? Colors.blue[600] : Colors.grey[300],
              ),
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: isLight ? 'Atividade anterior' : null,
          color: isLight ? colors!.textPrimary : null,
          disabledColor: isLight ? colors!.textDisabled : null,
          onPressed: safeIndex > 0 ? _goToPreviousPage : null,
        ),
        if (isLight)
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: dots,
              ),
            ),
          )
        else
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: dots,
              ),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: isLight ? 'Próxima atividade' : null,
          color: isLight ? colors!.textPrimary : null,
          disabledColor: isLight ? colors!.textDisabled : null,
          onPressed: safeIndex < tasks.length - 1 ? _goToNextPage : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = _isLightOnlyTheme(context);
    final isMobile = Responsive.isMobile(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final tasks = widget.tasks;
    final safeIndex =
        tasks.isEmpty ? 0 : _currentIndex.clamp(0, tasks.length - 1);
    final countText =
        '${tasks.length} atividade${tasks.length != 1 ? 's' : ''} no período';
    final pageCounterText = '${safeIndex + 1} de ${tasks.length}';

    if (!isLight) {
      return Container(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.9,
        ),
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Atividades de ${widget.frota.nome}',
                    style: TextStyle(
                      fontSize: isMobile ? 18 : 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 8 : 12),
            Text(
              countText,
              style: TextStyle(
                fontSize: isMobile ? 12 : 14,
                color: Colors.grey[600],
              ),
            ),
            if (tasks.length > 1) ...[
              const SizedBox(height: 4),
              Text(
                pageCounterText,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
            SizedBox(height: isMobile ? 12 : 16),
            Expanded(
              child: tasks.isEmpty
                  ? _buildEmptyState(context, isMobile, false)
                  : tasks.length > 1
                      ? _buildPageView()
                      : SingleChildScrollView(
                          child: widget.buildTaskCard(tasks.first),
                        ),
            ),
            if (tasks.length > 1) ...[
              SizedBox(height: isMobile ? 12 : 16),
              _buildPaginationRow(context, false, safeIndex),
            ],
          ],
        ),
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final contentPadding = EdgeInsets.all(isMobile ? spacing.md : spacing.lg);

    return _buildLightModalShell(
      context,
      header: Padding(
        padding: EdgeInsets.fromLTRB(
          isMobile ? spacing.md : spacing.lg,
          spacing.sm,
          spacing.sm,
          spacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Atividades de ${widget.frota.nome}',
                    style: (isMobile
                            ? typography.sectionTitle
                            : typography.pageTitle.copyWith(fontSize: 20))
                        .copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                ),
                SizedBox(width: spacing.xs),
                IconButton(
                  icon: Icon(Icons.close, color: colors.textSecondary),
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  countText,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                if (tasks.length > 1)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: radius.borderFull,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      pageCounterText,
                      style: typography.labelSmall.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      body: tasks.isEmpty
          ? Flexible(
              child: SingleChildScrollView(
                padding: contentPadding,
                child: _buildEmptyState(context, isMobile, true),
              ),
            )
          : tasks.length == 1
              ? Flexible(
                  child: SingleChildScrollView(
                    padding: contentPadding,
                    child: widget.buildTaskCard(tasks.first),
                  ),
                )
              : Expanded(
                  child: _buildPageView(pagePadding: contentPadding),
                ),
      footer: tasks.length > 1
          ? Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? spacing.sm : spacing.lg,
                vertical: spacing.sm,
              ),
              child: _buildPaginationRow(context, true, safeIndex),
            )
          : null,
    );
  }
}

/// Larguras das 7 colunas da tabela de frota no tema Claro.
@immutable
class FleetScheduleColumnWidths {
  final double regional;
  final double divisao;
  final double propriedade;
  final double tipo;
  final double placa;
  final double tarefas;
  final double nome;

  const FleetScheduleColumnWidths({
    required this.regional,
    required this.divisao,
    required this.propriedade,
    required this.tipo,
    required this.placa,
    required this.tarefas,
    required this.nome,
  });

  /// Larguras padrão desktop (soma = 720px, compatível com `_kFleetFullTableWidth`).
  static const FleetScheduleColumnWidths standard = FleetScheduleColumnWidths(
    regional: 100,
    divisao: 100,
    propriedade: 95,
    tipo: 100,
    placa: 95,
    tarefas: 80,
    nome: 150,
  );

  /// Larguras compactas para tablet (soma = 650px, reduzindo rolagem horizontal).
  static const FleetScheduleColumnWidths compactTablet =
      FleetScheduleColumnWidths(
    regional: 88,
    divisao: 88,
    propriedade: 84,
    tipo: 88,
    placa: 86,
    tarefas: 78,
    nome: 138,
  );

  /// Larguras compactas para mobile (soma = 580px, reduzindo o deslocamento em 320/200).
  static const FleetScheduleColumnWidths compactMobile =
      FleetScheduleColumnWidths(
    regional: 72,
    divisao: 76,
    propriedade: 76,
    tipo: 76,
    placa: 80,
    tarefas: 74,
    nome: 126,
  );

  double get total =>
      regional + divisao + propriedade + tipo + placa + tarefas + nome;
}

/// Métricas, tokens e detecção exclusiva do tema Claro para [FleetScheduleView].
///
/// Temas Escuro e AXIA permanecem no caminho legado sem alterações.
abstract final class FleetScheduleLightPresentation {
  static const Key compactToolbarKey = Key('fleet_schedule_compact_toolbar');
  static const Key desktopGanttCommandClusterKey =
      Key('fleet_schedule_desktop_gantt_commands');
  static const Key tableHorizontalScrollKey =
      Key('fleet_schedule_table_horizontal_scroll');
  static const Key mainHorizontalScrollKey =
      Key('fleet_schedule_main_horizontal_scroll');
  static const Key emptyStateKey = Key('fleet_schedule_empty_state');

  /// Destaque de conflito de frota (preto com texto branco — regra do domínio).
  static const Color conflictRowBackground = Colors.black87;
  static const Color conflictTextColor = Colors.white;

  static bool isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue;
    return !isAxia;
  }

  static double textScaleOf(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
  }

  /// Altura sincronizada de linha (Tabela e Gantt) adaptada à escala de fonte.
  static double rowHeight(BuildContext context) {
    final scale = textScaleOf(context);
    return (32.0 + (scale - 1.0) * 18.0).roundToDouble();
  }

  /// Altura sincronizada da faixa superior (FROTA / Meses do Gantt).
  static double monthHeaderHeight(BuildContext context) {
    final scale = textScaleOf(context);
    return (30.0 + (scale - 1.0) * 10.0).roundToDouble();
  }

  /// Altura sincronizada do cabeçalho de colunas da tabela e dias do Gantt.
  static double dayHeaderHeight(BuildContext context) {
    final scale = textScaleOf(context);
    return (Responsive.kActivitiesHeaderRowHeight + (scale - 1.0) * 12.0)
        .roundToDouble();
  }

  /// Larguras das colunas no tema Claro.
  /// No desktop preserva 720px padrão; em mobile/tablet reduz folga morta e
  /// compacta proporcionalmente as colunas para encurtar o deslocamento horizontal.
  static FleetScheduleColumnWidths columnWidths(
    BuildContext context, {
    required bool isCompact,
  }) {
    if (!isCompact) return FleetScheduleColumnWidths.standard;
    if (Responsive.isMobile(context)) {
      return FleetScheduleColumnWidths.compactMobile;
    }
    return FleetScheduleColumnWidths.compactTablet;
  }

  /// Largura de coluna por dia no modo mobile/tablet com rolagem horizontal.
  static double compactDayWidth(
    BuildContext context, {
    required String fitMode,
    required int daysCount,
    required double viewportWidth,
  }) {
    final isMobile = Responsive.isMobile(context);
    final safeDays = daysCount > 0 ? daysCount : 1;
    switch (fitMode) {
      case 'compact':
        return isMobile ? 24.0 : 26.0;
      case 'expanded':
        return isMobile ? 44.0 : 48.0;
      case 'fit':
        return ((viewportWidth - 8.0) / safeDays).clamp(22.0, 64.0);
      case 'standard':
      default:
        return isMobile ? 28.0 : 30.0;
    }
  }

  static String formatMonthFullName(DateTime date) {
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

  static String tipoVeiculoLabel(String tipo) {
    switch (tipo) {
      case 'CARRO_LEVE':
        return 'Carro Leve';
      case 'MUNCK':
        return 'Munck';
      case 'TRATOR':
        return 'Trator';
      case 'CAMINHAO':
        return 'Caminhão';
      case 'PICKUP':
        return 'Pickup';
      case 'VAN':
        return 'Van';
      case 'MOTO':
        return 'Moto';
      case 'ONIBUS':
        return 'Ônibus';
      case 'OUTRO':
        return 'Outro';
      default:
        return tipo;
    }
  }
}

/// Conjunto de comandos existentes do Gantt (escala, atualizar, local/tarefa e textos)
/// reutilizado na faixa superior do Gantt (desktop) e na barra fixa compacta (mobile/tablet).
class FleetScheduleCommandCluster extends StatelessWidget {
  final String ganttFitMode;
  final bool isRefreshing;
  final bool showOnlyLocalText;
  final bool showSegmentTexts;
  final ValueChanged<String> onSelectFitMode;
  final VoidCallback onRefresh;
  final VoidCallback onToggleOnlyLocalText;
  final VoidCallback onToggleSegmentTexts;
  final bool compact;

  const FleetScheduleCommandCluster({
    super.key,
    required this.ganttFitMode,
    required this.isRefreshing,
    required this.showOnlyLocalText,
    required this.showSegmentTexts,
    required this.onSelectFitMode,
    required this.onRefresh,
    required this.onToggleOnlyLocalText,
    required this.onToggleSegmentTexts,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    final double iconSize = compact ? 17.5 : 16.5;
    final BoxConstraints buttonConstraints = compact
        ? const BoxConstraints(minWidth: 32, minHeight: 30)
        : const BoxConstraints(minWidth: 28, minHeight: 24);
    final ButtonStyle iconButtonStyle = IconButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: compact ? const Size(32, 30) : const Size(28, 24),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          tooltip: 'Ajuste temporal do Gantt',
          padding: EdgeInsets.zero,
          initialValue: ganttFitMode,
          onSelected: onSelectFitMode,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'standard', child: Text('Escala padrão')),
            PopupMenuItem(value: 'fit', child: Text('Ajustar período à tela')),
            PopupMenuItem(value: 'compact', child: Text('Visualização compacta')),
            PopupMenuItem(
              value: 'expanded',
              child: Text('Visualização ampliada'),
            ),
          ],
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 7 : 5,
              vertical: compact ? 5 : 4,
            ),
            decoration: BoxDecoration(
              color: ganttFitMode != 'standard'
                  ? colors.infoBackground
                  : Colors.transparent,
              borderRadius: radius.borderXs,
            ),
            child: Icon(
              Icons.fit_screen_outlined,
              size: iconSize,
              color: ganttFitMode == 'standard'
                  ? colors.textSecondary
                  : TFPrimitiveColors.navy800,
            ),
          ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message: 'Atualizar dados',
          child: isRefreshing
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 5),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(Icons.refresh, size: iconSize),
                  color: colors.textSecondary,
                  style: iconButtonStyle,
                  constraints: buttonConstraints,
                  onPressed: onRefresh,
                ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message:
              showOnlyLocalText ? 'Mostrar local e tarefa' : 'Mostrar só local',
          child: IconButton(
            icon: Icon(
              showOnlyLocalText ? Icons.location_on : Icons.location_on_outlined,
              size: iconSize,
              color: showOnlyLocalText
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
            style: iconButtonStyle,
            constraints: buttonConstraints,
            onPressed: onToggleOnlyLocalText,
          ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message: showSegmentTexts ? 'Ocultar textos' : 'Mostrar textos',
          child: IconButton(
            icon: Icon(
              showSegmentTexts ? Icons.text_fields : Icons.text_fields_outlined,
              size: iconSize,
              color: showSegmentTexts
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
            style: iconButtonStyle,
            constraints: buttonConstraints,
            onPressed: onToggleSegmentTexts,
          ),
        ),
      ],
    );
  }
}

/// Barra compacta fixa no topo (apenas mobile/tablet no tema Claro) para manter
/// contexto de frota e comandos existentes sempre acessíveis sem rolar horizontalmente.
class FleetScheduleCompactToolbar extends StatelessWidget {
  final int fleetCount;
  final String ganttFitMode;
  final bool isRefreshing;
  final bool showOnlyLocalText;
  final bool showSegmentTexts;
  final ValueChanged<String> onSelectFitMode;
  final VoidCallback onRefresh;
  final VoidCallback onToggleOnlyLocalText;
  final VoidCallback onToggleSegmentTexts;

  const FleetScheduleCompactToolbar({
    super.key,
    required this.fleetCount,
    required this.ganttFitMode,
    required this.isRefreshing,
    required this.showOnlyLocalText,
    required this.showSegmentTexts,
    required this.onSelectFitMode,
    required this.onRefresh,
    required this.onToggleOnlyLocalText,
    required this.onToggleSegmentTexts,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;

    return Container(
      key: FleetScheduleLightPresentation.compactToolbarKey,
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
        spacing: 6,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'FROTA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: colors.textSecondary,
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy800.withValues(alpha: 0.10),
                  borderRadius: radius.borderFull,
                  border: Border.all(
                    color: TFPrimitiveColors.navy800.withValues(alpha: 0.18),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$fleetCount',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: TFPrimitiveColors.navy800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ),
          FleetScheduleCommandCluster(
            ganttFitMode: ganttFitMode,
            isRefreshing: isRefreshing,
            showOnlyLocalText: showOnlyLocalText,
            showSegmentTexts: showSegmentTexts,
            onSelectFitMode: onSelectFitMode,
            onRefresh: onRefresh,
            onToggleOnlyLocalText: onToggleOnlyLocalText,
            onToggleSegmentTexts: onToggleSegmentTexts,
            compact: true,
          ),
        ],
      ),
    );
  }
}

/// Cabeçalho navy de 7 colunas da tabela de frota no tema Claro, mantendo títulos
/// completos legíveis mesmo em escalas de 160%/200%.
class FleetScheduleHeaderBar extends StatelessWidget {
  final double height;
  final FleetScheduleColumnWidths columnWidths;

  const FleetScheduleHeaderBar({
    super.key,
    required this.height,
    required this.columnWidths,
  });

  @override
  Widget build(BuildContext context) {
    return ActivityTableStyle.columnHeaderContainer(
      height: height,
      child: Row(
        children: [
          _buildCell('REGIONAL', columnWidths.regional, Alignment.centerLeft),
          _buildCell('DIVISÃO', columnWidths.divisao, Alignment.centerLeft),
          _buildCell(
            'PROPRIEDADE',
            columnWidths.propriedade,
            Alignment.centerLeft,
          ),
          _buildCell('TIPO', columnWidths.tipo, Alignment.centerLeft),
          _buildCell('PLACA', columnWidths.placa, Alignment.centerLeft),
          _buildCell('TAREFAS', columnWidths.tarefas, Alignment.center),
          _buildCell(
            'NOME',
            columnWidths.nome,
            Alignment.centerRight,
            showRightDivider: false,
          ),
        ],
      ),
    );
  }

  Widget _buildCell(
    String text,
    double width,
    Alignment alignment, {
    bool showRightDivider = true,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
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
              fontSize: 10.5,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha da tabela de frotas no tema Claro com tipografia tabular legível,
/// tooltips para textos longos, destaque OFICINA e contraste preservado em conflitos.
class FleetScheduleTableRow extends StatelessWidget {
  final FleetTaskRow row;
  final FleetScheduleColumnWidths columnWidths;
  final bool hasConflict;
  final bool hasOficinaToday;
  final bool isHovered;
  final VoidCallback onShowTasks;
  final VoidCallback onShowDetails;

  const FleetScheduleTableRow({
    super.key,
    required this.row,
    required this.columnWidths,
    required this.hasConflict,
    this.hasOficinaToday = false,
    this.isHovered = false,
    required this.onShowTasks,
    required this.onShowDetails,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    final frota = row.frota;

    final baseBg = hasConflict
        ? FleetScheduleLightPresentation.conflictRowBackground
        : (row.tasks.isNotEmpty ? colors.surface : colors.background);
    final bg = (!hasConflict && isHovered)
        ? Color.alphaBlend(
            TFPrimitiveColors.navy800.withValues(alpha: 0.06),
            baseBg,
          )
        : baseBg;
    final textColor = hasConflict
        ? FleetScheduleLightPresentation.conflictTextColor
        : colors.textPrimary;
    final subtleCellBorder = Border(
      right: BorderSide(
        color: hasConflict
            ? Colors.white.withValues(alpha: 0.16)
            : colors.borderSubtle,
        width: 0.5,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: ActivityTableStyle.taskRowHorizontalBorder(context),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTextCell(
                text: frota.regional ?? '-',
                width: columnWidths.regional,
                color: textColor,
                border: subtleCellBorder,
                isBold: hasConflict,
              ),
              _buildTextCell(
                text: frota.divisao ?? '-',
                width: columnWidths.divisao,
                color: textColor,
                border: subtleCellBorder,
                isBold: hasConflict,
              ),
              _buildTextCell(
                text: Frota.getPropriedadeLabel(frota.propriedade),
                width: columnWidths.propriedade,
                color: textColor,
                border: subtleCellBorder,
                isBold: hasConflict,
              ),
              _buildTextCell(
                text: FleetScheduleLightPresentation.tipoVeiculoLabel(
                  frota.tipoVeiculo,
                ),
                width: columnWidths.tipo,
                color: textColor,
                border: subtleCellBorder,
                isBold: hasConflict,
              ),
              _buildTextCell(
                text: frota.placa.trim().isNotEmpty ? frota.placa : '-',
                width: columnWidths.placa,
                color: textColor,
                border: subtleCellBorder,
                isBold: hasConflict,
              ),
              Container(
                width: columnWidths.tarefas,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(border: subtleCellBorder),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        row.tasks.length.toString(),
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.15,
                          fontWeight: (hasConflict || row.tasks.isNotEmpty)
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: hasConflict
                              ? FleetScheduleLightPresentation.conflictTextColor
                              : (row.tasks.isNotEmpty
                                  ? colors.textPrimary
                                  : colors.textSecondary),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (row.tasks.isNotEmpty) ...[
                      const SizedBox(width: 3),
                      Semantics(
                        button: true,
                        label: 'Ver atividades de ${frota.nome}',
                        child: Tooltip(
                          message: 'Ver atividades',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: radius.borderXs,
                              hoverColor: colors.hover,
                              focusColor: colors.focus,
                              onTap: onShowTasks,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.visibility,
                                  size: 16,
                                  color: hasConflict
                                      ? Colors.white
                                      : colors.primary,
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
              SizedBox(
                width: columnWidths.nome,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Tooltip(
                          message: frota.nome.trim(),
                          waitDuration: const Duration(milliseconds: 450),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: hasOficinaToday ? 5 : 2,
                              vertical: hasOficinaToday ? 2 : 0,
                            ),
                            decoration: hasOficinaToday
                                ? BoxDecoration(
                                    color: colors.danger,
                                    borderRadius: radius.borderXs,
                                  )
                                : null,
                            child: Text(
                              frota.nome,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.15,
                                fontWeight: (hasConflict || hasOficinaToday)
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: (hasOficinaToday || hasConflict)
                                    ? Colors.white
                                    : colors.textPrimary,
                              ),
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Semantics(
                        button: true,
                        label: 'Ver dados da frota ${frota.nome}',
                        child: Tooltip(
                          message: 'Ver dados da frota',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: radius.borderXs,
                              hoverColor: colors.hover,
                              focusColor: colors.focus,
                              onTap: onShowDetails,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.visibility,
                                  size: 16,
                                  color: hasConflict
                                      ? Colors.white
                                      : colors.primary,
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
            ],
          ),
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
      ),
    );
  }

  Widget _buildTextCell({
    required String text,
    required double width,
    required Color color,
    required Border border,
    required bool isBold,
  }) {
    final trimmed = text.trim();
    final displayText = trimmed.isEmpty ? '-' : text;
    Widget textWidget = Text(
      displayText,
      style: TextStyle(
        fontSize: 11.5,
        height: 1.15,
        fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.left,
    );

    if (displayText != '-') {
      textWidget = Tooltip(
        message: trimmed,
        waitDuration: const Duration(milliseconds: 450),
        child: textWidget,
      );
    }

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(border: border),
      alignment: Alignment.centerLeft,
      child: textWidget,
    );
  }
}

/// Faixa superior de meses mesclados do Gantt de Frota no tema Claro.
/// Separa os comandos à direita (no desktop) para evitar sobreposição sobre os meses.
class FleetScheduleMonthHeaderStrip extends StatelessWidget {
  final List<DateTime> days;
  final double dayWidth;
  final double height;
  final ScrollController? horizontalScrollController;
  final bool needsScroll;
  final Widget? trailingCommands;

  const FleetScheduleMonthHeaderStrip({
    super.key,
    required this.days,
    required this.dayWidth,
    required this.height,
    this.horizontalScrollController,
    required this.needsScroll,
    this.trailingCommands,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final totalWidth = days.length * dayWidth;
    final innerHeight = (height - 1.0).clamp(1.0, double.infinity);

    final monthStack = SizedBox(
      width: totalWidth,
      height: innerHeight,
      child: Stack(
        alignment: Alignment.topLeft,
        fit: StackFit.loose,
        children: _buildMonthSegments(colors),
      ),
    );

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: horizontalScrollController != null
                  ? SingleChildScrollView(
                      controller: horizontalScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: needsScroll
                          ? const AlwaysScrollableScrollPhysics()
                          : const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      child: monthStack,
                    )
                  : monthStack,
            ),
          ),
          if (trailingCommands != null) trailingCommands!,
        ],
      ),
    );
  }

  List<Widget> _buildMonthSegments(TFSemanticColors colors) {
    final segments = <Widget>[];
    DateTime? currentMonthDate;
    int startIndex = 0;

    void addSegment(DateTime monthDate, int start, int endExclusive) {
      final monthWidth = (endExclusive - start) * dayWidth;
      final monthOffset = start * dayWidth;
      final label =
          FleetScheduleLightPresentation.formatMonthFullName(monthDate);
      final labelWidget = Tooltip(
        message: label,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.0,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      );

      segments.add(
        Positioned(
          left: monthOffset,
          top: 0,
          bottom: 0,
          width: monthWidth,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                right: BorderSide(color: colors.borderDefault, width: 1),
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
      if (currentMonthDate == null ||
          day.month != currentMonthDate.month ||
          day.year != currentMonthDate.year) {
        if (currentMonthDate != null) {
          addSegment(currentMonthDate, startIndex, i);
        }
        currentMonthDate = day;
        startIndex = i;
      }
    }

    if (currentMonthDate != null && startIndex < days.length) {
      addSegment(currentMonthDate, startIndex, days.length);
    }

    return segments;
  }
}

/// Cabeçalho de dias do Gantt de Frota no tema Claro com ajuste de escala (sem
/// truncar ou colidir com o marcador do dia atual em 160%/200%).
class FleetScheduleDayHeaderStrip extends StatelessWidget {
  final List<DateTime> days;
  final double dayWidth;
  final double height;
  final double todayOffset;
  final double? canvasWidth;
  final Color? Function(DateTime day)? holidayColorForDay;
  final CalendarMarkerData? Function(DateTime day)? holidayMarkerForDay;

  const FleetScheduleDayHeaderStrip({
    super.key,
    required this.days,
    required this.dayWidth,
    required this.height,
    required this.todayOffset,
    this.canvasWidth,
    this.holidayColorForDay,
    this.holidayMarkerForDay,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final totalWidth = days.length * dayWidth;
    final effectiveWidth =
        canvasWidth != null && canvasWidth! > totalWidth ? canvasWidth! : totalWidth;
    final bottomBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
    final innerHeight =
        (height - bottomBorder.width).clamp(1.0, double.infinity);
    const weekendBg = TFPrimitiveColors.slate100;

    return Container(
      width: effectiveWidth,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(bottom: bottomBorder),
      ),
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: totalWidth,
        height: innerHeight,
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
                final holidayColor = holidayColorForDay?.call(day);
                final isFeriado = holidayColor != null;
                final markerData = holidayMarkerForDay?.call(day);
                final vBorderColor = isWeekEndBorder
                    ? colors.borderDefault
                    : colors.borderSubtle;

                final dayLabel = Padding(
                  padding: EdgeInsets.only(
                    top: todayOffset >= 0 ? 10 : 2,
                    bottom: 2,
                    left: 1,
                    right: 1,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      day.day.toString().padLeft(2, '0'),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isFeriado
                            ? FontWeight.w700
                            : (isWeekend ? FontWeight.w500 : FontWeight.w600),
                        color: isFeriado
                            ? (holidayColor == Colors.orange[100]
                                ? Colors.orange[900]
                                : Colors.purple[800])
                            : (isWeekend
                                ? colors.textSecondary
                                : colors.textPrimary),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                );

                return Container(
                  width: dayWidth,
                  height: innerHeight,
                  decoration: BoxDecoration(
                    color:
                        holidayColor ?? (isWeekend ? weekendBg : colors.surface),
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
                top: 2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.red500,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Estado vazio alinhado da tabela de frotas no tema Claro.
class FleetScheduleEmptyState extends StatelessWidget {
  const FleetScheduleEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Center(
      key: FleetScheduleLightPresentation.emptyStateKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_car_outlined,
              size: 28,
              color: colors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              'Nenhuma frota encontrada',
              style:
                  typography.bodyMedium.copyWith(color: colors.textSecondary),
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ],
        ),
      ),
    );
  }
}
