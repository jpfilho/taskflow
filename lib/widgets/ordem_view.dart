import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:async';
import '../utils/file_export_helper.dart';
import '../models/ordem.dart';
import '../services/ordem_service.dart';
import '../utils/responsive.dart';
import 'task_form_dialog.dart';
import 'task_selection_dialog.dart';
import '../services/task_service.dart';
import '../models/task.dart';
import '../models/status.dart';
import '../services/status_service.dart';
import '../services/auth_service_simples.dart';
import '../services/executor_service.dart';
import 'task_view_dialog.dart';
import 'multi_select_filter_dialog.dart';
import 'ordem_calendar_view.dart';
import 'ordem_visao_mensal_view.dart';
import 'ordem_dashboard_view.dart';
import 'gantt_chart.dart';
import 'resizable_panel.dart';
import 'common/sap_table_style.dart';
import '../services/local_service.dart';
import '../features/media_albums/data/models/room.dart';
import '../features/media_albums/data/repositories/supabase_media_repository.dart';
import '../features/media_albums/presentation/pages/gallery_page.dart';
import '../design_system/taskflow_design_system.dart';
import '../design_system/components/inputs/tf_periodo_picker.dart';
import '../utils/clipboard_helper.dart';
import '../services/screen_filter_cache_service.dart';
import '../services/theme_service.dart';
import '../services/sap_robo_sync_service.dart';
import 'common/sap_robo_sync_badge.dart';
import 'sap_tolerancia_icon.dart';

/// Info de álbum (imagens) para uma ordem: contagem e filtros para abrir a galeria.
class _AlbumInfo {
  final int count;
  final String? localId;
  final String? roomId;
  _AlbumInfo({required this.count, this.localId, this.roomId});
}

class OrdemView extends StatefulWidget {
  final DateTime? mesReferenciaProgramacao;
  final String? searchQuery;
  final String? modoVisualizacao;
  final List<Ordem>? ordensIniciais;
  final Map<String, List<Map<String, dynamic>>>? ordensProgramadasIniciais;
  final DateTime? dataInicioInicial;
  final DateTime? dataFimInicial;
  final DateTimeRange? periodoToleranciaInicial;
  final VoidCallback? onConsultaOrdens;
  final DateTime Function()? clock;
  final OrdemService? ordemService;

  const OrdemView({
    super.key,
    this.mesReferenciaProgramacao,
    this.searchQuery,
    this.modoVisualizacao,
    this.ordensIniciais,
    this.ordensProgramadasIniciais,
    this.dataInicioInicial,
    this.dataFimInicial,
    this.periodoToleranciaInicial,
    this.onConsultaOrdens,
    this.clock,
    this.ordemService,
  });

  @override
  State<OrdemView> createState() => _OrdemViewState();
}

class _OrdemViewState extends State<OrdemView> {
  OrdemService? _serviceInstance;
  OrdemService get _service => _serviceInstance ??= widget.ordemService ?? OrdemService();
  StatusService? _statusServiceInstance;
  StatusService get _statusService => _statusServiceInstance ??= StatusService();
  bool get _usaListaEmMemoria => widget.ordensIniciais != null;
  List<Ordem> _ordens = [];
  List<Ordem> _ordensOriginais = [];
  List<Ordem> _todasOrdens = []; // Todas as ordens para calcular estatísticas
  List<Ordem> _todasOrdensOriginais = [];
  bool _ordenacaoAscendente = true; // Direção da ordenação (asc/desc)
  String _sortColumn = 'Tolerância';
  bool _filtrosExpandidos = false;
  Set<String> _ordensProgramadasIds = {}; // IDs das ordens vinculadas a tarefas
  bool _ordensProgramadasCarregadas = false; // Controle de carregamento (evitar limpar tabela enquanto carrega)
  Map<String, List<Map<String, dynamic>>> _ordensProgramadasInfo = {}; // Lista de vinculações por ordem
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = false;
  bool _desvinculandoOrdens = false;
  final Set<String> _ordensVinculando = {}; // IDs das ordens que estão sendo vinculadas
  Set<String> _ordensSelecionadas = {}; // IDs das ordens selecionadas para vinculação múltipla
  // Filtros (multi-seleção, padronizados com Notas)
  Set<String> _filtroStatusTarefa = {};
  Set<String> _filtroLocais = {};
  Set<String> _filtroSalas = {};
  Set<String> _filtroTipos = {};
  Set<String> _filtroOrdens = {};
  Set<String> _filtroGPMs = {};
  // Opções disponíveis
  List<String> _statusTarefaDisponiveis = [];
  List<String> _locaisDisponiveisFiltro = [];
  List<String> _salasDisponiveis = [];
  List<String> _tiposDisponiveisFiltro = [];
  List<String> _ordensDisponiveis = [];
  List<String> _gpmsDisponiveis = [];
  // Filtros antigos (mantidos nulos para compatibilidade de chamadas)
  String? _filtroStatus;
  String? _filtroLocal;
  String? _filtroTipo;
  String? _filtroTipoOrdem = 'abertas'; // null = todas, 'abertas' ou 'concluidas'
  String? _filtroProgramacao; // null = todas, 'programadas' ou 'nao_programadas'
  bool _filtroAposTolerancia = false;
  String? _filtroStatusSistema;
  DateTime? _dataInicio;
  DateTime? _dataFim;
  DateTimeRange? _filtroPeriodoTolerancia;
  int _totalOrdens = 0;
  int _paginaAtual = 0;
  int _itensPorPagina = SapTableStyle.defaultRowsPerPage;
  int _roboSyncRefreshSeq = 0;
  // Campos legados (mantidos para compatibilidade com carregamentos antigos)
  // ignore: unused_field
  List<String> _statusDisponiveis = [];
  // ignore: unused_field
  List<String> _locaisDisponiveis = [];
  // ignore: unused_field
  List<String> _tiposDisponiveis = [];
  String _modoVisualizacao = 'tabela'; // tabela, cards, mensal, calendario, dashboard
  String _searchQuery = ''; // Termo de busca do HeaderBar
  StreamSubscription<String>? _statusChangeSubscription;
  bool _canEditTasks = false; // Permissão para criar/editar tarefas
  bool _canEditTasksChecked = false; // Indica se a permissão já foi verificada
  bool _isCheckingTaskPermission = false; // Evita múltiplas verificações simultâneas
  AuthServiceSimples? _authServiceInstance;
  AuthServiceSimples get _authService =>
      _authServiceInstance ??= AuthServiceSimples();
  ExecutorService? _executorServiceInstance;
  ExecutorService get _executorService =>
      _executorServiceInstance ??= ExecutorService();
  /// Contagem de imagens por ordem (local+sala) para coluna Álbum
  Map<String, _AlbumInfo> _albumInfoByOrdemId = {};
  SupabaseMediaRepository? _mediaRepoInstance;
  SupabaseMediaRepository get _mediaRepo =>
      _mediaRepoInstance ??= SupabaseMediaRepository();

  bool _exibirGantt = false;
  GanttScale _ganttScale = GanttScale.daily;
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final ScrollController _ganttVerticalScrollController = ScrollController();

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

  static const String _filterCacheKey = 'ordens';

  Future<void> _initAndLoadOrdens() async {
    await _restoreSavedFilters();
    if (!mounted) return;
    _loadFiltros();
    _loadOrdens();
    _loadTodasOrdensParaEstatisticas();
  }

  Future<void> _restoreSavedFilters() async {
    final saved = await ScreenFilterCacheService.instance.loadFilters(
      _filterCacheKey,
    );
    if (saved == null || !mounted) return;
    setState(() {
      if (saved.containsKey('filtroTipoOrdem')) {
        _filtroTipoOrdem = ScreenFilterCacheService.readNullableString(
          saved,
          'filtroTipoOrdem',
        );
      }
      if (saved.containsKey('filtroProgramacao')) {
        _filtroProgramacao = ScreenFilterCacheService.readNullableString(
          saved,
          'filtroProgramacao',
        );
      }
      if (saved.containsKey('filtroAposTolerancia')) {
        _filtroAposTolerancia = ScreenFilterCacheService.readBool(
          saved,
          'filtroAposTolerancia',
        );
      }
      _filtroStatusTarefa = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroStatusTarefa',
      );
      _filtroLocais = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroLocais',
      );
      _filtroSalas = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroSalas',
      );
      _filtroTipos = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroTipos',
      );
      _filtroOrdens = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroOrdens',
      );
      _filtroGPMs = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroGPMs',
      );
      _filtroStatusSistema = ScreenFilterCacheService.readNullableString(
        saved,
        'filtroStatusSistema',
      );
      _filtrosExpandidos = ScreenFilterCacheService.readBool(
        saved,
        'filtrosExpandidos',
      );
      _filtroPeriodoTolerancia = _lerPeriodoSalvo(
        saved,
        'filtroPeriodoToleranciaInicio',
        'filtroPeriodoToleranciaFim',
      );
    });
  }

  void _saveSavedFilters() {
    if (_usaListaEmMemoria) return;
    ScreenFilterCacheService.instance.saveFilters(_filterCacheKey, {
      'filtroTipoOrdem': _filtroTipoOrdem,
      'filtroProgramacao': _filtroProgramacao,
      'filtroAposTolerancia': _filtroAposTolerancia,
      'filtroStatusTarefa': _filtroStatusTarefa.toList(),
      'filtroLocais': _filtroLocais.toList(),
      'filtroSalas': _filtroSalas.toList(),
      'filtroTipos': _filtroTipos.toList(),
      'filtroOrdens': _filtroOrdens.toList(),
      'filtroGPMs': _filtroGPMs.toList(),
      'filtroStatusSistema': _filtroStatusSistema,
      'filtrosExpandidos': _filtrosExpandidos,
      'filtroPeriodoToleranciaInicio': _filtroPeriodoTolerancia != null
          ? _formatIsoDate(_filtroPeriodoTolerancia!.start)
          : null,
      'filtroPeriodoToleranciaFim': _filtroPeriodoTolerancia != null
          ? _formatIsoDate(_filtroPeriodoTolerancia!.end)
          : null,
    });
  }

  static DateTime _dataCivil(DateTime data) =>
      DateTime(data.year, data.month, data.day);

  static String _formatIsoDate(DateTime data) {
    final civil = _dataCivil(data);
    return '${civil.year.toString().padLeft(4, '0')}-${civil.month.toString().padLeft(2, '0')}-${civil.day.toString().padLeft(2, '0')}';
  }

  static DateTimeRange? _lerPeriodoSalvo(
    Map<String, dynamic> saved,
    String inicioKey,
    String fimKey,
  ) {
    final inicioStr = ScreenFilterCacheService.readNullableString(saved, inicioKey);
    final fimStr = ScreenFilterCacheService.readNullableString(saved, fimKey);
    if (inicioStr == null || fimStr == null) return null;
    final inicio = DateTime.tryParse(inicioStr);
    final fim = DateTime.tryParse(fimStr);
    if (inicio == null || fim == null) return null;
    final iniCivil = _dataCivil(inicio);
    final fimCivil = _dataCivil(fim);
    return iniCivil.isAfter(fimCivil)
        ? DateTimeRange(start: fimCivil, end: iniCivil)
        : DateTimeRange(start: iniCivil, end: fimCivil);
  }

  static bool _dataNoPeriodoCivil(DateTime? data, DateTimeRange? periodo) {
    if (periodo == null) return true;
    if (data == null) return false;
    final alvo = _dataCivil(data);
    final ini = _dataCivil(periodo.start);
    final fim = _dataCivil(periodo.end);
    final inicioEfetivo = ini.isAfter(fim) ? fim : ini;
    final fimEfetivo = ini.isAfter(fim) ? ini : fim;
    return !alvo.isBefore(inicioEfetivo) && !alvo.isAfter(fimEfetivo);
  }

  static bool _mesmaListaOrdens(List<Ordem>? a, List<Ordem>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].ordem != b[i].ordem) return false;
    }
    return true;
  }

  void _carregarOrdensDaListaEmMemoria(
    List<Ordem> ordensBrutas, {
    bool notifySetState = true,
  }) {
    if (widget.ordensProgramadasIniciais != null) {
      _ordensProgramadasInfo = {
        for (final entry in widget.ordensProgramadasIniciais!.entries)
          entry.key: List<Map<String, dynamic>>.from(entry.value),
      };
      _ordensProgramadasIds = widget.ordensProgramadasIniciais!.keys.toSet();
    }
    _ordensProgramadasCarregadas = true;
    final ordens = _dedupePorNumero(ordensBrutas);
    final filtradas = _aplicarFiltrosLocais(ordens);
    final ordenadas = List<Ordem>.from(filtradas);
    _ordenarListaPorColuna(ordenadas);

    final total = ordenadas.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, _itensPorPagina);
    final paginaAjustada = _paginaAtual.clamp(0, totalPaginas - 1);
    final start = paginaAjustada * _itensPorPagina;
    final end = (start + _itensPorPagina).clamp(0, total);
    final pagina = start < total ? ordenadas.sublist(start, end) : <Ordem>[];

    void assign() {
      _ordensOriginais = ordens;
      _todasOrdensOriginais = ordens;
      _todasOrdens = ordenadas;
      _ordens = pagina;
      _paginaAtual = paginaAjustada;
      _totalOrdens = total;
      _isLoading = false;
      _ordensProgramadasCarregadas = true;
      _locaisDisponiveisFiltro = _ordenarOpcoes(
        ordens.map((o) => o.local).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
      );
      _salasDisponiveis = _ordenarOpcoes(
        ordens.map((o) => o.sala).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
      );
      _tiposDisponiveisFiltro = _ordenarOpcoes(
        ordens.map((o) => o.tipo).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
      );
      _ordensDisponiveis = _ordenarOpcoes(ordens.map((o) => o.ordem).toSet());
      _gpmsDisponiveis = _ordenarOpcoes(
        ordens.map((o) => o.gpm).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
      );
    }

    if (notifySetState && mounted) {
      setState(assign);
    } else {
      assign();
    }
  }

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.searchQuery ?? '';
    _dataInicio = widget.dataInicioInicial;
    _dataFim = widget.dataFimInicial;
    _filtroPeriodoTolerancia = widget.periodoToleranciaInicial;
    if (widget.modoVisualizacao != null) {
      _modoVisualizacao = widget.modoVisualizacao!;
    }
    _sincronizarScrolls();
    if (_usaListaEmMemoria) {
      _carregarOrdensDaListaEmMemoria(
        widget.ordensIniciais!,
        notifySetState: false,
      );
    } else {
      _loadTaskEditPermission();
      _loadStatus();
      _initAndLoadOrdens();
      _loadOrdensProgramadas();
      // Escutar mudanças nos status
      _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
        _loadStatus(); // Recarregar quando houver mudança
      });
    }
  }

  @override
  void didUpdateWidget(OrdemView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.ordensIniciais != null &&
            !_mesmaListaOrdens(widget.ordensIniciais, oldWidget.ordensIniciais)) ||
        (widget.ordensIniciais != null &&
            !identical(
              widget.ordensProgramadasIniciais,
              oldWidget.ordensProgramadasIniciais,
            ))) {
      _carregarOrdensDaListaEmMemoria(widget.ordensIniciais!);
    }
    if (widget.modoVisualizacao != oldWidget.modoVisualizacao &&
        widget.modoVisualizacao != null) {
      setState(() {
        _modoVisualizacao = widget.modoVisualizacao!;
      });
    }
    if (widget.dataInicioInicial != oldWidget.dataInicioInicial ||
        widget.dataFimInicial != oldWidget.dataFimInicial ||
        widget.periodoToleranciaInicial != oldWidget.periodoToleranciaInicial) {
      setState(() {
        _dataInicio = widget.dataInicioInicial;
        _dataFim = widget.dataFimInicial;
        if (widget.periodoToleranciaInicial != oldWidget.periodoToleranciaInicial) {
          _filtroPeriodoTolerancia = widget.periodoToleranciaInicial;
        }
        _paginaAtual = 0;
      });
      if (_usaListaEmMemoria) {
        _reaplicarFiltrosLocais();
      } else {
        _loadOrdens();
      }
    }
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() {
        _searchQuery = widget.searchQuery ?? '';
        _paginaAtual = 0;
      });
      // Reaplicar filtros com o novo searchQuery
      _todasOrdens = _aplicarFiltrosLocais(_todasOrdensOriginais);
      _aplicarOrdenacaoEPaginacao();
      _loadTodasOrdensParaEstatisticas();
    }
  }

  int _totalFiltrosAtivos() {
    return _filtroStatusTarefa.length +
        _filtroLocais.length +
        _filtroSalas.length +
        _filtroTipos.length +
        _filtroOrdens.length +
        _filtroGPMs.length +
        (_filtroAposTolerancia ? 1 : 0) +
        (_filtroPeriodoTolerancia != null ? 1 : 0) +
        ((_filtroStatusSistema != null && _filtroStatusSistema!.trim().isNotEmpty)
            ? 1
            : 0);
  }

  static bool _valorCampoCorresponde(
    String? rawValue,
    Set<String> filtros,
    String fallbackLabel,
  ) {
    if (filtros.isEmpty) return true;
    final trimmed = rawValue?.trim() ?? '';
    final effectiveValue = trimmed.isEmpty ? fallbackLabel : rawValue!;
    return filtros.contains(effectiveValue) ||
        (rawValue != null && filtros.contains(rawValue));
  }

  static bool _statusSistemaCorresponde(String? rawStatus, String filtroStatus) {
    final trimmed = rawStatus?.trim() ?? '';
    final effective = trimmed.isEmpty ? 'SEM STATUS' : trimmed.toUpperCase();
    return effective == filtroStatus.trim().toUpperCase();
  }


  Future<void> _copiarOrdem(String ordemNumero) async {
    await ClipboardHelper.copyAndNotify(
      context,
      ordemNumero,
      successMessage: 'Ordem copiada!',
      errorMessage: 'Não foi possível copiar a ordem.',
      duration: const Duration(seconds: 1),
    );
  }

  Future<void> _loadTaskEditPermission() async {
    if (_isCheckingTaskPermission) return;
    _isCheckingTaskPermission = true;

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
    } catch (e, stackTrace) {
      print('❌ Erro ao verificar permissão de edição de tarefas: $e');
      print('   Stack trace: $stackTrace');
      _canEditTasks = false;
      _canEditTasksChecked = true;
    } finally {
      _isCheckingTaskPermission = false;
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

  Future<void> _loadOrdensProgramadas() async {
    if (_usaListaEmMemoria) return;
    try {
      // Não zerar _ordensProgramadasCarregadas aqui para evitar flicker:
      // a lista não deve ser substituída por loading ao apenas atualizar programadas.

      final programadas = await _service.getOrdensProgramadas();
      final ids = <String>{};
      final info = <String, List<Map<String, dynamic>>>{};
      
      for (final item in programadas) {
        final ordem = item['ordem'] as Ordem;
        ids.add(ordem.id);
        
        // Adicionar à lista de vinculações desta ordem
        if (!info.containsKey(ordem.id)) {
          info[ordem.id] = [];
        }
        info[ordem.id]!.add(item);
      }
      
      // Ordenar cada lista por data de vinculação (mais recente primeiro)
      for (final ordemId in info.keys) {
        info[ordemId]!.sort((a, b) {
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
        final precisaReaplicarFiltrosProgOuStatus =
            (_filtroProgramacao != null && _filtroProgramacao!.isNotEmpty) ||
            _filtroAposTolerancia ||
            _filtroStatusTarefa.isNotEmpty;

        setState(() {
          _ordensProgramadasIds = ids;
          _ordensProgramadasInfo = info;
          _ordensProgramadasCarregadas = true;
          if (precisaReaplicarFiltrosProgOuStatus) {
            // Reaplicar filtros apenas quando dependem de programação/status de tarefa
            _todasOrdens = _aplicarFiltrosLocais(_todasOrdensOriginais);
          }
        });
        if (precisaReaplicarFiltrosProgOuStatus) {
          _aplicarOrdenacaoEPaginacao();
        }
        _atualizarOpcoesFiltros();
      }
    } catch (e) {
      print('⚠️ Erro ao carregar ordens programadas: $e');
      if (mounted) {
        setState(() {
          _ordensProgramadasCarregadas = false;
        });
      }
    }
  }

  bool _isOrdemConcluida(Ordem ordem) {
    final status = ordem.statusSistema?.toUpperCase() ?? '';
    // Regra: concluída se contiver ENCE ou ENTE; aberta caso contrário
    return status.contains('ENCE') || status.contains('ENTE');
  }

  /// Carrega contagem de imagens (álbum) por ordem (local + sala) para exibir na coluna Álbum.
  Future<void> _loadAlbumInfoForOrdens() async {
    if (_usaListaEmMemoria) return;
    if (_todasOrdens.isEmpty) {
      setState(() => _albumInfoByOrdemId = {});
      return;
    }
    try {
      final locais = await LocalService().getAllLocais();
      String localDisplayLower(String s) => (s.trim().toLowerCase());
      const sep = '\u0001';
      final uniqueKeys = <String>{};
      for (final o in _todasOrdens) {
        final localD = _localParaExibicao(o);
        final sala = o.sala?.trim() ?? '';
        uniqueKeys.add('$localD$sep$sala');
      }
      final cache = <String, _AlbumInfo>{};
      for (final key in uniqueKeys) {
        final idx = key.indexOf(sep);
        final localDisplay = idx >= 0 ? key.substring(0, idx) : key;
        final sala = idx >= 0 && idx < key.length - 1 ? key.substring(idx + 1) : '';
        String? localId;
        String? roomId;
        final match = locais.where((l) =>
            localDisplayLower(l.local) == localDisplayLower(localDisplay)).toList();
        if (match.isNotEmpty) {
          final local = match.first;
          localId = local.id;
          final sap = local.localInstalacaoSap?.trim() ?? '';
          if (sala.isNotEmpty && sap.isNotEmpty) {
            roomId = Room.generateDeterministicUuid('room:$sala:$sap');
          }
        }
        final count = await _mediaRepo.countImagesByLocalAndRoom(localId, roomId);
        cache[key] = _AlbumInfo(count: count, localId: localId, roomId: roomId);
      }
      final newMap = <String, _AlbumInfo>{};
      for (final o in _todasOrdens) {
        final localD = _localParaExibicao(o);
        final sala = o.sala?.trim() ?? '';
        final k = '$localD$sep$sala';
        newMap[o.id] = cache[k] ?? _AlbumInfo(count: 0);
      }
      if (mounted) setState(() => _albumInfoByOrdemId = newMap);
    } catch (e) {
      if (kDebugMode) print('⚠️ _loadAlbumInfoForOrdens: $e');
      if (mounted) setState(() => _albumInfoByOrdemId = {});
    }
  }

  static List<String> _ordenarOpcoes(Set<String> set) {
    final list = set.toList();
    list.sort();
    return list;
  }

  /// Atualiza as opções de cada filtro com base na lista ATUALMENTE FILTRADA (_todasOrdens),
  /// para que os demais filtros só mostrem valores que existem na junção dos filtros já aplicados.
  List<Ordem> _ordensFiltradasExceto(String campoExcluir) {
    final source = _todasOrdensOriginais.isNotEmpty
        ? _todasOrdensOriginais
        : _todasOrdens;
    return source.where((ordem) {
      final concluida = _isOrdemConcluida(ordem);
      if (_filtroTipoOrdem == 'abertas' && concluida) return false;
      if (_filtroTipoOrdem == 'concluidas' && !concluida) return false;

      final programada = _ordensProgramadasIds.contains(ordem.id);
      final aguardandoProgramadas = !_ordensProgramadasCarregadas;
      if (_filtroProgramacao == 'programadas' &&
          !programada &&
          !aguardandoProgramadas) {
        return false;
      }
      if (_filtroProgramacao == 'nao_programadas' &&
          programada &&
          !aguardandoProgramadas) {
        return false;
      }
      if (_filtroAposTolerancia &&
          !aguardandoProgramadas &&
          !_ordemEstaAposTolerancia(ordem)) {
        return false;
      }

      if (campoExcluir != 'local' && _filtroLocais.isNotEmpty) {
        if (!_valorCampoCorresponde(ordem.local, _filtroLocais, 'Sem Local')) {
          return false;
        }
      }
      if (campoExcluir != 'sala' && _filtroSalas.isNotEmpty) {
        if (ordem.sala == null || !_filtroSalas.contains(ordem.sala)) {
          return false;
        }
      }
      if (campoExcluir != 'tipo' && _filtroTipos.isNotEmpty) {
        if (!_valorCampoCorresponde(ordem.tipo, _filtroTipos, 'Sem Tipo')) {
          return false;
        }
      }
      if (campoExcluir != 'ordem' && _filtroOrdens.isNotEmpty) {
        if (!_filtroOrdens.contains(ordem.ordem)) return false;
      }
      if (campoExcluir != 'gpm' && _filtroGPMs.isNotEmpty) {
        if (!_valorCampoCorresponde(ordem.gpm, _filtroGPMs, 'Sem GPM')) {
          return false;
        }
      }
      if (_filtroStatusSistema != null &&
          _filtroStatusSistema!.trim().isNotEmpty) {
        if (!_statusSistemaCorresponde(
              ordem.statusSistema,
              _filtroStatusSistema!,
            )) {
          return false;
        }
      }
      if (campoExcluir != 'statusTarefa' && _filtroStatusTarefa.isNotEmpty) {
        final lista = _ordensProgramadasInfo[ordem.id] ?? const [];
        final temStatus = lista.any((v) {
          final st = (v['tarefa'] as Map<String, dynamic>?)?['status'] as String?;
          return st != null && _filtroStatusTarefa.contains(st);
        });
        if (!temStatus) return false;
      }
      if (_dataInicio != null) {
        if (ordem.inicioBase == null) return false;
        final inicioDia = DateTime(_dataInicio!.year, _dataInicio!.month, _dataInicio!.day);
        final ordemInicio = DateTime(ordem.inicioBase!.year, ordem.inicioBase!.month, ordem.inicioBase!.day);
        if (ordemInicio.isBefore(inicioDia)) return false;
      }
      if (_dataFim != null) {
        if (ordem.fimBase == null) return false;
        final fimDia = DateTime(_dataFim!.year, _dataFim!.month, _dataFim!.day);
        final ordemFim = DateTime(ordem.fimBase!.year, ordem.fimBase!.month, ordem.fimBase!.day);
        if (ordemFim.isAfter(fimDia)) return false;
      }
      if (campoExcluir != 'periodoTolerancia' &&
          !_dataNoPeriodoCivil(ordem.tolerancia, _filtroPeriodoTolerancia)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _atualizarOpcoesFiltros() {
    if (!mounted) return;
    // Lógica exclude-self: cada filtro mostra todas as opções possíveis dados
    // os demais filtros selecionados, sem restringir pelas próprias opções já marcadas.
    final baseStatusTarefa = _ordensFiltradasExceto('statusTarefa');
    final statusTarefaSet = <String>{};
    for (final ordem in baseStatusTarefa) {
      final lista = _ordensProgramadasInfo[ordem.id];
      if (lista == null) continue;
      for (final vinculo in lista) {
        final tarefa = vinculo['tarefa'] as Map<String, dynamic>?;
        final status = tarefa?['status'] as String?;
        if (status != null && status.isNotEmpty) {
          statusTarefaSet.add(status);
        }
      }
    }

    setState(() {
      _statusTarefaDisponiveis = _ordenarOpcoes(statusTarefaSet);
      _locaisDisponiveisFiltro = _ordenarOpcoes(
        _ordensFiltradasExceto('local')
            .map((o) => o.local)
            .where((v) => (v ?? '').isNotEmpty)
            .cast<String>()
            .toSet(),
      );
      _salasDisponiveis = _ordenarOpcoes(
        _ordensFiltradasExceto('sala')
            .map((o) => o.sala)
            .where((v) => (v ?? '').isNotEmpty)
            .cast<String>()
            .toSet(),
      );
      _tiposDisponiveisFiltro = _ordenarOpcoes(
        _ordensFiltradasExceto('tipo')
            .map((o) => o.tipo)
            .where((v) => (v ?? '').isNotEmpty)
            .cast<String>()
            .toSet(),
      );
      _ordensDisponiveis = _ordenarOpcoes(
        _ordensFiltradasExceto('ordem').map((o) => o.ordem).toSet(),
      );
      _gpmsDisponiveis = _ordenarOpcoes(
        _ordensFiltradasExceto('gpm')
            .map((o) => o.gpm)
            .where((v) => (v ?? '').isNotEmpty)
            .cast<String>()
            .toSet(),
      );
    });
  }

  List<Ordem> _aplicarFiltrosLocais(
    List<Ordem> ordens, {
    bool ignorarAposTolerancia = false,
  }) {
    return ordens.where((ordem) {
      final concluida = _isOrdemConcluida(ordem);
      if (_filtroTipoOrdem == 'abertas' && concluida) return false;
      if (_filtroTipoOrdem == 'concluidas' && !concluida) return false;

      final programada = _ordensProgramadasIds.contains(ordem.id);
    // Se filtros dependem de programadas/status de tarefa e ainda não carregou, não eliminar resultados
    final aguardandoProgramadas = !_ordensProgramadasCarregadas;
    if (_filtroProgramacao == 'programadas') {
      if (!programada && !aguardandoProgramadas) return false;
    }
    if (_filtroProgramacao == 'nao_programadas') {
      if (programada && !aguardandoProgramadas) return false;
    }
    if (!ignorarAposTolerancia &&
        _filtroAposTolerancia &&
        !aguardandoProgramadas &&
        !_ordemEstaAposTolerancia(ordem)) {
      return false;
    }

      // Filtro por status da tarefa (das tarefas vinculadas)
      if (_filtroStatusTarefa.isNotEmpty) {
        final vinculos = _ordensProgramadasInfo[ordem.id];
        final statusVinculados = vinculos
                ?.map((v) => (v['tarefa'] as Map<String, dynamic>?)?['status'] as String?)
                .whereType<String>()
                .toSet() ??
            {};
      if (_ordensProgramadasCarregadas) {
        if (statusVinculados.isEmpty || !_filtroStatusTarefa.any(statusVinculados.contains)) {
          return false;
        }
      } else {
        // ainda carregando: não filtrar fora
        }
      }

      if (!_valorCampoCorresponde(ordem.local, _filtroLocais, 'Sem Local')) return false;
      if (_filtroSalas.isNotEmpty && !_filtroSalas.contains(ordem.sala ?? '')) return false;
      if (!_valorCampoCorresponde(ordem.tipo, _filtroTipos, 'Sem Tipo')) return false;
      if (_filtroOrdens.isNotEmpty && !_filtroOrdens.contains(ordem.ordem)) return false;
      if (!_valorCampoCorresponde(ordem.gpm, _filtroGPMs, 'Sem GPM')) return false;
      if (_filtroStatusSistema != null &&
          _filtroStatusSistema!.trim().isNotEmpty &&
          !_statusSistemaCorresponde(ordem.statusSistema, _filtroStatusSistema!)) {
        return false;
      }

      if (_dataInicio != null) {
        if (ordem.inicioBase == null) return false;
        final inicioDia = DateTime(_dataInicio!.year, _dataInicio!.month, _dataInicio!.day);
        final ordemInicio = DateTime(ordem.inicioBase!.year, ordem.inicioBase!.month, ordem.inicioBase!.day);
        if (ordemInicio.isBefore(inicioDia)) return false;
      }
      if (_dataFim != null) {
        if (ordem.fimBase == null) return false;
        final fimDia = DateTime(_dataFim!.year, _dataFim!.month, _dataFim!.day);
        final ordemFim = DateTime(ordem.fimBase!.year, ordem.fimBase!.month, ordem.fimBase!.day);
        if (ordemFim.isAfter(fimDia)) return false;
      }

      if (!_dataNoPeriodoCivil(ordem.tolerancia, _filtroPeriodoTolerancia)) {
        return false;
      }

      // Filtro de pesquisa (searchQuery do HeaderBar)
      if (_searchQuery.isNotEmpty) {
        final lowerQuery = _searchQuery.toLowerCase();
        final matchesSearch = 
            ordem.ordem.toLowerCase().contains(lowerQuery) ||
            (ordem.textoBreve?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.local?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.localInstalacao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.denominacaoLocalInstalacao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.denominacaoObjeto?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.codigoSI?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.sala?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.tipo?.toLowerCase().contains(lowerQuery) ?? false) ||
            (ordem.gpm?.toLowerCase().contains(lowerQuery) ?? false);
        
        if (!matchesSearch) return false;
      }

      return true;
    }).toList();
  }

  /// Reaplica filtros localmente sem nova requisição à API (evita loading/flicker).
  /// Filtra a lista COMPLETA (_todasOrdensOriginais) e depois pagina, para não filtrar só a primeira página.
  /// Atualiza as opções dos demais filtros para refletir apenas valores que existem na lista filtrada.
  void _reaplicarFiltrosLocais() {
    if (!mounted) return;
    final filtradas = _aplicarFiltrosLocais(_todasOrdensOriginais);
    final ordenadas = List<Ordem>.from(filtradas);
    _ordenarListaPorColuna(ordenadas);
    final start = 0;
    final end = (_itensPorPagina).clamp(0, ordenadas.length);
    final pagina = start < ordenadas.length ? ordenadas.sublist(start, end) : <Ordem>[];
    setState(() {
      _paginaAtual = 0;
      _todasOrdens = ordenadas;
      _ordens = pagina;
      _totalOrdens = ordenadas.length;
    });
    if (_tableVerticalScrollController.hasClients) {
      _tableVerticalScrollController.jumpTo(0);
    }
    _atualizarOpcoesFiltros();
    _loadAlbumInfoForOrdens();
  }

  String _formatarPeriodo(DateTimeRange range) {
    final inicio = _dataCivil(range.start);
    final fim = _dataCivil(range.end);
    if (inicio == fim) {
      return _formatDate(inicio);
    }
    return '${_formatDate(inicio)} – ${_formatDate(fim)}';
  }

  Future<void> _selecionarPeriodoTolerancia() async {
    final hoje = widget.clock?.call() ?? DateTime.now();
    final initialRange = _filtroPeriodoTolerancia ??
        DateTimeRange(
          start: DateTime(hoje.year, hoje.month, 1),
          end: DateTime(hoje.year, hoje.month + 1, 0),
        );
    final firstDate = DateTime(2020);
    final lastDate = DateTime(2035, 12, 31);
    final clampedStart = initialRange.start.isBefore(firstDate)
        ? firstDate
        : (initialRange.start.isAfter(lastDate) ? lastDate : initialRange.start);
    final clampedEnd = initialRange.end.isAfter(lastDate)
        ? lastDate
        : (initialRange.end.isBefore(clampedStart) ? clampedStart : initialRange.end);

    final selecionado = await showTFPeriodoPicker(
      context: context,
      initialDateRange: DateTimeRange(start: clampedStart, end: clampedEnd),
      firstDate: firstDate,
      lastDate: lastDate,
      clock: widget.clock,
    );

    if (selecionado == null || !mounted) return;
    final inicioCivil = _dataCivil(selecionado.start);
    final fimCivil = _dataCivil(selecionado.end);
    final normalizado = inicioCivil.isAfter(fimCivil)
        ? DateTimeRange(start: fimCivil, end: inicioCivil)
        : DateTimeRange(start: inicioCivil, end: fimCivil);

    setState(() {
      _filtroPeriodoTolerancia = normalizado;
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _reaplicarFiltrosLocais();
  }

  void _limparPeriodoTolerancia() {
    if (_filtroPeriodoTolerancia == null) return;
    setState(() {
      _filtroPeriodoTolerancia = null;
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _reaplicarFiltrosLocais();
  }

  void _toggleFiltroMesToleranciaDashboard(DateTimeRange range) {
    final inicio = _dataCivil(range.start);
    final fim = _dataCivil(range.end);
    final atual = _filtroPeriodoTolerancia;
    final jaAtivo = atual != null &&
        _dataCivil(atual.start) == inicio &&
        _dataCivil(atual.end) == fim;
    setState(() {
      _filtroPeriodoTolerancia =
          jaAtivo ? null : DateTimeRange(start: inicio, end: fim);
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _reaplicarFiltrosLocais();
  }

  void _toggleFiltroSetDashboard(Set<String> targetSet, String value) {
    setState(() {
      if (targetSet.length == 1 && targetSet.contains(value)) {
        targetSet.clear();
      } else {
        targetSet
          ..clear()
          ..add(value);
      }
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _reaplicarFiltrosLocais();
  }

  void _toggleFiltroStatusSistemaDashboard(String status) {
    setState(() {
      _filtroStatusSistema = (_filtroStatusSistema == status) ? null : status;
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _reaplicarFiltrosLocais();
  }

  Widget _buildDashboardRemovivelChip({
    required Key chipKey,
    required String label,
    required VoidCallback onClear,
  }) {
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final fg = isDark ? Colors.white : accent;
    final maxWidth = (MediaQuery.sizeOf(context).width - 24).clamp(180.0, 520.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        key: chipKey,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(
            color: accent.withValues(alpha: isDark ? 0.50 : 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_alt_outlined, size: 14, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: typography.caption.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: 'Remover filtro',
              child: InkWell(
                onTap: onClear,
                borderRadius: BorderRadius.circular(TFRadius.r4),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close, size: 14, color: fg),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodoToleranciaFilterField() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final activeColor = isDark ? const Color(0xFF93C5FD) : accent;
    final isActive = _filtroPeriodoTolerancia != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: 'Filtra ordens pelo período da data de tolerância.',
          child: InkWell(
            key: const ValueKey('ordem_filtro_periodo_tolerancia'),
            onTap: _selecionarPeriodoTolerancia,
            borderRadius: BorderRadius.circular(TFRadius.r8),
            child: InputDecorator(
              decoration: SapTableStyle.filterFieldDecoration(
                context,
                label: 'Data de tolerância',
                isActive: isActive,
              ).copyWith(
                suffixIcon: Icon(
                  Icons.date_range,
                  size: 18,
                  color: isActive ? activeColor : colors.textPrimary,
                ),
              ),
              child: Text(
                isActive ? _formatarPeriodo(_filtroPeriodoTolerancia!) : 'Todos',
                style: typography.bodyMedium.copyWith(
                  fontSize: 12.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: colors.textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        if (isActive)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              key: const ValueKey('ordem_limpar_periodo_tolerancia'),
              onPressed: _limparPeriodoTolerancia,
              icon: Icon(Icons.close, size: 14, color: activeColor),
              label: Text(
                'Limpar período',
                style: typography.labelSmall.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: activeColor,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(44, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMensalContextBar(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final safeTotalCount = _totalOrdens < 0 ? 0 : _totalOrdens;
    final totalLabel =
        '${SapTableStyle.formatPtBrInt(safeTotalCount)} ${safeTotalCount == 1 ? 'ordem' : 'ordens'} no recorte';

    final countBadge = Container(
      key: const ValueKey('ordens_mensal_total_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.45 : 0.25),
        ),
      ),
      child: Text(
        totalLabel,
        softWrap: true,
        style: typography.labelMedium.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : accent,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow =
            constraints.maxWidth.isFinite && constraints.maxWidth < 420;
        return Container(
          key: const ValueKey('ordens_mensal_context_bar'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 8 : 14,
            vertical: 5,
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
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              countBadge,
              SapRoboSyncBadge(
                tabela: SapRoboTabela.ordens,
                refreshTrigger: _roboSyncRefreshSeq,
              ),
              if (!_filtrosExpandidos && _filtroPeriodoTolerancia != null)
                _buildPeriodoToleranciaAtivoBadge(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPeriodoToleranciaAtivoBadge() {
    final periodo = _filtroPeriodoTolerancia;
    if (periodo == null) return const SizedBox.shrink();
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final fg = isDark ? Colors.white : accent;
    final maxWidth = (MediaQuery.sizeOf(context).width - 24).clamp(180.0, 520.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Tooltip(
        message: 'Filtro ativo de data de tolerância. Toque para alterar.',
        child: Container(
          key: const ValueKey('ordem_periodo_tolerancia_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
            borderRadius: BorderRadius.circular(TFRadius.r8),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.50 : 0.35),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InkWell(
                  onTap: _selecionarPeriodoTolerancia,
                  borderRadius: BorderRadius.circular(TFRadius.r4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.date_range, size: 14, color: fg),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Data de tolerância: ${_formatarPeriodo(periodo)}',
                          style: typography.caption.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Limpar período',
                child: InkWell(
                  key: const ValueKey('ordem_badge_limpar_periodo_tolerancia'),
                  onTap: _limparPeriodoTolerancia,
                  borderRadius: BorderRadius.circular(TFRadius.r4),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(Icons.close, size: 14, color: fg),
                  ),
                ),
              ),
            ],
          ),
        ),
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
              _reaplicarFiltrosLocais();
            },
            searchHint: searchHint,
          ),
        );
      },
      child: InputDecorator(
        decoration: SapTableStyle.filterFieldDecoration(
          context,
          label: label,
          isActive: selectedValues.isNotEmpty,
        ),
        child: Text(
          selectedValues.isEmpty
              ? 'Todos'
              : selectedValues.length == 1
                  ? selectedValues.first
                  : '${selectedValues.length} selecionado(s)',
          style: typography.bodyMedium.copyWith(
            fontSize: 12.5,
            fontWeight: selectedValues.isEmpty ? FontWeight.w500 : FontWeight.w600,
            color: colors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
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
    if (_usaListaEmMemoria) return;
    final valores = await _service.getValoresFiltros();
    if (mounted) {
      setState(() {
        _statusDisponiveis = valores['status'] ?? [];
        _locaisDisponiveis = valores['local'] ?? [];
        _tiposDisponiveis = valores['tipo'] ?? [];
      });
    }
  }

  Future<void> _loadOrdens() async {
    if (_usaListaEmMemoria) {
      _reaplicarFiltrosLocais();
      return;
    }
    setState(() {
      _isLoading = true;
    });

    try {
      widget.onConsultaOrdens?.call();
      // Carregar todas as ordens (sem paginação no backend) e paginar no cliente
      final ordensBrutas = await _service.getAllOrdens(
        filtroStatus: _filtroStatus,
        filtroLocal: _filtroLocal,
        filtroTipo: _filtroTipo,
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        limit: null,
        offset: null,
      );

      // Carregar todos os locais para matching determinístico em memória no frontend
      // Isso garante que mesmo se houver fallback para a tabela física (timeout da view),
      // a coluna Local continuará funcionando perfeitamente!
      final locaisList = await LocalService().getAllLocais();
      
      final ordensComLocal = ordensBrutas.map((o) {
        if (o.local != null && o.local!.isNotEmpty) {
          return o;
        }
        
        final inst = o.localInstalacao;
        if (inst != null) {
          for (final loc in locaisList) {
            final sap = loc.localInstalacaoSap;
            if (sap != null && sap.trim().isNotEmpty && inst.contains(sap)) {
              return o.copyWith(local: loc.local);
            }
          }
        }
        return o;
      }).toList();

      // Evitar duplicação por número de ordem (mantém primeira ocorrência)
      final ordens = _dedupePorNumero(ordensComLocal);

      final filtradas = _aplicarFiltrosLocais(ordens);

      if (mounted) {
        setState(() {
          _ordensOriginais = ordens;
          _todasOrdensOriginais = ordens;
          _todasOrdens = filtradas;
          _isLoading = false;
          // Opções dos filtros no mesmo frame para não ter tela com ordens e opções vazias
          _locaisDisponiveisFiltro = _ordenarOpcoes(
            ordens.map((o) => o.local).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
          );
          _salasDisponiveis = _ordenarOpcoes(
            ordens.map((o) => o.sala).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
          );
          _tiposDisponiveisFiltro = _ordenarOpcoes(
            ordens.map((o) => o.tipo).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
          );
          _ordensDisponiveis = _ordenarOpcoes(ordens.map((o) => o.ordem).toSet());
          _gpmsDisponiveis = _ordenarOpcoes(
            ordens.map((o) => o.gpm).where((v) => (v ?? '').isNotEmpty).cast<String>().toSet(),
          );
          // _statusTarefaDisponiveis continua do _ordensProgramadasInfo (atualizado em _loadOrdensProgramadas)
        });
      }

      _aplicarOrdenacaoEPaginacao();

      _loadOrdensProgramadas();
      if (mounted) _atualizarOpcoesFiltros();
      if (mounted) _loadAlbumInfoForOrdens();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar ordens: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<Ordem> _dedupePorNumero(List<Ordem> ordens) {
    final seen = <String>{};
    final result = <Ordem>[];
    for (final o in ordens) {
      if (seen.add(o.ordem)) {
        result.add(o);
      }
    }
    return result;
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
            setState(() {
              _isLoading = false;
            });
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
          setState(() {
            _isLoading = true;
          });
        }

        Map<String, dynamic> resultado;
        try {
          resultado = await _service.importarOrdensDoCSV(csvContent);
        } catch (e) {
          print('❌ Erro crítico na importação: $e');
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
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
          setState(() {
            _isLoading = false;
          });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                resultado['sucesso'] == true
                    ? 'Importação concluída: ${resultado['importadas']} ordens importadas, ${resultado['duplicatas']} duplicatas ignoradas'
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
            await _loadOrdens();
            await _loadTodasOrdensParaEstatisticas();
            await _loadOrdensProgramadas();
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
        setState(() {
          _isLoading = false;
        });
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

  Future<void> _loadTodasOrdensParaEstatisticas() async {
    // Mantido por compatibilidade; _loadOrdens já carrega todas e calcula estatísticas.
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isCompact = isMobile || isTablet;
    final isClaro = _isOrdemTemaClaroAtivo(context);
    final temRodapePaginacao =
        (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
            _totalOrdens > _itensPorPagina;
    final tipoOrdemSegments = isCompact
        ? const [
            ButtonSegment(value: null, icon: Icon(Icons.all_inclusive), tooltip: 'Todas'),
            ButtonSegment(value: 'abertas', icon: Icon(Icons.hourglass_empty), tooltip: 'Abertas'),
            ButtonSegment(value: 'concluidas', icon: Icon(Icons.check_circle), tooltip: 'Concluídas'),
          ]
        : const [
            ButtonSegment(value: null, label: Text('Todas')),
            ButtonSegment(value: 'abertas', label: Text('Abertas')),
            ButtonSegment(value: 'concluidas', label: Text('Concluídas')),
          ];
    final programacaoSegments = isCompact
        ? const [
            ButtonSegment(value: null, icon: Icon(Icons.all_inclusive), tooltip: 'Todas'),
            ButtonSegment(value: 'programadas', icon: Icon(Icons.event_available), tooltip: 'Programadas'),
            ButtonSegment(value: 'nao_programadas', icon: Icon(Icons.event_busy), tooltip: 'Não Programadas'),
          ]
        : const [
            ButtonSegment(value: null, label: Text('Todas')),
            ButtonSegment(value: 'programadas', label: Text('Programadas')),
            ButtonSegment(value: 'nao_programadas', label: Text('Não Programadas')),
          ];

    final viewOptions = [
      ('tabela', Icons.table_chart, 'Tabela'),
      ('cards', Icons.view_module, 'Cards'),
      ('mensal', Icons.calendar_view_month, 'Mês a Mês'),
      ('calendario', Icons.calendar_today, 'Calendário'),
      ('dashboard', Icons.dashboard, 'Dashboard'),
    ];

    return Scaffold(
      backgroundColor: colors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final availableHeight = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height;
          final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
          final usarPainelFlexivel = isCompact || textScale > 1.2;
          const painelFlex = 3;
          final conteudoFlex = availableHeight <= 700 ? 1 : 2;
          final maxAlturaPainel = (availableHeight * 0.45).clamp(160.0, 420.0);

          final painelFiltrosConteudo = SingleChildScrollView(
            key: const ValueKey('ordens_painel_filtros_scroll'),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: isMobile ? double.infinity : 230,
                  child: _buildPeriodoToleranciaFilterField(),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Status (Tarefa)',
                    _filtroStatusTarefa,
                    _statusTarefaDisponiveis,
                    (values) {
                      setState(() => _filtroStatusTarefa = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar status...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 220,
                  child: _buildMultiSelectFilterField(
                    'Local',
                    _filtroLocais,
                    _locaisDisponiveisFiltro,
                    (values) {
                      setState(() => _filtroLocais = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar local...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 160,
                  child: _buildMultiSelectFilterField(
                    'Sala',
                    _filtroSalas,
                    _salasDisponiveis,
                    (values) {
                      setState(() => _filtroSalas = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar sala...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 160,
                  child: _buildMultiSelectFilterField(
                    'Tipo',
                    _filtroTipos,
                    _tiposDisponiveisFiltro,
                    (values) {
                      setState(() => _filtroTipos = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar tipo...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 150,
                  child: _buildMultiSelectFilterField(
                    'Ordem',
                    _filtroOrdens,
                    _ordensDisponiveis,
                    (values) {
                      setState(() => _filtroOrdens = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar ordem...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 150,
                  child: _buildMultiSelectFilterField(
                    'GPM',
                    _filtroGPMs,
                    _gpmsDisponiveis,
                    (values) {
                      setState(() => _filtroGPMs = values);
                      _saveSavedFilters();
                      _atualizarOpcoesFiltros();
                    },
                    searchHint: 'Pesquisar GPM...',
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('ordens_limpar_filtros_button'),
                  onPressed: () {
                    setState(() {
                      _filtroStatusTarefa.clear();
                      _filtroLocais.clear();
                      _filtroSalas.clear();
                      _filtroTipos.clear();
                      _filtroOrdens.clear();
                      _filtroGPMs.clear();
                      _filtroAposTolerancia = false;
                      _filtroPeriodoTolerancia = null;
                      _filtroStatusSistema = null;
                      _paginaAtual = 0;
                    });
                    _saveSavedFilters();
                    _reaplicarFiltrosLocais();
                    _atualizarOpcoesFiltros();
                  },
                  icon: Icon(Icons.clear, size: 16, color: colors.textSecondary),
                  label: Text(
                    'Limpar filtros',
                    style: typography.labelMedium.copyWith(color: colors.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.borderSubtle),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                  ),
                ),
              ],
            ),
          );

          final painelFiltros = Container(
            key: const ValueKey('ordens_painel_filtros'),
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 8 : 16),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                bottom: BorderSide(color: colors.borderSubtle),
              ),
            ),
            child: usarPainelFlexivel
                ? painelFiltrosConteudo
                : ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxAlturaPainel),
                    child: painelFiltrosConteudo,
                  ),
          );

          return Column(
            children: [
              // Header com botões responsivos organizados em 3 grupos
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 8 : 14,
              vertical: isCompact ? 6 : 7,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
              ),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Grupo 1 — Situação dos registros
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!isCompact)
                      Text(
                        'Ordens',
                        style: typography.sectionTitle.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    SegmentedButton<String?>(
                      segments: tipoOrdemSegments,
                      selected: {_filtroTipoOrdem},
                      showSelectedIcon: false,
                      onSelectionChanged: (Set<String?> newSelection) {
                        setState(() {
                          _filtroTipoOrdem = newSelection.first;
                        });
                        _saveSavedFilters();
                        _reaplicarFiltrosLocais();
                      },
                      style: SapTableStyle.quickFilterSegmentedStyle(context),
                    ),
                    SegmentedButton<String?>(
                      segments: programacaoSegments,
                      selected: {_filtroProgramacao},
                      showSelectedIcon: false,
                      onSelectionChanged: (Set<String?> newSelection) {
                        setState(() {
                          _filtroProgramacao = newSelection.first;
                        });
                        _saveSavedFilters();
                        _reaplicarFiltrosLocais();
                      },
                      style: SapTableStyle.quickFilterSegmentedStyle(context),
                    ),
                    SapFiltroAposToleranciaChip(
                      chipKey: const ValueKey('ordens_filtro_apos_tolerancia'),
                      selected: _filtroAposTolerancia,
                      count: _contarOrdensAposTolerancia(),
                      compact: isCompact,
                      onTap: () {
                        setState(() {
                          _filtroAposTolerancia = !_filtroAposTolerancia;
                          _paginaAtual = 0;
                        });
                        _saveSavedFilters();
                        _reaplicarFiltrosLocais();
                      },
                    ),
                  ],
                ),
                // Grupo 2 — Modos de visualização
                if (!isCompact)
                  SegmentedButton<String>(
                    segments: viewOptions.map((opt) {
                      return ButtonSegment<String>(
                        value: opt.$1,
                        icon: Icon(opt.$2, size: 15),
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
                else
                  DropdownButtonHideUnderline(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: isMobile ? 210 : 260),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border.all(color: colors.borderSubtle),
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                        ),
                        child: DropdownButton<String>(
                          value: _modoVisualizacao,
                          isDense: true,
                          isExpanded: true,
                          icon: const Icon(Icons.arrow_drop_down),
                          dropdownColor: colors.surface,
                          items: viewOptions.map((opt) {
                            return DropdownMenuItem<String>(
                              value: opt.$1,
                              child: Row(
                                mainAxisSize: MainAxisSize.max,
                                children: [
                                  Icon(opt.$2, size: 18, color: colors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      opt.$3,
                                      style: typography.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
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
                    ),
                  ),
                // Botão de Gantt desabilitado temporariamente
                /*
                if (_modoVisualizacao == 'tabela')
                  IconButton(
                    tooltip: _exibirGantt ? 'Ocultar Gantt' : 'Exibir Gantt',
                    icon: Icon(_exibirGantt ? Icons.timeline : Icons.timeline_outlined, color: _exibirGantt ? colors.primary : colors.textSecondary),
                    style: IconButton.styleFrom(
                      backgroundColor: _exibirGantt ? colors.primary.withValues(alpha: 0.12) : colors.surface,
                      side: BorderSide(color: colors.borderSubtle, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _exibirGantt = !_exibirGantt;
                      });
                    },
                  ),
                */
                // Grupo 3 — Comandos (sempre juntos ao quebrar linha)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                // Botão Atualizar
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _paginaAtual = 0;
                      _roboSyncRefreshSeq++;
                    });
                    _loadOrdens();
                    _loadTodasOrdensParaEstatisticas();
                  },
                  icon: const Icon(Icons.refresh, size: 15),
                  label: isCompact ? const SizedBox.shrink() : const Text('Atualizar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SapTableStyle.toolbarAccent(context),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: Size(isCompact ? 34 : 0, 32),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10,
                      vertical: 5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Botão de filtros na barra
                Tooltip(
                  message: 'Filtros',
                  child: OutlinedButton.icon(
                    key: const ValueKey('ordens_filtros_button'),
                    icon: Icon(
                      Icons.filter_list,
                      size: 15,
                      color: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                          ? SapTableStyle.toolbarAccent(context)
                          : colors.textPrimary,
                    ),
                    label: isCompact
                        ? (_totalFiltrosAtivos() > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: SapTableStyle.toolbarAccent(context),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${_totalFiltrosAtivos()}',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              )
                            : const SizedBox.shrink())
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Filtros',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                                      ? (Theme.of(context).brightness == Brightness.dark ? Colors.white : SapTableStyle.toolbarAccent(context))
                                      : colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (_totalFiltrosAtivos() > 0) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: SapTableStyle.toolbarAccent(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${_totalFiltrosAtivos()}',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ],
                          ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                          ? SapTableStyle.toolbarAccent(context).withValues(alpha: 0.10)
                          : colors.surface,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(
                        color: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                            ? SapTableStyle.toolbarAccent(context)
                            : SapTableStyle.enabledBorderColor(context),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                      minimumSize: Size(isCompact ? 34 : 0, 32),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 10,
                        vertical: 5,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _filtrosExpandidos = !_filtrosExpandidos;
                      });
                      _saveSavedFilters();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                // Botão Exportar (Excel / CSV)
                OutlinedButton.icon(
                  icon: Icon(Icons.file_download_outlined, size: 15, color: SapTableStyle.linkColor(context)),
                  label: isCompact
                      ? const SizedBox.shrink()
                      : Text(
                          'Exportar',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.white : SapTableStyle.toolbarAccent(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    minimumSize: Size(isCompact ? 34 : 0, 32),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10,
                      vertical: 5,
                    ),
                  ),
                  onPressed: _exportarOrdens,
                ),
                  ],
                ),
                if (_ordensSelecionadas.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                      border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 16, color: colors.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${_ordensSelecionadas.length} selecionada${_ordensSelecionadas.length > 1 ? 's' : ''}',
                          style: typography.labelMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () {
                            setState(() {
                              _ordensSelecionadas.clear();
                            });
                          },
                          child: Icon(Icons.close, size: 16, color: colors.primary),
                        ),
                      ],
                    ),
                  ),
                  if (_contarOrdensSelecionadasVinculadas() > 0) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      key: const ValueKey('ordens_lote_desvincular_btn'),
                      onPressed: _desvinculandoOrdens
                          ? null
                          : _desvincularOrdensSelecionadasEmLote,
                      icon: const Icon(Icons.link_off, size: 14),
                      label: Text(
                        'Desvincular (${_contarOrdensSelecionadasVinculadas()})',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: const Size(0, 28),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          if (_filtrosExpandidos)
            usarPainelFlexivel
                ? Flexible(
                    flex: painelFlex,
                    fit: FlexFit.loose,
                    child: painelFiltros,
                  )
                : painelFiltros,

          // Barra de contexto unificada (ADD-03) com seletor de linhas e paginação rápida
          if (_modoVisualizacao == 'mensal')
            _buildMensalContextBar(context)
          else if (_modoVisualizacao != 'dashboard')
            SapTableStyle.contextBar(
              context,
              entityLabel: 'ordens',
              singularEntityLabel: 'ordem',
              totalCount: _totalOrdens,
              pageCount: _ordens.length,
              currentPage: _paginaAtual + 1,
              totalPages: SapTableStyle.calculateTotalPages(_totalOrdens, _itensPorPagina),
              rowsPerPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
                  ? _itensPorPagina
                  : null,
              onRowsPerPageChanged: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
                  ? _alterarItensPorPagina
                  : null,
              rowsPerPageKey: const ValueKey('ordens_rows_per_page_dropdown'),
              onPreviousPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
                      _totalOrdens > _itensPorPagina &&
                      _paginaAtual > 0
                  ? () => _irParaPagina(_paginaAtual - 1)
                  : null,
              onNextPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
                      _totalOrdens > _itensPorPagina &&
                      (_paginaAtual + 1) * _itensPorPagina < _totalOrdens
                  ? () => _irParaPagina(_paginaAtual + 1)
                  : null,
              showPaginationControls:
                  !(isClaro && isMobile && temRodapePaginacao),
              extraLeading: [
                SapRoboSyncBadge(
                  tabela: SapRoboTabela.ordens,
                  refreshTrigger: _roboSyncRefreshSeq,
                ),
                if (!_filtrosExpandidos && _filtroPeriodoTolerancia != null)
                  _buildPeriodoToleranciaAtivoBadge(),
              ],
            )
          else if (_modoVisualizacao == 'dashboard')
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SapRoboSyncBadge(
                      tabela: SapRoboTabela.ordens,
                      refreshTrigger: _roboSyncRefreshSeq,
                      outerPadding: EdgeInsets.zero,
                    ),
                    if (_filtroPeriodoTolerancia != null)
                      _buildPeriodoToleranciaAtivoBadge(),
                    if (_filtroLocais.isNotEmpty)
                      _buildDashboardRemovivelChip(
                        chipKey: const ValueKey('ordens_dashboard_chip_local'),
                        label: _filtroLocais.length == 1
                            ? 'Local: ${_filtroLocais.first}'
                            : 'Locais (${_filtroLocais.length})',
                        onClear: () {
                          setState(() {
                            _filtroLocais.clear();
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          _reaplicarFiltrosLocais();
                        },
                      ),
                    if (_filtroTipos.isNotEmpty)
                      _buildDashboardRemovivelChip(
                        chipKey: const ValueKey('ordens_dashboard_chip_tipo'),
                        label: _filtroTipos.length == 1
                            ? 'Tipo: ${_filtroTipos.first}'
                            : 'Tipos (${_filtroTipos.length})',
                        onClear: () {
                          setState(() {
                            _filtroTipos.clear();
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          _reaplicarFiltrosLocais();
                        },
                      ),
                    if (_filtroGPMs.isNotEmpty)
                      _buildDashboardRemovivelChip(
                        chipKey: const ValueKey('ordens_dashboard_chip_gpm'),
                        label: _filtroGPMs.length == 1
                            ? 'GPM: ${_filtroGPMs.first}'
                            : 'GPMs (${_filtroGPMs.length})',
                        onClear: () {
                          setState(() {
                            _filtroGPMs.clear();
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          _reaplicarFiltrosLocais();
                        },
                      ),
                    if (_filtroStatusSistema != null &&
                        _filtroStatusSistema!.trim().isNotEmpty)
                      _buildDashboardRemovivelChip(
                        chipKey: const ValueKey('ordens_dashboard_chip_status'),
                        label: 'Status: ${_filtroStatusSistema!.trim()}',
                        onClear: () => _toggleFiltroStatusSistemaDashboard(
                          _filtroStatusSistema!,
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // Lista de ordens (Cards, Tabela, Calendário ou Dashboard)
          Expanded(
            flex: (_filtrosExpandidos && usarPainelFlexivel) ? conteudoFlex : 1,
            child: (() {
              final loading = _isLoading;
              if (loading) {
                return const Center(child: TFLoading(message: 'Carregando ordens...'));
              }
              if (_modoVisualizacao == 'dashboard') {
                return OrdemDashboardView(
                  key: ValueKey('dashboard_${_todasOrdens.length}_${_filtroTipoOrdem}_${_filtroProgramacao}_${_filtroAposTolerancia}_${_filtroStatusTarefa.length}_${_ordensProgramadasIds.length}_${_filtroLocais.length}_${_filtroSalas.length}_${_filtroTipos.length}_${_filtroOrdens.length}_${_filtroGPMs.length}_${_filtroStatusSistema}_${_filtroPeriodoTolerancia?.start.toIso8601String()}_${_filtroPeriodoTolerancia?.end.toIso8601String()}_$_searchQuery'),
                  ordens: _todasOrdens,
                  ordensProgramadasIds: _ordensProgramadasIds,
                  clock: widget.clock,
                  activeMonthFilter: _filtroPeriodoTolerancia,
                  onFilterMonth: _toggleFiltroMesToleranciaDashboard,
                  onFilterLocal: (local) =>
                      _toggleFiltroSetDashboard(_filtroLocais, local),
                  onFilterTipo: (tipo) =>
                      _toggleFiltroSetDashboard(_filtroTipos, tipo),
                  onFilterStatusSistema: _toggleFiltroStatusSistemaDashboard,
                  onFilterGpm: (gpm) =>
                      _toggleFiltroSetDashboard(_filtroGPMs, gpm),
                );
              }
              if (_ordens.isEmpty) {
                return Center(
                  child: SingleChildScrollView(
                    child: TFEmptyState(
                    icon: Icons.search_off,
                    title: 'Nenhuma ordem encontrada',
                    description: _totalFiltrosAtivos() > 0
                        ? 'Não há ordens correspondentes aos filtros aplicados.'
                        : 'Não há ordens cadastradas.',
                    action: _totalFiltrosAtivos() > 0
                        ? OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _filtroStatusTarefa.clear();
                                _filtroLocais.clear();
                                _filtroSalas.clear();
                                _filtroTipos.clear();
                                _filtroOrdens.clear();
                                _filtroGPMs.clear();
                                _filtroPeriodoTolerancia = null;
                                _filtroStatusSistema = null;
                                _filtroTipoOrdem = 'abertas';
                                _filtroProgramacao = null;
                                _filtroAposTolerancia = false;
                                _paginaAtual = 0;
                              });
                              _saveSavedFilters();
                              if (_usaListaEmMemoria || _todasOrdensOriginais.isNotEmpty) {
                                _reaplicarFiltrosLocais();
                              } else {
                                _loadOrdens();
                                _loadTodasOrdensParaEstatisticas();
                              }
                            },
                            child: const Text('Limpar Filtros'),
                          )
                        : null,
                    ),
                  ),
                );
              }
              if (_modoVisualizacao == 'mensal') {
                return OrdemVisaoMensalView(
                  ordens: _todasOrdens,
                  ordensProgramadasInfo: _ordensProgramadasInfo,
                  canEdit: _canEditTasks,
                  selectedOrdemIds: _ordensSelecionadas,
                  onToggleOrdemSelection: (ordemId, selected) {
                    setState(() {
                      if (selected) {
                        _ordensSelecionadas.add(ordemId);
                      } else {
                        _ordensSelecionadas.remove(ordemId);
                      }
                    });
                  },
                  onToggleAllSelection: (ordemIds, selected) {
                    setState(() {
                      if (selected) {
                        _ordensSelecionadas.addAll(ordemIds);
                      } else {
                        _ordensSelecionadas.removeAll(ordemIds);
                      }
                    });
                  },
                  onOrdemTap: (ordem) => _mostrarDetalhesOrdem(ordem),
                  onCriarTarefa: _criarTarefaDaOrdem,
                  onVincularTarefa: _vincularOrdensSelecionadas,
                  onVisualizarTarefa: (taskId) => _navegarParaTarefa(taskId),
                  onEditarTarefa: _canEditTasks ? _editarTarefaPorId : null,
                );
              }
              return _modoVisualizacao == 'calendario'
                  ? OrdemCalendarView(
                      mesInicial:
                          _filtroPeriodoTolerancia?.start ?? widget.mesReferenciaProgramacao,
                      ordens: _todasOrdens,
                      onOrdemTap: (ordem) => _mostrarDetalhesOrdem(ordem),
                    )
                  : _modoVisualizacao == 'tabela'
                      ? (_exibirGantt ? _buildSplitTabelaGanttView() : _buildTabelaView())
                      : ListView.builder(
                          itemCount: _ordens.length,
                          itemBuilder: (context, index) {
                            final ordem = _ordens[index];
                            return _buildOrdemCard(ordem);
                          },
                        );
            })(),
          ),

          // Paginação inferior compacta (mín. 36px)
          if (temRodapePaginacao)
            SapTableStyle.compactPaginationBar(
              context,
              currentPage: _paginaAtual + 1,
              totalPages: SapTableStyle.calculateTotalPages(_totalOrdens, _itensPorPagina),
              onPrevious: _paginaAtual > 0
                  ? () => _irParaPagina(_paginaAtual - 1)
                  : null,
              onNext: (_paginaAtual + 1) * _itensPorPagina < _totalOrdens
                  ? () => _irParaPagina(_paginaAtual + 1)
                  : null,
            ),
            ],
          );
        },
      ),
    );
  }

  // Criar tarefa a partir de uma ordem
  Future<void> _criarTarefaDaOrdem(Ordem ordem) async {
    try {
      if (!await _ensureCanEditTasks()) return;
      
      // Verificar se há ordens selecionadas
      final fonteOrdens = _todasOrdens.isNotEmpty ? _todasOrdens : _ordens;
      final ordensParaVincular = _ordensSelecionadas.isNotEmpty
          ? fonteOrdens.where((o) => _ordensSelecionadas.contains(o.id)).toList()
          : [ordem];
      
      // Se há múltiplas ordens selecionadas, usar a primeira para pré-preencher o formulário
      final ordemPrincipal = ordensParaVincular.first;
      
      // Calcular datas padrão baseado na primeira ordem
      final dataInicio = ordemPrincipal.inicioBase ?? DateTime.now();
      final dataFim = ordemPrincipal.fimBase ?? dataInicio.add(const Duration(days: 1));
      
      // Mostrar formulário de criação de tarefa pré-preenchido com dados da ordem principal
      final taskCriada = await showDialog<Task>(
        context: context,
        builder: (context) => TaskFormDialog(
          startDate: dataInicio,
          endDate: dataFim,
          ordem: ordemPrincipal,
        ),
      );
      
      if (taskCriada != null) {
        // Mostrar diálogo de progresso se houver múltiplas ordens
        final progressDialogContext = context;
        StateSetter? setDialogState;
        int ordensProcessadas = 0;
        String statusAtual = 'Criando tarefa...';
        
        if (ordensParaVincular.length > 1) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) {
              return StatefulBuilder(
                builder: (context, setState) {
                  setDialogState = setState;
                  return AlertDialog(
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 20),
                        Text(
                          'Criando tarefa e vinculando ${ordensParaVincular.length} ordens...',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Tarefa: ${taskCriada.tarefa}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 20),
                        LinearProgressIndicator(
                          value: ordensParaVincular.isNotEmpty 
                              ? ordensProcessadas / (ordensParaVincular.length + 1) // +1 para a criação da tarefa
                              : 0.0,
                          backgroundColor: Colors.grey[300],
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          statusAtual,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        }
        
        final taskService = TaskService();
        try {
          // Atualizar progresso: criando tarefa
          if (ordensParaVincular.length > 1 && setDialogState != null) {
            statusAtual = 'Criando tarefa...';
            setDialogState!(() {});
          }
          
          final createdTask = await taskService.createTask(taskCriada);
          ordensProcessadas++;
          
          // Atualizar progresso: tarefa criada, iniciando vinculação
          if (ordensParaVincular.length > 1 && setDialogState != null) {
            statusAtual = 'Vinculando ordens...';
            setDialogState!(() {});
          }
          
          // Vincular todas as ordens selecionadas em lote (chunks de 100)
          int vinculadasComSucesso = 0;
          int vinculadasComErro = 0;

          final resBatch = await _service.vincularOrdensATarefaBatch(
            taskId: createdTask.id,
            ordens: ordensParaVincular,
            onProgress: (proc, total) {
              ordensProcessadas = 1 + proc;
              if (ordensParaVincular.length > 1 && mounted && setDialogState != null) {
                statusAtual = 'Vinculando ordens... ($ordensProcessadas/${ordensParaVincular.length + 1})';
                setDialogState!(() {});
              }
            },
          );
          vinculadasComSucesso = resBatch.vinculadas;
          vinculadasComErro = resBatch.erros;
          
          // Fechar diálogo de progresso se foi aberto
          if (ordensParaVincular.length > 1 && mounted) {
            Navigator.of(progressDialogContext, rootNavigator: true).pop();
          }
          
          // Recarregar ordens programadas para atualizar a visualização
          await _loadOrdensProgramadas();
          
          // Limpar seleção
          if (mounted) {
            setState(() {
              _ordensSelecionadas.clear();
            });
          }
          
          if (mounted) {
            final scaffoldMessenger = ScaffoldMessenger.of(context);
            if (vinculadasComErro == 0) {
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    vinculadasComSucesso == 1
                        ? 'Tarefa criada e vinculada à ordem ${ordemPrincipal.ordem} com sucesso!'
                        : 'Tarefa criada e $vinculadasComSucesso ordens vinculadas com sucesso!',
                  ),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 3),
                ),
              );
            } else {
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Tarefa criada. $vinculadasComSucesso ordem(s) vinculada(s) com sucesso. $vinculadasComErro erro(s).',
                  ),
                  backgroundColor: Colors.orange,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          }
        } catch (e) {
          // Fechar diálogo de progresso se foi aberto
          if (ordensParaVincular.length > 1 && mounted) {
            Navigator.of(progressDialogContext, rootNavigator: true).pop();
          }
          
          print('⚠️ Erro ao criar/vincular tarefa: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao criar tarefa ou vincular ordem: $e'),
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

  // Vincular ordens selecionadas (ou apenas a ordem clicada)
  Future<void> _vincularOrdensSelecionadas(Ordem ordem) async {
    // Se há ordens selecionadas, vincular todas elas
    if (_ordensSelecionadas.isNotEmpty) {
      await _vincularMultiplasOrdens(_ordensSelecionadas.toList());
    } else {
      // Se não há seleção, vincular apenas a ordem clicada
      await _vincularOrdemATarefaExistente(ordem);
    }
  }

  // Vincular múltiplas ordens a uma tarefa
  Future<void> _vincularMultiplasOrdens(List<String> ordemIds) async {
    if (!mounted || ordemIds.isEmpty) {
      return;
    }

    // Verificar se alguma ordem já está sendo vinculada
    final ordensEmProcessamento = ordemIds.where((id) => _ordensVinculando.contains(id)).toList();
    if (ordensEmProcessamento.isNotEmpty) {
      return;
    }

    // Marcar todas como processando
    setState(() {
      for (final id in ordemIds) {
        _ordensVinculando.add(id);
      }
    });

    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      // Buscar as ordens selecionadas
      final fonteOrdens = _todasOrdens.isNotEmpty ? _todasOrdens : _ordens;
      final ordensSelecionadas = fonteOrdens.where((o) => ordemIds.contains(o.id)).toList();
      if (ordensSelecionadas.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            const SnackBar(
              content: Text('Nenhuma ordem selecionada encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final tarefaSelecionada = await _selecionarTarefaParaOrdens(
        ordensSelecionadas,
        title:
            'Vincular ${ordemIds.length} Ordem${ordemIds.length > 1 ? 's' : ''} a Tarefa',
      );

      if (tarefaSelecionada != null && mounted) {
        // Mostrar diálogo de progresso com StatefulBuilder para atualização dinâmica
        int ordensProcessadas = 0;
        final progressDialogContext = context;
        StateSetter? setDialogState;
        
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) {
            return StatefulBuilder(
              builder: (context, setState) {
                setDialogState = setState;
                return AlertDialog(
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                      Text(
                        'Vinculando ${ordensSelecionadas.length} ordem${ordensSelecionadas.length > 1 ? 's' : ''}...',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tarefa: ${tarefaSelecionada.tarefa}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 20),
                      LinearProgressIndicator(
                        value: ordensSelecionadas.isNotEmpty ? ordensProcessadas / ordensSelecionadas.length : 0.0,
                        backgroundColor: Colors.grey[300],
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$ordensProcessadas de ${ordensSelecionadas.length} vinculada${ordensSelecionadas.length > 1 ? 's' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );

        // Vincular todas as ordens selecionadas em lote (chunks de 100)
        final resBatch = await _service.vincularOrdensATarefaBatch(
          taskId: tarefaSelecionada.id,
          ordens: ordensSelecionadas,
          onProgress: (proc, total) {
            ordensProcessadas = proc;
            if (mounted && setDialogState != null) {
              setDialogState!(() {});
            }
          },
        );
        final vinculadasComSucesso = resBatch.vinculadas;
        final vinculadasComErro = resBatch.erros;

        // Fechar diálogo de progresso
        if (mounted) {
          Navigator.of(progressDialogContext, rootNavigator: true).pop();
        }

        // Recarregar ordens programadas
        await _loadOrdensProgramadas();

        // Limpar seleção
        setState(() {
          _ordensSelecionadas.clear();
        });

        if (mounted) {
          if (vinculadasComErro == 0) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(
                  vinculadasComSucesso == 1
                      ? 'Ordem vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!'
                      : '$vinculadasComSucesso ordens vinculadas à tarefa "${tarefaSelecionada.tarefa}" com sucesso!',
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          } else {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(
                  '$vinculadasComSucesso ordem(s) vinculada(s) com sucesso. $vinculadasComErro erro(s).',
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      }
    } catch (e) {
      print('❌ Erro ao vincular múltiplas ordens: $e');
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao vincular ordens: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      // Remover do conjunto de processamento
      if (mounted) {
        setState(() {
          for (final id in ordemIds) {
            _ordensVinculando.remove(id);
          }
        });
      }
    }
  }

  Future<Task?> _selecionarTarefaParaOrdens(
    List<Ordem> ordens, {
    required String title,
  }) {
    final local = ordens.first.local;
    final filtrarLocal = local != null && local.isNotEmpty;
    final ordemIds = ordens.map((ordem) => ordem.id).toList();

    return TaskSelectionDialog.openWithLoading(
      context,
      title: title,
      emptyMessage: filtrarLocal
          ? 'Não há tarefas disponíveis do mesmo local ($local) para vincular.'
          : 'Não há tarefas disponíveis para vincular.',
      loadTasks: () async {
        final resultados = await Future.wait([
          TaskService().getTasksForSelection(),
          _service.getTarefasPorOrdens(ordemIds),
        ]);
        final tarefas = resultados[0] as List<Task>;
        final vinculadas = resultados[1] as Set<String>;

        return tarefas.where((tarefa) {
          return !vinculadas.contains(tarefa.id) &&
              (!filtrarLocal || tarefa.locais.contains(local));
        }).toList();
      },
    );
  }

  // Vincular ordem a uma tarefa existente
  Future<void> _vincularOrdemATarefaExistente(Ordem ordem) async {
    if (!mounted || _ordensVinculando.contains(ordem.id)) {
      return;
    }
    
    // Marcar como processando
    setState(() {
      _ordensVinculando.add(ordem.id);
    });
    
    // Capturar o contexto antes de operações assíncronas
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    
    try {
      final tarefaSelecionada = await _selecionarTarefaParaOrdens(
        [ordem],
        title: 'Vincular Ordem a Tarefa',
      );

      if (tarefaSelecionada != null && mounted) {
        try {
          await _service.vincularOrdemATarefa(tarefaSelecionada.id, ordem.id);
          await _loadOrdensProgramadas();
          
          if (mounted) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text('Ordem ${ordem.ordem} vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular ordem: $e'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao buscar tarefas: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      // Remover do conjunto de processamento
      if (mounted) {
        setState(() {
          _ordensVinculando.remove(ordem.id);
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
            onEdit: _canEditTasks ? (t) => _editarTarefaPorId(t.id) : null,
            onUpdated: (updatedTask) {
              _loadOrdensProgramadas();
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

  Future<void> _editarTarefaPorId(String taskId) async {
    if (!_canEditTasks) return;
    try {
      final taskService = TaskService();
      final task = await taskService.getTaskById(taskId);
      if (task == null || !mounted) return;

      final updated = await showDialog<Task>(
        context: context,
        builder: (context) => TaskFormDialog(
          task: task,
          startDate: task.dataInicio,
          endDate: task.dataFim,
        ),
      );
      if (updated != null) {
        await taskService.updateTask(updated.id, updated);
        if (mounted) {
          await _loadOrdensProgramadas();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao editar tarefa: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Mostrar todas as vinculações de uma ordem
  void _mostrarTodasVinculacoes(Ordem ordem, List<Map<String, dynamic>> vinculacoes) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tarefas vinculadas à ordem ${ordem.ordem}'),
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
              final inicioItem = SapToleranciaRegras.parseData(tarefa['data_inicio']);
              final fimItem = SapToleranciaRegras.parseData(tarefa['data_fim']);
              final foraTolItem = SapToleranciaRegras.ordemComFimForaTolerancia(
                ordem,
                fimItem,
              );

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
                      if (inicioItem != null && fimItem != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Período: ${_formatDate(inicioItem)} - ${_formatDate(fimItem)}',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ),
                      if (foraTolItem &&
                          ordem.tolerancia != null &&
                          fimItem != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ForaToleranciaBadge(
                              tolerancia: ordem.tolerancia!,
                              fimTarefa: fimItem,
                            ),
                          ),
                        ),
                      if (vinculadoEm != null)
                        Text(
                          'Vinculado em: ${vinculadoEm.day}/${vinculadoEm.month}/${vinculadoEm.year}',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Desvincular tarefa',
                        icon: Icon(
                          Icons.link_off,
                          size: 18,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: _desvinculandoOrdens
                            ? null
                            : () {
                                Navigator.pop(context);
                                _desvincularVinculoOrdemEspecifico(ordem, tarefa);
                              },
                      ),
                      const Icon(Icons.arrow_forward_ios, size: 16),
                    ],
                  ),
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

  bool _ordemEstaAposTolerancia(Ordem ordem) {
    return SapToleranciaRegras.maiorFimAposTolerancia(
          _ordensProgramadasInfo[ordem.id],
          ordem.tolerancia,
          statusSistema: ordem.statusSistema,
        ) !=
        null;
  }

  int _contarOrdensAposTolerancia() {
    final base = _todasOrdensOriginais.isNotEmpty
        ? _todasOrdensOriginais
        : _ordensOriginais;
    return _aplicarFiltrosLocais(base, ignorarAposTolerancia: true)
        .where(_ordemEstaAposTolerancia)
        .length;
  }

  bool _vinculoOrdemEstaAposTolerancia(
    Ordem ordem,
    Map<String, dynamic> vinculacao,
  ) {
    final tarefa = vinculacao['tarefa'] as Map<String, dynamic>?;
    final fim = SapToleranciaRegras.parseData(tarefa?['data_fim']);
    return SapToleranciaRegras.ordemComFimForaTolerancia(ordem, fim);
  }

  int _contarOrdensSelecionadasVinculadas() {
    if (_ordensSelecionadas.isEmpty) return 0;
    return _ordensSelecionadas.where((id) {
      final list = _ordensProgramadasInfo[id];
      return list != null && list.isNotEmpty;
    }).length;
  }

  Future<void> _desvincularOrdemIndividual(Ordem ordem) async {
    final vinculos = _ordensProgramadasInfo[ordem.id];
    if (vinculos == null || vinculos.isEmpty) return;
    final colors = context.tfColors;

    if (vinculos.length == 1) {
      final tarefa = vinculos.first['tarefa'] as Map<String, dynamic>?;
      final taskId = tarefa?['id']?.toString();
      if (taskId == null || taskId.isEmpty) return;
      final nomeTarefa = tarefa?['tarefa']?.toString() ?? 'Tarefa vinculada';
      final foraTol = _vinculoOrdemEstaAposTolerancia(ordem, vinculos.first);

      final confirmar = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('Desvincular Ordem ${ordem.ordem}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tarefa: $nomeTarefa'),
              if (foraTol) ...[
                const SizedBox(height: 8),
                const Text(
                  'Esta tarefa está programada após a data de tolerância.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Ao desvincular a ordem da tarefa, eventuais notas vinculadas com o mesmo número de ordem também serão desvinculadas dessa tarefa.',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(dlgCtx, true),
              icon: const Icon(Icons.link_off, size: 16),
              label: const Text('Desvincular'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.danger,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );

      if (confirmar == true) {
        await _executarDesvinculacaoOrdens([
          (ordemId: ordem.id, ordemNumero: ordem.ordem, taskId: taskId),
        ]);
      }
      return;
    }

    final foraTolIds = <String>{};
    final todosIds = <String>[];
    for (final v in vinculos) {
      final t = v['tarefa'] as Map<String, dynamic>?;
      final id = t?['id']?.toString();
      if (id == null || id.isEmpty) continue;
      todosIds.add(id);
      if (_vinculoOrdemEstaAposTolerancia(ordem, v)) {
        foraTolIds.add(id);
      }
    }
    if (todosIds.isEmpty) return;
    final selecionados = foraTolIds.isNotEmpty
        ? Set<String>.from(foraTolIds)
        : Set<String>.from(todosIds);

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          title: Text('Desvincular Ordem ${ordem.ordem}'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Selecione as tarefas para desvincular:'),
                  const SizedBox(height: 8),
                  ...vinculos.map((v) {
                    final t = v['tarefa'] as Map<String, dynamic>?;
                    final tId = t?['id']?.toString();
                    if (tId == null || tId.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    final fora = _vinculoOrdemEstaAposTolerancia(ordem, v);
                    final nome = t?['tarefa']?.toString() ?? '-';
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selecionados.contains(tId),
                      onChanged: (checked) {
                        setDlgState(() {
                          if (checked == true) {
                            selecionados.add(tId);
                          } else {
                            selecionados.remove(tId);
                          }
                        });
                      },
                      title: Text(nome),
                      subtitle: fora
                          ? Text(
                              'Após tolerância',
                              style: TextStyle(
                                color: colors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: selecionados.isEmpty
                  ? null
                  : () => Navigator.pop(dlgCtx, true),
              icon: const Icon(Icons.link_off, size: 16),
              label: Text('Desvincular (${selecionados.length})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.danger,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmar == true && selecionados.isNotEmpty) {
      await _executarDesvinculacaoOrdens([
        for (final tId in selecionados)
          (ordemId: ordem.id, ordemNumero: ordem.ordem, taskId: tId),
      ]);
    }
  }

  Future<void> _desvincularVinculoOrdemEspecifico(
    Ordem ordem,
    Map<String, dynamic> tarefa,
  ) async {
    final taskId = tarefa['id']?.toString();
    if (taskId == null || taskId.isEmpty) return;
    final nomeTarefa = tarefa['tarefa']?.toString() ?? 'Tarefa vinculada';
    final colors = context.tfColors;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Desvincular Ordem ${ordem.ordem}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Remover o vínculo com a tarefa "$nomeTarefa"?'),
            const SizedBox(height: 8),
            Text(
              'Eventuais notas da mesma ordem vinculadas a essa tarefa também serão desvinculadas.',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dlgCtx, true),
            icon: const Icon(Icons.link_off, size: 16),
            label: const Text('Desvincular'),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _executarDesvinculacaoOrdens([
        (ordemId: ordem.id, ordemNumero: ordem.ordem, taskId: taskId),
      ]);
    }
  }

  Future<void> _desvincularOrdensSelecionadasEmLote() async {
    if (_desvinculandoOrdens) return;
    final baseOrdens = <String, Ordem>{
      for (final o in _ordens) o.id: o,
      for (final o in _todasOrdensOriginais) o.id: o,
      for (final o in _ordensOriginais) o.id: o,
    };

    final todosPares = <({String ordemId, String ordemNumero, String taskId})>[];
    final paresAposTol = <({String ordemId, String ordemNumero, String taskId})>[];
    final seen = <String>{};

    for (final ordemId in _ordensSelecionadas) {
      final ordem = baseOrdens[ordemId];
      final vinculos = _ordensProgramadasInfo[ordemId];
      if (ordem == null || vinculos == null || vinculos.isEmpty) continue;
      for (final v in vinculos) {
        final t = v['tarefa'] as Map<String, dynamic>?;
        final taskId = t?['id']?.toString();
        if (taskId == null || taskId.isEmpty) continue;
        final pairKey = '$ordemId::$taskId';
        if (!seen.add(pairKey)) continue;
        final par = (ordemId: ordemId, ordemNumero: ordem.ordem, taskId: taskId);
        todosPares.add(par);
        if (_vinculoOrdemEstaAposTolerancia(ordem, v)) {
          paresAposTol.add(par);
        }
      }
    }

    if (todosPares.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Nenhuma ordem selecionada possui tarefas vinculadas.'),
            ),
          );
      }
      return;
    }

    final haMisto = paresAposTol.isNotEmpty && paresAposTol.length < todosPares.length;
    bool somenteAposTolerancia =
        haMisto && (_filtroAposTolerancia || paresAposTol.isNotEmpty);

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) {
          final alvo = somenteAposTolerancia ? paresAposTol : todosPares;
          final ordensAfetadas = alvo.map((p) => p.ordemId).toSet().length;
          return AlertDialog(
            title: const Text('Desvincular ordens selecionadas?'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Serão removidos ${alvo.length} vínculo(s) em $ordensAfetadas ordem(ns).',
                  ),
                  if (haMisto) ...[
                    const SizedBox(height: 12),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Somente vínculos após a tolerância'),
                      subtitle: Text(
                        '${paresAposTol.length} após tolerância / ${todosPares.length} no total',
                      ),
                      value: somenteAposTolerancia,
                      onChanged: (v) =>
                          setDlgState(() => somenteAposTolerancia = v),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Ao desvincular cada ordem, eventuais notas correspondentes vinculadas à mesma tarefa também serão desvinculadas.',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.tfColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(dlgCtx, true),
                icon: const Icon(Icons.link_off, size: 16),
                label: Text('Desvincular (${alvo.length})'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tfColors.danger,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmar == true) {
      final alvo = somenteAposTolerancia ? paresAposTol : todosPares;
      await _executarDesvinculacaoOrdens(alvo);
    }
  }

  Future<void> _executarDesvinculacaoOrdens(
    List<({String ordemId, String ordemNumero, String taskId})> pares,
  ) async {
    if (pares.isEmpty || _desvinculandoOrdens) return;
    if (mounted) {
      setState(() => _desvinculandoOrdens = true);
    } else {
      _desvinculandoOrdens = true;
    }

    int sucessos = 0;
    int falhas = 0;
    final paresRemovidos = <({String ordemId, String taskId})>[];

    try {
      final chamarServico = !_usaListaEmMemoria || widget.ordemService != null;
      if (chamarServico && pares.length > 2 && widget.ordemService == null) {
        final lote = await _service.desvincularOrdensEmLote(pares);
        sucessos = lote.sucessos;
        falhas = lote.falhas;
        paresRemovidos.addAll(lote.removidos);
      } else {
        for (final par in pares) {
          try {
            if (chamarServico) {
              await _service.desvincularOrdemDeTarefa(par.taskId, par.ordemId);
            }
            sucessos++;
            paresRemovidos.add((ordemId: par.ordemId, taskId: par.taskId));
          } catch (e) {
            falhas++;
            debugPrint('Erro ao desvincular ordem ${par.ordemNumero}: $e');
          }
        }
      }

      if (mounted && paresRemovidos.isNotEmpty) {
        setState(() {
          for (final item in paresRemovidos) {
            final lista = _ordensProgramadasInfo[item.ordemId];
            if (lista == null) continue;
            lista.removeWhere((v) {
              final t = v['tarefa'] as Map<String, dynamic>?;
              final tId = v['task_id']?.toString() ?? t?['id']?.toString();
              return tId == item.taskId;
            });
            if (lista.isEmpty) {
              _ordensProgramadasInfo.remove(item.ordemId);
              _ordensProgramadasIds.remove(item.ordemId);
              _ordensSelecionadas.remove(item.ordemId);
            } else if (_filtroAposTolerancia) {
              _ordensSelecionadas.remove(item.ordemId);
            }
          }
        });

        _reaplicarFiltrosLocais();
        if (!_usaListaEmMemoria) {
          await _loadOrdensProgramadas();
          if (mounted) {
            _reaplicarFiltrosLocais();
          }
        }
      }

      if (mounted) {
        final String msg;
        if (sucessos > 0 && falhas == 0) {
          msg = '$sucessos vínculo(s) removido(s) com sucesso!';
        } else if (sucessos > 0) {
          msg =
              '$sucessos vínculo(s) removido(s); $falhas não puderam ser desvinculados.';
        } else {
          msg = 'Não foi possível desvincular os itens selecionados. Tente novamente.';
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor:
                  falhas == 0 ? context.tfColors.success : context.tfColors.danger,
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _desvinculandoOrdens = false);
      } else {
        _desvinculandoOrdens = false;
      }
    }
  }

  Widget _buildOrdemCard(Ordem ordem) {
    final isProgramada = _ordensProgramadasIds.contains(ordem.id);
    final programadasList = isProgramada ? _ordensProgramadasInfo[ordem.id] : null;
    final isVinculando = _ordensVinculando.contains(ordem.id);

    return OrdemCardVisual(
      ordem: ordem,
      isProgramada: isProgramada,
      programadasList: programadasList,
      isVinculando: isVinculando,
      taskStatusColorResolver: _getTaskStatusColor,
      systemStatusSeverityResolver: _getSystemStatusSeverity,
      taskStatusSeverityResolver: _getTaskStatusSeverity,
      formatDate: _formatDate,
      onCopyOrdem: () => _copiarOrdem(ordem.ordem),
      onCriarTarefa: _canEditTasks ? () => _criarTarefaDaOrdem(ordem) : null,
      onVincularTarefa:
          isVinculando ? null : () => _vincularOrdemATarefaExistente(ordem),
      onDesvincularTarefa: (!_desvinculandoOrdens &&
              isProgramada &&
              programadasList != null &&
              programadasList.isNotEmpty)
          ? () => _desvincularOrdemIndividual(ordem)
          : null,
      onDesvincularVinculo: _desvinculandoOrdens
          ? null
          : (tarefa) => _desvincularVinculoOrdemEspecifico(ordem, tarefa),
      onOpenTask: _navegarParaTarefa,
    );
  }

  // Dashboard compacto removido da UI; manter reserva caso necessário no futuro.


  // ignore: unused_element
  Widget _buildFilterField(String label, String? value, List<String> options, Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      ),
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text('Todos'),
        ),
        ...options.map((option) => DropdownMenuItem<String>(
              value: option,
              child: Text(option.length > 40 ? '${option.substring(0, 40)}...' : option),
            )),
      ],
      onChanged: onChanged,
    );
  }

  // ignore: unused_element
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

  /// Local para exibição: VIEW (local) → denominação → local_instalacao, para funcionar com tabela ou VIEW.
  String _localParaExibicao(Ordem ordem) {
    final v = ordem.local?.trim();
    if (v != null && v.isNotEmpty) return v;
    final d = ordem.denominacaoLocalInstalacao?.trim();
    if (d != null && d.isNotEmpty) return d;
    final i = ordem.localInstalacao?.trim();
    if (i != null && i.isNotEmpty) return i;
    return '-';
  }

  Widget _buildAlbumCell(Ordem ordem) {
    final info = _albumInfoByOrdemId[ordem.id];
    if (info == null || info.count <= 0) {
      return Text('-', style: TextStyle(fontSize: _kTableDataFontSize, color: Colors.grey));
    }
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => MediaAlbumsGalleryPage(
              initialLocalId: info.localId,
              initialRoomId: info.roomId,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library, size: 16, color: Colors.blue[700]),
            const SizedBox(width: 4),
            Text(
              '${info.count}',
              style: TextStyle(
                fontSize: _kTableDataFontSize,
                fontWeight: FontWeight.w600,
                color: Colors.blue[700],
                decoration: TextDecoration.underline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getLocalColor(String? local) {
    if (local == null || local.isEmpty) return Colors.grey[300]!;
    
    // Usar hash do local para gerar cores consistentes
    final hash = local.hashCode;
    final colors = [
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

  Color _getLocalTextColor(Color backgroundColor) {
    // Retornar cor de texto com bom contraste baseada na cor de fundo
    final brightness = backgroundColor.computeLuminance();
    return brightness > 0.5 ? Colors.black87 : Colors.white;
  }

  /// Chave de ordenação para uma ordem na coluna [columnKey].
  String _sortKey(Ordem o, String columnKey) {
    switch (columnKey) {
      case 'Status': {
        final list = _ordensProgramadasInfo[o.id];
        if (list == null || list.isEmpty) return '';
        final tarefa = list.first['tarefa'];
        final status = tarefa is Map<String, dynamic> ? tarefa['status'] as String? : null;
        return (status ?? '').toLowerCase();
      }
      case 'Tarefa Vinculada': {
        final list = _ordensProgramadasInfo[o.id];
        if (list == null || list.isEmpty) return '';
        final tarefa = list.first['tarefa'];
        final titulo = tarefa is Map<String, dynamic> ? tarefa['titulo'] as String? : null;
        return (titulo ?? '').toLowerCase();
      }
      case 'Local':
        return (o.local ?? '').toLowerCase();
      case 'Sala':
        return (o.sala ?? '').trim().toLowerCase();
      case 'Álbum':
        final info = _albumInfoByOrdemId[o.id];
        return (info?.count ?? 0).toString().padLeft(8, '0');
      case 'Ordem':
        return (o.ordem).toLowerCase();
      case 'Tipo':
        return (o.tipo ?? '').toLowerCase();
      case 'Texto Breve':
        return (o.textoBreve ?? '').toLowerCase();
      case 'Status Sistema':
        return (o.statusSistema ?? '').toLowerCase();
      case 'Status Usuário':
        return (o.statusUsuario ?? '').toLowerCase();
      case 'Local Instalação':
        final loc = o.denominacaoLocalInstalacao ?? o.localInstalacao ?? '';
        return loc.trim().toLowerCase();
      case 'Início Base':
        if (o.inicioBase == null) return '';
        return o.inicioBase!.toIso8601String();
      case 'Fim Base':
        if (o.fimBase == null) return '';
        return o.fimBase!.toIso8601String();
      case 'GPM':
        return (o.gpm ?? '').toLowerCase();
      default:
        return '';
    }
  }

  void _ordenarListaPorColuna(List<Ordem> lista) {
    final col = _sortColumn;
    final asc = _ordenacaoAscendente;
    if (col == 'Tolerância') {
      lista.sort((a, b) {
        final prazoA = a.tolerancia;
        final prazoB = b.tolerancia;
        if (prazoA == null && prazoB != null) return 1;
        if (prazoA != null && prazoB == null) return -1;
        if (prazoA != null && prazoB != null) {
          final cmp = _dataCivil(prazoA).compareTo(_dataCivil(prazoB));
          if (cmp != 0) return asc ? cmp : -cmp;
        }
        final numero = a.ordem.toLowerCase().compareTo(b.ordem.toLowerCase());
        return numero == 0 ? a.id.compareTo(b.id) : numero;
      });
      return;
    }
    lista.sort((a, b) {
      final va = _sortKey(a, col);
      final vb = _sortKey(b, col);
      final cmp = va.compareTo(vb);
      return asc ? cmp : -cmp;
    });
  }

  void _paginarOrdensEmMemoria({
    int? novaPagina,
    int? novosItensPorPagina,
    bool resetarScroll = false,
  }) {
    final itensPorPagina = novosItensPorPagina ?? _itensPorPagina;
    final total = _todasOrdens.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, itensPorPagina);
    final paginaSolicitada = novaPagina ?? _paginaAtual;
    final paginaAjustada = paginaSolicitada.clamp(0, totalPaginas - 1);
    final start = paginaAjustada * itensPorPagina;
    final end = (start + itensPorPagina).clamp(0, total);
    final pagina = start < total ? _todasOrdens.sublist(start, end) : <Ordem>[];

    setState(() {
      _itensPorPagina = itensPorPagina;
      _paginaAtual = paginaAjustada;
      _ordens = pagina;
      _totalOrdens = total;
    });

    if (resetarScroll && _tableVerticalScrollController.hasClients) {
      _tableVerticalScrollController.jumpTo(0);
    }
  }

  void _alterarItensPorPagina(int novoValor) {
    if (novoValor == _itensPorPagina) return;
    _paginarOrdensEmMemoria(
      novaPagina: 0,
      novosItensPorPagina: novoValor,
      resetarScroll: true,
    );
  }

  void _irParaPagina(int novaPagina) {
    _paginarOrdensEmMemoria(
      novaPagina: novaPagina,
      resetarScroll: true,
    );
  }

  void _aplicarOrdenacaoEPaginacao() {
    final ordenadas = List<Ordem>.from(_todasOrdens);
    _ordenarListaPorColuna(ordenadas);

    final total = ordenadas.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, _itensPorPagina);
    final paginaAjustada = _paginaAtual.clamp(0, totalPaginas - 1);
    final start = paginaAjustada * _itensPorPagina;
    final end = (start + _itensPorPagina).clamp(0, total);
    final pagina = start < total ? ordenadas.sublist(start, end) : <Ordem>[];

    setState(() {
      _paginaAtual = paginaAjustada;
      _todasOrdens = ordenadas;
      _ordens = pagina;
      _totalOrdens = total;
    });
  }

  TFStatusSeverity _getSystemStatusSeverity(String? status) {
    if (status == null) return TFStatusSeverity.neutral;
    final s = status.toUpperCase();
    if (s.contains('ENCE') || s.contains('ENTE') || s.contains('CONC') || s.contains('SCDM')) {
      return TFStatusSeverity.success;
    }
    if (s.contains('EXEC') || s.contains('CAPC')) {
      return TFStatusSeverity.info;
    }
    if (s.contains('ABER')) {
      return TFStatusSeverity.warning;
    }
    if (s.contains('DMNV') || s.contains('ERRD') || s.contains('CANC')) {
      return TFStatusSeverity.danger;
    }
    return TFStatusSeverity.neutral;
  }

  TFStatusSeverity _getTaskStatusSeverity(String? status) {
    if (status == null) return TFStatusSeverity.neutral;
    switch (status.toUpperCase()) {
      case 'CONC':
      case 'CONCLUÍDA':
        return TFStatusSeverity.success;
      case 'ANDA':
      case 'EM ANDAMENTO':
      case 'EXEC':
      case 'PROG':
        return TFStatusSeverity.info;
      case 'RPAR':
      case 'PENDENTE':
      case 'ABER':
        return TFStatusSeverity.warning;
      case 'CANC':
      case 'CANCELADA':
        return TFStatusSeverity.neutral;
      default:
        return TFStatusSeverity.neutral;
    }
  }

  TFStatusSeverity _getPrazoSeverity(DateTime? prazo) {
    if (prazo == null) return TFStatusSeverity.neutral;
    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    final prazoSemHora = DateTime(prazo.year, prazo.month, prazo.day);
    final diasRestantes = prazoSemHora.difference(hojeSemHora).inDays;
    if (diasRestantes <= 0) return TFStatusSeverity.danger;
    if (diasRestantes <= 30) return TFStatusSeverity.danger;
    if (diasRestantes <= 90) return TFStatusSeverity.warning;
    return TFStatusSeverity.info;
  }

  Widget _buildPrazoBadge(Ordem ordem) {
    final colors = context.tfColors;
    if (ordem.tolerancia == null) {
      return Text('-', style: TextStyle(color: colors.textDisabled));
    }

    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    final prazo = ordem.tolerancia!;
    final prazoSemHora = DateTime(prazo.year, prazo.month, prazo.day);
    final dataFmt = _formatDate(prazoSemHora);

    // Registro encerrado no SAP (ENCE/ENTE): data histórica em verde (concluída, sem alerta de atraso ativo)
    if (ordem.estaConcluida) {
      return Tooltip(
        message: 'Ordem encerrada no SAP • Tolerância histórica: $dataFmt',
        child: TFStatusBadge(
          label: '$dataFmt (Encerrada)',
          severity: TFStatusSeverity.success,
          icon: Icons.event_available_outlined,
          compact: true,
        ),
      );
    }

    final diasRestantes = prazoSemHora.difference(hojeSemHora).inDays;
    final severity = _getPrazoSeverity(prazo);
    final Color? customColor = diasRestantes < 0
        ? (Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.shade200
            : Colors.black)
        : null;

    String diasLabel;
    IconData icon;
    if (diasRestantes < 0) {
      diasLabel = '${diasRestantes.abs()}d atraso';
      icon = Icons.warning_amber_rounded;
    } else if (diasRestantes == 0) {
      diasLabel = 'Vence hoje';
      icon = Icons.schedule;
    } else if (diasRestantes == 1) {
      diasLabel = '1 dia';
      icon = Icons.schedule;
    } else {
      diasLabel = '$diasRestantes dias';
      icon = diasRestantes <= 90 ? Icons.schedule : Icons.calendar_today;
    }

    return Tooltip(
      message: diasRestantes < 0
          ? 'Tolerância ultrapassada há ${diasRestantes.abs()} dia(s)'
          : diasRestantes == 0
              ? 'Tolerância vence hoje'
              : 'Restam $diasRestantes dia(s) de tolerância',
      child: TFStatusBadge(
        label: '$dataFmt ($diasLabel)',
        severity: severity,
        customColor: customColor,
        icon: icon,
        compact: true,
      ),
    );
  }

  // Tabela: fonte cabeçalho/dados e larguras
  static const double _kTableHeaderFontSize = 11;
  static const double _kTableDataFontSize = 10;
  static const double _wTarefaVinculada = 200;
  static const double _wSala = 72;
  static const double _wTextoBreve = 250;
  static const double _wLocalInstalacao = 170;

  DataColumn _sortableColumn(String title, String columnKey, TextStyle headerStyle) {
    final isActive = _sortColumn == columnKey;
    return DataColumn(
      tooltip: 'Clique para ordenar por $title',
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: headerStyle),
          const SizedBox(width: 4),
          Icon(
            isActive
                ? (_ordenacaoAscendente ? Icons.arrow_upward : Icons.arrow_downward)
                : Icons.unfold_more,
            size: 14,
            color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.55),
          ),
        ],
      ),
      onSort: (columnIndex, ascending) {
        setState(() {
          if (_sortColumn == columnKey) {
            _ordenacaoAscendente = !_ordenacaoAscendente;
          } else {
            _sortColumn = columnKey;
            _ordenacaoAscendente = true;
          }
          _paginaAtual = 0;
        });
        _aplicarOrdenacaoEPaginacao();
      },
    );
  }


  Task _convertOrdemToTask(Ordem ordem) {
    final listVinc = _ordensProgramadasInfo[ordem.id];
    final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
    final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

    final id = tarefaVinc?['id'] as String? ?? 'simulado_${ordem.id}';
    final status = tarefaVinc?['status'] as String? ?? 'ANDA';
    final regional = tarefaVinc?['regional'] as String? ?? '';
    final divisao = tarefaVinc?['divisao'] as String? ?? '';
    final tipo = tarefaVinc?['tipo'] as String? ?? ordem.tipo ?? 'MANU';
    final nomeTarefa = tarefaVinc?['tarefa'] as String? ?? ordem.textoBreve ?? 'Ordem ${ordem.ordem}';
    final coordenador = tarefaVinc?['coordenador'] as String? ?? '';

    DateTime inicio = DateTime.now();
    if (tarefaVinc?['data_inicio'] != null) {
      if (tarefaVinc!['data_inicio'] is String) {
        inicio = DateTime.parse(tarefaVinc['data_inicio'] as String);
      } else {
        inicio = tarefaVinc['data_inicio'] as DateTime;
      }
    } else {
      inicio = ordem.inicioBase ?? DateTime.now();
    }

    DateTime fim = DateTime.now().add(const Duration(days: 1));
    if (tarefaVinc?['data_fim'] != null) {
      if (tarefaVinc!['data_fim'] is String) {
        fim = DateTime.parse(tarefaVinc['data_fim'] as String);
      } else {
        fim = tarefaVinc['data_fim'] as DateTime;
      }
    } else {
      fim = ordem.fimBase ?? ordem.tolerancia ?? DateTime.now().add(const Duration(days: 1));
    }

    return Task(
      id: id,
      status: status,
      regional: regional,
      divisao: divisao,
      tipo: tipo,
      tarefa: nomeTarefa,
      coordenador: coordenador,
      dataInicio: inicio,
      dataFim: fim,
      ordem: ordem.ordem,
      locais: [if (ordem.local != null && ordem.local!.isNotEmpty) ordem.local!],
    );
  }

  Widget _buildSplitTabelaGanttView() {
    final List<Task> tasksForGantt = _ordens.map((o) => _convertOrdemToTask(o)).toList();

    DateTime ganttStartDate = DateTime.now().subtract(const Duration(days: 7));
    DateTime ganttEndDate = DateTime.now().add(const Duration(days: 30));

    if (_ordens.isNotEmpty) {
      DateTime? minDate;
      DateTime? maxDate;
      for (final ordem in _ordens) {
        final listVinc = _ordensProgramadasInfo[ordem.id];
        final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
        final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

        DateTime? inicio = ordem.inicioBase;
        if (tarefaVinc?['data_inicio'] != null) {
          inicio = tarefaVinc!['data_inicio'] is String
              ? DateTime.parse(tarefaVinc['data_inicio'] as String)
              : tarefaVinc['data_inicio'] as DateTime;
        }

        DateTime? fim = ordem.fimBase ?? ordem.tolerancia;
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
      leftChild: _buildTabelaView(),
      rightChild: GanttChart(
        key: ValueKey('gantt_chart_ordens_${tasksForGantt.length}_${_ganttScale}'),
        tasks: tasksForGantt,
        startDate: ganttStartDate,
        endDate: ganttEndDate,
        scale: _ganttScale,
        onScaleChanged: (v) => setState(() => _ganttScale = v),
        scrollController: _ganttVerticalScrollController,
      ),
    );
  }

  Widget _buildTabelaView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final headerStyle = SapTableStyle.headerTextStyle(context);
    final dataStyle = typography.bodySmall.copyWith(
      fontSize: _kTableDataFontSize,
      color: colors.textPrimary,
    );

    return Scrollbar(
      controller: _tableHorizontalScrollController,
      thumbVisibility: true,
      trackVisibility: true,
      thickness: 10,
      radius: const Radius.circular(5),
      notificationPredicate: (notif) => notif.metrics.axis == Axis.horizontal,
      child: Scrollbar(
        controller: _tableVerticalScrollController,
        thumbVisibility: true,
        trackVisibility: true,
        thickness: 10,
        radius: const Radius.circular(5),
        notificationPredicate: (notif) => notif.metrics.axis == Axis.vertical,
        child: SingleChildScrollView(
          controller: _tableHorizontalScrollController,
          scrollDirection: Axis.horizontal,
          physics: const AlwaysScrollableScrollPhysics(),
          child: SingleChildScrollView(
            controller: _tableVerticalScrollController,
            scrollDirection: Axis.vertical,
            physics: const AlwaysScrollableScrollPhysics(),
            child: SapTableStyle.wrapDataTable(
              context,
              child: DataTable(
          border: SapTableStyle.tableBorder(context),
          headingRowColor: WidgetStateProperty.all(SapTableStyle.headerNavy(context)),
          headingRowHeight: SapTableStyle.headingRowHeight,
          dataRowMinHeight: SapTableStyle.dataRowMinHeight(context),
          dataRowMaxHeight: SapTableStyle.dataRowMaxHeight(context),
          columnSpacing: SapTableStyle.columnSpacing,
          horizontalMargin: SapTableStyle.horizontalMargin,
          dividerThickness: SapTableStyle.dividerThickness,
          columns: [
            DataColumn(
              label: Theme(
                data: Theme.of(context).copyWith(checkboxTheme: SapTableStyle.headerCheckboxTheme()),
                child: Checkbox(
                  value: _ordensSelecionadas.length == _ordens.length && _ordens.isNotEmpty,
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        _ordensSelecionadas = _ordens.map((o) => o.id).toSet();
                      } else {
                        _ordensSelecionadas.clear();
                      }
                    });
                  },
                ),
              ),
            ),
            DataColumn(label: Text('Ações', style: headerStyle)),
            _sortableColumn('Status', 'Status', headerStyle),
            _sortableColumn('Tarefa Vinculada', 'Tarefa Vinculada', headerStyle),
            _sortableColumn('Local', 'Local', headerStyle),
            _sortableColumn('Sala', 'Sala', headerStyle),
            _sortableColumn('Álbum', 'Álbum', headerStyle),
            _sortableColumn('Ordem', 'Ordem', headerStyle),
            _sortableColumn('Tipo', 'Tipo', headerStyle),
            _sortableColumn('Texto Breve', 'Texto Breve', headerStyle),
            _sortableColumn('Tolerância', 'Tolerância', headerStyle),
            _sortableColumn('Status Sistema', 'Status Sistema', headerStyle),
            _sortableColumn('Status Usuário', 'Status Usuário', headerStyle),
            _sortableColumn('Local Instalação', 'Local Instalação', headerStyle),
            _sortableColumn('Início Base', 'Início Base', headerStyle),
            _sortableColumn('Fim Base', 'Fim Base', headerStyle),
            _sortableColumn('GPM', 'GPM', headerStyle),
          ],
          rows: _ordens.map((ordem) {
            final isProgramada = _ordensProgramadasIds.contains(ordem.id);
            final programadasList = isProgramada ? _ordensProgramadasInfo[ordem.id] : null;
            final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
            final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
            final tarefaStatus = tarefa?['status'] as String?;
            final statusColor = tarefaStatus != null ? _getTaskStatusColor(tarefaStatus) : null;
            final totalVinculacoes = programadasList?.length ?? 0;
            final fimAposTolerancia = SapToleranciaRegras.maiorFimAposTolerancia(
              programadasList,
              ordem.tolerancia,
              statusSistema: ordem.statusSistema,
            );
            final isSelected = _ordensSelecionadas.contains(ordem.id);

            return DataRow(
              selected: isSelected,
              color: SapTableStyle.rowColor(
                context,
                isSelected: isSelected,
                isProgramada: isProgramada,
                statusColor: statusColor,
              ),
              cells: [
                DataCell(
                  Checkbox(
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _ordensSelecionadas.add(ordem.id);
                        } else {
                          _ordensSelecionadas.remove(ordem.id);
                        }
                      });
                    },
                  ),
                ),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'Ver Detalhes',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _mostrarDetalhesOrdem(ordem),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: Icon(Icons.visibility, size: 16, color: colors.primary),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Criar Tarefa',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _canEditTasks ? () => _criarTarefaDaOrdem(ordem) : null,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: Icon(
                                Icons.add_task,
                                size: 16,
                                color: _canEditTasks ? colors.success : colors.textDisabled,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Vincular a Tarefa',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _ordensVinculando.contains(ordem.id)
                                ? null
                                : () => _vincularOrdensSelecionadas(ordem),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: _ordensVinculando.contains(ordem.id)
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
                                    )
                                  : Icon(Icons.link, size: 16, color: colors.info),
                            ),
                          ),
                        ),
                      ),
                      if (isProgramada &&
                          programadasList != null &&
                          programadasList.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Desvincular tarefa',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: ValueKey('ordem_tabela_desvincular_${ordem.id}'),
                              onTap: _desvinculandoOrdens
                                  ? null
                                  : () => _desvincularOrdemIndividual(ordem),
                              borderRadius: BorderRadius.circular(TFRadius.r4),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: colors.dangerBackground,
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  border: Border.all(color: colors.danger),
                                ),
                                child: Icon(
                                  Icons.link_off,
                                  size: 16,
                                  color: colors.danger,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                DataCell(
                  isProgramada && tarefaStatus != null
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TFStatusBadge(
                              label: tarefaStatus,
                              severity: _getTaskStatusSeverity(tarefaStatus),
                              icon: Icons.task_alt,
                            ),
                            if (totalVinculacoes > 1) ...[
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  border: Border.all(color: colors.borderSubtle),
                                ),
                                child: Text(
                                  '+${totalVinculacoes - 1}',
                                  style: typography.labelSmall.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        )
                      : const TFStatusBadge(
                          label: 'Não Programada',
                          severity: TFStatusSeverity.neutral,
                          icon: Icons.hourglass_empty,
                        ),
                ),
                DataCell(
                  isProgramada && tarefa != null
                      ? InkWell(
                          onTap: totalVinculacoes > 1
                              ? () => _mostrarTodasVinculacoes(ordem, programadasList!)
                              : () => _navegarParaTarefa(tarefa['id'] as String?),
                          child: SizedBox(
                            width: _wTarefaVinculada,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    tarefa['tarefa']?.toString() ?? '-',
                                    style: typography.labelMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: SapTableStyle.linkColor(context),
                                      decoration: TextDecoration.underline,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (totalVinculacoes > 1) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      borderRadius: BorderRadius.circular(TFRadius.r4),
                                    ),
                                    child: Text(
                                      '$totalVinculacoes',
                                      style: typography.labelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 4),
                                SapToleranciaCirculoIcon(
                                  badgeKey: ValueKey(
                                    'ordem_tabela_tolerancia_alerta_${ordem.id}',
                                  ),
                                  icon: totalVinculacoes > 1
                                      ? Icons.list
                                      : Icons.open_in_new,
                                  size: 14,
                                  color: totalVinculacoes > 1
                                      ? colors.warning
                                      : colors.primary,
                                  tolerancia: ordem.tolerancia,
                                  fimTarefa: fimAposTolerancia,
                                ),
                              ],
                            ),
                          ),
                        )
                      : Text('-', style: dataStyle.copyWith(color: colors.textSecondary)),
                ),
                DataCell(
                  Builder(
                    builder: (context) {
                      final localColor = _getLocalColor(ordem.local);
                      final textColor = _getLocalTextColor(localColor);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: localColor,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                          border: Border.all(
                            color: (ordem.local != null && ordem.local!.isNotEmpty)
                                ? localColor.withValues(alpha: 0.8)
                                : colors.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          ordem.local ?? '-',
                          style: TextStyle(
                            fontWeight: (ordem.local != null && ordem.local!.isNotEmpty)
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: textColor,
                            fontSize: 11,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: _wSala,
                    child: Text(
                      ordem.sala ?? '-',
                      style: dataStyle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(_buildAlbumCell(ordem)),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => _mostrarDetalhesOrdem(ordem),
                        child: Text(
                          ordem.ordem,
                          style: dataStyle.copyWith(
                            fontWeight: FontWeight.bold,
                            color: SapTableStyle.linkColor(context),
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: () => _copiarOrdem(ordem.ordem),
                          child: Icon(Icons.copy, size: 14, color: colors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(ordem.tipo ?? '-', style: dataStyle),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: _wTextoBreve,
                    child: Text(
                      ordem.textoBreve ?? '-',
                      style: dataStyle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(_buildPrazoBadge(ordem)),
                DataCell(
                  ordem.statusSistema != null
                      ? TFStatusBadge(
                          label: ordem.statusSistema!,
                          severity: _getSystemStatusSeverity(ordem.statusSistema),
                        )
                      : Text('-', style: dataStyle),
                ),
                DataCell(
                  Text(ordem.statusUsuario ?? '-', style: dataStyle),
                ),
                DataCell(
                  SizedBox(
                    width: _wLocalInstalacao,
                    child: Text(
                      ordem.localInstalacao ?? '-',
                      style: dataStyle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  Text(ordem.inicioBase != null ? _formatDate(ordem.inicioBase!) : '-', style: dataStyle),
                ),
                DataCell(
                  Text(ordem.fimBase != null ? _formatDate(ordem.fimBase!) : '-', style: dataStyle),
                ),
                DataCell(
                  Text(ordem.gpm ?? '-', style: dataStyle),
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
  }

  void _mostrarDetalhesOrdem(Ordem ordem) {
    showDialog(
      context: context,
      builder: (dialogContext) => OrdemDetalhesDialog(
        ordem: ordem,
        formatDate: _formatDate,
        onCopyOrdem: () => _copiarOrdem(ordem.ordem),
      ),
    );
  }

  static const List<String> _colunasExportacaoOrdens = [
    'Ordem',
    'Tipo',
    'Local',
    'Sala',
    'Local Instalação',
    'Denom. Local Instalação',
    'Texto Breve',
    'Status Programação',
    'Tarefa Vinculada',
    'Status Tarefa',
    'Início Base',
    'Fim Base',
    'Tolerância',
    'Status Sistema',
    'Status Usuário',
    'GPM',
    'Código SI',
  ];

  List<String> _montarLinhaExportacaoOrdem(Ordem o) {
    final isProgramada = _ordensProgramadasIds.contains(o.id);
    final vinculos = isProgramada ? (_ordensProgramadasInfo[o.id] ?? []) : [];
    final tarefasStr = vinculos
        .map((v) =>
            (v['tarefa'] as Map<String, dynamic>?)?['tarefa']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
    final tarefaStatus = vinculos.isNotEmpty
        ? ((vinculos.first['tarefa'] as Map<String, dynamic>?)?['status']
                ?.toString() ??
            '')
        : '';

    return [
      o.ordem,
      o.tipo ?? '',
      o.local ?? '',
      o.sala ?? '',
      o.localInstalacao ?? '',
      o.denominacaoLocalInstalacao ?? '',
      o.textoBreve ?? '',
      isProgramada ? 'Programada' : 'Não programada',
      tarefasStr,
      tarefaStatus,
      o.inicioBase != null ? _formatDate(o.inicioBase!) : '',
      o.fimBase != null ? _formatDate(o.fimBase!) : '',
      o.tolerancia != null ? _formatDate(o.tolerancia!) : '',
      o.statusSistema ?? '',
      o.statusUsuario ?? '',
      o.gpm ?? '',
      o.codigoSI ?? '',
    ];
  }

  Future<void> _exportarOrdens() async {
    final ordensParaExportar = _todasOrdens.isNotEmpty ? _todasOrdens : _ordens;
    await FileExportHelper.exportTabularDialog(
      context,
      title: 'Exportar Ordens',
      filePrefix: 'ordens',
      itemLabel: 'ordem(ns)',
      emptyMessage: 'Nenhuma ordem disponível para exportação.',
      subject: 'Exportação de Ordens SAP',
      headers: _colunasExportacaoOrdens,
      rows: ordensParaExportar.map(_montarLinhaExportacaoOrdem).toList(),
    );
  }
}

bool _isOrdemTemaClaroAtivo(BuildContext context) {
  final theme = Theme.of(context);
  final colors = context.tfColors;
  final isAxiaTheme = ThemeService.getCurrentTheme() == AppTheme.axia ||
      colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite;
  return ThemeService.getCurrentTheme() == AppTheme.light &&
      theme.brightness == Brightness.light &&
      !isAxiaTheme;
}

Widget _buildOrdemInfoRow(
  BuildContext context,
  String label,
  String? value, {
  bool claroStyle = false,
  bool stacked = false,
}) {
  if (value == null || (claroStyle ? value.trim().isEmpty : value.isEmpty)) {
    return const SizedBox.shrink();
  }

  if (claroStyle) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final cleanValue = value.trim();

    if (stacked) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label:',
              style: typography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            SizedBox(height: spacing.xxs),
            Text(
              cleanValue,
              style: typography.bodyMedium.copyWith(color: colors.textPrimary),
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
            width: 160,
            child: Text(
              '$label:',
              style: typography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              cleanValue,
              style: typography.bodyMedium.copyWith(color: colors.textPrimary),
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

/// Widget visual puro do cartão de Ordem SAP, reutilizado pelo fluxo normal de
/// [OrdemView] e testável de forma determinística sem dependências de serviço.
class OrdemCardVisual extends StatelessWidget {
  final Ordem ordem;
  final bool isProgramada;
  final List<Map<String, dynamic>>? programadasList;
  final bool isVinculando;
  final Color Function(String? status) taskStatusColorResolver;
  final TFStatusSeverity Function(String? status) systemStatusSeverityResolver;
  final TFStatusSeverity Function(String? status) taskStatusSeverityResolver;
  final String Function(DateTime date) formatDate;
  final VoidCallback onCopyOrdem;
  final VoidCallback? onCriarTarefa;
  final VoidCallback? onVincularTarefa;
  final VoidCallback? onDesvincularTarefa;
  final void Function(Map<String, dynamic> tarefa)? onDesvincularVinculo;
  final void Function(String? taskId) onOpenTask;

  const OrdemCardVisual({
    super.key,
    required this.ordem,
    this.isProgramada = false,
    this.programadasList,
    this.isVinculando = false,
    required this.taskStatusColorResolver,
    required this.systemStatusSeverityResolver,
    required this.taskStatusSeverityResolver,
    required this.formatDate,
    required this.onCopyOrdem,
    this.onCriarTarefa,
    this.onVincularTarefa,
    this.onDesvincularTarefa,
    this.onDesvincularVinculo,
    required this.onOpenTask,
  });

  Widget _buildAvatar(
    BuildContext context, {
    required String? tarefaStatus,
    required bool isClaro,
    bool compact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Stack(
      clipBehavior: isClaro ? Clip.none : Clip.hardEdge,
      children: [
        CircleAvatar(
          radius: isClaro && compact ? 16 : 20,
          backgroundColor: colors.surfaceSecondary,
          child: isClaro
              ? Padding(
                  padding: const EdgeInsets.all(2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      ordem.tipo ?? '?',
                      style: (compact ? typography.micro : typography.labelSmall)
                          .copyWith(
                        color: SapTableStyle.headerNavy(context),
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                    ),
                  ),
                )
              : Text(
                  ordem.tipo ?? '?',
                  style: typography.labelMedium.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
        if (isProgramada && tarefaStatus != null)
          Positioned(
            right: isClaro ? -2 : 0,
            top: isClaro ? -2 : 0,
            child: Container(
              padding: EdgeInsets.all(isClaro ? 2 : 3),
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
                border: isClaro
                    ? Border.all(color: colors.surface, width: 1.5)
                    : null,
              ),
              child: const Icon(
                Icons.check,
                color: Colors.white,
                size: 10,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isClaro = _isOrdemTemaClaroAtivo(context);
    final programadaInfo =
        programadasList?.isNotEmpty == true ? programadasList!.first : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final fimAposTolerancia = SapToleranciaRegras.maiorFimAposTolerancia(
      programadasList,
      ordem.tolerancia,
      statusSistema: ordem.statusSistema,
    );

    if (!isClaro) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        elevation: 0,
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
          side: BorderSide(color: colors.borderSubtle),
        ),
        child: ExpansionTile(
          leading: _buildAvatar(
            context,
            tarefaStatus: tarefaStatus,
            isClaro: false,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Ordem: ${ordem.ordem}',
                  style: typography.labelLarge.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: Icon(Icons.copy, size: 16, color: colors.primary),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onCopyOrdem,
                tooltip: 'Copiar ordem',
              ),
              if (isProgramada && tarefaStatus != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: TFStatusBadge(
                    label: tarefaStatus,
                    severity: taskStatusSeverityResolver(tarefaStatus),
                    icon: Icons.task_alt,
                  ),
                ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ordem.textoBreve != null)
                Text(
                  ordem.textoBreve!,
                  style: typography.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              if (isProgramada && tarefa != null) ...[
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => onOpenTask(tarefa['id'] as String?),
                  borderRadius: BorderRadius.circular(TFRadius.r4),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SapToleranciaCirculoIcon(
                          badgeKey: ValueKey(
                            'ordem_card_tolerancia_alerta_${ordem.id}',
                          ),
                          icon: Icons.open_in_new,
                          size: 14,
                          color: colors.primary,
                          tolerancia: ordem.tolerancia,
                          fimTarefa: fimAposTolerancia,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            tarefa['tarefa']?.toString() ?? '-',
                            style: typography.labelMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: SapTableStyle.linkColor(context),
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
                if (fimAposTolerancia != null && ordem.tolerancia != null) ...[
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ForaToleranciaBadge(
                      tolerancia: ordem.tolerancia!,
                      fimTarefa: fimAposTolerancia,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (ordem.inicioBase != null)
                    Text(
                      'Início: ${formatDate(ordem.inicioBase!)}',
                      style: typography.labelSmall.copyWith(color: colors.textSecondary),
                    ),
                  if (ordem.statusSistema != null)
                    TFStatusBadge(
                      label: ordem.statusSistema!,
                      severity: systemStatusSeverityResolver(ordem.statusSistema),
                    ),
                  if (ordem.local != null && ordem.local!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Text(
                        ordem.local!,
                        style: typography.labelSmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildOrdemInfoRow(context, 'Tipo', ordem.tipo),
                  _buildOrdemInfoRow(context, 'Status Sistema', ordem.statusSistema),
                  _buildOrdemInfoRow(context, 'Status Usuário', ordem.statusUsuario),
                  _buildOrdemInfoRow(
                    context,
                    'Denominação Local',
                    ordem.denominacaoLocalInstalacao,
                  ),
                  _buildOrdemInfoRow(
                    context,
                    'Denominação Objeto',
                    ordem.denominacaoObjeto,
                  ),
                  _buildOrdemInfoRow(context, 'Texto Breve', ordem.textoBreve),
                  _buildOrdemInfoRow(
                    context,
                    'Local Instalação',
                    ordem.localInstalacao,
                  ),
                  _buildOrdemInfoRow(context, 'Local', ordem.local),
                  _buildOrdemInfoRow(context, 'Código SI', ordem.codigoSI),
                  _buildOrdemInfoRow(context, 'GPM', ordem.gpm),
                  if (ordem.inicioBase != null)
                    _buildOrdemInfoRow(
                      context,
                      'Início Base',
                      formatDate(ordem.inicioBase!),
                    ),
                  if (ordem.fimBase != null)
                    _buildOrdemInfoRow(
                      context,
                      'Fim Base',
                      formatDate(ordem.fimBase!),
                    ),

                  // Botões de ação
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: onCriarTarefa,
                          icon: const Icon(Icons.add_task, size: 18),
                          label: const Text('Criar Tarefa'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.success,
                            foregroundColor: colors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: onVincularTarefa,
                          icon: isVinculando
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
                            side: BorderSide(color: colors.borderSubtle),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                            ),
                          ),
                        ),
                        if (isProgramada && onDesvincularTarefa != null)
                          OutlinedButton.icon(
                            key: ValueKey('ordem_card_btn_desvincular_${ordem.id}'),
                            onPressed: onDesvincularTarefa,
                            icon: Icon(Icons.link_off, size: 18, color: colors.danger),
                            label: Text(
                              'Desvincular',
                              style: TextStyle(color: colors.danger),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.danger,
                              side: BorderSide(color: colors.danger),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(TFRadius.r8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Mostrar tarefas vinculadas se houver
                  if (isProgramada &&
                      programadasList != null &&
                      programadasList!.isNotEmpty) ...[
                    const Divider(height: 32),
                    Text(
                      'Tarefas Vinculadas (${programadasList!.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    ...programadasList!.asMap().entries.map((entry) {
                      final index = entry.key;
                      final vinculacao = entry.value;
                      final tarefaVinculada =
                          vinculacao['tarefa'] as Map<String, dynamic>?;
                      final statusTarefa = tarefaVinculada?['status'] as String?;
                      final statusColorTarefa = statusTarefa != null
                          ? taskStatusColorResolver(statusTarefa)
                          : null;
                      final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;

                      return Card(
                        margin: EdgeInsets.only(
                          bottom: index < programadasList!.length - 1 ? 16 : 0,
                        ),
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
                                      onTap: () => onOpenTask(
                                        tarefaVinculada?['id'] as String?,
                                      ),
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
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColorTarefa,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        statusTarefa,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  if (tarefaVinculada != null &&
                                      onDesvincularVinculo != null)
                                    IconButton(
                                      tooltip: 'Desvincular esta tarefa',
                                      icon: Icon(
                                        Icons.link_off,
                                        size: 18,
                                        color: colors.danger,
                                      ),
                                      padding: const EdgeInsets.only(left: 4),
                                      constraints: const BoxConstraints(),
                                      onPressed: () =>
                                          onDesvincularVinculo!(tarefaVinculada),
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
                              Builder(
                                builder: (context) {
                                  final fimItem = SapToleranciaRegras.parseData(
                                    tarefaVinculada?['data_fim'],
                                  );
                                  if (ordem.tolerancia == null ||
                                      fimItem == null ||
                                      !SapToleranciaRegras
                                          .ordemComFimForaTolerancia(
                                        ordem,
                                        fimItem,
                                      )) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: ForaToleranciaBadge(
                                        tolerancia: ordem.tolerancia!,
                                        fimTarefa: fimItem,
                                      ),
                                    ),
                                  );
                                },
                              ),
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
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
        final isCompact = localWidth < TFBreakpoints.xs;
        final stackDetails = isCompact || textScale >= 1.3;

        Widget infoRow(String label, String? value) => _buildOrdemInfoRow(
              context,
              label,
              value,
              claroStyle: true,
              stacked: stackDetails,
            );

        final outlinedStyle = OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          side: BorderSide(color: colors.borderDefault),
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
        );

        final elevatedStyle = ElevatedButton.styleFrom(
          backgroundColor: TFPrimitiveColors.green700,
          foregroundColor: colors.successForeground,
          disabledBackgroundColor: colors.disabled,
          disabledForegroundColor: colors.textSecondary,
          elevation: 0,
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
        );

        return Card(
          key: ValueKey('ordem_card_${ordem.id}'),
          margin: EdgeInsets.symmetric(
            horizontal: isCompact ? spacing.md : spacing.lg,
            vertical: spacing.sm,
          ),
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r12),
            side: BorderSide(color: colors.borderDefault),
          ),
          child: ExpansionTile(
            key: ValueKey('ordem_card_tile_${ordem.id}'),
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: EdgeInsets.symmetric(
              horizontal: isCompact ? spacing.md : spacing.lg,
              vertical: spacing.xs,
            ),
            childrenPadding: EdgeInsets.zero,
            iconColor: colors.textSecondary,
            collapsedIconColor: colors.textSecondary,
            leading: isCompact
                ? null
                : _buildAvatar(
                    context,
                    tarefaStatus: tarefaStatus,
                    isClaro: true,
                  ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (isCompact) ...[
                      _buildAvatar(
                        context,
                        tarefaStatus: tarefaStatus,
                        isClaro: true,
                        compact: true,
                      ),
                      SizedBox(width: spacing.sm),
                    ],
                    Expanded(
                      child: Text(
                        'Ordem: ${ordem.ordem}',
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      key: ValueKey('ordem_card_copy_${ordem.id}'),
                      icon: Icon(Icons.copy, size: 18, color: colors.primary),
                      padding: EdgeInsets.all(spacing.sm),
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: onCopyOrdem,
                      tooltip: 'Copiar ordem',
                    ),
                    if (!stackDetails && isProgramada && tarefaStatus != null) ...[
                      SizedBox(width: spacing.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: TFStatusBadge(
                          label: tarefaStatus,
                          severity: taskStatusSeverityResolver(tarefaStatus),
                          icon: Icons.task_alt,
                          compact: true,
                        ),
                      ),
                    ],
                  ],
                ),
                if (stackDetails && isProgramada && tarefaStatus != null) ...[
                  SizedBox(height: spacing.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: TFStatusBadge(
                      label: tarefaStatus,
                      severity: taskStatusSeverityResolver(tarefaStatus),
                      icon: Icons.task_alt,
                      compact: true,
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Padding(
              padding: EdgeInsets.only(top: spacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (ordem.textoBreve != null && ordem.textoBreve!.trim().isNotEmpty)
                    Text(
                      ordem.textoBreve!.trim(),
                      style: typography.bodyMedium.copyWith(color: colors.textSecondary),
                      maxLines: stackDetails ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                    ),
                  if (isProgramada && tarefa != null) ...[
                    SizedBox(height: spacing.xs),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: ValueKey('ordem_card_tarefa_link_${ordem.id}'),
                        onTap: () => onOpenTask(tarefa['id'] as String?),
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.sm,
                              vertical: spacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color: Color.alphaBlend(
                                colors.primary.withValues(alpha: 0.08),
                                colors.surface,
                              ),
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              border: Border.all(
                                color: colors.primary.withValues(alpha: 0.35),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SapToleranciaCirculoIcon(
                                  badgeKey: ValueKey(
                                    'ordem_card_tolerancia_alerta_${ordem.id}',
                                  ),
                                  icon: Icons.open_in_new,
                                  size: 16,
                                  color: colors.primary,
                                  tolerancia: ordem.tolerancia,
                                  fimTarefa: fimAposTolerancia,
                                  isMobile: isCompact,
                                ),
                                SizedBox(width: spacing.xs + 2),
                                Flexible(
                                  child: Text(
                                    tarefa['tarefa']?.toString() ?? '-',
                                    style: typography.bodySmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: SapTableStyle.linkColor(context),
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
                    ),
                    if (fimAposTolerancia != null && ordem.tolerancia != null) ...[
                      SizedBox(height: spacing.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: ForaToleranciaBadge(
                          tolerancia: ordem.tolerancia!,
                          fimTarefa: fimAposTolerancia,
                        ),
                      ),
                    ],
                  ],
                  SizedBox(height: spacing.sm),
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (ordem.inicioBase != null)
                        Text(
                          'Início: ${formatDate(ordem.inicioBase!)}',
                          style: typography.caption.copyWith(color: colors.textSecondary),
                        ),
                      if (ordem.statusSistema != null &&
                          ordem.statusSistema!.trim().isNotEmpty)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: TFStatusBadge(
                            label: ordem.statusSistema!.trim(),
                            severity: systemStatusSeverityResolver(ordem.statusSistema),
                            compact: true,
                          ),
                        ),
                      if (ordem.local != null && ordem.local!.trim().isNotEmpty)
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
                            ordem.local!.trim(),
                            style: typography.labelSmall.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: stackDetails ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ),
                    ],
                  ),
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
                    infoRow('Tipo', ordem.tipo),
                    infoRow('Status Sistema', ordem.statusSistema),
                    infoRow('Status Usuário', ordem.statusUsuario),
                    infoRow('Denominação Local', ordem.denominacaoLocalInstalacao),
                    infoRow('Denominação Objeto', ordem.denominacaoObjeto),
                    infoRow('Texto Breve', ordem.textoBreve),
                    infoRow('Local Instalação', ordem.localInstalacao),
                    infoRow('Local', ordem.local),
                    infoRow('Código SI', ordem.codigoSI),
                    infoRow('GPM', ordem.gpm),
                    if (ordem.inicioBase != null)
                      infoRow('Início Base', formatDate(ordem.inicioBase!)),
                    if (ordem.fimBase != null)
                      infoRow('Fim Base', formatDate(ordem.fimBase!)),

                    Divider(height: spacing.xl, color: colors.borderSubtle),

                    // Botões de ação com quebra responsiva no tema Claro
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        key: ValueKey('ordem_card_actions_${ordem.id}'),
                        alignment: isCompact ? WrapAlignment.start : WrapAlignment.end,
                        spacing: spacing.sm,
                        runSpacing: spacing.sm,
                        children: [
                          ElevatedButton.icon(
                            key: ValueKey('ordem_card_btn_criar_tarefa_${ordem.id}'),
                            onPressed: onCriarTarefa,
                            icon: const Icon(Icons.add_task, size: 18),
                            label: const Text('Criar Tarefa'),
                            style: elevatedStyle,
                          ),
                          OutlinedButton.icon(
                            key: ValueKey('ordem_card_btn_vincular_${ordem.id}'),
                            onPressed: onVincularTarefa,
                            icon: isVinculando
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
                            style: outlinedStyle,
                          ),
                          if (isProgramada && onDesvincularTarefa != null)
                            OutlinedButton.icon(
                              key: ValueKey('ordem_card_btn_desvincular_${ordem.id}'),
                              onPressed: onDesvincularTarefa,
                              icon: Icon(Icons.link_off, size: 18, color: colors.danger),
                              label: Text(
                                'Desvincular',
                                style: TextStyle(color: colors.danger),
                              ),
                              style: outlinedStyle.copyWith(
                                foregroundColor: WidgetStatePropertyAll(colors.danger),
                                side: WidgetStatePropertyAll(BorderSide(color: colors.danger)),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Mostrar tarefas vinculadas se houver
                    if (isProgramada &&
                        programadasList != null &&
                        programadasList!.isNotEmpty) ...[
                      Divider(height: spacing.xxl, color: colors.borderSubtle),
                      Text(
                        'Tarefas Vinculadas (${programadasList!.length})',
                        style: typography.sectionTitle.copyWith(color: colors.textPrimary),
                      ),
                      SizedBox(height: spacing.sm),
                      ...programadasList!.asMap().entries.map((entry) {
                        final index = entry.key;
                        final vinculacao = entry.value;
                        final tarefaVinculada =
                            vinculacao['tarefa'] as Map<String, dynamic>?;
                        final statusTarefa = tarefaVinculada?['status'] as String?;
                        final statusColorTarefa = statusTarefa != null
                            ? taskStatusColorResolver(statusTarefa)
                            : null;
                        final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;

                        return Container(
                          margin: EdgeInsets.only(
                            bottom: index < programadasList!.length - 1
                                ? spacing.md
                                : 0,
                          ),
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: statusColorTarefa != null
                                ? Color.alphaBlend(
                                    statusColorTarefa.withValues(alpha: 0.08),
                                    colors.surface,
                                  )
                                : colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(TFRadius.r8),
                            border: Border.all(
                              color: (statusColorTarefa ?? colors.borderDefault)
                                  .withValues(alpha: 0.45),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => onOpenTask(
                                    tarefaVinculada?['id'] as String?,
                                  ),
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: 44),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        tarefaVinculada?['tarefa']?.toString() ?? '-',
                                        style: typography.bodyMedium.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: SapTableStyle.linkColor(context),
                                          decoration: TextDecoration.underline,
                                        ),
                                        softWrap: true,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (statusTarefa != null || vinculadoEm != null) ...[
                                SizedBox(height: spacing.xs),
                                Wrap(
                                  spacing: spacing.sm,
                                  runSpacing: spacing.xs,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (statusTarefa != null)
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: TFStatusBadge(
                                          label: statusTarefa,
                                          severity:
                                              taskStatusSeverityResolver(statusTarefa),
                                          compact: true,
                                        ),
                                      ),
                                    if (vinculadoEm != null)
                                      Text(
                                        'Vinculado em: ${formatDate(vinculadoEm)}',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    if (tarefaVinculada != null &&
                                        onDesvincularVinculo != null)
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            onDesvincularVinculo!(tarefaVinculada),
                                        icon: Icon(
                                          Icons.link_off,
                                          size: 16,
                                          color: colors.danger,
                                        ),
                                        label: Text(
                                          'Desvincular',
                                          style: TextStyle(color: colors.danger),
                                        ),
                                        style: outlinedStyle,
                                      ),
                                  ],
                                ),
                              ],
                              Builder(
                                builder: (context) {
                                  final fimItem = SapToleranciaRegras.parseData(
                                    tarefaVinculada?['data_fim'],
                                  );
                                  if (ordem.tolerancia == null ||
                                      fimItem == null ||
                                      !SapToleranciaRegras
                                          .ordemComFimForaTolerancia(
                                        ordem,
                                        fimItem,
                                      )) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: EdgeInsets.only(top: spacing.xs),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: ForaToleranciaBadge(
                                        tolerancia: ordem.tolerancia!,
                                        fimTarefa: fimItem,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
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

/// Diálogo visual puro de detalhes da Ordem SAP, reutilizado pelo fluxo normal
/// de [OrdemView] e testável de forma determinística sem dependências de serviço.
class OrdemDetalhesDialog extends StatelessWidget {
  final Ordem ordem;
  final String Function(DateTime date) formatDate;
  final VoidCallback onCopyOrdem;

  const OrdemDetalhesDialog({
    super.key,
    required this.ordem,
    required this.formatDate,
    required this.onCopyOrdem,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isClaro = _isOrdemTemaClaroAtivo(context);

    if (!isClaro) {
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r12),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Detalhes da Ordem: ${ordem.ordem}',
                style: typography.sectionTitle,
              ),
            ),
            IconButton(
              icon: Icon(Icons.copy, size: 18, color: colors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onCopyOrdem,
              tooltip: 'Copiar ordem',
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildOrdemInfoRow(context, 'Ordem', ordem.ordem),
              _buildOrdemInfoRow(context, 'Tipo', ordem.tipo),
              _buildOrdemInfoRow(context, 'Status Sistema', ordem.statusSistema),
              _buildOrdemInfoRow(context, 'Status Usuário', ordem.statusUsuario),
              _buildOrdemInfoRow(context, 'Texto Breve', ordem.textoBreve),
              _buildOrdemInfoRow(
                context,
                'Denominação Local',
                ordem.denominacaoLocalInstalacao,
              ),
              _buildOrdemInfoRow(
                context,
                'Denominação Objeto',
                ordem.denominacaoObjeto,
              ),
              _buildOrdemInfoRow(
                context,
                'Local Instalação',
                ordem.localInstalacao,
              ),
              _buildOrdemInfoRow(context, 'Local', ordem.local),
              _buildOrdemInfoRow(context, 'Código SI', ordem.codigoSI),
              _buildOrdemInfoRow(context, 'GPM', ordem.gpm),
              if (ordem.inicioBase != null)
                _buildOrdemInfoRow(
                  context,
                  'Início Base',
                  formatDate(ordem.inicioBase!),
                ),
              if (ordem.fimBase != null)
                _buildOrdemInfoRow(
                  context,
                  'Fim Base',
                  formatDate(ordem.fimBase!),
                ),
              if (ordem.dataImportacao != null)
                _buildOrdemInfoRow(
                  context,
                  'Data Importação',
                  formatDate(ordem.dataImportacao!),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Fechar', style: TextStyle(color: colors.primary)),
          ),
        ],
      );
    }

    final mediaWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final isCompactDialog = mediaWidth < TFBreakpoints.sm;
    final stackDialogRows = isCompactDialog || textScale >= 1.3;

    Widget detailRow(String label, String? value) => _buildOrdemInfoRow(
          context,
          label,
          value,
          claroStyle: true,
          stacked: stackDialogRows,
        );

    return AlertDialog(
      key: ValueKey('ordem_detalhe_dialog_${ordem.id}'),
      backgroundColor: colors.surface,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompactDialog ? spacing.md : spacing.xxl,
        vertical: spacing.lg,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r12),
        side: BorderSide(color: colors.borderDefault),
      ),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              'Detalhes da Ordem: ${ordem.ordem}',
              style: typography.sectionTitle.copyWith(color: colors.textPrimary),
              softWrap: true,
            ),
          ),
          SizedBox(width: spacing.xs),
          IconButton(
            key: ValueKey('ordem_detalhe_copy_${ordem.id}'),
            icon: Icon(Icons.copy, size: 18, color: colors.primary),
            padding: EdgeInsets.all(spacing.sm),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: onCopyOrdem,
            tooltip: 'Copiar ordem',
          ),
        ],
      ),
      content: SizedBox(
        width: isCompactDialog ? double.maxFinite : 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              detailRow('Ordem', ordem.ordem),
              detailRow('Tipo', ordem.tipo),
              detailRow('Status Sistema', ordem.statusSistema),
              detailRow('Status Usuário', ordem.statusUsuario),
              detailRow('Texto Breve', ordem.textoBreve),
              detailRow('Denominação Local', ordem.denominacaoLocalInstalacao),
              detailRow('Denominação Objeto', ordem.denominacaoObjeto),
              detailRow('Local Instalação', ordem.localInstalacao),
              detailRow('Local', ordem.local),
              detailRow('Código SI', ordem.codigoSI),
              detailRow('GPM', ordem.gpm),
              if (ordem.inicioBase != null)
                detailRow('Início Base', formatDate(ordem.inicioBase!)),
              if (ordem.fimBase != null)
                detailRow('Fim Base', formatDate(ordem.fimBase!)),
              if (ordem.dataImportacao != null)
                detailRow('Data Importação', formatDate(ordem.dataImportacao!)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: ValueKey('ordem_detalhe_fechar_${ordem.id}'),
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: colors.primary,
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
          ),
          child: Text(
            'Fechar',
            style: typography.labelLarge.copyWith(color: colors.primary),
          ),
        ),
      ],
    );
  }
}

