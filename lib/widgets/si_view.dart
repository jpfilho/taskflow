import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import '../models/si.dart';
import '../services/si_service.dart';
import '../services/auth_service_simples.dart';
import '../services/executor_service.dart';
import '../utils/responsive.dart';
import 'task_form_dialog.dart';
import 'task_selection_dialog.dart';
import '../services/task_service.dart';
import '../models/task.dart';
import '../models/status.dart';
import '../services/status_service.dart';
import 'task_view_dialog.dart';
import 'multi_select_filter_dialog.dart';
import '../utils/clipboard_helper.dart';
import '../utils/file_export_helper.dart';
import '../design_system/taskflow_design_system.dart';
import 'gantt_chart.dart';
import 'resizable_panel.dart';
import 'si_dashboard_view.dart';
import 'si_calendar_view.dart';
import '../services/screen_filter_cache_service.dart';
import '../services/theme_service.dart';
import '../services/sap_robo_sync_service.dart';
import 'common/sap_robo_sync_badge.dart';
import 'common/sap_table_style.dart';

class SIView extends StatefulWidget {
  final String searchQuery;
  static const Key tableHorizontalScrollKey = Key('si_table_horizontal_scroll');
  static const Key tableVerticalScrollKey = Key('si_table_vertical_scroll');
  static const Key dataTableKey = Key('si_data_table');
  static const Key cardsListKey = Key('si_cards_list');
  static const Key detailsDialogKey = Key('si_details_dialog');
  static const Key detailsScrollKey = Key('si_details_scroll');
  static const Key detailsTwoColumnsKey = Key('si_details_two_columns');
  static const Key detailsSingleColumnKey = Key('si_details_single_column');
  static const Key viewModeDropdownKey = Key('si_view_mode_dropdown');
  static const Key viewModeSegmentedKey = Key('si_view_mode_segmented');
  static const Key situationFilterSegmentedKey =
      Key('si_situation_filter_segmented');
  static const Key situationFilterWrapKey = Key('si_situation_filter_wrap');
  static const Key situationGroupKey = Key('si_situation_group');
  static const Key viewModeGroupKey = Key('si_view_mode_group');
  static const Key commandsGroupKey = Key('si_commands_group');
  static const Key importCsvButtonKey = Key('si_import_csv_button');
  static const Key refreshButtonKey = Key('si_refresh_button');
  static const Key filtersButtonKey = Key('si_filters_button');
  static const Key exportButtonKey = Key('si_export_button');
  static const Key filtersPanelKey = Key('si_filters_panel');
  static const Key paginationBarKey = Key('si_pagination_bar');

  static Key cardKey(String siId) => ValueKey<String>('si_card_$siId');
  static Key cardPeriodKey(String siId) =>
      ValueKey<String>('si_card_period_$siId');
  static Key cardStatusSistemaKey(String siId) =>
      ValueKey<String>('si_card_status_sistema_$siId');
  static Key cardTaskStatusKey(String siId) =>
      ValueKey<String>('si_card_task_status_$siId');
  static Key cardLinkedTaskKey(String siId) =>
      ValueKey<String>('si_card_linked_task_$siId');
  static Key tableStatusSistemaKey(String siId) =>
      ValueKey<String>('si_table_status_sistema_$siId');
  static Key tableTaskStatusKey(String siId) =>
      ValueKey<String>('si_table_task_status_$siId');
  static Key tableLinkedTaskKey(String siId) =>
      ValueKey<String>('si_table_linked_task_$siId');
  static Key tableDetailsButtonKey(String siId) =>
      ValueKey<String>('si_table_details_btn_$siId');

  final SIService? siService;
  final StatusService? statusService;
  final AuthServiceSimples? authService;
  final ExecutorService? executorService;
  final TaskService? taskService;
  final String? initialModoVisualizacao;
  final bool? canEditTasksOverride;
  final bool enableFilterCache;
  final Set<String>? initialFiltroStatus;
  final Set<String>? initialFiltroLocal;
  final Set<String>? initialFiltroStatusUsuario;
  final bool initialFiltrosVisiveis;
  final Future<void> Function(String taskId)? onOpenLinkedTask;
  final Widget Function(
    BuildContext context,
    List<SI> sis,
    void Function(SI si) onSITap,
  )? calendarViewBuilder;

  const SIView({
    super.key,
    this.searchQuery = '',
    this.siService,
    this.statusService,
    this.authService,
    this.executorService,
    this.taskService,
    this.initialModoVisualizacao,
    this.canEditTasksOverride,
    this.enableFilterCache = true,
    this.initialFiltroStatus,
    this.initialFiltroLocal,
    this.initialFiltroStatusUsuario,
    this.initialFiltrosVisiveis = false,
    this.onOpenLinkedTask,
    this.calendarViewBuilder,
  });

  static String buildFiltersAccessibleLabel({
    required int activeFiltersCount,
    required bool isPanelOpen,
  }) {
    final activeText = activeFiltersCount == 0
        ? 'nenhum filtro ativo'
        : activeFiltersCount == 1
            ? '1 filtro ativo'
            : '$activeFiltersCount filtros ativos';
    final panelAction = isPanelOpen ? 'fechar painel' : 'abrir painel';
    return 'Filtros, $activeText, $panelAction';
  }

  static AppTheme resolveEffectiveTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      return AppTheme.dark;
    }
    final ext = theme.extension<TaskFlowThemeExtension>();
    if (ext != null) {
      final isAxia = ext.colors.primary == TFPrimitiveColors.axiaBlue ||
          ext.colors.background == TFPrimitiveColors.axiaOffWhite ||
          ext.colors.textPrimary == TFPrimitiveColors.axiaNavy;
      return isAxia ? AppTheme.axia : AppTheme.light;
    }
    return ThemeService.getCurrentTheme();
  }

  static bool isTemaClaroAtivo(BuildContext context) =>
      resolveEffectiveTheme(context) == AppTheme.light;

  static double effectiveTextScaleOf(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    return scaled < 1.0 ? 1.0 : scaled;
  }

  static double contrastRatio(Color foreground, Color background) {
    final l1 = foreground.computeLuminance();
    final l2 = background.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// No tema Claro, garante contraste WCAG AA (>= 4.5:1) para texto branco
  /// sobre pílulas de status (especialmente estados cinza e azul).
  static Color ensureWhiteTextContrastClaro(Color bg) {
    if (contrastRatio(Colors.white, bg) >= 4.5) return bg;
    var hsl = HSLColor.fromColor(bg);
    while (hsl.lightness > 0.05) {
      hsl = hsl.withLightness((hsl.lightness - 0.04).clamp(0.05, 1.0));
      final candidate = hsl.toColor();
      if (contrastRatio(Colors.white, candidate) >= 4.6) {
        return candidate;
      }
    }
    return TFPrimitiveColors.slate700;
  }

  @override
  State<SIView> createState() => _SIViewState();
}

class _SIViewState extends State<SIView> {
  late final SIService _service = widget.siService ?? SIService();
  late final StatusService _statusService =
      widget.statusService ?? StatusService();
  late final AuthServiceSimples _authService =
      widget.authService ?? AuthServiceSimples();
  late final ExecutorService _executorService =
      widget.executorService ?? ExecutorService();

  bool _canEditTasks = false;
  bool _canEditTasksChecked = false;
  final Set<String> _sisVinculando = {};

  List<SI> _sis = [];
  List<SI> _todasSIs = []; // Todas as SIs para calcular estatísticas
  Set<String> _sisProgramadasIds = {}; // IDs das SIs vinculadas a tarefas
  Map<String, List<Map<String, dynamic>>> _sisProgramadasInfo = {}; // Lista de vinculações por SI
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = true;
  bool _falhaAoCarregarSIs = false;
  bool _importandoSIs = false;
  int _roboSyncRefreshSeq = 0;
  Set<String> _filtroStatus = {};
  Set<String> _filtroLocal = {};
  Set<String> _filtroStatusUsuario = {};
  DateTime? _dataInicio;
  DateTime? _dataFim;
  int _totalSIs = 0;
  int _paginaAtual = 0;
  int _itensPorPagina = SapTableStyle.defaultRowsPerPage;
  int _loadSIsRequestId = 0;
  int _loadTodasSIsRequestId = 0;
  List<String> _statusDisponiveis = [];
  List<String> _locaisDisponiveis = [];
  List<String> _statusUsuarioDisponiveis = [];
  String _modoVisualizacao = 'tabela'; // 'tabela', 'cards', 'calendario', 'dashboard'
  String _filtroTipoSI = 'abertas'; // 'todas', 'abertas', 'concluidas'
  bool _filtrosVisiveis = false;
  StreamSubscription<String>? _statusChangeSubscription;

  // Variáveis para integração do Gantt Chart
  bool _exibirGantt = false;
  GanttScale _ganttScale = GanttScale.daily;
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final ScrollController _ganttVerticalScrollController = ScrollController();

  final viewOptions = [
    ('tabela', Icons.table_chart, 'Tabela'),
    ('cards', Icons.view_module, 'Cards'),
    ('calendario', Icons.calendar_today, 'Calendário'),
    ('dashboard', Icons.dashboard, 'Dashboard'),
  ];

  int? _sortColumnIndex = 9; // Coluna Data Início
  bool _ordenacaoAscendente = false; // Decrescente por padrão (mais recentes primeiro!)

  String _getSortColumnName() {
    switch (_sortColumnIndex) {
      case 2:
        return 'solicitacao';
      case 3:
        return 'tipo';
      case 4:
        return 'texto_breve';
      case 5:
        return 'status_sistema';
      case 6:
        return 'status_usuario';
      case 7:
        return 'local_instalacao';
      case 9:
        return 'data_inicio';
      case 10:
        return 'data_fim';
      case 11:
        return 'cen';
      default:
        return 'data_inicio';
    }
  }

  void _mudarOrdenacao(int columnIndex, bool ascending) {
    setState(() {
      _sortColumnIndex = columnIndex;
      _ordenacaoAscendente = ascending;
      _paginaAtual = 0;
    });
    _loadSIs();
  }

  static const String _filterCacheKey = 'si';

  Future<void> _initAndLoadSIs() async {
    await _restoreSavedFilters();
    if (!mounted) return;
    await _loadFiltros();
    if (!mounted) return;
    _loadSIs();
    _loadTodasSIsParaEstatisticas();
    _loadSIsProgramadas();
  }

  Future<void> _restoreSavedFilters() async {
    if (!widget.enableFilterCache) return;
    final saved = await ScreenFilterCacheService.instance.loadFilters(
      _filterCacheKey,
    );
    if (saved == null || !mounted) return;
    setState(() {
      _filtroTipoSI =
          ScreenFilterCacheService.readNullableString(saved, 'filtroTipoSI') ??
              'abertas';
      _filtroStatus = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroStatus',
      );
      _filtroLocal = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroLocal',
      );
      _filtroStatusUsuario = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroStatusUsuario',
      );
      _dataInicio = ScreenFilterCacheService.readNullableDateTime(
        saved,
        'dataInicio',
      );
      _dataFim = ScreenFilterCacheService.readNullableDateTime(
        saved,
        'dataFim',
      );
      _filtrosVisiveis = ScreenFilterCacheService.readBool(
        saved,
        'filtrosVisiveis',
      );
    });
  }

  void _saveSavedFilters() {
    if (!widget.enableFilterCache) return;
    ScreenFilterCacheService.instance.saveFilters(_filterCacheKey, {
      'filtroTipoSI': _filtroTipoSI,
      'filtroStatus': _filtroStatus.toList(),
      'filtroLocal': _filtroLocal.toList(),
      'filtroStatusUsuario': _filtroStatusUsuario.toList(),
      'dataInicio': _dataInicio?.toIso8601String(),
      'dataFim': _dataFim?.toIso8601String(),
      'filtrosVisiveis': _filtrosVisiveis,
    });
  }

  @override
  void initState() {
    super.initState();
    _sincronizarScrolls();
    if (widget.canEditTasksOverride != null) {
      _canEditTasks = widget.canEditTasksOverride!;
      _canEditTasksChecked = true;
    } else {
      _loadTaskEditPermission();
    }
    if (widget.initialFiltroStatus != null) {
      _filtroStatus = Set<String>.from(widget.initialFiltroStatus!);
    }
    if (widget.initialFiltroLocal != null) {
      _filtroLocal = Set<String>.from(widget.initialFiltroLocal!);
    }
    if (widget.initialFiltroStatusUsuario != null) {
      _filtroStatusUsuario =
          Set<String>.from(widget.initialFiltroStatusUsuario!);
    }
    if (widget.initialFiltrosVisiveis) {
      _filtrosVisiveis = true;
    }
    _loadStatus();
    _initAndLoadSIs();
    // Escutar mudanças nos status
    _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
      _loadStatus(); // Recarregar quando houver mudança
    });
    if (widget.initialModoVisualizacao != null) {
      _modoVisualizacao = widget.initialModoVisualizacao!;
    }
  }

  Future<void> _loadTaskEditPermission() async {
    try {
      final usuario = _authService.currentUser;
      if (usuario == null) {
        _canEditTasks = false;
        _canEditTasksChecked = true;
        return;
      }
      if (usuario.isRoot) {
        _canEditTasks = true;
        _canEditTasksChecked = true;
        return;
      }
      final email = usuario.email;
      if (email.isEmpty) {
        _canEditTasks = false;
        _canEditTasksChecked = true;
        return;
      }
      final permitido = await _executorService.isCoordenadorOuGerentePorLogin(email);
      _canEditTasks = permitido;
      _canEditTasksChecked = true;
    } catch (e) {
      _canEditTasks = false;
      _canEditTasksChecked = true;
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<bool> _ensureCanEditTasks() async {
    if (!_canEditTasksChecked) {
      await _loadTaskEditPermission();
    }
    if (!_canEditTasks) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Apenas coordenador ou gerente pode criar/editar tarefas.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    }
    return true;
  }

  void _sincronizarScrolls() {
    _tableVerticalScrollController.addListener(() {
      if (_tableVerticalScrollController.hasClients &&
          _ganttVerticalScrollController.hasClients &&
          _tableVerticalScrollController.position.isScrollingNotifier.value) {
        final targetOffset = _tableVerticalScrollController.offset.clamp(
          0.0,
          _ganttVerticalScrollController.position.maxScrollExtent,
        );
        _ganttVerticalScrollController.jumpTo(targetOffset);
      }
    });

    _ganttVerticalScrollController.addListener(() {
      if (_ganttVerticalScrollController.hasClients &&
          _tableVerticalScrollController.hasClients &&
          _ganttVerticalScrollController.position.isScrollingNotifier.value) {
        final targetOffset = _ganttVerticalScrollController.offset.clamp(
          0.0,
          _tableVerticalScrollController.position.maxScrollExtent,
        );
        _tableVerticalScrollController.jumpTo(targetOffset);
      }
    });
  }

  int _totalFiltrosAtivos() {
    return _filtroStatus.length +
        _filtroLocal.length +
        _filtroStatusUsuario.length +
        (_dataInicio != null ? 1 : 0) +
        (_dataFim != null ? 1 : 0);
  }

  Color _getLocalColor(String? local, {bool isDark = false}) {
    if (local == null || local.isEmpty) {
      return isDark ? Colors.white12 : Colors.grey.shade200;
    }
    final hash = local.hashCode.abs();
    if (isDark) {
      const darkColors = [
        Color(0x3838BDF8), // sky
        Color(0x384ADE80), // green
        Color(0x38FBBF24), // amber
        Color(0x38F87171), // red
        Color(0x38C084FC), // purple
        Color(0x38818CF8), // indigo
        Color(0x382DD4BF), // teal
        Color(0x38FB923C), // orange
      ];
      return darkColors[hash % darkColors.length];
    }
    final colors = [
      const Color(0xFFE0F2FE),
      const Color(0xFFDCFCE7),
      const Color(0xFFFEF3C7),
      const Color(0xFFFEE2E2),
      const Color(0xFFF3E8FF),
      const Color(0xFFE0E7FF),
      const Color(0xFFCCFBF1),
      const Color(0xFFFFEDD5),
    ];
    return colors[hash % colors.length];
  }

  Color _getLocalTextColor(String? local, {bool isDark = false}) {
    if (local == null || local.isEmpty) {
      return isDark ? Colors.white70 : Colors.grey.shade700;
    }
    final hash = local.hashCode.abs();
    if (isDark) {
      const darkTextColors = [
        Color(0xFF7DD3FC),
        Color(0xFF86EFAC),
        Color(0xFFFDE68A),
        Color(0xFFFCA5A5),
        Color(0xFFE9D5FF),
        Color(0xFFC7D2FE),
        Color(0xFF99F6E4),
        Color(0xFFFED7AA),
      ];
      return darkTextColors[hash % darkTextColors.length];
    }
    final textColors = [
      const Color(0xFF0369A1),
      const Color(0xFF15803D),
      const Color(0xFFB45309),
      const Color(0xFFB91C1C),
      const Color(0xFF6B21A8),
      const Color(0xFF3730A3),
      const Color(0xFF0F766E),
      const Color(0xFFC2410C),
    ];
    return textColors[hash % textColors.length];
  }

  /// Retorna HH:mm quando houver horário efetivo (ignora placeholder 00:00:00 do SAP na linha secundária).
  String? _formatHoraVisivel(String? hora) {
    if (hora == null) return null;
    final trimmed = hora.trim();
    if (trimmed.isEmpty || trimmed == '00:00:00' || trimmed == '00:00') return null;
    return trimmed.length >= 5 ? trimmed.substring(0, 5) : trimmed;
  }

  Task _convertSIToTask(SI si) {
    final listVinc = _sisProgramadasInfo[si.id];
    final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
    final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

    DateTime? inicio = si.dataInicio ?? si.dataCriacao;
    if (tarefaVinc?['data_inicio'] != null) {
      inicio = tarefaVinc!['data_inicio'] is String
          ? DateTime.parse(tarefaVinc['data_inicio'] as String)
          : tarefaVinc['data_inicio'] as DateTime;
    }

    DateTime? fim = si.dataFim;
    if (tarefaVinc?['data_fim'] != null) {
      fim = tarefaVinc!['data_fim'] is String
          ? DateTime.parse(tarefaVinc['data_fim'] as String)
          : tarefaVinc['data_fim'] as DateTime;
    }

    inicio ??= DateTime.now();
    fim ??= inicio.add(const Duration(days: 1));
    if (fim.isBefore(inicio)) fim = inicio.add(const Duration(days: 1));

    final tarefaNome = tarefaVinc?['tarefa'] ?? si.textoBreve ?? si.solicitacao;
    final tarefaStatus = (tarefaVinc?['status'] as String?) ??
        (si.statusUsuario?.isNotEmpty == true ? si.statusUsuario! : 'CRI.');

    final localStr = si.local ?? si.localInstalacao;

    return Task(
      id: si.id,
      tarefa: 'SI ${si.solicitacao} - $tarefaNome',
      dataInicio: inicio,
      dataFim: fim,
      status: tarefaStatus,
      regional: 'TODAS',
      divisao: si.cen ?? 'SI',
      tipo: si.tipo ?? 'SI',
      coordenador: si.criadoPor ?? 'N/A',
      si: si.solicitacao,
      observacoes: si.textoBreve ?? '',
      locais: [if (localStr != null && localStr.isNotEmpty) localStr],
    );
  }

  @override
  void dispose() {
    _statusChangeSubscription?.cancel();
    _tableVerticalScrollController.dispose();
    _tableHorizontalScrollController.dispose();
    _ganttVerticalScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final statuses = await _statusService.getAllStatus();
      final statusMap = <String, Status>{};
      for (final status in statuses) {
        statusMap[status.codigo] = status;
      }
      if (mounted) {
        setState(() {
          _statusMap = statusMap;
        });
      }
    } catch (e) {
      print('⚠️ Erro ao carregar status: $e');
    }
  }

  Future<void> _loadSIsProgramadas() async {
    try {
      final programadas = await _service.getSIsProgramadas();
      final ids = <String>{};
      final info = <String, List<Map<String, dynamic>>>{};
      
      for (final item in programadas) {
        final si = item['si'] as SI;
        final siId = si.id;
        ids.add(siId);
        
        // Adicionar à lista de vinculações desta SI
        if (!info.containsKey(siId)) {
          info[siId] = [];
        }
        info[siId]!.add(item);
      }
      
      // Ordenar cada lista por data de vinculação (mais recente primeiro)
      for (final siId in info.keys) {
        info[siId]!.sort((a, b) {
          DateTime? parseDate(dynamic v) {
            if (v == null) return null;
            if (v is DateTime) return v;
            if (v is String) return DateTime.tryParse(v);
            return null;
          }
          final dataA = parseDate(a['vinculado_em']);
          final dataB = parseDate(b['vinculado_em']);
          if (dataA == null && dataB == null) return 0;
          if (dataA == null) return 1;
          if (dataB == null) return -1;
          return dataB.compareTo(dataA); // Mais recente primeiro
        });
      }
      
      if (mounted) {
        setState(() {
          _sisProgramadasIds = ids;
          _sisProgramadasInfo = info;
        });
      }
    } catch (e) {
      print('⚠️ Erro ao carregar SIs programadas: $e');
    }
  }

  Color _getTaskStatusColor(String? status) {
    if (status == null) return Colors.grey;
    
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
      case 'RPAR':
        return Colors.teal;
      case 'CANC':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }


  Color _getTaskStatusColorForTheme(String? status, {required bool isClaro}) {
    if (!isClaro) return _getTaskStatusColor(status);
    if (status == null) return TFPrimitiveColors.slate600;
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      return SIView.ensureWhiteTextContrastClaro(statusObj.color);
    }
    switch (status) {
      case 'ANDA':
        return TFPrimitiveColors.amber700;
      case 'CONC':
        return TFPrimitiveColors.green700;
      case 'PROG':
        return TFPrimitiveColors.blue700;
      case 'RPAR':
        return const Color(0xFF0F766E);
      case 'CANC':
        return TFPrimitiveColors.red700;
      default:
        return TFPrimitiveColors.slate600;
    }
  }

  Future<void> _loadFiltros() async {
    try {
      final valores = await _service.getValoresFiltros();
      if (!mounted) return;
      setState(() {
        _statusDisponiveis = valores['status'] ?? [];
        _locaisDisponiveis = valores['local'] ?? [];
        _statusUsuarioDisponiveis = valores['statusUsuario'] ?? [];
      });
    } catch (e) {
      print('⚠️ Erro ao carregar filtros de SI: $e');
    }
  }

  void _alterarItensPorPagina(int novoLimite) {
    if (!SapTableStyle.rowsPerPageOptions.contains(novoLimite) ||
        _itensPorPagina == novoLimite) {
      return;
    }
    setState(() {
      _itensPorPagina = novoLimite;
      _paginaAtual = 0;
    });
    _loadSIs();
  }

  @override
  void didUpdateWidget(covariant SIView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery.trim() == oldWidget.searchQuery.trim()) return;
    _paginaAtual = 0;
    _todasSIs = [];
    _loadSIs();
    _loadTodasSIsParaEstatisticas();
  }

  Future<void> _loadSIs() async {
    final int requestId = ++_loadSIsRequestId;
    final termo = widget.searchQuery.trim();
    if (termo.isNotEmpty) _loadTodasSIsRequestId++;
    final int requestedLimit = _itensPorPagina;
    final int requestedOffset = _paginaAtual * _itensPorPagina;
    final String requestedOrderBy = _getSortColumnName();
    final bool requestedAscending = _ordenacaoAscendente;

    setState(() {
      _isLoading = true;
      _falhaAoCarregarSIs = false;
    });

    try {
      Set<String> baseStatusSistema = _statusDisponiveis.isNotEmpty
          ? _statusDisponiveis.toSet()
          : {'CRI.', 'PREP', 'LIBE', 'ENCE', 'ENTE'};
      if (_filtroStatus.isNotEmpty) {
        baseStatusSistema = _filtroStatus;
      }

      List<String>? backendFiltroStatus;
      if (_filtroTipoSI == 'abertas') {
        backendFiltroStatus = baseStatusSistema
            .where(
              (s) =>
                  !s.toUpperCase().contains('ENCE') &&
                  !s.toUpperCase().contains('ENTE'),
            )
            .toList();
        if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
      } else if (_filtroTipoSI == 'concluidas') {
        backendFiltroStatus = baseStatusSistema
            .where(
              (s) =>
                  s.toUpperCase().contains('ENCE') ||
                  s.toUpperCase().contains('ENTE'),
            )
            .toList();
        if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
      } else {
        backendFiltroStatus = _filtroStatus.isEmpty
            ? null
            : _filtroStatus.toList();
      }

      final List<String>? backendFiltroLocal =
          _filtroLocal.isEmpty ? null : _filtroLocal.toList();
      final List<String>? backendFiltroStatusUsuario =
          _filtroStatusUsuario.isEmpty ? null : _filtroStatusUsuario.toList();
      final DateTime? requestedDataInicio = _dataInicio;
      final DateTime? requestedDataFim = _dataFim;

      if (termo.isNotEmpty) {
        final resultados = await _service.buscarSIs(
          termo: termo,
          filtroStatus: backendFiltroStatus,
          filtroLocal: backendFiltroLocal,
          filtroStatusUsuario: backendFiltroStatusUsuario,
          dataInicio: requestedDataInicio,
          dataFim: requestedDataFim,
          orderBy: requestedOrderBy,
          ascending: requestedAscending,
        );
        if (!mounted || requestId != _loadSIsRequestId) return;
        final ultimaPagina = resultados.isEmpty
            ? 0
            : (resultados.length - 1) ~/ requestedLimit;
        final pagina = _paginaAtual.clamp(0, ultimaPagina);
        setState(() {
          _paginaAtual = pagina;
          _todasSIs = resultados;
          _sis = resultados.skip(pagina * requestedLimit)
              .take(requestedLimit).toList();
          _totalSIs = resultados.length;
          _isLoading = false;
        });
        _loadSIsProgramadas();
        return;
      }
      final sis = await _service.getAllSIs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: backendFiltroLocal,
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: requestedDataInicio,
        dataFim: requestedDataFim,
        limit: requestedLimit,
        offset: requestedOffset,
        orderBy: requestedOrderBy,
        ascending: requestedAscending,
      );
      if (!mounted || requestId != _loadSIsRequestId) return;

      final total = await _service.contarSIs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: backendFiltroLocal,
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: requestedDataInicio,
        dataFim: requestedDataFim,
      );

      if (!mounted || requestId != _loadSIsRequestId) return;
      setState(() {
        _sis = sis;
        _totalSIs = total;
        _isLoading = false;
      });
      // Recarregar SIs programadas quando carregar SIs
      _loadSIsProgramadas();
    } catch (e) {
      if (!mounted || requestId != _loadSIsRequestId) return;
      debugPrint('Erro ao carregar SIs: $e');
      setState(() {
        _isLoading = false;
        _falhaAoCarregarSIs = true;
      });
    }
  }

  // Função auxiliar para decodificar bytes como UTF-8
  // O arquivo está em UTF-8, mas pode ter alguns bytes malformados
  String _decodeBytes(List<int> bytes) {
    if (bytes.isEmpty) return '';
    
    // Detectar encoding: verificar se há caracteres típicos de Latin-1
    // que não são válidos em UTF-8
    bool pareceLatin1 = false;
    for (int i = 0; i < bytes.length && i < 1000; i++) {
      if (bytes[i] > 127 && bytes[i] < 160) {
        pareceLatin1 = true;
        break;
      }
    }
    
    // Se parece Latin-1, tentar primeiro como Latin-1
    if (pareceLatin1) {
      try {
        final latin1Result = latin1.decode(bytes);
        print('✅ Arquivo decodificado como Latin-1 (ISO-8859-1)');
        return latin1Result;
      } catch (e) {
        print('⚠️ Erro ao decodificar como Latin-1: $e');
      }
    }
    
    // Tentar decodificar como UTF-8 sem allowMalformed primeiro
    try {
      final utf8Result = utf8.decode(bytes);
      // Verificar se não há caracteres de substituição (indicando encoding errado)
      if (!utf8Result.contains('')) {
        print('✅ Arquivo decodificado como UTF-8');
        return utf8Result;
      } else {
        print('⚠️ UTF-8 contém caracteres de substituição, tentando Latin-1...');
        throw FormatException('UTF-8 contém caracteres de substituição');
      }
    } catch (e) {
      print('⚠️ Erro ao decodificar UTF-8: $e');
      print('   Tentando como Latin-1...');
      
      // Tentar Latin-1
      try {
        final latin1Result = latin1.decode(bytes);
        print('✅ Arquivo decodificado como Latin-1 (ISO-8859-1)');
        return latin1Result;
      } catch (e2) {
        print('❌ Erro ao decodificar como Latin-1: $e2');
        // Último recurso: UTF-8 com allowMalformed e remover caracteres de substituição
        try {
          final utf8Malformed = utf8.decode(bytes, allowMalformed: true);
          final cleaned = utf8Malformed.replaceAll('', '');
          print('⚠️ Fallback: Arquivo decodificado como UTF-8 (com limpeza)');
          return cleaned;
        } catch (e3) {
          print('❌ Erro crítico ao decodificar arquivo: $e3');
          // Último recurso absoluto: tentar Latin-1 mesmo com erro
          try {
            return latin1.decode(bytes);
          } catch (e4) {
            // Se tudo falhar, retornar string vazia ou tentar UTF-8 com allowMalformed
            return utf8.decode(bytes, allowMalformed: true).replaceAll('', '');
          }
        }
      }
    }
  }

  Future<void> _importarCSV() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.single;
        String csvContent;

        try {
          // Web: usar bytes (path não está disponível)
          if (kIsWeb) {
            if (file.bytes == null || file.bytes!.isEmpty) {
              throw Exception('Arquivo vazio ou não foi possível ler');
            }
            csvContent = _decodeBytes(file.bytes!);
          } else {
            // Mobile/Desktop: usar path
            if (file.path == null) {
              throw Exception('Caminho do arquivo não disponível');
            }
            final fileObj = File(file.path!);
            // Ler como bytes primeiro para poder tentar diferentes encodings
            final bytes = await fileObj.readAsBytes();
            if (bytes.isEmpty) {
              throw Exception('Arquivo vazio');
            }
            csvContent = _decodeBytes(bytes);
          }

          if (csvContent.isEmpty) {
            throw Exception('Conteúdo do arquivo está vazio após decodificação');
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao ler arquivo: $e'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 5),
              ),
            );
          }
          return;
        }

        if (mounted) {
          setState(() => _importandoSIs = true);
        }

        Map<String, dynamic> resultado;
        try {
          resultado = await _service.importarSIsDoCSV(csvContent);
        } catch (e) {
          print('❌ Erro crítico na importação: $e');
          if (mounted) {
            setState(() => _importandoSIs = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao processar CSV: $e'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 5),
              ),
            );
          }
          return;
        }

        if (mounted) {
          setState(() => _importandoSIs = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                resultado['sucesso'] == true
                    ? 'Importação concluída: ${resultado['importadas']} SIs importados, ${resultado['duplicatas']} duplicatas ignoradas'
                    : 'Erro na importação: ${resultado['erro'] ?? 'Erro desconhecido'}',
              ),
              backgroundColor: resultado['sucesso'] == true ? Colors.green : Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }

        if (resultado['sucesso'] == true && mounted) {
          try {
            await _loadFiltros();
            await _loadSIs();
            await _loadTodasSIsParaEstatisticas();
            await _loadSIsProgramadas();
          } catch (e) {
            print('⚠️ Erro ao recarregar dados após importação: $e');
            // Não mostrar erro ao usuário, pois a importação foi bem-sucedida
          }
        }
      }
    } catch (e, stackTrace) {
      print('❌ Erro crítico em _importarCSV: $e');
      print('Stack trace: $stackTrace');
      if (mounted) {
        setState(() => _importandoSIs = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao importar CSV: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _loadTodasSIsParaEstatisticas() async {
    if (widget.searchQuery.trim().isNotEmpty) return;
    final int requestId = ++_loadTodasSIsRequestId;
    try {
      Set<String> baseStatusSistema = _statusDisponiveis.isNotEmpty
          ? _statusDisponiveis.toSet()
          : {'CRI.', 'PREP', 'LIBE', 'ENCE', 'ENTE'};
      if (_filtroStatus.isNotEmpty) {
        baseStatusSistema = _filtroStatus;
      }

      List<String>? backendFiltroStatus;
      if (_filtroTipoSI == 'abertas') {
        backendFiltroStatus = baseStatusSistema
            .where(
              (s) =>
                  !s.toUpperCase().contains('ENCE') &&
                  !s.toUpperCase().contains('ENTE'),
            )
            .toList();
        if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
      } else if (_filtroTipoSI == 'concluidas') {
        backendFiltroStatus = baseStatusSistema
            .where(
              (s) =>
                  s.toUpperCase().contains('ENCE') ||
                  s.toUpperCase().contains('ENTE'),
            )
            .toList();
        if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
      } else {
        backendFiltroStatus = _filtroStatus.isEmpty
            ? null
            : _filtroStatus.toList();
      }

      // Carregar todas as SIs sem paginação para calcular estatísticas, usando os mesmos filtros
      final todasSIs = await _service.getAllSIs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: _filtroLocal.isEmpty ? null : _filtroLocal.toList(),
        filtroStatusUsuario: _filtroStatusUsuario.isEmpty ? null : _filtroStatusUsuario.toList(),
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        limit: null, // Sem limite
        offset: null,
      );

      if (!mounted || requestId != _loadTodasSIsRequestId) return;
      setState(() {
        _todasSIs = todasSIs;
      });
    } catch (e) {
      print('⚠️ Erro ao carregar todas as SIs para estatísticas: $e');
    }
  }

  ButtonStyle _claroFocusButtonStyle(
    ButtonStyle base, {
    Color? defaultBorderColor,
    Color focusBorderColor = TFPrimitiveColors.navy800,
    double focusBorderWidth = 2.0,
    Color? focusOverlayColor,
  }) {
    return base.copyWith(
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: focusBorderColor,
            width: focusBorderWidth,
          );
        }
        if (defaultBorderColor == null) return BorderSide.none;
        return BorderSide(color: defaultBorderColor, width: 1.0);
      }),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused)) {
          return focusOverlayColor ?? focusBorderColor.withValues(alpha: 0.14);
        }
        return base.overlayColor?.resolve(states);
      }),
    );
  }

  ButtonStyle _claroSegmentedButtonStyle(
    ButtonStyle base, {
    required Color defaultBorderColor,
    required Color selectedFocusOverlayColor,
    Color unselectedFocusOverlayColor = const Color(0x241E3A5F),
  }) {
    return base.copyWith(
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return const BorderSide(
            color: TFPrimitiveColors.navy800,
            width: 2.0,
          );
        }
        return BorderSide(color: defaultBorderColor, width: 1.0);
      }),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused)) {
          if (states.contains(WidgetState.selected)) {
            return selectedFocusOverlayColor;
          }
          return unselectedFocusOverlayColor;
        }
        return base.overlayColor?.resolve(states);
      }),
    );
  }

  Widget _buildClaroHeaderActionButton({
    required Key buttonKey,
    required String accessibleLabel,
    required String tooltipMessage,
    required String onTapHint,
    required VoidCallback onPressed,
    required Widget icon,
    required Widget desktopLabel,
    required ButtonStyle style,
    required bool isCompact,
    bool isElevated = false,
    bool? expanded,
  }) {
    final Widget content = isCompact
        ? ExcludeSemantics(child: icon)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: icon),
              const SizedBox(width: 8),
              ExcludeSemantics(child: desktopLabel),
            ],
          );

    final Widget semanticChild = Semantics(
      label: accessibleLabel,
      onTapHint: onTapHint,
      expanded: expanded,
      child: content,
    );

    final Widget button = isElevated
        ? ElevatedButton(
            key: buttonKey,
            onPressed: onPressed,
            style: style,
            child: semanticChild,
          )
        : OutlinedButton(
            key: buttonKey,
            onPressed: onPressed,
            style: style,
            child: semanticChild,
          );

    return Tooltip(
      message: tooltipMessage,
      excludeFromSemantics: true,
      triggerMode: TooltipTriggerMode.longPress,
      child: button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isClaro = SIView.isTemaClaroAtivo(context);
    final textScale = SIView.effectiveTextScaleOf(context);
    final screenSize = MediaQuery.sizeOf(context);
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;
    final isMobile = Responsive.isMobile(context);
    final isCompact = isMobile || screenWidth < 900;
    final useWrappedSituationPills = isClaro && (screenWidth / textScale) < 340.0;
    final useExpandedViewDropdown = isClaro && (screenWidth / textScale) < 360.0;
    final useFlexibleViewDropdownHeight =
        isClaro && (useExpandedViewDropdown || textScale > 1.2);
    final totalFiltros = _totalFiltrosAtivos();
    final filtrosAccessibleLabel = SIView.buildFiltersAccessibleLabel(
      activeFiltersCount: totalFiltros,
      isPanelOpen: _filtrosVisiveis,
    );
    final int totalPages =
        (_totalSIs / _itensPorPagina).ceil().clamp(1, 999999);
    final int safePage = _paginaAtual.clamp(0, totalPages - 1);
    final bool canPrevPage = safePage > 0;
    final bool canNextPage = (safePage + 1) * _itensPorPagina < _totalSIs;
    final modoLista =
        _modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards';
    final carregarConteudo = _isLoading || _importandoSIs;
    final mostrarContextoLista = !carregarConteudo && !_falhaAoCarregarSIs;

    void selectFiltroTipoSI(String value) {
      if (_filtroTipoSI == value) return;
      setState(() {
        _filtroTipoSI = value;
        _paginaAtual = 0;
      });
      _saveSavedFilters();
      _loadSIs();
      _loadTodasSIsParaEstatisticas();
    }

    Widget buildSituationSelector() {
      const options = [
        ('abertas', 'Abertas'),
        ('concluidas', 'Concluídas'),
        ('todas', 'Todas'),
      ];

      if (useWrappedSituationPills) {
        final accent = SapTableStyle.toolbarAccent(context);
        return Semantics(
          key: SIView.situationGroupKey,
          container: true,
          explicitChildNodes: true,
          label: 'Situação das SIs',
          child: Wrap(
            key: SIView.situationFilterWrapKey,
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: options.map((opt) {
              return _ClaroSituationPill(
                label: opt.$2,
                isSelected: _filtroTipoSI == opt.$1,
                accent: accent,
                onTap: () => selectFiltroTipoSI(opt.$1),
              );
            }).toList(),
          ),
        );
      }

      final baseSituationStyle = SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: colors.surface,
        selectedBackgroundColor: SapTableStyle.toolbarAccent(context),
        selectedForegroundColor: Colors.white,
        foregroundColor: colors.textSecondary,
        side: BorderSide(
          color: SapTableStyle.enabledBorderColor(context),
          width: 1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
      );

      final situationSegmented = SegmentedButton<String>(
        key: SIView.situationFilterSegmentedKey,
        segments: isClaro
            ? [
                ButtonSegment(
                  value: 'abertas',
                  label: Semantics(
                    selected: _filtroTipoSI == 'abertas',
                    child: const Text('Abertas'),
                  ),
                ),
                ButtonSegment(
                  value: 'concluidas',
                  label: Semantics(
                    selected: _filtroTipoSI == 'concluidas',
                    child: const Text('Concluídas'),
                  ),
                ),
                ButtonSegment(
                  value: 'todas',
                  label: Semantics(
                    selected: _filtroTipoSI == 'todas',
                    child: const Text('Todas'),
                  ),
                ),
              ]
            : const [
                ButtonSegment(value: 'abertas', label: Text('Abertas')),
                ButtonSegment(value: 'concluidas', label: Text('Concluídas')),
                ButtonSegment(value: 'todas', label: Text('Todas')),
              ],
        selected: {_filtroTipoSI},
        onSelectionChanged: (newSelection) =>
            selectFiltroTipoSI(newSelection.first),
        showSelectedIcon: false,
        style: isClaro
            ? _claroSegmentedButtonStyle(
                baseSituationStyle,
                defaultBorderColor: SapTableStyle.enabledBorderColor(context),
                selectedFocusOverlayColor: Colors.white.withValues(alpha: 0.24),
              )
            : baseSituationStyle,
      );

      if (isClaro) {
        return Semantics(
          key: SIView.situationGroupKey,
          container: true,
          explicitChildNodes: true,
          label: 'Situação das SIs',
          child: situationSegmented,
        );
      }
      return situationSegmented;
    }

    Widget buildViewModeSelector() {
      if (!isCompact) {
        final baseViewModeStyle = SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          backgroundColor: colors.surface,
          selectedBackgroundColor:
              SapTableStyle.toolbarAccent(context).withValues(alpha: 0.14),
          selectedForegroundColor: SapTableStyle.linkColor(context),
          foregroundColor: colors.textSecondary,
          side: BorderSide(
            color: SapTableStyle.enabledBorderColor(context),
            width: 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
        );

        final segmented = SegmentedButton<String>(
          key: SIView.viewModeSegmentedKey,
          segments: viewOptions.map((opt) {
            return ButtonSegment<String>(
              value: opt.$1,
              icon: Icon(opt.$2, size: 16),
              label: isClaro
                  ? Semantics(
                      selected: _modoVisualizacao == opt.$1,
                      child: Text(opt.$3),
                    )
                  : Text(opt.$3),
            );
          }).toList(),
          selected: {_modoVisualizacao},
          onSelectionChanged: (Set<String> newSelection) {
            setState(() {
              _modoVisualizacao = newSelection.first;
            });
          },
          showSelectedIcon: false,
          style: isClaro
              ? _claroSegmentedButtonStyle(
                  baseViewModeStyle,
                  defaultBorderColor: SapTableStyle.enabledBorderColor(context),
                  selectedFocusOverlayColor:
                      TFPrimitiveColors.navy800.withValues(alpha: 0.22),
                )
              : baseViewModeStyle,
        );

        if (isClaro) {
          return Semantics(
            key: SIView.viewModeGroupKey,
            container: true,
            explicitChildNodes: true,
            label: 'Modo de visualização',
            child: segmented,
          );
        }
        return segmented;
      }

      final dropdown = DropdownButtonHideUnderline(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
          child: DropdownButton<String>(
            key: SIView.viewModeDropdownKey,
            value: _modoVisualizacao,
            isExpanded: useExpandedViewDropdown,
            isDense: !useFlexibleViewDropdownHeight,
            itemHeight: isClaro ? null : kMinInteractiveDimension,
            focusColor: isClaro
                ? TFPrimitiveColors.navy800.withValues(alpha: 0.16)
                : null,
            borderRadius: isClaro ? BorderRadius.circular(TFRadius.r8) : null,
            icon: const Icon(Icons.arrow_drop_down),
            dropdownColor: colors.surface,
            selectedItemBuilder: useFlexibleViewDropdownHeight
                ? (context) => viewOptions.map((opt) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            opt.$2,
                            size: 16,
                            color: SapTableStyle.linkColor(context),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              opt.$3,
                              style: typography.bodySmall.copyWith(
                                color: colors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      );
                    }).toList()
                : null,
            items: viewOptions.map((opt) {
              return DropdownMenuItem<String>(
                value: opt.$1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      opt.$2,
                      size: 16,
                      color: SapTableStyle.linkColor(context),
                    ),
                    const SizedBox(width: 8),
                    if (isClaro)
                      Flexible(
                        child: Text(
                          opt.$3,
                          style: typography.bodySmall.copyWith(
                            color: colors.textPrimary,
                          ),
                          maxLines: useExpandedViewDropdown ? 1 : null,
                          overflow: useExpandedViewDropdown
                              ? TextOverflow.ellipsis
                              : null,
                        ),
                      )
                    else
                      Text(
                        opt.$3,
                        style: typography.bodySmall,
                      ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (String? newValue) {
              if (newValue != null) {
                setState(() {
                  _modoVisualizacao = newValue;
                });
              }
            },
          ),
        ),
      );

      if (isClaro) {
        return Tooltip(
          message: 'Modo de visualização',
          excludeFromSemantics: true,
          triggerMode: TooltipTriggerMode.longPress,
          child: Semantics(
            key: SIView.viewModeGroupKey,
            container: true,
            explicitChildNodes: true,
            label: 'Modo de visualização',
            child: dropdown,
          ),
        );
      }
      return dropdown;
    }

    Widget buildCommandsGroup() {
      void handleRefresh() {
        setState(() {
          _paginaAtual = 0;
          _roboSyncRefreshSeq++;
        });
        _loadSIs();
        _loadTodasSIsParaEstatisticas();
      }

      void handleToggleFilters() {
        setState(() {
          _filtrosVisiveis = !_filtrosVisiveis;
        });
        _saveSavedFilters();
      }

      if (isClaro) {
        const compactMinSize = Size(44, 44);
        final filtersActiveOrOpen = _filtrosVisiveis || totalFiltros > 0;
        final filtersBorderColor = filtersActiveOrOpen
            ? SapTableStyle.toolbarAccent(context)
            : SapTableStyle.enabledBorderColor(context);

        return Semantics(
          key: SIView.commandsGroupKey,
          container: true,
          explicitChildNodes: true,
          label: 'Ações de SIs',
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Importar CSV
              _buildClaroHeaderActionButton(
                buttonKey: SIView.importCsvButtonKey,
                accessibleLabel: 'Importar CSV',
                tooltipMessage: 'Importar CSV',
                onTapHint: 'importar SIs de arquivo CSV',
                onPressed: _importarCSV,
                icon: const Icon(Icons.upload_file, size: 16),
                desktopLabel: const Text('Importar CSV'),
                isCompact: isCompact,
                style: _claroFocusButtonStyle(
                  OutlinedButton.styleFrom(
                    foregroundColor: colors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    visualDensity: isCompact ? VisualDensity.standard : null,
                    tapTargetSize:
                        isCompact ? MaterialTapTargetSize.shrinkWrap : null,
                    minimumSize: isCompact ? compactMinSize : const Size(0, 34),
                    padding: isCompact
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                  ),
                  defaultBorderColor: SapTableStyle.enabledBorderColor(context),
                ),
              ),

              // Atualizar
              _buildClaroHeaderActionButton(
                buttonKey: SIView.refreshButtonKey,
                accessibleLabel: 'Atualizar',
                tooltipMessage: 'Atualizar',
                onTapHint: 'recarregar lista de SIs',
                onPressed: handleRefresh,
                icon: const Icon(Icons.refresh, size: 16),
                desktopLabel: const Text('Atualizar'),
                isCompact: isCompact,
                isElevated: true,
                style: _claroFocusButtonStyle(
                  ElevatedButton.styleFrom(
                    backgroundColor: SapTableStyle.toolbarAccent(context),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    visualDensity: isCompact ? VisualDensity.standard : null,
                    tapTargetSize:
                        isCompact ? MaterialTapTargetSize.shrinkWrap : null,
                    minimumSize: isCompact ? compactMinSize : const Size(0, 34),
                    padding: isCompact
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                  ),
                  defaultBorderColor: null,
                  focusBorderColor: const Color(0xFF60A5FA),
                  focusBorderWidth: 2.5,
                  focusOverlayColor: Colors.white.withValues(alpha: 0.22),
                ),
              ),

              // Filtros
              _buildClaroHeaderActionButton(
                buttonKey: SIView.filtersButtonKey,
                accessibleLabel: filtrosAccessibleLabel,
                tooltipMessage: filtrosAccessibleLabel,
                onTapHint: _filtrosVisiveis
                    ? 'fechar painel de filtros'
                    : 'abrir painel de filtros',
                expanded: _filtrosVisiveis,
                onPressed: handleToggleFilters,
                icon: Badge(
                  isLabelVisible: totalFiltros > 0,
                  label: Text('$totalFiltros'),
                  child: Icon(
                    _filtrosVisiveis ? Icons.filter_alt_off : Icons.filter_alt,
                    size: 16,
                    color: totalFiltros > 0
                        ? SapTableStyle.linkColor(context)
                        : colors.textSecondary,
                  ),
                ),
                desktopLabel: const Text('Filtros'),
                isCompact: isCompact,
                style: _claroFocusButtonStyle(
                  OutlinedButton.styleFrom(
                    foregroundColor: totalFiltros > 0
                        ? SapTableStyle.linkColor(context)
                        : colors.textPrimary,
                    backgroundColor: filtersActiveOrOpen
                        ? SapTableStyle.toolbarAccent(context)
                            .withValues(alpha: 0.08)
                        : colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    visualDensity: isCompact ? VisualDensity.standard : null,
                    tapTargetSize:
                        isCompact ? MaterialTapTargetSize.shrinkWrap : null,
                    minimumSize: isCompact ? compactMinSize : const Size(0, 34),
                    padding: isCompact
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                  ),
                  defaultBorderColor: filtersBorderColor,
                ),
              ),

              // Exportar
              _buildClaroHeaderActionButton(
                buttonKey: SIView.exportButtonKey,
                accessibleLabel: 'Exportar',
                tooltipMessage: 'Exportar',
                onTapHint: 'exportar SIs filtradas',
                onPressed: _exportarSIs,
                icon: Icon(
                  Icons.file_download_outlined,
                  size: 16,
                  color: SapTableStyle.linkColor(context),
                ),
                desktopLabel: Text(
                  'Exportar',
                  style: TextStyle(
                    color: SapTableStyle.linkColor(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                isCompact: isCompact,
                style: _claroFocusButtonStyle(
                  OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    visualDensity: isCompact ? VisualDensity.standard : null,
                    tapTargetSize:
                        isCompact ? MaterialTapTargetSize.shrinkWrap : null,
                    minimumSize: isCompact ? compactMinSize : const Size(0, 34),
                    padding: isCompact
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                  ),
                  defaultBorderColor: SapTableStyle.toolbarAccent(context)
                      .withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        );
      }

      return Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Importar CSV
          OutlinedButton.icon(
            key: SIView.importCsvButtonKey,
            onPressed: _importarCSV,
            icon: const Icon(Icons.upload_file, size: 16),
            label: isCompact
                ? const SizedBox.shrink()
                : const Text('Importar CSV'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              minimumSize: Size(isCompact ? 36 : 0, 34),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 12,
                vertical: 8,
              ),
            ),
          ),

          // Atualizar
          ElevatedButton.icon(
            key: SIView.refreshButtonKey,
            onPressed: handleRefresh,
            icon: const Icon(Icons.refresh, size: 16),
            label:
                isCompact ? const SizedBox.shrink() : const Text('Atualizar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: SapTableStyle.toolbarAccent(context),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              minimumSize: Size(isCompact ? 36 : 0, 34),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 14,
                vertical: 8,
              ),
            ),
          ),

          // Filtros
          OutlinedButton.icon(
            key: SIView.filtersButtonKey,
            onPressed: handleToggleFilters,
            icon: Badge(
              isLabelVisible: totalFiltros > 0,
              label: Text('$totalFiltros'),
              child: Icon(
                _filtrosVisiveis ? Icons.filter_alt_off : Icons.filter_alt,
                size: 16,
                color: totalFiltros > 0
                    ? SapTableStyle.linkColor(context)
                    : colors.textSecondary,
              ),
            ),
            label: isCompact ? const SizedBox.shrink() : const Text('Filtros'),
            style: OutlinedButton.styleFrom(
              foregroundColor: totalFiltros > 0
                  ? SapTableStyle.linkColor(context)
                  : colors.textPrimary,
              backgroundColor: _filtrosVisiveis || totalFiltros > 0
                  ? SapTableStyle.toolbarAccent(context).withValues(alpha: 0.08)
                  : colors.surface,
              side: BorderSide(
                color: _filtrosVisiveis || totalFiltros > 0
                    ? SapTableStyle.toolbarAccent(context)
                    : SapTableStyle.enabledBorderColor(context),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              minimumSize: Size(isCompact ? 36 : 0, 34),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 12,
                vertical: 8,
              ),
            ),
          ),

          OutlinedButton.icon(
            key: SIView.exportButtonKey,
            onPressed: _exportarSIs,
            icon: Icon(
              Icons.file_download_outlined,
              size: 16,
              color: SapTableStyle.linkColor(context),
            ),
            label: isCompact
                ? const SizedBox.shrink()
                : Text(
                    'Exportar',
                    style: TextStyle(
                      color: SapTableStyle.linkColor(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.surface,
              side: BorderSide(
                color: SapTableStyle.toolbarAccent(context)
                    .withValues(alpha: 0.5),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              minimumSize: Size(isCompact ? 36 : 0, 34),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 12,
                vertical: 8,
              ),
            ),
          ),
        ],
      );
    }

    Widget buildFiltersPanel() {
      final dateFieldWidth =
          isMobile ? double.infinity : (isClaro && textScale > 1.2 ? 180.0 : 140.0);
      final wrapContent = Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: isMobile ? double.infinity : 200,
            child: _buildMultiSelectFilterField(
              'Status Sistema',
              _filtroStatus,
              _statusDisponiveis,
              (newValues) {
                setState(() {
                  _filtroStatus = newValues;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadSIs();
                _loadTodasSIsParaEstatisticas();
              },
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 220,
            child: _buildMultiSelectFilterField(
              'Local / Instalação',
              _filtroLocal,
              _locaisDisponiveis,
              (newValues) {
                setState(() {
                  _filtroLocal = newValues;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadSIs();
                _loadTodasSIsParaEstatisticas();
              },
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 180,
            child: _buildMultiSelectFilterField(
              'Status Usuário',
              _filtroStatusUsuario,
              _statusUsuarioDisponiveis,
              (newValues) {
                setState(() {
                  _filtroStatusUsuario = newValues;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadSIs();
                _loadTodasSIsParaEstatisticas();
              },
            ),
          ),
          SizedBox(
            width: dateFieldWidth,
            child: _buildDateFilterField(
              'Data Início',
              _dataInicio,
              (date) {
                setState(() {
                  _dataInicio = date;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadSIs();
                _loadTodasSIsParaEstatisticas();
              },
            ),
          ),
          SizedBox(
            width: dateFieldWidth,
            child: _buildDateFilterField(
              'Data Fim',
              _dataFim,
              (date) {
                setState(() {
                  _dataFim = date;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadSIs();
                _loadTodasSIsParaEstatisticas();
              },
            ),
          ),
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _filtroStatus.clear();
                _filtroLocal.clear();
                _filtroStatusUsuario.clear();
                _dataInicio = null;
                _dataFim = null;
                _paginaAtual = 0;
              });
              _saveSavedFilters();
              _loadSIs();
              _loadTodasSIsParaEstatisticas();
            },
            icon: const Icon(Icons.clear, size: 16),
            label: const Text('Limpar filtros'),
            style: isClaro
                ? _claroFocusButtonStyle(
                    OutlinedButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                    defaultBorderColor:
                        SapTableStyle.enabledBorderColor(context),
                  )
                : null,
          ),
        ],
      );

      if (isClaro) {
        final filterPanelMaxHeight = screenHeight <= 700
            ? math.max(120.0, screenHeight * 0.25)
            : math.max(180.0, screenHeight * 0.36);
        return Semantics(
          key: SIView.filtersPanelKey,
          container: true,
          explicitChildNodes: true,
          label: 'Painel de filtros de SIs',
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                bottom: BorderSide(color: colors.borderSubtle),
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: filterPanelMaxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(TFSpacing.s12),
                child: wrapContent,
              ),
            ),
          ),
        );
      }

      return Container(
        key: SIView.filtersPanelKey,
        padding: const EdgeInsets.all(TFSpacing.s12),
        decoration: BoxDecoration(
          color: colors.surfaceSecondary,
          border: Border(
            bottom: BorderSide(color: colors.borderSubtle),
          ),
        ),
        child: wrapContent,
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // Toolbar superior padronizada em 3 grupos (alinhada a Notas SAP / Ordens SAP)
          Container(
            width: double.infinity,
            padding: isClaro
                ? EdgeInsets.symmetric(
                    horizontal: isMobile ? spacing.md : spacing.lg,
                    vertical: isMobile ? spacing.xs + 2 : spacing.sm,
                  )
                : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
              ),
            ),
            child: Wrap(
              spacing: isClaro && isMobile ? spacing.sm : 12,
              runSpacing: isClaro && isMobile ? spacing.xs + 2 : 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Grupo 1: Título + Situação (Abertas / Concluídas / Todas)
                if (isClaro)
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'SIs',
                        style: typography.pageTitle.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: TFPrimitiveColors.navy800,
                        ),
                      ),
                      buildSituationSelector(),
                    ],
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'SIs',
                        style: typography.pageTitle.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      const SizedBox(width: 12),
                      buildSituationSelector(),
                    ],
                  ),

                // Grupo 2: Modos de visualização
                buildViewModeSelector(),

                // Grupo 3: Comandos (agrupados para não isolar botões em quebra de linha)
                buildCommandsGroup(),
              ],
            ),
          ),

          // Filtros
          if (_filtrosVisiveis) buildFiltersPanel(),

          // Barra de contexto padronizada (SapTableStyle — sem paginação no modo Calendário)
          if (modoLista && mostrarContextoLista)
            if (isClaro)
              _buildClaroContextBar(
                context,
                currentPage: safePage + 1,
                totalPages: totalPages,
                showNavigation: !isMobile,
              )
            else
              SapTableStyle.contextBar(
                context,
                totalCount: _totalSIs,
                pageCount: _sis.length,
                entityLabel: 'SIs',
                singularEntityLabel: 'SI',
                currentPage: safePage + 1,
                totalPages: totalPages,
                extraLeading: [
                  SapRoboSyncBadge(
                    tabela: SapRoboTabela.sis,
                    refreshTrigger: _roboSyncRefreshSeq,
                  ),
                ],
              )
          else if (_modoVisualizacao == 'calendario')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(bottom: BorderSide(color: colors.borderSubtle)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${_todasSIs.length} SIs no calendário (todas as páginas filtradas)',
                    style: typography.bodySmall.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  SapRoboSyncBadge(
                    tabela: SapRoboTabela.sis,
                    refreshTrigger: _roboSyncRefreshSeq,
                  ),
                ],
              ),
            )
          else if (_modoVisualizacao == 'dashboard')
            Align(
              alignment: Alignment.centerLeft,
              child: SapRoboSyncBadge(
                tabela: SapRoboTabela.sis,
                refreshTrigger: _roboSyncRefreshSeq,
                outerPadding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              ),
            ),

          // Conteúdo Principal
          Expanded(
            child: carregarConteudo
                ? TFLoading(
                    message: _importandoSIs
                        ? 'Importando SIs...'
                        : 'Carregando SIs...',
                  )
                : switch (_modoVisualizacao) {
                    'dashboard' => SiDashboardView(
                      sis: _todasSIs,
                      sisProgramadasIds: _sisProgramadasIds,
                    ),
                    'calendario' =>
                      widget.calendarViewBuilder?.call(
                        context,
                        _todasSIs,
                        _mostrarDetalhesSI,
                      ) ??
                      SiCalendarView(
                        sis: _todasSIs,
                        onSITap: _mostrarDetalhesSI,
                      ),
                    _ when _falhaAoCarregarSIs => Center(
                      child: TFEmptyState(
                        title: 'Não foi possível carregar as SIs',
                        icon: Icons.error_outline,
                        description: 'Tente novamente para consultar as SIs.',
                        action: OutlinedButton(
                          onPressed: _loadSIs,
                          child: const Text('Tentar novamente'),
                        ),
                      ),
                    ),
                    _ when _sis.isEmpty => Center(
                      child: TFEmptyState(
                        icon: Icons.search_off,
                        title: 'Nenhuma SI encontrada',
                        description: totalFiltros > 0
                            ? 'Não há SIs correspondentes aos filtros aplicados.'
                            : 'Não há SIs cadastradas.',
                        action: totalFiltros > 0
                            ? OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _filtroStatus.clear();
                                    _filtroLocal.clear();
                                    _filtroStatusUsuario.clear();
                                    _dataInicio = null;
                                    _dataFim = null;
                                    _paginaAtual = 0;
                                  });
                                  _saveSavedFilters();
                                  _loadSIs();
                                  _loadTodasSIsParaEstatisticas();
                                },
                                child: const Text('Limpar Filtros'),
                              )
                            : null,
                      ),
                    ),
                    'tabela' => _exibirGantt
                        ? _buildSplitTabelaGanttView()
                        : _buildTabelaView(
                            controller: _tableVerticalScrollController,
                          ),
                    _ => ListView.builder(
                      key: SIView.cardsListKey,
                      padding: isClaro
                          ? EdgeInsets.symmetric(vertical: spacing.xs)
                          : null,
                      itemCount: _sis.length,
                      itemBuilder: (context, index) => _buildSICard(_sis[index]),
                    ),
                  },
          ),

          // Paginação inferior com seletor de linhas por página (também visível com 1 página)
          if (modoLista)
            _buildPaginationBar(
              context,
              currentPage: safePage + 1,
              totalPages: totalPages,
              mostrarNavegacao: mostrarContextoLista,
              onPrevious: canPrevPage
                  ? () {
                      setState(() => _paginaAtual = safePage - 1);
                      _loadSIs();
                    }
                  : null,
              onNext: canNextPage
                  ? () {
                      setState(() => _paginaAtual = safePage + 1);
                      _loadSIs();
                    }
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _buildClaroContextBar(
    BuildContext context, {
    required int currentPage,
    required int totalPages,
    bool showNavigation = true,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final accent = SapTableStyle.toolbarAccent(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(
            color: SapTableStyle.enabledBorderColor(context),
            width: 1,
          ),
        ),
      ),
      child: Wrap(
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xxs + 1,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Wrap(
                  spacing: spacing.xs,
                  runSpacing: spacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      SapTableStyle.formatTotalCountLabel(
                        totalCount: _totalSIs,
                        entityLabel: 'SIs',
                        singularEntityLabel: 'SI',
                      ),
                      style: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    Text(
                      '• ${_sis.length} nesta página',
                      style: typography.caption.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SapRoboSyncBadge(
                tabela: SapRoboTabela.sis,
                refreshTrigger: _roboSyncRefreshSeq,
              ),
            ],
          ),
          if (showNavigation)
            Text(
              'Página $currentPage de $totalPages',
              style: typography.labelMedium.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(
    BuildContext context, {
    required int currentPage,
    required int totalPages,
    required bool mostrarNavegacao,
    required VoidCallback? onPrevious,
    required VoidCallback? onNext,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      key: SIView.paginationBarKey,
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 40),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
      ),
      child: Wrap(
        spacing: spacing.md,
        runSpacing: spacing.xs,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SapTableStyle.rowsPerPageSelector(
            context,
            value: _itensPorPagina,
            onChanged: _alterarItensPorPagina,
          ),
          Visibility(
            visible: mostrarNavegacao,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Página anterior',
                  onPressed: onPrevious,
                  icon: Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: onPrevious != null
                        ? colors.textPrimary
                        : colors.textDisabled,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
                SizedBox(width: spacing.xs),
                Flexible(
                  child: Text(
                    mostrarNavegacao ? 'Página $currentPage de $totalPages' : '',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: typography.labelMedium.copyWith(
                      fontSize: 12,
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: spacing.xs),
                IconButton(
                  tooltip: 'Próxima página',
                  onPressed: onNext,
                  icon: Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: onNext != null
                        ? colors.textPrimary
                        : colors.textDisabled,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Criar tarefa a partir de uma SI
  Future<void> _criarTarefaDaSI(SI si) async {
    if (!await _ensureCanEditTasks() || !mounted) return;
    try {
      // Calcular datas padrão
      final dataInicio = si.dataInicio ?? DateTime.now();
      final dataFim = si.dataFim ?? dataInicio.add(const Duration(days: 1));
      
      final taskCriada = await showDialog<Task>(
        context: context,
        builder: (context) => TaskFormDialog(
          startDate: dataInicio,
          endDate: dataFim,
          siOrigem: si,
        ),
      );
      
      if (taskCriada != null) {
        final taskService = widget.taskService ?? TaskService();
        final createdTask = await taskService.createTask(taskCriada);
        try {
          await _service.vincularSITarefa(createdTask.id, si.id);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Tarefa criada. Não foi possível confirmar o vínculo com a SI ${si.solicitacao}.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
        if (mounted) {
          await _loadSIsProgramadas();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Tarefa criada e vinculada à SI ${si.solicitacao} com sucesso!'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao criar tarefa: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // Vincular SI a uma tarefa existente
  Future<void> _vincularSITarefaExistente(SI si) async {
    if (_sisVinculando.contains(si.id)) return;
    setState(() {
      _sisVinculando.add(si.id);
    });

    try {
      final taskService = widget.taskService ?? TaskService();
      // Extrair local da SI para pré-filtrar tarefas do mesmo local (apenas local e localInstalacao)
      final locaisSI = <String>[];
      if (si.local != null && si.local!.trim().isNotEmpty) {
        locaisSI.add(si.local!.trim());
      }
      if (si.localInstalacao != null && si.localInstalacao!.trim().isNotEmpty) {
        locaisSI.add(si.localInstalacao!.trim());
      }

      final localSIPrincipal = (si.local != null && si.local!.trim().isNotEmpty)
          ? si.local!.trim()
          : (locaisSI.isNotEmpty ? locaisSI.first : null);

      final tarefaSelecionada = await TaskSelectionDialog.openWithLoading(
        context,
        loadTasks: taskService.getTasksForSelection,
        siSolicitacao: si.solicitacao,
        localPadrao: localSIPrincipal,
        locaisPadrao: locaisSI,
      );

      if (tarefaSelecionada != null && mounted) {
        try {
          await _service.vincularSITarefa(tarefaSelecionada.id, si.id);
          await _loadSIsProgramadas();
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('SI ${si.solicitacao} vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } catch (e, stackTrace) {
          print('❌ Erro ao vincular SI: $e');
          print('❌ Stack trace: $stackTrace');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular SI: ${e.toString()}'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 5),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao vincular SI: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sisVinculando.remove(si.id);
        });
      }
    }
  }

  // Navegar para tarefa vinculada
  Future<void> _navegarParaTarefa(String? taskId) async {
    if (taskId == null) return;
    if (widget.onOpenLinkedTask != null) {
      await widget.onOpenLinkedTask!(taskId);
      return;
    }

    try {
      final taskService = widget.taskService ?? TaskService();
      final task = await taskService.getTaskById(taskId);
      
      if (task != null && mounted) {
        await showDialog(
          context: context,
          builder: (context) => TaskViewDialog(
            task: task,
            onUpdated: (updatedTask) {
              _loadSIsProgramadas();
            },
          ),
        );
      }
    } catch (e) {
      print('⚠️ Erro ao carregar tarefa: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar tarefa: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Mostrar todas as vinculações de uma SI
  void _mostrarTodasVinculacoes(SI si, List<Map<String, dynamic>> vinculacoes) {
    final isClaro = SIView.isTemaClaroAtivo(context);
    if (isClaro) {
      final colors = context.tfColors;
      final typography = context.tfTypography;
      final spacing = context.tfSpacing;
      showDialog(
        context: context,
        builder: (dialogContext) {
          final screenSize = MediaQuery.sizeOf(dialogContext);
          final maxWidth = math.min(540.0, screenSize.width - 24);
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            elevation: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                maxHeight: screenSize.height * 0.84,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(TFRadius.r12),
                  border: Border.all(color: colors.borderDefault),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(spacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.task_alt,
                            size: 20,
                            color: TFPrimitiveColors.navy800,
                          ),
                          SizedBox(width: spacing.sm),
                          Expanded(
                            child: Text(
                              'Tarefas vinculadas à SI ${si.solicitacao}',
                              style: typography.sectionTitle.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.borderSubtle),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.all(spacing.md),
                        itemCount: vinculacoes.length,
                        itemBuilder: (context, index) {
                          final vinculacao = vinculacoes[index];
                          final tarefa =
                              vinculacao['tarefa'] as Map<String, dynamic>?;
                          final vinculadoEm =
                              vinculacao['vinculado_em'] as DateTime?;
                          if (tarefa == null) return const SizedBox.shrink();

                          final status = tarefa['status'] as String?;
                          final statusColor = _getTaskStatusColorForTheme(
                            status,
                            isClaro: true,
                          );

                          return Card(
                            margin: EdgeInsets.only(
                              bottom: index < vinculacoes.length - 1
                                  ? spacing.sm
                                  : 0,
                            ),
                            elevation: 0,
                            color: colors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              side: BorderSide(color: colors.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(dialogContext);
                                _navegarParaTarefa(tarefa['id'] as String?);
                              },
                              child: Padding(
                                padding: EdgeInsets.all(spacing.md),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            tarefa['tarefa']?.toString() ?? '-',
                                            style: typography.bodyMedium
                                                .copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: colors.textPrimary,
                                            ),
                                            softWrap: true,
                                          ),
                                        ),
                                        SizedBox(width: spacing.xs),
                                        Icon(
                                          Icons.arrow_forward_ios,
                                          size: 14,
                                          color: colors.textSecondary,
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: spacing.xs),
                                    Wrap(
                                      spacing: spacing.sm,
                                      runSpacing: spacing.xs,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (status != null)
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: spacing.sm,
                                              vertical: spacing.xxs,
                                            ),
                                            decoration: BoxDecoration(
                                              color: statusColor,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                TFRadius.r4,
                                              ),
                                            ),
                                            child: Text(
                                              status,
                                              style: typography.labelSmall
                                                  .copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        if (vinculadoEm != null)
                                          Text(
                                            'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                                            style: typography.caption.copyWith(
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Divider(height: 1, color: colors.borderSubtle),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.md,
                        vertical: spacing.xs,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            style: TextButton.styleFrom(
                              foregroundColor: TFPrimitiveColors.navy800,
                              minimumSize: const Size(48, 44),
                            ),
                            child: const Text('Fechar'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tarefas vinculadas à SI ${si.solicitacao}'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: vinculacoes.length,
            itemBuilder: (context, index) {
              final vinculacao = vinculacoes[index];
              final tarefa = vinculacao['tarefa'] as Map<String, dynamic>?;
              final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;
              
              if (tarefa == null) return const SizedBox.shrink();
              
              final status = tarefa['status'] as String?;
              final statusColor = status != null ? _getTaskStatusColor(status) : Colors.grey;
              
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: statusColor,
                    child: const Icon(Icons.task, color: Colors.white, size: 20),
                  ),
                  title: Text(
                    tarefa['tarefa']?.toString() ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (status != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      if (vinculadoEm != null)
                        Text(
                          'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.pop(context);
                    _navegarParaTarefa(tarefa['id'] as String?);
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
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

  Widget _buildClaroPeriodLine(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required bool isOverdue,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final accentColor = isOverdue ? colors.danger : colors.textSecondary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 14, color: accentColor),
        ),
        SizedBox(width: spacing.xs + 2),
        Expanded(
          child: Text(
            '$label: $value',
            style: typography.bodySmall.copyWith(
              fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w600,
              color: isOverdue ? colors.danger : colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }

  Widget _buildClaroPeriodInline(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required bool isOverdue,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final accentColor = isOverdue ? colors.danger : colors.textSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: accentColor),
        SizedBox(width: spacing.xs),
        Flexible(
          child: Text(
            '$label: $value',
            style: typography.bodySmall.copyWith(
              fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w600,
              color: isOverdue ? colors.danger : colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }

  Widget _buildSICardClaro(SI si) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isProgramada = _sisProgramadasIds.contains(si.id);
    final programadasList = isProgramada ? _sisProgramadasInfo[si.id] : null;
    final programadaInfo =
        programadasList?.isNotEmpty == true ? programadasList!.first : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null
        ? _getTaskStatusColorForTheme(tarefaStatus, isClaro: true)
        : null;
    final totalVinculacoes = programadasList?.length ?? 0;
    final emAtraso = _isSiAtrasada(si);
    final localTexto = (si.local != null && si.local!.isNotEmpty)
        ? si.local!
        : (si.localInstalacao ?? '');
    final horaIni = _formatHoraVisivel(si.horaInicio);
    final horaFim = _formatHoraVisivel(si.horaFim);
    final indicatorColor = isProgramada && statusColor != null
        ? statusColor
        : (emAtraso ? colors.danger : colors.borderDefault);
    final statusSistemaColor = _getStatusColorForTheme(
      si.statusSistema,
      isClaro: true,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textScale = SIView.effectiveTextScaleOf(context);
        final isCompact = localWidth < TFBreakpoints.xs;
        final stackDetails = isCompact || textScale >= 1.3;
        final cardBgColor = isProgramada && statusColor != null
            ? Color.alphaBlend(statusColor.withValues(alpha: 0.05), colors.surface)
            : (emAtraso
                ? Color.alphaBlend(colors.danger.withValues(alpha: 0.04), colors.surface)
                : colors.surface);

        return Card(
          key: SIView.cardKey(si.id),
          margin: EdgeInsets.symmetric(
            horizontal: isCompact ? spacing.md : spacing.lg,
            vertical: spacing.xs + 1,
          ),
          elevation: 0,
          color: cardBgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r12),
            side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: indicatorColor, width: 3.5),
              ),
            ),
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.symmetric(
                horizontal: isCompact ? spacing.md : spacing.lg,
                vertical: spacing.xs,
              ),
              childrenPadding: EdgeInsets.zero,
              iconColor: colors.textSecondary,
              collapsedIconColor: colors.textSecondary,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          si.solicitacao,
                          style: typography.cardTitle.copyWith(
                            fontWeight: FontWeight.w700,
                            color: TFPrimitiveColors.navy800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          softWrap: true,
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.copy,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                        padding: EdgeInsets.all(spacing.sm),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _copiarParaAreaTransferencia(
                          si.solicitacao,
                          'SI copiada!',
                        ),
                        tooltip: 'Copiar SI',
                      ),
                    ],
                  ),
                  SizedBox(height: spacing.xs),
                  Wrap(
                    spacing: spacing.xs + 2,
                    runSpacing: spacing.xs + 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (isProgramada &&
                          tarefaStatus != null &&
                          statusColor != null)
                        Container(
                          key: SIView.cardTaskStatusKey(si.id),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.task,
                                color: Colors.white,
                                size: 12,
                              ),
                              SizedBox(width: spacing.xs),
                              Flexible(
                                child: Text(
                                  tarefaStatus,
                                  style: typography.labelSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  softWrap: true,
                                ),
                              ),
                              if (totalVinculacoes > 1) ...[
                                SizedBox(width: spacing.xs),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '+${totalVinculacoes - 1}',
                                    style: typography.micro.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: Text(
                            'Não Programada',
                            style: typography.labelSmall.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            softWrap: true,
                          ),
                        ),
                      if (si.statusSistema != null &&
                          si.statusSistema!.isNotEmpty)
                        Container(
                          key: SIView.cardStatusSistemaKey(si.id),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: statusSistemaColor,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                          child: Text(
                            si.statusSistema!,
                            style: typography.labelSmall.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                            softWrap: true,
                          ),
                        ),
                      if (si.statusUsuario != null &&
                          si.statusUsuario!.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            border: Border.all(color: colors.borderDefault),
                          ),
                          child: Text(
                            si.statusUsuario!,
                            style: typography.labelSmall.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                            softWrap: true,
                          ),
                        ),
                      if (si.tipo != null && si.tipo!.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            border: Border.all(color: colors.borderDefault),
                          ),
                          child: Text(
                            si.tipo!,
                            style: typography.labelSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                            softWrap: true,
                          ),
                        ),
                      if (localTexto.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xxs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: _getLocalColor(localTexto, isDark: false),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                          child: Text(
                            localTexto,
                            style: typography.labelSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _getLocalTextColor(
                                localTexto,
                                isDark: false,
                              ),
                            ),
                            softWrap: true,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              subtitle: Padding(
                padding: EdgeInsets.only(top: spacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (si.dataInicio != null || si.dataFim != null)
                      Container(
                        key: SIView.cardPeriodKey(si.id),
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.sm,
                          vertical: spacing.xs + 2,
                        ),
                        decoration: BoxDecoration(
                          color: emAtraso
                              ? colors.dangerBackground
                              : colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                          border: Border.all(
                            color: emAtraso
                                ? colors.danger.withValues(alpha: 0.45)
                                : colors.borderSubtle,
                          ),
                        ),
                        child: stackDetails
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildClaroPeriodLine(
                                    context,
                                    icon: Icons.schedule,
                                    label: 'Início',
                                    value:
                                        '${si.dataInicio != null ? _formatDate(si.dataInicio!) : '-'}${horaIni != null ? ' $horaIni' : ''}',
                                    isOverdue: false,
                                  ),
                                  SizedBox(height: spacing.xs),
                                  _buildClaroPeriodLine(
                                    context,
                                    icon: emAtraso
                                        ? Icons.warning_amber_rounded
                                        : Icons.event_available_outlined,
                                    label: 'Fim',
                                    value:
                                        '${si.dataFim != null ? _formatDate(si.dataFim!) : '-'}${horaFim != null ? ' $horaFim' : ''}',
                                    isOverdue: emAtraso,
                                  ),
                                ],
                              )
                            : Wrap(
                                spacing: spacing.md,
                                runSpacing: spacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _buildClaroPeriodInline(
                                    context,
                                    icon: Icons.schedule,
                                    label: 'Início',
                                    value:
                                        '${si.dataInicio != null ? _formatDate(si.dataInicio!) : '-'}${horaIni != null ? ' $horaIni' : ''}',
                                    isOverdue: false,
                                  ),
                                  _buildClaroPeriodInline(
                                    context,
                                    icon: emAtraso
                                        ? Icons.warning_amber_rounded
                                        : Icons.event_available_outlined,
                                    label: 'Fim',
                                    value:
                                        '${si.dataFim != null ? _formatDate(si.dataFim!) : '-'}${horaFim != null ? ' $horaFim' : ''}',
                                    isOverdue: emAtraso,
                                  ),
                                ],
                              ),
                      ),
                    if (si.textoBreve != null && si.textoBreve!.isNotEmpty) ...[
                      if (si.dataInicio != null || si.dataFim != null)
                        SizedBox(height: spacing.sm),
                      Text(
                        si.textoBreve!,
                        maxLines: stackDetails ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        softWrap: true,
                        style: typography.bodyMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                    if (isProgramada && tarefa != null) ...[
                      SizedBox(height: spacing.sm),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: SIView.cardLinkedTaskKey(si.id),
                          onTap: () =>
                              _navegarParaTarefa(tarefa['id'] as String?),
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 40),
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.sm,
                              vertical: spacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color: Color.alphaBlend(
                                (statusColor ?? colors.primary)
                                    .withValues(alpha: 0.10),
                                colors.surface,
                              ),
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              border: Border.all(
                                color: (statusColor ?? colors.primary)
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.open_in_new,
                                  size: 16,
                                  color: statusColor ??
                                      SapTableStyle.linkColor(context),
                                ),
                                SizedBox(width: spacing.xs + 2),
                                Flexible(
                                  child: Text(
                                    tarefa['tarefa']?.toString() ?? '-',
                                    style: typography.bodySmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: statusColor ??
                                          SapTableStyle.linkColor(context),
                                      decoration: TextDecoration.underline,
                                    ),
                                    maxLines: stackDetails ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              children: [
                Divider(height: 1, color: colors.borderSubtle),
                Padding(
                  padding: EdgeInsets.all(isCompact ? spacing.md : spacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(
                        'Status Sistema',
                        si.statusSistema,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'Status Usuário',
                        si.statusUsuario,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'Tipo',
                        si.tipo,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'Texto Breve',
                        si.textoBreve,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'Local Instalação',
                        si.localInstalacao,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'Cen',
                        si.cen,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      _buildInfoRow(
                        'CntrTrab',
                        si.cntrTrab,
                        claroStyle: true,
                        stacked: stackDetails,
                      ),
                      if (si.dataInicio != null)
                        _buildInfoRow(
                          'Data Início',
                          _formatDate(si.dataInicio!),
                          claroStyle: true,
                          stacked: stackDetails,
                        ),
                      if (si.dataFim != null)
                        _buildInfoRow(
                          'Data Fim',
                          _formatDate(si.dataFim!),
                          claroStyle: true,
                          stacked: stackDetails,
                        ),
                      SizedBox(height: spacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: isCompact
                              ? WrapAlignment.start
                              : WrapAlignment.end,
                          spacing: spacing.sm,
                          runSpacing: spacing.sm,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _canEditTasks
                                  ? () => _criarTarefaDaSI(si)
                                  : null,
                              icon: const Icon(Icons.add_task, size: 18),
                              label: const Text('Criar Tarefa'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.success,
                                foregroundColor: colors.successForeground,
                                disabledBackgroundColor: colors.disabled,
                                disabledForegroundColor: colors.textDisabled,
                                elevation: 0,
                                minimumSize: const Size(48, 44),
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: spacing.sm,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _sisVinculando.contains(si.id)
                                  ? null
                                  : () => _vincularSITarefaExistente(si),
                              icon: _sisVinculando.contains(si.id)
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.primary,
                                      ),
                                    )
                                  : const Icon(Icons.link, size: 18),
                              label: const Text('Vincular a Tarefa'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.primary,
                                side: BorderSide(color: colors.borderDefault),
                                minimumSize: const Size(48, 44),
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: spacing.sm,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isProgramada &&
                          programadasList != null &&
                          programadasList.isNotEmpty) ...[
                        Divider(height: spacing.xxl, color: colors.borderSubtle),
                        Text(
                          'Tarefas Vinculadas (${programadasList.length})',
                          style: typography.sectionTitle.copyWith(
                            color: TFPrimitiveColors.navy800,
                            fontWeight: FontWeight.w700,
                          ),
                          softWrap: true,
                        ),
                        SizedBox(height: spacing.sm),
                        ...programadasList.asMap().entries.map((entry) {
                          final index = entry.key;
                          final vinculacao = entry.value;
                          final tarefaVinculada =
                              vinculacao['tarefa'] as Map<String, dynamic>?;
                          final statusTarefa =
                              tarefaVinculada?['status'] as String?;
                          final statusColorTarefa = statusTarefa != null
                              ? _getTaskStatusColorForTheme(
                                  statusTarefa,
                                  isClaro: true,
                                )
                              : null;
                          final vinculadoEm =
                              vinculacao['vinculado_em'] as DateTime?;

                          return Card(
                            margin: EdgeInsets.only(
                              bottom: index < programadasList.length - 1
                                  ? spacing.md
                                  : 0,
                            ),
                            elevation: 0,
                            clipBehavior: Clip.antiAlias,
                            color: Color.alphaBlend(
                              (statusColorTarefa ?? colors.borderDefault)
                                  .withValues(alpha: 0.08),
                              colors.surface,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              side: BorderSide(
                                color: (statusColorTarefa ?? colors.borderDefault)
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _navegarParaTarefa(
                                tarefaVinculada?['id'] as String?,
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(spacing.md),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (stackDetails) ...[
                                      Text(
                                        tarefaVinculada?['tarefa']?.toString() ??
                                            '-',
                                        style: typography.bodyMedium.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: statusColorTarefa ??
                                              SapTableStyle.linkColor(context),
                                          decoration: TextDecoration.underline,
                                        ),
                                        softWrap: true,
                                      ),
                                      if (statusTarefa != null &&
                                          statusColorTarefa != null) ...[
                                        SizedBox(height: spacing.xs),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: spacing.sm,
                                            vertical: spacing.xxs + 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusColorTarefa,
                                            borderRadius: BorderRadius.circular(
                                              TFRadius.r4,
                                            ),
                                          ),
                                          child: Text(
                                            statusTarefa,
                                            style: typography.labelSmall
                                                .copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ] else
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              tarefaVinculada?['tarefa']
                                                      ?.toString() ??
                                                  '-',
                                              style: typography.bodyMedium
                                                  .copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: statusColorTarefa ??
                                                    SapTableStyle.linkColor(
                                                      context,
                                                    ),
                                                decoration:
                                                    TextDecoration.underline,
                                              ),
                                              softWrap: true,
                                            ),
                                          ),
                                          if (statusTarefa != null &&
                                              statusColorTarefa != null) ...[
                                            SizedBox(width: spacing.sm),
                                            Container(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: spacing.sm,
                                                vertical: spacing.xxs + 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: statusColorTarefa,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  TFRadius.r4,
                                                ),
                                              ),
                                              child: Text(
                                                statusTarefa,
                                                style: typography.labelSmall
                                                    .copyWith(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    if (vinculadoEm != null) ...[
                                      SizedBox(height: spacing.xs),
                                      Text(
                                        'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSICard(SI si) {
    if (SIView.isTemaClaroAtivo(context)) {
      return _buildSICardClaro(si);
    }

    final colors = context.tfColors;
    final isProgramada = _sisProgramadasIds.contains(si.id);
    final programadasList = isProgramada ? _sisProgramadasInfo[si.id] : null;
    final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null ? _getTaskStatusColor(tarefaStatus) : null;
    
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emAtraso = _isSiAtrasada(si);
    final localTexto = (si.local != null && si.local!.isNotEmpty)
        ? si.local!
        : (si.localInstalacao ?? '');
    final horaIni = _formatHoraVisivel(si.horaInicio);
    final horaFim = _formatHoraVisivel(si.horaFim);
    final indicatorColor = isProgramada && statusColor != null
        ? statusColor
        : (emAtraso ? colors.danger : colors.borderDefault);

    return Card(
      key: SIView.cardKey(si.id),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      elevation: 0,
      color: isProgramada && statusColor != null
          ? statusColor.withValues(alpha: isDark ? 0.10 : 0.05)
          : (emAtraso ? colors.danger.withValues(alpha: isDark ? 0.08 : 0.035) : colors.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: indicatorColor, width: 3.5)),
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          title: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                si.solicitacao,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: SapTableStyle.linkColor(context),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Tooltip(
                message: 'Copiar SI',
                child: InkWell(
                  onTap: () => _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
                  child: Icon(Icons.copy, size: 15, color: colors.textSecondary),
                ),
              ),
              if (si.tipo != null && si.tipo!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Text(
                    si.tipo!,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: colors.textPrimary),
                  ),
                ),
              if (localTexto.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getLocalColor(localTexto, isDark: isDark),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    localTexto,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _getLocalTextColor(localTexto, isDark: isDark),
                    ),
                  ),
                ),
              if (si.statusSistema != null && si.statusSistema!.isNotEmpty)
                Container(
                  key: SIView.cardStatusSistemaKey(si.id),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getStatusColor(si.statusSistema),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    si.statusSistema!,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              if (si.statusUsuario != null && si.statusUsuario!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Text(
                    si.statusUsuario!,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: colors.textPrimary),
                  ),
                ),
              if (isProgramada && tarefaStatus != null && statusColor != null)
                Container(
                  key: SIView.cardTaskStatusKey(si.id),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.task, color: Colors.white, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        tarefaStatus,
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Não Programada',
                    style: TextStyle(color: colors.textSecondary, fontSize: 10.5, fontWeight: FontWeight.w500),
                  ),
                ),
              if (si.dataInicio != null || si.dataFim != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      emAtraso ? Icons.warning_amber_rounded : Icons.schedule,
                      size: 13,
                      color: emAtraso ? colors.danger : colors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${si.dataInicio != null ? _formatDate(si.dataInicio!) : '-'}${horaIni != null ? ' $horaIni' : ''}'
                      ' → '
                      '${si.dataFim != null ? _formatDate(si.dataFim!) : '-'}${horaFim != null ? ' $horaFim' : ''}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: emAtraso ? FontWeight.w700 : FontWeight.w500,
                        color: emAtraso ? colors.danger : colors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (si.textoBreve != null && si.textoBreve!.isNotEmpty)
                  Text(
                    si.textoBreve!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: colors.textPrimary),
                  ),
                if (isProgramada && tarefa != null) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => _navegarParaTarefa(tarefa['id'] as String?),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (statusColor ?? colors.primary).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: (statusColor ?? colors.primary).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.open_in_new,
                            size: 14,
                            color: statusColor ?? SapTableStyle.linkColor(context),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              tarefa['tarefa']?.toString() ?? '-',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: statusColor ?? SapTableStyle.linkColor(context),
                                decoration: TextDecoration.underline,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Status Sistema', si.statusSistema),
                _buildInfoRow('Status Usuário', si.statusUsuario),
                _buildInfoRow('Tipo', si.tipo),
                _buildInfoRow('Texto Breve', si.textoBreve),
                _buildInfoRow('Local Instalação', si.localInstalacao),
                _buildInfoRow('Cen', si.cen),
                _buildInfoRow('CntrTrab', si.cntrTrab),
                if (si.dataInicio != null)
                  _buildInfoRow('Data Início', _formatDate(si.dataInicio!)),
                if (si.dataFim != null)
                  _buildInfoRow('Data Fim', _formatDate(si.dataFim!)),
                
                // Botões de ação
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _canEditTasks ? () => _criarTarefaDaSI(si) : null,
                      icon: const Icon(Icons.add_task, size: 18),
                      label: const Text('Criar Tarefa'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.success,
                        foregroundColor: colors.surface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _sisVinculando.contains(si.id)
                          ? null
                          : () => _vincularSITarefaExistente(si),
                      icon: _sisVinculando.contains(si.id)
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
                            )
                          : const Icon(Icons.link, size: 18),
                      label: const Text('Vincular a Tarefa'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        side: BorderSide(color: colors.borderSubtle),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      ),
                    ),
                  ],
                ),
                
                // Mostrar tarefas vinculadas se houver
                if (isProgramada && programadasList != null && programadasList.isNotEmpty) ...[
                  const Divider(height: 32),
                  Text(
                    'Tarefas Vinculadas (${programadasList.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  ...programadasList.asMap().entries.map((entry) {
                    final index = entry.key;
                    final vinculacao = entry.value;
                    final tarefaVinculada = vinculacao['tarefa'] as Map<String, dynamic>?;
                    final statusTarefa = tarefaVinculada?['status'] as String?;
                    final statusColorTarefa = statusTarefa != null ? _getTaskStatusColor(statusTarefa) : null;
                    final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;
                    
                    return Card(
                      margin: EdgeInsets.only(bottom: index < programadasList.length - 1 ? 16 : 0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: statusColorTarefa?.withOpacity(0.1) ?? Colors.grey[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: statusColorTarefa ?? Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => _navegarParaTarefa(tarefaVinculada?['id'] as String?),
                                  child: Text(
                                    tarefaVinculada?['tarefa']?.toString() ?? '-',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: statusColorTarefa ?? Colors.blue[700],
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                              if (statusTarefa != null && statusColorTarefa != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColorTarefa,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    statusTarefa,
                                    style: const TextStyle(color: Colors.white, fontSize: 10),
                                  ),
                                ),
                            ],
                          ),
                          if (vinculadoEm != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ],
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String? value, {
    bool claroStyle = false,
    bool stacked = false,
    double labelWidth = 150.0,
  }) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    if (claroStyle) {
      final colors = context.tfColors;
      final typography = context.tfTypography;
      final spacing = context.tfSpacing;

      if (stacked) {
        return Padding(
          padding: EdgeInsets.symmetric(vertical: spacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label:',
                style: typography.labelSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
              SizedBox(height: spacing.xxs),
              Text(
                value,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                ),
                softWrap: true,
              ),
            ],
          ),
        );
      }

      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                '$label:',
                style: typography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                value,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }



  Widget _buildMultiSelectFilterField(
    String label,
    Set<String> selectedValues,
    List<String> options,
    Function(Set<String>) onChanged, {
    String? searchHint,
  }) {
    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => MultiSelectFilterDialog(
            title: label,
            options: options,
            selectedValues: selectedValues,
            onSelectionChanged: (newValues) {
              onChanged(newValues);
            },
            searchHint: searchHint,
          ),
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
          suffixIcon: const Icon(Icons.arrow_drop_down),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        ),
        child: Text(
          selectedValues.isEmpty
              ? 'Todos'
              : selectedValues.length == 1
                  ? selectedValues.first
                  : '${selectedValues.length} selecionado(s)',
          style: TextStyle(
            color: selectedValues.isEmpty ? Colors.grey[600] : Colors.black,
          ),
        ),
      ),
    );
  }

  Widget _buildDateFilterField(String label, DateTime? value, Function(DateTime?) onChanged) {
    return InkWell(
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );
        if (date != null) {
          onChanged(date);
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
          suffixIcon: const Icon(Icons.calendar_today),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        ),
        child: Text(
          value != null
              ? '${value.day}/${value.month}/${value.year}'
              : 'Selecione',
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('ABER')) return Colors.orange;
    if (status.contains('CAPC')) return Colors.blue;
    if (status.contains('DMNV')) return Colors.red;
    if (status.contains('ERRD')) return Colors.red;
    if (status.contains('SCDM')) return Colors.green;
    return Colors.grey;
  }

  Color _getStatusColorForTheme(String? status, {required bool isClaro}) {
    if (!isClaro) return _getStatusColor(status);
    if (status == null) return TFPrimitiveColors.slate600;
    if (status.contains('ABER')) return TFPrimitiveColors.amber700;
    if (status.contains('CAPC')) return TFPrimitiveColors.blue700;
    if (status.contains('DMNV')) return TFPrimitiveColors.red700;
    if (status.contains('ERRD')) return TFPrimitiveColors.red700;
    if (status.contains('SCDM')) return TFPrimitiveColors.green700;
    return TFPrimitiveColors.slate600;
  }

  Widget _buildSplitTabelaGanttView() {
    final List<Task> tasksForGantt = _sis.map((si) => _convertSIToTask(si)).toList();

    DateTime ganttStartDate = DateTime.now().subtract(const Duration(days: 7));
    DateTime ganttEndDate = DateTime.now().add(const Duration(days: 30));

    if (_sis.isNotEmpty) {
      DateTime? minDate;
      DateTime? maxDate;
      for (final task in tasksForGantt) {
        final inicio = task.dataInicio;
        final fim = task.dataFim;
        if (minDate == null || inicio.isBefore(minDate)) minDate = inicio;
        if (maxDate == null || fim.isAfter(maxDate)) maxDate = fim;
      }
      if (minDate != null) ganttStartDate = minDate.subtract(const Duration(days: 2));
      if (maxDate != null) ganttEndDate = maxDate.add(const Duration(days: 5));
    }

    return ResizablePanel(
      initialLeftWidth: MediaQuery.of(context).size.width * 0.5,
      minLeftWidth: 250,
      minRightWidth: 250,
      leftChild: _buildTabelaView(controller: _tableVerticalScrollController),
      rightChild: GanttChart(
        key: ValueKey('gantt_chart_sis_${tasksForGantt.length}_$_ganttScale'),
        tasks: tasksForGantt,
        startDate: ganttStartDate,
        endDate: ganttEndDate,
        scale: _ganttScale,
        onScaleChanged: (v) => setState(() => _ganttScale = v),
        scrollController: _ganttVerticalScrollController,
      ),
    );
  }

  bool _isSiAtrasada(SI si) {
    if (si.dataFim == null) return false;
    final statusSis = si.statusSistema?.toUpperCase() ?? '';
    final statusUsr = si.statusUsuario?.toUpperCase() ?? '';
    final isConcluida = statusSis.contains('CONC') ||
        statusSis.contains('CANC') ||
        statusSis.contains('ENC') ||
        statusUsr.contains('CONC') ||
        statusUsr.contains('CANC');
    if (isConcluida) return false;
    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    return si.dataFim!.isBefore(hojeSemHora);
  }

  Widget _buildTabelaView({ScrollController? controller}) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = SIView.isTemaClaroAtivo(context);
    final textScale = SIView.effectiveTextScaleOf(context);
    final headerStyle = SapTableStyle.headerTextStyle(context);

    final double headingRowHeight = isClaro
        ? math.max(
            SapTableStyle.headingRowHeight,
            (SapTableStyle.headingRowHeight + (textScale - 1.0) * 28.0)
                .ceilToDouble(),
          )
        : SapTableStyle.headingRowHeight;
    final double baseMinRowHeight = SapTableStyle.dataRowMinHeight(context);
    final double dataRowMinHeight = isClaro
        ? math.max(
            baseMinRowHeight,
            (baseMinRowHeight * textScale).ceilToDouble(),
          )
        : baseMinRowHeight;
    final double dataRowMaxHeight = isClaro
        ? double.infinity
        : SapTableStyle.dataRowMaxHeight(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scrollbar(
          controller: _tableHorizontalScrollController,
          thumbVisibility: true,
          scrollbarOrientation: ScrollbarOrientation.bottom,
          notificationPredicate: (notif) =>
              notif.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            key: SIView.tableHorizontalScrollKey,
            controller: _tableHorizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: SingleChildScrollView(
                key: SIView.tableVerticalScrollKey,
                controller: controller,
                child: SapTableStyle.wrapDataTable(
                  context,
                  child: DataTable(
              key: SIView.dataTableKey,
              sortColumnIndex: _sortColumnIndex,
              sortAscending: _ordenacaoAscendente,
              border: SapTableStyle.tableBorder(context),
              headingRowColor: WidgetStateProperty.all(SapTableStyle.headerNavy(context)),
              headingRowHeight: headingRowHeight,
              dataRowMinHeight: dataRowMinHeight,
              dataRowMaxHeight: dataRowMaxHeight,
              columnSpacing: SapTableStyle.columnSpacing,
              horizontalMargin: SapTableStyle.horizontalMargin,
              dividerThickness: SapTableStyle.dividerThickness,
              columns: [
                DataColumn(label: Text('Ações', style: headerStyle)),
                DataColumn(label: Text('Status', style: headerStyle)),
                DataColumn(
                  label: Text('Solicitação', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Tipo', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Texto Breve', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Status Sistema', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Status Usuário', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Local Instalação', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(label: Text('Tarefa Vinculada', style: headerStyle)),
                DataColumn(
                  label: Text('Data Início', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Data Fim', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
                DataColumn(
                  label: Text('Cen', style: headerStyle),
                  onSort: (col, asc) => _mudarOrdenacao(col, asc),
                ),
              ],
              rows: _sis.map((si) {
                final isProgramada = _sisProgramadasIds.contains(si.id);
                final programadasList = isProgramada ? _sisProgramadasInfo[si.id] : null;
                final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
                final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
                final tarefaStatus = tarefa?['status'] as String?;
                final statusColor = tarefaStatus != null
                    ? _getTaskStatusColorForTheme(tarefaStatus, isClaro: isClaro)
                    : null;
                final totalVinculacoes = programadasList?.length ?? 0;
                final emAtraso = _isSiAtrasada(si);
                final indicatorColor = isProgramada && statusColor != null
                    ? statusColor
                    : (emAtraso ? colors.danger : colors.borderDefault);

                return DataRow(
                  color: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return SapTableStyle.toolbarAccent(context).withValues(alpha: isDark ? 0.18 : 0.06);
                    }
                    if (isProgramada && statusColor != null) {
                      return statusColor.withValues(alpha: isDark ? 0.10 : 0.05);
                    }
                    if (emAtraso) {
                      return colors.danger.withValues(alpha: isDark ? 0.08 : 0.035);
                    }
                    return null;
                  }),
                  cells: [
                    DataCell(
                      Padding(
                        padding: isClaro
                            ? EdgeInsets.symmetric(vertical: spacing.xs)
                            : EdgeInsets.zero,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Indicador lateral semântico ADD-08C (3px)
                            Container(
                              width: 3,
                              height: isClaro
                                  ? (26.0 * textScale).clamp(26.0, 44.0)
                                  : 26,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: indicatorColor,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Tooltip(
                              message: 'Visualizar Detalhes',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: SIView.tableDetailsButtonKey(si.id),
                                  onTap: () => _mostrarDetalhesSI(si),
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  child: Container(
                                    constraints: isClaro
                                        ? const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          )
                                        : null,
                                    padding: EdgeInsets.all(isClaro ? 7 : 5),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSecondary,
                                      borderRadius: BorderRadius.circular(TFRadius.r4),
                                      border: Border.all(
                                        color: isClaro
                                            ? colors.borderDefault
                                            : colors.borderSubtle,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.visibility,
                                      size: isClaro ? 16 : 15,
                                      color: SapTableStyle.linkColor(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: 'Criar Tarefa',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _canEditTasks ? () => _criarTarefaDaSI(si) : null,
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  child: Container(
                                    constraints: isClaro
                                        ? const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          )
                                        : null,
                                    padding: EdgeInsets.all(isClaro ? 7 : 5),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSecondary,
                                      borderRadius: BorderRadius.circular(TFRadius.r4),
                                      border: Border.all(
                                        color: isClaro
                                            ? colors.borderDefault
                                            : colors.borderSubtle,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.add_task,
                                      size: isClaro ? 16 : 15,
                                      color: _canEditTasks ? colors.success : colors.textDisabled,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: 'Vincular a Tarefa',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _sisVinculando.contains(si.id)
                                      ? null
                                      : () => _vincularSITarefaExistente(si),
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  child: Container(
                                    constraints: isClaro
                                        ? const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          )
                                        : null,
                                    padding: EdgeInsets.all(isClaro ? 7 : 5),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSecondary,
                                      borderRadius: BorderRadius.circular(TFRadius.r4),
                                      border: Border.all(
                                        color: isClaro
                                            ? colors.borderDefault
                                            : colors.borderSubtle,
                                      ),
                                    ),
                                    child: _sisVinculando.contains(si.id)
                                        ? SizedBox(
                                            width: isClaro ? 16 : 15,
                                            height: isClaro ? 16 : 15,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
                                          )
                                        : Icon(
                                            Icons.link,
                                            size: isClaro ? 16 : 15,
                                            color: colors.info,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                DataCell(
                  Padding(
                    padding: isClaro
                        ? EdgeInsets.symmetric(vertical: spacing.xs)
                        : EdgeInsets.zero,
                    child: isProgramada && tarefaStatus != null && statusColor != null
                        ? Container(
                            key: SIView.tableTaskStatusKey(si.id),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.task, color: Colors.white, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  tarefaStatus,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (totalVinculacoes > 1) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isClaro
                                          ? Colors.black.withValues(alpha: 0.22)
                                          : Colors.white.withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '+${totalVinculacoes - 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.surfaceSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: isClaro
                                  ? Border.all(color: colors.borderSubtle)
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.cancel_outlined, color: colors.textMuted, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  'Não Programada',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        si.solicitacao,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isClaro
                              ? TFPrimitiveColors.navy800
                              : SapTableStyle.linkColor(context),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Copiar número da SI',
                        child: InkWell(
                          onTap: () => _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                          child: Padding(
                            padding: isClaro
                                ? const EdgeInsets.all(6)
                                : EdgeInsets.zero,
                            child: Icon(Icons.copy, size: 14, color: colors.textSecondary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => _mostrarDetalhesSI(si),
                ),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      si.tipo ?? '-',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: colors.textPrimary),
                    ),
                  ),
                ),
                DataCell(
                  Tooltip(
                    message: si.textoBreve ?? '-',
                    child: Padding(
                      padding: isClaro
                          ? EdgeInsets.symmetric(vertical: spacing.xs)
                          : EdgeInsets.zero,
                      child: SizedBox(
                        width: 280,
                        child: Text(
                          si.textoBreve ?? '-',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: colors.textPrimary),
                        ),
                      ),
                    ),
                  ),
                ),
                DataCell(
                  Container(
                    key: SIView.tableStatusSistemaKey(si.id),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: _getStatusColorForTheme(si.statusSistema, isClaro: isClaro),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      si.statusSistema ?? '-',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                DataCell(
                  si.statusUsuario != null && si.statusUsuario!.isNotEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: Text(
                            si.statusUsuario!,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: colors.textPrimary),
                          ),
                        )
                      : Text('-', style: TextStyle(color: colors.textMuted)),
                ),
                DataCell(
                  Builder(
                    builder: (context) {
                      final localTexto = (si.local != null && si.local!.isNotEmpty)
                          ? si.local!
                          : (si.localInstalacao ?? '-');
                      if (localTexto == '-') {
                        return const Text('-', style: TextStyle(color: Colors.grey));
                      }
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _getLocalColor(localTexto, isDark: isDark),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          localTexto,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _getLocalTextColor(localTexto, isDark: isDark),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
                DataCell(
                  isProgramada && tarefa != null
                      ? InkWell(
                          key: SIView.tableLinkedTaskKey(si.id),
                          onTap: totalVinculacoes > 1
                              ? () => _mostrarTodasVinculacoes(si, programadasList!)
                              : () => _navegarParaTarefa(tarefa['id'] as String?),
                          child: Padding(
                            padding: isClaro
                                ? EdgeInsets.symmetric(vertical: spacing.xs)
                                : EdgeInsets.zero,
                            child: SizedBox(
                              width: 200,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      tarefa['tarefa']?.toString() ?? '-',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: totalVinculacoes > 1
                                            ? (isClaro
                                                ? TFPrimitiveColors.amber700
                                                : Colors.orange)
                                            : (isClaro
                                                ? SapTableStyle.linkColor(context)
                                                : colors.primary),
                                        decoration: TextDecoration.underline,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (totalVinculacoes > 1) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isClaro
                                            ? TFPrimitiveColors.amber700
                                            : Colors.orange,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '$totalVinculacoes',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        )
                      : Text('-', style: TextStyle(color: colors.textMuted)),
                ),
                DataCell(
                  Builder(
                    builder: (context) {
                      final horaIni = _formatHoraVisivel(si.horaInicio);
                      if (si.dataInicio == null) {
                        return Text('-', style: TextStyle(color: colors.textMuted));
                      }
                      return Tooltip(
                        message: si.horaInicio != null
                            ? 'Início: ${_formatDate(si.dataInicio!)} às ${si.horaInicio}'
                            : 'Início: ${_formatDate(si.dataInicio!)}',
                        child: Padding(
                          padding: isClaro
                              ? EdgeInsets.symmetric(vertical: spacing.xs)
                              : EdgeInsets.zero,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatDate(si.dataInicio!),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (horaIni != null)
                                Text(
                                  horaIni,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                DataCell(
                  Builder(
                    builder: (context) {
                      final horaFim = _formatHoraVisivel(si.horaFim);
                      if (emAtraso && si.dataFim != null) {
                        return Tooltip(
                          message: si.horaFim != null
                              ? 'SI aberta com Data Fim ultrapassada (${_formatDate(si.dataFim!)} às ${si.horaFim})'
                              : 'SI aberta com Data Fim ultrapassada (${_formatDate(si.dataFim!)})',
                          child: Padding(
                            padding: isClaro
                                ? EdgeInsets.symmetric(vertical: spacing.xs)
                                : EdgeInsets.zero,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: colors.danger.withValues(alpha: 0.4)),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.warning_amber_rounded, size: 13, color: colors.danger),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatDate(si.dataFim!),
                                        style: TextStyle(
                                          color: colors.danger,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (horaFim != null)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 17),
                                      child: Text(
                                        horaFim,
                                        style: TextStyle(
                                          color: colors.danger,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 10.5,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      if (si.dataFim == null) {
                        return Text('-', style: TextStyle(color: colors.textMuted));
                      }
                      return Tooltip(
                        message: si.horaFim != null
                            ? 'Fim: ${_formatDate(si.dataFim!)} às ${si.horaFim}'
                            : 'Fim: ${_formatDate(si.dataFim!)}',
                        child: Padding(
                          padding: isClaro
                              ? EdgeInsets.symmetric(vertical: spacing.xs)
                              : EdgeInsets.zero,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatDate(si.dataFim!),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (horaFim != null)
                                Text(
                                  horaFim,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                DataCell(
                  Text(
                    si.cen ?? '-',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textSecondary,
                      fontFeatures: isClaro
                          ? const [FontFeature.tabularFigures()]
                          : null,
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
                ),
              ),
            ),
          ),
        ),
      );
      },
    );
  }

  void _mostrarDetalhesSI(SI si) {
    final isClaro = SIView.isTemaClaroAtivo(context);
    if (isClaro) {
      showDialog(
        context: context,
        builder: (dialogContext) => _SIDetailsDialogClaro(
          si: si,
          formatDate: _formatDate,
          onCopySI: () =>
              _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        key: SIView.detailsDialogKey,
        title: Row(
          children: [
            Expanded(
              child: Text('Detalhes da SI: ${si.solicitacao}'),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.blue),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
              tooltip: 'Copiar SI',
            ),
          ],
        ),
        content: SingleChildScrollView(
          key: SIView.detailsScrollKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInfoRow('Solicitação', si.solicitacao),
              _buildInfoRow('Tipo', si.tipo),
              _buildInfoRow('Status Sistema', si.statusSistema),
              _buildInfoRow('Status Usuário', si.statusUsuario),
              _buildInfoRow('Texto Breve', si.textoBreve),
              if (si.local != null && si.local!.isNotEmpty)
                _buildInfoRow('Local', si.local),
              _buildInfoRow('Local Instalação', si.localInstalacao),
              if (si.atribAT != null && si.atribAT!.isNotEmpty)
                _buildInfoRow('Atrib. AT', si.atribAT),
              _buildInfoRow('Criado Por', si.criadoPor),
              _buildInfoRow('Cen', si.cen),
              _buildInfoRow('CntrTrab', si.cntrTrab),
              if (si.dataCriacao != null)
                _buildInfoRow('Data Criação', _formatDate(si.dataCriacao!)),
              if (si.dataInicio != null)
                _buildInfoRow('Data Início', '${_formatDate(si.dataInicio!)}${si.horaInicio != null ? ' às ${si.horaInicio}' : ''}'),
              if (si.dataFim != null)
                _buildInfoRow('Data Fim', '${_formatDate(si.dataFim!)}${si.horaFim != null ? ' às ${si.horaFim}' : ''}'),
              if (si.dataImportacao != null)
                _buildInfoRow('Data Importação', _formatDate(si.dataImportacao!)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportarSIs() async {
    if (widget.searchQuery.trim().isNotEmpty &&
        (_isLoading || _falhaAoCarregarSIs)) return;
    final sisParaExportar = _todasSIs.isNotEmpty ? _todasSIs : _sis;
    const headers = [
      'Solicitação (SI)',
      'Tipo',
      'Local',
      'Local Instalação',
      'Texto Breve',
      'Status Programação',
      'Tarefa Vinculada',
      'Status Tarefa',
      'Data Início',
      'Hora Início',
      'Data Fim',
      'Hora Fim',
      'Status Sistema',
      'Status Usuário',
      'Atrib. AT',
      'Centro Trabalho',
      'Criado Por',
    ];

    final rows = sisParaExportar.map((si) {
      final isProgramada = _sisProgramadasIds.contains(si.id);
      final vinculos = isProgramada ? (_sisProgramadasInfo[si.id] ?? []) : [];
      final tarefasStr = vinculos
          .map((v) =>
              (v['tarefa'] as Map<String, dynamic>?)?['tarefa']?.toString() ??
              '')
          .where((s) => s.isNotEmpty)
          .join(', ');
      final tarefaStatus = vinculos.isNotEmpty
          ? ((vinculos.first['tarefa'] as Map<String, dynamic>?)?['status']
                  ?.toString() ??
              '')
          : '';
      return [
        si.solicitacao,
        si.tipo ?? '',
        si.local ?? '',
        si.localInstalacao ?? '',
        si.textoBreve ?? '',
        isProgramada ? 'Programada' : 'Não programada',
        tarefasStr,
        tarefaStatus,
        si.dataInicio != null ? _formatDate(si.dataInicio!) : '',
        si.horaInicio ?? '',
        si.dataFim != null ? _formatDate(si.dataFim!) : '',
        si.horaFim ?? '',
        si.statusSistema ?? '',
        si.statusUsuario ?? '',
        si.atribAT ?? '',
        si.cntrTrab ?? '',
        si.criadoPor ?? '',
      ];
    }).toList();

    await FileExportHelper.exportTabularDialog(
      context,
      title: 'Exportar SIs',
      filePrefix: 'sis',
      itemLabel: 'SI(s)',
      emptyMessage: 'Nenhuma SI disponível para exportação.',
      subject: 'Exportação de SIs SAP',
      headers: headers,
      rows: rows,
    );
  }
}

class _SIDetailsDialogClaro extends StatefulWidget {
  final SI si;
  final String Function(DateTime) formatDate;
  final VoidCallback onCopySI;

  const _SIDetailsDialogClaro({
    required this.si,
    required this.formatDate,
    required this.onCopySI,
  });

  @override
  State<_SIDetailsDialogClaro> createState() => _SIDetailsDialogClaroState();
}

class _SIDetailsDialogClaroState extends State<_SIDetailsDialogClaro> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required IconData icon,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  icon,
                  size: 16,
                  color: TFPrimitiveColors.navy800,
                ),
              ),
              SizedBox(width: spacing.xs + 2),
              Expanded(
                child: Text(
                  title,
                  style: typography.labelLarge.copyWith(
                    color: TFPrimitiveColors.navy800,
                    fontWeight: FontWeight.w700,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          Divider(height: 1, color: colors.borderSubtle),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String? value, {
    required bool stacked,
    required double labelWidth,
  }) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (stacked) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label:',
              style: typography.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
              softWrap: true,
            ),
            SizedBox(height: spacing.xxs),
            Text(
              value,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
              ),
              softWrap: true,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              '$label:',
              style: typography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
              softWrap: true,
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              value,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final si = widget.si;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final screenSize = MediaQuery.sizeOf(context);
    final textScale = SIView.effectiveTextScaleOf(context);

    final insetHorizontal = screenSize.width < 400 ? 12.0 : 24.0;
    final insetVertical = screenSize.height < 700 ? 16.0 : 24.0;
    final maxDialogWidth =
        math.min(740.0, screenSize.width - insetHorizontal * 2);
    final maxDialogHeight = screenSize.height * 0.88;
    final contentPadding = screenSize.width < 400 ? spacing.md : spacing.lg;
    final contentWidth = maxDialogWidth - contentPadding * 2;
    final useTwoSectionColumns = contentWidth >= 560.0 && textScale <= 1.25;
    final stackFieldRows = useTwoSectionColumns
        ? false
        : (contentWidth / textScale) < 360.0;
    final double fieldLabelWidth = useTwoSectionColumns
        ? 124.0
        : (contentWidth * 0.34).clamp(150.0, 230.0);

    final secaoIdentificacao = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSectionHeader(
          context,
          title: 'Identificação e Descrição',
          icon: Icons.description_outlined,
        ),
        _buildDetailRow(
          context,
          'Solicitação',
          si.solicitacao,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'Tipo',
          si.tipo,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'Status Sistema',
          si.statusSistema,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'Status Usuário',
          si.statusUsuario,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'Texto Breve',
          si.textoBreve,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        if (si.local != null && si.local!.isNotEmpty)
          _buildDetailRow(
            context,
            'Local',
            si.local,
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
        _buildDetailRow(
          context,
          'Local Instalação',
          si.localInstalacao,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        if (si.atribAT != null && si.atribAT!.isNotEmpty)
          _buildDetailRow(
            context,
            'Atrib. AT',
            si.atribAT,
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
      ],
    );

    final secaoResponsabilidadeDatas = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSectionHeader(
          context,
          title: 'Responsabilidade e Datas',
          icon: Icons.schedule_outlined,
        ),
        _buildDetailRow(
          context,
          'Criado Por',
          si.criadoPor,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'Cen',
          si.cen,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        _buildDetailRow(
          context,
          'CntrTrab',
          si.cntrTrab,
          stacked: stackFieldRows,
          labelWidth: fieldLabelWidth,
        ),
        if (si.dataCriacao != null)
          _buildDetailRow(
            context,
            'Data Criação',
            widget.formatDate(si.dataCriacao!),
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
        if (si.dataInicio != null)
          _buildDetailRow(
            context,
            'Data Início',
            '${widget.formatDate(si.dataInicio!)}${si.horaInicio != null ? ' às ${si.horaInicio}' : ''}',
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
        if (si.dataFim != null)
          _buildDetailRow(
            context,
            'Data Fim',
            '${widget.formatDate(si.dataFim!)}${si.horaFim != null ? ' às ${si.horaFim}' : ''}',
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
        if (si.dataImportacao != null)
          _buildDetailRow(
            context,
            'Data Importação',
            widget.formatDate(si.dataImportacao!),
            stacked: stackFieldRows,
            labelWidth: fieldLabelWidth,
          ),
      ],
    );

    return Dialog(
      key: SIView.detailsDialogKey,
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: insetHorizontal,
        vertical: insetVertical,
      ),
      elevation: 0,
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: maxDialogWidth,
            maxHeight: maxDialogHeight,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(TFRadius.r12),
            border: Border.all(color: colors.borderDefault),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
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
                padding: EdgeInsets.fromLTRB(
                  contentPadding,
                  spacing.md,
                  spacing.sm,
                  spacing.md,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    top: const BorderSide(
                      color: TFPrimitiveColors.navy800,
                      width: 3,
                    ),
                    bottom: BorderSide(color: colors.borderSubtle),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        'Detalhes da SI: ${si.solicitacao}',
                        style: typography.sectionTitle.copyWith(
                          color: TFPrimitiveColors.navy800,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        softWrap: true,
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.copy,
                        size: 18,
                        color: SapTableStyle.linkColor(context),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      onPressed: widget.onCopySI,
                      tooltip: 'Copiar SI',
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    key: SIView.detailsScrollKey,
                    controller: _scrollController,
                    padding: EdgeInsets.all(contentPadding),
                    child: useTwoSectionColumns
                        ? Row(
                            key: SIView.detailsTwoColumnsKey,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: secaoIdentificacao),
                              SizedBox(width: spacing.xxl),
                              Expanded(child: secaoResponsabilidadeDatas),
                            ],
                          )
                        : Column(
                            key: SIView.detailsSingleColumnKey,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              secaoIdentificacao,
                              SizedBox(height: spacing.lg),
                              secaoResponsabilidadeDatas,
                            ],
                          ),
                  ),
                ),
              ),
              Divider(height: 1, color: colors.borderSubtle),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: contentPadding,
                  vertical: spacing.sm,
                ),
                color: colors.surfaceSecondary.withValues(alpha: 0.4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: TFPrimitiveColors.navy800,
                        minimumSize: const Size(48, 44),
                      ),
                      child: const Text('Fechar'),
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
}

class _ClaroSituationPill extends StatefulWidget {
  final String label;
  final bool isSelected;
  final Color accent;
  final VoidCallback onTap;

  const _ClaroSituationPill({
    required this.label,
    required this.isSelected,
    required this.accent,
    required this.onTap,
  });

  @override
  State<_ClaroSituationPill> createState() => _ClaroSituationPillState();
}

class _ClaroSituationPillState extends State<_ClaroSituationPill> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final borderColor = _isFocused
        ? (widget.isSelected
            ? const Color(0xFF60A5FA)
            : TFPrimitiveColors.navy800)
        : (widget.isSelected
            ? widget.accent
            : SapTableStyle.enabledBorderColor(context));
    final borderWidth = _isFocused ? 2.0 : 1.0;
    final tapHint = widget.label == 'Todas'
        ? 'exibir todas as SIs'
        : 'filtrar SIs ${widget.label.toLowerCase()}';

    return Semantics(
      container: true,
      button: true,
      selected: widget.isSelected,
      onTapHint: tapHint,
      child: Material(
        color: widget.isSelected ? widget.accent : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (focused) {
            if (_isFocused != focused) {
              setState(() => _isFocused = focused);
            }
          },
          focusColor: widget.isSelected
              ? Colors.white.withValues(alpha: 0.22)
              : TFPrimitiveColors.navy800.withValues(alpha: 0.14),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm + 2,
              vertical: spacing.xs + 2,
            ),
            child: Text(
              widget.label,
              style: typography.labelMedium.copyWith(
                color: widget.isSelected ? Colors.white : colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

