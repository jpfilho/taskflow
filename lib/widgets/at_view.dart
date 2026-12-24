import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import '../design_system/taskflow_design_system.dart';
import '../models/at.dart';
import '../services/at_service.dart';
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
import 'ats_dashboard_view.dart';
import 'ats_calendar_view.dart';
import 'gantt_chart.dart';
import 'resizable_panel.dart';
import 'common/sap_table_style.dart';
import '../utils/clipboard_helper.dart';
import '../utils/file_export_helper.dart';
import '../services/screen_filter_cache_service.dart';
import '../services/sap_robo_sync_service.dart';
import 'common/sap_robo_sync_badge.dart';

class ATView extends StatefulWidget {
  final String searchQuery;
  static const Key paginationBarKey = Key('at_pagination_bar');
  static const Key situationFilterGroupKey = Key('at_situation_filter_group');
  static const Key programmingFilterGroupKey =
      Key('at_programming_filter_group');
  static const Key refreshButtonKey = Key('at_header_refresh_button');
  static const Key filtersButtonKey = Key('at_header_filters_button');
  static const Key exportButtonKey = Key('at_header_export_button');
  static const Key filtersPanelKey = Key('at_filters_panel');

  final ATService? atService;
  final StatusService? statusService;
  final AuthServiceSimples? authService;
  final ExecutorService? executorService;
  final TaskService? taskService;
  final bool? initialCanEditTasks;
  final String? initialViewMode;
  final bool useFilterCache;
  final Future<void> Function(BuildContext context, Task task)? onOpenLinkedTask;
  final Widget Function(
    BuildContext context,
    List<AT> ats,
    void Function(AT at) onATTap,
  )? calendarViewBuilder;

  const ATView({
    super.key,
    this.searchQuery = '',
    this.atService,
    this.statusService,
    this.authService,
    this.executorService,
    this.taskService,
    this.initialCanEditTasks,
    this.initialViewMode,
    this.useFilterCache = true,
    this.onOpenLinkedTask,
    this.calendarViewBuilder,
  });

  /// Filtra uma lista de ATs conforme o filtro de programação ('todas', 'programadas', 'nao_programadas').
  static List<AT> filtrarPorProgramacao(
    List<AT> lista, {
    required String filtroProgramacao,
    required Set<String> atsProgramadasIds,
  }) {
    if (filtroProgramacao == 'programadas') {
      return lista.where((at) => atsProgramadasIds.contains(at.id)).toList();
    }
    if (filtroProgramacao == 'nao_programadas') {
      return lista.where((at) => !atsProgramadasIds.contains(at.id)).toList();
    }
    return lista;
  }

  /// Determina se uma AT aberta está com Fim Base ultrapassado, excluindo ATs concluídas (CONC/ENCE/ENTE)
  /// e canceladas (CANC), em alinhamento com AtsDashboardView e SIView.
  static bool isAtAtrasada(AT at, {DateTime? referencia}) {
    final fim = at.dataFim;
    if (fim == null) return false;
    final statusUsr = (at.statusUsuario ?? '').trim().toUpperCase();
    final statusSis = (at.statusSistema ?? '').trim().toUpperCase();
    final isEncerradaOuCancelada = statusUsr.contains('CONC') ||
        statusUsr.contains('CANC') ||
        statusSis.contains('ENCE') ||
        statusSis.contains('ENTE') ||
        statusSis.contains('CANC');
    if (isEncerradaOuCancelada) return false;
    final now = referencia ?? DateTime.now();
    final hojeSemHora = DateTime(now.year, now.month, now.day);
    final fimSemHora = DateTime(fim.year, fim.month, fim.day);
    return fimSemHora.isBefore(hojeSemHora);
  }

  @override
  State<ATView> createState() => _ATViewState();
}

class _ATViewState extends State<ATView> {
  static final ThemeData _lightThemeRef = TaskFlowTheme.light();

  late final ATService _service;
  late final StatusService _statusService;
  AuthServiceSimples? _authService;
  ExecutorService? _executorService;

  bool _canEditTasks = false;
  bool _canEditTasksChecked = false;
  final Set<String> _atsVinculando = {};

  List<AT> _ats = [];
  List<AT> _todasATs = []; // Todas as ATs para calcular estatísticas
  Set<String> _atsProgramadasIds = {}; // IDs das ATs vinculadas a tarefas
  Map<String, List<Map<String, dynamic>>> _atsProgramadasInfo =
      {}; // Lista de vinculações por AT
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = true;
  bool _falhaAoCarregarATs = false;
  Set<String> _filtroStatus = {};
  Set<String> _filtroLocal = {};
  Set<String> _filtroStatusUsuario = {};
  DateTime? _dataInicio;
  DateTime? _dataFim;
  int? _filtroAnoFim;
  int? _filtroMesFim;
  int _totalATs = 0;
  int _paginaAtual = 0;
  int _itensPorPagina = SapTableStyle.defaultRowsPerPage;
  int _loadATsRequestId = 0;
  int _loadTodasATsRequestId = 0;
  int _roboSyncRefreshSeq = 0;
  int? _lastLoadedLimit;
  int? _lastLoadedOffset;
  List<String> _statusDisponiveis = [];
  List<String> _locaisDisponiveis = [];
  List<String> _statusUsuarioDisponiveis = [];
  List<int> _anosFimDisponiveis = [];

  String _modoVisualizacao =
      'tabela'; // 'tabela', 'cards', 'calendario', 'dashboard'
  String _filtroProgramacao =
      'todas'; // 'todas', 'programadas', 'nao_programadas'
  String _filtroTipoAT = 'abertas'; // 'todas', 'abertas', 'concluidas'
  bool _filtrosVisiveis = false;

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
  StreamSubscription<String>? _statusChangeSubscription;

  static const String _filterCacheKey = 'at';

  Future<void> _initAndLoadATs() async {
    await _restoreSavedFilters();
    if (!mounted) return;
    await _loadFiltros();
    if (!mounted) return;
    _loadATs();
    _loadTodasATsParaEstatisticas();
    _loadATsProgramadas();
  }

  Future<void> _restoreSavedFilters() async {
    if (!widget.useFilterCache) return;
    final saved = await ScreenFilterCacheService.instance.loadFilters(
      _filterCacheKey,
    );
    if (saved == null || !mounted) return;
    setState(() {
      _filtroTipoAT =
          ScreenFilterCacheService.readNullableString(saved, 'filtroTipoAT') ??
              'abertas';
      _filtroProgramacao = ScreenFilterCacheService.readNullableString(
            saved,
            'filtroProgramacao',
          ) ??
          'todas';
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
      _filtroAnoFim = ScreenFilterCacheService.readNullableInt(
        saved,
        'filtroAnoFim',
      );
      _filtroMesFim = ScreenFilterCacheService.readNullableInt(
        saved,
        'filtroMesFim',
      );
      _filtrosVisiveis = ScreenFilterCacheService.readBool(
        saved,
        'filtrosVisiveis',
      );
    });
  }

  void _saveSavedFilters() {
    if (!widget.useFilterCache) return;
    ScreenFilterCacheService.instance.saveFilters(_filterCacheKey, {
      'filtroTipoAT': _filtroTipoAT,
      'filtroProgramacao': _filtroProgramacao,
      'filtroStatus': _filtroStatus.toList(),
      'filtroLocal': _filtroLocal.toList(),
      'filtroStatusUsuario': _filtroStatusUsuario.toList(),
      'dataInicio': _dataInicio?.toIso8601String(),
      'dataFim': _dataFim?.toIso8601String(),
      'filtroAnoFim': _filtroAnoFim,
      'filtroMesFim': _filtroMesFim,
      'filtrosVisiveis': _filtrosVisiveis,
    });
  }

  @override
  void initState() {
    super.initState();
    _service = widget.atService ?? ATService();
    _statusService = widget.statusService ?? StatusService();
    if (widget.initialCanEditTasks != null) {
      _canEditTasks = widget.initialCanEditTasks!;
      _canEditTasksChecked = true;
    } else {
      _authService = widget.authService ?? AuthServiceSimples();
      _executorService = widget.executorService ?? ExecutorService();
    }
    if (widget.initialViewMode != null) {
      _modoVisualizacao = widget.initialViewMode!;
    }
    _sincronizarScrolls();
    _loadTaskEditPermission();
    _loadStatus();
    _initAndLoadATs();
    // Escutar mudanças nos status
    _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
      _loadStatus(); // Recarregar quando houver mudança
    });
  }

  Future<void> _loadTaskEditPermission() async {
    if (widget.initialCanEditTasks != null) {
      _canEditTasks = widget.initialCanEditTasks!;
      _canEditTasksChecked = true;
      return;
    }
    try {
      final authService = _authService ??=
          widget.authService ?? AuthServiceSimples();
      final usuario = authService.currentUser;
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
      final executorService = _executorService ??=
          widget.executorService ?? ExecutorService();
      final permitido =
          await executorService.isCoordenadorOuGerentePorLogin(email);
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
        (_dataFim != null ? 1 : 0) +
        (_filtroAnoFim != null ? 1 : 0) +
        (_filtroMesFim != null ? 1 : 0);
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

  Future<void> _loadATsProgramadas() async {
    try {
      final programadas = await _service.getATsProgramadas();
      final ids = <String>{};
      final info = <String, List<Map<String, dynamic>>>{};

      for (final item in programadas) {
        final at = item['at'] as Map<String, dynamic>;
        final atId = at['id'] as String;
        ids.add(atId);

        // Adicionar à lista de vinculações desta AT
        if (!info.containsKey(atId)) {
          info[atId] = [];
        }
        info[atId]!.add(item);
      }

      // Ordenar cada lista por data de vinculação (mais recente primeiro)
      for (final atId in info.keys) {
        info[atId]!.sort((a, b) {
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
          _atsProgramadasIds = ids;
          _atsProgramadasInfo = info;
        });
      }
    } catch (e) {
      print('⚠️ Erro ao carregar ATs programadas: $e');
    }
  }

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary == _lightThemeRef.colorScheme.primary &&
        theme.colorScheme.surface == _lightThemeRef.colorScheme.surface &&
        theme.scaffoldBackgroundColor == _lightThemeRef.scaffoldBackgroundColor;
  }

  double _wcagContrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final brightest = math.max(l1, l2);
    final darkest = math.min(l1, l2);
    return (brightest + 0.05) / (darkest + 0.05);
  }

  Color _ensureWhiteTextContrastLight(Color baseColor) {
    if (_wcagContrastRatio(Colors.white, baseColor) >= 4.5) {
      return baseColor;
    }
    var hsl = HSLColor.fromColor(baseColor);
    while (hsl.lightness > 0.08) {
      hsl = hsl.withLightness((hsl.lightness - 0.04).clamp(0.0, 1.0));
      final candidate = hsl.toColor();
      if (_wcagContrastRatio(Colors.white, candidate) >= 4.7) {
        return candidate;
      }
    }
    return TFPrimitiveColors.navy800;
  }

  Color _getTaskStatusColor(String? status, {bool isLightTheme = false}) {
    if (status == null) {
      return isLightTheme ? TFPrimitiveColors.slate600 : Colors.grey;
    }

    // Buscar status cadastrado
    final statusObj = _statusMap[status];
    if (statusObj != null) {
      return isLightTheme
          ? _ensureWhiteTextContrastLight(statusObj.color)
          : statusObj.color;
    }

    if (isLightTheme) {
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

  Future<void> _loadFiltros() async {
    final valores = await _service.getValoresFiltros();
    if (!mounted) return;
    setState(() {
      _statusDisponiveis = valores['status'] ?? [];
      _locaisDisponiveis = valores['local'] ?? [];
      _statusUsuarioDisponiveis = valores['statusUsuario'] ?? [];
    });
  }

  void _alterarItensPorPagina(int novoLimite) {
    if (!SapTableStyle.rowsPerPageOptions.contains(novoLimite) ||
        _itensPorPagina == novoLimite) {
      return;
    }
    final usandoFiltroProgramacao = _filtroProgramacao != 'todas';
    if (usandoFiltroProgramacao) {
      _loadATsRequestId++;
    }
    setState(() {
      _itensPorPagina = novoLimite;
      _paginaAtual = 0;
      if (usandoFiltroProgramacao) {
        _isLoading = false;
      }
    });
    if (!usandoFiltroProgramacao) {
      _loadATs();
    }
  }

  @override
  void didUpdateWidget(covariant ATView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery.trim() == oldWidget.searchQuery.trim()) return;
    _paginaAtual = 0;
    _todasATs = [];
    _loadATs();
    _loadTodasATsParaEstatisticas();
  }

  Future<void> _loadATs() async {
    final int requestId = ++_loadATsRequestId;
    final termo = widget.searchQuery.trim();
    if (termo.isNotEmpty) _loadTodasATsRequestId++;
    final int requestedLimit = _itensPorPagina;
    final int requestedOffset = _paginaAtual * _itensPorPagina;

    setState(() {
      _isLoading = true;
      _falhaAoCarregarATs = false;
    });

    final periodo = _calcularPeriodo();

    List<String>? backendFiltroStatus;
    Set<String> baseStatusSistema = _statusDisponiveis.isNotEmpty
        ? _statusDisponiveis.toSet()
        : {'PREP', 'LIBE', 'ENCE', 'ENTE'}; // fallback
    if (_filtroStatus.isNotEmpty) {
      baseStatusSistema = _filtroStatus;
    }

    if (_filtroTipoAT == 'abertas') {
      backendFiltroStatus = baseStatusSistema
          .where(
            (s) =>
                !s.toUpperCase().contains('ENCE') &&
                !s.toUpperCase().contains('ENTE'),
          )
          .toList();
      if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
    } else if (_filtroTipoAT == 'concluidas') {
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

    List<String>? backendFiltroStatusUsuario = _filtroStatusUsuario.isEmpty
        ? null
        : _filtroStatusUsuario.toList();
    final List<String>? backendFiltroLocal =
        _filtroLocal.isEmpty ? null : _filtroLocal.toList();
    final DateTime? requestedDataInicio = periodo['inicio'];
    final DateTime? requestedDataFim = periodo['fim'];

    try {
      if (termo.isNotEmpty) {
        final resultados = await _service.buscarATs(
          termo: termo,
          filtroStatus: backendFiltroStatus,
          filtroLocal: backendFiltroLocal,
          filtroStatusUsuario: backendFiltroStatusUsuario,
          dataInicio: requestedDataInicio,
          dataFim: requestedDataFim,
        );
        if (!mounted || requestId != _loadATsRequestId) return;
        setState(() {
          _todasATs = resultados;
          _ats = [];
          _totalATs = resultados.length;
          _paginaAtual = resultados.isEmpty ? 0 : _paginaAtual.clamp(
            0, (resultados.length - 1) ~/ requestedLimit,
          );
          _isLoading = false;
        });
        _loadATsProgramadas();
        return;
      }
      final resultado = await _service.getPaginaATs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: backendFiltroLocal,
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: requestedDataInicio,
        dataFim: requestedDataFim,
        limit: requestedLimit,
        offset: requestedOffset,
      );
      if (!mounted || requestId != _loadATsRequestId) return;

      if (requestedOffset > 0 && requestedOffset >= resultado.total) {
        _paginaAtual = 0;
        await _loadATs();
        return;
      }

      setState(() {
        _ats = resultado.itens;
        _totalATs = resultado.total;
        _lastLoadedLimit = requestedLimit;
        _lastLoadedOffset = requestedOffset;
        _isLoading = false;
      });
      // Recarregar ATs programadas quando carregar ATs
      _loadATsProgramadas();
    } catch (e) {
      if (!mounted || requestId != _loadATsRequestId) return;
      setState(() {
        _isLoading = false;
        _falhaAoCarregarATs = true;
      });
      debugPrint('Erro ao carregar ATs: ${e.runtimeType}');
    }
  }

  Future<void> _loadTodasATsParaEstatisticas() async {
    if (widget.searchQuery.trim().isNotEmpty) return;
    final int requestId = ++_loadTodasATsRequestId;
    try {
      final periodo = _calcularPeriodo();

      List<String>? backendFiltroStatus;
      Set<String> baseStatusSistema = _statusDisponiveis.isNotEmpty
          ? _statusDisponiveis.toSet()
          : {'PREP', 'LIBE', 'ENCE', 'ENTE'};
      if (_filtroStatus.isNotEmpty) {
        baseStatusSistema = _filtroStatus;
      }

      if (_filtroTipoAT == 'abertas') {
        backendFiltroStatus = baseStatusSistema
            .where(
              (s) =>
                  !s.toUpperCase().contains('ENCE') &&
                  !s.toUpperCase().contains('ENTE'),
            )
            .toList();
        if (backendFiltroStatus.isEmpty) backendFiltroStatus = ['DUMMY_EMPTY'];
      } else if (_filtroTipoAT == 'concluidas') {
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

      List<String>? backendFiltroStatusUsuario = _filtroStatusUsuario.isEmpty
          ? null
          : _filtroStatusUsuario.toList();

      final todasATs = await _service.getAllATs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: _filtroLocal.isEmpty ? null : _filtroLocal.toList(),
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: periodo['inicio'],
        dataFim: periodo['fim'],
        limit: null, // Sem limite
        offset: null,
      );

      if (!mounted || requestId != _loadTodasATsRequestId) return;
      setState(() {
        _todasATs = todasATs;
      });
      _recalcularAnosMesesFim();
    } catch (e) {
      print('⚠️ Erro ao carregar todas as ATs para estatísticas: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isCompact = isMobile || isTablet;

    // Listas locais re-filtradas para programadas
    List<AT> allAtsList = _filtrarPorProgramacao(_todasATs);
    final usandoPaginacaoLocal = _filtroProgramacao != 'todas' ||
        widget.searchQuery.trim().isNotEmpty;
    final int effectiveTotal =
        usandoPaginacaoLocal ? allAtsList.length : _totalATs;
    final int totalPages =
        (effectiveTotal / _itensPorPagina).ceil().clamp(1, 999999);
    final int safePage = _paginaAtual.clamp(0, totalPages - 1);
    final List<AT> paginatedList = usandoPaginacaoLocal
        ? allAtsList
            .skip(safePage * _itensPorPagina)
            .take(_itensPorPagina)
            .toList()
        : _ats;

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final totalFiltros = _totalFiltrosAtivos();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLightTheme = _isLightTheme(context);
    final rawTextScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final effectiveTextScale = rawTextScale < 1.0 ? 1.0 : rawTextScale;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final useExpandedViewDropdown =
        isLightTheme && (screenWidth / effectiveTextScale) < 360.0;
    final useFlexibleViewDropdownHeight =
        isLightTheme && (useExpandedViewDropdown || effectiveTextScale > 1.2);
    final showLightCommandLabels =
        isLightTheme && (!isCompact || screenWidth >= 360.0);
    final accent = isLightTheme
        ? TFPrimitiveColors.navy800
        : SapTableStyle.toolbarAccent(context);
    final canPrevPage = safePage > 0;
    final canNextPage = (safePage + 1) * _itensPorPagina < effectiveTotal;

    final tipoATSegments = isLightTheme
        ? [
            ButtonSegment(
              value: 'todas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Situação: Todas',
                      tooltipMessage: 'Situação: Todas',
                      isSelected: _filtroTipoAT == 'todas',
                      child: const Icon(Icons.all_inclusive),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Situação: Todas',
                      tooltipMessage: 'Situação: Todas',
                      isSelected: _filtroTipoAT == 'todas',
                      child: const Text('Todas'),
                    ),
            ),
            ButtonSegment(
              value: 'abertas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Situação: Abertas',
                      tooltipMessage: 'Situação: Abertas',
                      isSelected: _filtroTipoAT == 'abertas',
                      child: const Icon(Icons.hourglass_empty),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Situação: Abertas',
                      tooltipMessage: 'Situação: Abertas',
                      isSelected: _filtroTipoAT == 'abertas',
                      child: const Text('Abertas'),
                    ),
            ),
            ButtonSegment(
              value: 'concluidas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Situação: Concluídas',
                      tooltipMessage: 'Situação: Concluídas',
                      isSelected: _filtroTipoAT == 'concluidas',
                      child: const Icon(Icons.check_circle),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Situação: Concluídas',
                      tooltipMessage: 'Situação: Concluídas',
                      isSelected: _filtroTipoAT == 'concluidas',
                      child: const Text('Concluídas'),
                    ),
            ),
          ]
        : (isCompact
            ? const [
                ButtonSegment(value: 'todas', icon: Icon(Icons.all_inclusive)),
                ButtonSegment(
                  value: 'abertas',
                  icon: Icon(Icons.hourglass_empty),
                ),
                ButtonSegment(
                  value: 'concluidas',
                  icon: Icon(Icons.check_circle),
                ),
              ]
            : const [
                ButtonSegment(value: 'todas', label: Text('Todas')),
                ButtonSegment(value: 'abertas', label: Text('Abertas')),
                ButtonSegment(value: 'concluidas', label: Text('Concluídas')),
              ]);

    final programacaoSegments = isLightTheme
        ? [
            ButtonSegment(
              value: 'todas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Programação: Todas',
                      tooltipMessage: 'Programação: Todas',
                      isSelected: _filtroProgramacao == 'todas',
                      child: const Icon(Icons.all_inclusive),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Programação: Todas',
                      tooltipMessage: 'Programação: Todas',
                      isSelected: _filtroProgramacao == 'todas',
                      child: const Text('Todas'),
                    ),
            ),
            ButtonSegment(
              value: 'programadas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Programação: Programadas',
                      tooltipMessage: 'Programação: Programadas',
                      isSelected: _filtroProgramacao == 'programadas',
                      child: const Icon(Icons.event_available),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Programação: Programadas',
                      tooltipMessage: 'Programação: Programadas',
                      isSelected: _filtroProgramacao == 'programadas',
                      child: const Text('Programadas'),
                    ),
            ),
            ButtonSegment(
              value: 'nao_programadas',
              icon: isCompact
                  ? _buildLightSegmentContent(
                      semanticLabel: 'Programação: Não Programadas',
                      tooltipMessage: 'Programação: Não Programadas',
                      isSelected: _filtroProgramacao == 'nao_programadas',
                      child: const Icon(Icons.event_busy),
                    )
                  : null,
              label: isCompact
                  ? null
                  : _buildLightSegmentContent(
                      semanticLabel: 'Programação: Não Programadas',
                      tooltipMessage: 'Programação: Não Programadas',
                      isSelected: _filtroProgramacao == 'nao_programadas',
                      child: const Text('Não Programadas'),
                    ),
            ),
          ]
        : (isCompact
            ? const [
                ButtonSegment(value: 'todas', icon: Icon(Icons.all_inclusive)),
                ButtonSegment(
                  value: 'programadas',
                  icon: Icon(Icons.event_available),
                ),
                ButtonSegment(
                  value: 'nao_programadas',
                  icon: Icon(Icons.event_busy),
                ),
              ]
            : const [
                ButtonSegment(value: 'todas', label: Text('Todas')),
                ButtonSegment(
                  value: 'programadas',
                  label: Text('Programadas'),
                ),
                ButtonSegment(
                  value: 'nao_programadas',
                  label: Text('Não Programadas'),
                ),
              ]);

    final segmentedStyle = isLightTheme
        ? _lightQuickFilterSegmentedStyle(context)
        : SapTableStyle.quickFilterSegmentedStyle(context);

    final situacaoControl = SegmentedButton<String>(
      segments: tipoATSegments,
      selected: {_filtroTipoAT},
      showSelectedIcon: false,
      onSelectionChanged: (Set<String> newSelection) {
        setState(() {
          _filtroTipoAT = newSelection.first;
          _paginaAtual = 0;
        });
        _saveSavedFilters();
        _loadATs();
        _loadTodasATsParaEstatisticas();
      },
      style: segmentedStyle,
    );

    final programacaoControl = SegmentedButton<String>(
      segments: programacaoSegments,
      selected: {_filtroProgramacao},
      showSelectedIcon: false,
      onSelectionChanged: (Set<String> newSelection) {
        final novoFiltro = newSelection.first;
        setState(() {
          _filtroProgramacao = novoFiltro;
          _paginaAtual = 0;
        });
        _saveSavedFilters();
        if (novoFiltro == 'todas' &&
            (_lastLoadedLimit != _itensPorPagina ||
                _lastLoadedOffset != 0)) {
          _loadATs();
        }
      },
      style: segmentedStyle,
    );

    final grupoSituacao = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!isCompact)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Text(
              'ATs',
              style: typography.sectionTitle.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? colors.textPrimary : accent,
              ),
            ),
          ),
        if (isLightTheme)
          Semantics(
            key: ATView.situationFilterGroupKey,
            container: true,
            explicitChildNodes: true,
            label: 'Filtro de Situação das ATs',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isCompact)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: ExcludeSemantics(
                      child: Text(
                        'Situação · ${_tipoATLabel(_filtroTipoAT)}',
                        softWrap: true,
                        style: typography.micro.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                situacaoControl,
              ],
            ),
          )
        else
          situacaoControl,
        if (isLightTheme)
          Semantics(
            key: ATView.programmingFilterGroupKey,
            container: true,
            explicitChildNodes: true,
            label: 'Filtro de Programação das ATs',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isCompact)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: ExcludeSemantics(
                      child: Text(
                        'Programação · ${_programacaoLabel(_filtroProgramacao)}',
                        softWrap: true,
                        style: typography.micro.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                programacaoControl,
              ],
            ),
          )
        else
          programacaoControl,
      ],
    );

    final grupoVisualizacao = !isCompact
        ? SegmentedButton<String>(
            segments: viewOptions.map((opt) {
              return ButtonSegment<String>(
                value: opt.$1,
                icon: Icon(opt.$2, size: 16),
                label: Text(opt.$3),
              );
            }).toList(),
            selected: {_modoVisualizacao},
            onSelectionChanged: (Set<String> newSelection) {
              setState(() {
                _modoVisualizacao = newSelection.first;
              });
            },
            showSelectedIcon: false,
            style: SapTableStyle.viewModeSegmentedStyle(context),
          )
        : DropdownButtonHideUnderline(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              child: DropdownButton<String>(
                value: _modoVisualizacao,
                isExpanded: useExpandedViewDropdown,
                isDense: !useFlexibleViewDropdownHeight,
                itemHeight: isLightTheme ? null : kMinInteractiveDimension,
                icon: Icon(Icons.arrow_drop_down, color: colors.textPrimary),
                dropdownColor: colors.surface,
                selectedItemBuilder: useFlexibleViewDropdownHeight
                    ? (context) => viewOptions.map((opt) {
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(opt.$2, size: 16, color: accent),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  opt.$3,
                                  style: typography.bodySmall,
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
                        Icon(opt.$2, size: 16, color: accent),
                        const SizedBox(width: 6),
                        if (isLightTheme)
                          Flexible(
                            child: Text(
                              opt.$3,
                              style: typography.bodySmall,
                              maxLines: useExpandedViewDropdown ? 1 : null,
                              overflow: useExpandedViewDropdown
                                  ? TextOverflow.ellipsis
                                  : null,
                            ),
                          )
                        else
                          Text(opt.$3, style: typography.bodySmall),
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

    final String lightFiltersLabel = totalFiltros > 0
        ? 'Filtros ($totalFiltros ${totalFiltros == 1 ? 'ativo' : 'ativos'})'
        : 'Filtros';
    final String lightFiltersHint =
        _filtrosVisiveis ? 'Ocultar painel' : 'Abrir painel';
    final String lightFiltersTooltip = '$lightFiltersLabel — $lightFiltersHint';

    final grupoComandos = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: isLightTheme
          ? [
              Tooltip(
                message: 'Atualizar ATs',
                excludeFromSemantics: true,
                child: _ATLightFocusRing(
                  builder: (onFocusChange) => ElevatedButton(
                    key: ATView.refreshButtonKey,
                    onFocusChange: onFocusChange,
                    onPressed: () {
                      setState(() {
                        _paginaAtual = 0;
                        _roboSyncRefreshSeq++;
                      });
                      _loadATs();
                      _loadTodasATsParaEstatisticas();
                    },
                    style: ElevatedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                      minimumSize: Size(showLightCommandLabels ? 0 : 36, 32),
                      padding: EdgeInsets.symmetric(
                        horizontal: showLightCommandLabels ? 11 : 8,
                        vertical: 6,
                      ),
                      textStyle: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ).copyWith(
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.focused)) {
                          return Colors.white.withValues(alpha: 0.24);
                        }
                        if (states.contains(WidgetState.hovered)) {
                          return Colors.white.withValues(alpha: 0.12);
                        }
                        return null;
                      }),
                    ),
                    child: Semantics(
                      label: 'Atualizar ATs',
                      hint: 'Recarrega lista e indicadores',
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.refresh, size: 16),
                          if (showLightCommandLabels) ...[
                            const SizedBox(width: 6),
                            const Text('Atualizar'),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Tooltip(
                message: lightFiltersTooltip,
                excludeFromSemantics: true,
                child: _ATLightFocusRing(
                  builder: (onFocusChange) => OutlinedButton(
                    key: ATView.filtersButtonKey,
                    onFocusChange: onFocusChange,
                    onPressed: () {
                      setState(() {
                        _filtrosVisiveis = !_filtrosVisiveis;
                      });
                      _saveSavedFilters();
                    },
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: (_filtrosVisiveis || totalFiltros > 0)
                          ? accent
                          : colors.textPrimary,
                      backgroundColor: (_filtrosVisiveis || totalFiltros > 0)
                          ? accent.withValues(alpha: 0.08)
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                      minimumSize: Size(showLightCommandLabels ? 0 : 36, 32),
                      padding: EdgeInsets.symmetric(
                        horizontal: showLightCommandLabels ? 10 : 8,
                        vertical: 6,
                      ),
                      textStyle: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ).copyWith(
                      side: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.focused)) {
                          return const BorderSide(
                            color: TFPrimitiveColors.blue700,
                            width: 2,
                          );
                        }
                        return BorderSide(
                          color: (_filtrosVisiveis || totalFiltros > 0)
                              ? accent
                              : SapTableStyle.enabledBorderColor(context),
                        );
                      }),
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.focused)) {
                          return TFPrimitiveColors.blue700
                              .withValues(alpha: 0.14);
                        }
                        return null;
                      }),
                    ),
                    child: Semantics(
                      label: lightFiltersLabel,
                      hint: lightFiltersHint,
                      expanded: _filtrosVisiveis,
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _filtrosVisiveis
                                ? Icons.filter_alt_off
                                : Icons.filter_alt,
                            size: 16,
                            color: (_filtrosVisiveis || totalFiltros > 0)
                                ? accent
                                : colors.textSecondary,
                          ),
                          if (showLightCommandLabels) ...[
                            const SizedBox(width: 6),
                            const Text('Filtros'),
                          ],
                          if (totalFiltros > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$totalFiltros',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Tooltip(
                message: 'Exportar ATs',
                excludeFromSemantics: true,
                child: _ATLightFocusRing(
                  builder: (onFocusChange) => OutlinedButton(
                    key: ATView.exportButtonKey,
                    onFocusChange: onFocusChange,
                    onPressed: _exportarATs,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: accent,
                      backgroundColor: colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                      minimumSize: Size(showLightCommandLabels ? 0 : 36, 32),
                      padding: EdgeInsets.symmetric(
                        horizontal: showLightCommandLabels ? 10 : 8,
                        vertical: 6,
                      ),
                      textStyle: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ).copyWith(
                      side: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.focused)) {
                          return const BorderSide(
                            color: TFPrimitiveColors.blue700,
                            width: 2,
                          );
                        }
                        return BorderSide(
                          color: SapTableStyle.enabledBorderColor(context),
                        );
                      }),
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.focused)) {
                          return TFPrimitiveColors.blue700
                              .withValues(alpha: 0.14);
                        }
                        return null;
                      }),
                    ),
                    child: Semantics(
                      label: 'Exportar ATs',
                      hint: 'Abrir opções de exportação',
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.file_download_outlined,
                            size: 16,
                            color: accent,
                          ),
                          if (showLightCommandLabels) ...[
                            const SizedBox(width: 6),
                            Text(
                              'Exportar',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ]
          : [
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _paginaAtual = 0;
                    _roboSyncRefreshSeq++;
                  });
                  _loadATs();
                  _loadTodasATsParaEstatisticas();
                },
                icon: const Icon(Icons.refresh, size: 16),
                label: isCompact
                    ? const SizedBox.shrink()
                    : const Text('Atualizar'),
                style: ElevatedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                  minimumSize: Size(isCompact ? 34 : 0, 32),
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 8 : 12,
                    vertical: 6,
                  ),
                  textStyle: typography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _filtrosVisiveis = !_filtrosVisiveis;
                  });
                  _saveSavedFilters();
                },
                icon: Badge(
                  isLabelVisible: totalFiltros > 0,
                  label: Text('$totalFiltros'),
                  child: Icon(
                    _filtrosVisiveis ? Icons.filter_alt_off : Icons.filter_alt,
                    size: 16,
                    color: (_filtrosVisiveis || totalFiltros > 0)
                        ? (isDark ? const Color(0xFF93C5FD) : accent)
                        : colors.textSecondary,
                  ),
                ),
                label: isCompact
                    ? const SizedBox.shrink()
                    : const Text('Filtros'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: (_filtrosVisiveis || totalFiltros > 0)
                      ? (isDark ? Colors.white : accent)
                      : colors.textPrimary,
                  backgroundColor: (_filtrosVisiveis || totalFiltros > 0)
                      ? accent.withValues(alpha: isDark ? 0.20 : 0.08)
                      : colors.surface,
                  side: BorderSide(
                    color: (_filtrosVisiveis || totalFiltros > 0)
                        ? accent
                        : SapTableStyle.enabledBorderColor(context),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                  minimumSize: Size(isCompact ? 34 : 0, 32),
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 8 : 11,
                    vertical: 6,
                  ),
                  textStyle: typography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _exportarATs,
                icon: Icon(
                  Icons.file_download_outlined,
                  size: 16,
                  color: isDark ? const Color(0xFF93C5FD) : accent,
                ),
                label: isCompact
                    ? const SizedBox.shrink()
                    : Text(
                        'Exportar',
                        style: TextStyle(
                          color: isDark ? Colors.white : accent,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: colors.surface,
                  side: BorderSide(
                    color: SapTableStyle.enabledBorderColor(context),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                  minimumSize: Size(isCompact ? 34 : 0, 32),
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 8 : 11,
                    vertical: 6,
                  ),
                ),
              ),
            ],
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // Header com botões responsivos em 3 grupos (Situação, Visualização, Comandos)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 10 : 14,
              vertical: isCompact ? 7 : 8,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
              ),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                grupoSituacao,
                grupoVisualizacao,
                grupoComandos,
              ],
            ),
          ),

          // Filtros (ADD-02B2, 100% compatível com Claro, Escuro e AXIA)
          if (_filtrosVisiveis)
            isLightTheme
                ? Semantics(
                    key: ATView.filtersPanelKey,
                    container: true,
                    explicitChildNodes: true,
                    label: 'Painel de filtros de ATs',
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 10 : 14,
                        vertical: isMobile ? 8 : 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        border: Border(
                          bottom: BorderSide(
                            color: SapTableStyle.enabledBorderColor(context),
                          ),
                        ),
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: isMobile
                              ? math.min(screenHeight * 0.24, 240.0)
                              : math.min(screenHeight * 0.34, 300.0),
                        ),
                        child: SingleChildScrollView(
                          child: isMobile
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.filter_list,
                                          size: 18,
                                          color: accent,
                                        ),
                                        Text(
                                          'Filtros avançados',
                                          style:
                                              typography.labelMedium.copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                        if (totalFiltros > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$totalFiltros ${totalFiltros == 1 ? 'ativo' : 'ativos'}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    _buildMultiSelectFilterField(
                                      'Status Sistema',
                                      _filtroStatus,
                                      _statusDisponiveis,
                                      (newValues) {
                                        setState(() {
                                          _filtroStatus = newValues;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    _buildMultiSelectFilterField(
                                      'Local de Instalação',
                                      _filtroLocal,
                                      _locaisDisponiveis,
                                      (newValues) {
                                        setState(() {
                                          _filtroLocal = newValues;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    _buildMultiSelectFilterField(
                                      'Status Usuário',
                                      _filtroStatusUsuario,
                                      _statusUsuarioDisponiveis,
                                      (newValues) {
                                        setState(() {
                                          _filtroStatusUsuario = newValues;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    _buildDateFilterField(
                                      'Data Início',
                                      _dataInicio,
                                      (date) {
                                        setState(() {
                                          _dataInicio = date;
                                          _filtroAnoFim = null;
                                          _filtroMesFim = null;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    _buildDateFilterField(
                                      'Data Fim',
                                      _dataFim,
                                      (date) {
                                        setState(() {
                                          _dataFim = date;
                                          _filtroAnoFim = null;
                                          _filtroMesFim = null;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                    ),
                                    const SizedBox(height: 8),
                                    _buildAnoFimDropdown(isMobile: true),
                                    const SizedBox(height: 8),
                                    _buildMesFimDropdown(isMobile: true),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          setState(() {
                                            _filtroStatus = {};
                                            _filtroLocal = {};
                                            _filtroStatusUsuario = {};
                                            _dataInicio = null;
                                            _dataFim = null;
                                            _filtroAnoFim = null;
                                            _filtroMesFim = null;
                                            _paginaAtual = 0;
                                          });
                                          _saveSavedFilters();
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                        icon: const Icon(Icons.clear, size: 16),
                                        label: const Text('Limpar filtros'),
                                      ),
                                    ),
                                  ],
                                )
                              : Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 210
                                          : 185,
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
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 235
                                          : 220,
                                      child: _buildMultiSelectFilterField(
                                        'Local',
                                        _filtroLocal,
                                        _locaisDisponiveis,
                                        (newValues) {
                                          setState(() {
                                            _filtroLocal = newValues;
                                            _paginaAtual = 0;
                                          });
                                          _saveSavedFilters();
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 210
                                          : 185,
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
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 165
                                          : 145,
                                      child: _buildDateFilterField(
                                        'Data Início',
                                        _dataInicio,
                                        (date) {
                                          setState(() {
                                            _dataInicio = date;
                                            _filtroAnoFim = null;
                                            _filtroMesFim = null;
                                            _paginaAtual = 0;
                                          });
                                          _saveSavedFilters();
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 165
                                          : 145,
                                      child: _buildDateFilterField(
                                        'Data Fim',
                                        _dataFim,
                                        (date) {
                                          setState(() {
                                            _dataFim = date;
                                            _filtroAnoFim = null;
                                            _filtroMesFim = null;
                                            _paginaAtual = 0;
                                          });
                                          _saveSavedFilters();
                                          _loadATs();
                                          _loadTodasATsParaEstatisticas();
                                        },
                                      ),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 160
                                          : 135,
                                      child:
                                          _buildAnoFimDropdown(isMobile: false),
                                    ),
                                    SizedBox(
                                      width: effectiveTextScale > 1.2
                                          ? 155
                                          : 130,
                                      child:
                                          _buildMesFimDropdown(isMobile: false),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _filtroStatus = {};
                                          _filtroLocal = {};
                                          _filtroStatusUsuario = {};
                                          _dataInicio = null;
                                          _dataFim = null;
                                          _filtroAnoFim = null;
                                          _filtroMesFim = null;
                                          _paginaAtual = 0;
                                        });
                                        _saveSavedFilters();
                                        _loadATs();
                                        _loadTodasATsParaEstatisticas();
                                      },
                                      icon: const Icon(Icons.clear, size: 16),
                                      label: const Text('Limpar'),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        foregroundColor: colors.textPrimary,
                                        side: BorderSide(
                                          color: SapTableStyle
                                              .enabledBorderColor(context),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            TFRadius.r8,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  )
                : Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 10 : 14,
                      vertical: isMobile ? 8 : 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border(
                        bottom: BorderSide(
                          color: SapTableStyle.enabledBorderColor(context),
                        ),
                      ),
                    ),
                    child: isMobile
                        ? ExpansionTile(
                            title: Row(
                              children: [
                                Icon(Icons.filter_list, size: 18, color: accent),
                                const SizedBox(width: 8),
                                Text(
                                  'Filtros',
                                  style: typography.labelMedium.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                if (totalFiltros > 0)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$totalFiltros',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            initiallyExpanded: false,
                            childrenPadding: const EdgeInsets.all(8),
                            children: [
                              _buildMultiSelectFilterField(
                                'Status Sistema',
                                _filtroStatus,
                                _statusDisponiveis,
                                (newValues) {
                                  setState(() {
                                    _filtroStatus = newValues;
                                    _paginaAtual = 0;
                                  });
                                  _saveSavedFilters();
                                  _loadATs();
                                  _loadTodasATsParaEstatisticas();
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildMultiSelectFilterField(
                                'Local de Instalação',
                                _filtroLocal,
                                _locaisDisponiveis,
                                (newValues) {
                                  setState(() {
                                    _filtroLocal = newValues;
                                    _paginaAtual = 0;
                                  });
                                  _saveSavedFilters();
                                  _loadATs();
                                  _loadTodasATsParaEstatisticas();
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildMultiSelectFilterField(
                                'Status Usuário',
                                _filtroStatusUsuario,
                                _statusUsuarioDisponiveis,
                                (newValues) {
                                  setState(() {
                                    _filtroStatusUsuario = newValues;
                                    _paginaAtual = 0;
                                  });
                                  _saveSavedFilters();
                                  _loadATs();
                                  _loadTodasATsParaEstatisticas();
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildDateFilterField('Data Início', _dataInicio,
                                  (date) {
                                setState(() {
                                  _dataInicio = date;
                                  _filtroAnoFim = null;
                                  _filtroMesFim = null;
                                  _paginaAtual = 0;
                                });
                                _saveSavedFilters();
                                _loadATs();
                                _loadTodasATsParaEstatisticas();
                              }),
                              const SizedBox(height: 8),
                              _buildDateFilterField('Data Fim', _dataFim,
                                  (date) {
                                setState(() {
                                  _dataFim = date;
                                  _filtroAnoFim = null;
                                  _filtroMesFim = null;
                                  _paginaAtual = 0;
                                });
                                _saveSavedFilters();
                                _loadATs();
                                _loadTodasATsParaEstatisticas();
                              }),
                              const SizedBox(height: 8),
                              _buildAnoFimDropdown(isMobile: true),
                              const SizedBox(height: 8),
                              _buildMesFimDropdown(isMobile: true),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _filtroStatus = {};
                                      _filtroLocal = {};
                                      _filtroStatusUsuario = {};
                                      _dataInicio = null;
                                      _dataFim = null;
                                      _filtroAnoFim = null;
                                      _filtroMesFim = null;
                                      _paginaAtual = 0;
                                    });
                                    _saveSavedFilters();
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                  icon: const Icon(Icons.clear, size: 16),
                                  label: const Text('Limpar filtros'),
                                ),
                              ),
                            ],
                          )
                        : Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 185,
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
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: _buildMultiSelectFilterField(
                                  'Local',
                                  _filtroLocal,
                                  _locaisDisponiveis,
                                  (newValues) {
                                    setState(() {
                                      _filtroLocal = newValues;
                                      _paginaAtual = 0;
                                    });
                                    _saveSavedFilters();
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 185,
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
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 145,
                                child: _buildDateFilterField(
                                  'Data Início',
                                  _dataInicio,
                                  (date) {
                                    setState(() {
                                      _dataInicio = date;
                                      _filtroAnoFim = null;
                                      _filtroMesFim = null;
                                      _paginaAtual = 0;
                                    });
                                    _saveSavedFilters();
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 145,
                                child: _buildDateFilterField(
                                  'Data Fim',
                                  _dataFim,
                                  (date) {
                                    setState(() {
                                      _dataFim = date;
                                      _filtroAnoFim = null;
                                      _filtroMesFim = null;
                                      _paginaAtual = 0;
                                    });
                                    _saveSavedFilters();
                                    _loadATs();
                                    _loadTodasATsParaEstatisticas();
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 135,
                                child: _buildAnoFimDropdown(isMobile: false),
                              ),
                              SizedBox(
                                width: 130,
                                child: _buildMesFimDropdown(isMobile: false),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _filtroStatus = {};
                                    _filtroLocal = {};
                                    _filtroStatusUsuario = {};
                                    _dataInicio = null;
                                    _dataFim = null;
                                    _filtroAnoFim = null;
                                    _filtroMesFim = null;
                                    _paginaAtual = 0;
                                  });
                                  _saveSavedFilters();
                                  _loadATs();
                                  _loadTodasATsParaEstatisticas();
                                },
                                icon: const Icon(Icons.clear, size: 16),
                                label: const Text('Limpar'),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: colors.textPrimary,
                                  side: BorderSide(
                                    color: SapTableStyle.enabledBorderColor(
                                      context,
                                    ),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(TFRadius.r8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),

          // Barra de contexto unificada (ADD-03) — sem paginação no modo Calendário
          if ((_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
              !_isLoading && !_falhaAoCarregarATs)
            isLightTheme
                ? _buildLightContextBar(
                    context,
                    totalCount: effectiveTotal,
                    pageCount: paginatedList.length,
                    currentPage: safePage + 1,
                    totalPages: totalPages,
                    showNavigation: !isMobile,
                    onPreviousPage: canPrevPage
                        ? () {
                            setState(() {
                              _paginaAtual = safePage - 1;
                            });
                            if (!usandoPaginacaoLocal) _loadATs();
                          }
                        : null,
                    onNextPage: canNextPage
                        ? () {
                            setState(() {
                              _paginaAtual = safePage + 1;
                            });
                            if (!usandoPaginacaoLocal) _loadATs();
                          }
                        : null,
                  )
                : SapTableStyle.contextBar(
                    context,
                    entityLabel: 'ATs',
                    singularEntityLabel: 'AT',
                    totalCount: effectiveTotal,
                    pageCount: paginatedList.length,
                    currentPage: safePage + 1,
                    totalPages: totalPages,
                    extraLeading: [
                      SapRoboSyncBadge(
                        tabela: SapRoboTabela.ats,
                        refreshTrigger: _roboSyncRefreshSeq,
                      ),
                    ],
                    onPreviousPage: canPrevPage
                        ? () {
                            setState(() {
                              _paginaAtual = safePage - 1;
                            });
                            if (!usandoPaginacaoLocal) _loadATs();
                          }
                        : null,
                    onNextPage: canNextPage
                        ? () {
                            setState(() {
                              _paginaAtual = safePage + 1;
                            });
                            if (!usandoPaginacaoLocal) _loadATs();
                          }
                        : null,
                  )
          else if (_modoVisualizacao == 'calendario')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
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
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                      border: Border.all(
                        color: accent.withValues(alpha: isDark ? 0.45 : 0.25),
                      ),
                    ),
                    child: Text(
                      '${allAtsList.length} ATs no calendário',
                      style: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : accent,
                      ),
                    ),
                  ),
                  SapRoboSyncBadge(
                    tabela: SapRoboTabela.ats,
                    refreshTrigger: _roboSyncRefreshSeq,
                  ),
                ],
              ),
            )
          else if (_modoVisualizacao == 'dashboard' &&
              !_isLoading &&
              !_falhaAoCarregarATs)
            Align(
              alignment: Alignment.centerLeft,
              child: SapRoboSyncBadge(
                tabela: SapRoboTabela.ats,
                refreshTrigger: _roboSyncRefreshSeq,
                outerPadding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
              ),
            ),

          // Conteúdo Principal (Dashboard, Calendário, Tabela ou Cards)
          Expanded(
            child: _isLoading
                ? const Center(child: TFLoading(message: 'Carregando ATs...'))
                : _falhaAoCarregarATs
                    ? Center(
                        child: TFEmptyState(
                          icon: Icons.error_outline,
                          title: 'Não foi possível carregar as ATs',
                          action: OutlinedButton(
                            onPressed: _loadATs,
                            child: const Text('Tentar novamente'),
                          ),
                        ),
                      )
                    : _modoVisualizacao == 'dashboard'
                    ? AtsDashboardView(
                        key: ValueKey(
                          'dashboard_${allAtsList.length}_${_filtroTipoAT}_${_filtroLocal.length}_${_filtroStatus.length}_${_filtroStatusUsuario.length}',
                        ),
                        ats: allAtsList,
                        atsProgramadasIds: _atsProgramadasIds,
                      )
                    : _modoVisualizacao == 'calendario'
                        ? (widget.calendarViewBuilder != null
                            ? widget.calendarViewBuilder!(
                                context,
                                allAtsList,
                                _mostrarDetalhesAT,
                              )
                            : AtsCalendarView(
                                ats: allAtsList,
                                onATTap: _mostrarDetalhesAT,
                              ))
                        : paginatedList.isEmpty
                            ? Center(
                                child: TFEmptyState(
                                  icon: Icons.search_off,
                                  title: 'Nenhuma AT encontrada',
                                  description: _totalFiltrosAtivos() > 0
                                      ? 'Não há ATs correspondentes aos filtros aplicados.'
                                      : 'Não há ATs cadastradas.',
                                  action: _totalFiltrosAtivos() > 0
                                      ? OutlinedButton(
                                          onPressed: () {
                                            setState(() {
                                              _filtroStatus.clear();
                                              _filtroLocal.clear();
                                              _filtroStatusUsuario.clear();
                                              _dataInicio = null;
                                              _dataFim = null;
                                              _filtroAnoFim = null;
                                              _filtroMesFim = null;
                                              _paginaAtual = 0;
                                            });
                                            _saveSavedFilters();
                                            _loadATs();
                                            _loadTodasATsParaEstatisticas();
                                          },
                                          child: const Text('Limpar Filtros'),
                                        )
                                      : null,
                                ),
                              )
                            : _modoVisualizacao == 'tabela'
                                ? (_exibirGantt
                                    ? _buildSplitTabelaGanttView(paginatedList)
                                    : _buildTabelaView(
                                        paginatedList,
                                        controller: _tableVerticalScrollController,
                                      ))
                                : ListView.builder(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    itemCount: paginatedList.length,
                                    itemBuilder: (context, index) {
                                      final at = paginatedList[index];
                                      return _buildATCard(at);
                                    },
                                  ),
          ),

          // Paginação inferior com seletor de linhas por página (também visível com 1 página)
          if (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
            _buildPaginationBar(
              context,
              currentPage: safePage + 1,
              totalPages: totalPages,
              showNavigation: !_isLoading && !_falhaAoCarregarATs,
              onPrevious: canPrevPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage - 1;
                      });
                      if (!usandoPaginacaoLocal) _loadATs();
                    }
                  : null,
              onNext: canNextPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage + 1;
                      });
                      if (!usandoPaginacaoLocal) _loadATs();
                    }
                  : null,
            ),
        ],
      ),
    );
  }

  String _tipoATLabel(String value) {
    switch (value) {
      case 'todas':
        return 'Todas';
      case 'concluidas':
        return 'Concluídas';
      case 'abertas':
      default:
        return 'Abertas';
    }
  }

  String _programacaoLabel(String value) {
    switch (value) {
      case 'programadas':
        return 'Programadas';
      case 'nao_programadas':
        return 'Não Programadas';
      case 'todas':
      default:
        return 'Todas';
    }
  }

  ButtonStyle _lightQuickFilterSegmentedStyle(BuildContext context) {
    final base = SapTableStyle.quickFilterSegmentedStyle(context);
    return base.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TFPrimitiveColors.navy800;
        }
        return context.tfColors.surfaceSecondary;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.white;
        }
        return context.tfColors.textPrimary;
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return states.contains(WidgetState.selected)
              ? Colors.white.withValues(alpha: 0.28)
              : TFPrimitiveColors.blue700.withValues(alpha: 0.16);
        }
        if (states.contains(WidgetState.hovered)) {
          return states.contains(WidgetState.selected)
              ? Colors.white.withValues(alpha: 0.12)
              : TFPrimitiveColors.navy800.withValues(alpha: 0.08);
        }
        return null;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return const BorderSide(
            color: TFPrimitiveColors.blue700,
            width: 2,
          );
        }
        return BorderSide(
          color: SapTableStyle.enabledBorderColor(context),
          width: 1,
        );
      }),
    );
  }

  Widget _buildLightSegmentContent({
    required String semanticLabel,
    required String tooltipMessage,
    required bool isSelected,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltipMessage,
      excludeFromSemantics: true,
      child: Semantics(
        label: semanticLabel,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        excludeSemantics: true,
        child: Builder(
          builder: (context) {
            final hasFocus = Focus.maybeOf(context)?.hasFocus ?? false;
            return DecoratedBox(
              decoration: hasFocus
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? Colors.white
                              : TFPrimitiveColors.blue700,
                          spreadRadius: 2.5,
                          blurRadius: 0,
                        ),
                        BoxShadow(
                          color: isSelected
                              ? TFPrimitiveColors.navy800
                              : context.tfColors.surfaceSecondary,
                          spreadRadius: 0.5,
                          blurRadius: 0,
                        ),
                      ],
                    )
                  : const BoxDecoration(),
              child: child,
            );
          },
        ),
      ),
    );
  }

  Widget _buildLightContextBar(
    BuildContext context, {
    required int totalCount,
    required int pageCount,
    required int currentPage,
    required int totalPages,
    bool showNavigation = true,
    required VoidCallback? onPreviousPage,
    required VoidCallback? onNextPage,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    const navy = TFPrimitiveColors.navy800;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy50,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  border: Border.all(
                    color: navy.withValues(alpha: 0.28),
                  ),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      SapTableStyle.formatTotalCountLabel(
                        totalCount: totalCount,
                        entityLabel: 'ATs',
                        singularEntityLabel: 'AT',
                      ),
                      style: typography.labelMedium.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: navy,
                      ),
                    ),
                    Text(
                      '• $pageCount nesta página',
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
                tabela: SapRoboTabela.ats,
                refreshTrigger: _roboSyncRefreshSeq,
              ),
            ],
          ),
          if (showNavigation)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onPreviousPage != null || onNextPage != null)
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: onPreviousPage,
                    icon: Icon(
                      Icons.chevron_left,
                      size: 18,
                      color: onPreviousPage != null
                          ? colors.textPrimary
                          : colors.textDisabled,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  ),
                Flexible(
                  child: Text(
                    'Página $currentPage de $totalPages',
                    style: typography.labelMedium.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (onPreviousPage != null || onNextPage != null)
                  IconButton(
                    tooltip: 'Próxima página',
                    onPressed: onNextPage,
                    icon: Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: onNextPage != null
                          ? colors.textPrimary
                          : colors.textDisabled,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(
    BuildContext context, {
    required int currentPage,
    required int totalPages,
    required VoidCallback? onPrevious,
    required VoidCallback? onNext,
    required bool showNavigation,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      key: ATView.paginationBarKey,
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
            visible: showNavigation,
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
                    showNavigation ? 'Página $currentPage de $totalPages' : '',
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

  // Criar tarefa a partir de uma at
  Future<void> _criarTarefaDaAT(AT at) async {
    if (!await _ensureCanEditTasks()) return;
    try {
      // Calcular datas padrão
      final dataInicio = at.dataInicio ?? DateTime.now();
      final dataFim = at.dataFim ?? dataInicio.add(const Duration(days: 1));

      final taskCriada = await showDialog<Task>(
        context: context,
        builder: (context) =>
            TaskFormDialog(startDate: dataInicio, endDate: dataFim),
      );

      if (taskCriada != null) {
        final taskService = widget.taskService ?? TaskService();
        try {
          final createdTask = await taskService.createTask(taskCriada);
          await _service.vincularATATarefa(createdTask.id, at.id);
          await _loadATsProgramadas();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Tarefa criada e vinculada à AT ${at.autorzTrab} com sucesso!',
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } catch (e) {
          print('⚠️ Erro ao criar/vincular tarefa: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao criar tarefa ou vincular at: $e'),
                backgroundColor: Colors.red,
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

  // Vincular at a uma tarefa existente
  Future<void> _vincularATATarefaExistente(AT at) async {
    if (_atsVinculando.contains(at.id)) return;
    setState(() {
      _atsVinculando.add(at.id);
    });

    try {
      final taskService = widget.taskService ?? TaskService();
      final tarefaSelecionada = await TaskSelectionDialog.openWithLoading(
        context,
        title: 'Vincular AT ${at.autorzTrab} a tarefa',
        loadTasks: taskService.getTasksForSelection,
      );

      if (tarefaSelecionada != null && mounted) {
        try {
          await _service.vincularATATarefa(tarefaSelecionada.id, at.id);
          await _loadATsProgramadas();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'AT ${at.autorzTrab} vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!',
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } catch (e, stackTrace) {
          print('❌ Erro ao vincular at: $e');
          print('❌ Stack trace: $stackTrace');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular at: ${e.toString()}'),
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
            content: Text('Erro ao vincular at: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _atsVinculando.remove(at.id);
        });
      }
    }
  }

  // Navegar para tarefa vinculada
  Future<void> _navegarParaTarefa(String? taskId) async {
    if (taskId == null) return;

    try {
      final taskService = widget.taskService ?? TaskService();
      final task = await taskService.getTaskById(taskId);

      if (task != null && mounted) {
        if (widget.onOpenLinkedTask != null) {
          await widget.onOpenLinkedTask!(context, task);
          return;
        }
        await showDialog(
          context: context,
          builder: (context) => TaskViewDialog(
            task: task,
            onUpdated: (updatedTask) {
              _loadATsProgramadas();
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

  // Mostrar todas as vinculações de uma at
  void _mostrarTodasVinculacoes(AT at, List<Map<String, dynamic>> vinculacoes) {
    final isLightTheme = _isLightTheme(context);
    final colors = context.tfColors;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Tarefas vinculadas à at ${at.autorzTrab}'),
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
              final statusColor = status != null
                  ? _getTaskStatusColor(status, isLightTheme: isLightTheme)
                  : (isLightTheme ? TFPrimitiveColors.slate600 : Colors.grey);

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: statusColor,
                    child: const Icon(
                      Icons.task,
                      color: Colors.white,
                      size: 20,
                    ),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            status,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      if (vinculadoEm != null)
                        Text(
                          'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isLightTheme
                                ? colors.textSecondary
                                : Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _navegarParaTarefa(tarefa['id'] as String?);
                  },
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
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

  Widget _buildATCard(AT at) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLightTheme = _isLightTheme(context);
    final linkColor = isLightTheme
        ? TFPrimitiveColors.blue700
        : SapTableStyle.linkColor(context);
    final effectiveTextScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isProgramada = _atsProgramadasIds.contains(at.id);
    final programadasList = isProgramada ? _atsProgramadasInfo[at.id] : null;
    final programadaInfo = programadasList?.isNotEmpty == true
        ? programadasList!.first
        : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null
        ? _getTaskStatusColor(tarefaStatus, isLightTheme: isLightTheme)
        : null;
    final totalVinculacoes = programadasList?.length ?? 0;

    final localStr = at.local ?? at.edificacao ?? at.localInstalacao;
    final localBg = _getLocalColor(
      localStr,
      isDark: isDark,
      isLightTheme: isLightTheme,
    );
    final localFg = _getLocalTextColor(
      localBg,
      isDark: isDark,
      isLightTheme: isLightTheme,
    );

    final isVencida = ATView.isAtAtrasada(at);
    final Color overdueColor =
        isLightTheme ? TFPrimitiveColors.red700 : colors.danger;

    final Color? indicatorColor = isProgramada && statusColor != null
        ? statusColor
        : (isVencida ? overdueColor : null);

    final String? horaInicio = _formatHoraVisivel(at.validoDesde);
    final String? horaFim = _formatHoraVisivel(at.validoAte);
    final inicioTxt = at.dataInicio != null
        ? '${_formatDate(at.dataInicio!)}${horaInicio != null ? ' $horaInicio' : ''}'
        : '-';
    final fimTxt = at.dataFim != null
        ? '${_formatDate(at.dataFim!)}${horaFim != null ? ' $horaFim' : ''}'
        : '-';

    return Card(
      margin: isLightTheme && screenWidth < 400
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(
          color: isProgramada && statusColor != null
              ? statusColor.withValues(alpha: isDark ? 0.45 : 0.35)
              : (isLightTheme
                  ? colors.borderDefault
                  : SapTableStyle.enabledBorderColor(context)),
          width: 1,
        ),
      ),
      color: isProgramada && statusColor != null
          ? (isLightTheme
              ? Color.alphaBlend(
                  statusColor.withValues(alpha: 0.05),
                  colors.surface,
                )
              : statusColor.withValues(alpha: isDark ? 0.14 : 0.06))
          : colors.surface,
      child: Container(
        decoration: indicatorColor != null
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(color: indicatorColor, width: 3.5),
                ),
              )
            : null,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: isLightTheme && screenWidth < 400
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            childrenPadding: EdgeInsets.zero,
            title: LayoutBuilder(
              builder: (context, tileConstraints) {
                final isWide = isLightTheme
                    ? (tileConstraints.maxWidth >= 900 &&
                        effectiveTextScale <= 1.25)
                    : tileConstraints.maxWidth >= 900;

                final atIdRow = Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'AT ${at.autorzTrab}',
                      style: typography.labelMedium.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isLightTheme
                            ? TFPrimitiveColors.navy800
                            : colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Tooltip(
                      message: 'Copiar AT',
                      child: InkWell(
                        onTap: () => _copiarParaAreaTransferencia(
                          at.autorzTrab,
                          'AT copiada!',
                        ),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(Icons.copy, size: 14, color: linkColor),
                        ),
                      ),
                    ),
                    if (localStr != null && localStr.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: localBg,
                          borderRadius: BorderRadius.circular(4),
                          border: isLightTheme
                              ? Border.all(
                                  color: colors.borderDefault
                                      .withValues(alpha: 0.7),
                                )
                              : null,
                        ),
                        child: Text(
                          localStr,
                          style: TextStyle(
                            color: localFg,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (at.si != null && at.si!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isLightTheme
                              ? TFPrimitiveColors.navy50
                              : colors.info
                                  .withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: isLightTheme
                                ? TFPrimitiveColors.navy800
                                    .withValues(alpha: 0.30)
                                : colors.info.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'SI ${at.si}',
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFF93C5FD)
                                : (isLightTheme
                                    ? TFPrimitiveColors.navy800
                                    : colors.info),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                );

                final statusGroup = Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (at.statusSistema != null &&
                        at.statusSistema!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(
                            at.statusSistema,
                            isLightTheme: isLightTheme,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          at.statusSistema!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (at.statusUsuario != null &&
                        at.statusUsuario!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: SapTableStyle.enabledBorderColor(context),
                          ),
                        ),
                        child: Text(
                          at.statusUsuario!,
                          style: typography.micro.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    if (isProgramada &&
                        tarefaStatus != null &&
                        statusColor != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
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
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                totalVinculacoes > 1
                                    ? '$tarefaStatus +${totalVinculacoes - 1}'
                                    : tarefaStatus,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: SapTableStyle.enabledBorderColor(context),
                          ),
                        ),
                        child: Text(
                          'Não Programada',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                );

                final periodoPill = Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isVencida
                        ? (isLightTheme
                            ? TFPrimitiveColors.red50
                            : colors.danger
                                .withValues(alpha: isDark ? 0.22 : 0.12))
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: isVencida
                          ? overdueColor.withValues(alpha: 0.45)
                          : SapTableStyle.enabledBorderColor(context),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isVencida
                            ? Icons.warning_amber_rounded
                            : Icons.schedule,
                        size: 12.5,
                        color: isVencida ? overdueColor : colors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$inicioTxt → $fimTxt',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isVencida ? FontWeight.w700 : FontWeight.w600,
                          color: isVencida ? overdueColor : colors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );

                final lightCompactPeriodoBlock = Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isVencida
                        ? TFPrimitiveColors.red50
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(TFRadius.r4),
                    border: Border.all(
                      color: isVencida
                          ? TFPrimitiveColors.red700.withValues(alpha: 0.45)
                          : colors.borderDefault,
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.schedule,
                              size: 13,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Início:',
                                  style: typography.caption.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textSecondary,
                                  ),
                                ),
                                Text(
                                  inicioTxt,
                                  style: typography.bodySmall.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              isVencida
                                  ? Icons.warning_amber_rounded
                                  : Icons.event_outlined,
                              size: 13,
                              color: isVencida
                                  ? TFPrimitiveColors.red700
                                  : colors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Fim:',
                                  style: typography.caption.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isVencida
                                        ? TFPrimitiveColors.red700
                                        : colors.textSecondary,
                                  ),
                                ),
                                Text(
                                  fimTxt,
                                  style: typography.bodySmall.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: isVencida
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isVencida
                                        ? TFPrimitiveColors.red700
                                        : colors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                final tarefaChip = (isProgramada && tarefa != null)
                    ? InkWell(
                        onTap: totalVinculacoes > 1
                            ? () =>
                                _mostrarTodasVinculacoes(at, programadasList!)
                            : () =>
                                _navegarParaTarefa(tarefa['id'] as String?),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (statusColor ?? linkColor)
                                .withValues(alpha: isDark ? 0.20 : 0.08),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: (statusColor ?? linkColor)
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: isLightTheme && !isWide
                                ? CrossAxisAlignment.start
                                : CrossAxisAlignment.center,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                  top: isLightTheme && !isWide ? 2 : 0,
                                ),
                                child: Icon(
                                  Icons.open_in_new,
                                  size: 12.5,
                                  color: statusColor ?? linkColor,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  tarefa['tarefa']?.toString() ?? '-',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor ?? linkColor,
                                    decoration: TextDecoration.underline,
                                  ),
                                  maxLines: isLightTheme && !isWide ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : null;

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Zona 1: Identificação + Local + SI
                      SizedBox(width: 245, child: atIdRow),
                      const SizedBox(width: 12),
                      // Zona 2: Descrição + Tarefa Vinculada (expande na área útil)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              at.textoBreve ?? '-',
                              style: typography.bodySmall.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary,
                              ),
                              maxLines: isLightTheme ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (tarefaChip != null) ...[
                              const SizedBox(height: 4),
                              tarefaChip,
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Zona 3: Status + Programação
                      statusGroup,
                      const SizedBox(width: 12),
                      // Zona 4: Período alinhado à direita
                      periodoPill,
                    ],
                  );
                }

                // Layout reorganizado no tema Claro para leitura limpa em 320px/200% e telas compactas
                if (isLightTheme) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      atIdRow,
                      if (at.textoBreve != null &&
                          at.textoBreve!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          at.textoBreve!,
                          style: typography.bodySmall.copyWith(
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 8),
                      statusGroup,
                      const SizedBox(height: 8),
                      lightCompactPeriodoBlock,
                      if (tarefaChip != null) ...[
                        const SizedBox(height: 8),
                        tarefaChip,
                      ],
                    ],
                  );
                }

                // Layout compacto preservado para Escuro e AXIA
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [atIdRow, statusGroup, periodoPill],
                    ),
                    if (at.textoBreve != null && at.textoBreve!.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        at.textoBreve!,
                        style: typography.bodySmall.copyWith(
                          fontSize: 12.5,
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (tarefaChip != null) ...[
                      const SizedBox(height: 6),
                      tarefaChip,
                    ],
                  ],
                );
              },
            ),
            children: [
              Divider(
                height: 1,
                color: SapTableStyle.enabledBorderColor(context),
              ),
              Padding(
                padding: isLightTheme && screenWidth < 400
                    ? const EdgeInsets.all(10)
                    : const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, expConstraints) {
                    final isTwoCol = isLightTheme
                        ? (expConstraints.maxWidth >= 820 &&
                            effectiveTextScale <= 1.35)
                        : expConstraints.maxWidth >= 820;
                    final isThreeCol = isLightTheme
                        ? (expConstraints.maxWidth >= 1240 &&
                            effectiveTextScale <= 1.25)
                        : expConstraints.maxWidth >= 1240;

                    final grupoTecnico = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailSectionTitle(
                          'Identificação e Informações Técnicas',
                          Icons.engineering_outlined,
                        ),
                        _buildInfoRow('Local', at.local),
                        _buildInfoRow('Edificação', at.edificacao),
                        _buildInfoRow('Local Instalação', at.localInstalacao),
                        _buildInfoRow('Texto Breve', at.textoBreve),
                        _buildInfoRow('Código SI', at.si),
                        _buildInfoRow('GPM / Cen', at.cen),
                        _buildInfoRow('CntrTrab', at.cntrTrab),
                        _buildInfoRow('Criado Por', at.criadoPor),
                      ],
                    );

                    final grupoSituacao = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailSectionTitle(
                          'Situação e Período',
                          Icons.schedule_outlined,
                        ),
                        _buildInfoRow('Status Sistema', at.statusSistema),
                        _buildInfoRow('Status Usuário', at.statusUsuario),
                        if (at.dataInicio != null)
                          _buildInfoRow('Início Base', inicioTxt),
                        if (at.dataFim != null)
                          _buildInfoRow('Fim Base', fimTxt),
                        if (at.dataCriacao != null)
                          _buildInfoRow(
                            'Data Criação',
                            _formatDate(at.dataCriacao!),
                          ),
                        if (at.dataImportacao != null)
                          _buildInfoRow(
                            'Data Importação',
                            _formatDate(at.dataImportacao!),
                          ),
                      ],
                    );

                    final grupoProgramacao = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailSectionTitle(
                          'Programação e Ações',
                          Icons.link_outlined,
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _mostrarDetalhesAT(at),
                              icon: Icon(
                                Icons.visibility,
                                size: 15,
                                color: isLightTheme
                                    ? TFPrimitiveColors.navy800
                                    : linkColor,
                              ),
                              label: const Text('Ver Detalhes'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: isLightTheme
                                    ? TFPrimitiveColors.navy800
                                    : linkColor,
                                side: BorderSide(
                                  color:
                                      SapTableStyle.enabledBorderColor(context),
                                ),
                                padding: isLightTheme
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      )
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _canEditTasks
                                  ? () => _criarTarefaDaAT(at)
                                  : null,
                              icon: const Icon(Icons.add_task, size: 15),
                              label: const Text('Criar Tarefa'),
                              style: ElevatedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: isLightTheme
                                    ? TFPrimitiveColors.green700
                                    : colors.success,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: isLightTheme
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      )
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _atsVinculando.contains(at.id)
                                  ? null
                                  : () => _vincularATATarefaExistente(at),
                              icon: _atsVinculando.contains(at.id)
                                  ? SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: linkColor,
                                      ),
                                    )
                                  : const Icon(Icons.link, size: 15),
                              label: const Text('Vincular a Tarefa'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: linkColor,
                                side: BorderSide(
                                  color:
                                      SapTableStyle.enabledBorderColor(context),
                                ),
                                padding: isLightTheme
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      )
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (isProgramada &&
                            programadasList != null &&
                            programadasList.isNotEmpty) ...[
                          Text(
                            'Tarefas Vinculadas (${programadasList.length})',
                            style: typography.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...programadasList.asMap().entries.map((entry) {
                            final index = entry.key;
                            final vinculacao = entry.value;
                            final tarefaVinculada =
                                vinculacao['tarefa'] as Map<String, dynamic>?;
                            final statusTarefa =
                                tarefaVinculada?['status'] as String?;
                            final statusColorTarefa = statusTarefa != null
                                ? _getTaskStatusColor(
                                    statusTarefa,
                                    isLightTheme: isLightTheme,
                                  )
                                : null;
                            final vinculadoEm =
                                vinculacao['vinculado_em'] as DateTime?;

                            final taskLinkWidget = InkWell(
                              onTap: () => _navegarParaTarefa(
                                tarefaVinculada?['id'] as String?,
                              ),
                              child: Text(
                                tarefaVinculada?['tarefa']?.toString() ?? '-',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: statusColorTarefa ?? linkColor,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            );

                            final statusBadgeWidget = (statusTarefa != null &&
                                    statusColorTarefa != null)
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColorTarefa,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      statusTarefa,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : null;

                            return Container(
                              margin: EdgeInsets.only(
                                bottom:
                                    index < programadasList.length - 1 ? 6 : 0,
                              ),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (statusColorTarefa ?? colors.primary)
                                    .withValues(alpha: isDark ? 0.16 : 0.07),
                                borderRadius:
                                    BorderRadius.circular(TFRadius.r8),
                                border: Border.all(
                                  color: (statusColorTarefa ??
                                          SapTableStyle.enabledBorderColor(
                                              context))
                                      .withValues(alpha: 0.55),
                                  width: 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (isLightTheme &&
                                      effectiveTextScale >= 1.5)
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        taskLinkWidget,
                                        if (statusBadgeWidget != null)
                                          statusBadgeWidget,
                                      ],
                                    )
                                  else
                                    Row(
                                      children: [
                                        Expanded(child: taskLinkWidget),
                                        if (statusBadgeWidget != null) ...[
                                          const SizedBox(width: 8),
                                          statusBadgeWidget,
                                        ],
                                      ],
                                    ),
                                  if (vinculadoEm != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Vinculado em: ${_formatDate(vinculadoEm)}',
                                      style: typography.micro.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ] else
                          Text(
                            'Nenhuma tarefa vinculada a esta AT.',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    );

                    if (isThreeCol) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 4, child: grupoTecnico),
                          const SizedBox(width: 20),
                          Expanded(flex: 3, child: grupoSituacao),
                          const SizedBox(width: 20),
                          Expanded(flex: 4, child: grupoProgramacao),
                        ],
                      );
                    }

                    if (isTwoCol) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: grupoTecnico),
                              const SizedBox(width: 20),
                              Expanded(child: grupoSituacao),
                            ],
                          ),
                          Divider(
                            height: 20,
                            color: SapTableStyle.enabledBorderColor(context),
                          ),
                          grupoProgramacao,
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        grupoTecnico,
                        Divider(
                          height: 18,
                          color: SapTableStyle.enabledBorderColor(context),
                        ),
                        grupoSituacao,
                        Divider(
                          height: 18,
                          color: SapTableStyle.enabledBorderColor(context),
                        ),
                        grupoProgramacao,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSectionTitle(String title, IconData icon) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLightTheme = _isLightTheme(context);
    final accent = isLightTheme
        ? TFPrimitiveColors.navy800
        : SapTableStyle.toolbarAccent(context);

    if (isLightTheme) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 15, color: accent),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                softWrap: true,
                style: typography.labelMedium.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
          Text(
            title,
            style: typography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLightTheme = _isLightTheme(context);

    if (isLightTheme) {
      final effectiveTextScale =
          MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
      return LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final stackVertically = maxWidth < 300 ||
              (effectiveTextScale > 1.25 && maxWidth < 440);

          final labelWidget = Text(
            '$label:',
            softWrap: true,
            style: typography.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          );
          final valueWidget = Text(
            value,
            softWrap: true,
            style: typography.bodySmall.copyWith(
              fontSize: 12.5,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );

          if (stackVertically) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  labelWidget,
                  const SizedBox(height: 2),
                  valueWidget,
                ],
              ),
            );
          }

          final labelWidth = math.min(
            (132.0 * effectiveTextScale.clamp(1.0, 1.35)),
            maxWidth * 0.42,
          );
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: labelWidth, child: labelWidget),
                const SizedBox(width: 8),
                Expanded(child: valueWidget),
              ],
            ),
          );
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              '$label:',
              style: typography.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: typography.bodySmall.copyWith(
                fontSize: 12.5,
                color: colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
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
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isActive = selectedValues.isNotEmpty;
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
        decoration: SapTableStyle.filterFieldDecoration(
          context,
          label: label,
          isActive: isActive,
        ),
        child: Text(
          selectedValues.isEmpty
              ? 'Todos'
              : selectedValues.length == 1
                  ? selectedValues.first
                  : '${selectedValues.length} selecionado(s)',
          style: typography.bodySmall.copyWith(
            fontSize: 12.5,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? colors.textPrimary : colors.textSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildDateFilterField(
    String label,
    DateTime? value,
    Function(DateTime?) onChanged,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isActive = value != null;
    final baseDec = SapTableStyle.filterFieldDecoration(
      context,
      label: label,
      isActive: isActive,
    );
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
        decoration: baseDec.copyWith(
          suffixIcon: Icon(
            Icons.calendar_today,
            size: 16,
            color: isActive ? SapTableStyle.toolbarAccent(context) : colors.textSecondary,
          ),
        ),
        child: Text(
          value != null ? _formatDate(value) : 'Selecione',
          style: typography.bodySmall.copyWith(
            fontSize: 12.5,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            color: isActive ? colors.textPrimary : colors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Map<String, DateTime?> _calcularPeriodo() {
    DateTime? inicio = _dataInicio;
    DateTime? fim = _dataFim;

    if (_filtroAnoFim != null) {
      final ano = _filtroAnoFim!;
      final mes = _filtroMesFim;
      if (mes != null) {
        inicio = DateTime(ano, mes, 1);
        fim = DateTime(ano, mes + 1, 0); // último dia do mês
      } else {
        inicio = DateTime(ano, 1, 1);
        fim = DateTime(ano, 12, 31);
      }
    }

    return {'inicio': inicio, 'fim': fim};
  }

  void _recalcularAnosMesesFim() {
    final anos =
        _todasATs
            .where((at) => at.dataFim != null)
            .map((at) => at.dataFim!.year)
            .toSet()
            .toList()
          ..sort();

    setState(() {
      _anosFimDisponiveis = anos;

      if (_filtroAnoFim != null &&
          !_anosFimDisponiveis.contains(_filtroAnoFim)) {
        _filtroAnoFim = null;
        _filtroMesFim = null;
      }

      if (_filtroAnoFim != null && _filtroMesFim != null) {
        final mesesAno = _mesesDisponiveisParaAno(_filtroAnoFim!);
        if (!mesesAno.contains(_filtroMesFim)) {
          _filtroMesFim = null;
        }
      }
    });
  }

  List<int> _mesesDisponiveisParaAno(int ano) {
    final meses =
        _todasATs
            .where((at) => at.dataFim != null && at.dataFim!.year == ano)
            .map((at) => at.dataFim!.month)
            .toSet()
            .toList()
          ..sort();

    return meses.isEmpty ? List.generate(12, (index) => index + 1) : meses;
  }

  Widget _buildAnoFimDropdown({required bool isMobile}) {
    final anos = _anosFimDisponiveis;
    final colors = context.tfColors;
    final isLightTheme = _isLightTheme(context);
    final baseDec = SapTableStyle.filterFieldDecoration(
      context,
      label: 'Ano (Data Fim)',
      isActive: _filtroAnoFim != null,
    );
    return DropdownButtonFormField<int?>(
      initialValue: _filtroAnoFim,
      isExpanded: isLightTheme,
      dropdownColor: colors.surface,
      style: context.tfTypography.bodySmall.copyWith(
        fontSize: 12.5,
        color: colors.textPrimary,
      ),
      decoration: baseDec.copyWith(suffixIcon: null),
      items: [
        DropdownMenuItem<int?>(
          value: null,
          child: Text(
            'Todos',
            overflow: isLightTheme ? TextOverflow.ellipsis : null,
          ),
        ),
        ...anos.map(
          (ano) => DropdownMenuItem<int?>(
            value: ano,
            child: Text(
              ano.toString(),
              overflow: isLightTheme ? TextOverflow.ellipsis : null,
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _filtroAnoFim = value;
          _filtroMesFim = null; // reset mês ao trocar ano
          _dataInicio = null;
          _dataFim = null;
          _paginaAtual = 0;
        });
        _saveSavedFilters();
        _loadATs();
        _loadTodasATsParaEstatisticas();
      },
    );
  }

  Widget _buildMesFimDropdown({required bool isMobile}) {
    final meses = _filtroAnoFim != null
        ? _mesesDisponiveisParaAno(_filtroAnoFim!)
        : List.generate(12, (index) => index + 1);
    const nomesMes = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];
    final colors = context.tfColors;
    final isLightTheme = _isLightTheme(context);
    final baseDec = SapTableStyle.filterFieldDecoration(
      context,
      label: 'Mês (Data Fim)',
      isActive: _filtroMesFim != null,
    );

    return DropdownButtonFormField<int?>(
      initialValue: _filtroMesFim,
      isExpanded: isLightTheme,
      dropdownColor: colors.surface,
      style: context.tfTypography.bodySmall.copyWith(
        fontSize: 12.5,
        color: colors.textPrimary,
      ),
      decoration: baseDec.copyWith(suffixIcon: null),
      items: [
        DropdownMenuItem<int?>(
          value: null,
          child: Text(
            'Todos',
            overflow: isLightTheme ? TextOverflow.ellipsis : null,
          ),
        ),
        ...meses.map(
          (mes) => DropdownMenuItem<int?>(
            value: mes,
            child: Text(
              nomesMes[mes - 1],
              overflow: isLightTheme ? TextOverflow.ellipsis : null,
            ),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _filtroMesFim = value;
          if (_filtroAnoFim == null && value != null) {
            // Se escolher mês sem ano, usa ano atual
            _filtroAnoFim = DateTime.now().year;
          }
          _dataInicio = null;
          _dataFim = null;
          _paginaAtual = 0;
        });
        _saveSavedFilters();
        _loadATs();
        _loadTodasATsParaEstatisticas();
      },
    );
  }

  String? _formatHoraVisivel(String? horaRaw) {
    if (horaRaw == null) return null;
    final trimmed = horaRaw.trim();
    if (trimmed.isEmpty || trimmed == '00:00:00' || trimmed == '00:00') {
      return null;
    }
    return trimmed.length >= 5 ? trimmed.substring(0, 5) : trimmed;
  }

  Color _getStatusColor(String? status, {bool isLightTheme = false}) {
    if (isLightTheme) {
      if (status == null) return TFPrimitiveColors.slate600;
      if (status.contains('ABER')) return TFPrimitiveColors.amber700;
      if (status.contains('CAPC')) return TFPrimitiveColors.blue700;
      if (status.contains('DMNV')) return TFPrimitiveColors.red700;
      if (status.contains('ERRD')) return TFPrimitiveColors.red700;
      if (status.contains('SCDM')) return TFPrimitiveColors.green700;
      return TFPrimitiveColors.slate600;
    }
    if (status == null) return Colors.grey;
    if (status.contains('ABER')) return Colors.orange;
    if (status.contains('CAPC')) return Colors.blue;
    if (status.contains('DMNV')) return Colors.red;
    if (status.contains('ERRD')) return Colors.red;
    if (status.contains('SCDM')) return Colors.green;
    return Colors.grey;
  }

  Color _getLocalColor(
    String? local, {
    bool isDark = false,
    bool isLightTheme = false,
  }) {
    if (isLightTheme) {
      if (local == null || local.isEmpty) {
        return TFPrimitiveColors.slate100;
      }
      final hash = local.hashCode;
      const lightTints = [
        TFPrimitiveColors.navy100,
        TFPrimitiveColors.green100,
        TFPrimitiveColors.amber100,
        TFPrimitiveColors.blue100,
        Color(0xFFCCFBF1),
        Color(0xFFF3E8FF),
        Color(0xFFE0E7FF),
        Color(0xFFCFFAFE),
        TFPrimitiveColors.slate100,
        Color(0xFFECFCCB),
      ];
      return lightTints[hash.abs() % lightTints.length];
    }
    if (local == null || local.isEmpty) {
      return isDark ? const Color(0xFF334155) : Colors.grey[300]!;
    }
    final hash = local.hashCode;
    final colors = isDark
        ? const [
            Color(0xFF1E3A5F),
            Color(0xFF14532D),
            Color(0xFF7C2D12),
            Color(0xFF4C1D95),
            Color(0xFF134E4A),
            Color(0xFF831843),
            Color(0xFF312E81),
            Color(0xFF164E63),
            Color(0xFF78350F),
            Color(0xFF365314),
          ]
        : [
            Colors.blue[200]!,
            Colors.green[200]!,
            Colors.orange[200]!,
            Colors.purple[200]!,
            Colors.teal[200]!,
            Colors.pink[200]!,
            Colors.indigo[200]!,
            Colors.cyan[200]!,
            Colors.amber[200]!,
            Colors.lime[200]!,
          ];
    return colors[hash.abs() % colors.length];
  }

  Color _getLocalTextColor(
    Color backgroundColor, {
    bool isDark = false,
    bool isLightTheme = false,
  }) {
    if (isLightTheme) return TFPrimitiveColors.slate900;
    if (isDark) return const Color(0xFFF1F5F9);
    final brightness = backgroundColor.computeLuminance();
    return brightness > 0.5 ? Colors.black87 : Colors.white;
  }

  Task _convertATToTask(AT at) {
    final listVinc = _atsProgramadasInfo[at.id];
    final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
    final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

    final id = tarefaVinc?['id'] as String? ?? 'simulado_${at.id}';
    final status = tarefaVinc?['status'] as String? ?? 'ANDA';
    final regional = tarefaVinc?['regional'] as String? ?? '';
    final divisao = tarefaVinc?['divisao'] as String? ?? '';
    final coordenador = tarefaVinc?['coordenador'] as String? ?? '';
    final nomeTarefa = tarefaVinc?['tarefa'] as String? ?? (at.textoBreve ?? 'AT ${at.autorzTrab}');
    final tipo = tarefaVinc?['tipo'] as String? ?? 'Manutenção';

    DateTime? inicio = at.dataInicio ?? at.dataCriacao;
    if (tarefaVinc?['data_inicio'] != null) {
      if (tarefaVinc!['data_inicio'] is String) {
        inicio = DateTime.parse(tarefaVinc['data_inicio'] as String);
      } else {
        inicio = tarefaVinc['data_inicio'] as DateTime;
      }
    }

    DateTime? fim;
    if (tarefaVinc?['data_fim'] != null) {
      if (tarefaVinc!['data_fim'] is String) {
        fim = DateTime.parse(tarefaVinc['data_fim'] as String);
      } else {
        fim = tarefaVinc['data_fim'] as DateTime;
      }
    } else {
      fim = at.dataFim ?? (inicio != null ? inicio.add(const Duration(days: 1)) : DateTime.now().add(const Duration(days: 1)));
    }

    final localStr = at.local ?? at.edificacao ?? at.localInstalacao;

    return Task(
      id: id,
      status: status,
      regional: regional,
      divisao: divisao,
      tipo: tipo,
      tarefa: nomeTarefa,
      coordenador: coordenador,
      dataInicio: inicio ?? DateTime.now(),
      dataFim: fim,
      locais: [if (localStr != null && localStr.isNotEmpty) localStr],
    );
  }

  List<AT> _filtrarPorProgramacao(List<AT> lista) {
    return ATView.filtrarPorProgramacao(
      lista,
      filtroProgramacao: _filtroProgramacao,
      atsProgramadasIds: _atsProgramadasIds,
    );
  }

  Widget _buildSplitTabelaGanttView(List<AT> rowsList) {
    final List<Task> tasksForGantt =
        rowsList.map((at) => _convertATToTask(at)).toList();

    DateTime ganttStartDate = DateTime.now().subtract(const Duration(days: 7));
    DateTime ganttEndDate = DateTime.now().add(const Duration(days: 30));

    if (rowsList.isNotEmpty) {
      DateTime? minDate;
      DateTime? maxDate;
      for (final at in rowsList) {
        final listVinc = _atsProgramadasInfo[at.id];
        final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
        final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

        DateTime? inicio = at.dataInicio ?? at.dataCriacao;
        if (tarefaVinc?['data_inicio'] != null) {
          inicio = tarefaVinc!['data_inicio'] is String
              ? DateTime.parse(tarefaVinc['data_inicio'] as String)
              : tarefaVinc['data_inicio'] as DateTime;
        }

        DateTime? fim = at.dataFim;
        if (tarefaVinc?['data_fim'] != null) {
          fim = tarefaVinc!['data_fim'] is String
              ? DateTime.parse(tarefaVinc['data_fim'] as String)
              : tarefaVinc['data_fim'] as DateTime;
        }

        if (inicio != null) {
          if (minDate == null || inicio.isBefore(minDate)) minDate = inicio;
        }
        if (fim != null) {
          if (maxDate == null || fim.isAfter(maxDate)) maxDate = fim;
        }
      }
      if (minDate != null) ganttStartDate = minDate.subtract(const Duration(days: 2));
      if (maxDate != null) ganttEndDate = maxDate.add(const Duration(days: 5));
    }

    return ResizablePanel(
      initialLeftWidth: MediaQuery.of(context).size.width * 0.5,
      minLeftWidth: 200,
      minRightWidth: 200,
      leftChild: _buildTabelaView(
        rowsList,
        controller: _tableVerticalScrollController,
      ),
      rightChild: GanttChart(
        key: ValueKey('gantt_chart_ats_${tasksForGantt.length}_$_ganttScale'),
        tasks: tasksForGantt,
        startDate: ganttStartDate,
        endDate: ganttEndDate,
        scale: _ganttScale,
        onScaleChanged: (v) => setState(() => _ganttScale = v),
        scrollController: _ganttVerticalScrollController,
      ),
    );
  }

  Widget _buildTabelaView(List<AT> rowsList, {ScrollController? controller}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLightTheme = _isLightTheme(context);
    final linkColor = isLightTheme
        ? TFPrimitiveColors.blue700
        : SapTableStyle.linkColor(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final double effectiveTextScale = textScaler.scale(14.0) / 14.0;
    final double? lightHeadingRowHeight = isLightTheme
        ? math.max(
            SapTableStyle.headingRowHeight,
            (textScaler.scale(12.0) * 1.45 + 18.0).ceilToDouble(),
          )
        : null;
    final double baseDataRowMinHeight = SapTableStyle.dataRowMinHeight(context);
    final double? lightDataRowMinHeight = isLightTheme
        ? math.max(
            baseDataRowMinHeight,
            (baseDataRowMinHeight * effectiveTextScale).ceilToDouble(),
          )
        : null;
    final double? lightDataRowMaxHeight = isLightTheme ? double.infinity : null;
    final Color overdueColor =
        isLightTheme ? TFPrimitiveColors.red700 : colors.danger;
    final Color multiLinkColor =
        isLightTheme ? TFPrimitiveColors.amber700 : colors.warning;

    Widget buildDateWithTimeCell(DateTime? date, String? horaRaw,
        {bool isOverdue = false}) {
      if (date == null) {
        return Text('-', style: TextStyle(color: colors.textSecondary));
      }
      final dateStr = _formatDate(date);
      final horaVisivel = _formatHoraVisivel(horaRaw);
      final rawTooltip = (horaRaw != null && horaRaw.trim().isNotEmpty)
          ? '$dateStr ${horaRaw.trim()}'
          : dateStr;

      if (isOverdue) {
        return Padding(
          padding: EdgeInsets.symmetric(vertical: isLightTheme ? 4 : 0),
          child: Tooltip(
            message: 'Fim Base ultrapassado ($rawTooltip)',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: isLightTheme
                    ? TFPrimitiveColors.red50
                    : colors.danger.withValues(alpha: isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: overdueColor.withValues(alpha: isDark ? 0.55 : 0.45),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 12,
                        color: overdueColor,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        dateStr,
                        style: TextStyle(
                          color: overdueColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (horaVisivel != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: Text(
                        horaVisivel,
                        style: TextStyle(
                          color: overdueColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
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

      return Padding(
        padding: EdgeInsets.symmetric(vertical: isLightTheme ? 4 : 0),
        child: Tooltip(
          message: rawTooltip,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateStr,
                style: typography.bodySmall.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (horaVisivel != null)
                Text(
                  horaVisivel,
                  style: typography.micro.copyWith(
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
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scrollbar(
          controller: _tableHorizontalScrollController,
          thumbVisibility: true,
          notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            controller: _tableHorizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: SingleChildScrollView(
                controller: controller,
                child: SapTableStyle.wrapDataTable(
                  context,
                  child: DataTable(
                    headingRowColor: isLightTheme
                        ? WidgetStateProperty.all(TFPrimitiveColors.navy800)
                        : null,
                    headingRowHeight: lightHeadingRowHeight,
                    dataRowMinHeight: lightDataRowMinHeight,
                    dataRowMaxHeight: lightDataRowMaxHeight,
                    border: SapTableStyle.tableBorder(context),
                    columns: const [
                      DataColumn(label: Text('Ações')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Tarefa Vinculada')),
                      DataColumn(label: Text('AT')),
                      DataColumn(label: Text('Texto Breve')),
                      DataColumn(label: Text('Status Sistema')),
                      DataColumn(label: Text('Status Usuário')),
                      DataColumn(label: Text('Local')),
                      DataColumn(label: Text('Início Base')),
                      DataColumn(label: Text('Fim Base')),
                      DataColumn(label: Text('GPM')),
                    ],
                    rows: rowsList.map((at) {
                      final isProgramada = _atsProgramadasIds.contains(at.id);
                      final programadasList =
                          isProgramada ? _atsProgramadasInfo[at.id] : null;
                      final programadaInfo =
                          programadasList?.isNotEmpty == true
                              ? programadasList!.first
                              : null;
                      final tarefa =
                          programadaInfo?['tarefa'] as Map<String, dynamic>?;
                      final tarefaStatus = tarefa?['status'] as String?;
                      final statusColor = tarefaStatus != null
                          ? _getTaskStatusColor(
                              tarefaStatus,
                              isLightTheme: isLightTheme,
                            )
                          : null;
                      final totalVinculacoes = programadasList?.length ?? 0;

                      final localStr =
                          at.local ?? at.edificacao ?? at.localInstalacao;
                      final localBg = _getLocalColor(
                        localStr,
                        isDark: isDark,
                        isLightTheme: isLightTheme,
                      );
                      final localFg = _getLocalTextColor(
                        localBg,
                        isDark: isDark,
                        isLightTheme: isLightTheme,
                      );

                      final isVencida = ATView.isAtAtrasada(at);

                      final Color? sideIndicator =
                          isProgramada && statusColor != null
                              ? statusColor
                              : (isVencida ? overdueColor : null);

                      return DataRow(
                        color: SapTableStyle.rowColor(
                          context,
                          isSelected: false,
                          isProgramada: isProgramada,
                          statusColor: statusColor,
                        ),
                        cells: [
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 3,
                                    height: isLightTheme
                                        ? (24.0 *
                                            effectiveTextScale.clamp(1.0, 1.8))
                                        : 24,
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color:
                                          sideIndicator ?? Colors.transparent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  Tooltip(
                                    message: 'Ver Detalhes',
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => _mostrarDetalhesAT(at),
                                        borderRadius:
                                            BorderRadius.circular(TFRadius.r4),
                                        child: Container(
                                          padding: EdgeInsets.all(
                                            isLightTheme ? 6 : 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isLightTheme
                                                ? colors.surface
                                                : colors.surfaceSecondary,
                                            borderRadius: BorderRadius.circular(
                                                TFRadius.r4),
                                            border: Border.all(
                                              color: SapTableStyle
                                                  .enabledBorderColor(context),
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.visibility,
                                            size: 15,
                                            color: isLightTheme
                                                ? TFPrimitiveColors.navy800
                                                : linkColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Tooltip(
                                    message: 'Criar Tarefa',
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: _canEditTasks
                                            ? () => _criarTarefaDaAT(at)
                                            : null,
                                        borderRadius:
                                            BorderRadius.circular(TFRadius.r4),
                                        child: Container(
                                          padding: EdgeInsets.all(
                                            isLightTheme ? 6 : 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isLightTheme
                                                ? colors.surface
                                                : colors.surfaceSecondary,
                                            borderRadius: BorderRadius.circular(
                                                TFRadius.r4),
                                            border: Border.all(
                                              color: SapTableStyle
                                                  .enabledBorderColor(context),
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.add_task,
                                            size: 15,
                                            color: _canEditTasks
                                                ? (isLightTheme
                                                    ? TFPrimitiveColors.green700
                                                    : colors.success)
                                                : colors.textDisabled,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Tooltip(
                                    message: 'Vincular a Tarefa',
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: _atsVinculando.contains(at.id)
                                            ? null
                                            : () =>
                                                _vincularATATarefaExistente(at),
                                        borderRadius:
                                            BorderRadius.circular(TFRadius.r4),
                                        child: Container(
                                          padding: EdgeInsets.all(
                                            isLightTheme ? 6 : 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isLightTheme
                                                ? colors.surface
                                                : colors.surfaceSecondary,
                                            borderRadius: BorderRadius.circular(
                                                TFRadius.r4),
                                            border: Border.all(
                                              color: SapTableStyle
                                                  .enabledBorderColor(context),
                                            ),
                                          ),
                                          child: _atsVinculando.contains(at.id)
                                              ? SizedBox(
                                                  width: 15,
                                                  height: 15,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: linkColor,
                                                  ),
                                                )
                                              : Icon(
                                                  Icons.link,
                                                  size: 15,
                                                  color: isLightTheme
                                                      ? linkColor
                                                      : colors.info,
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
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: isProgramada &&
                                      tarefaStatus != null &&
                                      statusColor != null
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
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
                                            size: 13,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            tarefaStatus,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (totalVinculacoes > 1) ...[
                                            const SizedBox(width: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.28),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '+${totalVinculacoes - 1}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    )
                                  : Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceSecondary,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: SapTableStyle
                                              .enabledBorderColor(context),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.cancel_outlined,
                                            color: colors.textSecondary,
                                            size: 13,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Não Programada',
                                            style: TextStyle(
                                              color: colors.textSecondary,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: isProgramada && tarefa != null
                                  ? InkWell(
                                      onTap: totalVinculacoes > 1
                                          ? () => _mostrarTodasVinculacoes(
                                                at,
                                                programadasList!,
                                              )
                                          : () => _navegarParaTarefa(
                                                tarefa['id'] as String?,
                                              ),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: isLightTheme
                                              ? (220.0 *
                                                  effectiveTextScale.clamp(
                                                      1.0, 1.35))
                                              : 220,
                                        ),
                                        child: Tooltip(
                                          message:
                                              tarefa['tarefa']?.toString() ??
                                                  '-',
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  tarefa['tarefa']
                                                          ?.toString() ??
                                                      '-',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: totalVinculacoes > 1
                                                        ? multiLinkColor
                                                        : linkColor,
                                                    decoration: TextDecoration
                                                        .underline,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (totalVinculacoes > 1) ...[
                                                const SizedBox(width: 4),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 5,
                                                    vertical: 1,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: multiLinkColor,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    '$totalVinculacoes',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                  : Text(
                                      '-',
                                      style: TextStyle(
                                          color: colors.textSecondary),
                                    ),
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    at.autorzTrab,
                                    style: typography.bodySmall.copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isLightTheme
                                          ? TFPrimitiveColors.navy800
                                          : colors.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: 'Copiar AT',
                                    child: InkWell(
                                      onTap: () => _copiarParaAreaTransferencia(
                                        at.autorzTrab,
                                        'AT copiada!',
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.copy,
                                          size: 14,
                                          color: linkColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            onTap: () => _mostrarDetalhesAT(at),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isLightTheme
                                      ? (280.0 *
                                          effectiveTextScale.clamp(1.0, 1.35))
                                      : 280,
                                ),
                                child: Tooltip(
                                  message: at.textoBreve ?? '-',
                                  child: Text(
                                    at.textoBreve ?? '-',
                                    style: typography.bodySmall.copyWith(
                                      fontSize: 12.5,
                                      color: colors.textPrimary,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(
                                    at.statusSistema,
                                    isLightTheme: isLightTheme,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  at.statusSistema ?? '-',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: SapTableStyle.enabledBorderColor(
                                        context),
                                  ),
                                ),
                                child: Text(
                                  at.statusUsuario ?? '-',
                                  style: typography.micro.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: localBg,
                                  borderRadius: BorderRadius.circular(4),
                                  border: isLightTheme
                                      ? Border.all(
                                          color: colors.borderDefault
                                              .withValues(alpha: 0.7),
                                        )
                                      : null,
                                ),
                                child: Text(
                                  localStr ?? '-',
                                  style: TextStyle(
                                    color: localFg,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            buildDateWithTimeCell(
                              at.dataInicio,
                              at.validoDesde,
                            ),
                          ),
                          DataCell(
                            buildDateWithTimeCell(
                              at.dataFim,
                              at.validoAte,
                              isOverdue: isVencida,
                            ),
                          ),
                          DataCell(
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: isLightTheme ? 4 : 0,
                              ),
                              child: Text(
                                at.cen ?? '-',
                                style: typography.bodySmall.copyWith(
                                  fontSize: 12,
                                  color: colors.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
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

  void _mostrarDetalhesAT(AT at) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLightTheme = _isLightTheme(context);
    final linkColor = isLightTheme
        ? TFPrimitiveColors.navy800
        : SapTableStyle.linkColor(context);
    final horaInicio = _formatHoraVisivel(at.validoDesde);
    final horaFim = _formatHoraVisivel(at.validoAte);
    final localStr = at.local ?? at.edificacao ?? at.localInstalacao;
    final localBg = _getLocalColor(
      localStr,
      isDark: isDark,
      isLightTheme: isLightTheme,
    );
    final localFg = _getLocalTextColor(
      localBg,
      isDark: isDark,
      isLightTheme: isLightTheme,
    );
    final screenWidth = MediaQuery.sizeOf(context).width;
    final bool isCompactDialog = isLightTheme && screenWidth < 600;
    final double dialogWidth = isLightTheme
        ? math.min(screenWidth - (isCompactDialog ? 24.0 : 48.0), 740.0)
        : (screenWidth - 48).clamp(300.0, 740.0);

    final grupoIdentificacao = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailSectionTitle(
          'Identificação e Localização',
          Icons.location_on_outlined,
        ),
        _buildInfoRow('AT', at.autorzTrab),
        _buildInfoRow('Texto Breve', at.textoBreve),
        _buildInfoRow('Local', at.local),
        _buildInfoRow('Denominação Local', at.edificacao),
        _buildInfoRow('Denominação Objeto', at.textoBreve),
        _buildInfoRow('Local Instalação', at.localInstalacao),
        _buildInfoRow('Código SI', at.si),
      ],
    );

    final grupoSituacao = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailSectionTitle(
          'Situação, Período e Rastreabilidade',
          Icons.schedule_outlined,
        ),
        _buildInfoRow('Status Sistema', at.statusSistema),
        _buildInfoRow('Status Usuário', at.statusUsuario),
        _buildInfoRow('GPM', at.cen),
        _buildInfoRow('CntrTrab', at.cntrTrab),
        _buildInfoRow('Criado Por', at.criadoPor),
        if (at.dataInicio != null)
          _buildInfoRow(
            'Início Base',
            '${_formatDate(at.dataInicio!)}${horaInicio != null ? ' $horaInicio' : ''}',
          ),
        if (at.dataFim != null)
          _buildInfoRow(
            'Fim Base',
            '${_formatDate(at.dataFim!)}${horaFim != null ? ' $horaFim' : ''}',
          ),
        if (at.dataCriacao != null)
          _buildInfoRow('Data Criação', _formatDate(at.dataCriacao!)),
        if (at.dataImportacao != null)
          _buildInfoRow('Data Importação', _formatDate(at.dataImportacao!)),
      ],
    );

    final detailsContentBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(
          height: 1,
          color: SapTableStyle.enabledBorderColor(context),
        ),
        const SizedBox(height: 12),
        if (dialogWidth >= 560)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: grupoIdentificacao),
              const SizedBox(width: 24),
              Expanded(child: grupoSituacao),
            ],
          )
        else ...[
          grupoIdentificacao,
          Divider(
            height: 18,
            color: SapTableStyle.enabledBorderColor(context),
          ),
          grupoSituacao,
        ],
      ],
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: isLightTheme ? colors.surface : null,
        surfaceTintColor: isLightTheme ? Colors.transparent : null,
        insetPadding: isCompactDialog
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        titlePadding: isCompactDialog
            ? const EdgeInsets.fromLTRB(16, 14, 10, 10)
            : const EdgeInsets.fromLTRB(20, 18, 16, 12),
        contentPadding: isCompactDialog
            ? const EdgeInsets.fromLTRB(16, 4, 16, 10)
            : const EdgeInsets.fromLTRB(20, 4, 20, 12),
        actionsPadding: isCompactDialog
            ? const EdgeInsets.fromLTRB(12, 0, 12, 10)
            : const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Row(
          crossAxisAlignment: isLightTheme
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Detalhes da AT: ${at.autorzTrab}',
                    softWrap: true,
                    style: typography.sectionTitle.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: isLightTheme
                          ? TFPrimitiveColors.navy800
                          : colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (localStr != null && localStr.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: localBg,
                        borderRadius: BorderRadius.circular(4),
                        border: isLightTheme
                            ? Border.all(
                                color:
                                    colors.borderDefault.withValues(alpha: 0.7),
                              )
                            : null,
                      ),
                      child: Text(
                        localStr,
                        style: TextStyle(
                          color: localFg,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (at.statusSistema != null && at.statusSistema!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor(
                          at.statusSistema,
                          isLightTheme: isLightTheme,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        at.statusSistema!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (at.statusUsuario != null && at.statusUsuario!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: SapTableStyle.enabledBorderColor(context),
                        ),
                      ),
                      child: Text(
                        at.statusUsuario!,
                        style: typography.micro.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.copy, size: 18, color: linkColor),
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: isLightTheme ? 36 : 32,
                minHeight: isLightTheme ? 36 : 32,
              ),
              onPressed: () =>
                  _copiarParaAreaTransferencia(at.autorzTrab, 'AT copiada!'),
              tooltip: 'Copiar AT',
            ),
          ],
        ),
        content: SizedBox(
          width: dialogWidth,
          child: isLightTheme
              ? _ATDetailsScrollBody(child: detailsContentBody)
              : SingleChildScrollView(child: detailsContentBody),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: isLightTheme
                ? TextButton.styleFrom(
                    foregroundColor: TFPrimitiveColors.navy800,
                    textStyle: typography.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportarATs() async {
    if (widget.searchQuery.trim().isNotEmpty &&
        (_isLoading || _falhaAoCarregarATs)) return;
    final baseExport = _todasATs.isNotEmpty ? _todasATs : _ats;
    final atsParaExportar = _filtrarPorProgramacao(baseExport);
    const headers = [
      'AT',
      'Local',
      'Edificação',
      'Local Instalação',
      'Texto Breve',
      'Status Programação',
      'Tarefa Vinculada',
      'Status Tarefa',
      'Data Início',
      'Válido Desde',
      'Data Fim',
      'Válido Até',
      'Status Sistema',
      'Status Usuário',
      'SI',
      'Centro Trabalho',
      'Criado Por',
    ];

    final rows = atsParaExportar.map((at) {
      final isProgramada = _atsProgramadasIds.contains(at.id);
      final vinculos = isProgramada ? (_atsProgramadasInfo[at.id] ?? []) : [];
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
        at.autorzTrab,
        at.local ?? '',
        at.edificacao ?? '',
        at.localInstalacao ?? '',
        at.textoBreve ?? '',
        isProgramada ? 'Programada' : 'Não programada',
        tarefasStr,
        tarefaStatus,
        at.dataInicio != null ? _formatDate(at.dataInicio!) : '',
        at.validoDesde ?? '',
        at.dataFim != null ? _formatDate(at.dataFim!) : '',
        at.validoAte ?? '',
        at.statusSistema ?? '',
        at.statusUsuario ?? '',
        at.si ?? '',
        at.cntrTrab ?? '',
        at.criadoPor ?? '',
      ];
    }).toList();

    await FileExportHelper.exportTabularDialog(
      context,
      title: 'Exportar ATs',
      filePrefix: 'ats',
      itemLabel: 'AT(s)',
      emptyMessage: 'Nenhuma AT disponível para exportação.',
      subject: 'Exportação de ATs SAP',
      headers: headers,
      rows: rows,
    );
  }
}

class _ATLightFocusRing extends StatefulWidget {
  final Widget Function(ValueChanged<bool> onFocusChange) builder;

  const _ATLightFocusRing({required this.builder});

  @override
  State<_ATLightFocusRing> createState() => _ATLightFocusRingState();
}

class _ATLightFocusRingState extends State<_ATLightFocusRing> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: _isFocused
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(TFRadius.r8 + 2),
              boxShadow: const [
                BoxShadow(
                  color: TFPrimitiveColors.blue700,
                  spreadRadius: 2.5,
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.white,
                  spreadRadius: 1.0,
                  blurRadius: 0,
                ),
              ],
            )
          : const BoxDecoration(),
      child: widget.builder((focused) {
        if (_isFocused != focused && mounted) {
          setState(() => _isFocused = focused);
        }
      }),
    );
  }
}

class _ATDetailsScrollBody extends StatefulWidget {
  final Widget child;

  const _ATDetailsScrollBody({required this.child});

  @override
  State<_ATDetailsScrollBody> createState() => _ATDetailsScrollBodyState();
}

class _ATDetailsScrollBodyState extends State<_ATDetailsScrollBody> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        key: const Key('at_details_scroll_view'),
        controller: _controller,
        padding: const EdgeInsets.only(right: 10),
        child: widget.child,
      ),
    );
  }
}
