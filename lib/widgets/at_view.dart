import 'package:flutter/material.dart';
import 'dart:async';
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

class ATView extends StatefulWidget {
  const ATView({super.key});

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
  final ATService _service = ATService();
  final StatusService _statusService = StatusService();
  final AuthServiceSimples _authService = AuthServiceSimples();
  final ExecutorService _executorService = ExecutorService();

  bool _canEditTasks = false;
  bool _canEditTasksChecked = false;
  final Set<String> _atsVinculando = {};

  List<AT> _ats = [];
  List<AT> _todasATs = []; // Todas as ATs para calcular estatísticas
  Set<String> _atsProgramadasIds = {}; // IDs das ATs vinculadas a tarefas
  Map<String, List<Map<String, dynamic>>> _atsProgramadasInfo =
      {}; // Lista de vinculações por AT
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = false;
  Set<String> _filtroStatus = {};
  Set<String> _filtroLocal = {};
  Set<String> _filtroStatusUsuario = {};
  DateTime? _dataInicio;
  DateTime? _dataFim;
  int? _filtroAnoFim;
  int? _filtroMesFim;
  int _totalATs = 0;
  int _paginaAtual = 0;
  final int _itensPorPagina = 50;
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
    _sincronizarScrolls();
    _loadTaskEditPermission();
    _loadStatus();
    _initAndLoadATs();
    // Escutar mudanças nos status
    _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
      _loadStatus(); // Recarregar quando houver mudança
    });
    // No desktop, tabela é o padrão, mobile cards
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _modoVisualizacao = Responsive.isDesktop(context)
              ? 'tabela'
              : 'cards';
        });
      }
    });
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

  Future<void> _loadFiltros() async {
    final valores = await _service.getValoresFiltros();
    setState(() {
      _statusDisponiveis = valores['status'] ?? [];
      _locaisDisponiveis = valores['local'] ?? [];
      _statusUsuarioDisponiveis = valores['statusUsuario'] ?? [];
    });
  }

  Future<void> _loadATs() async {
    setState(() {
      _isLoading = true;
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

    try {
      final ats = await _service.getAllATs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: _filtroLocal.isEmpty ? null : _filtroLocal.toList(),
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: periodo['inicio'],
        dataFim: periodo['fim'],
        limit: _itensPorPagina,
        offset: _paginaAtual * _itensPorPagina,
      );

      final total = await _service.contarATs(
        filtroStatus: backendFiltroStatus,
        filtroLocal: _filtroLocal.isEmpty ? null : _filtroLocal.toList(),
        filtroStatusUsuario: backendFiltroStatusUsuario,
        dataInicio: periodo['inicio'],
        dataFim: periodo['fim'],
      );

      setState(() {
        _ats = ats;
        _totalATs = total;
        _isLoading = false;
      });
      // Recarregar ATs programadas quando carregar ATs
      _loadATsProgramadas();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar ATs: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadTodasATsParaEstatisticas() async {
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

      if (mounted) {
        setState(() {
          _todasATs = todasATs;
        });
        _recalcularAnosMesesFim();
      }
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
    final bool usandoFiltroProgramacao = _filtroProgramacao != 'todas';
    final int effectiveTotal =
        usandoFiltroProgramacao ? allAtsList.length : _totalATs;
    final int totalPages =
        (effectiveTotal / _itensPorPagina).ceil().clamp(1, 999999);
    final int safePage = _paginaAtual.clamp(0, totalPages - 1);
    final List<AT> paginatedList = usandoFiltroProgramacao
        ? allAtsList
            .skip(safePage * _itensPorPagina)
            .take(_itensPorPagina)
            .toList()
        : _ats;

    final tipoATSegments = isCompact
        ? const [
            ButtonSegment(value: 'todas', icon: Icon(Icons.all_inclusive)),
            ButtonSegment(value: 'abertas', icon: Icon(Icons.hourglass_empty)),
            ButtonSegment(value: 'concluidas', icon: Icon(Icons.check_circle)),
          ]
        : const [
            ButtonSegment(value: 'todas', label: Text('Todas')),
            ButtonSegment(value: 'abertas', label: Text('Abertas')),
            ButtonSegment(value: 'concluidas', label: Text('Concluídas')),
          ];
    final programacaoSegments = isCompact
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
            ButtonSegment(value: 'programadas', label: Text('Programadas')),
            ButtonSegment(
              value: 'nao_programadas',
              label: Text('Não Programadas'),
            ),
          ];

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final totalFiltros = _totalFiltrosAtivos();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final canPrevPage = safePage > 0;
    final canNextPage = (safePage + 1) * _itensPorPagina < effectiveTotal;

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
        SegmentedButton<String>(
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
          style: SapTableStyle.quickFilterSegmentedStyle(context),
        ),
        SegmentedButton<String>(
          segments: programacaoSegments,
          selected: {_filtroProgramacao},
          showSelectedIcon: false,
          onSelectionChanged: (Set<String> newSelection) {
            setState(() {
              _filtroProgramacao = newSelection.first;
              _paginaAtual = 0;
            });
            _saveSavedFilters();
          },
          style: SapTableStyle.quickFilterSegmentedStyle(context),
        ),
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
                isDense: true,
                icon: Icon(Icons.arrow_drop_down, color: colors.textPrimary),
                dropdownColor: colors.surface,
                items: viewOptions.map((opt) {
                  return DropdownMenuItem<String>(
                    value: opt.$1,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(opt.$2, size: 16, color: accent),
                        const SizedBox(width: 6),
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

    final grupoComandos = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            setState(() {
              _paginaAtual = 0;
            });
            _loadATs();
            _loadTodasATsParaEstatisticas();
          },
          icon: const Icon(Icons.refresh, size: 16),
          label: isCompact ? const SizedBox.shrink() : const Text('Atualizar'),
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
          label: isCompact ? const SizedBox.shrink() : const Text('Filtros'),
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
            side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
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
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 10 : 14,
                vertical: isMobile ? 8 : 10,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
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
                        _buildDateFilterField('Data Início', _dataInicio, (
                          date,
                        ) {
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
                        _buildDateFilterField('Data Fim', _dataFim, (date) {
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
                              color: SapTableStyle.enabledBorderColor(context),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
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
          if (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
            SapTableStyle.contextBar(
              context,
              entityLabel: 'ATs',
              totalCount: effectiveTotal,
              pageCount: paginatedList.length,
              currentPage: safePage + 1,
              totalPages: totalPages,
              onPreviousPage: canPrevPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage - 1;
                      });
                      if (!usandoFiltroProgramacao) _loadATs();
                    }
                  : null,
              onNextPage: canNextPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage + 1;
                      });
                      if (!usandoFiltroProgramacao) _loadATs();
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
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                ],
              ),
            ),

          // Conteúdo Principal (Dashboard, Calendário, Tabela ou Cards)
          Expanded(
            child: _isLoading
                ? const Center(child: TFLoading(message: 'Carregando ATs...'))
                : _modoVisualizacao == 'dashboard'
                    ? AtsDashboardView(
                        key: ValueKey(
                          'dashboard_${allAtsList.length}_${_filtroTipoAT}_${_filtroLocal.length}_${_filtroStatus.length}_${_filtroStatusUsuario.length}',
                        ),
                        ats: allAtsList,
                        atsProgramadasIds: _atsProgramadasIds,
                      )
                    : _modoVisualizacao == 'calendario'
                        ? AtsCalendarView(
                            ats: allAtsList,
                            onATTap: _mostrarDetalhesAT,
                          )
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

          // Paginação inferior compacta (36px)
          if (_modoVisualizacao != 'dashboard' &&
              _modoVisualizacao != 'calendario' &&
              effectiveTotal > _itensPorPagina)
            SapTableStyle.compactPaginationBar(
              context,
              currentPage: safePage + 1,
              totalPages: totalPages,
              onPrevious: canPrevPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage - 1;
                      });
                      if (!usandoFiltroProgramacao) _loadATs();
                    }
                  : null,
              onNext: canNextPage
                  ? () {
                      setState(() {
                        _paginaAtual = safePage + 1;
                      });
                      if (!usandoFiltroProgramacao) _loadATs();
                    }
                  : null,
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
        final taskService = TaskService();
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
      final taskService = TaskService();
      final todasTarefas = await taskService.getAllTasks();

      if (todasTarefas.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não há tarefas disponíveis para vincular'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      final tarefaSelecionada = await showDialog<Task>(
        context: context,
        builder: (context) => TaskSelectionDialog(tasks: todasTarefas),
      );

      if (tarefaSelecionada != null) {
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
      final taskService = TaskService();
      final task = await taskService.getTaskById(taskId);

      if (task != null && mounted) {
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
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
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
                  ? _getTaskStatusColor(status)
                  : Colors.grey;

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
                            color: Colors.grey[600],
                          ),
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
    final linkColor = SapTableStyle.linkColor(context);
    final isProgramada = _atsProgramadasIds.contains(at.id);
    final programadasList = isProgramada ? _atsProgramadasInfo[at.id] : null;
    final programadaInfo = programadasList?.isNotEmpty == true
        ? programadasList!.first
        : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null
        ? _getTaskStatusColor(tarefaStatus)
        : null;
    final totalVinculacoes = programadasList?.length ?? 0;

    final localStr = at.local ?? at.edificacao ?? at.localInstalacao;
    final localBg = _getLocalColor(localStr, isDark: isDark);
    final localFg = _getLocalTextColor(localBg, isDark: isDark);

    final isVencida = ATView.isAtAtrasada(at);

    final Color? indicatorColor = isProgramada && statusColor != null
        ? statusColor
        : (isVencida ? colors.danger : null);

    final String? horaInicio = _formatHoraVisivel(at.validoDesde);
    final String? horaFim = _formatHoraVisivel(at.validoAte);
    final inicioTxt = at.dataInicio != null
        ? '${_formatDate(at.dataInicio!)}${horaInicio != null ? ' $horaInicio' : ''}'
        : '-';
    final fimTxt = at.dataFim != null
        ? '${_formatDate(at.dataFim!)}${horaFim != null ? ' $horaFim' : ''}'
        : '-';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(
          color: isProgramada && statusColor != null
              ? statusColor.withValues(alpha: isDark ? 0.45 : 0.35)
              : SapTableStyle.enabledBorderColor(context),
          width: 1,
        ),
      ),
      color: isProgramada && statusColor != null
          ? statusColor.withValues(alpha: isDark ? 0.14 : 0.06)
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
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            childrenPadding: EdgeInsets.zero,
            title: LayoutBuilder(
              builder: (context, tileConstraints) {
                final isWide = tileConstraints.maxWidth >= 900;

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
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    InkWell(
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
                    if (localStr != null && localStr.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: localBg,
                          borderRadius: BorderRadius.circular(4),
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
                          color:
                              colors.info.withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: colors.info.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'SI ${at.si}',
                          style: TextStyle(
                            color: isDark ? const Color(0xFF93C5FD) : colors.info,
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
                          color: _getStatusColor(at.statusSistema),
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
                            Text(
                              totalVinculacoes > 1
                                  ? '$tarefaStatus +${totalVinculacoes - 1}'
                                  : tarefaStatus,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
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
                        ? colors.danger.withValues(alpha: isDark ? 0.22 : 0.12)
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: isVencida
                          ? colors.danger.withValues(alpha: 0.45)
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
                        color:
                            isVencida ? colors.danger : colors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$inicioTxt → $fimTxt',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isVencida ? FontWeight.w700 : FontWeight.w600,
                          color:
                              isVencida ? colors.danger : colors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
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
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (statusColor ?? linkColor)
                                .withValues(alpha: isDark ? 0.20 : 0.10),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: (statusColor ?? linkColor)
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_new,
                                size: 12.5,
                                color: statusColor ?? linkColor,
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
                                  maxLines: 1,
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
                              maxLines: 1,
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

                // Layout compacto para telas médias e pequenas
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
                padding: const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, expConstraints) {
                    final isTwoCol = expConstraints.maxWidth >= 820;
                    final isThreeCol = expConstraints.maxWidth >= 1240;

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
                                color: linkColor,
                              ),
                              label: const Text('Ver Detalhes'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: linkColor,
                                side: BorderSide(
                                  color:
                                      SapTableStyle.enabledBorderColor(context),
                                ),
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
                                backgroundColor: colors.success,
                                foregroundColor: Colors.white,
                                elevation: 0,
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
                                ? _getTaskStatusColor(statusTarefa)
                                : null;
                            final vinculadoEm =
                                vinculacao['vinculado_em'] as DateTime?;

                            return Container(
                              margin: EdgeInsets.only(
                                bottom:
                                    index < programadasList.length - 1 ? 6 : 0,
                              ),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (statusColorTarefa ?? colors.primary)
                                    .withValues(alpha: isDark ? 0.16 : 0.08),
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
                                  Row(
                                    children: [
                                      Expanded(
                                        child: InkWell(
                                          onTap: () => _navegarParaTarefa(
                                            tarefaVinculada?['id'] as String?,
                                          ),
                                          child: Text(
                                            tarefaVinculada?['tarefa']
                                                    ?.toString() ??
                                                '-',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: statusColorTarefa ??
                                                  linkColor,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (statusTarefa != null &&
                                          statusColorTarefa != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: statusColorTarefa,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            statusTarefa,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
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
    final accent = SapTableStyle.toolbarAccent(context);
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
    final baseDec = SapTableStyle.filterFieldDecoration(
      context,
      label: 'Ano (Data Fim)',
      isActive: _filtroAnoFim != null,
    );
    return DropdownButtonFormField<int?>(
      initialValue: _filtroAnoFim,
      dropdownColor: colors.surface,
      style: context.tfTypography.bodySmall.copyWith(
        fontSize: 12.5,
        color: colors.textPrimary,
      ),
      decoration: baseDec.copyWith(suffixIcon: null),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Todos')),
        ...anos.map(
          (ano) =>
              DropdownMenuItem<int?>(value: ano, child: Text(ano.toString())),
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
    final baseDec = SapTableStyle.filterFieldDecoration(
      context,
      label: 'Mês (Data Fim)',
      isActive: _filtroMesFim != null,
    );

    return DropdownButtonFormField<int?>(
      initialValue: _filtroMesFim,
      dropdownColor: colors.surface,
      style: context.tfTypography.bodySmall.copyWith(
        fontSize: 12.5,
        color: colors.textPrimary,
      ),
      decoration: baseDec.copyWith(suffixIcon: null),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Todos')),
        ...meses.map(
          (mes) => DropdownMenuItem<int?>(
            value: mes,
            child: Text(nomesMes[mes - 1]),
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

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('ABER')) return Colors.orange;
    if (status.contains('CAPC')) return Colors.blue;
    if (status.contains('DMNV')) return Colors.red;
    if (status.contains('ERRD')) return Colors.red;
    if (status.contains('SCDM')) return Colors.green;
    return Colors.grey;
  }

  Color _getLocalColor(String? local, {bool isDark = false}) {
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

  Color _getLocalTextColor(Color backgroundColor, {bool isDark = false}) {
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
    final linkColor = SapTableStyle.linkColor(context);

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
        return Tooltip(
          message: 'Fim Base ultrapassado ($rawTooltip)',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: colors.danger.withValues(alpha: isDark ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: colors.danger.withValues(alpha: isDark ? 0.55 : 0.40),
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
                      color: colors.danger,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      dateStr,
                      style: TextStyle(
                        color: colors.danger,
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
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }

      return Tooltip(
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
                          ? _getTaskStatusColor(tarefaStatus)
                          : null;
                      final totalVinculacoes = programadasList?.length ?? 0;

                      final localStr =
                          at.local ?? at.edificacao ?? at.localInstalacao;
                      final localBg = _getLocalColor(localStr, isDark: isDark);
                      final localFg =
                          _getLocalTextColor(localBg, isDark: isDark);

                      final isVencida = ATView.isAtAtrasada(at);

                      final Color? sideIndicator =
                          isProgramada && statusColor != null
                              ? statusColor
                              : (isVencida ? colors.danger : null);

                      return DataRow(
                        color: SapTableStyle.rowColor(
                          context,
                          isSelected: false,
                          isProgramada: isProgramada,
                          statusColor: statusColor,
                        ),
                        cells: [
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 3,
                                  height: 24,
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color: sideIndicator ?? Colors.transparent,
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
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceSecondary,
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
                                          color: linkColor,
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
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceSecondary,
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
                                              ? colors.success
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
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceSecondary,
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
                                                color: colors.info,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            isProgramada &&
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
                                            padding: const EdgeInsets.symmetric(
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
                                        color: SapTableStyle.enabledBorderColor(
                                            context),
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
                          DataCell(
                            isProgramada && tarefa != null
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
                                      constraints: const BoxConstraints(
                                        maxWidth: 220,
                                      ),
                                      child: Tooltip(
                                        message:
                                            tarefa['tarefa']?.toString() ?? '-',
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                tarefa['tarefa']?.toString() ??
                                                    '-',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: totalVinculacoes > 1
                                                      ? colors.warning
                                                      : linkColor,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (totalVinculacoes > 1) ...[
                                              const SizedBox(width: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 5,
                                                  vertical: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: colors.warning,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '$totalVinculacoes',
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
                                      ),
                                    ),
                                  )
                                : Text(
                                    '-',
                                    style:
                                        TextStyle(color: colors.textSecondary),
                                  ),
                          ),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  at.autorzTrab,
                                  style: typography.bodySmall.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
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
                              ],
                            ),
                            onTap: () => _mostrarDetalhesAT(at),
                          ),
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 280),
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
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(at.statusSistema),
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
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color:
                                      SapTableStyle.enabledBorderColor(context),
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
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: localBg,
                                borderRadius: BorderRadius.circular(4),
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
                            Text(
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
    final linkColor = SapTableStyle.linkColor(context);
    final horaInicio = _formatHoraVisivel(at.validoDesde);
    final horaFim = _formatHoraVisivel(at.validoAte);
    final localStr = at.local ?? at.edificacao ?? at.localInstalacao;
    final localBg = _getLocalColor(localStr, isDark: isDark);
    final localFg = _getLocalTextColor(localBg, isDark: isDark);
    final screenWidth = MediaQuery.of(context).size.width;
    final double dialogWidth = (screenWidth - 48).clamp(300.0, 740.0);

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

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Detalhes da AT: ${at.autorzTrab}',
                    style: typography.sectionTitle.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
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
                        color: _getStatusColor(at.statusSistema),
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
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: () =>
                  _copiarParaAreaTransferencia(at.autorzTrab, 'AT copiada!'),
              tooltip: 'Copiar AT',
            ),
          ],
        ),
        content: SizedBox(
          width: dialogWidth,
          child: SingleChildScrollView(
            child: Column(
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
            ),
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

  Future<void> _exportarATs() async {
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
