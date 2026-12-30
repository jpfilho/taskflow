import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../design_system/taskflow_design_system.dart';
import '../design_system/components/inputs/tf_periodo_picker.dart';
import '../utils/clipboard_helper.dart';
import '../utils/file_export_helper.dart';
import '../models/nota_sap.dart';
import '../services/nota_sap_service.dart';
import '../utils/responsive.dart';
import 'task_form_dialog.dart';
import 'task_selection_dialog.dart';
import '../services/task_service.dart';
import '../services/nota_sap_grupo_service.dart';
import '../models/task.dart';
import '../models/status.dart';
import '../services/status_service.dart';
import '../services/auth_service_simples.dart';
import '../services/executor_service.dart';
import '../models/executor.dart';
import 'task_view_dialog.dart';
import 'multi_select_filter_dialog.dart';
import 'notas_sap_calendar_view.dart';
import 'notas_sap_dashboard_view.dart';
import 'gantt_chart.dart';
import 'resizable_panel.dart';
import 'common/sap_table_style.dart';
import 'nota_analise_workspace.dart';
import 'planejamento_macro/planejamento_macro_view.dart';
import '../models/nota_sap_analise.dart';
import '../services/nota_sap_analise_service.dart';
import 'nota_workspace/nota_analise_badge.dart';
import '../models/nota_sap_tag.dart';
import '../services/nota_sap_tag_service.dart';
import 'nota_workspace/nota_tags_admin_dialog.dart';
import 'previsao_dialog.dart';
import '../services/carteira_service.dart';
import '../services/screen_filter_cache_service.dart';
import '../models/equipe.dart';
import '../services/equipe_service.dart';
import '../services/theme_service.dart';
import '../services/sap_robo_sync_service.dart';
import 'common/sap_robo_sync_badge.dart';
import 'sap_tolerancia_icon.dart';

class NotasSAPView extends StatefulWidget {
  final DateTime? mesReferenciaProgramacao;
  final String? searchQuery;
  final String? modoVisualizacao;
  final ValueChanged<String>? onModoChange;
  final NotaSAPService? notaSapService;
  final NotaSapAnaliseService? analiseService;
  final NotaSapTagService? tagService;
  final List<NotaSAP>? notasIniciais;
  final Map<String, List<Map<String, dynamic>>>? notasProgramadasIniciais;
  final VoidCallback? onConsultaNotas;
  final DateTime Function()? clock;

  const NotasSAPView({
    super.key,
    this.mesReferenciaProgramacao,
    this.searchQuery,
    this.modoVisualizacao,
    this.onModoChange,
    this.notaSapService,
    this.analiseService,
    this.tagService,
    this.notasIniciais,
    this.notasProgramadasIniciais,
    this.onConsultaNotas,
    this.clock,
  });

  @override
  State<NotasSAPView> createState() => _NotasSAPViewState();
}

class _NotasSAPViewState extends State<NotasSAPView> {
  NotaSAPService? _serviceInstance;
  NotaSAPService get _service =>
      _serviceInstance ??= widget.notaSapService ?? NotaSAPService();
  StatusService? _statusServiceInstance;
  StatusService get _statusService => _statusServiceInstance ??= StatusService();
  NotaSapAnaliseService? _analiseServiceInstance;
  NotaSapAnaliseService get _analiseService =>
      _analiseServiceInstance ??= widget.analiseService ?? NotaSapAnaliseService();
  NotaSapTagService? _tagServiceInstance;
  NotaSapTagService get _tagService =>
      _tagServiceInstance ??= widget.tagService ?? NotaSapTagService();
  bool get _usaListaEmMemoria => widget.notasIniciais != null;
  List<NotaSAP> _notasOriginaisEmMemoria = [];
  List<NotaSAP> _notasBaseCarregadas = [];
  List<NotaSAP> _notasFiltradasSemAposTolerancia = [];
  bool _listaInicialCarregada = false;
  DateTimeRange? _filtroPeriodoVencimento;
  Map<String, List<NotaSapTag>> _tagsMap = {};
  Set<String> _filtroTags = {};
  List<String> _tagsDisponiveisParaFiltro = [];
  Map<String, NotaSapResumoAnalise> _resumosAnalise = {};
  String? _filtroAnaliseStatus; // null = todas, 'sem_analise', 'em_analise', 'aguardando_informacao', 'concluida', 'cancelada'
  bool _filtroComAnexos = false;
  bool _filtroComComentarios = false;
  bool _filtroComMateriais = false;
  String? _filtroCentroTrabalho;
  String? _filtroStatusSistema;
  List<NotaSAP> _notas = [];
  List<NotaSAP> _todasNotas = []; // Todas as notas para calcular estatísticas
  Set<String> _notasProgramadasIds = {}; // IDs das notas vinculadas a tarefas
  Map<String, List<Map<String, dynamic>>> _notasProgramadasInfo = {}; // Lista de vinculações por nota
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = false;
  bool _falhaConsultaNotas = false;
  int _consultaNotas = 0;
  int _roboSyncRefreshSeq = 0;

  bool _consultaNotasValida(int consulta) => mounted && consulta == _consultaNotas;
  final Set<String> _notasVinculando = {}; // IDs das notas que estão sendo vinculadas
  bool _desvinculandoNotas = false;
  Set<String> _notasSelecionadas = {}; // IDs das notas selecionadas para vinculação múltipla
  String? _filtroTipoNota = 'abertas'; // null = todas, 'abertas' = abertas, 'concluidas' = concluídas
  String? _filtroProgramacao; // null = todas, 'programadas' = programadas, 'nao_programadas' = não programadas
  bool _filtroAposTolerancia = false;
  Set<String> _filtroLocais = {}; // Multi-seleção para LOCAL
  Set<String> _filtroSalas = {}; // Multi-seleção para SALA
  Set<String> _filtroTipos = {}; // Multi-seleção para TIPO
  Set<String> _filtroNotas = {}; // Multi-seleção para NOTA
  Set<String> _filtroPrioridades = {}; // Multi-seleção para PRIORIDADE
  Set<String> _filtroStatusUsuario = {}; // Multi-seleção para STATUS USUARIO
  Set<String> _filtroResponsaveis = {}; // Multi-seleção para RESPONSAVEL
  Set<String> _filtroGPMs = {}; // Multi-seleção para GPM
  Set<String> _filtroStatusTarefa = {}; // Multi-seleção para STATUS da TAREFA
  Set<String> _filtroEquipesTarefa = {}; // Multi-seleção para EQUIPES da TAREFA
  Set<String> _filtroExecutoresTarefa = {}; // Multi-seleção para EXECUTORES da TAREFA
  bool _filtrosExpandidos = false;
  int _totalNotas = 0;
  int _paginaAtual = 0;
  int _itensPorPagina = SapTableStyle.defaultRowsPerPage;
  List<String> _locaisDisponiveis = [];
  List<String> _salasDisponiveis = [];
  List<String> _tiposDisponiveis = [];
  List<String> _notasDisponiveis = [];
  List<String> _prioridadesDisponiveis = [];
  List<String> _statusUsuarioDisponiveis = [];
  List<String> _responsaveisDisponiveis = [];
  List<String> _gpmsDisponiveis = [];
  List<String> _statusTarefaDisponiveis = [];
  List<String> _equipesTarefaDisponiveis = [];
  List<String> _executoresTarefaDisponiveis = [];
  List<Equipe> _todasEquipes = [];
  List<Executor> _todosExecutoresPerfil = [];
  bool _visualizacaoTabela = true; // false = cards, true = tabela
  String _modoVisualizacao = 'tabela'; // 'tabela', 'cards', 'calendario', 'dashboard'
  String? _tipoFiltro; // null = todos, 'vegetacao', 'trator', 'manutencao'
  int _contadorVegetacao = 0;
  int _contadorTrator = 0;
  int _contadorManutencao = 0;
  String _searchQuery = ''; // Termo de busca do HeaderBar
  List<NotaSAP> _todasNotasOrdenadas = []; // Todas as notas ordenadas (para paginação)
  bool _ordenacaoAscendente = true; // Direção da ordenação
  int _sortColumnIndex = 9; // Coluna de ordenação: 9 = Prazo (padrão)
  bool _canEditTasks = false; // Permissão para criar/editar tarefas
  bool _canEditTasksChecked = false; // Indica se a permissão já foi verificada
  bool _isCheckingTaskPermission = false; // Evita múltiplas verificações simultâneas
  bool _temSegmentoLinhasTransmissao = false; // Indica se o usuário tem o segmento "Linhas de Transmissão"
  AuthServiceSimples? _authServiceInstance;
  AuthServiceSimples get _authService =>
      _authServiceInstance ??= AuthServiceSimples();
  AuthServiceSimples? get _authServiceOrNull =>
      _usaListaEmMemoria ? null : _authService;
  ExecutorService? _executorServiceInstance;
  ExecutorService get _executorService =>
      _executorServiceInstance ??= ExecutorService();
  bool _exibirGantt = false;
  GanttScale _ganttScale = GanttScale.daily;
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final ScrollController _ganttVerticalScrollController = ScrollController();
  bool _isScrolling = false;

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
    int count = _filtroLocais.length +
        _filtroSalas.length +
        _filtroTipos.length +
        _filtroNotas.length +
        _filtroPrioridades.length +
        _filtroStatusUsuario.length +
        _filtroResponsaveis.length +
        _filtroGPMs.length +
        _filtroStatusTarefa.length +
        _filtroEquipesTarefa.length +
        _filtroExecutoresTarefa.length +
        _filtroTags.length;
    if (_tipoFiltro != null) count++;
    if (_filtroAposTolerancia) count++;
    if (_filtroPeriodoVencimento != null) count++;
    if (_filtroAnaliseStatus != null) count++;
    if (_filtroComAnexos) count++;
    if (_filtroComComentarios) count++;
    if (_filtroComMateriais) count++;
    if (_filtroCentroTrabalho != null && _filtroCentroTrabalho!.trim().isNotEmpty) {
      count++;
    }
    if (_filtroStatusSistema != null && _filtroStatusSistema!.trim().isNotEmpty) {
      count++;
    }
    return count;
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

  static List<String>? _sanitizeSetParaQuery(
    Set<String> values,
    String fallbackLabel,
  ) {
    if (values.isEmpty || values.contains(fallbackLabel)) return null;
    return values.toList();
  }

  List<NotaSAP> _aplicarFiltrosCamposDashboard(List<NotaSAP> lista) {
    var result = lista;
    if (_filtroLocais.isNotEmpty) {
      result = result
          .where((n) => _valorCampoCorresponde(n.local, _filtroLocais, 'Sem Local'))
          .toList();
    }
    if (_filtroTipos.isNotEmpty) {
      result = result
          .where((n) => _valorCampoCorresponde(n.tipo, _filtroTipos, 'Sem Tipo'))
          .toList();
    }
    if (_filtroPrioridades.isNotEmpty) {
      result = result
          .where((n) => _valorCampoCorresponde(
                n.textPrioridade,
                _filtroPrioridades,
                'Sem Prioridade',
              ))
          .toList();
    }
    if (_filtroGPMs.isNotEmpty) {
      result = result
          .where((n) => _valorCampoCorresponde(n.gpm, _filtroGPMs, 'Sem GPM'))
          .toList();
    }
    if (_filtroStatusSistema != null && _filtroStatusSistema!.trim().isNotEmpty) {
      result = result
          .where((n) => _statusSistemaCorresponde(n.statusSistema, _filtroStatusSistema!))
          .toList();
    }
    return result;
  }

  static String _labelTipoFiltro(String? tipoFiltro) {
    switch (tipoFiltro) {
      case 'vegetacao':
        return 'Vegetação (PD)';
      case 'trator':
        return 'Trator (TR)';
      case 'manutencao':
        return 'Manutenção (MT)';
      default:
        return '';
    }
  }

  Widget _buildTipoFiltroAtivoChip() {
    final rotulo = _labelTipoFiltro(_tipoFiltro);
    if (rotulo.isEmpty) return const SizedBox.shrink();
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final fg = isDark ? Colors.white : accent;

    return Container(
      key: const ValueKey('notas_filtro_tipo_ativo_chip'),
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
          Text(
            'Tipo: $rotulo',
            style: typography.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Remover filtro $rotulo',
            child: InkWell(
              key: const ValueKey('notas_badge_limpar_tipo_filtro'),
              onTap: () {
                setState(() {
                  _tipoFiltro = null;
                  _paginaAtual = 0;
                });
                _saveSavedFilters();
                _loadNotas();
                _loadTodasNotasParaEstatisticas();
              },
              borderRadius: BorderRadius.circular(TFRadius.r4),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.close, size: 14, color: fg),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Retorna true se todas as listas de opções dos filtros estão vazias.
  /// Usado para recarregar filtros ao expandir o painel no mobile.
  bool _opcoesFiltrosEstaoVazias() {
    return _locaisDisponiveis.isEmpty &&
        _salasDisponiveis.isEmpty &&
        _tiposDisponiveis.isEmpty &&
        _notasDisponiveis.isEmpty &&
        _prioridadesDisponiveis.isEmpty &&
        _statusUsuarioDisponiveis.isEmpty &&
        _responsaveisDisponiveis.isEmpty &&
        _gpmsDisponiveis.isEmpty &&
        _statusTarefaDisponiveis.isEmpty &&
        _equipesTarefaDisponiveis.isEmpty &&
        _executoresTarefaDisponiveis.isEmpty &&
        _tagsDisponiveisParaFiltro.isEmpty;
  }

  List<String> _getOpcoesParaFiltro(String label) {
    switch (label) {
      case 'Local':
        return _locaisDisponiveis;
      case 'Sala':
        return _salasDisponiveis;
      case 'Tipo':
        return _tiposDisponiveis;
      case 'Nota':
        return _notasDisponiveis;
      case 'Prioridade':
        return _prioridadesDisponiveis;
      case 'Status Usuário':
        return _statusUsuarioDisponiveis;
      case 'Responsável':
        return _responsaveisDisponiveis;
      case 'GPM':
        return _gpmsDisponiveis;
      case 'Status (Tarefa)':
        return _statusTarefaDisponiveis;
      case 'Equipe (Tarefa)':
        return _equipesTarefaDisponiveis;
      case 'Executor (Tarefa)':
        return _executoresTarefaDisponiveis;
      case 'Tags':
        return _tagsDisponiveisParaFiltro;
      default:
        return [];
    }
  }

  void _atualizarStatusTarefaDisponiveis() {
    final statusSet = <String>{};
    // Status vindos das notas carregadas
    statusSet.addAll(_todasNotasOrdenadas
        .map((n) => n.tarefaStatus)
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty));
    // Status vindos das notas programadas (tarefas)
    for (final entry in _notasProgramadasInfo.values) {
      for (final vinc in entry) {
        final tarefa = vinc['tarefa'] as Map<String, dynamic>?;
        final st = tarefa?['status'] as String?;
        if (st != null && st.trim().isNotEmpty) statusSet.add(st.trim());
      }
    }
    // Se ainda vazio, usar lista padrão de códigos de status de tarefa
    if (statusSet.isEmpty) {
      statusSet.addAll({'ANDA', 'PROG', 'CONC', 'RPAR', 'CANC'});
    }

    setState(() {
      _statusTarefaDisponiveis = statusSet.toList()..sort();
    });
  }

  Future<void> _carregarEquipesSistema() async {
    try {
      final usuario = _authService.currentUser;
      List<Equipe> equipes = [];

      if (usuario != null && !usuario.isRoot && usuario.temPerfilConfigurado()) {
        equipes = await EquipeService().getEquipesPorPerfilUsuario(
          regionalIds: usuario.regionalIds,
          divisaoIds: usuario.divisaoIds,
          segmentoIds: usuario.segmentoIds,
        );
      } else {
        equipes = await EquipeService().getEquipesAtivas();
      }

      if (mounted) {
        setState(() {
          _todasEquipes = equipes;
        });
      }
    } catch (e) {
      debugPrint('⚠️ [NotasSAPView] Não foi possível carregar equipes do perfil do usuário: $e');
    }
  }

  Future<void> _carregarExecutoresSistema() async {
    try {
      final usuario = _authService.currentUser;
      List<Executor> executores = [];

      if (usuario != null && !usuario.isRoot && usuario.temPerfilConfigurado()) {
        executores = await _executorService.getExecutoresPorPerfilUsuario(
          regionalIds: usuario.regionalIds,
          divisaoIds: usuario.divisaoIds,
          segmentoIds: usuario.segmentoIds,
        );
      } else {
        executores = await _executorService.getExecutoresAtivos();
      }

      if (mounted) {
        setState(() {
          _todosExecutoresPerfil = executores;
        });
      }
    } catch (e) {
      debugPrint('⚠️ [NotasSAPView] Não foi possível carregar executores do perfil do usuário: $e');
    }
  }

  void _atualizarEquipesEExecutoresTarefaDisponiveis() {
    final usuario = _authService.currentUser;
    final temRestricaoPerfil = usuario != null && !usuario.isRoot && usuario.temPerfilConfigurado();

    final equipesSet = <String>{};
    final executoresSet = <String>{};

    // 1. Equipes do perfil do usuário
    for (final eq in _todasEquipes) {
      final n = eq.nome.trim();
      if (n.isNotEmpty) equipesSet.add(n);
      for (final ee in eq.executores) {
        final en = ee.executorNome.trim();
        if (en.isNotEmpty) executoresSet.add(en);
      }
    }

    // 2. Executores do perfil do usuário
    for (final ex in _todosExecutoresPerfil) {
      final n = ex.nome.trim();
      if (n.isNotEmpty) executoresSet.add(n);
    }

    // Conjuntos para restringir estritamente pelo perfil quando houver restrição
    final Set<String> equipesPermitidas = temRestricaoPerfil
        ? _todasEquipes.map((e) => e.nome.trim().toLowerCase()).toSet()
        : const {};
    final Set<String> executoresPermitidos = temRestricaoPerfil
        ? {
            ..._todosExecutoresPerfil.map((e) => e.nome.trim().toLowerCase()),
            ..._todasEquipes.expand((eq) => eq.executores.map((ee) => ee.executorNome.trim().toLowerCase())),
          }
        : const {};

    // 3. Equipes e executores vinculados às tarefas das notas
    for (final entry in _notasProgramadasInfo.values) {
      for (final vinc in entry) {
        final tarefa = vinc['tarefa'] as Map<String, dynamic>?;
        if (tarefa == null) continue;

        // Validar tarefa pelo perfil (se houver regional/divisão gravada na tarefa)
        if (temRestricaoPerfil) {
          final tReg = tarefa['regional']?.toString().trim();
          final tDiv = tarefa['divisao']?.toString().trim();
          if (usuario.regionais.isNotEmpty && tReg != null && tReg.isNotEmpty) {
            if (!usuario.regionais.any((r) => r.toLowerCase() == tReg.toLowerCase())) continue;
          }
          if (usuario.divisoes.isNotEmpty && tDiv != null && tDiv.isNotEmpty) {
            if (!usuario.divisoes.any((d) => d.toLowerCase() == tDiv.toLowerCase())) continue;
          }
        }

        final rawExec = tarefa['executor']?.toString() ?? '';
        if (rawExec.isNotEmpty) {
          for (final part in rawExec.split(',')) {
            final t = part.trim();
            if (t.isNotEmpty) {
              if (!temRestricaoPerfil || executoresPermitidos.contains(t.toLowerCase())) {
                executoresSet.add(t);
              }
            }
          }
        }

        final listaExecs = tarefa['lista_executores'] as List?;
        if (listaExecs != null) {
          for (final e in listaExecs) {
            final s = e.toString().trim();
            if (s.isNotEmpty) {
              if (!temRestricaoPerfil || executoresPermitidos.contains(s.toLowerCase())) {
                executoresSet.add(s);
              }
            }
          }
        }

        final listaEqs = tarefa['lista_equipes'] as List?;
        if (listaEqs != null) {
          for (final eq in listaEqs) {
            final s = eq.toString().trim();
            if (s.isNotEmpty) {
              if (!temRestricaoPerfil || equipesPermitidas.contains(s.toLowerCase())) {
                equipesSet.add(s);
              }
            }
          }
        }

        final listaEqExecs = tarefa['lista_equipes_executores'] as List?;
        if (listaEqExecs != null) {
          for (final ee in listaEqExecs) {
            final s = ee.toString().trim();
            if (s.isNotEmpty) {
              if (!temRestricaoPerfil || executoresPermitidos.contains(s.toLowerCase())) {
                executoresSet.add(s);
              }
            }
          }
        }
      }
    }

    setState(() {
      _equipesTarefaDisponiveis = equipesSet.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      _executoresTarefaDisponiveis = executoresSet.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    });
  }

  Future<void> _copiarNota(String notaNumero) async {
    await ClipboardHelper.copyAndNotify(
      context,
      notaNumero,
      successMessage: 'Nota copiada!',
      errorMessage: 'Não foi possível copiar a nota.',
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void initState() {
    super.initState();
    _sincronizarScrolls();
    if (widget.modoVisualizacao != null) {
      _modoVisualizacao = widget.modoVisualizacao!;
      _visualizacaoTabela = widget.modoVisualizacao == 'tabela';
    }
    _searchQuery = widget.searchQuery ?? '';
    if (_usaListaEmMemoria) {
      _carregarNotasDaListaEmMemoria(
        widget.notasIniciais!,
        notifySetState: false,
      );
    } else {
      _loadTaskEditPermission();
      _verificarSegmentoLinhasTransmissao();
      _loadStatus();
      _initAndLoadNotas();
    }
  }

  static bool _mesmaListaNotas(List<NotaSAP>? a, List<NotaSAP>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].nota != b[i].nota) return false;
    }
    return true;
  }

  void _carregarNotasDaListaEmMemoria(
    List<NotaSAP> notas, {
    bool notifySetState = true,
  }) {
    _notasOriginaisEmMemoria = List<NotaSAP>.from(notas);
    if (widget.notasProgramadasIniciais != null) {
      _notasProgramadasInfo = {
        for (final entry in widget.notasProgramadasIniciais!.entries)
          entry.key: List<Map<String, dynamic>>.from(entry.value),
      };
      _notasProgramadasIds = widget.notasProgramadasIniciais!.keys.toSet();
    }
    _popularOpcoesFiltrosDaLista(_notasOriginaisEmMemoria, notifySetState: false);
    _aplicarFiltrosEmMemoria(notifySetState: notifySetState);
  }

  void _popularOpcoesFiltrosDaLista(
    List<NotaSAP> base, {
    bool notifySetState = true,
  }) {
    List<String> distinctSorted(Iterable<String?> values) {
      final set = values
          .whereType<String>()
          .map((v) => v.trim())
          .where((v) => v.isNotEmpty)
          .toSet();
      final list = set.toList()..sort();
      return list;
    }

    void assign() {
      _locaisDisponiveis = distinctSorted(base.map((n) => n.local));
      _salasDisponiveis = distinctSorted(base.map((n) => n.sala));
      _tiposDisponiveis = distinctSorted(base.map((n) => n.tipo));
      _notasDisponiveis = distinctSorted(base.map((n) => n.nota));
      _prioridadesDisponiveis = distinctSorted(base.map((n) => n.textPrioridade));
      _statusUsuarioDisponiveis = distinctSorted(base.map((n) => n.statusUsuario));
      _responsaveisDisponiveis = distinctSorted(base.map((n) => n.denominacaoExecutor));
      _gpmsDisponiveis = distinctSorted(base.map((n) => n.gpm));
      _statusTarefaDisponiveis = distinctSorted(base.map((n) => n.tarefaStatus));
    }

    if (notifySetState && mounted) {
      setState(assign);
    } else {
      assign();
    }
  }

  List<NotaSAP> _filtrarNotasLocaisEmMemoria(List<NotaSAP> origem) {
    var lista = List<NotaSAP>.from(origem);

    if (_filtroTipoNota == 'abertas') {
      lista = lista.where((n) => n.estaAberta).toList();
    } else if (_filtroTipoNota == 'concluidas') {
      lista = lista.where((n) => n.estaConcluida).toList();
    }

    if (_filtroLocais.isNotEmpty) {
      lista = lista
          .where((n) => _valorCampoCorresponde(n.local, _filtroLocais, 'Sem Local'))
          .toList();
    }
    if (_filtroSalas.isNotEmpty) {
      lista = lista.where((n) => n.sala != null && _filtroSalas.contains(n.sala)).toList();
    }
    if (_filtroTipos.isNotEmpty) {
      lista = lista
          .where((n) => _valorCampoCorresponde(n.tipo, _filtroTipos, 'Sem Tipo'))
          .toList();
    }
    if (_filtroNotas.isNotEmpty) {
      lista = lista.where((n) => _filtroNotas.contains(n.nota)).toList();
    }
    if (_filtroPrioridades.isNotEmpty) {
      lista = lista
          .where((n) => _valorCampoCorresponde(
                n.textPrioridade,
                _filtroPrioridades,
                'Sem Prioridade',
              ))
          .toList();
    }
    if (_filtroStatusUsuario.isNotEmpty) {
      lista = lista
          .where((n) => n.statusUsuario != null && _filtroStatusUsuario.contains(n.statusUsuario))
          .toList();
    }
    if (_filtroResponsaveis.isNotEmpty) {
      lista = lista
          .where((n) =>
              n.denominacaoExecutor != null &&
              _filtroResponsaveis.contains(n.denominacaoExecutor))
          .toList();
    }
    if (_filtroGPMs.isNotEmpty) {
      lista = lista
          .where((n) => _valorCampoCorresponde(n.gpm, _filtroGPMs, 'Sem GPM'))
          .toList();
    }
    if (_filtroStatusSistema != null && _filtroStatusSistema!.trim().isNotEmpty) {
      lista = lista
          .where((n) => _statusSistemaCorresponde(n.statusSistema, _filtroStatusSistema!))
          .toList();
    }

    if (_filtroProgramacao != null) {
      lista = lista.where((nota) {
        final isProgramada = _notasProgramadasIds.contains(nota.id) ||
            (nota.tarefaId != null && nota.tarefaId!.isNotEmpty);
        if (_filtroProgramacao == 'programadas') {
          return isProgramada;
        } else if (_filtroProgramacao == 'nao_programadas') {
          return !isProgramada;
        }
        return true;
      }).toList();
    }

    if (_tipoFiltro != null) {
      lista = lista.where((nota) {
        final descricao = nota.descricao?.toUpperCase() ?? '';
        switch (_tipoFiltro) {
          case 'vegetacao':
            return descricao.startsWith('PD');
          case 'trator':
            return descricao.startsWith('TR');
          case 'manutencao':
            return descricao.startsWith('MT');
          default:
            return true;
        }
      }).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final lowerQuery = _searchQuery.toLowerCase();
      lista = lista.where((nota) {
        return (nota.nota.toLowerCase().contains(lowerQuery)) ||
            (nota.ordem?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.descricao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.localInstalacao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.local?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tipo?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.textPrioridade?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.statusUsuario?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.denominacaoExecutor?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.gpm?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.statusSistema?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.centroTrabalhoResponsavel?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.equipamento?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tarefaStatus?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tarefaNome?.toLowerCase().contains(lowerQuery) ?? false);
      }).toList();
    }

    if (_filtroAnaliseStatus != null ||
        _filtroComAnexos ||
        _filtroComComentarios ||
        _filtroComMateriais) {
      lista = _aplicarFiltrosAnaliseEmMemoria(lista);
    }
    lista = _aplicarFiltroCentroTrabalho(lista);
    lista = _aplicarFiltrosTarefasVinculadas(lista);
    lista = _aplicarFiltroPeriodoVencimento(lista);
    _notasFiltradasSemAposTolerancia = List<NotaSAP>.from(lista);
    if (_filtroAposTolerancia) {
      lista = lista.where(_notaEstaAposTolerancia).toList();
    }
    return lista;
  }

  void _aplicarFiltrosEmMemoria({bool notifySetState = true}) {
    final filtradas = _filtrarNotasLocaisEmMemoria(_notasOriginaisEmMemoria);
    _ordenarNotas(filtradas);

    final total = filtradas.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, _itensPorPagina);
    final paginaAjustada = _paginaAtual.clamp(0, totalPaginas - 1);
    final inicio = paginaAjustada * _itensPorPagina;
    final fim = (inicio + _itensPorPagina).clamp(0, total);
    final pagina = inicio < total ? filtradas.sublist(inicio, fim) : <NotaSAP>[];

    void assign() {
      _contadorVegetacao = filtradas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('PD'))
          .length;
      _contadorTrator = filtradas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('TR'))
          .length;
      _contadorManutencao = filtradas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('MT'))
          .length;
      _todasNotasOrdenadas = filtradas;
      _todasNotas = List<NotaSAP>.from(filtradas);
      _paginaAtual = paginaAjustada;
      _notas = pagina;
      _totalNotas = total;
      _isLoading = false;
      _falhaConsultaNotas = false;
      _listaInicialCarregada = true;
    }

    if (notifySetState && mounted) {
      setState(assign);
    } else {
      assign();
    }
  }

  static const String _filterCacheKey = 'notas_sap';

  Future<void> _initAndLoadNotas() async {
    await _restoreSavedFilters();
    if (!mounted) return;
    _loadNotas();
  }

  Future<void> _restoreSavedFilters() async {
    final saved = await ScreenFilterCacheService.instance.loadFilters(
      _filterCacheKey,
    );
    if (saved == null || !mounted) return;
    setState(() {
      if (saved.containsKey('filtroTipoNota')) {
        _filtroTipoNota = ScreenFilterCacheService.readNullableString(
          saved,
          'filtroTipoNota',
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
      if (saved.containsKey('tipoFiltro')) {
        _tipoFiltro = ScreenFilterCacheService.readNullableString(
          saved,
          'tipoFiltro',
        );
      }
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
      _filtroNotas = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroNotas',
      );
      _filtroPrioridades = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroPrioridades',
      );
      _filtroStatusUsuario = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroStatusUsuario',
      );
      _filtroResponsaveis = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroResponsaveis',
      );
      _filtroGPMs = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroGPMs',
      );
      _filtroStatusTarefa = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroStatusTarefa',
      );
      _filtroEquipesTarefa = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroEquipesTarefa',
      );
      _filtroExecutoresTarefa = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroExecutoresTarefa',
      );
      _filtroTags = ScreenFilterCacheService.readStringSet(
        saved,
        'filtroTags',
      );
      _filtroAnaliseStatus = _normalizarFiltroAnaliseStatus(
        ScreenFilterCacheService.readNullableString(
          saved,
          'filtroAnaliseStatus',
        ),
      );
      _filtroComAnexos = ScreenFilterCacheService.readBool(
        saved,
        'filtroComAnexos',
      );
      _filtroComComentarios = ScreenFilterCacheService.readBool(
        saved,
        'filtroComComentarios',
      );
      _filtroComMateriais = ScreenFilterCacheService.readBool(
        saved,
        'filtroComMateriais',
      );
      _filtroCentroTrabalho = ScreenFilterCacheService.readNullableString(
        saved,
        'filtroCentroTrabalho',
      );
      _filtroStatusSistema = ScreenFilterCacheService.readNullableString(
        saved,
        'filtroStatusSistema',
      );
      _filtrosExpandidos = ScreenFilterCacheService.readBool(
        saved,
        'filtrosExpandidos',
      );
      _filtroPeriodoVencimento = _lerPeriodoSalvo(
        saved,
        'filtroPeriodoVencimentoInicio',
        'filtroPeriodoVencimentoFim',
      );
    });
    if (_filtrosExpandidos && _opcoesFiltrosEstaoVazias()) {
      _loadFiltros();
    }
  }

  void _saveSavedFilters() {
    if (_usaListaEmMemoria) return;
    ScreenFilterCacheService.instance.saveFilters(_filterCacheKey, {
      'filtroTipoNota': _filtroTipoNota,
      'filtroProgramacao': _filtroProgramacao,
      'filtroAposTolerancia': _filtroAposTolerancia,
      'tipoFiltro': _tipoFiltro,
      'filtroLocais': _filtroLocais.toList(),
      'filtroSalas': _filtroSalas.toList(),
      'filtroTipos': _filtroTipos.toList(),
      'filtroNotas': _filtroNotas.toList(),
      'filtroPrioridades': _filtroPrioridades.toList(),
      'filtroStatusUsuario': _filtroStatusUsuario.toList(),
      'filtroResponsaveis': _filtroResponsaveis.toList(),
      'filtroGPMs': _filtroGPMs.toList(),
      'filtroStatusTarefa': _filtroStatusTarefa.toList(),
      'filtroEquipesTarefa': _filtroEquipesTarefa.toList(),
      'filtroExecutoresTarefa': _filtroExecutoresTarefa.toList(),
      'filtroTags': _filtroTags.toList(),
      'filtroAnaliseStatus': _filtroAnaliseStatus,
      'filtroComAnexos': _filtroComAnexos,
      'filtroComComentarios': _filtroComComentarios,
      'filtroComMateriais': _filtroComMateriais,
      'filtroCentroTrabalho': _filtroCentroTrabalho,
      'filtroStatusSistema': _filtroStatusSistema,
      'filtrosExpandidos': _filtrosExpandidos,
      'filtroPeriodoVencimentoInicio': _filtroPeriodoVencimento != null
          ? _formatIsoDate(_filtroPeriodoVencimento!.start)
          : null,
      'filtroPeriodoVencimentoFim': _filtroPeriodoVencimento != null
          ? _formatIsoDate(_filtroPeriodoVencimento!.end)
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

  static const Set<String> _analiseStatusDropdownValues = {
    'sem_analise',
    'em_analise',
    'aguardando_informacao',
    'concluida',
    'cancelada',
  };

  static String? _normalizarFiltroAnaliseStatus(String? status) {
    final cleaned = status?.trim();
    if (cleaned == null || cleaned.isEmpty) return null;
    switch (cleaned) {
      case 'sem_analise':
      case 'nao_iniciada':
      case 'naoIniciada':
        return 'sem_analise';
      case 'em_analise':
      case 'emAnalise':
        return 'em_analise';
      case 'aguardando_informacao':
      case 'aguardandoInformacao':
        return 'aguardando_informacao';
      case 'concluida':
        return 'concluida';
      case 'cancelada':
        return 'cancelada';
      default:
        return cleaned;
    }
  }

  static bool _statusAnaliseCorresponde(
    NotaSapResumoAnalise? resumo,
    String filtroStatus,
  ) {
    final normalizado = _normalizarFiltroAnaliseStatus(filtroStatus);
    switch (normalizado) {
      case 'sem_analise':
        return resumo == null || resumo.status == NotaAnaliseStatus.naoIniciada;
      case 'em_analise':
        return resumo?.status == NotaAnaliseStatus.emAnalise;
      case 'aguardando_informacao':
        return resumo?.status == NotaAnaliseStatus.aguardandoInformacao;
      case 'concluida':
        return resumo?.status == NotaAnaliseStatus.concluida;
      case 'cancelada':
        return resumo?.status == NotaAnaliseStatus.cancelada;
      default:
        return resumo?.status.name == filtroStatus;
    }
  }

  List<NotaSAP> _aplicarFiltrosAnaliseEmMemoria(List<NotaSAP> lista) {
    return lista.where((nota) {
      final resumo = _resumosAnalise[nota.id];

      if (_filtroAnaliseStatus != null &&
          !_statusAnaliseCorresponde(resumo, _filtroAnaliseStatus!)) {
        return false;
      }
      if (_filtroComAnexos && (resumo == null || resumo.totalAnexos == 0)) {
        return false;
      }
      if (_filtroComComentarios && (resumo == null || resumo.totalComentarios == 0)) {
        return false;
      }
      if (_filtroComMateriais && (resumo == null || resumo.totalMateriais == 0)) {
        return false;
      }
      return true;
    }).toList();
  }

  List<NotaSAP> _aplicarFiltroCentroTrabalho(List<NotaSAP> lista) {
    final alvo = _filtroCentroTrabalho?.trim();
    if (alvo == null || alvo.isEmpty) return lista;
    final alvoLower = alvo.toLowerCase();
    if (alvoLower == 'não informado' || alvoLower == 'nao informado') {
      return lista.where((nota) {
        final ct = nota.centroTrabalhoResponsavel?.trim() ?? '';
        return ct.isEmpty;
      }).toList();
    }
    return lista.where((nota) {
      final ct = nota.centroTrabalhoResponsavel?.trim().toLowerCase() ?? '';
      return ct == alvoLower;
    }).toList();
  }

  List<NotaSAP> _aplicarFiltroPeriodoVencimento(List<NotaSAP> lista) {
    if (_filtroPeriodoVencimento == null) return lista;
    return lista
        .where((nota) => _dataNoPeriodoCivil(nota.dataVencimento, _filtroPeriodoVencimento))
        .toList();
  }

  String _formatarPeriodo(DateTimeRange range) {
    final inicio = _dataCivil(range.start);
    final fim = _dataCivil(range.end);
    if (inicio == fim) {
      return _formatDate(inicio);
    }
    return '${_formatDate(inicio)} – ${_formatDate(fim)}';
  }

  void _reaplicarFiltrosLocaisSobreBaseCarregada() {
    var todasNotas = List<NotaSAP>.from(_notasBaseCarregadas);
    todasNotas = _aplicarFiltrosCamposDashboard(todasNotas);

    if (_filtroProgramacao != null) {
      todasNotas = todasNotas.where((nota) {
        final isProgramada = _notasProgramadasIds.contains(nota.id) ||
            (nota.tarefaId != null && nota.tarefaId!.isNotEmpty);
        if (_filtroProgramacao == 'programadas') {
          return isProgramada;
        } else if (_filtroProgramacao == 'nao_programadas') {
          return !isProgramada;
        }
        return true;
      }).toList();
    }

    if (_tipoFiltro != null) {
      todasNotas = todasNotas.where((nota) {
        final descricao = nota.descricao?.toUpperCase() ?? '';
        switch (_tipoFiltro) {
          case 'vegetacao':
            return descricao.startsWith('PD');
          case 'trator':
            return descricao.startsWith('TR');
          case 'manutencao':
            return descricao.startsWith('MT');
          default:
            return true;
        }
      }).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final lowerQuery = _searchQuery.toLowerCase();
      todasNotas = todasNotas.where((nota) {
        return (nota.nota.toLowerCase().contains(lowerQuery)) ||
            (nota.ordem?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.descricao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.localInstalacao?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.local?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tipo?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.textPrioridade?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.statusUsuario?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.denominacaoExecutor?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.gpm?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.statusSistema?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.centroTrabalhoResponsavel?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.equipamento?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tarefaStatus?.toLowerCase().contains(lowerQuery) ?? false) ||
            (nota.tarefaNome?.toLowerCase().contains(lowerQuery) ?? false);
      }).toList();
    }

    todasNotas = _aplicarFiltroCentroTrabalho(todasNotas);
    todasNotas = _aplicarFiltrosTarefasVinculadas(todasNotas);
    todasNotas = _aplicarFiltroPeriodoVencimento(todasNotas);
    _notasFiltradasSemAposTolerancia = List<NotaSAP>.from(todasNotas);
    if (_filtroAposTolerancia) {
      todasNotas = todasNotas.where(_notaEstaAposTolerancia).toList();
    }

    _ordenarNotas(todasNotas);

    final total = todasNotas.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, _itensPorPagina);
    final paginaAjustada = _paginaAtual.clamp(0, totalPaginas - 1);
    final inicio = paginaAjustada * _itensPorPagina;
    final fim = (inicio + _itensPorPagina).clamp(0, total);
    final pagina = inicio < total ? todasNotas.sublist(inicio, fim) : <NotaSAP>[];

    setState(() {
      _contadorVegetacao = todasNotas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('PD'))
          .length;
      _contadorTrator = todasNotas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('TR'))
          .length;
      _contadorManutencao = todasNotas
          .where((n) => (n.descricao?.toUpperCase() ?? '').startsWith('MT'))
          .length;
      _todasNotasOrdenadas = todasNotas;
      _todasNotas = List<NotaSAP>.from(todasNotas);
      _paginaAtual = paginaAjustada;
      _notas = pagina;
      _totalNotas = total;
    });

    if (_tableVerticalScrollController.hasClients) {
      _tableVerticalScrollController.jumpTo(0);
    }
  }

  void _aplicarAlteracaoPeriodoVencimento(DateTimeRange? novoPeriodo) {
    setState(() {
      _filtroPeriodoVencimento = novoPeriodo;
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    if (_usaListaEmMemoria) {
      _aplicarFiltrosEmMemoria();
      if (_tableVerticalScrollController.hasClients) {
        _tableVerticalScrollController.jumpTo(0);
      }
      return;
    }
    final temFiltroAssincrono = _filtroAnaliseStatus != null ||
        _filtroComAnexos ||
        _filtroComComentarios ||
        _filtroComMateriais ||
        _filtroTags.isNotEmpty;
    if (_listaInicialCarregada && !_isLoading && !_falhaConsultaNotas && !temFiltroAssincrono) {
      _reaplicarFiltrosLocaisSobreBaseCarregada();
    } else {
      _loadNotas();
    }
  }

  Future<void> _selecionarPeriodoVencimento() async {
    final hoje = widget.clock?.call() ?? DateTime.now();
    final initialRange = _filtroPeriodoVencimento ??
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

    _aplicarAlteracaoPeriodoVencimento(normalizado);
  }

  void _limparPeriodoVencimento() {
    if (_filtroPeriodoVencimento == null) return;
    _aplicarAlteracaoPeriodoVencimento(null);
  }

  static const String _tooltipPeriodoVencimento =
      'Filtra pelo vencimento da nota, que corresponde ao prazo calculado da nota.';

  Widget _buildPeriodoVencimentoFilterField() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final activeColor = isDark ? const Color(0xFF93C5FD) : accent;
    final isActive = _filtroPeriodoVencimento != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: _tooltipPeriodoVencimento,
          child: InkWell(
            key: const ValueKey('notas_filtro_periodo_vencimento'),
            onTap: _selecionarPeriodoVencimento,
            borderRadius: BorderRadius.circular(TFRadius.r8),
            child: InputDecorator(
              decoration: SapTableStyle.filterFieldDecoration(
                context,
                label: 'Vencimento da nota',
                isActive: isActive,
              ).copyWith(
                suffixIcon: Icon(
                  Icons.date_range,
                  size: 18,
                  color: isActive ? activeColor : colors.textPrimary,
                ),
              ),
              child: Text(
                isActive ? _formatarPeriodo(_filtroPeriodoVencimento!) : 'Todos',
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
              key: const ValueKey('notas_limpar_periodo_vencimento'),
              onPressed: _limparPeriodoVencimento,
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

  Widget _buildPeriodoVencimentoAtivoBadge() {
    final periodo = _filtroPeriodoVencimento;
    if (periodo == null) return const SizedBox.shrink();
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);
    final fg = isDark ? Colors.white : accent;
    final maxWidth = (MediaQuery.sizeOf(context).width - 24).clamp(180.0, 520.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Tooltip(
        message: _tooltipPeriodoVencimento,
        child: Container(
          key: const ValueKey('notas_periodo_vencimento_badge'),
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
                  onTap: _selecionarPeriodoVencimento,
                  borderRadius: BorderRadius.circular(TFRadius.r4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.date_range, size: 14, color: fg),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Vencimento da nota: ${_formatarPeriodo(periodo)}',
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
                  key: const ValueKey('notas_badge_limpar_periodo_vencimento'),
                  onTap: _limparPeriodoVencimento,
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

  void _toggleFiltroMesVencimentoDashboard(DateTimeRange range) {
    final inicio = _dataCivil(range.start);
    final fim = _dataCivil(range.end);
    final atual = _filtroPeriodoVencimento;
    final jaAtivo = atual != null &&
        _dataCivil(atual.start) == inicio &&
        _dataCivil(atual.end) == fim;
    _aplicarAlteracaoPeriodoVencimento(
      jaAtivo ? null : DateTimeRange(start: inicio, end: fim),
    );
  }

  void _recarregarAposFiltroDashboard({bool somenteSobreBase = false}) {
    if (_usaListaEmMemoria) {
      _aplicarFiltrosEmMemoria();
      if (_tableVerticalScrollController.hasClients) {
        _tableVerticalScrollController.jumpTo(0);
      }
      return;
    }
    final temFiltroAssincrono = _filtroAnaliseStatus != null ||
        _filtroComAnexos ||
        _filtroComComentarios ||
        _filtroComMateriais ||
        _filtroTags.isNotEmpty;
    if (somenteSobreBase &&
        _listaInicialCarregada &&
        !_isLoading &&
        !_falhaConsultaNotas &&
        !temFiltroAssincrono) {
      _reaplicarFiltrosLocaisSobreBaseCarregada();
    } else {
      _loadNotas();
      _loadTodasNotasParaEstatisticas();
    }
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
    _recarregarAposFiltroDashboard();
  }

  void _toggleFiltroStatusSistemaDashboard(String status) {
    setState(() {
      _filtroStatusSistema = (_filtroStatusSistema == status) ? null : status;
      _paginaAtual = 0;
    });
    _saveSavedFilters();
    _recarregarAposFiltroDashboard(somenteSobreBase: true);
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

  @override
  void dispose() {
    _tableVerticalScrollController.dispose();
    _tableHorizontalScrollController.dispose();
    _ganttVerticalScrollController.dispose();
    super.dispose();
  }

  Future<void> _verificarSegmentoLinhasTransmissao() async {
    try {
      final usuario = _authService.currentUser;
      if (usuario == null) {
        setState(() {
          _temSegmentoLinhasTransmissao = false;
        });
        return;
      }

      // Verificar se o usuário tem o segmento "Linhas de Transmissão"
      // Normalizar para comparação (remover acentos e converter para minúsculas)
      final temSegmento = usuario.segmentos.any((segmento) {
        final segmentoNormalizado = segmento
            .toLowerCase()
            .replaceAll('ã', 'a')
            .replaceAll('á', 'a')
            .replaceAll('à', 'a')
            .replaceAll('â', 'a')
            .replaceAll('é', 'e')
            .replaceAll('ê', 'e')
            .replaceAll('í', 'i')
            .replaceAll('ó', 'o')
            .replaceAll('ô', 'o')
            .replaceAll('ú', 'u')
            .replaceAll('ç', 'c');
        return segmentoNormalizado.contains('linhas') &&
            segmentoNormalizado.contains('transmissao');
      });

      setState(() {
        _temSegmentoLinhasTransmissao = temSegmento;
      });
    } catch (e) {
      print('❌ Erro ao verificar segmento Linhas de Transmissão: $e');
      setState(() {
        _temSegmentoLinhasTransmissao = false;
      });
    }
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
  void didUpdateWidget(NotasSAPView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.notasIniciais != null &&
            !_mesmaListaNotas(widget.notasIniciais, oldWidget.notasIniciais)) ||
        (widget.notasIniciais != null &&
            !identical(
              widget.notasProgramadasIniciais,
              oldWidget.notasProgramadasIniciais,
            ))) {
      _carregarNotasDaListaEmMemoria(widget.notasIniciais!);
    }
    // Atualizar busca quando o searchQuery mudar
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() {
        _searchQuery = widget.searchQuery ?? '';
        _paginaAtual = 0;
      });
      if (_usaListaEmMemoria) {
        _aplicarFiltrosEmMemoria();
      } else {
        _loadNotas();
        _loadTodasNotasParaEstatisticas();
      }
    }
    if (widget.modoVisualizacao != oldWidget.modoVisualizacao &&
        widget.modoVisualizacao != null) {
      setState(() {
        _modoVisualizacao = widget.modoVisualizacao!;
        _visualizacaoTabela = widget.modoVisualizacao == 'tabela';
      });
    }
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
      print('❌ Erro ao carregar status: $e');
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

  TFStatusSeverity _getTaskStatusSeverity(String? status) {
    if (status == null) return TFStatusSeverity.neutral;
    switch (status.toUpperCase()) {
      case 'CONC':
      case 'CONCLUÍDA':
        return TFStatusSeverity.success;
      case 'ANDA':
      case 'EM ANDAMENTO':
      case 'EXEC':
        return TFStatusSeverity.warning;
      case 'PROG':
      case 'PROGRAMADA':
        return TFStatusSeverity.info;
      case 'CANC':
      case 'CANCELADA':
        return TFStatusSeverity.danger;
      default:
        return TFStatusSeverity.neutral;
    }
  }


  bool _notaEstaAposTolerancia(NotaSAP nota) {
    final programadasList = _notasProgramadasInfo[nota.id];
    return SapToleranciaRegras.maiorFimAposTolerancia(
          programadasList,
          SapToleranciaRegras.toleranciaNota(nota),
          statusSistema: nota.statusSistema,
        ) !=
        null;
  }

  int _contarNotasAposTolerancia() {
    if (_usaListaEmMemoria || _listaInicialCarregada) {
      return _notasFiltradasSemAposTolerancia
          .where(_notaEstaAposTolerancia)
          .length;
    }
    final base = _notasBaseCarregadas.isNotEmpty
        ? _notasBaseCarregadas
        : _todasNotasOrdenadas;
    return base.where((nota) {
      if (_filtroTipoNota == 'abertas' && !nota.estaAberta) return false;
      if (_filtroTipoNota == 'concluidas' && !nota.estaConcluida) return false;
      return _notaEstaAposTolerancia(nota);
    }).length;
  }

  bool _vinculoNotaEstaAposTolerancia(
    NotaSAP nota,
    Map<String, dynamic> vinculacao,
  ) {
    final tarefa = vinculacao['tarefa'] as Map<String, dynamic>?;
    final fim = SapToleranciaRegras.parseData(tarefa?['data_fim']);
    return SapToleranciaRegras.notaComFimForaTolerancia(nota, fim);
  }

  Future<void> _loadNotasProgramadas({
    bool forceRefresh = false,
    bool recarregarLista = false,
  }) async {
    if (_usaListaEmMemoria) return;
    try {
      final mapaVinculos = await _service.carregarMapaVinculosTarefas(
        forceRefresh: forceRefresh,
      );
      final ids = mapaVinculos.keys.toSet();
      final info = <String, List<Map<String, dynamic>>>{};

      for (final entry in mapaVinculos.entries) {
        final lista = List<Map<String, dynamic>>.from(entry.value);
        lista.sort((a, b) {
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
          return dataB.compareTo(dataA);
        });
        info[entry.key] = lista;
      }

      print('⏱ [NotasSAPView] _loadNotasProgramadas: ${ids.length} notas distintas programadas');

      await Future.wait([
        _carregarEquipesSistema(),
        _carregarExecutoresSistema(),
      ]);

      if (mounted) {
        setState(() {
          _notasProgramadasIds = ids;
          _notasProgramadasInfo = info;
        });
        _atualizarStatusTarefaDisponiveis();
        _atualizarEquipesEExecutoresTarefaDisponiveis();
        if (recarregarLista) {
          if (_usaListaEmMemoria) {
            _aplicarFiltrosEmMemoria();
          } else {
            await _loadNotas();
            _loadTodasNotasParaEstatisticas();
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar notas programadas: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadFiltros({bool forceRefresh = false}) async {
    if (_usaListaEmMemoria) {
      _popularOpcoesFiltrosDaLista(_notasOriginaisEmMemoria);
      return;
    }
    // Usa getValoresFiltros com lógica exclude-self (atendeFiltrosExceto):
    // cada filtro mantém todas as suas próprias opções disponíveis para seleção
    // múltipla, enquanto os demais filtros exibem apenas combinações possíveis
    // com os filtros já escolhidos.
    try {
      final valores = await _service.getValoresFiltros(
        filtroTipoNota: _filtroTipoNota,
        filtroLocais: _filtroLocais.isNotEmpty ? _filtroLocais.toList() : null,
        filtroSalas: _filtroSalas.isNotEmpty ? _filtroSalas.toList() : null,
        filtroTipos: _filtroTipos.isNotEmpty ? _filtroTipos.toList() : null,
        filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
        filtroPrioridades:
            _filtroPrioridades.isNotEmpty ? _filtroPrioridades.toList() : null,
        filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty
            ? _filtroStatusUsuario.toList()
            : null,
        filtroResponsaveis: _filtroResponsaveis.isNotEmpty
            ? _filtroResponsaveis.toList()
            : null,
        filtroGPMs: _filtroGPMs.isNotEmpty ? _filtroGPMs.toList() : null,
      );
      if (!mounted) return;

      final statusTarefaSet = <String>{...(valores['status_tarefa'] ?? const [])};
      for (final nota in _todasNotasOrdenadas) {
        if (nota.tarefaStatus != null && nota.tarefaStatus!.isNotEmpty) {
          statusTarefaSet.add(nota.tarefaStatus!);
        }
      }
      for (final nota in _notas) {
        if (nota.tarefaStatus != null && nota.tarefaStatus!.isNotEmpty) {
          statusTarefaSet.add(nota.tarefaStatus!);
        }
      }
      for (final entry in _notasProgramadasInfo.values) {
        for (final vinc in entry) {
          final tarefa = vinc['tarefa'] as Map<String, dynamic>?;
          final st = tarefa?['status'] as String?;
          if (st != null && st.trim().isNotEmpty) statusTarefaSet.add(st.trim());
        }
      }

      setState(() {
        _locaisDisponiveis = valores['local'] ?? [];
        _salasDisponiveis = valores['sala'] ?? [];
        _tiposDisponiveis = valores['tipo'] ?? [];
        _notasDisponiveis = valores['nota'] ?? [];
        _prioridadesDisponiveis = valores['prioridade'] ?? [];
        _statusUsuarioDisponiveis = valores['status_usuario'] ?? [];
        _responsaveisDisponiveis = valores['responsavel'] ?? [];
        _gpmsDisponiveis = valores['gpm'] ?? [];
        _statusTarefaDisponiveis = statusTarefaSet.toList()..sort();
      });
    } catch (e, st) {
      debugPrint('❌ [NotasSAPView] Erro ao carregar opções dos filtros: $e');
      debugPrint('   Stack: $st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Não foi possível carregar as opções dos filtros. Toque em Filtros novamente para tentar.',
            ),
            backgroundColor: Colors.orange,
            action: SnackBarAction(
              label: 'Tentar',
              onPressed: () => _loadFiltros(forceRefresh: true),
            ),
          ),
        );
      }
    }
    _atualizarTagsDisponiveisFiltro();
  }

  Future<void> _atualizarTagsDisponiveisFiltro() async {
    final tagNomesSet = <String>{};
    final usuario = _authService.currentUser;

    // 1. Tags do catálogo disponíveis estritamente de acordo com o perfil do usuário logado
    try {
      final catalogo = await _tagService.listarTagsDisponiveisParaFiltro(usuario: usuario);
      for (final tag in catalogo) {
        if (tag.nome.isNotEmpty) {
          tagNomesSet.add(tag.nome);
        }
      }
    } catch (e) {
      debugPrint('⚠️ [NotasSAPView] Erro ao carregar catálogo para filtro: $e');
    }

    // 2. Tags presentes nas notas carregadas no universo atual:
    // SÓ incluir tags que estejam de acordo com o perfil do usuário logado (regional, divisão, segmentos ou global; ou todas se root).
    for (final tagsList in _tagsMap.values) {
      for (final tag in tagsList) {
        if (tag.nome.isNotEmpty) {
          final permitida = usuario == null
              ? (tag.escopoTipo == NotaSapTagEscopo.global)
              : (usuario.isRoot ||
                  tag.isDisponivelParaAtribuicao(
                    isRoot: usuario.isRoot,
                    regionalIds: usuario.regionalIds,
                    divisaoIds: usuario.divisaoIds,
                    segmentoIds: usuario.segmentoIds,
                  ));
          if (permitida) {
            tagNomesSet.add(tag.nome);
          }
        }
      }
    }

    if (mounted) {
      setState(() {
        _tagsDisponiveisParaFiltro = tagNomesSet.toList()..sort();
        if (_filtroTags.isNotEmpty) {
          _filtroTags.removeWhere((tag) => !tagNomesSet.contains(tag));
        }
      });
    }
  }

  Future<void> _carregarTagsNotasVisiveis({bool forceRefresh = false}) async {
    if (_usaListaEmMemoria) return;
    final notasAlvo = _modoVisualizacao == 'dashboard'
        ? _todasNotasOrdenadas
        : _notas;
    if (notasAlvo.isEmpty) return;
    try {
      final ids = notasAlvo.map((n) => n.id).toList();
      final tagsMap = await _tagService.buscarTagsEmLote(
        ids,
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _tagsMap = {
            ..._tagsMap,
            ...tagsMap,
          };
        });
        _atualizarTagsDisponiveisFiltro();
      }
    } catch (e) {
      debugPrint('⚠️ [NotasSAPView] Erro ao carregar tags das notas visíveis: $e');
    }
  }

  Future<void> _atualizarTagsNotaCirurgico(String notaId) async {
    try {
      final tags = await _tagService.listarTagsDaNota(notaId);
      if (mounted) {
        setState(() {
          _tagsMap[notaId] = tags;
        });
        _atualizarTagsDisponiveisFiltro();
      }
    } catch (e) {
      debugPrint('⚠️ [NotasSAPView] Erro ao atualizar tags cirúrgico da nota $notaId: $e');
    }
  }

  Color _corDaTag(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.blueGrey;
    try {
      final cleaned = hex.replaceAll('#', '');
      return Color(int.parse('0xFF$cleaned'));
    } catch (_) {
      return Colors.blueGrey;
    }
  }

  Widget _buildTagsChips(
    List<NotaSapTag> tags, {
    bool showEmptyPlaceholder = true,
    bool wrap = false,
  }) {
    if (tags.isEmpty) {
      if (!showEmptyPlaceholder) return const SizedBox.shrink();
      return Text('-', style: TextStyle(color: Colors.grey.shade400, fontSize: 12));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    const maxVisible = 3;
    final visiveis = tags.take(maxVisible).toList();
    final restantes = tags.skip(maxVisible).toList();

    final chips = <Widget>[
      ...visiveis.map((tag) {
        final cor = _corDaTag(tag.cor);
        final labelWidget = Text(
          tag.nome,
          style: wrap
              ? typography.micro.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                )
              : TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white.withAlpha(220) : Colors.black87,
                ),
          maxLines: wrap ? 1 : null,
          overflow: wrap ? TextOverflow.ellipsis : null,
        );
        final chip = Container(
          padding: EdgeInsets.symmetric(
            horizontal: wrap ? spacing.xs + 2 : 6,
            vertical: wrap ? spacing.xxs : 2,
          ),
          decoration: BoxDecoration(
            color: cor.withAlpha(25),
            borderRadius: BorderRadius.circular(TFRadius.r4),
            border: Border.all(color: cor.withAlpha(90), width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
              ),
              SizedBox(width: wrap ? spacing.xs : 4),
              if (wrap) Flexible(child: labelWidget) else labelWidget,
            ],
          ),
        );
        return wrap
            ? ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: chip,
              )
            : Padding(padding: const EdgeInsets.only(right: 4), child: chip);
      }),
      if (restantes.isNotEmpty)
        Tooltip(
          message: restantes.map((t) => t.nome).join(', '),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: wrap ? spacing.xs + 1 : 5,
              vertical: wrap ? spacing.xxs : 2,
            ),
            decoration: BoxDecoration(
              color: wrap
                  ? colors.surfaceSecondary
                  : (isDark ? Colors.white12 : Colors.grey.shade200),
              borderRadius: BorderRadius.circular(TFRadius.r4),
              border: Border.all(
                color: wrap
                    ? colors.borderDefault
                    : (isDark ? Colors.white24 : Colors.grey.shade400),
                width: 0.8,
              ),
            ),
            child: Text(
              '+${restantes.length}',
              style: wrap
                  ? typography.micro.copyWith(color: colors.textSecondary)
                  : TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white70 : Colors.grey.shade800,
                    ),
            ),
          ),
        ),
    ];

    if (wrap) {
      return Wrap(
        spacing: spacing.xs,
        runSpacing: spacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: chips,
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: chips);
  }

  List<NotaSAP> _aplicarFiltrosTarefasVinculadas(List<NotaSAP> lista) {
    if (_filtroStatusTarefa.isEmpty &&
        _filtroEquipesTarefa.isEmpty &&
        _filtroExecutoresTarefa.isEmpty) {
      return lista;
    }

    final selectedEquipeNomes =
        _filtroEquipesTarefa.map((e) => e.trim().toLowerCase()).toSet();
    final selectedEquipeExecutorNomes = <String>{};

    if (selectedEquipeNomes.isNotEmpty) {
      for (final eq in _todasEquipes) {
        final eqNome = eq.nome.trim().toLowerCase();
        final eqId = eq.id.trim().toLowerCase();
        if (selectedEquipeNomes.any((sn) =>
            eqNome == sn ||
            eqId == sn ||
            eqNome.contains(sn) ||
            sn.contains(eqNome))) {
          for (final ee in eq.executores) {
            final execNome = ee.executorNome.trim().toLowerCase();
            if (execNome.isNotEmpty) selectedEquipeExecutorNomes.add(execNome);
          }
        }
      }
    }

    final selectedExecs =
        _filtroExecutoresTarefa.map((e) => e.trim().toLowerCase()).toSet();

    return lista.where((nota) {
      final vinculos = _notasProgramadasInfo[nota.id];

      // 1. Filtro de Status da Tarefa
      if (_filtroStatusTarefa.isNotEmpty) {
        if (vinculos == null || vinculos.isEmpty) {
          final st = (nota.tarefaStatus ?? '').trim();
          if (!_filtroStatusTarefa.contains(st)) return false;
        } else {
          final matchStatus = vinculos.any((v) {
            final t = v['tarefa'] as Map<String, dynamic>?;
            final st = (t?['status'] as String? ?? nota.tarefaStatus ?? '').trim();
            return _filtroStatusTarefa.contains(st);
          });
          if (!matchStatus) return false;
        }
      }

      // Se há filtro de Equipe ou Executor da Tarefa, a nota deve ter tarefas vinculadas
      if (_filtroEquipesTarefa.isNotEmpty || _filtroExecutoresTarefa.isNotEmpty) {
        if (vinculos == null || vinculos.isEmpty) return false;

        // 2. Filtro de Equipes da Tarefa (com membros executores)
        if (_filtroEquipesTarefa.isNotEmpty) {
          final matchEquipe = vinculos.any((v) {
            final tarefa = v['tarefa'] as Map<String, dynamic>?;
            if (tarefa == null) return false;

            // a) Match direto no nome das equipes vinculadas à tarefa
            final listaEquipes = (tarefa['lista_equipes'] as List?)
                    ?.map((e) => e.toString().toLowerCase())
                    .toList() ??
                [];
            if (listaEquipes.any((eq) => selectedEquipeNomes.any(
                (sn) => eq == sn || eq.contains(sn) || sn.contains(eq)))) {
              return true;
            }

            // b) Match pelo campo de texto da equipe
            final eqTexto = (tarefa['equipe']?.toString() ?? '').toLowerCase();
            if (eqTexto.isNotEmpty &&
                selectedEquipeNomes.any((sn) =>
                    eqTexto.contains(sn) || sn.contains(eqTexto))) {
              return true;
            }

            // c) Match por membros executores da equipe selecionada presentes na tarefa
            if (selectedEquipeExecutorNomes.isNotEmpty) {
              final rawExec =
                  (tarefa['executor']?.toString() ?? '').toLowerCase();
              if (selectedEquipeExecutorNomes.any((en) => rawExec.contains(en))) {
                return true;
              }

              final listaExecs = (tarefa['lista_executores'] as List?)
                      ?.map((e) => e.toString().toLowerCase())
                      .toList() ??
                  [];
              if (listaExecs.any((ex) => selectedEquipeExecutorNomes
                  .any((en) => ex.contains(en) || en.contains(ex)))) {
                return true;
              }

              final listaEqExecs =
                  (tarefa['lista_equipes_executores'] as List?)
                          ?.map((e) => e.toString().toLowerCase())
                          .toList() ??
                      [];
              if (listaEqExecs.any((ee) => selectedEquipeExecutorNomes
                  .any((en) => ee.contains(en) || en.contains(ee)))) {
                return true;
              }
            }

            return false;
          });

          if (!matchEquipe) return false;
        }

        // 3. Filtro de Executores da Tarefa
        if (_filtroExecutoresTarefa.isNotEmpty) {
          final matchExecutor = vinculos.any((v) {
            final tarefa = v['tarefa'] as Map<String, dynamic>?;
            if (tarefa == null) return false;

            final rawExec =
                (tarefa['executor']?.toString() ?? '').toLowerCase();
            if (selectedExecs.any((se) => rawExec.contains(se))) return true;

            final listaExecs = (tarefa['lista_executores'] as List?)
                    ?.map((e) => e.toString().toLowerCase())
                    .toList() ??
                [];
            if (listaExecs.any((ex) =>
                selectedExecs.any((se) => ex.contains(se) || se.contains(ex)))) {
              return true;
            }

            final listaEqExecs =
                (tarefa['lista_equipes_executores'] as List?)
                        ?.map((e) => e.toString().toLowerCase())
                        .toList() ??
                    [];
            if (listaEqExecs.any((ee) =>
                selectedExecs.any((se) => ee.contains(se) || se.contains(ee)))) {
              return true;
            }

            return false;
          });

          if (!matchExecutor) return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _loadNotas({bool forceRefreshResumos = false}) async {
    final consulta = ++_consultaNotas;
    if (_usaListaEmMemoria) {
      _aplicarFiltrosEmMemoria();
      return;
    }
    final totalSw = Stopwatch()..start();
    print('⏱ [NotasSAPView] _loadNotas iniciado | pagina=$_paginaAtual | itensPorPagina=$_itensPorPagina');
    
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _falhaConsultaNotas = false;
    });

    try {
      // Garantir que as vinculações estejam carregadas para status e filtros de programação
      if (_notasProgramadasIds.isEmpty) {
        await _loadNotasProgramadas();
        if (!_consultaNotasValida(consulta)) return;
      }
      final querySw = Stopwatch()..start();
      widget.onConsultaNotas?.call();
      // Carregar TODAS as notas (sem paginação) para ordenar corretamente
      var todasNotas = await _service.getAllNotas(
        filtroTipoNota: _filtroTipoNota,
        filtroLocais: _sanitizeSetParaQuery(_filtroLocais, 'Sem Local'),
        filtroSalas: _filtroSalas.isNotEmpty ? _filtroSalas.toList() : null,
        filtroTipos: _sanitizeSetParaQuery(_filtroTipos, 'Sem Tipo'),
        filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
        filtroPrioridades: _sanitizeSetParaQuery(_filtroPrioridades, 'Sem Prioridade'),
        filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty ? _filtroStatusUsuario.toList() : null,
        filtroResponsaveis: _filtroResponsaveis.isNotEmpty ? _filtroResponsaveis.toList() : null,
        filtroGPMs: _sanitizeSetParaQuery(_filtroGPMs, 'Sem GPM'),
        limit: null, // Sem limite para carregar todas
        offset: null, // Sem offset
        propagarErro: true,
      );
      if (!_consultaNotasValida(consulta)) return;

      querySw.stop();
      print('⏱ [NotasSAPView] Query getAllNotas concluída em ${querySw.elapsedMilliseconds}ms | notas=${todasNotas.length}');
      _notasBaseCarregadas = List<NotaSAP>.from(todasNotas);

      final filterSw = Stopwatch()..start();
      todasNotas = _aplicarFiltrosCamposDashboard(todasNotas);
      // Aplicar filtro de programação (programadas/não programadas)
      if (_filtroProgramacao != null) {
        todasNotas = todasNotas.where((nota) {
          final isProgramada = _notasProgramadasIds.contains(nota.id) ||
              (nota.tarefaId != null && nota.tarefaId!.isNotEmpty);
          if (_filtroProgramacao == 'programadas') {
            return isProgramada;
          } else if (_filtroProgramacao == 'nao_programadas') {
            return !isProgramada;
          }
          return true;
        }).toList();
      }

      // Aplicar filtro por tipo (vegetação, trator, manutenção) baseado na descrição
      if (_tipoFiltro != null) {
        todasNotas = todasNotas.where((nota) {
          final descricao = nota.descricao?.toUpperCase() ?? '';
          switch (_tipoFiltro) {
            case 'vegetacao':
              return descricao.startsWith('PD');
            case 'trator':
              return descricao.startsWith('TR');
            case 'manutencao':
              return descricao.startsWith('MT');
            default:
              return true;
          }
        }).toList();
      }

      // Aplicar filtro de busca se houver texto
      if (_searchQuery.isNotEmpty) {
        final lowerQuery = _searchQuery.toLowerCase();
        todasNotas = todasNotas.where((nota) {
          return (nota.nota.toLowerCase().contains(lowerQuery)) ||
              (nota.ordem?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.descricao?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.localInstalacao?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.local?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.tipo?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.textPrioridade?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.statusUsuario?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.denominacaoExecutor?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.gpm?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.statusSistema?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.centroTrabalhoResponsavel?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.equipamento?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.tarefaStatus?.toLowerCase().contains(lowerQuery) ?? false) ||
              (nota.tarefaNome?.toLowerCase().contains(lowerQuery) ?? false);
        }).toList();
      }

      // Aplicar filtros de análise técnica caso ativos
      final temFiltroAnalise = _filtroAnaliseStatus != null ||
          _filtroComAnexos ||
          _filtroComComentarios ||
          _filtroComMateriais;

      if (temFiltroAnalise && todasNotas.isNotEmpty) {
        try {
          final idsTodas = todasNotas.map((n) => n.id).toList();
          final resumos = await _analiseService.buscarResumoAnalises(
            idsTodas,
            forceRefresh: forceRefreshResumos,
          );
          if (!_consultaNotasValida(consulta)) return;
          _resumosAnalise = {
            ..._resumosAnalise,
            ...resumos,
          };

          todasNotas = _aplicarFiltrosAnaliseEmMemoria(todasNotas);
        } catch (e) {
          if (!_consultaNotasValida(consulta)) return;
          print('⚠️ [NotasSAPView] Erro ao carregar resumos para filtro de análise: $e');
        }
      }

      // Aplicar filtro por Centro de Trabalho (drill-down de análise técnica)
      todasNotas = _aplicarFiltroCentroTrabalho(todasNotas);

      // Aplicar filtro de Tags caso ativo (Requisitos 44, 45, 46, 47, 48)
      if (_filtroTags.isNotEmpty && todasNotas.isNotEmpty) {
        try {
          final idsTodas = todasNotas.map((n) => n.id).toList();
          final tagsMap = await _tagService.buscarTagsEmLote(
            idsTodas,
            forceRefresh: forceRefreshResumos,
          );
          if (!_consultaNotasValida(consulta)) return;
          _tagsMap = {
            ..._tagsMap,
            ...tagsMap,
          };

          todasNotas = todasNotas.where((nota) {
            final tagsDaNota = _tagsMap[nota.id] ?? [];
            // Semântica: OR entre Tags selecionadas
            return tagsDaNota.any((t) =>
                _filtroTags.contains(t.nome) ||
                (t.id != null && _filtroTags.contains(t.id)));
          }).toList();
        } catch (e) {
          if (!_consultaNotasValida(consulta)) return;
          print('⚠️ [NotasSAPView] Erro ao aplicar filtro de tags: $e');
        }
      }

      // Aplicar filtros de tarefas vinculadas (Status, Equipes com executores, Executores)
      todasNotas = _aplicarFiltrosTarefasVinculadas(todasNotas);
      // Aplicar filtro de período pelo vencimento calculado (preserva dataVencimento após enriquecimento)
      todasNotas = _aplicarFiltroPeriodoVencimento(todasNotas);
      _notasFiltradasSemAposTolerancia = List<NotaSAP>.from(todasNotas);
      if (_filtroAposTolerancia) {
        todasNotas = todasNotas.where(_notaEstaAposTolerancia).toList();
      }

      filterSw.stop();
      print('⏱ [NotasSAPView] Filtros aplicados em ${filterSw.elapsedMilliseconds}ms | notas=${todasNotas.length}');

      final sortSw = Stopwatch()..start();
      // Preservar ordenação ativa (padrão: coluna 9 = Prazo ascendente)
      _ordenarNotas(todasNotas);
      sortSw.stop();
      print('⏱ [NotasSAPView] Ordenação concluída em ${sortSw.elapsedMilliseconds}ms');

      // Calcular total após busca e ordenação
      final total = todasNotas.length;

      final countSw = Stopwatch()..start();
      // Calcular contadores por tipo (baseado nas notas filtradas que estão sendo exibidas)
      _contadorVegetacao = todasNotas.where((nota) {
        final descricao = nota.descricao?.toUpperCase() ?? '';
        return descricao.startsWith('PD');
      }).length;
      
      _contadorTrator = todasNotas.where((nota) {
        final descricao = nota.descricao?.toUpperCase() ?? '';
        return descricao.startsWith('TR');
      }).length;
      
      _contadorManutencao = todasNotas.where((nota) {
        final descricao = nota.descricao?.toUpperCase() ?? '';
        return descricao.startsWith('MT');
      }).length;

      // Salvar todas as notas ordenadas para paginação
      _todasNotasOrdenadas = todasNotas;
      _listaInicialCarregada = true;
      countSw.stop();
      print('⏱ [NotasSAPView] Contadores calculados em ${countSw.elapsedMilliseconds}ms');

      // Popular opções de status da tarefa
      _atualizarStatusTarefaDisponiveis();

      final paginationSw = Stopwatch()..start();
      // Aplicar paginação manualmente após ordenação
      final totalPaginas = SapTableStyle.calculateTotalPages(total, _itensPorPagina);
      final paginaAjustada = _paginaAtual.clamp(0, totalPaginas - 1);
      final inicio = paginaAjustada * _itensPorPagina;
      final fim = (inicio + _itensPorPagina).clamp(0, todasNotas.length);
      final notas = inicio < todasNotas.length
          ? todasNotas.sublist(inicio, fim)
          : <NotaSAP>[];
      paginationSw.stop();
      print('⏱ [NotasSAPView] Paginação aplicada em ${paginationSw.elapsedMilliseconds}ms | página $paginaAjustada: notas ${inicio + 1} a $fim de $total');

      final setStateSw = Stopwatch()..start();
      setState(() {
        _paginaAtual = paginaAjustada;
        _notas = notas;
        _totalNotas = total;
        _isLoading = false;
      });
      setStateSw.stop();
      totalSw.stop();
      print('⏱ [NotasSAPView] setState concluído em ${setStateSw.elapsedMilliseconds}ms');
      print('⏱ [NotasSAPView] _loadNotas TOTAL: ${totalSw.elapsedMilliseconds}ms | notas=${notas.length} de $total');
      
      // Recarregar filtros e estatísticas DEPOIS de atualizar _todasNotasOrdenadas
      // Isso garante que os valores disponíveis reflitam apenas as opções válidas sem consulta redundante
      _loadFiltros();
      _loadTodasNotasParaEstatisticas();

      // Carregar resumos de análise das notas visíveis em segundo momento (não bloqueante)
      _carregarResumosNotasVisiveis(forceRefresh: forceRefreshResumos);
      // Carregar tags das notas visíveis em segundo momento (não bloqueante)
      _carregarTagsNotasVisiveis(forceRefresh: forceRefreshResumos);
    } catch (e, stackTrace) {
      if (!_consultaNotasValida(consulta)) return;
      print('❌ DEBUG _loadNotas: Erro: $e');
      print('   Stack trace: $stackTrace');
      setState(() {
        _isLoading = false;
        _falhaConsultaNotas = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar notas: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Carrega os resumos das notas atualmente visíveis na tela em segundo plano.
  Future<void> _carregarResumosNotasVisiveis({bool forceRefresh = false}) async {
    if (_usaListaEmMemoria) return;
    final notasAlvo = _modoVisualizacao == 'dashboard'
        ? _todasNotasOrdenadas
        : _notas;
    if (notasAlvo.isEmpty) return;
    try {
      final ids = notasAlvo.map((n) => n.id).toList();
      final resumos = await _analiseService.buscarResumoAnalises(
        ids,
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _resumosAnalise = {
            ..._resumosAnalise,
            ...resumos,
          };
        });
      }
    } catch (e) {
      // Requisito 5: Se falhar, tabela continua normalmente sem quebrar a tela
      print('⚠️ [NotasSAPView] Falha silenciosa ao carregar resumos de análise: $e');
    }
  }

  /// Atualiza de forma cirúrgica apenas a nota editada após fechar o Workspace.
  Future<void> _atualizarResumoNotaCirurgico(String notaId) async {
    try {
      final resumos = await _analiseService.buscarResumoAnalises(
        [notaId],
        forceRefresh: true,
      );
      if (mounted && resumos.containsKey(notaId)) {
        setState(() {
          _resumosAnalise = {
            ..._resumosAnalise,
            notaId: resumos[notaId]!,
          };
        });
      }
    } catch (e) {
      print('⚠️ [NotasSAPView] Falha ao atualizar resumo cirúrgico da nota $notaId: $e');
    }
  }

  void _ordenarNotas(List<NotaSAP> lista) {
    lista.sort((a, b) {
      int cmp;
      switch (_sortColumnIndex) {
        case 2: // Análise Técnica
          final sa = _resumosAnalise[a.id]?.status.index ?? 0;
          final sb = _resumosAnalise[b.id]?.status.index ?? 0;
          cmp = sa.compareTo(sb);
          break;
        case 3: // Status tarefa — notas programadas primeiro
          final sa = _notasProgramadasInfo[a.id]?.isNotEmpty == true
              ? (_notasProgramadasInfo[a.id]!.first['tarefa']?['status'] ?? '')
              : '';
          final sb = _notasProgramadasInfo[b.id]?.isNotEmpty == true
              ? (_notasProgramadasInfo[b.id]!.first['tarefa']?['status'] ?? '')
              : '';
          cmp = (sa as String).compareTo(sb as String);
          break;
        case 5: // Local
          cmp = (a.local ?? '').compareTo(b.local ?? '');
          break;
        case 6: // Sala
          cmp = (a.sala ?? '').compareTo(b.sala ?? '');
          break;
        case 7: // Descrição
          cmp = (a.descricao ?? '').compareTo(b.descricao ?? '');
          break;
        case 8: // Tipo
          cmp = (a.tipo ?? '').compareTo(b.tipo ?? '');
          break;
        case 9: // Prazo (dias restantes)
          final diasA = a.diasRestantes;
          final diasB = b.diasRestantes;
          if (diasA == null && diasB == null) return 0;
          if (diasA == null) return 1;
          if (diasB == null) return -1;
          cmp = diasA.compareTo(diasB);
          break;
        case 10: // Nota (número)
          final ia = int.tryParse(a.nota) ?? 0;
          final ib = int.tryParse(b.nota) ?? 0;
          cmp = ia.compareTo(ib);
          break;
        case 11: // Criado em
          final ca = a.criadoEm ?? DateTime(1900);
          final cb = b.criadoEm ?? DateTime(1900);
          cmp = ca.compareTo(cb);
          break;
        case 12: // Prioridade
          cmp = (a.textPrioridade ?? '').compareTo(b.textPrioridade ?? '');
          break;
        case 13: // Status Usuário
          cmp = (a.statusUsuario ?? '').compareTo(b.statusUsuario ?? '');
          break;
        case 14: // Responsável
          cmp = (a.denominacaoExecutor ?? '').compareTo(b.denominacaoExecutor ?? '');
          break;
        case 15: // Local da Instalação
          cmp = (a.localInstalacao ?? '').compareTo(b.localInstalacao ?? '');
          break;
        case 16: // Ordem
          cmp = (a.ordem ?? '').compareTo(b.ordem ?? '');
          break;
        case 17: // Centro Trabalho
          cmp = (a.centroTrabalhoResponsavel ?? '').compareTo(b.centroTrabalhoResponsavel ?? '');
          break;
        case 18: // GPM
          cmp = (a.gpm ?? '').compareTo(b.gpm ?? '');
          break;
        case 19: // Status do Sistema
          cmp = (a.statusSistema ?? '').compareTo(b.statusSistema ?? '');
          break;
        default:
          cmp = 0;
      }
      return _ordenacaoAscendente ? cmp : -cmp;
    });
  }

  void _paginarNotasEmMemoria({
    int? novaPagina,
    int? novosItensPorPagina,
    bool resetarScroll = false,
  }) {
    final itensPorPagina = novosItensPorPagina ?? _itensPorPagina;
    final total = _todasNotasOrdenadas.length;
    final totalPaginas = SapTableStyle.calculateTotalPages(total, itensPorPagina);
    final paginaSolicitada = novaPagina ?? _paginaAtual;
    final paginaAjustada = paginaSolicitada.clamp(0, totalPaginas - 1);
    final inicio = paginaAjustada * itensPorPagina;
    final fim = (inicio + itensPorPagina).clamp(0, total);
    final notas = inicio < total
        ? _todasNotasOrdenadas.sublist(inicio, fim)
        : <NotaSAP>[];

    setState(() {
      _itensPorPagina = itensPorPagina;
      _paginaAtual = paginaAjustada;
      _notas = notas;
      _totalNotas = total;
    });

    if (resetarScroll && _tableVerticalScrollController.hasClients) {
      _tableVerticalScrollController.jumpTo(0);
    }

    if (!_usaListaEmMemoria && notas.isNotEmpty) {
      _carregarResumosNotasVisiveis();
    }
  }

  void _alterarItensPorPagina(int novoValor) {
    if (novoValor == _itensPorPagina) return;
    _paginarNotasEmMemoria(
      novaPagina: 0,
      novosItensPorPagina: novoValor,
      resetarScroll: true,
    );
  }

  void _irParaPagina(int novaPagina) {
    _paginarNotasEmMemoria(
      novaPagina: novaPagina,
      resetarScroll: true,
    );
  }

  // Aplicar ordenação e paginação nas notas já carregadas
  void _aplicarOrdenacaoEPaginacao() {
    if (!_listaInicialCarregada && !_usaListaEmMemoria) {
      _loadNotas();
      return;
    }

    // Ordenar todas as notas pela coluna selecionada
    _ordenarNotas(_todasNotasOrdenadas);

    // Aplicar paginação preservando o total filtrado
    _paginarNotasEmMemoria(resetarScroll: false);
  }

  // Função auxiliar para decodificar bytes como UTF-8
  // O arquivo está em UTF-8, mas pode ter alguns bytes malformados

  Future<void> _loadTodasNotasParaEstatisticas() async {
    try {
      // OTIMIZAÇÃO: Reutilizar notas já carregadas em _loadNotas() se disponíveis
      // Isso evita uma segunda chamada ao getAllNotas que estava duplicando o tempo de carregamento
      List<NotaSAP> todasNotas;
      
      if (_usaListaEmMemoria || _listaInicialCarregada || _todasNotasOrdenadas.isNotEmpty) {
        // Reutilizar notas já carregadas e filtradas (mesmo quando filtradas para 0 itens)
        todasNotas = List.from(_todasNotasOrdenadas);
        print('⏱ [NotasSAPView] _loadTodasNotasParaEstatisticas: Reutilizando ${todasNotas.length} notas já carregadas');
      } else {
        // Se não há notas carregadas, carregar agora (caso raro)
        print('⏱ [NotasSAPView] _loadTodasNotasParaEstatisticas: Carregando notas (cache vazio)');
        todasNotas = await _service.getAllNotas(
          filtroTipoNota: _filtroTipoNota,
          filtroLocais: _sanitizeSetParaQuery(_filtroLocais, 'Sem Local'),
          filtroTipos: _sanitizeSetParaQuery(_filtroTipos, 'Sem Tipo'),
          filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
          filtroPrioridades: _sanitizeSetParaQuery(_filtroPrioridades, 'Sem Prioridade'),
          filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty ? _filtroStatusUsuario.toList() : null,
          filtroResponsaveis: _filtroResponsaveis.isNotEmpty ? _filtroResponsaveis.toList() : null,
          filtroGPMs: _sanitizeSetParaQuery(_filtroGPMs, 'Sem GPM'),
          limit: null,
          offset: null,
        );

        todasNotas = _aplicarFiltrosCamposDashboard(todasNotas);

        // Aplicar filtro de programação (programadas/não programadas)
        if (_filtroProgramacao != null) {
          todasNotas = todasNotas.where((nota) {
            final isProgramada = _notasProgramadasIds.contains(nota.id) ||
                (nota.tarefaId != null && nota.tarefaId!.isNotEmpty);
            if (_filtroProgramacao == 'programadas') {
              return isProgramada;
            } else if (_filtroProgramacao == 'nao_programadas') {
              return !isProgramada;
            }
            return true;
          }).toList();
        }
        if (_filtroAposTolerancia) {
          todasNotas = todasNotas.where(_notaEstaAposTolerancia).toList();
        }
      }

      // Aplicar filtros de centro de trabalho e tarefas vinculadas (Status, Equipes com executores, Executores)
      todasNotas = _aplicarFiltroCentroTrabalho(todasNotas);
      todasNotas = _aplicarFiltrosTarefasVinculadas(todasNotas);
      todasNotas = _aplicarFiltroPeriodoVencimento(todasNotas);

      if (mounted) {
        setState(() {
          _todasNotas = todasNotas;
        });
      }
    } catch (e) {
      print('⚠️ Erro ao carregar todas as notas para estatísticas: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isCompact = isMobile || isTablet;
    final viewOptions = [
      ('tabela', Icons.table_chart, 'Tabela'),
      ('cards', Icons.view_module, 'Cards'),
      ('planejamento_macro', Icons.calendar_month, 'Planejamento Macro'),
      ('calendario', Icons.calendar_today, 'Calendário'),
      ('dashboard', Icons.dashboard, 'Dashboard'),
    ];
    final tipoNotaSegments = isCompact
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
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isClaro = _isTemaClaroAtivo(context);
    final exibirMetricas = !_isLoading && !_falhaConsultaNotas;
    final temRodapePaginacao = exibirMetricas &&
        (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
        _totalNotas > _itensPorPagina;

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
          final mostrarPainelFiltros =
              _modoVisualizacao != 'planejamento_macro' && _filtrosExpandidos;

          final painelFiltrosConteudo = SingleChildScrollView(
            key: const ValueKey('notas_painel_filtros_scroll'),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: isMobile ? double.infinity : 230,
                  child: _buildPeriodoVencimentoFilterField(),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 220,
                  child: _buildMultiSelectFilterField(
                    'Local',
                    _filtroLocais,
                    _locaisDisponiveis,
                    (values) {
                      setState(() {
                        _filtroLocais = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar local...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Sala',
                    _filtroSalas,
                    _salasDisponiveis,
                    (values) {
                      setState(() {
                        _filtroSalas = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar sala...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Tipo',
                    _filtroTipos,
                    _tiposDisponiveis,
                    (values) {
                      setState(() {
                        _filtroTipos = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar tipo...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Nota',
                    _filtroNotas,
                    _notasDisponiveis,
                    (values) {
                      setState(() {
                        _filtroNotas = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar nota...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Prioridade',
                    _filtroPrioridades,
                    _prioridadesDisponiveis,
                    (values) {
                      setState(() {
                        _filtroPrioridades = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar prioridade...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Status Usuário',
                    _filtroStatusUsuario,
                    _statusUsuarioDisponiveis,
                    (values) {
                      setState(() {
                        _filtroStatusUsuario = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar status usuário...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 220,
                  child: _buildMultiSelectFilterField(
                    'Responsável',
                    _filtroResponsaveis,
                    _responsaveisDisponiveis,
                    (values) {
                      setState(() {
                        _filtroResponsaveis = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar responsável...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 150,
                  child: _buildMultiSelectFilterField(
                    'GPM',
                    _filtroGPMs,
                    _gpmsDisponiveis,
                    (values) {
                      setState(() {
                        _filtroGPMs = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar GPM...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 150,
                  child: _buildMultiSelectFilterField(
                    'Status (Tarefa)',
                    _filtroStatusTarefa,
                    _statusTarefaDisponiveis,
                    (values) {
                      setState(() {
                        _filtroStatusTarefa = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar status da tarefa...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Equipe (Tarefa)',
                    _filtroEquipesTarefa,
                    _equipesTarefaDisponiveis,
                    (values) {
                      setState(() {
                        _filtroEquipesTarefa = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar equipe da tarefa...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 180,
                  child: _buildMultiSelectFilterField(
                    'Executor (Tarefa)',
                    _filtroExecutoresTarefa,
                    _executoresTarefaDisponiveis,
                    (values) {
                      setState(() {
                        _filtroExecutoresTarefa = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar executor da tarefa...',
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 150,
                  child: _buildMultiSelectFilterField(
                    'Tags',
                    _filtroTags,
                    _tagsDisponiveisParaFiltro,
                    (values) {
                      setState(() {
                        _filtroTags = values;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    searchHint: 'Pesquisar tag...',
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('notas_limpar_filtros_button'),
                  onPressed: () {
                    setState(() {
                      _filtroLocais.clear();
                      _filtroSalas.clear();
                      _filtroTipos.clear();
                      _filtroNotas.clear();
                      _filtroPrioridades.clear();
                      _filtroStatusUsuario.clear();
                      _filtroResponsaveis.clear();
                      _filtroGPMs.clear();
                      _filtroStatusTarefa.clear();
                      _filtroEquipesTarefa.clear();
                      _filtroExecutoresTarefa.clear();
                      _filtroTags.clear();
                      _filtroAposTolerancia = false;
                      _filtroPeriodoVencimento = null;
                      _filtroAnaliseStatus = null;
                      _filtroComAnexos = false;
                      _filtroComComentarios = false;
                      _filtroComMateriais = false;
                      _filtroCentroTrabalho = null;
                      _filtroStatusSistema = null;
                      _tipoFiltro = null;
                      _paginaAtual = 0;
                    });
                    _saveSavedFilters();
                    _loadNotas();
                    _loadTodasNotasParaEstatisticas();
                  },
                  icon: Icon(Icons.clear, size: 16, color: colors.textSecondary),
                  label: Text(
                    'Limpar filtros',
                    style: typography.labelMedium.copyWith(color: colors.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.borderSubtle),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 190,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey('notas_filtro_analise_status_$_filtroAnaliseStatus'),
                    initialValue: _analiseStatusDropdownValues.contains(_filtroAnaliseStatus)
                        ? _filtroAnaliseStatus
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Análise Técnica',
                      labelStyle: typography.labelMedium.copyWith(color: colors.textSecondary),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                        borderSide: BorderSide(color: colors.borderSubtle),
                      ),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Todas análises')),
                      DropdownMenuItem(value: 'sem_analise', child: Text('Sem análise')),
                      DropdownMenuItem(value: 'em_analise', child: Text('Em análise')),
                      DropdownMenuItem(value: 'aguardando_informacao', child: Text('Aguardando info')),
                      DropdownMenuItem(value: 'concluida', child: Text('Concluídas')),
                      DropdownMenuItem(value: 'cancelada', child: Text('Análise cancelada')),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _filtroAnaliseStatus = val;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                    },
                  ),
                ),
                FilterChip(
                  selected: _filtroComAnexos,
                  avatar: Icon(Icons.attach_file, size: 16, color: _filtroComAnexos ? Colors.white : colors.textSecondary),
                  label: const Text('Com anexos'),
                  onSelected: (val) {
                    setState(() {
                      _filtroComAnexos = val;
                      _paginaAtual = 0;
                    });
                    _saveSavedFilters();
                    _loadNotas();
                  },
                ),
                FilterChip(
                  selected: _filtroComComentarios,
                  avatar: Icon(Icons.chat_bubble_outline, size: 16, color: _filtroComComentarios ? Colors.white : colors.textSecondary),
                  label: const Text('Com comentários'),
                  onSelected: (val) {
                    setState(() {
                      _filtroComComentarios = val;
                      _paginaAtual = 0;
                    });
                    _saveSavedFilters();
                    _loadNotas();
                  },
                ),
                FilterChip(
                  selected: _filtroComMateriais,
                  avatar: Icon(Icons.inventory_2_outlined, size: 16, color: _filtroComMateriais ? Colors.white : colors.textSecondary),
                  label: const Text('Com materiais'),
                  onSelected: (val) {
                    setState(() {
                      _filtroComMateriais = val;
                      _paginaAtual = 0;
                    });
                    _saveSavedFilters();
                    _loadNotas();
                  },
                ),
                if (_filtroCentroTrabalho != null &&
                    _filtroCentroTrabalho!.trim().isNotEmpty)
                  FilterChip(
                    key: const ValueKey('notas_filtro_centro_trabalho_chip'),
                    selected: true,
                    avatar: const Icon(
                      Icons.business_outlined,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: Text('CT: ${_filtroCentroTrabalho!.trim()}'),
                    onSelected: (_) {
                      setState(() {
                        _filtroCentroTrabalho = null;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                    },
                  ),
              ],
            ),
          );

          final painelFiltros = Container(
            key: const ValueKey('notas_painel_filtros'),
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
              // Header com filtros principais organizados em 3 grupos responsivos
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? spacing.sm : 14,
              vertical: isCompact ? 6 : 7,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context))),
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
                        'Notas SAP',
                        style: typography.sectionTitle.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    if (_modoVisualizacao != 'planejamento_macro') ...[
                      SegmentedButton<String?>(
                        segments: tipoNotaSegments,
                        selected: {_filtroTipoNota},
                        showSelectedIcon: false,
                        onSelectionChanged: (Set<String?> newSelection) {
                          setState(() {
                            _filtroTipoNota = newSelection.first;
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          if (_usaListaEmMemoria) {
                            _aplicarFiltrosEmMemoria();
                          } else {
                            _loadNotas();
                            _loadTodasNotasParaEstatisticas();
                          }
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
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          if (_usaListaEmMemoria) {
                            _aplicarFiltrosEmMemoria();
                          } else {
                            _loadNotas();
                            _loadTodasNotasParaEstatisticas();
                          }
                        },
                        style: SapTableStyle.quickFilterSegmentedStyle(context),
                      ),
                      SapFiltroAposToleranciaChip(
                        chipKey: const ValueKey('notas_filtro_apos_tolerancia'),
                        selected: _filtroAposTolerancia,
                        count: _contarNotasAposTolerancia(),
                        compact: isCompact,
                        onTap: () {
                          setState(() {
                            _filtroAposTolerancia = !_filtroAposTolerancia;
                            _paginaAtual = 0;
                          });
                          _saveSavedFilters();
                          if (_usaListaEmMemoria) {
                            _aplicarFiltrosEmMemoria();
                          } else {
                            _loadNotas();
                            _loadTodasNotasParaEstatisticas();
                          }
                        },
                      ),
                      if (!isCompact) _buildTipoToggle(),
                    ],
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
                        tooltip: opt.$1 == 'planejamento_macro'
                            ? 'Planejamento mensal dos grupos de Notas SAP'
                            : null,
                      );
                    }).toList(),
                    selected: {_modoVisualizacao},
                    onSelectionChanged: (Set<String> newSelection) {
                      final novoModo = newSelection.first;
                      setState(() {
                        _modoVisualizacao = novoModo;
                        _visualizacaoTabela = _modoVisualizacao == 'tabela';
                      });
                      if (novoModo == 'dashboard') {
                        _carregarResumosNotasVisiveis();
                      }
                      if (widget.onModoChange != null) {
                        widget.onModoChange!(_modoVisualizacao);
                      }
                    },
                    showSelectedIcon: false,
                    style: SapTableStyle.viewModeSegmentedStyle(context),
                  )
                else
                  DropdownButtonHideUnderline(
                    child: ConstrainedBox(
                      constraints: isClaro
                          ? BoxConstraints(maxWidth: isMobile ? 210 : 260)
                          : const BoxConstraints(),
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
                          isExpanded: isClaro,
                          icon: const Icon(Icons.arrow_drop_down),
                          dropdownColor: colors.surface,
                          items: viewOptions.map((opt) {
                            final labelWidget = Text(
                              opt.$3,
                              style: typography.bodySmall,
                              maxLines: isClaro ? 1 : null,
                              overflow: isClaro ? TextOverflow.ellipsis : null,
                            );
                            return DropdownMenuItem<String>(
                              value: opt.$1,
                              child: Row(
                                mainAxisSize: isClaro ? MainAxisSize.max : MainAxisSize.min,
                                children: [
                                  Icon(opt.$2, size: 18, color: colors.primary),
                                  const SizedBox(width: 8),
                                  if (isClaro) Expanded(child: labelWidget) else labelWidget,
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (String? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _modoVisualizacao = newValue;
                                _visualizacaoTabela = _modoVisualizacao == 'tabela';
                              });
                              if (newValue == 'dashboard') {
                                _carregarResumosNotasVisiveis();
                              }
                              if (widget.onModoChange != null) {
                                widget.onModoChange!(_modoVisualizacao);
                              }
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
                if (_modoVisualizacao != 'planejamento_macro')
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  ElevatedButton.icon(
                    onPressed: () async {
                      _service.invalidarCacheCentrosTrabalho();
                      setState(() {
                        _paginaAtual = 0;
                        _roboSyncRefreshSeq++;
                      });
                      await _loadNotasProgramadas(forceRefresh: true);
                      await _loadNotas(forceRefreshResumos: true);
                      _loadTodasNotasParaEstatisticas();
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
                  Tooltip(
                    message: 'Filtros',
                    child: OutlinedButton.icon(
                      key: const ValueKey('notas_filtros_button'),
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
                                    fontWeight: FontWeight.w600,
                                    color: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                                        ? (Theme.of(context).brightness == Brightness.dark ? Colors.white : SapTableStyle.toolbarAccent(context))
                                        : colors.textPrimary,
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
                        foregroundColor: colors.textPrimary,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(
                          color: (_filtrosExpandidos || _totalFiltrosAtivos() > 0)
                              ? SapTableStyle.toolbarAccent(context)
                              : SapTableStyle.enabledBorderColor(context),
                        ),
                        minimumSize: Size(isCompact ? 34 : 0, 32),
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 8 : 10,
                          vertical: 5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                        ),
                      ),
                      onPressed: () {
                        final willExpand = !_filtrosExpandidos;
                        setState(() {
                          _filtrosExpandidos = willExpand;
                        });
                        _saveSavedFilters();
                        if (willExpand && _opcoesFiltrosEstaoVazias()) {
                          _loadFiltros();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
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
                      foregroundColor: SapTableStyle.toolbarAccent(context),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
                      minimumSize: Size(isCompact ? 34 : 0, 32),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 10,
                        vertical: 5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                    onPressed: _exportarNotas,
                  ),
                  if (_authServiceOrNull?.currentUser?.isRoot == true) ...[
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.sell_outlined, size: 15),
                      label: isCompact ? const SizedBox.shrink() : const Text('Tags', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.textPrimary,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
                        minimumSize: Size(isCompact ? 34 : 0, 32),
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 8 : 10,
                          vertical: 5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                        ),
                      ),
                      onPressed: () async {
                        await NotaSapTagsAdminDialog.show(context, tagService: _tagService);
                        _atualizarTagsDisponiveisFiltro();
                        _carregarTagsNotasVisiveis(forceRefresh: true);
                      },
                    ),
                  ],
                    ],
                  ),
              ],
            ),
          ),

          // Filtros (painel rolável para manter filtros alcançáveis no mobile/zoom)
          if (mostrarPainelFiltros)
            usarPainelFlexivel
                ? Flexible(
                    flex: painelFlex,
                    fit: FlexFit.loose,
                    child: painelFiltros,
                  )
                : painelFiltros,

          // Barra de contexto unificada (ADD-03) com seletor de linhas e paginação rápida
          if (exibirMetricas &&
              ((_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') ||
                  (_modoVisualizacao == 'calendario' && !Responsive.isMobile(context))))
            SapTableStyle.contextBar(
              context,
              entityLabel: 'notas',
              singularEntityLabel: 'nota',
              totalCount: _totalNotas,
              pageCount: _notas.length,
              currentPage: _paginaAtual + 1,
              totalPages: SapTableStyle.calculateTotalPages(_totalNotas, _itensPorPagina),
              rowsPerPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
                  ? _itensPorPagina
                  : null,
              onRowsPerPageChanged: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards')
                  ? _alterarItensPorPagina
                  : null,
              rowsPerPageKey: const ValueKey('notas_rows_per_page_dropdown'),
              onPreviousPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
                      _totalNotas > _itensPorPagina &&
                      _paginaAtual > 0
                  ? () => _irParaPagina(_paginaAtual - 1)
                  : null,
              onNextPage: (_modoVisualizacao == 'tabela' || _modoVisualizacao == 'cards') &&
                      _totalNotas > _itensPorPagina &&
                      (_paginaAtual + 1) * _itensPorPagina < _totalNotas
                  ? () => _irParaPagina(_paginaAtual + 1)
                  : null,
              showPaginationControls:
                  !(isClaro && isMobile && temRodapePaginacao),
              extraLeading: [
                SapRoboSyncBadge(
                  tabela: SapRoboTabela.notasSap,
                  refreshTrigger: _roboSyncRefreshSeq,
                ),
                if (!_filtrosExpandidos && _filtroPeriodoVencimento != null)
                  _buildPeriodoVencimentoAtivoBadge(),
                if (_tipoFiltro != null &&
                    (isCompact || !_temSegmentoLinhasTransmissao))
                  _buildTipoFiltroAtivoChip(),
                if (_notasSelecionadas.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: SapTableStyle.toolbarAccent(context).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                      border: Border.all(color: SapTableStyle.toolbarAccent(context).withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 14, color: SapTableStyle.toolbarAccent(context)),
                        const SizedBox(width: 6),
                        Text(
                          '${_notasSelecionadas.length} selecionada${_notasSelecionadas.length > 1 ? 's' : ''}',
                          style: typography.caption.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).brightness == Brightness.dark ? Colors.white : SapTableStyle.toolbarAccent(context),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () {
                            setState(() {
                              _notasSelecionadas.clear();
                            });
                          },
                          child: Icon(Icons.close, size: 14, color: SapTableStyle.toolbarAccent(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _abrirPrevisaoEmLote,
                    icon: const Icon(Icons.calendar_month, size: 14),
                    label: const Text('Definir Previsão', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SapTableStyle.toolbarAccent(context),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 28),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                    ),
                  ),
                  if (_contarNotasSelecionadasVinculadas() > 0) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      key: const ValueKey('notas_lote_desvincular_btn'),
                      onPressed: _desvinculandoNotas
                          ? null
                          : _desvincularNotasSelecionadasEmLote,
                      icon: const Icon(Icons.link_off, size: 14),
                      label: Text(
                        'Desvincular (${_contarNotasSelecionadasVinculadas()})',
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
            )
          else if (_modoVisualizacao == 'dashboard' ||
              (_modoVisualizacao == 'calendario' && Responsive.isMobile(context)))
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
                      tabela: SapRoboTabela.notasSap,
                      refreshTrigger: _roboSyncRefreshSeq,
                      outerPadding: EdgeInsets.zero,
                    ),
                    if (_modoVisualizacao == 'dashboard') ...[
                      if (_filtroPeriodoVencimento != null)
                        _buildPeriodoVencimentoAtivoBadge(),
                      if (_filtroLocais.isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_local'),
                          label: _filtroLocais.length == 1
                              ? 'Local: ${_filtroLocais.first}'
                              : 'Locais (${_filtroLocais.length})',
                          onClear: () {
                            setState(() {
                              _filtroLocais.clear();
                              _paginaAtual = 0;
                            });
                            _saveSavedFilters();
                            _recarregarAposFiltroDashboard();
                          },
                        ),
                      if (_filtroTipos.isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_tipo'),
                          label: _filtroTipos.length == 1
                              ? 'Tipo: ${_filtroTipos.first}'
                              : 'Tipos (${_filtroTipos.length})',
                          onClear: () {
                            setState(() {
                              _filtroTipos.clear();
                              _paginaAtual = 0;
                            });
                            _saveSavedFilters();
                            _recarregarAposFiltroDashboard();
                          },
                        ),
                      if (_filtroPrioridades.isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_prioridade'),
                          label: _filtroPrioridades.length == 1
                              ? 'Prioridade: ${_filtroPrioridades.first}'
                              : 'Prioridades (${_filtroPrioridades.length})',
                          onClear: () {
                            setState(() {
                              _filtroPrioridades.clear();
                              _paginaAtual = 0;
                            });
                            _saveSavedFilters();
                            _recarregarAposFiltroDashboard();
                          },
                        ),
                      if (_filtroGPMs.isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_gpm'),
                          label: _filtroGPMs.length == 1
                              ? 'GPM: ${_filtroGPMs.first}'
                              : 'GPMs (${_filtroGPMs.length})',
                          onClear: () {
                            setState(() {
                              _filtroGPMs.clear();
                              _paginaAtual = 0;
                            });
                            _saveSavedFilters();
                            _recarregarAposFiltroDashboard();
                          },
                        ),
                      if (_filtroStatusSistema != null &&
                          _filtroStatusSistema!.trim().isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_status'),
                          label: 'Status: ${_filtroStatusSistema!.trim()}',
                          onClear: () => _toggleFiltroStatusSistemaDashboard(
                            _filtroStatusSistema!,
                          ),
                        ),
                      if (_filtroCentroTrabalho != null &&
                          _filtroCentroTrabalho!.trim().isNotEmpty)
                        _buildDashboardRemovivelChip(
                          chipKey: const ValueKey('notas_dashboard_chip_ct'),
                          label: 'CT: ${_filtroCentroTrabalho!.trim()}',
                          onClear: () {
                            setState(() {
                              _filtroCentroTrabalho = null;
                              _paginaAtual = 0;
                            });
                            _saveSavedFilters();
                            _recarregarAposFiltroDashboard(somenteSobreBase: true);
                          },
                        ),
                    ],
                  ],
                ),
              ),
            ),

          // Lista de notas (Cards ou Tabela)
          Expanded(
            flex: (mostrarPainelFiltros && usarPainelFlexivel) ? conteudoFlex : 1,
            child: _isLoading
                ? const Center(child: TFLoading(message: 'Carregando notas SAP...'))
                : _falhaConsultaNotas
                    ? Center(
                        child: SingleChildScrollView(
                          child: TFEmptyState(
                            icon: Icons.error_outline,
                            title: 'Não foi possível carregar as notas',
                            action: OutlinedButton(
                              onPressed: _loadNotas,
                              child: const Text('Tentar novamente'),
                            ),
                          ),
                        ),
                      )
                    : _notas.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: TFEmptyState(
                          icon: Icons.description_outlined,
                          title: 'Nenhuma nota encontrada',
                          description: _searchQuery.trim().isNotEmpty
                              ? 'Nenhuma nota encontrada para a busca "${_searchQuery.trim()}".'
                              : _totalNotas == 0
                                  ? 'Não há notas cadastradas ou você não tem permissão para visualizá-las.'
                                  : 'Nenhuma nota corresponde aos filtros selecionados (Total: $_totalNotas notas).',
                          action: (_totalFiltrosAtivos() > 0 ||
                                  _filtroTipoNota != null ||
                                  _filtroProgramacao != null ||
                                  _filtroAposTolerancia ||
                                  _tipoFiltro != null)
                              ? ElevatedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _filtroTipoNota = null;
                                      _filtroProgramacao = null;
                                      _filtroAposTolerancia = false;
                                      _tipoFiltro = null;
                                      _filtroLocais.clear();
                                      _filtroSalas.clear();
                                      _filtroTipos.clear();
                                      _filtroNotas.clear();
                                      _filtroPrioridades.clear();
                                      _filtroStatusUsuario.clear();
                                      _filtroResponsaveis.clear();
                                      _filtroGPMs.clear();
                                      _filtroStatusTarefa.clear();
                                      _filtroEquipesTarefa.clear();
                                      _filtroExecutoresTarefa.clear();
                                      _filtroTags.clear();
                                      _filtroPeriodoVencimento = null;
                                      _filtroAnaliseStatus = null;
                                      _filtroComAnexos = false;
                                      _filtroComComentarios = false;
                                      _filtroComMateriais = false;
                                      _filtroCentroTrabalho = null;
                                      _filtroStatusSistema = null;
                                      _paginaAtual = 0;
                                    });
                                    _saveSavedFilters();
                                    _loadNotas();
                                    _loadTodasNotasParaEstatisticas();
                                  },
                                  icon: const Icon(Icons.clear_all),
                                  label: const Text('Limpar Filtros'),
                                )
                              : null,
                          ),
                        ),
                      )
                    : _modoVisualizacao == 'planejamento_macro'
                        ? PlanejamentoMacroView(
                            onDrillDown: (filtroTipo, {valor}) {
                              setState(() {
                                _modoVisualizacao = 'tabela';
                                _visualizacaoTabela = true;
                                if (filtroTipo == 'sem_previsao') {
                                  _filtroProgramacao = 'nao_programadas';
                                } else if (filtroTipo == 'programadas') {
                                  _filtroProgramacao = 'programadas';
                                } else if (filtroTipo == 'risco_prazo') {
                                  _sortColumnIndex = 9; // Ordenar por prazo
                                  _ordenacaoAscendente = true; // Mais urgentes primeiro
                                } else if (filtroTipo == 'todas') {
                                  _filtroTipoNota = 'abertas';
                                  _filtroProgramacao = null;
                                }
                                _paginaAtual = 0;
                                _aplicarOrdenacaoEPaginacao();
                              });
                              _saveSavedFilters();
                            },
                          )
                        : _modoVisualizacao == 'calendario'
                        ? NotasSAPCalendarView(
                            mesInicial:
                                _filtroPeriodoVencimento?.start ?? widget.mesReferenciaProgramacao,
                            notas: _todasNotasOrdenadas,
                            onNotaTap: (nota) => _mostrarDetalhesNota(nota),
                          )
                        : _modoVisualizacao == 'dashboard'
                            ? NotasSAPDashboardView(
                                key: ValueKey('dashboard_${_todasNotasOrdenadas.length}_${_filtroTipoNota}_${_filtroProgramacao}_${_filtroAposTolerancia}_${_tipoFiltro}_${_notasProgramadasIds.length}_${_filtroLocais.length}_${_filtroTipos.length}_${_filtroNotas.length}_${_filtroPrioridades.length}_${_filtroStatusUsuario.length}_${_filtroResponsaveis.length}_${_filtroGPMs.length}_${_filtroAnaliseStatus}_${_filtroComAnexos}_${_filtroComComentarios}_${_filtroComMateriais}_${_filtroCentroTrabalho}_${_filtroStatusSistema}_${_filtroPeriodoVencimento?.start.toIso8601String()}_${_filtroPeriodoVencimento?.end.toIso8601String()}_$_searchQuery'),
                                notas: _todasNotasOrdenadas,
                                resumosAnalise: _resumosAnalise,
                                notasProgramadasIds: _notasProgramadasIds,
                                clock: widget.clock,
                                activeMonthFilter: _filtroPeriodoVencimento,
                                onFilterMonth: _toggleFiltroMesVencimentoDashboard,
                                onFilterLocal: (local) =>
                                    _toggleFiltroSetDashboard(_filtroLocais, local),
                                onFilterPrioridade: (prioridade) =>
                                    _toggleFiltroSetDashboard(_filtroPrioridades, prioridade),
                                onFilterTipo: (tipo) =>
                                    _toggleFiltroSetDashboard(_filtroTipos, tipo),
                                onFilterStatusSistema: _toggleFiltroStatusSistemaDashboard,
                                onFilterGpm: (gpm) =>
                                    _toggleFiltroSetDashboard(_filtroGPMs, gpm),
                                onDrillDown: ({
                                  String? statusAnalise,
                                  bool? comAnexos,
                                  bool? comMateriais,
                                  bool? comComentarios,
                                  String? centroTrabalho,
                                }) {
                                  setState(() {
                                    _modoVisualizacao = 'tabela';
                                    _visualizacaoTabela = true;
                                    if (statusAnalise != null) {
                                      _filtroAnaliseStatus =
                                          _normalizarFiltroAnaliseStatus(statusAnalise);
                                    }
                                    if (comAnexos != null) {
                                      _filtroComAnexos = comAnexos;
                                    }
                                    if (comMateriais != null) {
                                      _filtroComMateriais = comMateriais;
                                    }
                                    if (comComentarios != null) {
                                      _filtroComComentarios = comComentarios;
                                    }
                                    if (centroTrabalho != null &&
                                        centroTrabalho.trim().isNotEmpty) {
                                      _filtroCentroTrabalho = centroTrabalho.trim();
                                    }
                                    _paginaAtual = 0;
                                  });
                                  widget.onModoChange?.call(_modoVisualizacao);
                                  _saveSavedFilters();
                                  _loadNotas();
                                },
                                onRefresh: () {
                                  _loadNotas(forceRefreshResumos: true);
                                },
                              )
                            : _visualizacaoTabela
                                ? (_exibirGantt ? _buildSplitTabelaGanttView() : _buildTabelaView())
                                : ListView.builder(
                                key: const ValueKey('notas_sap_cards_list'),
                                padding: isClaro
                                    ? EdgeInsets.symmetric(vertical: spacing.sm)
                                    : null,
                                itemCount: _notas.length,
                                itemBuilder: (context, index) {
                                  final nota = _notas[index];
                                  final isProgramada = _notasProgramadasIds.contains(nota.id);
                                  return _buildNotaCard(nota, isProgramada: isProgramada);
                                },
                              ),
          ),

          // Paginação inferior compacta (mín. 36px)
          if (temRodapePaginacao)
            SapTableStyle.compactPaginationBar(
              context,
              currentPage: _paginaAtual + 1,
              totalPages: SapTableStyle.calculateTotalPages(_totalNotas, _itensPorPagina),
              onPrevious: _paginaAtual > 0
                  ? () => _irParaPagina(_paginaAtual - 1)
                  : null,
              onNext: (_paginaAtual + 1) * _itensPorPagina < _totalNotas
                  ? () => _irParaPagina(_paginaAtual + 1)
                  : null,
            ),
            ],
          );
        },
      ),
    );
  }

  bool _isTemaClaroAtivo(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final isAxiaTheme = ThemeService.getCurrentTheme() == AppTheme.axia ||
        colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite;
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        theme.brightness == Brightness.light &&
        !isAxiaTheme;
  }

  Widget _buildNotaAvatar(
    NotaSAP nota, {
    required bool isProgramada,
    required Color? statusColor,
    required bool isClaro,
    bool compact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final bgColor = _getStatusColor(nota.statusSistema);
    final fgColor = isClaro ? colors.textPrimary : Colors.white;

    return Stack(
      clipBehavior: isClaro ? Clip.none : Clip.hardEdge,
      children: [
        CircleAvatar(
          radius: isClaro && compact ? 16 : 20,
          backgroundColor: bgColor,
          child: isClaro
              ? Padding(
                  padding: const EdgeInsets.all(2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nota.tipo ?? '?',
                      style: (compact ? typography.micro : typography.labelSmall)
                          .copyWith(color: fgColor, fontWeight: FontWeight.w700),
                      maxLines: 1,
                    ),
                  ),
                )
              : Text(
                  nota.tipo ?? '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
        if (isProgramada && statusColor != null)
          Positioned(
            right: isClaro ? -2 : 0,
            top: isClaro ? -2 : 0,
            child: Container(
              padding: EdgeInsets.all(isClaro ? 2 : 4),
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
                border: isClaro
                    ? Border.all(color: colors.surface, width: 1.5)
                    : null,
              ),
              child: Icon(
                Icons.check_circle,
                color: Colors.white,
                size: isClaro ? (compact ? 10 : 12) : 14,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusSistemaChipClaro(String statusSistema) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final upper = statusSistema.toUpperCase();

    final (Color bg, Color fg, Color border) = upper.contains('MSEN') ||
            upper.contains('CONC') ||
            upper.contains('ENCE')
        ? (colors.successBackground, colors.success, colors.success)
        : upper.contains('MSPR')
            ? (colors.warningBackground, colors.warningForeground, colors.warning)
            : upper.contains('MSPN')
                ? (colors.infoBackground, colors.info, colors.info)
                : (colors.surfaceSecondary, colors.textSecondary, colors.borderDefault);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xxs),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TFRadius.r4),
        border: Border.all(color: border.withValues(alpha: 0.4)),
      ),
      child: Text(statusSistema, style: typography.micro.copyWith(color: fg)),
    );
  }

  Widget _buildNotaCard(NotaSAP nota, {bool isProgramada = false}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isClaro = _isTemaClaroAtivo(context);

    final programadasList = isProgramada ? _notasProgramadasInfo[nota.id] : null;
    // Pegar a vinculação mais recente para exibir no card (primeira da lista ordenada)
    final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null ? _getTaskStatusColor(tarefaStatus) : null;
    final toleranciaEfetiva = SapToleranciaRegras.toleranciaNota(nota);
    final fimAposTolerancia = SapToleranciaRegras.maiorFimAposTolerancia(
      programadasList,
      toleranciaEfetiva,
      statusSistema: nota.statusSistema,
    );

    final localResumo = (nota.local != null && nota.local!.trim().isNotEmpty)
        ? nota.local!.trim()
        : (nota.localInstalacao?.trim() ?? '');
    final descricaoTexto = nota.descricao?.trim() ?? '';

    final statusProgramacaoBadge = isProgramada && tarefaStatus != null
        ? TFStatusBadge(
            label: tarefaStatus,
            severity: _getTaskStatusSeverity(tarefaStatus),
            customColor: statusColor,
            icon: Icons.task,
            compact: true,
          )
        : const TFStatusBadge(
            label: 'Não Programada',
            severity: TFStatusSeverity.neutral,
            icon: Icons.cancel_outlined,
            compact: true,
          );

    final analiseBadge = NotaAnaliseBadge(
      resumo: _resumosAnalise[nota.id],
      compact: true,
      onTapStatus: () => _mostrarDetalhesNota(nota, initialTab: 1),
      onTapMateriais: () => _mostrarDetalhesNota(nota, initialTab: 2),
      onTapAnexos: () => _mostrarDetalhesNota(nota, initialTab: 3),
      onTapComentarios: () => _mostrarDetalhesNota(nota, initialTab: 4),
      onTapGlobal: () => _mostrarDetalhesNota(nota, initialTab: 0),
    );

    Widget buildCard({required bool isCompact, required bool stackDetails}) {
      Widget infoRow(String label, String? value, {bool unlimitedLines = false}) {
        return _buildInfoRow(
          label,
          value,
          claroStyle: isClaro,
          stacked: stackDetails,
          unlimitedLines: unlimitedLines,
        );
      }

      final outlinedStyle = OutlinedButton.styleFrom(
        foregroundColor: colors.primary,
        side: BorderSide(color: isClaro ? colors.borderDefault : colors.borderSubtle),
        minimumSize: isClaro ? const Size(48, 48) : null,
        tapTargetSize: isClaro ? MaterialTapTargetSize.padded : null,
        padding: isClaro
            ? EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm)
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
      );

      final elevatedStyle = ElevatedButton.styleFrom(
        backgroundColor: colors.success,
        foregroundColor: isClaro ? colors.successForeground : colors.surface,
        disabledBackgroundColor: isClaro ? colors.disabled : null,
        disabledForegroundColor: isClaro ? colors.textDisabled : null,
        elevation: isClaro ? 0 : null,
        minimumSize: isClaro ? const Size(48, 48) : null,
        tapTargetSize: isClaro ? MaterialTapTargetSize.padded : null,
        padding: isClaro
            ? EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm)
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
      );

      final footerButtons = <Widget>[
        OutlinedButton.icon(
          key: isClaro ? ValueKey('nota_card_btn_previsao_${nota.id}') : null,
          onPressed: () => _abrirPrevisaoIndividual(nota),
          icon: const Icon(Icons.calendar_month, size: 18),
          label: const Text('Previsão'),
          style: outlinedStyle,
        ),
        OutlinedButton.icon(
          key: isClaro ? ValueKey('nota_card_btn_analise_${nota.id}') : null,
          onPressed: () => _mostrarDetalhesNota(nota),
          icon: const Icon(Icons.analytics_outlined, size: 18),
          label: const Text('Análise'),
          style: outlinedStyle,
        ),
        ElevatedButton.icon(
          key: isClaro ? ValueKey('nota_card_btn_criar_tarefa_${nota.id}') : null,
          onPressed: _canEditTasks ? () => _criarTarefaDaNota(nota) : null,
          icon: const Icon(Icons.add_task, size: 18),
          label: const Text('Criar Tarefa'),
          style: elevatedStyle,
        ),
        OutlinedButton.icon(
          key: isClaro ? ValueKey('nota_card_btn_vincular_${nota.id}') : null,
          onPressed: _notasVinculando.contains(nota.id)
              ? null
              : () => _vincularNotasSelecionadas(nota),
          icon: _notasVinculando.contains(nota.id)
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: colors.primary),
                )
              : const Icon(Icons.link, size: 18),
          label: const Text('Vincular a Tarefa'),
          style: outlinedStyle,
        ),
        if (isProgramada && programadasList != null && programadasList.isNotEmpty)
          OutlinedButton.icon(
            key: ValueKey('nota_card_btn_desvincular_${nota.id}'),
            onPressed: _desvinculandoNotas
                ? null
                : () => _desvincularNotaIndividual(nota),
            icon: Icon(Icons.link_off, size: 18, color: colors.danger),
            label: Text('Desvincular', style: TextStyle(color: colors.danger)),
            style: outlinedStyle.copyWith(
              foregroundColor: WidgetStatePropertyAll(colors.danger),
              side: WidgetStatePropertyAll(BorderSide(color: colors.danger)),
            ),
          ),
      ];

      final cardColor = isProgramada && statusColor != null
          ? (isClaro
              ? Color.alphaBlend(statusColor.withValues(alpha: 0.05), colors.surface)
              : statusColor.withOpacity(0.06))
          : colors.surface;
      final cardBorderColor = isClaro && isProgramada && statusColor != null
          ? statusColor.withValues(alpha: 0.35)
          : colors.borderSubtle;

      return Card(
        key: isClaro ? ValueKey('nota_sap_card_${nota.id}') : null,
        margin: isClaro
            ? EdgeInsets.symmetric(
                horizontal: isCompact ? spacing.md : spacing.lg,
                vertical: spacing.sm,
              )
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        elevation: 0,
        clipBehavior: isClaro ? Clip.antiAlias : null,
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isClaro ? TFRadius.r12 : TFRadius.r8),
          side: BorderSide(color: cardBorderColor),
        ),
        child: ExpansionTile(
          shape: isClaro ? const Border() : null,
          collapsedShape: isClaro ? const Border() : null,
          tilePadding: isClaro
              ? EdgeInsets.symmetric(
                  horizontal: isCompact ? spacing.md : spacing.lg,
                  vertical: spacing.xs,
                )
              : null,
          childrenPadding: isClaro ? EdgeInsets.zero : null,
          iconColor: isClaro ? colors.textSecondary : null,
          collapsedIconColor: isClaro ? colors.textSecondary : null,
          leading: isClaro && isCompact
              ? null
              : _buildNotaAvatar(
                  nota,
                  isProgramada: isProgramada,
                  statusColor: statusColor,
                  isClaro: isClaro,
                ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (isClaro && isCompact) ...[
                    _buildNotaAvatar(
                      nota,
                      isProgramada: isProgramada,
                      statusColor: statusColor,
                      isClaro: true,
                      compact: true,
                    ),
                    SizedBox(width: spacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      'Nota: ${nota.nota}',
                      style: typography.cardTitle.copyWith(color: colors.textPrimary),
                      maxLines: isClaro ? 2 : null,
                      overflow: isClaro ? TextOverflow.ellipsis : null,
                    ),
                  ),
                  IconButton(
                    key: isClaro ? ValueKey('nota_card_copy_${nota.id}') : null,
                    icon: Icon(Icons.copy, size: 18, color: colors.primary),
                    padding: isClaro ? EdgeInsets.all(spacing.sm) : EdgeInsets.zero,
                    constraints: isClaro
                        ? const BoxConstraints(minWidth: 48, minHeight: 48)
                        : const BoxConstraints(),
                    style: isClaro
                        ? IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded)
                        : null,
                    onPressed: () => _copiarNota(nota.nota),
                    tooltip: 'Copiar nota',
                  ),
                  if (!isClaro || !stackDetails) ...[
                    SizedBox(width: isClaro ? spacing.xs : 8),
                    if (isClaro)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: statusProgramacaoBadge,
                      )
                    else
                      statusProgramacaoBadge,
                  ],
                ],
              ),
              if (isClaro && stackDetails) ...[
                SizedBox(height: spacing.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: statusProgramacaoBadge,
                ),
              ],
            ],
          ),
          subtitle: Padding(
            padding: isClaro ? EdgeInsets.only(top: spacing.xs) : EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isClaro && localResumo.isNotEmpty) ...[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(Icons.location_on_outlined, size: 14, color: colors.primary),
                        ),
                        SizedBox(width: spacing.xs),
                        Flexible(
                          child: Text(
                            localResumo,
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
                  ),
                  SizedBox(height: spacing.xs),
                ],
                if (isClaro ? descricaoTexto.isNotEmpty : nota.descricao != null)
                  Text(
                    isClaro ? descricaoTexto : nota.descricao!,
                    style: typography.bodyMedium.copyWith(color: colors.textSecondary),
                    maxLines: isClaro && stackDetails ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                if (isProgramada && tarefa != null) ...[
                  SizedBox(height: isClaro ? spacing.xs : 4),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: isClaro ? ValueKey('nota_card_tarefa_link_${nota.id}') : null,
                      onTap: () => _navegarParaTarefa(tarefa['id'] as String?),
                      borderRadius: BorderRadius.circular(isClaro ? TFRadius.r8 : TFRadius.r4),
                      child: ConstrainedBox(
                        constraints: isClaro
                            ? const BoxConstraints(minHeight: 48)
                            : const BoxConstraints(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isClaro
                                ? Color.alphaBlend(
                                    (statusColor ?? colors.primary).withValues(alpha: 0.10),
                                    colors.surface,
                                  )
                                : (statusColor != null
                                    ? statusColor.withOpacity(0.12)
                                    : colors.surfaceSecondary),
                            borderRadius: BorderRadius.circular(isClaro ? TFRadius.r8 : TFRadius.r4),
                            border: Border.all(
                              color: isClaro
                                  ? (statusColor ?? colors.borderDefault).withValues(alpha: 0.45)
                                  : (statusColor ?? colors.borderSubtle),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              ConstrainedBox(
                                constraints: isClaro
                                    ? BoxConstraints(maxWidth: isCompact ? 96 : 140)
                                    : const BoxConstraints(),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: statusColor ?? colors.primary,
                                    borderRadius: BorderRadius.circular(TFRadius.r4),
                                  ),
                                  child: Text(
                                    tarefaStatus ?? 'N/A',
                                    style: isClaro
                                        ? typography.micro.copyWith(color: colors.textInverse)
                                        : const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    maxLines: isClaro ? 1 : null,
                                    overflow: isClaro ? TextOverflow.ellipsis : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Tarefa: ${tarefa['tarefa'] ?? 'N/A'}',
                                  style: isClaro
                                      ? typography.bodySmall.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: colors.textPrimary,
                                        )
                                      : typography.bodyMedium.copyWith(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: colors.textPrimary,
                                        ),
                                  maxLines: isClaro && stackDetails ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SapToleranciaCirculoIcon(
                                badgeKey: ValueKey(
                                  'nota_card_tolerancia_alerta_${nota.id}',
                                ),
                                icon: Icons.arrow_forward_ios,
                                size: 14,
                                color: colors.textSecondary,
                                tolerancia: toleranciaEfetiva,
                                fimTarefa: fimAposTolerancia,
                                isMobile: isCompact,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (fimAposTolerancia != null && toleranciaEfetiva != null) ...[
                    SizedBox(height: isClaro ? spacing.xs : 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: ForaToleranciaBadge(
                        tolerancia: toleranciaEfetiva,
                        fimTarefa: fimAposTolerancia,
                      ),
                    ),
                  ],
                ],
                SizedBox(height: isClaro ? spacing.xs : 4),
                if (isClaro)
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (nota.dataVencimento != null && nota.diasRestantes != null)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: _buildPrazoBadge(nota),
                        ),
                      if (nota.criadoEm != null)
                        Text(
                          'Criado: ${_formatDate(nota.criadoEm!)}',
                          style: typography.caption.copyWith(color: colors.textSecondary),
                        ),
                      if (nota.statusSistema != null && nota.statusSistema!.trim().isNotEmpty)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: _buildStatusSistemaChipClaro(nota.statusSistema!.trim()),
                        ),
                    ],
                  )
                else
                  Row(
                    children: [
                      if (nota.criadoEm != null)
                        Text(
                          'Criado: ${_formatDate(nota.criadoEm!)}',
                          style: typography.caption.copyWith(color: colors.textSecondary),
                        ),
                      if (nota.statusSistema != null) ...[
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getStatusColor(nota.statusSistema),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                          child: Text(
                            nota.statusSistema!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                SizedBox(height: isClaro ? spacing.xs : 6),
                if (isClaro)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('nota_card_analise_trigger_${nota.id}'),
                      onTap: () => _mostrarDetalhesNota(nota, initialTab: 0),
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: analiseBadge,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  analiseBadge,
                if ((_tagsMap[nota.id] ?? []).isNotEmpty) ...[
                  SizedBox(height: isClaro ? spacing.xs : 6),
                  _buildTagsChips(_tagsMap[nota.id]!, wrap: isClaro),
                ],
              ],
            ),
          ),
          children: [
            if (isClaro) Divider(height: 1, color: colors.borderSubtle),
            Padding(
              padding: EdgeInsets.all(isClaro && isCompact ? spacing.md : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isClaro && descricaoTexto.isNotEmpty)
                    infoRow('Descrição', descricaoTexto, unlimitedLines: true),
                  infoRow('Tipo', nota.tipo),
                  infoRow('Prioridade', nota.textPrioridade),
                  infoRow('Ordem', nota.ordem),
                  if (isClaro && nota.local != null && nota.local!.trim().isNotEmpty)
                    infoRow('Local', nota.local!.trim(), unlimitedLines: true),
                  if (!isClaro ||
                      (nota.localInstalacao != null &&
                          nota.localInstalacao!.trim().isNotEmpty &&
                          nota.localInstalacao!.trim() != nota.local?.trim()))
                    infoRow(
                      isClaro && nota.local != null && nota.local!.trim().isNotEmpty
                          ? 'Local da Instalação'
                          : 'Local',
                      nota.localInstalacao,
                      unlimitedLines: isClaro,
                    ),
                  infoRow('Sala', nota.sala),
                  infoRow('Equipamento', nota.equipamento, unlimitedLines: isClaro),
                  infoRow('Status Usuário', nota.statusUsuario),
                  infoRow('Centro', nota.centro),
                  infoRow('Executor', nota.denominacaoExecutor, unlimitedLines: isClaro),
                  if (nota.inicioDesejado != null)
                    infoRow('Início Desejado', _formatDate(nota.inicioDesejado!)),
                  if (nota.conclusaoDesejada != null)
                    infoRow('Conclusão Desejada', _formatDate(nota.conclusaoDesejada!)),
                  if (nota.dataReferencia != null)
                    infoRow('Data Referência', _formatDate(nota.dataReferencia!)),
                  if (isClaro && nota.detalhes != null && nota.detalhes!.trim().isNotEmpty)
                    infoRow('Detalhes', nota.detalhes!.trim(), unlimitedLines: true),

                  // Informações das tarefas vinculadas (se programada)
                  if (isProgramada && programadasList != null && programadasList.isNotEmpty) ...[
                    Divider(height: isClaro ? spacing.xxl : 32, color: isClaro ? colors.borderSubtle : null),
                    Text(
                      'Tarefas Vinculadas (${programadasList.length})',
                      style: typography.sectionTitle.copyWith(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    ...programadasList.asMap().entries.map((entry) {
                      final index = entry.key;
                      final vinculacao = entry.value;
                      final tarefaVinculada = vinculacao['tarefa'] as Map<String, dynamic>?;
                      final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;
                      final statusTarefa = tarefaVinculada?['status'] as String?;
                      final statusColorTarefa =
                          statusTarefa != null ? _getTaskStatusColor(statusTarefa) : null;

                      final statusPill = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColorTarefa ?? colors.primary,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        child: Text(
                          statusTarefa ?? 'N/A',
                          style: isClaro
                              ? typography.micro.copyWith(color: colors.textInverse)
                              : const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                        ),
                      );

                      return Container(
                        margin: EdgeInsets.only(
                          bottom: index < programadasList.length - 1
                              ? (isClaro ? spacing.md : 16)
                              : 0,
                        ),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isClaro && statusColorTarefa != null
                              ? Color.alphaBlend(
                                  statusColorTarefa.withValues(alpha: 0.08),
                                  colors.surface,
                                )
                              : (statusColorTarefa?.withOpacity(0.08) ?? colors.surfaceSecondary),
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                          border: Border.all(
                            color: isClaro
                                ? (statusColorTarefa ?? colors.borderSubtle).withValues(alpha: 0.5)
                                : (statusColorTarefa ?? colors.borderSubtle),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isClaro)
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: spacing.sm,
                                  runSpacing: spacing.xs,
                                  children: [
                                    statusPill,
                                    ElevatedButton.icon(
                                      onPressed: () => _navegarParaTarefa(
                                        tarefaVinculada?['id'] as String?,
                                      ),
                                      icon: const Icon(Icons.open_in_new, size: 16),
                                      label: const Text('Ver'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: statusColorTarefa ?? colors.primary,
                                        foregroundColor: colors.textInverse,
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
                                      ),
                                    ),
                                    if (tarefaVinculada != null)
                                      OutlinedButton.icon(
                                        onPressed: _desvinculandoNotas
                                            ? null
                                            : () => _desvincularVinculoEspecifico(
                                                  nota,
                                                  tarefaVinculada,
                                                ),
                                        icon: Icon(Icons.link_off, size: 16, color: colors.danger),
                                        label: Text('Desvincular', style: TextStyle(color: colors.danger)),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(color: colors.danger),
                                          minimumSize: const Size(48, 48),
                                          tapTargetSize: MaterialTapTargetSize.padded,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: spacing.md,
                                            vertical: spacing.sm,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(TFRadius.r8),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              )
                            else
                              Row(
                                children: [
                                  statusPill,
                                  const Spacer(),
                                  if (tarefaVinculada != null) ...[
                                    InkWell(
                                      onTap: _desvinculandoNotas
                                          ? null
                                          : () => _desvincularVinculoEspecifico(
                                                nota,
                                                tarefaVinculada,
                                              ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.dangerBackground,
                                          borderRadius: BorderRadius.circular(TFRadius.r4),
                                          border: Border.all(color: colors.danger),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.link_off, color: colors.danger, size: 14),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Desvincular',
                                              style: TextStyle(
                                                color: colors.danger,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  InkWell(
                                    onTap: () => _navegarParaTarefa(
                                      tarefaVinculada?['id'] as String?,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColorTarefa ?? colors.primary,
                                        borderRadius: BorderRadius.circular(TFRadius.r4),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.open_in_new, color: Colors.white, size: 14),
                                          SizedBox(width: 4),
                                          Text(
                                            'Ver',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 8),
                            Builder(
                              builder: (context) {
                                final fimItem = SapToleranciaRegras.parseData(
                                  tarefaVinculada?['data_fim'],
                                );
                                if (toleranciaEfetiva == null ||
                                    fimItem == null ||
                                    !SapToleranciaRegras.notaComFimForaTolerancia(
                                      nota,
                                      fimItem,
                                    )) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: ForaToleranciaBadge(
                                      tolerancia: toleranciaEfetiva,
                                      fimTarefa: fimItem,
                                    ),
                                  ),
                                );
                              },
                            ),
                            infoRow('Tarefa', tarefaVinculada?['tarefa']?.toString(),
                                unlimitedLines: isClaro),
                            infoRow('Regional', tarefaVinculada?['regional']?.toString()),
                            infoRow('Divisão', tarefaVinculada?['divisao']?.toString()),
                            infoRow('Local', tarefaVinculada?['local']?.toString(),
                                unlimitedLines: isClaro),
                            infoRow('Tipo', tarefaVinculada?['tipo']?.toString()),
                            infoRow('Ordem', tarefaVinculada?['ordem']?.toString()),
                            if (tarefaVinculada?['data_inicio'] != null &&
                                tarefaVinculada?['data_fim'] != null)
                              infoRow(
                                'Período',
                                '${_formatDate(tarefaVinculada!['data_inicio'] is String ? DateTime.parse(tarefaVinculada['data_inicio']) : tarefaVinculada['data_inicio'] as DateTime)} - ${_formatDate(tarefaVinculada['data_fim'] is String ? DateTime.parse(tarefaVinculada['data_fim']) : tarefaVinculada['data_fim'] as DateTime)}',
                              ),
                            if (vinculadoEm != null)
                              infoRow(
                                'Vinculado em',
                                '${_formatDate(vinculadoEm)} ${vinculadoEm.hour.toString().padLeft(2, '0')}:${vinculadoEm.minute.toString().padLeft(2, '0')}',
                              ),
                          ],
                        ),
                      );
                    }),
                  ],

                  if (isClaro)
                    Divider(height: spacing.xxl, color: colors.borderSubtle)
                  else
                    const SizedBox(height: 16),
                  if (isClaro)
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        key: ValueKey('nota_card_footer_actions_${nota.id}'),
                        alignment: isCompact ? WrapAlignment.start : WrapAlignment.end,
                        spacing: spacing.sm,
                        runSpacing: spacing.sm,
                        children: footerButtons,
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: footerButtons,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (!isClaro) {
      return buildCard(isCompact: false, stackDetails: false);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
        final isCompact = localWidth < TFBreakpoints.xs;
        final stackDetails = isCompact || textScale >= 1.3;
        return buildCard(isCompact: isCompact, stackDetails: stackDetails);
      },
    );
  }

  Widget _buildInfoRow(
    String label,
    String? value, {
    bool claroStyle = false,
    bool stacked = false,
    bool unlimitedLines = false,
  }) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    final isUnlimited = unlimitedLines || label == 'Detalhes';
    final int? effectiveMaxLines = isUnlimited ? null : 3;
    final effectiveOverflow =
        isUnlimited ? TextOverflow.visible : TextOverflow.ellipsis;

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
                maxLines: effectiveMaxLines,
                overflow: effectiveOverflow,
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
                maxLines: effectiveMaxLines,
                overflow: effectiveOverflow,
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
            child: Text(
              value,
              maxLines: effectiveMaxLines,
              overflow: effectiveOverflow,
            ),
          ),
        ],
      ),
    );
  }

  // Toggle switch com 3 ícones (vegetação, trator, manutenção)
  // Só aparece se o usuário tiver o segmento "Linhas de Transmissão"
  Widget _buildTipoToggle() {
    // Só mostrar se o usuário tiver o segmento "Linhas de Transmissão"
    if (!_temSegmentoLinhasTransmissao) {
      return const SizedBox.shrink();
    }

    final colors = context.tfColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTipoToggleButton(
            icon: Icons.eco, // Vegetação
            value: 'vegetacao',
            tooltip: 'Vegetação (PD)',
            contador: _contadorVegetacao,
          ),
          _buildTipoToggleButton(
            icon: Icons.agriculture, // Trator
            value: 'trator',
            tooltip: 'Trator (TR)',
            contador: _contadorTrator,
          ),
          _buildTipoToggleButton(
            icon: Icons.build, // Manutenção
            value: 'manutencao',
            tooltip: 'Manutenção (MT)',
            contador: _contadorManutencao,
          ),
        ],
      ),
    );
  }

  Widget _buildTipoToggleButton({
    required IconData icon,
    required String value,
    required String tooltip,
    required int contador,
  }) {
    final colors = context.tfColors;
    final isSelected = _tipoFiltro == value;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () {
          setState(() {
            // Se clicar no mesmo, deseleciona (mostra todos)
            _tipoFiltro = _tipoFiltro == value ? null : value;
          });
          _saveSavedFilters();
          // Recarregar notas com o novo filtro
          _loadNotas();
        },
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? colors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ícone
              Icon(
                icon,
                size: 20,
                color: isSelected ? colors.surface : colors.textSecondary,
              ),
              // Badge abaixo do ícone
              if (contador > 0)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.danger,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 20,
                    minHeight: 16,
                  ),
                  child: Text(
                    contador > 99 ? '99+' : contador.toString(),
                    style: TextStyle(
                      color: colors.surface,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                const SizedBox(height: 20), // Espaço para manter alinhamento
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    return Colors.grey;
  }

  Color _getStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null) return Colors.grey;
    final status = statusUsuario.toUpperCase();
    if (status.contains('REGI')) return Colors.red;
    if (status.contains('EMAN')) return Colors.orange;
    if (status.contains('ANLS')) return Colors.yellow[700] ?? Colors.amber;
    if (status.contains('CONC')) return Colors.green;
    if (status.contains('CANC')) return Colors.black;
    return Colors.grey;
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

  Widget _buildMultiSelectFilterField(
    String label,
    Set<String> selectedValues,
    List<String> options,
    Function(Set<String>) onChanged, {
    String? searchHint,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    // Função para calcular valores disponíveis dinamicamente a partir de _todasNotasOrdenadas
    List<String> calcularOpcoesDisponiveis(String campo) {
      if (campo == 'Tags') {
        return _tagsDisponiveisParaFiltro;
      }
      if (campo == 'Status (Tarefa)') {
        return _statusTarefaDisponiveis.isNotEmpty ? _statusTarefaDisponiveis : options;
      }
      if (campo == 'Equipe (Tarefa)') {
        return _equipesTarefaDisponiveis.isNotEmpty ? _equipesTarefaDisponiveis : options;
      }
      if (campo == 'Executor (Tarefa)') {
        return _executoresTarefaDisponiveis.isNotEmpty ? _executoresTarefaDisponiveis : options;
      }
      if (_todasNotasOrdenadas.isEmpty) {
        return options; // Fallback para valores iniciais
      }
      
      final valoresSet = <String>{};
      for (var nota in _todasNotasOrdenadas) {
        String? valor;
        switch (campo) {
          case 'Local':
            valor = nota.local;
            break;
          case 'Sala':
            valor = nota.sala;
            break;
          case 'Tipo':
            valor = nota.tipo;
            break;
          case 'Nota':
            valor = nota.nota;
            break;
          case 'Prioridade':
            valor = nota.textPrioridade;
            break;
          case 'Status Usuário':
            valor = nota.statusUsuario;
            break;
          case 'Responsável':
            valor = nota.denominacaoExecutor;
            break;
          case 'GPM':
            valor = nota.gpm;
            break;
        }
        if (valor != null && valor.isNotEmpty) {
          valoresSet.add(valor);
        }
      }
      return valoresSet.toList()..sort();
    }
    
    return InkWell(
      onTap: () async {
        // Se for o filtro de Tags, garantir sincronização das opções do catálogo
        if (label == 'Tags' && !_usaListaEmMemoria) {
          await _atualizarTagsDisponiveisFiltro();
        }
        // Usar as opções carregadas por _loadFiltros() (lógica exclude-self):
        // o próprio filtro mantém todas as opções disponíveis, enquanto os demais
        // refletem as combinações possíveis.
        var opcoesAtualizadas = _getOpcoesParaFiltro(label);
        if (opcoesAtualizadas.isEmpty) {
          await _loadFiltros();
          if (!mounted) return;
          opcoesAtualizadas = _getOpcoesParaFiltro(label);
        }
        if (opcoesAtualizadas.isEmpty) {
          opcoesAtualizadas = calcularOpcoesDisponiveis(label);
        }
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => MultiSelectFilterDialog(
            title: label,
            options: opcoesAtualizadas,
            selectedValues: selectedValues,
            onSelectionChanged: (newValues) {
              onChanged(newValues);
              setState(() {
                _paginaAtual = 0;
              });
              _loadNotas();
              _loadTodasNotasParaEstatisticas();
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

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _editarTarefaVinculada(Task task) async {
    if (!await _ensureCanEditTasks()) return;
    try {
      final taskService = TaskService();
      final taskAtualizada = await taskService.getTaskById(task.id) ?? task;
      if (!mounted) return;

      final result = await showDialog<Task>(
        context: context,
        builder: (context) => TaskFormDialog(
          task: taskAtualizada,
          startDate: taskAtualizada.dataInicio,
          endDate: taskAtualizada.dataFim,
        ),
      );

      if (result != null) {
        final updated = await taskService.updateTask(taskAtualizada.id, result);
        if (updated != null) {
          await _loadNotasProgramadas(
            forceRefresh: true,
            recarregarLista: true,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Atividade atualizada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      }
    } catch (e) {
      print('⚠️ Erro ao editar tarefa vinculada: $e');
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
            onEdit: (t) => _editarTarefaVinculada(t),
            onUpdated: (updatedTask) {
              _loadNotasProgramadas(
                forceRefresh: true,
                recarregarLista: true,
              );
            },
          ),
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tarefa não encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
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

  int _contarNotasSelecionadasVinculadas() {
    if (_notasSelecionadas.isEmpty) return 0;
    return _notasSelecionadas.where((id) {
      final list = _notasProgramadasInfo[id];
      return list != null && list.isNotEmpty;
    }).length;
  }

  Future<void> _desvincularNotaIndividual(NotaSAP nota) async {
    final vinculos = _notasProgramadasInfo[nota.id];
    if (vinculos == null || vinculos.isEmpty) return;

    if (vinculos.length == 1) {
      final tarefa = vinculos.first['tarefa'] as Map<String, dynamic>?;
      final taskId = tarefa?['id']?.toString();
      if (taskId == null || taskId.isEmpty) return;
      final nomeTarefa = tarefa?['tarefa']?.toString() ?? 'Tarefa vinculada';
      final foraTol = _vinculoNotaEstaAposTolerancia(nota, vinculos.first);

      final confirmar = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('Desvincular Nota ${nota.nota}?'),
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
              if (nota.ordem != null && nota.ordem!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Se não restarem outras notas da ordem ${nota.ordem}, a ordem também será desvinculada da tarefa.',
                  style: TextStyle(fontSize: 12, color: context.tfColors.textSecondary),
                ),
              ],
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
                backgroundColor: context.tfColors.danger,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );

      if (confirmar == true) {
        await _executarDesvinculacaoNotas([
          (notaId: nota.id, notaNumero: nota.nota, taskId: taskId),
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
      if (_vinculoNotaEstaAposTolerancia(nota, v)) {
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
          title: Text('Desvincular Nota ${nota.nota}'),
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
                    final fora = _vinculoNotaEstaAposTolerancia(nota, v);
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
                                color: context.tfColors.danger,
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
                backgroundColor: context.tfColors.danger,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmar == true && selecionados.isNotEmpty) {
      await _executarDesvinculacaoNotas([
        for (final tId in selecionados)
          (notaId: nota.id, notaNumero: nota.nota, taskId: tId),
      ]);
    }
  }

  Future<void> _desvincularVinculoEspecifico(
    NotaSAP nota,
    Map<String, dynamic> tarefa,
  ) async {
    final taskId = tarefa['id']?.toString();
    if (taskId == null || taskId.isEmpty) return;
    final nomeTarefa = tarefa['tarefa']?.toString() ?? 'Tarefa vinculada';

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text('Desvincular Nota ${nota.nota}?'),
        content: Text('Remover o vínculo com a tarefa "$nomeTarefa"?'),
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
              backgroundColor: context.tfColors.danger,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _executarDesvinculacaoNotas([
        (notaId: nota.id, notaNumero: nota.nota, taskId: taskId),
      ]);
    }
  }

  Future<void> _desvincularNotasSelecionadasEmLote() async {
    if (_desvinculandoNotas) return;
    final baseNotas = <String, NotaSAP>{
      for (final n in _notas) n.id: n,
      for (final n in _notasBaseCarregadas) n.id: n,
      for (final n in _notasOriginaisEmMemoria) n.id: n,
    };

    final todosPares = <({String notaId, String notaNumero, String taskId})>[];
    final paresAposTol = <({String notaId, String notaNumero, String taskId})>[];
    final seen = <String>{};

    for (final notaId in _notasSelecionadas) {
      final nota = baseNotas[notaId];
      final vinculos = _notasProgramadasInfo[notaId];
      if (nota == null || vinculos == null || vinculos.isEmpty) continue;
      for (final v in vinculos) {
        final t = v['tarefa'] as Map<String, dynamic>?;
        final taskId = t?['id']?.toString();
        if (taskId == null || taskId.isEmpty) continue;
        final pairKey = '$notaId::$taskId';
        if (!seen.add(pairKey)) continue;
        final par = (notaId: notaId, notaNumero: nota.nota, taskId: taskId);
        todosPares.add(par);
        if (_vinculoNotaEstaAposTolerancia(nota, v)) {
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
              content: Text('Nenhuma nota selecionada possui tarefas vinculadas.'),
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
          final notasAfetadas = alvo.map((p) => p.notaId).toSet().length;
          return AlertDialog(
            title: const Text('Desvincular notas selecionadas?'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Serão removidos ${alvo.length} vínculo(s) em $notasAfetadas nota(s).',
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
                    'Se não restarem outras notas da mesma ordem na tarefa, a ordem associada também será desvinculada.',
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
      await _executarDesvinculacaoNotas(alvo);
    }
  }

  Future<void> _executarDesvinculacaoNotas(
    List<({String notaId, String notaNumero, String taskId})> pares,
  ) async {
    if (pares.isEmpty || _desvinculandoNotas) return;
    if (mounted) {
      setState(() => _desvinculandoNotas = true);
    } else {
      _desvinculandoNotas = true;
    }

    int sucessos = 0;
    int falhas = 0;
    final paresRemovidos = <({String notaId, String taskId})>[];

    try {
      final chamarServico = !_usaListaEmMemoria || widget.notaSapService != null;
      if (chamarServico && pares.length > 2 && widget.notaSapService == null) {
        final lote = await _service.desvincularNotasEmLote(pares);
        sucessos = lote.sucessos;
        falhas = lote.falhas;
        paresRemovidos.addAll(lote.removidos);
      } else {
        for (final par in pares) {
          try {
            if (chamarServico) {
              await _service.desvincularNotaDeTarefa(par.taskId, par.notaId);
            }
            sucessos++;
            paresRemovidos.add((notaId: par.notaId, taskId: par.taskId));
          } catch (e) {
            falhas++;
            debugPrint('Erro ao desvincular nota ${par.notaNumero}: $e');
          }
        }
      }

      if (mounted && paresRemovidos.isNotEmpty) {
        setState(() {
          for (final item in paresRemovidos) {
            final lista = _notasProgramadasInfo[item.notaId];
            if (lista == null) continue;
            lista.removeWhere((v) {
              final t = v['tarefa'] as Map<String, dynamic>?;
              final tId = v['task_id']?.toString() ?? t?['id']?.toString();
              return tId == item.taskId;
            });
            if (lista.isEmpty) {
              _notasProgramadasInfo.remove(item.notaId);
              _notasProgramadasIds.remove(item.notaId);
              _notasSelecionadas.remove(item.notaId);
            } else if (_filtroAposTolerancia) {
              _notasSelecionadas.remove(item.notaId);
            }
          }
        });

        if (_usaListaEmMemoria) {
          _aplicarFiltrosEmMemoria();
        } else {
          _reaplicarFiltrosLocaisSobreBaseCarregada();
          await _loadNotasProgramadas(forceRefresh: true);
          if (mounted) {
            await _loadNotas();
            _loadTodasNotasParaEstatisticas();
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
        setState(() => _desvinculandoNotas = false);
      } else {
        _desvinculandoNotas = false;
      }
    }
  }

  void _mostrarTodasVinculacoes(NotaSAP nota, List<Map<String, dynamic>> vinculacoes) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r12),
          side: BorderSide(color: colors.borderSubtle),
        ),
        title: Row(
          children: [
            Icon(Icons.task, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tarefas Vinculadas à Nota ${nota.nota}',
                style: typography.sectionTitle.copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: vinculacoes.asMap().entries.map((entry) {
                final index = entry.key;
                final vinculacao = entry.value;
                final tarefa = vinculacao['tarefa'] as Map<String, dynamic>?;
                final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;
                final statusTarefa = tarefa?['status'] as String?;
                final statusColorTarefa = statusTarefa != null ? _getTaskStatusColor(statusTarefa) : null;
                
                return Container(
                  margin: EdgeInsets.only(bottom: index < vinculacoes.length - 1 ? 16 : 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: statusColorTarefa?.withOpacity(0.08) ?? colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                    border: Border.all(
                      color: statusColorTarefa ?? colors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColorTarefa ?? colors.primary,
                              borderRadius: BorderRadius.circular(TFRadius.r4),
                            ),
                            child: Text(
                              statusTarefa ?? 'N/A',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (tarefa != null) ...[
                            InkWell(
                              onTap: _desvinculandoNotas
                                  ? null
                                  : () {
                                      Navigator.pop(context);
                                      _desvincularVinculoEspecifico(nota, tarefa);
                                    },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colors.dangerBackground,
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                  border: Border.all(color: colors.danger),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.link_off, color: colors.danger, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Desvincular',
                                      style: TextStyle(
                                        color: colors.danger,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          InkWell(
                            onTap: () {
                              Navigator.pop(context); // Fechar este diálogo
                              _navegarParaTarefa(tarefa?['id'] as String?);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: statusColorTarefa ?? colors.primary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.open_in_new, color: Colors.white, size: 14),
                                  SizedBox(width: 4),
                                  Text(
                                    'Ver Tarefa',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final tol = SapToleranciaRegras.toleranciaNota(nota);
                          final fimItem = SapToleranciaRegras.parseData(
                            tarefa?['data_fim'],
                          );
                          if (tol == null ||
                              fimItem == null ||
                              !SapToleranciaRegras.notaComFimForaTolerancia(
                                nota,
                                fimItem,
                              )) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: ForaToleranciaBadge(
                                tolerancia: tol,
                                fimTarefa: fimItem,
                              ),
                            ),
                          );
                        },
                      ),
                      _buildInfoRow('Tarefa', tarefa?['tarefa']?.toString()),
                      _buildInfoRow('Regional', tarefa?['regional']?.toString()),
                      _buildInfoRow('Divisão', tarefa?['divisao']?.toString()),
                      _buildInfoRow('Local', tarefa?['local']?.toString()),
                      _buildInfoRow('Tipo', tarefa?['tipo']?.toString()),
                      _buildInfoRow('Ordem', tarefa?['ordem']?.toString()),
                      if (tarefa?['data_inicio'] != null && tarefa?['data_fim'] != null)
                        _buildInfoRow(
                          'Período',
                          '${_formatDate(tarefa!['data_inicio'] is String ? DateTime.parse(tarefa['data_inicio']) : tarefa['data_inicio'] as DateTime)} - ${_formatDate(tarefa['data_fim'] is String ? DateTime.parse(tarefa['data_fim']) : tarefa['data_fim'] as DateTime)}',
                        ),
                      if (vinculadoEm != null)
                        _buildInfoRow(
                          'Vinculado em',
                          '${_formatDate(vinculadoEm)} ${vinculadoEm.hour.toString().padLeft(2, '0')}:${vinculadoEm.minute.toString().padLeft(2, '0')}',
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fechar', style: TextStyle(color: colors.primary)),
          ),
        ],
      ),
    );
  }

  Task _convertNotaSAPToTask(NotaSAP nota) {
    final listVinc = _notasProgramadasInfo[nota.id];
    final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
    final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;

    final id = tarefaVinc?['id'] as String? ?? 'simulado_${nota.id}';
    final status = tarefaVinc?['status'] as String? ?? 'ANDA';
    final regional = tarefaVinc?['regional'] as String? ?? '';
    final divisao = tarefaVinc?['divisao'] as String? ?? '';
    final tipo = tarefaVinc?['tipo'] as String? ?? nota.tipo ?? 'NM';
    final nomeTarefa = tarefaVinc?['tarefa'] as String? ?? nota.descricao ?? 'Nota ${nota.nota}';
    final coordenador = tarefaVinc?['coordenador'] as String? ?? '';
    
    DateTime inicio = DateTime.now();
    if (tarefaVinc?['data_inicio'] != null) {
      if (tarefaVinc!['data_inicio'] is String) {
        inicio = DateTime.parse(tarefaVinc['data_inicio'] as String);
      } else {
        inicio = tarefaVinc['data_inicio'] as DateTime;
      }
    } else {
      inicio = nota.inicioDesejado ?? nota.data ?? DateTime.now();
    }

    DateTime fim = DateTime.now().add(const Duration(days: 1));
    if (tarefaVinc?['data_fim'] != null) {
      if (tarefaVinc!['data_fim'] is String) {
        fim = DateTime.parse(tarefaVinc['data_fim'] as String);
      } else {
        fim = tarefaVinc['data_fim'] as DateTime;
      }
    } else {
      fim = nota.conclusaoDesejada ?? nota.dataVencimento ?? DateTime.now().add(const Duration(days: 1));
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
      ordem: nota.ordem,
      si: tarefaVinc?['si'] as String? ?? '',
      observacoes: nota.detalhes,
      prioridade: nota.textPrioridade,
    );
  }

  Widget _buildSplitTabelaGanttView() {
    final List<Task> tasksForGantt = _notas.map((n) => _convertNotaSAPToTask(n)).toList();
    
    DateTime ganttStartDate = DateTime.now().subtract(const Duration(days: 7));
    DateTime ganttEndDate = DateTime.now().add(const Duration(days: 30));
    
    if (_notas.isNotEmpty) {
      DateTime? minDate;
      DateTime? maxDate;
      for (final nota in _notas) {
        final listVinc = _notasProgramadasInfo[nota.id];
        final programadaInfo = listVinc?.isNotEmpty == true ? listVinc!.first : null;
        final tarefaVinc = programadaInfo?['tarefa'] as Map<String, dynamic>?;
        
        DateTime? inicio = nota.inicioDesejado ?? nota.data;
        if (tarefaVinc?['data_inicio'] != null) {
          inicio = tarefaVinc!['data_inicio'] is String 
              ? DateTime.parse(tarefaVinc['data_inicio'] as String) 
              : tarefaVinc['data_inicio'] as DateTime;
        }
        
        DateTime? fim = nota.conclusaoDesejada ?? nota.dataVencimento;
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
        key: ValueKey('gantt_chart_notas_${tasksForGantt.length}_${_ganttScale}'),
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
    final isClaro = _isTemaClaroAtivo(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final headingRowHeight = textScale > 1.2
        ? SapTableStyle.headingRowHeight * textScale.clamp(1.0, 1.5)
        : SapTableStyle.headingRowHeight;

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
          sortColumnIndex: _sortColumnIndex,
          sortAscending: _ordenacaoAscendente,
          border: SapTableStyle.tableBorder(context),
          headingRowColor: WidgetStateProperty.all(SapTableStyle.headerNavy(context)),
          headingRowHeight: headingRowHeight,
          dataRowMinHeight: SapTableStyle.dataRowMinHeight(context),
          dataRowMaxHeight: (isClaro || textScale > 1.2)
              ? double.infinity
              : SapTableStyle.dataRowMaxHeight(context),
          columnSpacing: SapTableStyle.columnSpacing,
          horizontalMargin: SapTableStyle.horizontalMargin,
          dividerThickness: SapTableStyle.dividerThickness,
          columns: [
            DataColumn( // 0. Checkbox "selecionar todos" — sem onSort
              label: Theme(
                data: Theme.of(context).copyWith(checkboxTheme: SapTableStyle.headerCheckboxTheme()),
                child: Checkbox(
                  value: _notasSelecionadas.length == _notas.length && _notas.isNotEmpty,
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        _notasSelecionadas = _notas.map((n) => n.id).toSet();
                      } else {
                        _notasSelecionadas.clear();
                      }
                    });
                  },
                ),
              ),
            ),
            DataColumn(label: Text('Ações', style: headerStyle)), // 1. Ações (não ordena)
            DataColumn( // 2. Análise técnica e Tags
              label: Text('Análise / Tags', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 3. Status tarefa
              label: Text('Status', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn(label: Text('Tarefa Vinculada', style: headerStyle)), // 3. não ordena
            DataColumn( // 4. Local
              label: Text('Local', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 5. Sala
              label: Text('Sala', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 6. Descrição
              label: Text('Descrição', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 7. Tipo
              label: Text('Tipo', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 8. Prazo
              label: Text('Prazo', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 9. Nota
              label: Text('Nota', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 10. Criado em
              label: Text('Criado em', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 11. Prioridade
              label: Text('Prioridade', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 12. Status Usuário
              label: Text('Status Usuário', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 13. Responsável
              label: Text('Responsável', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 14. Local da Instalação
              label: Text('Local da Instalação', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 15. Ordem
              label: Text('Ordem', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 16. Centro Trabalho
              label: Text('Centro Trabalho', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 17. GPM
              label: Text('GPM', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 18. Status do Sistema
              label: Text('Status do Sistema', style: headerStyle),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn(label: Text('Detalhes', style: headerStyle)), // 19. Detalhes (não ordena)
            DataColumn(label: Text('Tags', style: headerStyle)), // 20. Tags (não ordena)
          ],
          rows: _notas.map((nota) {
            final isProgramada = _notasProgramadasIds.contains(nota.id);
            final programadasList = isProgramada ? _notasProgramadasInfo[nota.id] : null;
            // Pegar a vinculação mais recente para exibir na tabela (primeira da lista ordenada)
            final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
            final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
            final tarefaStatus = tarefa?['status'] as String?;
            final statusColor = tarefaStatus != null ? _getTaskStatusColor(tarefaStatus) : null;
            final totalVinculacoes = programadasList?.length ?? 0;
            final toleranciaEfetiva = SapToleranciaRegras.toleranciaNota(nota);
            final fimAposTolerancia = SapToleranciaRegras.maiorFimAposTolerancia(
              programadasList,
              toleranciaEfetiva,
              statusSistema: nota.statusSistema,
            );
            
            final isSelected = _notasSelecionadas.contains(nota.id);
            return DataRow(
              selected: isSelected,
              color: SapTableStyle.rowColor(
                context,
                isSelected: isSelected,
                isProgramada: isProgramada,
                statusColor: statusColor,
              ),
              cells: [
                // 0. CHECKBOX DE SELEÇÃO
                DataCell(
                  Checkbox(
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _notasSelecionadas.add(nota.id);
                        } else {
                          _notasSelecionadas.remove(nota.id);
                        }
                      });
                    },
                  ),
                ),
                // 1. AÇÕES
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'Visualizar',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _mostrarDetalhesNota(nota),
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
                            onTap: _canEditTasks ? () => _criarTarefaDaNota(nota) : null,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: Icon(Icons.add_task, size: 16, color: colors.success),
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
                            onTap: _notasVinculando.contains(nota.id)
                                ? null
                                : () => _vincularNotasSelecionadas(nota),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: _notasVinculando.contains(nota.id)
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
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Previsão de Atendimento',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _abrirPrevisaoIndividual(nota),
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                                border: Border.all(color: colors.borderSubtle),
                              ),
                              child: Icon(Icons.calendar_month, size: 16, color: colors.primary),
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
                              key: ValueKey('nota_tabela_desvincular_${nota.id}'),
                              onTap: _desvinculandoNotas
                                  ? null
                                  : () => _desvincularNotaIndividual(nota),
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
                // 2. ANÁLISE TÉCNICA E TAGS
                DataCell(
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NotaAnaliseBadge(
                          resumo: _resumosAnalise[nota.id],
                          compact: true,
                          onTapStatus: () => _mostrarDetalhesNota(nota, initialTab: 1),
                          onTapMateriais: () => _mostrarDetalhesNota(nota, initialTab: 2),
                          onTapAnexos: () => _mostrarDetalhesNota(nota, initialTab: 3),
                          onTapComentarios: () => _mostrarDetalhesNota(nota, initialTab: 4),
                          onTapGlobal: () => _mostrarDetalhesNota(nota, initialTab: 0),
                        ),
                        if ((_tagsMap[nota.id] ?? []).isNotEmpty) ...[
                          const SizedBox(height: 3),
                          InkWell(
                            onTap: () => _mostrarDetalhesNota(nota, initialTab: 0),
                            borderRadius: BorderRadius.circular(4),
                            child: _buildTagsChips(_tagsMap[nota.id]!),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // 3. STATUS DA TAREFA
                DataCell(
                  isProgramada && tarefaStatus != null
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TFStatusBadge(
                              label: tarefaStatus,
                              severity: _getTaskStatusSeverity(tarefaStatus),
                              customColor: statusColor,
                              icon: Icons.task,
                              compact: true,
                            ),
                            if (totalVinculacoes > 1) ...[
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (statusColor ?? colors.primary).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                ),
                                child: Text(
                                  '+${totalVinculacoes - 1}',
                                  style: typography.caption.copyWith(
                                    color: statusColor ?? colors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      : const TFStatusBadge(
                          label: 'Não Programada',
                          severity: TFStatusSeverity.neutral,
                          icon: Icons.cancel_outlined,
                          compact: true,
                        ),
                ),
                // 3. TAREFA VINCULADA
                DataCell(
                  isProgramada && tarefa != null
                      ? InkWell(
                          onTap: totalVinculacoes > 1
                              ? () => _mostrarTodasVinculacoes(nota, programadasList!)
                              : () => _navegarParaTarefa(tarefa['id'] as String?),
                          child: SizedBox(
                            width: 200,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    tarefa['tarefa']?.toString() ?? '-',
                                    style: typography.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w500,
                                      color: totalVinculacoes > 1 ? colors.warning : SapTableStyle.linkColor(context),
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
                                      color: colors.warning.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(TFRadius.r4),
                                    ),
                                    child: Text(
                                      '$totalVinculacoes',
                                      style: typography.caption.copyWith(
                                        color: colors.warning,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 9,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 4),
                                SapToleranciaCirculoIcon(
                                  badgeKey: ValueKey(
                                    'nota_tabela_tolerancia_alerta_${nota.id}',
                                  ),
                                  icon: totalVinculacoes > 1
                                      ? Icons.list
                                      : Icons.open_in_new,
                                  size: 14,
                                  color: totalVinculacoes > 1
                                      ? colors.warning
                                      : colors.primary,
                                  tolerancia: toleranciaEfetiva,
                                  fimTarefa: fimAposTolerancia,
                                ),
                              ],
                            ),
                          ),
                        )
                      : Text('-', style: typography.bodyMedium.copyWith(color: colors.textDisabled)),
                ),
                // 4. LOCAL
                DataCell(
                  Builder(
                    builder: (context) {
                      final localColor = _getLocalColor(nota.local);
                      final textColor = _getLocalTextColor(localColor);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: localColor,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                          border: Border.all(
                            color: nota.local != null && nota.local!.isNotEmpty 
                                ? localColor.withOpacity(0.8)
                                : colors.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          nota.local ?? '-',
                          style: TextStyle(
                            fontWeight: nota.local != null && nota.local!.isNotEmpty 
                                ? FontWeight.bold 
                                : FontWeight.normal,
                            color: textColor,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // 5. SALA
                DataCell(
                  SizedBox(
                    width: 89,
                    child: Text(
                      (nota.sala ?? '-').trim(),
                      style: typography.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 6. DESCRIÇÃO
                DataCell(
                  SizedBox(
                    width: 243,
                    child: Text(
                      nota.descricao ?? '-',
                      style: typography.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 7. TIPO
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      nota.tipo ?? '-',
                      style: typography.caption.copyWith(color: colors.textPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                // 8. PRAZO
                DataCell(
                  _buildPrazoBadge(nota),
                ),
                // 9. NOTA
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nota.nota,
                        style: typography.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _copiarNota(nota.nota),
                        child: Icon(Icons.copy, size: 16, color: colors.primary),
                      ),
                    ],
                  ),
                  onTap: () => _mostrarDetalhesNota(nota),
                ),
                // 10. CRIADO EM
                DataCell(
                  Text(
                    nota.criadoEm != null ? _formatDate(nota.criadoEm!) : '-',
                    style: typography.bodyMedium,
                  ),
                ),
                // 11. PRIORIDADE
                DataCell(Text(nota.textPrioridade ?? '-', style: typography.bodyMedium)),
                // 12. STATUS USUÁRIO
                DataCell(
                  Builder(
                    builder: (context) {
                      final statusColor = _getStatusUsuarioColor(nota.statusUsuario);
                      final textColor = statusColor == Colors.black 
                          ? Colors.white 
                          : statusColor == (Colors.yellow[700] ?? Colors.amber)
                              ? Colors.black
                              : Colors.white;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        child: Text(
                          nota.statusUsuario ?? '-',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                            fontSize: 11,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // 13. RESPONSÁVEL
                DataCell(
                  SizedBox(
                    width: 162,
                    child: Text(
                      nota.denominacaoExecutor ?? '-',
                      style: typography.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 14. LOCAL DA INSTALAÇÃO
                DataCell(
                  SizedBox(
                    width: 162,
                    child: Text(
                      nota.localInstalacao ?? '-',
                      style: typography.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 15. ORDEM
                DataCell(
                  Text(nota.ordem ?? '-', style: typography.bodyMedium),
                ),
                // 16. CENTRO TRABALHO
                DataCell(
                  SizedBox(
                    width: 122,
                    child: Text(
                      (nota.centroTrabalhoResponsavel ?? '-').trim(),
                      style: typography.bodyMedium.copyWith(fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 17. GPM
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3.2),
                    decoration: BoxDecoration(
                      color: colors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(color: colors.primary.withOpacity(0.25)),
                    ),
                    child: Text(
                      nota.gpm ?? '-',
                      style: typography.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                // 18. STATUS DO SISTEMA
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(nota.statusSistema).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(
                        color: _getStatusColor(nota.statusSistema),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      nota.statusSistema ?? '-',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(nota.statusSistema),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
                // 19. DETALHES
                DataCell(
                  SizedBox(
                    width: 162,
                    child: Text(
                      nota.detalhes ?? '-',
                      style: typography.bodyMedium,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 20. TAGS
                DataCell(
                  _buildTagsChips(_tagsMap[nota.id] ?? []),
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

  // Construir badge de prazo (sem alterar fórmula ou limiares de negócio)
  Widget _buildPrazoBadge(NotaSAP nota) {
    final colors = context.tfColors;

    if (nota.dataVencimento == null || nota.diasRestantes == null) {
      return Text('-', style: TextStyle(color: colors.textDisabled));
    }

    final diasRestantes = nota.diasRestantes!;
    final dataVencimento = nota.dataVencimento!;
    final dataFmt = _formatDate(dataVencimento);

    // Registro encerrado no SAP: exibir data histórica em verde (concluída, sem alerta de atraso ativo)
    if (nota.estaConcluida) {
      return Tooltip(
        message: 'Nota encerrada no SAP • Prazo histórico: $dataFmt',
        child: TFStatusBadge(
          label: '$dataFmt (Encerrada)',
          severity: TFStatusSeverity.success,
          icon: Icons.event_available_outlined,
          compact: true,
        ),
      );
    }

    // Registro aberto: preserva exatamente os limiares existentes (<=0, <=30, <=90, >90)
    final TFStatusSeverity severity;
    final IconData icon;
    if (diasRestantes < 0) {
      severity = TFStatusSeverity.danger;
      icon = Icons.warning_amber_rounded;
    } else if (diasRestantes <= 30) {
      severity = TFStatusSeverity.danger;
      icon = Icons.schedule;
    } else if (diasRestantes <= 90) {
      severity = TFStatusSeverity.warning;
      icon = Icons.schedule;
    } else {
      severity = TFStatusSeverity.info;
      icon = Icons.calendar_today;
    }

    final label = diasRestantes < 0
        ? '$dataFmt (${diasRestantes.abs()}d atraso)'
        : diasRestantes == 0
            ? '$dataFmt (Hoje)'
            : '$dataFmt ($diasRestantes d)';

    final Color? customColor = diasRestantes < 0
        ? (Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.shade200
            : Colors.black)
        : null;

    return Tooltip(
      message: diasRestantes < 0
          ? 'Prazo ultrapassado há ${diasRestantes.abs()} dia(s)'
          : diasRestantes == 0
              ? 'Vence hoje'
              : 'Restam $diasRestantes dia(s) para o prazo',
      child: TFStatusBadge(
        label: label,
        severity: severity,
        customColor: customColor,
        icon: icon,
        compact: true,
      ),
    );
  }

  Future<void> _mostrarDetalhesNota(NotaSAP nota, {int initialTab = 0}) async {
    final listaContexto = _todasNotasOrdenadas.isNotEmpty
        ? _todasNotasOrdenadas
        : _notas;

    await NotaAnaliseWorkspace.abrir(
      context,
      nota: nota,
      listaNotas: listaContexto,
      notasSelecionadasIniciais: _notasSelecionadas,
      tarefasProgramadasPorNota: _notasProgramadasInfo,
      onAbrirTarefa: (taskId) => _navegarParaTarefa(taskId),
      onNotasSelecionadasMudou: (novas) {
        if (mounted) {
          setState(() {
            _notasSelecionadas = Set.from(novas);
          });
        }
      },
      onNotaMudou: (novaNota) {
        if (mounted) {
          _atualizarResumoNotaCirurgico(novaNota.id);
          _atualizarTagsNotaCirurgico(novaNota.id);
          _atualizarTagsDisponiveisFiltro();
        }
      },
      onProgramarTarefa: () => _criarTarefaDaNota(nota),
      onProgramarTarefaComNota: (n) => _criarTarefaDaNota(n),
      onProgramarMultiplasNotas: (notas) {
        if (mounted && notas.isNotEmpty) {
          setState(() {
            _notasSelecionadas = notas.map((n) => n.id).toSet();
          });
          _criarTarefaDaNota(notas.first);
        }
      },
      onVincularTarefaExistente: () => _vincularNotaComGrupoATarefaExistente(nota),
      onVincularTarefaExistenteComNota: (n) => _vincularNotaComGrupoATarefaExistente(n),
      onVincularMultiplasNotas: (notas) {
        if (mounted && notas.isNotEmpty) {
          setState(() {
            _notasSelecionadas = notas.map((n) => n.id).toSet();
          });
          _vincularMultiplasNotas(notas.map((n) => n.id).toList());
        }
      },
      service: _analiseService,
      initialTab: initialTab,
    );

    if (mounted) {
      _tagService.limparCacheTotal();
      await _carregarTagsNotasVisiveis(forceRefresh: true);
      await _atualizarTagsDisponiveisFiltro();
      await _atualizarResumoNotaCirurgico(nota.id);
      setState(() {});
    }
  }

  // Criar tarefa a partir de uma nota SAP (ou múltiplas notas selecionadas / grupo ativo)
  Future<void> _criarTarefaDaNota(NotaSAP nota) async {
    try {
      if (!await _ensureCanEditTasks()) return;
      
      // Verificar se há notas selecionadas ou se a nota possui um grupo ativo
      List<NotaSAP> notasParaVincular = [nota];
      if (_notasSelecionadas.isNotEmpty) {
        notasParaVincular = _notas.where((n) => _notasSelecionadas.contains(n.id)).toList();
      } else {
        try {
          final grupoService = NotaSapGrupoService();
          final grupoAtivo = await grupoService.buscarGrupoAtivoDaNota(nota.id);
          if (grupoAtivo != null) {
            final itens = await grupoService.buscarNotasDoGrupo(grupoAtivo.id);
            final notasGrupo = <NotaSAP>[];
            for (final it in itens) {
              if (it.nota != null && (!it.isProgramada || it.notaSapId == nota.id)) {
                notasGrupo.add(it.nota!);
              }
            }
            if (notasGrupo.isNotEmpty) {
              notasGrupo.removeWhere((n) => n.id == nota.id);
              notasParaVincular = [nota, ...notasGrupo];
            }
          }
        } catch (e) {
          debugPrint('⚠️ Erro ao buscar grupo ativo da nota: $e');
        }
      }
      
      // Se há múltiplas notas selecionadas, usar a primeira para pré-preencher o formulário
      final notaPrincipal = notasParaVincular.first;
      
      // Calcular datas padrão baseado na primeira nota
      final dataInicio = notaPrincipal.inicioDesejado ?? DateTime.now();
      final dataFim = notaPrincipal.conclusaoDesejada ?? dataInicio.add(const Duration(days: 1));
      
      // Mostrar formulário de criação de tarefa pré-preenchido com dados da nota principal e todas as notas do grupo
      final taskCriada = await showDialog<Task>(
        context: context,
        builder: (context) => TaskFormDialog(
          startDate: dataInicio,
          endDate: dataFim,
          notaSAP: notaPrincipal,
          notasSAPIniciais: notasParaVincular,
        ),
      );
      
      if (taskCriada != null) {
        // Mostrar diálogo de progresso se houver múltiplas notas
        final progressDialogContext = context;
        StateSetter? setDialogState;
        int notasProcessadas = 0;
        String statusAtual = 'Criando tarefa...';
        
        if (notasParaVincular.length > 1) {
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
                          'Criando tarefa e vinculando ${notasParaVincular.length} notas...',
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
                          value: notasParaVincular.isNotEmpty 
                              ? notasProcessadas / (notasParaVincular.length + 1) // +1 para a criação da tarefa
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
        
        // A tarefa retornada ainda não tem ID real (é um ID temporário)
        // Precisamos criar a tarefa primeiro e depois vincular
        final taskService = TaskService();
        try {
          // Atualizar progresso: criando tarefa
          if (notasParaVincular.length > 1 && setDialogState != null) {
            statusAtual = 'Criando tarefa...';
            setDialogState!(() {});
          }
          
          // Consolidar notas da seleção e do grupo selecionado no TaskFormDialog
          final idsParaVincular = <String>{
            ...notasParaVincular.map((n) => n.id),
            ...taskCriada.notaSapIdsParaVincular,
          }.toList();

          final taskComNotas = taskCriada.copyWith(
            notaSapIdsParaVincular: idsParaVincular,
          );

          // TaskService é o único dono da persistência da tarefa e de tasks_notas_sap
          final taskResult = await taskService.createTaskWithResult(taskComNotas);
          final createdTask = taskResult.task;
          notasProcessadas = idsParaVincular.length;
          
          // Fechar diálogo de progresso se foi aberto
          if (notasParaVincular.length > 1 && mounted) {
            Navigator.of(progressDialogContext, rootNavigator: true).pop();
          }
          
          // Recarregar notas programadas para atualizar a visualização
          await _loadNotasProgramadas(forceRefresh: true);
          
          // Limpar seleção
          if (mounted) {
            setState(() {
              _notasSelecionadas.clear();
            });
          }
          
          if (mounted) {
            final scaffoldMessenger = ScaffoldMessenger.of(context);
            if (taskResult.vinculacaoCompleta) {
              final totalVinculadas = taskResult.notasVinculadas.length;
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    totalVinculadas <= 1
                        ? 'Tarefa criada e vinculada à nota ${notaPrincipal.nota} com sucesso!'
                        : 'Tarefa criada e $totalVinculadas notas vinculadas com sucesso!',
                  ),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 3),
                ),
              );
            } else {
              // Tarefa criada com falha parcial nos vínculos
              final falhas = taskResult.notasComFalha;
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Tarefa criada com sucesso, mas ${falhas.length} Nota(s) não puderam ser vinculadas.',
                  ),
                  backgroundColor: Colors.orange,
                  duration: const Duration(seconds: 8),
                  action: SnackBarAction(
                    label: 'Tentar vincular',
                    textColor: Colors.white,
                    onPressed: () async {
                      try {
                        final retryRes = await NotaSAPService().vincularNotasATarefaBatch(
                          taskId: createdTask.id,
                          notaSapIds: falhas,
                        );
                        if (mounted) {
                          await _loadNotasProgramadas(forceRefresh: true);
                          scaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text('Vínculo concluído: ${retryRes.length} nota(s) vinculada(s).'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } catch (err) {
                        if (mounted) {
                          scaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text('Falha ao tentar vincular novamente: $err'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                  ),
                ),
              );
            }
          }
        } catch (e) {
          // Fechar diálogo de progresso se foi aberto
          if (notasParaVincular.length > 1 && mounted) {
            Navigator.of(progressDialogContext, rootNavigator: true).pop();
          }
          
          print('⚠️ Erro ao criar/vincular tarefa: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao criar tarefa ou vincular nota: $e'),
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

  // Vincular nota (e todas as notas não programadas do seu grupo ativo) a uma tarefa existente
  Future<void> _vincularNotaComGrupoATarefaExistente(NotaSAP nota) async {
    try {
      final grupoService = NotaSapGrupoService();
      final grupoAtivo = await grupoService.buscarGrupoAtivoDaNota(nota.id);
      if (grupoAtivo != null) {
        final itens = await grupoService.buscarNotasDoGrupo(grupoAtivo.id);
        final idsNaoProgramados = itens
            .where((it) => !it.isProgramada || it.notaSapId == nota.id)
            .map((it) => it.notaSapId)
            .toSet()
            .toList();

        if (idsNaoProgramados.length > 1) {
          await _vincularMultiplasNotas(idsNaoProgramados);
          return;
        }
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao buscar grupo ativo para vincular tarefa existente: $e');
    }

    // Se não pertencer a grupo ativo ou for apenas 1 nota
    await _vincularNotaATarefaExistente(nota);
  }

  // Vincular notas selecionadas (ou apenas a nota clicada se nenhuma estiver selecionada)
  Future<void> _vincularNotasSelecionadas(NotaSAP nota) async {
    // Se há notas selecionadas, vincular todas elas
    if (_notasSelecionadas.isNotEmpty) {
      await _vincularMultiplasNotas(_notasSelecionadas.toList());
    } else {
      // Se não há seleção, vincular apenas a nota clicada
      await _vincularNotaATarefaExistente(nota);
    }
  }

  // Vincular múltiplas notas a uma tarefa
  Future<void> _vincularMultiplasNotas(List<String> notaIds) async {
    if (!mounted || notaIds.isEmpty) {
      return;
    }

    // Verificar se alguma nota já está sendo vinculada
    final notasEmProcessamento = notaIds.where((id) => _notasVinculando.contains(id)).toList();
    if (notasEmProcessamento.isNotEmpty) {
      return;
    }

    // Marcar todas como processando
    setState(() {
      for (final id in notaIds) {
        _notasVinculando.add(id);
      }
    });

    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      // Buscar as notas selecionadas
      final notasSelecionadas = _notas.where((n) => notaIds.contains(n.id)).toList();
      if (notasSelecionadas.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            const SnackBar(
              content: Text('Nenhuma nota selecionada encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Usar o local da primeira nota para filtrar tarefas (ou todas se não houver local)
      final localComum = notasSelecionadas.first.local;
      
      final tarefaSelecionada = await TaskSelectionDialog.openWithLoading(
        context,
        loadTasks: () async {
          final todasTarefas = await TaskService().getTasksForSelection();
          if (todasTarefas.isEmpty) return todasTarefas;
          final vinculadas = <String>{};
          for (final nota in notasSelecionadas) {
            vinculadas.addAll(
              await _service.getTarefasPorNota(nota.id, propagarErro: true),
            );
          }
          return _tarefasElegiveisParaNotas(todasTarefas, vinculadas, localComum);
        },
        title: 'Vincular ${notaIds.length} Nota${notaIds.length > 1 ? 's' : ''} a Tarefa',
        notaSapNumero: notasSelecionadas.length == 1 ? notasSelecionadas.first.nota : null,
        emptyMessage: 'Não há tarefas disponíveis para vincular às notas selecionadas.',
      );

      if (tarefaSelecionada != null && mounted) {
        // Mostrar diálogo de progresso com StatefulBuilder para atualização dinâmica
        int notasProcessadas = 0;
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
                        'Vinculando ${notasSelecionadas.length} nota${notasSelecionadas.length > 1 ? 's' : ''}...',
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
                        value: notasSelecionadas.isNotEmpty ? notasProcessadas / notasSelecionadas.length : 0.0,
                        backgroundColor: Colors.grey[300],
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$notasProcessadas de ${notasSelecionadas.length} vinculada${notasSelecionadas.length > 1 ? 's' : ''}',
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

        // Vincular todas as notas selecionadas em lote (chunks de 100)
        int vinculadasComSucesso = 0;
        int vinculadasComErro = 0;

        try {
          final vinculadasIds = await _service.vincularNotasATarefaBatch(
            taskId: tarefaSelecionada.id,
            notaSapIds: notasSelecionadas.map((n) => n.id).toList(),
            autoVincularOrdens: true,
            onProgress: (proc, total) {
              notasProcessadas = proc;
              if (mounted && setDialogState != null) {
                setDialogState!(() {});
              }
            },
          );
          vinculadasComSucesso = vinculadasIds.length;
        } catch (e) {
          debugPrint('❌ Erro ao vincular lote de notas: $e');
          vinculadasComErro = notasSelecionadas.length;
        }

        // Fechar diálogo de progresso
        if (mounted) {
          Navigator.of(progressDialogContext, rootNavigator: true).pop();
        }

        // Recarregar notas programadas
        await _loadNotasProgramadas(forceRefresh: true);

        // Limpar seleção
        setState(() {
          _notasSelecionadas.clear();
        });

        if (mounted) {
          if (vinculadasComErro == 0) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(
                  vinculadasComSucesso == 1
                      ? 'Nota vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!'
                      : '$vinculadasComSucesso notas vinculadas à tarefa "${tarefaSelecionada.tarefa}" com sucesso!',
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          } else {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(
                  '$vinculadasComSucesso nota(s) vinculada(s) com sucesso. $vinculadasComErro erro(s).',
                ),
                backgroundColor: Colors.orange,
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
          for (final id in notaIds) {
            _notasVinculando.remove(id);
          }
        });
      }
    }
  }

  // ===========================================================================
  // GESTÃO ATIVA DA PREVISIBILIDADE (INDIVIDUAL E EM LOTE)
  // ===========================================================================

  Future<void> _abrirPrevisaoEmLote() async {
    if (_notasSelecionadas.isEmpty) return;

    final notasAlvo = _notas.where((n) => _notasSelecionadas.contains(n.id)).toList();
    if (notasAlvo.isEmpty) return;

    final Map<String, String> numeroPorNotaId = {
      for (final n in notasAlvo) n.id: n.nota,
    };
    final Map<String, DateTime?> vencimentoPorNotaId = {
      for (final n in notasAlvo) n.id: n.dataVencimento,
    };

    final loteId = await PrevisaoDialog.showLote(
      context,
      notaSapIds: notasAlvo.map((n) => n.id).toList(),
      numeroPorNotaId: numeroPorNotaId,
      vencimentoPorNotaId: vencimentoPorNotaId,
    );

    if (!mounted || loteId == null) return;

    final totalAfetadas = notasAlvo.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Previsão atribuída a $totalAfetadas nota(s) com sucesso.'),
        backgroundColor: Colors.green.shade700,
        action: SnackBarAction(
          label: 'DESFAZER',
          textColor: Colors.amberAccent,
          onPressed: () async {
            final ok = await CarteiraService().desfazerAlteracaoLote(loteId: loteId);
            if (mounted) {
              if (ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Alteração em lote desfeita com sucesso!')),
                );
                _loadNotas();
                _loadTodasNotasParaEstatisticas();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Não foi possível desfazer a alteração em lote.')),
                );
              }
            }
          },
        ),
        duration: const Duration(seconds: 8),
      ),
    );

    setState(() {
      _notasSelecionadas.clear();
    });
    _loadNotas();
    _loadTodasNotasParaEstatisticas();
  }

  Future<void> _abrirPrevisaoIndividual(NotaSAP nota) async {
    final alterado = await PrevisaoDialog.showIndividual(
      context,
      notaSapId: nota.id,
      numeroNota: nota.nota,
      dataVencimento: nota.dataVencimento,
    );

    if (!mounted || alterado != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Previsão da nota ${nota.nota} atualizada com sucesso.'),
        backgroundColor: Colors.green.shade700,
      ),
    );
    _loadNotas();
    _loadTodasNotasParaEstatisticas();
  }

  // Vincular nota a uma tarefa existente
  List<Task> _tarefasElegiveisParaNotas(
    List<Task> tarefas,
    Set<String> vinculadas,
    String? local,
  ) => tarefas.where((task) {
    return !vinculadas.contains(task.id) &&
        (local == null || local.isEmpty || task.locais.contains(local));
  }).toList();

  Future<void> _vincularNotaATarefaExistente(NotaSAP nota) async {
    if (!mounted || _notasVinculando.contains(nota.id)) {
      return;
    }
    
    // CAPTURAR O ID E NÚMERO DA NOTA ANTES DE QUALQUER OPERAÇÃO ASSÍNCRONA
    // Isso garante que mesmo se houver múltiplas chamadas, cada uma usa a nota correta
    final notaIdParaVincular = nota.id;
    final notaNumeroParaVincular = nota.nota;
    final notaLocalParaFiltro = nota.local;
    
    // Marcar como processando
    setState(() {
      _notasVinculando.add(notaIdParaVincular);
    });
    
    // Capturar o contexto antes de operações assíncronas
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    
    try {
      final tarefaSelecionada = await TaskSelectionDialog.openWithLoading(
        context,
        loadTasks: () async {
          final resultados = await Future.wait<Object>([
            TaskService().getTasksForSelection(),
            _service.getTarefasPorNota(notaIdParaVincular, propagarErro: true),
          ]);
          final tarefas = resultados[0] as List<Task>;
          final vinculadas = resultados[1] as List<String>;
          return _tarefasElegiveisParaNotas(
            tarefas, vinculadas.toSet(), notaLocalParaFiltro,
          );
        },
        title: 'Vincular Nota a Tarefa',
        notaSapNumero: notaNumeroParaVincular,
        emptyMessage: 'Não há tarefas disponíveis para vincular a esta nota.',
      );

      if (tarefaSelecionada != null && mounted) {
        try {
          // Mostrar diálogo de progresso
          final progressDialogContext = context;
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 20),
                  const Text(
                    'Vinculando nota...',
                    style: TextStyle(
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
                  const SizedBox(height: 10),
                  Text(
                    'Nota: $notaNumeroParaVincular',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );

          // IMPORTANTE: Usar APENAS o ID da nota específica que foi clicada
          // Não usar sala, local ou qualquer outro critério - apenas o ID único da nota
          print('🔗 Vinculando nota específica: ID=$notaIdParaVincular, Número=$notaNumeroParaVincular');
          print('🔗 Tarefa selecionada: ID=${tarefaSelecionada.id}, Nome=${tarefaSelecionada.tarefa}');
          
          await _service.vincularNotaATarefa(tarefaSelecionada.id, notaIdParaVincular);
          
          // Fechar diálogo de progresso
          if (mounted) {
            Navigator.of(progressDialogContext, rootNavigator: true).pop();
          }
          
          // Recarregar notas programadas para atualizar a visualização
          await _loadNotasProgramadas(forceRefresh: true);
          if (mounted) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text('Nota $notaNumeroParaVincular vinculada à tarefa "${tarefaSelecionada.tarefa}" com sucesso!'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular nota: $e'),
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
      // Remover do conjunto de processamento usando o ID capturado
      if (mounted) {
        setState(() {
          _notasVinculando.remove(notaIdParaVincular);
        });
      }
    }
  }

  Future<void> _exportarNotas() async {
    final notasParaExportar =
        _todasNotasOrdenadas.isNotEmpty ? _todasNotasOrdenadas : _notas;
    const headers = [
      'Nota',
      'Tipo',
      'Prioridade',
      'Local',
      'Sala',
      'Local Instalação',
      'Descrição',
      'Ordem',
      'Status Programação',
      'Tarefa Vinculada',
      'Status Tarefa',
      'Criado Em',
      'Início Desejado',
      'Conclusão Desejada',
      'Vencimento',
      'Dias Restantes',
      'Status Sistema',
      'Status Usuário',
      'GPM',
      'Centro Trabalho',
    ];

    final rows = notasParaExportar.map((n) {
      final isProgramada = _notasProgramadasIds.contains(n.id);
      final vinculos = isProgramada ? (_notasProgramadasInfo[n.id] ?? []) : [];
      final tarefasStr = vinculos
          .map((v) =>
              (v['tarefa'] as Map<String, dynamic>?)?['tarefa']?.toString() ??
              '')
          .where((s) => s.isNotEmpty)
          .join(', ');
      final tarefaStatus = n.tarefaStatus ??
          (vinculos.isNotEmpty
              ? ((vinculos.first['tarefa']
                          as Map<String, dynamic>?)?['status']
                      ?.toString() ??
                  '')
              : '');
      return [
        n.nota,
        n.tipo ?? '',
        n.textPrioridade ?? '',
        n.local ?? '',
        n.sala ?? '',
        n.localInstalacao ?? '',
        n.descricao ?? '',
        n.ordem ?? '',
        isProgramada ? 'Programada' : 'Não programada',
        tarefasStr.isNotEmpty ? tarefasStr : (n.tarefaNome ?? ''),
        tarefaStatus,
        n.criadoEm != null ? _formatDate(n.criadoEm!) : '',
        n.inicioDesejado != null ? _formatDate(n.inicioDesejado!) : '',
        n.conclusaoDesejada != null ? _formatDate(n.conclusaoDesejada!) : '',
        n.dataVencimento != null ? _formatDate(n.dataVencimento!) : '',
        n.diasRestantes?.toString() ?? '',
        n.statusSistema ?? '',
        n.statusUsuario ?? '',
        n.gpm ?? '',
        n.centroTrabalhoResponsavel ?? '',
      ];
    }).toList();

    await FileExportHelper.exportTabularDialog(
      context,
      title: 'Exportar Notas SAP',
      filePrefix: 'notas_sap',
      itemLabel: 'nota(s)',
      emptyMessage: 'Nenhuma nota disponível para exportação.',
      subject: 'Exportação de Notas SAP',
      headers: headers,
      rows: rows,
    );
  }
}

