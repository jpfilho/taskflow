import 'dart:math' as math;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/activity_table_style.dart';
import 'common/sap_table_style.dart';
import '../utils/clipboard_helper.dart';
import '../models/task.dart';
import '../models/status.dart';
import '../models/regional.dart';
import '../models/divisao.dart';
import '../models/local.dart';
import '../models/segmento.dart';
import '../models/equipe.dart';
import '../models/executor.dart';
import '../services/status_service.dart';
import '../services/executor_service.dart';
import '../services/regional_service.dart';
import '../services/divisao_service.dart';
import '../services/local_service.dart';
import '../services/segmento_service.dart';
import '../services/equipe_service.dart';
import '../services/tipo_atividade_service.dart';
import '../models/tipo_atividade.dart';
import '../utils/responsive.dart';
import 'anexos_section.dart';
import '../services/chat_service.dart';
import '../models/grupo_chat.dart';
import '../models/si.dart';
import 'chat_view.dart';
import '../services/task_service.dart';
import '../services/nota_sap_service.dart';
import '../models/nota_sap.dart';
import 'notas_sap_vinculadas_dialog.dart';
import '../services/auth_service_simples.dart';
import '../services/theme_service.dart';
import '../services/usuario_service.dart';
import '../services/frota_service.dart';
import '../models/frota.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'nota_sap_selection_dialog.dart';
import 'ordem_selection_dialog.dart';
import 'at_selection_dialog.dart';
import 'si_selection_dialog.dart';
import '../models/ordem.dart';
import '../services/ordem_service.dart';
import '../models/at.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../services/conflict_service.dart';
import '../design_system/components/inputs/tf_date_range_picker.dart';
import 'pex_apr_crc_view.dart';
import 'nota_workspace/nota_sap_analysis_panel.dart';
import 'nota_analise_workspace.dart';
import 'task_form/notas_grupo_programacao_panel.dart';
import '../services/nota_sap_grupo_service.dart';
import '../models/nota_sap_grupo.dart';
import '../services/nota_sap_analise_service.dart';
import '../models/nota_sap_analise.dart';
import '../features/apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import '../features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_form_section.dart';
import '../features/apoios_operacionais/presentation/widgets/task_apoio_solicitar_dialog.dart';

/// Resolve o status inicial para criação no [TaskFormDialog].
/// Se [initialStatusId] ou [initialStatusCode] corresponder a um status válido
/// do catálogo [statuses], retorna esse status; caso contrário mantém o padrão
/// atual (`PROG` ou o primeiro item do catálogo).
@visibleForTesting
Status? resolveInitialTaskFormStatus(
  List<Status> statuses, {
  String? initialStatusId,
  String? initialStatusCode,
}) {
  if (statuses.isEmpty) return null;

  final requestedId = initialStatusId?.trim();
  if (requestedId != null && requestedId.isNotEmpty) {
    for (final status in statuses) {
      if (status.id == requestedId) {
        return status;
      }
    }
  }

  final requestedCode = initialStatusCode?.trim();
  if (requestedCode != null && requestedCode.isNotEmpty) {
    final upperCode = requestedCode.toUpperCase();
    for (final status in statuses) {
      if (status.codigo.toUpperCase() == upperCode) {
        return status;
      }
    }
  }

  return statuses.firstWhere(
    (s) => s.codigo == 'PROG',
    orElse: () => statuses.first,
  );
}

class TaskFormDialog extends StatefulWidget {
  final Task? task; // null para criar, Task para editar
  final DateTime startDate;
  final DateTime endDate;
  final String? parentTaskId; // ID da tarefa pai (se for criar subtarefa)
  final NotaSAP? notaSAP; // Nota SAP para pré-preencher o formulário
  final List<NotaSAP>? notasSAPIniciais; // Grupo ou lista de notas SAP a vincular
  final NotaSAPService? notaSapService;
  final SI? siOrigem;
  final Ordem? ordem; // Ordem para pré-preencher o formulário
  final TaskApoioSolicitacao? apoioSolicitacao; // Solicitação de apoio para pré-preencher
  final String? initialStatusId; // Status inicial opcional na criação (ex.: coluna do Planner)
  final String? initialStatusCode; // Código de status inicial opcional na criação

  const TaskFormDialog({
    super.key,
    this.task,
    required this.startDate,
    required this.endDate,
    this.parentTaskId,
    this.notaSAP,
    this.notasSAPIniciais,
    this.notaSapService,
    this.siOrigem,
    this.ordem,
    this.apoioSolicitacao,
    this.initialStatusId,
    this.initialStatusCode,
    this.initialTabIndex,
    this.initialExecutorIdToEdit,
    this.initialFrotaIdToEdit,
    this.apoioController,
    this.onRascunhosApoiosReady,
    this.maxDesktopWidth,
  });

  final int? initialTabIndex;
  final String? initialExecutorIdToEdit;
  final String? initialFrotaIdToEdit;
  final TaskApoioUiController? apoioController;
  final ValueChanged<List<TaskApoioSolicitacao>>? onRascunhosApoiosReady;
  final double? maxDesktopWidth;

  @override
  State<TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<TaskFormDialog>
    with SingleTickerProviderStateMixin {
  static const _localRequiredMessage = 'Selecione pelo menos um local';
  final _formKey = GlobalKey<FormState>();
  final _statusField = GlobalKey();
  final _regionalField = GlobalKey();
  final _divisaoField = GlobalKey();
  final _segmentoField = GlobalKey();
  final _tipoField = GlobalKey();
  final _locaisField = GlobalKey();
  final _tarefaField = GlobalKey();
  final _equipeField = GlobalKey();
  bool _initialValuesReady = false;
  bool _showValidation = false;
  late TabController _tabController;
  bool _isUserRoot = false; // Flag para verificar se usuário é root

  // ScrollControllers para manter a posição do scroll em cada tab
  final Map<int, ScrollController> _scrollControllers = {};
  final Map<int, double> _savedScrollPositions = {};
  Offset _dragOffset = Offset.zero; // Offset para arrastar o diálogo pelo cabeçalho
  late String _status;
  late String _regional;
  late String _divisao;
  late String _local;
  late String _tipo;
  String? _ordem;
  late String _tarefa;
  late String _executor;
  late String _frota;
  Frota? _selectedFrota; // Frota selecionada
  late String _coordenador;
  late String _si;
  bool _precisaSi = true;
  late DateTime _dataInicio;
  late DateTime _dataFim;
  String? _observacoes;
  double? _horasPrevistas;
  double? _horasExecutadas;

  // IDs selecionados
  String? _statusId;
  String? _regionalId;
  String? _divisaoId;
  String? _localId;
  String? _segmentoId;
  String? _equipeId;

  late final TaskApoioUiController _apoioFormController =
      widget.apoioController ?? TaskApoioUiController();
  final List<TaskApoioSolicitacao> _rascunhosApoios = [];

  Future<void> _abrirDialogSolicitarApoio({TaskApoioSolicitacao? edicao}) async {
    final tipos = await _apoioFormController.carregarTiposAtivos();
    if (!mounted) return;
    final currentUser = AuthServiceSimples().currentUser;
    final regSolicitante = (_regionalId != null && _regionalId!.isNotEmpty)
        ? _regionalId!
        : (currentUser?.regionalIds.isNotEmpty == true
            ? currentUser!.regionalIds.first
            : (_regionaisList.isNotEmpty ? _regionaisList.first.id : ''));
    final divSolicitante = (_divisaoId != null && _divisaoId!.isNotEmpty)
        ? _divisaoId!
        : (currentUser?.divisaoIds.isNotEmpty == true
            ? currentUser!.divisaoIds.first
            : (_divisoesList.isNotEmpty ? _divisoesList.first.id : ''));
    final userSolicitante = currentUser?.id ?? '';

    final res = await showDialog<TaskApoioSolicitacao>(
      context: context,
      builder: (_) => TaskApoioSolicitarDialog(
        taskSolicitanteId: widget.task?.id,
        taskSolicitanteTitulo: _tarefaController.text.trim().isEmpty
            ? (_tarefa.isEmpty ? 'Nova atividade' : _tarefa)
            : _tarefaController.text.trim(),
        taskSolicitanteOrdem: _ordem,
        regionalSolicitanteId: regSolicitante,
        divisaoSolicitanteId: divSolicitante,
        segmentoSolicitanteId: _segmentoId,
        usuarioSolicitanteId: userSolicitante,
        dataInicioSugerida: _dataInicio,
        dataFimSugerida: _dataFim,
        localSugerido: _locaisSelecionados.isNotEmpty
            ? _locaisSelecionados
                .whereType<Local>()
                .map((l) => l.local)
                .where((s) => s.isNotEmpty)
                .join(', ')
            : null,
        tiposApoio: tipos,
        regionais: (_todasRegionais.isNotEmpty ? _todasRegionais : _regionaisList)
            .map((r) => TaskApoioUnidadeOpcao(id: r.id, nome: r.regional))
            .toList(),
        divisoes: (_todasDivisoes.isNotEmpty ? _todasDivisoes : _divisoesList)
            .map(
              (d) => TaskApoioUnidadeOpcao(
                id: d.id,
                nome: d.divisao,
                parentId: d.regionalId,
                parentIds: d.regionalIds,
              ),
            )
            .toList(),
        segmentos: _segmentosList
            .map((s) => TaskApoioUnidadeOpcao(id: s.id, nome: s.segmento))
            .toList(),
        onCarregarSegmentosPorDivisao: (divId) async {
          final segs = await _segmentoService.getSegmentosPorDivisao(divId);
          return segs
              .map(
                (s) => TaskApoioUnidadeOpcao(
                  id: s.id,
                  nome: s.segmento,
                  parentId: divId,
                ),
              )
              .toList();
        },
        solicitacaoParaEditar: edicao,
        isRascunhoPreSalvamento: widget.task == null,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      final idx = _rascunhosApoios.indexWhere((e) => e.id == res.id);
      if (idx >= 0) {
        _rascunhosApoios[idx] = res;
      } else {
        _rascunhosApoios.add(res);
      }
    });
  }

  // Serviços
  final StatusService _statusService = StatusService();
  final RegionalService _regionalService = RegionalService();
  final DivisaoService _divisaoService = DivisaoService();
  final LocalService _localService = LocalService();
  final SegmentoService _segmentoService = SegmentoService();
  final EquipeService _equipeService = EquipeService();
  final ExecutorService _executorService = ExecutorService();
  final TipoAtividadeService _tipoAtividadeService = TipoAtividadeService();
  final ChatService _chatService = ChatService();
  final TaskService _taskService = TaskService();
  late final NotaSAPService _notaSAPService =
      widget.notaSapService ?? NotaSAPService();
  final AuthServiceSimples _authService = AuthServiceSimples();
  final UsuarioService _usuarioService = UsuarioService();
  final FrotaService _frotaService = FrotaService();

  // Perfil do usuário atual
  Usuario? _usuarioAtual;
  List<String> _segmentoIdsPerfil =
      []; // IDs dos segmentos permitidos no perfil
  /// ID do segmento "Frota" (usuário com este segmento vê todas as frotas da regional)
  String? _segmentoFrotaId;

  // Listas carregadas
  List<Status> _statusList = [];
  List<Regional> _regionaisList = [];
  List<Divisao> _divisoesList = [];
  List<Regional> _todasRegionais = [];
  List<Divisao> _todasDivisoes = [];
  List<Local> _locaisList = [];
  List<Segmento> _segmentosList = [];
  List<Equipe> _equipesList = [];
  List<Executor> _executoresList = [];
  List<Executor> _coordenadoresList = []; // Lista de coordenadores
  List<TipoAtividade> _tiposAtividadeList = [];
  List<Frota> _frotasList = []; // Lista de frotas filtradas
  bool _isLoading = true;
  bool _isLoadingExecutoresEquipes = false;

  // Seleções
  Status? _selectedStatus;
  Regional? _selectedRegional;
  Divisao? _selectedDivisao;
  Set<String> _selectedLocalIds = {};
  List<Local?> _locaisSelecionados =
      []; // Lista de locais selecionados (um por dropdown)
  Segmento? _selectedSegmento;
  Set<String> _selectedExecutorIds = {};
  List<Executor?> _executoresSelecionados =
      []; // Lista de executores selecionados (um por dropdown)
  Set<String> _selectedEquipeIds = {};
  Equipe? _selectedEquipe; // Para compatibilidade temporária
  bool _usarEquipe = false; // Toggle entre equipe e executor individual
  String? _tipoExecutorEquipe; // 'executor' ou 'equipe'
  Set<String> _selectedFrotaIds = {};
  List<Frota?> _frotasSelecionadas =
      []; // Lista de frotas selecionadas (um por dropdown)

  // Lista de segmentos do Gantt (períodos de execução)
  List<GanttSegment> _ganttSegments = [];

  // Períodos específicos por executor
  List<ExecutorPeriod> _executorPeriods = [];
  int _selectedExecutorPeriodIndex = 0;
  // Períodos específicos por frota
  List<FrotaPeriod> _frotaPeriods = [];

  List<GanttSegment> _cloneTaskSegmentsOrFallback() {
    if (_ganttSegments.isNotEmpty) {
      return _ganttSegments
          .map(
            (s) => GanttSegment(
              dataInicio: s.dataInicio,
              dataFim: s.dataFim,
              label: s.label,
              tipo: s.tipo,
              tipoPeriodo: s.tipoPeriodo,
            ),
          )
          .toList();
    }
    return [
      GanttSegment(
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        label: _tarefa,
        tipo: _mapTaskTypeToSegmentType(_tipo),
        tipoPeriodo: 'EXECUCAO',
      ),
    ];
  }

  // Controllers para campos integrados com a análise da Nota SAP
  late final TextEditingController _tarefaController;
  late final TextEditingController _observacoesController;

  // Notas SAP vinculadas
  List<NotaSAP> _notasSAPVinculadas = [];
  FiltroStatusVinculadas _filtroNotasVinculadas = FiltroStatusVinculadas.todas;
  bool _isLoadingNotasSAP = false;
  bool _isAdicionandoNotaSAP = false;
  String? _avisoAdicionarNotaSAP;

  // Integração com Grupos de Notas SAP e Previsão Macro
  final NotaSapGrupoService _notaGrupoService = NotaSapGrupoService();
  final NotaSapAnaliseService _notaAnaliseService = NotaSapAnaliseService();
  NotaSapGrupo? _grupoAtivo;
  List<NotaSapGrupoItem> _itensGrupo = [];
  Map<String, NotaSapAnalise> _analisesGrupo = {};
  bool _isLoadingGrupo = false;
  String? _erroCarregamentoGrupo;
  Set<String> _selectedNotasGrupoIds = {};

  // Ordens vinculadas
  final OrdemService _ordemService = OrdemService();
  List<Ordem> _ordensVinculadas = [];
  FiltroStatusVinculadas _filtroOrdensVinculadas = FiltroStatusVinculadas.todas;
  bool _isLoadingOrdens = false;
  bool _isAdicionandoOrdem = false;

  // ATs vinculadas
  final ATService _atService = ATService();
  List<AT> _atsVinculadas = [];
  bool _isLoadingATs = false;
  bool _isAdicionandoAT = false;

  // SIs vinculadas
  final SIService _siService = SIService();
  List<SI> _sisVinculadas = [];
  bool _isLoadingSIs = false;
  bool _isAdicionandoSI = false;

  // Controle do grupo SAP
  String _sapSubTab = 'notas'; // 'notas', 'ordens', 'ats', 'sis'

  @override
  void dispose() {
    _tarefaController.dispose();
    _observacoesController.dispose();
    _tabController.dispose();
    // Limpar todos os ScrollControllers
    for (var controller in _scrollControllers.values) {
      controller.dispose();
    }
    _scrollControllers.clear();
    _savedScrollPositions.clear();
    super.dispose();
  }

  Set<String> _executoresComConflito = {};

  Future<void> _checkExecutorConflicts() async {
    if (_executorPeriods.isEmpty) return;

    final cs = ConflictService();
    final start = widget.startDate; 
    final end = widget.endDate;

    final executorIds = _executorPeriods.map((e) => e.executorId).toList();
    final conflicts = await cs.getConflictsForRange(start, end, executorIds: executorIds);

    final Set<String> comConflito = {};
    for (final ep in _executorPeriods) {
      for (final period in ep.periods) {
        DateTime current = period.dataInicio;
        while (current.isBefore(period.dataFim) || current.isAtSameMomentAs(period.dataFim)) {
          final dayKey = '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
          final key = '${ep.executorId.toLowerCase()}_$dayKey';
          if (conflicts[key]?.hasConflict == true) {
            comConflito.add(ep.executorId);
            break;
          }
          current = current.add(const Duration(days: 1));
        }
      }
    }

    if (mounted) {
      setState(() {
        _executoresComConflito = comConflito;
      });
    }
  }

  // Obter ou criar ScrollController para uma tab específica
  ScrollController _getScrollController(int tabIndex) {
    if (!_scrollControllers.containsKey(tabIndex)) {
      _scrollControllers[tabIndex] = ScrollController();
    }
    return _scrollControllers[tabIndex]!;
  }

  // Salvar posição do scroll antes de fazer setState
  void _saveScrollPositions() {
    _savedScrollPositions.clear();
    for (var entry in _scrollControllers.entries) {
      if (entry.value.hasClients) {
        _savedScrollPositions[entry.key] = entry.value.offset;
      }
    }
  }

  // Restaurar posição do scroll após rebuild
  void _restoreScrollPositions() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (var entry in _savedScrollPositions.entries) {
        final controller = _scrollControllers[entry.key];
        if (controller != null && controller.hasClients) {
          controller.jumpTo(entry.value);
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    // Inicializar com 7 tabs por padrão (incluindo Frota, sem PEX/APR)
    // Será ajustado para 8 se o usuário for root
    _tabController = TabController(
      length: 7, 
      vsync: this,
      initialIndex: widget.initialTabIndex ?? 0,
    );

    // Listener para salvar posição do scroll ao trocar de tab
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        // Tab mudou completamente, salvar posição da tab anterior
        _saveScrollPositions();
      }
    });

    if (widget.task != null) {
      // Modo edição
      final task = widget.task!;
      _statusId = task.statusId;
      _regionalId = task.regionalId;
      _divisaoId = task.divisaoId;
      _localId = task.localIds.isNotEmpty
          ? task.localIds.first
          : task.localId; // Compatibilidade
      _segmentoId = task.segmentoId;
      _equipeId = task.equipeIds.isNotEmpty
          ? task.equipeIds.first
          : task.equipeId; // Compatibilidade
      _usarEquipe =
          task.equipeIds.isNotEmpty ||
          (task.equipeId != null && task.equipeId!.isNotEmpty);
      _status = task.status;
      _regional = task.regional;
      _divisao = task.divisao;
      _local = task.locais.isNotEmpty
          ? task.locais.join(', ')
          : ''; // Para exibição
      _selectedLocalIds = Set<String>.from(task.localIds);
      _tipo = task.tipo;
      _ordem = task.ordem;
      _tarefa = task.tarefa;
      _executor = task.equipeId != null ? '' : task.executor;
      _frota = task.frota;
      _coordenador = task.coordenador;
      _si = task.si;
      _precisaSi = task.precisaSi;
      _dataInicio = task.dataInicio;
      _dataFim = task.dataFim;
      _observacoes = task.observacoes;
      _horasPrevistas = task.horasPrevistas;
      _horasExecutadas = task.horasExecutadas;
      // Carregar segmentos do Gantt
      _ganttSegments = List<GanttSegment>.from(task.ganttSegments);
      // Se não houver segmentos, criar um inicial
      if (_ganttSegments.isEmpty) {
        final segmentType = _mapTaskTypeToSegmentType(_tipo);
        _ganttSegments = [
          GanttSegment(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            label: _tarefa,
            tipo: segmentType,
            tipoPeriodo: 'EXECUCAO',
          ),
        ];
      }

      // Carregar períodos por executor
      _executorPeriods = List<ExecutorPeriod>.from(task.executorPeriods);
      if (widget.initialExecutorIdToEdit != null) {
        final idx = _executorPeriods.indexWhere((ep) => ep.executorId == widget.initialExecutorIdToEdit);
        if (idx != -1) {
          _selectedExecutorPeriodIndex = idx;
        }
      }
      // Carregar períodos por frota vindos da tarefa (pode vir vazio em alguns fluxos)
      _frotaPeriods = List<FrotaPeriod>.from(task.frotaPeriods);
      // Garantir que períodos por frota sejam buscados do Supabase caso não tenham vindo com a tarefa
      _ensureFrotaPeriodsLoaded(task.id);
      print(
        '📋 TaskFormDialog: Carregados ${_executorPeriods.length} períodos por executor',
      );
      for (var ep in _executorPeriods) {
        print(
          '   - Executor: ${ep.executorNome} (${ep.periods.length} períodos)',
        );
      }
      print(
        '📋 TaskFormDialog: Carregados ${_frotaPeriods.length} períodos por frota',
      );
      for (var fp in _frotaPeriods) {
        print('   - Frota: ${fp.frotaNome} (${fp.periods.length} períodos)');
      }
    } else {
      // Modo criação
      _tipo = ''; // Será definido após carregar tipos de atividade
      _ordem = '';
      _tarefa = '';
      _executor = '';
      _frota = '-N/A-';
      _coordenador = '';
      _si = '-N/A-';
      _precisaSi = true;
      _dataInicio = widget.startDate;
      _dataFim = widget.endDate;

      // Se há uma nota SAP, pré-preencher campos
      if (widget.notaSAP != null) {
        final nota = widget.notaSAP!;
        _ordem = nota.ordem ?? '';
        _tarefa = nota.descricao ?? '';
        _si = nota.nota;
        _dataInicio = nota.inicioDesejado ?? widget.startDate;
        _dataFim = nota.conclusaoDesejada ?? widget.endDate;
        // A(s) nota(s) SAP serão vinculadas após criar a tarefa
        if (widget.notasSAPIniciais != null && widget.notasSAPIniciais!.isNotEmpty) {
          _notasSAPVinculadas = List.from(widget.notasSAPIniciais!);
          _selectedNotasGrupoIds = _notasSAPVinculadas.map((n) => n.id).toSet();
        } else {
          _notasSAPVinculadas = [nota];
          _selectedNotasGrupoIds = {nota.id};
        }
      }

      // Se há uma ordem, pré-preencher campos
      if (widget.ordem != null) {
        final ordem = widget.ordem!;
        _ordem = ordem.ordem;
        _tarefa = ordem.textoBreve ?? '';
        _si = ordem.codigoSI ?? '-N/A-';
        _dataInicio = ordem.inicioBase ?? widget.startDate;
        _dataFim = ordem.fimBase ?? widget.endDate;
      }

      // Se há uma solicitação de apoio, pré-preencher campos
      if (widget.apoioSolicitacao != null) {
        final sol = widget.apoioSolicitacao!;
        _tarefa = 'Apoio: ${sol.descricao}';
        _observacoes =
            'Atendimento à solicitação de apoio para: ${sol.taskSolicitanteTituloSnapshot}';
        _dataInicio = sol.dataInicioAcordada ?? sol.dataInicioSolicitada;
        _dataFim = sol.dataFimAcordada ?? sol.dataFimSolicitada;
        _regionalId = sol.regionalDestinoId;
        _divisaoId = sol.divisaoDestinoId;
        _segmentoId = sol.segmentoDestinoId;
      }
    }

    _tarefaController = TextEditingController(text: _tarefa);
    _observacoesController = TextEditingController(text: _observacoes ?? '');
    _tarefaController.addListener(() {
      final valor = _tarefaController.text;
      final alterouValidade = _tarefa.trim().isEmpty != valor.trim().isEmpty;
      _tarefa = valor;
      if (mounted && _showValidation && alterouValidade) setState(() {});
    });
    _observacoesController.addListener(() => _observacoes = _observacoesController.text);

    // Carregar dados e, se for subtarefa, herdar campos da tarefa pai
    // Usar WidgetsBinding para garantir que o primeiro frame foi renderizado
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadData();
      if (!mounted) return;

      // Se for criar subtarefa, carregar tarefa pai e herdar campos
      // IMPORTANTE: Aguardar _loadData() terminar antes de carregar tarefa pai
      if (widget.parentTaskId != null && widget.task == null) {
        await _loadParentTask();
        if (!mounted) return;
      }

      // Inicializar segmentos para nova tarefa (apenas se não for subtarefa)
      // Se for subtarefa, os segmentos já foram herdados em _loadParentTask()
      if (widget.task == null && widget.parentTaskId == null) {
        final segmentType = _mapTaskTypeToSegmentType(_tipo);
        _ganttSegments = [
          GanttSegment(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            label: _tarefa,
            tipo: segmentType,
            tipoPeriodo: 'EXECUCAO',
          ),
        ];
      }

      setState(() => _initialValuesReady = true);

      // Se iniciou a partir de uma nota SAP, carregar grupo ativo em background
      if (widget.notaSAP != null) {
        _carregarGrupoAtivoDaNota(widget.notaSAP!.id);
      }

      // Carregar notas SAP, ordens, ATs e SIs vinculadas (apenas para tarefas existentes)
      if (widget.task != null) {
        _loadNotasSAP();
        _loadOrdens();
        _loadATs();
        _loadSIs();
        _checkExecutorConflicts();
      }
    });
  }

  // Busca direta no Supabase se a tarefa não veio com períodos por frota
  Future<void> _ensureFrotaPeriodsLoaded(String? taskId) async {
    if (taskId == null) return;
    if (_frotaPeriods.isNotEmpty) return;

    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('frota_periods')
          .select()
          .eq('task_id', taskId)
          .order('frota_nome', ascending: true)
          .order('data_inicio', ascending: true);

      if (response.isEmpty) return;

      final Map<String, FrotaPeriod> frotaMap = {};

      for (final item in response as List) {
        final frotaId = item['frota_id'] as String;
        final frotaNome = item['frota_nome'] as String? ?? '';
        final diParsed = DateTime.parse(item['data_inicio'] as String);
        final dfParsed = DateTime.parse(item['data_fim'] as String);
        final segment = GanttSegment(
          dataInicio: DateTime(diParsed.year, diParsed.month, diParsed.day),
          dataFim: DateTime(dfParsed.year, dfParsed.month, dfParsed.day),
          label: item['label'] as String? ?? '',
          tipo: (item['tipo'] as String? ?? 'OUT').toUpperCase(),
          tipoPeriodo: (item['tipo_periodo'] as String? ?? 'EXECUCAO')
              .toUpperCase(),
        );

        if (frotaMap.containsKey(frotaId)) {
          final existing = frotaMap[frotaId]!;
          frotaMap[frotaId] = existing.copyWith(
            periods: [...existing.periods, segment],
          );
        } else {
          frotaMap[frotaId] = FrotaPeriod(
            frotaId: frotaId,
            frotaNome: frotaNome,
            periods: [segment],
          );
        }
      }

      if (mounted && frotaMap.isNotEmpty) {
        setState(() {
          _frotaPeriods = frotaMap.values.toList();
        });
        print(
          '📋 TaskFormDialog: Carregados ${_frotaPeriods.length} períodos por frota (fetch direto)',
        );
      }
    } catch (e) {
      print(
        '⚠️ Erro ao carregar períodos por frota diretamente do Supabase: $e',
      );
    }
  }

  Future<void> _loadNotasSAP() async {
    // Carregar notas SAP se for edição ou se há uma nota SAP pré-selecionada
    if (widget.task == null && widget.notaSAP == null) {
      print(
        '⚠️ _loadNotasSAP: widget.task é null e widget.notaSAP é null, não carregando',
      );
      return;
    }

    if (widget.task == null) {
      print('⚠️ _loadNotasSAP: widget.task é null, não carregando');
      return;
    }

    if (!mounted) return;
    print('📋 Carregando notas SAP para tarefa ${widget.task!.id}...');
    setState(() {
      _isLoadingNotasSAP = true;
      if (!_isAdicionandoNotaSAP) _avisoAdicionarNotaSAP = null;
    });

    try {
      final notas = await _notaSAPService.getNotasPorTarefa(widget.task!.id);
      print('✅ Carregadas ${notas.length} notas SAP vinculadas');
      if (!mounted) return;
      setState(() {
        _notasSAPVinculadas = notas;
        _isLoadingNotasSAP = false;
      });

      // Se há notas vinculadas, verificar se alguma pertence a grupo ativo
      if (notas.isNotEmpty) {
        _carregarGrupoAtivoParaEdicao(notas);
      }
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar notas SAP: $e');
      print('   Stack trace: $stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoadingNotasSAP = false;
      });
    }
  }

  // Carregar grupo ativo para uma nota de origem (em background, não bloqueante)
  Future<void> _carregarGrupoAtivoDaNota(String notaSapId) async {
    if (!mounted) return;
    setState(() {
      _isLoadingGrupo = true;
      _erroCarregamentoGrupo = null;
    });

    try {
      final grupo = await _notaGrupoService.buscarGrupoAtivoDaNota(notaSapId);
      if (grupo != null && mounted) {
        final itens = await _notaGrupoService.buscarNotasDoGrupo(grupo.id);

        // Buscar análises técnicas das notas em batch
        final notaIds = itens.map((i) => i.notaSapId).toList();
        Map<String, NotaSapAnalise> analises = {};
        try {
          analises = await _notaAnaliseService.buscarAnalises(notaIds);
        } catch (analiseErr) {
          print('⚠️ [TaskFormDialog] Falha ao carregar análises em batch: $analiseErr');
        }

        if (mounted) {
          setState(() {
            _grupoAtivo = grupo;
            _itensGrupo = itens;
            _analisesGrupo = analises;
            _isLoadingGrupo = false;
            // Selecionar e vincular todas as notas do grupo ainda não programadas
            final notasGrupoNaoProg = itens
                .where((i) => !i.isProgramada && i.nota != null)
                .map((i) => i.nota!)
                .toList();

            final Map<String, NotaSAP> notasMap = {
              for (final n in _notasSAPVinculadas) n.id: n,
            };
            if (widget.notaSAP != null) {
              notasMap[widget.notaSAP!.id] = widget.notaSAP!;
            }
            for (final n in notasGrupoNaoProg) {
              notasMap[n.id] = n;
            }
            _notasSAPVinculadas = notasMap.values.toList();
            _selectedNotasGrupoIds = {
              ...notasMap.keys,
              ...itens.where((i) => !i.isProgramada).map((i) => i.notaSapId),
            };
          });
        }
      } else if (mounted) {
        setState(() {
          _grupoAtivo = null;
          _itensGrupo = [];
          _analisesGrupo = {};
          _isLoadingGrupo = false;
        });
      }
    } catch (e) {
      print('⚠️ [TaskFormDialog] Erro ao carregar grupo ativo da nota: $e');
      if (mounted) {
        setState(() {
          _isLoadingGrupo = false;
          _erroCarregamentoGrupo = 'Não foi possível carregar as Notas vinculadas.';
        });
      }
    }
  }

  // Carregar grupo ativo para tarefa existente em edição
  Future<void> _carregarGrupoAtivoParaEdicao(List<NotaSAP> notas) async {
    if (!mounted || notas.isEmpty) return;
    setState(() {
      _isLoadingGrupo = true;
      _erroCarregamentoGrupo = null;
    });

    try {
      NotaSapGrupo? grupoEncontrado;
      for (final n in notas) {
        final g = await _notaGrupoService.buscarGrupoAtivoDaNota(n.id);
        if (g != null) {
          grupoEncontrado = g;
          break;
        }
      }

      if (grupoEncontrado != null && mounted) {
        final itens = await _notaGrupoService.buscarNotasDoGrupo(grupoEncontrado.id);
        final notaIds = itens.map((i) => i.notaSapId).toList();
        Map<String, NotaSapAnalise> analises = {};
        try {
          analises = await _notaAnaliseService.buscarAnalises(notaIds);
        } catch (_) {}

        if (mounted) {
          setState(() {
            _grupoAtivo = grupoEncontrado;
            _itensGrupo = itens;
            _analisesGrupo = analises;
            _isLoadingGrupo = false;
            // Marcar inicialmente as notas desta tarefa que pertencem ao grupo
            final notasJaVinculadasIds = notas.map((n) => n.id).toSet();
            _selectedNotasGrupoIds = itens
                .map((i) => i.notaSapId)
                .where((id) => notasJaVinculadasIds.contains(id))
                .toSet();
          });
        }
      } else if (mounted) {
        setState(() {
          _grupoAtivo = null;
          _itensGrupo = [];
          _analisesGrupo = {};
          _isLoadingGrupo = false;
        });
      }
    } catch (e) {
      print('⚠️ [TaskFormDialog] Erro ao carregar grupo para edição: $e');
      if (mounted) {
        setState(() {
          _isLoadingGrupo = false;
          _erroCarregamentoGrupo = 'Não foi possível carregar as Notas vinculadas.';
        });
      }
    }
  }

  // Sincronizar seleção do grupo de notas
  void _onGrupoNotasSelectionChanged(Set<String> novaSelecao) {
    setState(() {
      _selectedNotasGrupoIds = novaSelecao;

      final todasNotasMap = <String, NotaSAP>{};
      if (widget.notaSAP != null) {
        todasNotasMap[widget.notaSAP!.id] = widget.notaSAP!;
      }
      for (final item in _itensGrupo) {
        if (item.nota != null) {
          todasNotasMap[item.nota!.id] = item.nota!;
        }
      }
      for (final n in _notasSAPVinculadas) {
        todasNotasMap[n.id] = n;
      }

      final novasNotasVinculadas = <NotaSAP>[];
      for (final id in novaSelecao) {
        if (todasNotasMap.containsKey(id)) {
          novasNotasVinculadas.add(todasNotasMap[id]!);
        }
      }

      // Preservar notas já vinculadas à tarefa que não pertencem ao grupo
      for (final n in _notasSAPVinculadas) {
        if (!_itensGrupo.any((i) => i.notaSapId == n.id) &&
            !novasNotasVinculadas.any((item) => item.id == n.id)) {
          novasNotasVinculadas.add(n);
        }
      }

      _notasSAPVinculadas = novasNotasVinculadas;
    });
  }

  // Carregar tarefa pai e herdar todos os campos
  Future<void> _loadParentTask() async {
    if (widget.parentTaskId == null) return;

    try {
      final parentTask = await _taskService.getTaskById(widget.parentTaskId!);
      if (parentTask == null) {
        print('⚠️ Tarefa pai não encontrada: ${widget.parentTaskId}');
        return;
      }

      print('📋 Carregando tarefa pai: ${parentTask.tarefa}');
      print('   Status: ${parentTask.status}');
      print('   Regional: ${parentTask.regional}');
      print('   Divisão: ${parentTask.divisao}');
      print('   Segmento: ${parentTask.segmento}');
      print('   Locais: ${parentTask.locais.join(", ")}');
      print('   Tipo: ${parentTask.tipo}');
      print('   Executores: ${parentTask.executores.join(", ")}');
      print('   Equipes: ${parentTask.equipes.join(", ")}');
      print('   Coordenador: ${parentTask.coordenador}');
      print('   Frota: ${parentTask.frota}');
      print('   SI: ${parentTask.si}');
      // debug silenciado
      for (var seg in parentTask.ganttSegments) {
        print(
          '     - ${seg.dataInicio.toString().substring(0, 10)} até ${seg.dataFim.toString().substring(0, 10)} (${seg.tipo}, ${seg.tipoPeriodo})',
        );
      }

      // Herdar todos os campos da tarefa pai
      setState(() {
        // IDs
        _statusId = parentTask.statusId;
        _regionalId = parentTask.regionalId;
        _divisaoId = parentTask.divisaoId;
        _segmentoId = parentTask.segmentoId;
        _selectedLocalIds = Set<String>.from(parentTask.localIds);
        _selectedExecutorIds = Set<String>.from(parentTask.executorIds);
        _selectedEquipeIds = Set<String>.from(parentTask.equipeIds);
        _selectedFrotaIds = Set<String>.from(parentTask.frotaIds);

        // Inicializar lista de executores selecionados para os dropdowns (será atualizado após carregar executores)
        if (_executoresList.isNotEmpty) {
          final executoresEncontradosParent = _executoresList
              .where((e) => _selectedExecutorIds.contains(e.id))
              .toList();
          _executoresSelecionados = executoresEncontradosParent
              .map<Executor?>((e) => e as Executor?)
              .toList();
        }
        if (_executoresSelecionados.isEmpty) {
          _executoresSelecionados = <Executor?>[
            null,
          ]; // Pelo menos um dropdown vazio
        }

        // Valores de exibição
        _status = parentTask.status;
        _regional = parentTask.regional;
        _divisao = parentTask.divisao;
        _local = parentTask.locais.join(', ');
        _tipo = parentTask.tipo;
        _ordem = parentTask.ordem ?? '';
        _frota = parentTask.frota;
        _coordenador = parentTask.coordenador;
        _si = parentTask.si;
        _precisaSi = parentTask.precisaSi;

        // Herdar períodos (segmentos do Gantt) da tarefa pai
        if (parentTask.ganttSegments.isNotEmpty) {
          _ganttSegments = parentTask.ganttSegments
              .map(
                (seg) => GanttSegment(
                  dataInicio: seg.dataInicio,
                  dataFim: seg.dataFim,
                  label: seg.label,
                  tipo: seg.tipo,
                  tipoPeriodo: seg.tipoPeriodo,
                ),
              )
              .toList();
          print('✅ ${_ganttSegments.length} períodos herdados da tarefa pai');

          // Atualizar dataInicio e dataFim da subtarefa com base nos segmentos herdados
          _dataInicio = _ganttSegments
              .map((s) => s.dataInicio)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          _dataFim = _ganttSegments
              .map((s) => s.dataFim)
              .reduce((a, b) => a.isAfter(b) ? a : b);
        } else {
          // Se a tarefa pai não tem segmentos, criar um padrão baseado nas datas da tarefa pai
          final segmentType = _mapTaskTypeToSegmentType(parentTask.tipo);
          _ganttSegments = [
            GanttSegment(
              dataInicio: parentTask.dataInicio,
              dataFim: parentTask.dataFim,
              label: '',
              tipo: segmentType,
              tipoPeriodo: 'EXECUCAO',
            ),
          ];
          _dataInicio = parentTask.dataInicio;
          _dataFim = parentTask.dataFim;
          print('⚠️ Tarefa pai não tem segmentos. Criado período padrão.');
        }

        // Executor/Equipe
        if (parentTask.equipeIds.isNotEmpty ||
            (parentTask.equipeId != null && parentTask.equipeId!.isNotEmpty)) {
          _usarEquipe = true;
          _tipoExecutorEquipe = 'equipe';
        } else if (parentTask.executores.isNotEmpty) {
          _usarEquipe = false;
          _tipoExecutorEquipe = 'executor';
          _executor = parentTask.executores.first;
        }

        // Inicializar lista de locais selecionados para os dropdowns
        final locaisEncontrados = _locaisList
            .where((l) => _selectedLocalIds.contains(l.id))
            .toList();
        _locaisSelecionados = locaisEncontrados
            .map<Local?>((l) => l as Local?)
            .toList();
        if (_locaisSelecionados.isEmpty) {
          _locaisSelecionados = <Local?>[null]; // Pelo menos um dropdown vazio
        }

        // Selecionar Status, Regional e Divisão nos dropdowns
        if (_statusId != null && _statusList.isNotEmpty) {
          try {
            _selectedStatus = _statusList.firstWhere((s) => s.id == _statusId);
            _status = _selectedStatus!.codigo;
          } catch (e) {
            print('⚠️ Status $_statusId não encontrado na lista');
          }
        }

        if (_regionalId != null && _regionaisList.isNotEmpty) {
          try {
            _selectedRegional = _regionaisList.firstWhere(
              (r) => r.id == _regionalId,
            );
          } catch (e) {
            print('⚠️ Regional $_regionalId não encontrada na lista');
          }
        }

        if (_divisaoId != null && _divisoesList.isNotEmpty) {
          try {
            _selectedDivisao = _divisoesList.firstWhere(
              (d) => d.id == _divisaoId,
            );
          } catch (e) {
            print('⚠️ Divisão $_divisaoId não encontrada na lista');
          }
        }
      });

      // Carregar segmentos da divisão herdada (aguardar para poder selecionar o segmento)
      if (_divisaoId != null) {
        await _loadSegmentosPorDivisao();

        // Após carregar segmentos, selecionar o segmento da tarefa pai
        if (_segmentoId != null &&
            _segmentoId!.isNotEmpty &&
            _segmentosList.isNotEmpty) {
          setState(() {
            try {
              _selectedSegmento = _segmentosList.firstWhere(
                (s) => s.id == _segmentoId,
              );
              print(
                '✅ Segmento da tarefa pai selecionado: ${_selectedSegmento!.segmento}',
              );
            } catch (e) {
              print(
                '⚠️ Segmento $_segmentoId da tarefa pai não encontrado na lista',
              );
              _selectedSegmento = null;
            }
          });
        }
      }

      // Carregar tipos de atividade e executores/equipes filtrados após selecionar segmento
      await _loadTiposAtividade();
      await _loadExecutoresEquipesFiltrados();
      await _loadCoordenadores();

      print('✅ Campos da tarefa pai herdados com sucesso');
    } catch (e) {
      print('❌ Erro ao carregar tarefa pai: $e');
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Carregar perfil do usuário atual
      final usuarioLogado = _authService.currentUser;
      if (usuarioLogado != null && usuarioLogado.id != null) {
        try {
          _usuarioAtual = await _usuarioService.obterUsuarioPorId(
            usuarioLogado.id!,
          );
          if (_usuarioAtual != null && !_usuarioAtual!.isRoot) {
            _segmentoIdsPerfil = _usuarioAtual!.segmentoIds;
            _isUserRoot = false;
            print(
              '👤 Perfil do usuário carregado: ${_usuarioAtual!.segmentos.length} segmentos',
            );
            print(
              '   Segmentos do perfil: ${_usuarioAtual!.segmentos.join(", ")}',
            );
            print('   IDs dos segmentos: ${_segmentoIdsPerfil.join(", ")}');
          } else if (_usuarioAtual != null && _usuarioAtual!.isRoot) {
            _isUserRoot = true;
            print('👤 Usuário root: sem filtro de segmentos');
            _segmentoIdsPerfil = []; // Root não tem filtro
          }
        } catch (e) {
          print('⚠️ Erro ao carregar perfil do usuário: $e');
          _segmentoIdsPerfil = []; // Se houver erro, não filtrar
        }
      }

      // Carregar dados básicos
      final futures = await Future.wait([
        _statusService.getAllStatus(),
        _regionalService.getAllRegionais(),
        _divisaoService.getAllDivisoes(),
        _segmentoService.getAllSegmentos(),
        _equipeService.getEquipesAtivas(),
        _frotaService.getAllFrotas(),
      ]);

      // Carregar locais filtrados pelo perfil do usuário
      // Lógica especial: considerar paraTodaRegional, paraTodaDivisao e IDs específicos
      List<Local> locaisFiltrados = [];
      print('🔍 DEBUG Locais: Iniciando carregamento...');
      print('   _usuarioAtual: ${_usuarioAtual != null ? "existe" : "null"}');
      if (_usuarioAtual != null) {
        print('   isRoot: ${_usuarioAtual!.isRoot}');
        print(
          '   temPerfilConfigurado: ${_usuarioAtual!.temPerfilConfigurado()}',
        );
        print('   Regional IDs: ${_usuarioAtual!.regionalIds}');
        print('   Divisão IDs: ${_usuarioAtual!.divisaoIds}');
        print('   Segmento IDs: ${_usuarioAtual!.segmentoIds}');
      }

      if (_usuarioAtual != null &&
          !_usuarioAtual!.isRoot &&
          _usuarioAtual!.temPerfilConfigurado()) {
        print('🔒 DEBUG Locais: Filtrando pelo perfil do usuário...');
        // Resolver ID do segmento "Frota" (para regra: perfil apenas Frota = só locais regional+divisão+segmento)
        if (_segmentoFrotaId == null) {
          final segmentos = await _segmentoService.getAllSegmentos();
          try {
            final frotaSeg = segmentos.firstWhere(
              (s) => s.segmento.toLowerCase().trim() == 'frota',
            );
            _segmentoFrotaId = frotaSeg.id;
          } catch (_) {}
        }
        final usuario = _usuarioAtual!;
        final regionalIdsLower = usuario.regionalIds
            .map((id) => id.toString().toLowerCase())
            .toSet();
        final divisaoIdsLower = usuario.divisaoIds
            .map((id) => id.toString().toLowerCase())
            .toSet();
        final segmentoIdsLower = usuario.segmentoIds
            .map((id) => id.toString().toLowerCase())
            .toSet();
        final usuarioTemApenasSegmentoFrota =
            _segmentoFrotaId != null &&
            usuario.segmentoIds.length == 1 &&
            segmentoIdsLower.contains(_segmentoFrotaId!.toLowerCase());

        // Buscar TODOS os locais primeiro para verificar os flags
        final todosLocais = await _localService.getAllLocais();
        print('   Total de locais no banco: ${todosLocais.length}');
        if (usuarioTemApenasSegmentoFrota) {
          print(
            '   Perfil apenas segmento Frota: mostrando só locais da Regional & Divisão & Segmento',
          );
        }

        Set<Local> locaisUnicos = {};

        if (usuarioTemApenasSegmentoFrota) {
          // Perfil com APENAS segmento Frota: mostrar somente locais que batem com regional E divisão E segmento do usuário
          for (final local in todosLocais) {
            final regOk =
                local.regionalId != null &&
                local.regionalId!.isNotEmpty &&
                regionalIdsLower.contains(local.regionalId!.toLowerCase());
            final divOk =
                local.divisaoId != null &&
                local.divisaoId!.isNotEmpty &&
                divisaoIdsLower.contains(local.divisaoId!.toLowerCase());
            final segOk =
                local.segmentoId != null &&
                local.segmentoId!.isNotEmpty &&
                segmentoIdsLower.contains(local.segmentoId!.toLowerCase());
            if (regOk && divOk && segOk) {
              locaisUnicos.add(local);
            }
          }
        } else {
          // Perfil geral: incluir "para toda regional", "para toda divisão" e específicos
          // IMPORTANTE: sempre respeitar o filtro de Regional do usuário
          for (final local in todosLocais) {
            bool deveIncluir = false;

            // Checagem base de Regional: se o usuário possui regionais configuradas,
            // o local só pode ser exibido se pertencer a uma dessas regionais
            final bool possuiFiltroRegional = regionalIdsLower.isNotEmpty;
            final bool regOk = !possuiFiltroRegional
                ? true
                : (local.regionalId != null &&
                      local.regionalId!.isNotEmpty &&
                      regionalIdsLower.contains(
                        local.regionalId!.toLowerCase(),
                      ));

            // Se o local é específico de Regional & Divisão & Segmento,
            // exigir correspondência simultânea dos três no perfil do usuário
            final bool hasReg =
                local.regionalId != null && local.regionalId!.isNotEmpty;
            final bool hasDiv =
                local.divisaoId != null && local.divisaoId!.isNotEmpty;
            final bool hasSeg =
                local.segmentoId != null && local.segmentoId!.isNotEmpty;
            if (hasReg && hasDiv && hasSeg) {
              final bool matchAll =
                  regionalIdsLower.contains(local.regionalId!.toLowerCase()) &&
                  divisaoIdsLower.contains(local.divisaoId!.toLowerCase()) &&
                  segmentoIdsLower.contains(local.segmentoId!.toLowerCase());
              if (matchAll) {
                locaisUnicos.add(local);
              }
              // Sempre pular as demais regras para locais totalmente específicos
              continue;
            }

            // 1. Verificar locais "para toda a regional" (já garante regional)
            if (local.paraTodaRegional && local.regionalId != null) {
              if (regionalIdsLower.contains(local.regionalId!.toLowerCase())) {
                deveIncluir = true;
              }
            }

            // 2. Verificar locais "para toda a divisão" (respeitando regional)
            if (!deveIncluir &&
                regOk &&
                local.paraTodaDivisao &&
                local.divisaoId != null) {
              if (divisaoIdsLower.contains(local.divisaoId!.toLowerCase())) {
                deveIncluir = true;
              }
            }

            // 3. Verificar locais com segmento específico (respeitando regional)
            if (!deveIncluir &&
                regOk &&
                local.segmentoId != null &&
                local.segmentoId!.isNotEmpty) {
              if (segmentoIdsLower.contains(local.segmentoId!.toLowerCase())) {
                deveIncluir = true;
              }
            }

            // 4. Verificar locais com divisão específica (respeitando regional)
            if (!deveIncluir &&
                regOk &&
                local.divisaoId != null &&
                local.divisaoId!.isNotEmpty) {
              if (divisaoIdsLower.contains(local.divisaoId!.toLowerCase())) {
                deveIncluir = true;
              }
            }

            // 5. Verificar locais com regional específica
            if (!deveIncluir &&
                local.regionalId != null &&
                local.regionalId!.isNotEmpty) {
              if (regionalIdsLower.contains(local.regionalId!.toLowerCase())) {
                deveIncluir = true;
              }
            }

            if (deveIncluir) {
              locaisUnicos.add(local);
            }
          }
        }

        locaisFiltrados = locaisUnicos.toList();
        print(
          '🔒 DEBUG Locais: Total de locais únicos após filtro: ${locaisFiltrados.length}',
        );
        if (locaisFiltrados.isNotEmpty) {
          print('   Primeiros 3 locais:');
          for (var i = 0; i < locaisFiltrados.length && i < 3; i++) {
            final local = locaisFiltrados[i];
            print(
              '     - ${local.local} (paraTodaRegional: ${local.paraTodaRegional}, paraTodaDivisao: ${local.paraTodaDivisao}, regional: ${local.regionalId}, divisao: ${local.divisaoId}, segmento: ${local.segmentoId})',
            );
          }
        }
      } else {
        print(
          '👑 DEBUG Locais: Usuário root ou sem perfil, buscando todos os locais...',
        );
        // Usuário root ou sem perfil: buscar todos os locais
        locaisFiltrados = await _localService.getAllLocais();
        print(
          '👑 DEBUG Locais: Total de locais encontrados: ${locaisFiltrados.length}',
        );
      }

      setState(() {
        _statusList = futures[0] as List<Status>;
        final todasRegionais = futures[1] as List<Regional>;
        final todasDivisoes = futures[2] as List<Divisao>;
        // Locais já foram carregados e filtrados acima
        // Não carregar todos os segmentos aqui - serão carregados quando divisão for selecionada
        _segmentosList = futures[3] as List<Segmento>;
        _equipesList = futures[4] as List<Equipe>;
        final todasFrotas = futures[5] as List<Frota>;

        // Ajustar número de tabs baseado no perfil do usuário
        // 6 tabs básicas + 1 PEX/APR (apenas root) + 1 SAP = 7 ou 8
        final int numTabs = _isUserRoot ? 8 : 7;
        if (_tabController.length != numTabs) {
          final int oldIndex = widget.initialTabIndex ?? _tabController.index;
          _tabController.dispose();
          _tabController = TabController(
            length: numTabs,
            vsync: this,
            initialIndex: oldIndex < numTabs ? oldIndex : 0,
          );
        }

        // Guardar catálogo completo para solicitação de apoio entre unidades
        _todasRegionais = todasRegionais;
        _todasDivisoes = todasDivisoes;

        // Filtrar pelo perfil do usuário
        _regionaisList = _filtrarRegionaisPorPerfil(todasRegionais);
        _divisoesList = _filtrarDivisoesPorPerfil(todasDivisoes);
        _locaisList = locaisFiltrados; // Já filtrados pelo perfil acima
        _frotasList = _filtrarFrotasPorPerfil(todasFrotas);

        _isLoading = false;

        // Selecionar valores se estiver editando
        if (widget.task != null) {
          final task = widget.task!;
          // Status - verificar se existe na lista antes de atribuir
          if (task.statusId != null && task.statusId!.isNotEmpty) {
            try {
              final found = _statusList.firstWhere(
                (s) => s.id == task.statusId,
              );
              _selectedStatus = found;
            } catch (e) {
              // Tentar por código
              try {
                _selectedStatus = _statusList.firstWhere(
                  (s) => s.codigo == task.status,
                );
              } catch (e2) {
                _selectedStatus = null;
              }
            }
          } else if (_statusList.isNotEmpty && task.status.isNotEmpty) {
            try {
              _selectedStatus = _statusList.firstWhere(
                (s) => s.codigo == task.status,
              );
            } catch (e) {
              _selectedStatus = null;
            }
          }
          // Manter _status em sync com _selectedStatus para salvar o código correto (ex.: RPGR ao exibir Reprogramado)
          if (_selectedStatus != null) {
            _status = _selectedStatus!.codigo;
          }

          // Regional - verificar se existe na lista antes de atribuir
          if (task.regionalId != null && task.regionalId!.isNotEmpty) {
            try {
              _selectedRegional = _regionaisList.firstWhere(
                (r) => r.id == task.regionalId,
              );
            } catch (e) {
              _selectedRegional = null;
            }
          }

          // Divisão - verificar se existe na lista antes de atribuir
          if (task.divisaoId != null && task.divisaoId!.isNotEmpty) {
            try {
              _selectedDivisao = _divisoesList.firstWhere(
                (d) => d.id == task.divisaoId,
              );
            } catch (e) {
              _selectedDivisao = null;
            }
          }

          // Carregar múltiplos locais - filtrar apenas os que existem na lista
          _selectedLocalIds = Set<String>.from(
            task.localIds.where((id) => _locaisList.any((l) => l.id == id)),
          );
          if (_selectedLocalIds.isEmpty &&
              task.localId != null &&
              task.localId!.isNotEmpty) {
            if (_locaisList.any((l) => l.id == task.localId)) {
              _selectedLocalIds.add(task.localId!);
            }
          }
          // Inicializar lista de locais selecionados para os dropdowns
          final locaisEncontrados = _locaisList
              .where((l) => _selectedLocalIds.contains(l.id))
              .toList();
          // Criar lista explicitamente tipada como List<Local?>
          _locaisSelecionados = locaisEncontrados
              .map<Local?>((l) => l as Local?)
              .toList();
          if (_locaisSelecionados.isEmpty) {
            _locaisSelecionados = <Local?>[
              null,
            ]; // Pelo menos um dropdown vazio
          }

          // Segmento - verificar se existe na lista antes de atribuir
          if (task.segmentoId != null && task.segmentoId!.isNotEmpty) {
            try {
              _selectedSegmento = _segmentosList.firstWhere(
                (s) => s.id == task.segmentoId,
              );
            } catch (e) {
              _selectedSegmento = null;
            }
          }
          // Carregar múltiplas equipes
          _selectedEquipeIds = Set<String>.from(task.equipeIds);
          if (_selectedEquipeIds.isEmpty &&
              task.equipeId != null &&
              task.equipeId!.isNotEmpty) {
            _selectedEquipeIds.add(task.equipeId!);
            _usarEquipe = true;
          }

          // Carregar múltiplos executores (IDs serão usados depois que executores forem carregados)
          _selectedExecutorIds = Set<String>.from(task.executorIds);
          if (_selectedExecutorIds.isEmpty && task.executor.isNotEmpty) {
            // Tentar encontrar executor pelo nome (será feito depois que executores forem carregados)
            // Por enquanto, apenas marcar que precisa buscar pelo nome
          }

          // Carregar múltiplas frotas (IDs serão usados depois que frotas forem carregadas)
          _selectedFrotaIds = Set<String>.from(task.frotaIds);
          if (_selectedFrotaIds.isEmpty &&
              task.frota.isNotEmpty &&
              task.frota != '-N/A-') {
            // Tentar encontrar frota pelo nome (será feito depois que frotas forem carregadas)
            // Por enquanto, apenas marcar que precisa buscar pelo nome
          }
        } else {
          // Valores padrão para criação
          // Se for subtarefa, os campos já foram herdados em _loadParentTask
          // Caso contrário, usar valores padrão
          if (widget.parentTaskId == null && widget.apoioSolicitacao == null) {
            if (_statusList.isNotEmpty) {
              _selectedStatus = resolveInitialTaskFormStatus(
                _statusList,
                initialStatusId: widget.initialStatusId,
                initialStatusCode: widget.initialStatusCode,
              );
            }
            if (_regionaisList.isNotEmpty) {
              _selectedRegional = _regionaisList.first;
            }
            if (_divisoesList.isNotEmpty) {
              _selectedDivisao = _divisoesList.first;
              // Carregar segmentos da primeira divisão
              _loadSegmentosPorDivisao();
            }
            // Inicializar lista de locais selecionados com um dropdown vazio
            if (_locaisSelecionados.isEmpty) {
              _locaisSelecionados = <Local?>[null];
            }
            // Não selecionar local por padrão (usuário deve escolher)
            // Segmento será selecionado após carregar da divisão
          } else {
            // Se for subtarefa ou solicitação de apoio, aplicar campos herdados após carregar as listas
            // Status
            if (_statusId != null && _statusId!.isNotEmpty) {
              try {
                _selectedStatus = _statusList.firstWhere(
                  (s) => s.id == _statusId,
                );
                _status = _selectedStatus!.codigo;
              } catch (e) {
                try {
                  _selectedStatus = _statusList.firstWhere(
                    (s) => s.codigo == _status,
                  );
                  _status = _selectedStatus!.codigo;
                } catch (e2) {
                  _selectedStatus = null;
                }
              }
            }
            if (_selectedStatus == null && _statusList.isNotEmpty) {
              _selectedStatus = _statusList.firstWhere(
                (s) => s.codigo == 'PROG',
                orElse: () => _statusList.first,
              );
              _status = _selectedStatus!.codigo;
              _statusId = _selectedStatus!.id;
            }
            // Regional
            if (_regionalId != null && _regionalId!.isNotEmpty) {
              try {
                _selectedRegional = _regionaisList.firstWhere(
                  (r) => r.id == _regionalId,
                );
              } catch (e) {
                _selectedRegional = null;
              }
            }
            // Divisão
            if (_divisaoId != null && _divisaoId!.isNotEmpty) {
              try {
                _selectedDivisao = _divisoesList.firstWhere(
                  (d) => d.id == _divisaoId,
                );
              } catch (e) {
                _selectedDivisao = null;
              }
            }
            // Segmento
            if (_segmentoId != null &&
                _segmentoId!.isNotEmpty &&
                _segmentosList.isNotEmpty) {
              try {
                _selectedSegmento = _segmentosList.firstWhere(
                  (s) => s.id == _segmentoId,
                );
              } catch (e) {
                _selectedSegmento = null;
              }
            }
            // Locais
            if (_selectedLocalIds.isNotEmpty) {
              final locaisEncontrados = _locaisList
                  .where((l) => _selectedLocalIds.contains(l.id))
                  .toList();
              _locaisSelecionados = locaisEncontrados
                  .map<Local?>((l) => l as Local?)
                  .toList();
              if (_locaisSelecionados.isEmpty) {
                _locaisSelecionados = <Local?>[null];
              }
            }
          }
        }

        // Atualizar valores de exibição
        if (_selectedStatus != null) {
          _status = _selectedStatus!.codigo;
          _statusId = _selectedStatus!.id;
        }
        if (_selectedRegional != null) {
          _regional = _selectedRegional!.regional;
          _regionalId = _selectedRegional!.id;
        }
        if (_selectedDivisao != null) {
          _divisao = _selectedDivisao!.divisao;
          _divisaoId = _selectedDivisao!.id;
        }
        // Atualizar local para exibição
        if (_selectedLocalIds.isNotEmpty) {
          final selectedLocais = _locaisList
              .where((l) => _selectedLocalIds.contains(l.id))
              .toList();
          _local = selectedLocais.map((l) => l.local).join(', ');
          _localId = _selectedLocalIds.first; // Para compatibilidade
        }
        if (_selectedSegmento != null) {
          _segmentoId = _selectedSegmento!.id;
        }
      });

      // Carregar segmentos da divisão selecionada (se houver)
      if (_selectedDivisao != null) {
        await _loadSegmentosPorDivisao();

        // Após carregar segmentos, selecionar o segmento herdado (edição, subtarefa ou apoio)
        final segmentoAlvoId =
            (widget.task?.segmentoId != null &&
                widget.task!.segmentoId!.isNotEmpty)
            ? widget.task!.segmentoId
            : _segmentoId;
        if (segmentoAlvoId != null && segmentoAlvoId.isNotEmpty) {
          setState(() {
            try {
              _selectedSegmento = _segmentosList.firstWhere(
                (s) => s.id == segmentoAlvoId,
              );
              _segmentoId = _selectedSegmento!.id;
              print(
                '✅ Segmento selecionado após carregar: ${_selectedSegmento!.segmento}',
              );
            } catch (e) {
              print(
                '⚠️ Segmento $segmentoAlvoId não encontrado na lista de segmentos da divisão',
              );
              _selectedSegmento = null;
            }
          });
        }
      }

      // Carregar tipos de atividade
      await _loadTiposAtividade();

      // Carregar executores e equipes filtrados (mesmo sem filtros, carrega todos)
      await _loadExecutoresEquipesFiltrados();

      // Carregar coordenadores
      await _loadCoordenadores();

      // Carregar frotas filtradas
      await _loadFrotasFiltradas();

      print(
        '📋 Após carregar: ${_executoresList.length} executores, ${_equipesList.length} equipes, ${_tiposAtividadeList.length} tipos de atividade',
      );

      // Após carregar executores e equipes, tentar selecionar o executor/equipe da tarefa
      if (widget.task != null) {
        final task = widget.task!;
        if (task.equipeId != null && task.equipeId!.isNotEmpty) {
          try {
            _selectedEquipe = _equipesList.firstWhere(
              (e) => e.id == task.equipeId,
            );
            _usarEquipe = true;
          } catch (e) {
            _selectedEquipe = null;
          }
        } else if (task.executor.isNotEmpty) {
          try {
            final executorSelecionado = _executoresList.firstWhere(
              (e) =>
                  e.nome == task.executor ||
                  (e.nomeCompleto != null && e.nomeCompleto == task.executor),
            );
            _executor = executorSelecionado.nome; // Salvar apenas o nome
            _usarEquipe = false;
            // Se não há IDs de executores, adicionar o ID encontrado
            if (_selectedExecutorIds.isEmpty) {
              _selectedExecutorIds.add(executorSelecionado.id);
            }
          } catch (e) {
            // Executor não encontrado na lista filtrada, manter o texto original
            print('⚠️ Executor não encontrado: ${task.executor}');
          }
        }

        // AGORA que os executores foram carregados, preencher _executoresSelecionados
        // Se ainda não há IDs mas há executor (string), tentar encontrar novamente
        if (_selectedExecutorIds.isEmpty &&
            task.executor.isNotEmpty &&
            !_usarEquipe) {
          try {
            final executorEncontrado = _executoresList.firstWhere(
              (e) =>
                  e.nome == task.executor ||
                  (e.nomeCompleto != null && e.nomeCompleto == task.executor),
            );
            _selectedExecutorIds.add(executorEncontrado.id);
            print(
              '✅ Executor encontrado pelo nome: ${executorEncontrado.nome} (ID: ${executorEncontrado.id})',
            );
          } catch (e) {
            print(
              '⚠️ Executor ainda não encontrado após carregar lista: ${task.executor}',
            );
          }
        }

        // Preencher _executoresSelecionados com os executores encontrados
        if (_selectedExecutorIds.isNotEmpty) {
          final executoresEncontradosEdit = _executoresList
              .where((e) => _selectedExecutorIds.contains(e.id))
              .toList();
          _executoresSelecionados = executoresEncontradosEdit
              .map<Executor?>((e) => e as Executor?)
              .toList();
          if (_executoresSelecionados.isEmpty) {
            _executoresSelecionados = <Executor?>[
              null,
            ]; // Pelo menos um dropdown vazio
          }
          print(
            '✅ ${_executoresSelecionados.length} executores selecionados para os dropdowns',
          );
        } else {
          _executoresSelecionados = <Executor?>[
            null,
          ]; // Pelo menos um dropdown vazio
        }

        // AGORA que as frotas foram carregadas, preencher _frotasSelecionadas
        // Se ainda não há IDs mas há frota (string), tentar encontrar
        if (_selectedFrotaIds.isEmpty &&
            task.frota.isNotEmpty &&
            task.frota != '-N/A-' &&
            _frotasList.isNotEmpty) {
          try {
            // Tentar encontrar por nome completo (formato: "Nome - Placa")
            if (task.frota.contains(' - ')) {
              final parts = task.frota.split(' - ');
              if (parts.length >= 2) {
                final nome = parts[0].trim();
                final placa = parts[1].trim();
                final frotaEncontrada = _frotasList.firstWhere(
                  (f) => f.nome == nome && f.placa == placa,
                );
                _selectedFrotaIds.add(frotaEncontrada.id);
                print(
                  '✅ Frota encontrada pelo nome e placa: ${frotaEncontrada.nome} - ${frotaEncontrada.placa} (ID: ${frotaEncontrada.id})',
                );
              }
            } else {
              // Tentar encontrar apenas pelo nome
              final frotaEncontrada = _frotasList.firstWhere(
                (f) => f.nome == task.frota || f.placa == task.frota,
              );
              _selectedFrotaIds.add(frotaEncontrada.id);
              print(
                '✅ Frota encontrada pelo nome: ${frotaEncontrada.nome} (ID: ${frotaEncontrada.id})',
              );
            }
          } catch (e) {
            print(
              '⚠️ Frota ainda não encontrada após carregar lista: ${task.frota}',
            );
          }
        }

        // Preencher _frotasSelecionadas com as frotas encontradas
        if (_selectedFrotaIds.isNotEmpty) {
          final frotasEncontradasEdit = _frotasList
              .where((f) => _selectedFrotaIds.contains(f.id))
              .toList();
          _frotasSelecionadas = frotasEncontradasEdit
              .map<Frota?>((f) => f as Frota?)
              .toList();
          if (_frotasSelecionadas.isEmpty) {
            _frotasSelecionadas = <Frota?>[
              null,
            ]; // Pelo menos um dropdown vazio
          }
          print(
            '✅ ${_frotasSelecionadas.length} frotas selecionadas para os dropdowns',
          );
        } else {
          _frotasSelecionadas = <Frota?>[null]; // Pelo menos um dropdown vazio
        }
      }
    } catch (e) {
      print('Erro ao carregar dados: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadTiposAtividade() async {
    try {
      List<TipoAtividade> tipos;

      // Se houver segmento selecionado, filtrar tipos de atividade por segmento
      if (_segmentoId != null && _segmentoId!.isNotEmpty) {
        // Buscar todos os tipos ativos e filtrar por segmento
        final todosTipos = await _tipoAtividadeService
            .getTiposAtividadeAtivos();
        tipos = todosTipos.where((tipo) {
          // Verificar se o tipo está associado ao segmento selecionado ou não tem segmentos específicos
          return tipo.segmentoIds.contains(_segmentoId) ||
              tipo.segmentoIds.isEmpty;
        }).toList();
      } else {
        // Sem segmento, carregar todos os tipos ativos
        tipos = await _tipoAtividadeService.getTiposAtividadeAtivos();
      }

      if (mounted) {
        setState(() {
          _tiposAtividadeList = tipos;
        });

        // Se não houver tipo selecionado e houver tipos disponíveis, selecionar o primeiro
        if (_tipo.isEmpty && tipos.isNotEmpty) {
          setState(() {
            _tipo = tipos.first.codigo;
          });
        }
      }

      print('📋 Tipos de atividade carregados: ${tipos.length}');
    } catch (e) {
      print('❌ Erro ao carregar tipos de atividade: $e');
      if (mounted) {
        setState(() {
          _tiposAtividadeList = [];
        });
      }
    }
  }

  Future<void> _loadExecutoresEquipesFiltrados() async {
    if (mounted) {
      setState(() {
        _isLoadingExecutoresEquipes = true;
      });
    }

    try {
      final results = await Future.wait([
        _executorService.getExecutoresPorPerfilUsuario(
          regionalIds: _usuarioAtual?.regionalIds ?? [],
          divisaoIds: _usuarioAtual?.divisaoIds ?? [],
          segmentoIds: _usuarioAtual?.segmentoIds ?? [],
          formRegionalId: _regionalId,
          formDivisaoId: _divisaoId,
          formSegmentoId: _segmentoId,
        ),
        _equipeService.getEquipesPorPerfilUsuario(
          regionalIds: _usuarioAtual?.regionalIds ?? [],
          divisaoIds: _usuarioAtual?.divisaoIds ?? [],
          segmentoIds: _usuarioAtual?.segmentoIds ?? [],
          formRegionalId: _regionalId,
          formDivisaoId: _divisaoId,
          formSegmentoId: _segmentoId,
        ),
      ]);

      final executores = results[0] as List<Executor>;
      final equipes = results[1] as List<Equipe>;

      print('📋 Executores carregados: ${executores.length}');
      print('📋 Equipes carregadas: ${equipes.length}');
      print(
        '📋 Filtros aplicados: Regional=$_regionalId, Divisão=$_divisaoId, Segmento=$_segmentoId',
      );

      if (executores.isNotEmpty) {
        print('📋 Primeiro executor: ${executores.first.nome}');
      }
      if (equipes.isNotEmpty) {
        print('📋 Primeira equipe: ${equipes.first.nome}');
      }

      if (mounted) {
        setState(() {
          _executoresList = executores;
          _equipesList = equipes;
          _isLoadingExecutoresEquipes = false;
        });
      }
    } catch (e) {
      print('❌ Erro ao carregar executores e equipes: $e');
      if (mounted) {
        setState(() {
          _isLoadingExecutoresEquipes = false;
        });
      }
    }
  }

  Future<void> _loadCoordenadores() async {
    try {
      print('🔍 DEBUG Coordenadores: Iniciando carregamento...');

      List<Executor> coordenadores = [];

      // Se o usuário tem perfil configurado: apenas coordenadores da MESMA regional E divisão E segmento
      if (_usuarioAtual != null &&
          !_usuarioAtual!.isRoot &&
          _usuarioAtual!.temPerfilConfigurado()) {
        print(
          '🔒 DEBUG Coordenadores: Filtrando pela mesma REGIONAL, DIVISÃO e SEGMENTO do usuário...',
        );
        print('   Regional IDs: ${_usuarioAtual!.regionalIds}');
        print('   Divisão IDs: ${_usuarioAtual!.divisaoIds}');
        print('   Segmento IDs: ${_usuarioAtual!.segmentoIds}');
        coordenadores = await _executorService.getCoordenadoresPorPerfilUsuario(
          regionalIds: _usuarioAtual!.regionalIds,
          divisaoIds: _usuarioAtual!.divisaoIds,
          segmentoIds: _usuarioAtual!.segmentoIds,
        );
        print(
          '🔒 DEBUG Coordenadores: Total após filtro (regional+divisão+segmento): ${coordenadores.length}',
        );
      } else {
        print(
          '👑 DEBUG Coordenadores: Usuário root ou sem perfil, buscando todos os coordenadores...',
        );
        coordenadores = await _executorService.getCoordenadores();
        print(
          '👑 DEBUG Coordenadores: Total de coordenadores encontrados: ${coordenadores.length}',
        );
      }

      if (mounted) {
        setState(() {
          _coordenadoresList = coordenadores;
        });
      }
      print('👔 Coordenadores carregados: ${coordenadores.length}');
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar coordenadores: $e');
      print('   Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          _coordenadoresList = [];
        });
      }
    }
  }

  // Filtrar regionais pelo perfil do usuário
  List<Regional> _filtrarRegionaisPorPerfil(List<Regional> todasRegionais) {
    if (_usuarioAtual == null || _usuarioAtual!.isRoot) {
      // Usuário root vê todas as regionais
      return todasRegionais;
    }

    // Filtrar apenas regionais do perfil
    final regionaisPermitidas = _usuarioAtual!.regionalIds;
    if (regionaisPermitidas.isEmpty) {
      return todasRegionais; // Se não tem filtro, mostrar todas
    }

    return todasRegionais
        .where((r) => regionaisPermitidas.contains(r.id))
        .toList();
  }

  // Filtrar divisões pelo perfil do usuário
  List<Divisao> _filtrarDivisoesPorPerfil(List<Divisao> todasDivisoes) {
    if (_usuarioAtual == null || _usuarioAtual!.isRoot) {
      // Usuário root vê todas as divisões
      return todasDivisoes;
    }

    // Filtrar apenas divisões do perfil
    final divisoesPermitidas = _usuarioAtual!.divisaoIds;
    if (divisoesPermitidas.isEmpty) {
      return todasDivisoes; // Se não tem filtro, mostrar todas
    }

    return todasDivisoes
        .where((d) => divisoesPermitidas.contains(d.id))
        .toList();
  }

  // Filtrar frotas pelo perfil do usuário
  List<Frota> _filtrarFrotasPorPerfil(List<Frota> todasFrotas) {
    if (_usuarioAtual == null || _usuarioAtual!.isRoot) {
      // Usuário root vê todas as frotas
      return todasFrotas.where((f) => f.ativo && !f.emManutencao).toList();
    }

    final regionaisPermitidas = _usuarioAtual!.regionalIds;
    final divisoesPermitidas = _usuarioAtual!.divisaoIds;
    final segmentosPermitidos = _usuarioAtual!.segmentoIds;

    // Perfil com segmento "Frota": acesso a todas as frotas da regional (para cadastrar manutenção etc.)
    final usuarioTemSegmentoFrota =
        _segmentoFrotaId != null &&
        segmentosPermitidos.contains(_segmentoFrotaId);
    if (usuarioTemSegmentoFrota) {
      return todasFrotas.where((frota) {
        if (!frota.ativo) return false;
        return frota.regionalId == null ||
            regionaisPermitidas.contains(frota.regionalId);
      }).toList();
    }

    // Filtrar por regional, divisão e segmento do perfil
    return todasFrotas.where((frota) {
      if (!frota.ativo || frota.emManutencao) return false;
      bool passaRegional =
          regionaisPermitidas.isEmpty ||
          (frota.regionalId != null &&
              regionaisPermitidas.contains(frota.regionalId));
      bool passaDivisao =
          divisoesPermitidas.isEmpty ||
          (frota.divisaoId != null &&
              divisoesPermitidas.contains(frota.divisaoId));
      bool passaSegmento =
          segmentosPermitidos.isEmpty ||
          (frota.segmentoId != null &&
              segmentosPermitidos.contains(frota.segmentoId));
      return passaRegional && passaDivisao && passaSegmento;
    }).toList();
  }

  Future<void> _loadFrotasFiltradas() async {
    try {
      // Resolver ID do segmento "Frota" (uma vez)
      if (_segmentoFrotaId == null) {
        final segmentos = await _segmentoService.getAllSegmentos();
        try {
          final frotaSeg = segmentos.firstWhere(
            (s) => s.segmento.toLowerCase().trim() == 'frota',
          );
          if (mounted) setState(() => _segmentoFrotaId = frotaSeg.id);
        } catch (_) {}
      }
      // Recarregar frotas e filtrar pelo perfil
      final todasFrotas = await _frotaService.getAllFrotas();
      final frotasFiltradas = _filtrarFrotasPorPerfil(todasFrotas);

      setState(() {
        _frotasList = frotasFiltradas;
      });

      // Se estiver editando, tentar encontrar a frota selecionada
      if (widget.task != null && _frota.isNotEmpty && _frota != '-N/A-') {
        try {
          // Tentar encontrar por nome ou placa
          Frota? frotaEncontrada;

          // Primeiro, tentar match exato
          try {
            frotaEncontrada = _frotasList.firstWhere(
              (f) => f.nome == _frota || f.placa == _frota,
            );
          } catch (e) {
            // Tentar match com formato "Nome - Placa"
            try {
              frotaEncontrada = _frotasList.firstWhere(
                (f) => '${f.nome} - ${f.placa}' == _frota,
              );
            } catch (e2) {
              // Tentar match parcial
              try {
                frotaEncontrada = _frotasList.firstWhere(
                  (f) => f.nome.contains(_frota) || _frota.contains(f.nome),
                );
              } catch (e3) {
                // Se não encontrou, usar a primeira se houver
                if (_frotasList.isNotEmpty) {
                  frotaEncontrada = _frotasList.first;
                }
              }
            }
          }

          _selectedFrota = frotaEncontrada;
          if (_selectedFrota != null) {
            _frota = '${_selectedFrota!.nome} - ${_selectedFrota!.placa}';
          }
        } catch (e) {
          print('⚠️ Frota não encontrada: $_frota');
          _selectedFrota = null;
        }
      }

      print(
        '🚗 Frotas filtradas carregadas: ${frotasFiltradas.length} de ${todasFrotas.length}',
      );
    } catch (e) {
      print('❌ Erro ao carregar frotas: $e');
      setState(() {
        _frotasList = [];
      });
    }
  }

  Future<void> _abrirChatTarefa() async {
    if (widget.task == null) return;

    try {
      // Buscar ou criar grupo de chat para a tarefa
      GrupoChat? grupoChat;

      // Primeiro, tentar obter grupo existente
      grupoChat = await _chatService.obterGrupoPorTarefaId(widget.task!.id);

      // Se não existir, criar um novo grupo
      if (grupoChat == null) {
        // Obter ou criar comunidade baseada na divisão e segmento da tarefa
        if (widget.task!.divisaoId != null && widget.task!.segmentoId != null) {
          final divisaoNome = widget.task!.divisao.isNotEmpty
              ? widget.task!.divisao
              : 'Divisão';
          final segmentoNome = widget.task!.segmento.isNotEmpty
              ? widget.task!.segmento
              : 'Segmento';

          final comunidade = await _chatService.criarOuObterComunidade(
            widget.task!.regionalId ?? '',
            widget.task!.regional,
            widget.task!.divisaoId!,
            divisaoNome,
            widget.task!.segmentoId!,
            segmentoNome,
          );

          if (comunidade.id != null) {
            grupoChat = await _chatService.criarOuObterGrupo(
              widget.task!.id,
              widget.task!.tarefa,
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
      print('Erro ao abrir chat da tarefa: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir chat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        theme.brightness == Brightness.light &&
        colors.primary != ThemeService.axiaBlue &&
        colors.background != ThemeService.axiaOffWhite;
  }

  Offset _clampDragOffset(
    Offset raw, {
    required Size screenSize,
    required double availableHeight,
    required double dialogWidth,
    required double dialogMaxHeight,
    required EdgeInsets insetPadding,
  }) {
    final effectiveWidth = math.min(
      dialogWidth,
      math.max(0.0, screenSize.width - insetPadding.horizontal),
    );
    final effectiveHeight = math.min(
      dialogMaxHeight,
      math.max(0.0, availableHeight - insetPadding.vertical),
    );
    final maxDx = math.max(0.0, (screenSize.width - effectiveWidth) / 2.0);
    final maxDy = math.max(0.0, (availableHeight - effectiveHeight) / 2.0);
    return Offset(
      raw.dx.clamp(-maxDx, maxDx).toDouble(),
      raw.dy.clamp(-maxDy, maxDy).toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = _isClaroTheme(context);
    final tabAccent = isDark ? colors.info : colors.primary;
    final primaryBtnBg =
        isDark ? const Color(0xFF1D4ED8) : SapTableStyle.headerNavy(context);
    final pendencia = _showValidation ? _firstPendingField : null;
    final isSubtask = widget.parentTaskId != null;
    final title = widget.task == null
        ? (isSubtask ? 'Criar Subtarefa' : 'Criar Tarefa')
        : 'Editar Tarefa';
    final mediaQuery = MediaQuery.of(context);
    final screenSize = mediaQuery.size;
    final viewInsets = mediaQuery.viewInsets;
    final textScale = mediaQuery.textScaler.scale(1.0);
    final effectiveTextScale = math.max(1.0, textScale);
    final availableHeight = math.max(0.0, screenSize.height - viewInsets.bottom);
    final isKeyboardOpen = isClaro && viewInsets.bottom > 0;
    final isMobile = Responsive.isMobile(context);
    final dialogWidth = isMobile
        ? double.infinity
        : math.min(widget.maxDesktopWidth ?? 1000.0, screenSize.width * 0.94);
    final isCompactHeight = (isClaro ? availableHeight : screenSize.height) < 820;
    final basicOuterPadding = EdgeInsets.symmetric(
      horizontal: isMobile ? 16 : 20,
      vertical: isCompactHeight ? 14 : 18,
    );
    final basicCardPadding = EdgeInsets.symmetric(
      horizontal: 16,
      vertical: isCompactHeight ? 12 : 14,
    );
    final basicSectionGap = isCompactHeight ? 10.0 : 12.0;
    final dialogInsetPadding = isClaro
        ? EdgeInsets.symmetric(
            horizontal: isMobile ? spacing.sm : spacing.xxl,
            vertical: (isMobile || isKeyboardOpen) ? spacing.md : spacing.xxl,
          )
        : const EdgeInsets.symmetric(horizontal: 40.0, vertical: 24.0);
    final dialogMaxHeight = isClaro
        ? availableHeight * (isKeyboardOpen ? 0.96 : 0.92)
        : screenSize.height * 0.92;
    Offset clampDrag(Offset offset) => _clampDragOffset(
          offset,
          screenSize: screenSize,
          availableHeight: availableHeight,
          dialogWidth: dialogWidth,
          dialogMaxHeight: dialogMaxHeight,
          insetPadding: dialogInsetPadding,
        );
    final effectiveDragOffset = isMobile ? Offset.zero : clampDrag(_dragOffset);

    return Dialog(
      insetPadding: dialogInsetPadding,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Transform.translate(
        offset: effectiveDragOffset,
        child: Container(
          width: dialogWidth,
          constraints: BoxConstraints(
            maxHeight: dialogMaxHeight,
            maxWidth: (isClaro && isMobile)
                ? screenSize.width
                : screenSize.width * 0.95,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: isDark ? Border.all(color: colors.borderDefault) : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, dialogConstraints) {
              final localWidth = dialogConstraints.maxWidth.isFinite
                  ? dialogConstraints.maxWidth
                  : (dialogWidth.isFinite ? dialogWidth : screenSize.width);
              final isNarrowDialog = localWidth < Responsive.mobileBreakpoint;
              final isWideForm = isClaro
                  ? (!isNarrowDialog && localWidth >= 680)
                  : (!isMobile && dialogWidth >= 680);
              final tabCount = _isUserRoot ? 8 : 7;
              final minFillStripWidth =
                  math.max(820.0, tabCount * 116.0) * effectiveTextScale;
              final useScrollableTabs = isClaro
                  ? (isNarrowDialog || localWidth < minFillStripWidth)
                  : (isMobile || dialogWidth < 820);
              final tabFontSize = isClaro
                  ? (isNarrowDialog ? 12.0 : (localWidth < 900 ? 13.0 : 14.0))
                  : (isMobile ? 12.0 : (dialogWidth < 900 ? 13.0 : 14.0));
              final double? tabHeight = isClaro
                  ? math.max(
                      72.0,
                      (20.0 + 6.0 + tabFontSize * effectiveTextScale * 1.45 + 12.0)
                          .ceilToDouble(),
                    )
                  : null;
              final isWideSapTab = isClaro
                  ? (!isNarrowDialog && localWidth >= 900)
                  : Responsive.isDesktop(context);
              final compactFooter = isClaro &&
                  (isNarrowDialog || isKeyboardOpen || effectiveTextScale >= 1.3);
              final footerHorizontalPadding = isClaro
                  ? (isNarrowDialog ? spacing.lg : spacing.xxl)
                  : 24.0;
              final footerVerticalPadding = isClaro
                  ? ((isKeyboardOpen || (isNarrowDialog && effectiveTextScale >= 1.3))
                      ? spacing.md
                      : (isNarrowDialog ? spacing.lg : spacing.xl))
                  : 20.0;
              final cancelHorizontalPadding = isClaro
                  ? (compactFooter ? spacing.lg : spacing.xxl)
                  : 24.0;
              final primaryHorizontalPadding = isClaro
                  ? (compactFooter ? spacing.xl : spacing.xxxl)
                  : 32.0;

              return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header navy corporativo e suporte a arrasto (drag) no desktop/web
              GestureDetector(
                onPanUpdate: isMobile
                    ? null
                    : (details) {
                        setState(() {
                          _dragOffset = clampDrag(clampDrag(_dragOffset) + details.delta);
                        });
                      },
                child: MouseRegion(
                  cursor: isMobile ? SystemMouseCursors.basic : SystemMouseCursors.move,
                  child: Container(
                    padding: isClaro && isNarrowDialog
                        ? EdgeInsets.symmetric(
                            horizontal: spacing.lg,
                            vertical: (isKeyboardOpen || effectiveTextScale >= 1.3)
                                ? spacing.md
                                : spacing.lg,
                          )
                        : const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    decoration: BoxDecoration(
                      color: SapTableStyle.headerNavy(context),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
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
                            Icons.task_alt,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isClaro && isNarrowDialog ? 18 : 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        // Botão de chat (apenas para tarefas existentes)
                        if (widget.task != null)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.chat,
                                color: Colors.white,
                                size: 20,
                              ),
                              tooltip: 'Abrir chat da tarefa',
                              onPressed: () => _abrirChatTarefa(),
                            ),
                          ),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 20,
                            ),
                            tooltip: isClaro ? 'Fechar' : null,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // Tabs modernas
            Container(
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderDefault, width: 1),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                labelColor: tabAccent,
                unselectedLabelColor: colors.textSecondary,
                indicatorColor: tabAccent,
                indicatorWeight: 3,
                indicatorSize: TabBarIndicatorSize.tab,
                isScrollable: useScrollableTabs,
                labelPadding: EdgeInsets.symmetric(
                  horizontal: isClaro
                      ? (isNarrowDialog || useScrollableTabs
                            ? spacing.md
                            : 10.0)
                      : (isMobile ? 12.0 : 10.0),
                ),
                labelStyle: TextStyle(
                  fontSize: tabFontSize,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: tabFontSize,
                  fontWeight: FontWeight.w500,
                ),
                tabAlignment: useScrollableTabs
                    ? TabAlignment.start
                    : TabAlignment.fill, // Fill em janelas largas
                tabs: [
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.info_outline, size: 20),
                    text: 'Básicas',
                  ),
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.people_outline, size: 20),
                    text: 'Respons.',
                  ),
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.car_rental, size: 20),
                    text: 'Frota',
                  ),
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.calendar_today, size: 20),
                    text: 'Datas',
                  ),
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.note_outlined, size: 20),
                    text: 'Obs.',
                  ),
                  Tab(
                    height: tabHeight,
                    icon: const Icon(Icons.attach_file, size: 20),
                    text: 'Anexos',
                  ),
                  // Aba PEX/APR apenas para usuários root
                  if (_isUserRoot)
                    Tab(
                      height: tabHeight,
                      icon: const Icon(Icons.description, size: 20),
                      text: 'PEX/APR',
                    ),
                  _buildSAPGroupTab(
                    context,
                    useClaroLayout: isClaro,
                    isWideTab: isWideSapTab,
                    isScrollable: useScrollableTabs,
                    tabFontSize: isClaro
                        ? (isWideSapTab ? 13.0 : 12.0)
                        : (isWideSapTab ? 13.0 : 11.0),
                    tabHeight: tabHeight,
                  ),
                ],
              ),
            ),
            // Form com Tabs
            Flexible(
              child: Form(
                key: _formKey,
                // `AutovalidateMode.always` no Form agenda callbacks por campo
                // que acessam estado ja descartado quando o TabBarView desmonta
                // a aba (assercao "RestorableStringN used after being disposed").
                // Por isso a validacao e disparada explicitamente em `_save` e,
                // depois disso, so revalida campos com erro quando o usuario edita.
                autovalidateMode: _showValidation
                    ? AutovalidateMode.onUserInteractionIfError
                    : AutovalidateMode.disabled,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Aba 1: Informações Básicas
                    SingleChildScrollView(
                      controller: _getScrollController(0),
                      padding: basicOuterPadding,
                      child: _isLoading
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Card: Status, Regional, Divisão
                                Container(
                                  padding: basicCardPadding,
                                  decoration: _tfSectionCardDecoration(context),
                                  child: Responsive.isMobile(context)
                                      ? Column(
                                          children: [
                                            _buildStatusDropdown(),
                                            const SizedBox(height: 10),
                                            _buildRegionalDropdown(),
                                            const SizedBox(height: 10),
                                            _buildDivisaoDropdown(),
                                          ],
                                        )
                                      : Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              flex: 1,
                                              child: _buildStatusDropdown(),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              flex: 1,
                                              child: _buildRegionalDropdown(),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              flex: 1,
                                              child: _buildDivisaoDropdown(),
                                            ),
                                          ],
                                        ),
                                ),
                                SizedBox(height: basicSectionGap),
                                // Card: Segmento e Tipo
                                Container(
                                  padding: basicCardPadding,
                                  decoration: _tfSectionCardDecoration(context),
                                  child: Column(
                                    children: [
                                      if (isWideForm)
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: _buildSegmentoDropdown(),
                                            ),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child:
                                                  _buildTipoAtividadeDropdown(),
                                            ),
                                          ],
                                        )
                                      else ...[
                                        _buildSegmentoDropdown(),
                                        const SizedBox(height: 10),
                                        _buildTipoAtividadeDropdown(),
                                      ],
                                      const SizedBox(height: 10),
                                      _buildPrecisaSISwitch(),
                                    ],
                                  ),
                                ),
                                SizedBox(height: basicSectionGap),
                                // Card: Locais
                                Container(
                                  key: _locaisField,
                                  padding: basicCardPadding,
                                  decoration: _tfSectionCardDecoration(context),
                                  child: _buildLocalDropdown(),
                                ),
                                SizedBox(height: basicSectionGap),
                                // Card: Tarefa
                                Container(
                                  key: _tarefaField,
                                  padding: basicCardPadding,
                                  decoration: _tfSectionCardDecoration(context),
                                  child: _buildTextField(
                                    'Tarefa',
                                    _tarefa,
                                    (value) => _tarefa = value,
                                    maxLines: isCompactHeight ? 2 : 3,
                                    controller: _tarefaController,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TaskApoioFormSection(
                                  controller: _apoioFormController,
                                  taskId: widget.task?.id,
                                  rascunhosLocais: _rascunhosApoios,
                                  onSolicitarApoio: _abrirDialogSolicitarApoio,
                                  onEditarRascunho: (r) =>
                                      _abrirDialogSolicitarApoio(edicao: r),
                                  onRemoverRascunho: (r) => setState(
                                    () => _rascunhosApoios
                                        .removeWhere((e) => e.id == r.id),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    // Aba 2: Responsáveis
                    SingleChildScrollView(
                      controller: _getScrollController(1),
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _tfSectionCardDecoration(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            KeyedSubtree(
                              key: _equipeField,
                              child: _buildExecutorEquipeDropdown(),
                            ),
                            const SizedBox(height: 16),
                            _buildCoordenadorDropdown(),
                          ],
                        ),
                      ),
                    ),
                    // Aba 3: Frota
                    SingleChildScrollView(
                      controller: _getScrollController(2),
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _tfSectionCardDecoration(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [_buildFrotasSection()],
                        ),
                      ),
                    ),
                    // Aba 4: Datas e Horas (Períodos de Execução)
                    SingleChildScrollView(
                      controller: _getScrollController(3),
                      padding: EdgeInsets.all(
                        isClaro && isNarrowDialog ? spacing.lg : 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: EdgeInsets.all(
                              isClaro && isNarrowDialog ? spacing.md : 16,
                            ),
                            decoration: _tfSectionCardDecoration(context),
                            child: _buildPeriodosSection(),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: EdgeInsets.all(
                              isClaro && isNarrowDialog ? spacing.md : 16,
                            ),
                            decoration: _tfSectionCardDecoration(context),
                            child: Column(
                              children: [
                                if (isClaro && !isWideForm) ...[
                                  _buildNumberField(
                                    'Horas Previstas',
                                    _horasPrevistas,
                                    (value) => _horasPrevistas = value,
                                  ),
                                  SizedBox(height: spacing.md),
                                  _buildNumberField(
                                    'Horas Executadas',
                                    _horasExecutadas,
                                    (value) => _horasExecutadas = value,
                                  ),
                                ] else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildNumberField(
                                          'Horas Previstas',
                                          _horasPrevistas,
                                          (value) => _horasPrevistas = value,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: _buildNumberField(
                                          'Horas Executadas',
                                          _horasExecutadas,
                                          (value) => _horasExecutadas = value,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Aba 5: Observações
                    SingleChildScrollView(
                      controller: _getScrollController(4),
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: _tfSectionCardDecoration(context),
                        child: _buildTextField(
                          'Observações',
                          _observacoes ?? '',
                          (value) => _observacoes = value,
                          maxLines: 10,
                          controller: _observacoesController,
                        ),
                      ),
                    ),
                    // Aba 6: Anexos (apenas para tarefas existentes)
                    widget.task != null
                        ? SingleChildScrollView(
                            controller: _getScrollController(5),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnexosSection(
                                  taskId: widget.task!.id,
                                  isEditing: true,
                                ),
                              ],
                            ),
                          )
                        : SingleChildScrollView(
                            controller: _getScrollController(5),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceSecondary,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: colors.borderDefault,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        size: 48,
                                        color: colors.textMuted,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        'Salve a tarefa primeiro',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Após criar a tarefa, você poderá adicionar anexos (imagens, vídeos e documentos).',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                    // Aba 6 ou 7: PEX/APR/CRC (apenas para tarefas existentes E usuários root)
                    if (_isUserRoot)
                      widget.task != null
                          ? SingleChildScrollView(
                              controller: _getScrollController(6),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [PEXAPRCRCView(task: widget.task!)],
                              ),
                            )
                          : SingleChildScrollView(
                              controller: _getScrollController(6),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSecondary,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: colors.borderDefault,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.description,
                                          size: 64,
                                          color: colors.textMuted,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'Documentos PEX, APR e CRC podem ser criados após salvar a tarefa',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    // Aba 7: Grupo SAP
                    _buildSAPGroupContent(),
                  ],
                ),
              ),
            ),
            if (!_initialValuesReady || pendencia != null)
              Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  color: pendencia != null
                      ? colors.dangerBackground
                      : colors.surfaceSecondary,
                  padding: EdgeInsets.symmetric(
                    horizontal: footerHorizontalPadding,
                    vertical: spacing.sm,
                  ),
                  child: Text(
                    !_initialValuesReady
                        ? 'Preparando o formulário…'
                        : pendencia?.tab == 1
                            ? 'Confira a seleção de equipe em Responsáveis.'
                            : 'Confira os campos destacados em Básicas.',
                    style: (Theme.of(context).textTheme.bodySmall ??
                            const TextStyle())
                        .copyWith(color: colors.textPrimary),
                  ),
                ),
              ),
            // Footer moderno
            Container(
              width: isClaro ? double.infinity : null,
              padding: EdgeInsets.symmetric(
                horizontal: footerHorizontalPadding,
                vertical: footerVerticalPadding,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  top: BorderSide(color: colors.borderDefault, width: 1),
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: isClaro
                  ? Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: spacing.md,
                      runSpacing: spacing.sm,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.textSecondary,
                            minimumSize: const Size(0, 44),
                            padding: EdgeInsets.symmetric(
                              horizontal: cancelHorizontalPadding,
                              vertical: spacing.md,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _initialValuesReady ? _save : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBtnBg,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 44),
                            padding: EdgeInsets.symmetric(
                              horizontal: primaryHorizontalPadding,
                              vertical: spacing.md,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 2,
                            shadowColor: primaryBtnBg.withValues(alpha: 0.3),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                widget.task == null
                                    ? Icons.add_circle_outline
                                    : Icons.save_outlined,
                                size: 18,
                              ),
                              SizedBox(width: spacing.sm),
                              Flexible(
                                child: Text(
                                  widget.task == null ? 'Criar' : 'Salvar',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.textSecondary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _initialValuesReady ? _save : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBtnBg,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 2,
                            shadowColor: primaryBtnBg.withValues(alpha: 0.3),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                widget.task == null
                                    ? Icons.add_circle_outline
                                    : Icons.save_outlined,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.task == null ? 'Criar' : 'Salvar',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
            },
          ),
      ),
      ),
    );
  }

  Status? get _statusNoFormulario =>
      _statusList.where((s) => s.id == _selectedStatus?.id).firstOrNull;

  Regional? get _regionalNoFormulario =>
      _regionaisList.where((r) => r.id == _selectedRegional?.id).firstOrNull;

  Divisao? get _divisaoNoFormulario =>
      _divisoesList.where((d) => d.id == _selectedDivisao?.id).firstOrNull;

  Segmento? get _segmentoNoFormulario =>
      _segmentosList.where((s) => s.id == _selectedSegmento?.id).firstOrNull;

  TipoAtividade? get _tipoNoFormulario =>
      _tiposAtividadeList.where((t) => t.codigo == _tipo).firstOrNull;

  Equipe? get _equipeNoFormulario =>
      _equipesList.where((e) => e.id == _selectedEquipe?.id).firstOrNull;

  String? get _modoResponsavel {
    if (_tipoExecutorEquipe != null) return _tipoExecutorEquipe;
    if (_selectedEquipe != null || _usarEquipe || _selectedEquipeIds.isNotEmpty) {
      return 'equipe';
    }
    if (_executor.isNotEmpty || _selectedExecutorIds.isNotEmpty) return 'executor';
    return null;
  }

  bool get _equipePendente =>
      _modoResponsavel == 'equipe' &&
      _equipesList.isNotEmpty &&
      _equipeNoFormulario == null;

  ({int tab, GlobalKey field})? get _firstPendingField {
    if (_statusNoFormulario == null) return (tab: 0, field: _statusField);
    if (_regionalNoFormulario == null) return (tab: 0, field: _regionalField);
    if (_divisaoNoFormulario == null) return (tab: 0, field: _divisaoField);
    if (_segmentoNoFormulario == null) return (tab: 0, field: _segmentoField);
    if (_tipoNoFormulario == null) return (tab: 0, field: _tipoField);
    if (_selectedLocalIds.isEmpty) return (tab: 0, field: _locaisField);
    if (_tarefa.trim().isEmpty) return (tab: 0, field: _tarefaField);
    if (_equipePendente) return (tab: 1, field: _equipeField);
    return null;
  }

  Widget _buildStatusDropdown() {
    return DropdownSearch<Status>(
      key: _statusField,
      popupProps: PopupProps.menu(
        showSearchBox: true,
        searchFieldProps: TextFieldProps(
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Digite para buscar status...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
          ),
        ),
        menuProps: const MenuProps(elevation: 4),
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.of(context).size.height * 0.6, // 60% da altura da tela
          minHeight: 200,
        ),
      ),
      items: (String filter, LoadProps? loadProps) async {
        return List<Status>.from(_statusList);
      },
      selectedItem: _statusNoFormulario,
      onChanged: (Status? value) {
        setState(() {
          _selectedStatus = value;
          if (value != null) {
            _status = value.codigo;
            _statusId = value.id;
          }
        });
      },
      itemAsString: (Status status) => status.status,
      compareFn: (Status item1, Status item2) {
        return item1.id == item2.id;
      },
      filterFn: (Status item, String filter) {
        if (filter.isEmpty || filter.trim().isEmpty) {
          return true;
        }
        final lowerFilter = filter.toLowerCase().trim();
        final displayText = item.status.toLowerCase();
        return displayText.contains(lowerFilter);
      },
      validator: (Status? value) {
        if (value == null) {
          return 'Selecione um status';
        }
        return null;
      },
      dropdownBuilder: (context, Status? selectedItem) {
        final colors = context.tfColors;
        final baseTextStyle =
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
        if (selectedItem == null) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Text(
            'Selecionar status...',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: baseTextStyle.copyWith(
              fontSize: 14,
              color: isDark ? colors.textMuted : TFPrimitiveColors.slate500,
            ),
          );
        }
        return Row(
          children: [
            // Bolinha colorida
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: selectedItem.color,
                shape: BoxShape.circle,
                border: Border.all(color: colors.borderDefault, width: 0.5),
              ),
            ),
            const SizedBox(width: 10),
            // Texto do status
            Expanded(
              child: Text(
                selectedItem.status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: baseTextStyle.copyWith(
                  fontSize: 14,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        );
      },
      decoratorProps: DropDownDecoratorProps(
        baseStyle: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
            .copyWith(fontSize: 14, color: context.tfColors.textPrimary),
        decoration: _tfInputDecoration(
          label: 'Status *',
          suffixIcon: Icon(
            Icons.arrow_drop_down,
            color: context.tfColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildRegionalDropdown() {
    return _buildSearchableDropdown<Regional>(
      label: 'Regional',
      key: _regionalField,
      value: _regionalNoFormulario,
      items: _regionaisList,
      getDisplayText: (regional) => regional.regional,
      onChanged: (Regional? value) {
        setState(() {
          _selectedRegional = value;
          if (value != null) {
            _regional = value.regional;
            _regionalId = value.id;
          } else {
            _regionalId = null;
          }
          // Recarregar executores, equipes e frotas quando regional mudar
          _loadExecutoresEquipesFiltrados();
          _loadFrotasFiltradas();
        });
      },
      validator: (value) {
        if (value == null) {
          return 'Selecione uma regional';
        }
        return null;
      },
      hintText: 'Digite para buscar regional...',
      isRequired: true,
    );
  }

  Widget _buildDivisaoDropdown() {
    return _buildSearchableDropdown<Divisao>(
      label: 'Divisão',
      key: _divisaoField,
      value: _divisaoNoFormulario,
      items: _divisoesList,
      getDisplayText: (divisao) => divisao.divisao,
      onChanged: (Divisao? value) async {
        setState(() {
          _selectedDivisao = value;
          if (value != null) {
            _divisao = value.divisao;
            _divisaoId = value.id;
            // Limpar segmento selecionado quando divisão mudar
            _selectedSegmento = null;
            _segmentoId = null;
          } else {
            _divisaoId = null;
            _selectedSegmento = null;
            _segmentoId = null;
          }
        });
        // Recarregar segmentos filtrados pela divisão
        await _loadSegmentosPorDivisao();
        // Recarregar tipos de atividade, executores, equipes e frotas
        _loadTiposAtividade();
        _loadExecutoresEquipesFiltrados();
        _loadFrotasFiltradas();
      },
      validator: (value) {
        if (value == null) {
          return 'Selecione uma divisão';
        }
        return null;
      },
    );
  }

  Widget _buildLocalDropdown() {
    // Garantir que sempre há pelo menos um dropdown
    if (_locaisSelecionados.isEmpty) {
      _locaisSelecionados = <Local?>[null];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Locais *',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            // Botão para adicionar mais dropdowns
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  print('🔵 DEBUG: Botão adicionar local pressionado');
                  print(
                    '🔵 DEBUG: _locaisSelecionados antes: ${_locaisSelecionados.length} itens',
                  );
                  print(
                    '🔵 DEBUG: _selectedLocalIds antes: ${_selectedLocalIds.length} itens',
                  );
                  print('🔵 DEBUG: Conteúdo antes: $_locaisSelecionados');
                  setState(() {
                    // Adicionar um novo dropdown vazio
                    print('🔵 DEBUG: Adicionando novo dropdown vazio');
                    _locaisSelecionados.add(null as Local?);
                    print(
                      '🔵 DEBUG: _locaisSelecionados depois: ${_locaisSelecionados.length} itens',
                    );
                    print('🔵 DEBUG: Conteúdo depois: $_locaisSelecionados');
                  });
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: const Icon(
                    Icons.add_circle,
                    size: 24,
                    color: Colors.blue,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_showValidation && _selectedLocalIds.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _localRequiredMessage,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? context.tfColors.textPrimary
                    : TFPrimitiveColors.red700,
                fontSize: 12,
              ),
            ),
          ),
        // Lista de dropdowns lado a lado
        Builder(
          builder: (context) {
            print(
              '🔵 DEBUG: Wrap builder - _locaisSelecionados.length = ${_locaisSelecionados.length}',
            );
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_locaisSelecionados.length, (index) {
                print('🔵 DEBUG: Gerando dropdown para índice $index');
                return _buildSingleLocalDropdown(index);
              }),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSingleLocalDropdown(int index) {
    print('🔵 DEBUG: _buildSingleLocalDropdown chamado para índice $index');
    print(
      '🔵 DEBUG: _locaisSelecionados.length = ${_locaisSelecionados.length}',
    );

    // Verificar se o índice é válido
    if (index >= _locaisSelecionados.length) {
      print('⚠️ DEBUG: Índice $index inválido! Retornando SizedBox.shrink()');
      return const SizedBox.shrink();
    }

    final localSelecionado = _locaisSelecionados[index];
    print(
      '🔵 DEBUG: localSelecionado[$index] = ${localSelecionado?.local ?? "null"}',
    );

    // Filtrar locais disponíveis (todos os locais menos os já selecionados em outros dropdowns)
    // IMPORTANTE: Sempre incluir o local selecionado neste dropdown específico
    final localSelecionadoId = localSelecionado?.id;

    // Criar lista de IDs já selecionados em OUTROS dropdowns (não este)
    final outrosLocalIds = <String>{};
    for (int i = 0; i < _locaisSelecionados.length; i++) {
      if (i != index && _locaisSelecionados[i] != null) {
        outrosLocalIds.add(_locaisSelecionados[i]!.id);
      }
    }

    final locaisDisponiveis = _locaisList.where((local) {
      // Sempre incluir o local selecionado neste dropdown específico
      if (localSelecionadoId != null && local.id == localSelecionadoId) {
        return true;
      }
      // Excluir apenas locais selecionados em OUTROS dropdowns
      return !outrosLocalIds.contains(local.id);
    }).toList();

    // Verificar se o valor selecionado está na lista de disponíveis
    // Se não estiver, usar null para evitar erro de assertion
    Local? valorValido;
    if (localSelecionado != null && localSelecionadoId != null) {
      try {
        valorValido = locaisDisponiveis.firstWhere(
          (l) => l.id == localSelecionadoId,
        );
        print(
          '✅ DEBUG: Local encontrado na lista de disponíveis: ${valorValido.local}',
        );
      } catch (e) {
        print(
          '⚠️ DEBUG: Local não encontrado na lista de disponíveis: ${localSelecionado.local}',
        );
        // Se não encontrou, verificar se o local ainda existe na lista completa
        try {
          _locaisList.firstWhere((l) => l.id == localSelecionadoId);
          print(
            '✅ DEBUG: Local existe na lista completa, mas não está disponível',
          );
          // Se existe na lista completa mas não está disponível, usar null
          valorValido = null;
          // Limpar a seleção inválida de forma assíncrona para evitar problemas de estado
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _locaisSelecionados[index] = null;
                _selectedLocalIds.remove(localSelecionadoId);
              });
            }
          });
        } catch (e2) {
          print('❌ DEBUG: Local não existe mais na lista completa');
          // Local não existe mais, limpar seleção
          valorValido = null;
          // Limpar de forma assíncrona
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _locaisSelecionados[index] = null;
                _selectedLocalIds.remove(localSelecionadoId);
              });
            }
          });
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: Responsive.isMobile(context) ? double.infinity : 450,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSearchableDropdown<Local>(
                label: 'Local ${index + 1}',
                value: valorValido,
                items: locaisDisponiveis,
                getDisplayText: (local) =>
                    local.descricao != null && local.descricao!.isNotEmpty
                    ? '${local.local} - ${local.descricao}'
                    : local.local,
                onChanged: (Local? value) {
                  print('🔵 DEBUG: onChanged chamado para índice $index');
                  print(
                    '🔵 DEBUG: Valor selecionado: ${value?.local ?? "null"}',
                  );
                  print(
                    '🔵 DEBUG: _locaisSelecionados.length antes: ${_locaisSelecionados.length}',
                  );

                  if (!mounted) {
                    print('⚠️ DEBUG: Widget não está montado, retornando');
                    return;
                  }

                  setState(() {
                    // Remover o local anterior da lista de selecionados se existir
                    final localAnterior = _locaisSelecionados[index];
                    print(
                      '🔵 DEBUG: Local anterior: ${localAnterior?.local ?? "null"}',
                    );

                    if (localAnterior != null) {
                      print(
                        '🔵 DEBUG: Removendo ${localAnterior.id} de _selectedLocalIds',
                      );
                      _selectedLocalIds.remove(localAnterior.id);
                    }

                    // Adicionar o novo local se não for null
                    if (value != null) {
                      print(
                        '🔵 DEBUG: Adicionando ${value.id} a _selectedLocalIds',
                      );
                      _selectedLocalIds.add(value.id);

                      // Atualizar a lista garantindo o tipo correto
                      if (index < _locaisSelecionados.length) {
                        print(
                          '🔵 DEBUG: Atualizando _locaisSelecionados[$index] = ${value.local}',
                        );
                        _locaisSelecionados[index] = value;
                      } else {
                        print(
                          '⚠️ DEBUG: Índice $index fora dos limites! Adicionando ao final',
                        );
                        _locaisSelecionados.add(value);
                      }
                    } else {
                      print('🔵 DEBUG: Valor é null, limpando seleção');
                      // Atualizar para null garantindo o tipo correto
                      if (index < _locaisSelecionados.length) {
                        _locaisSelecionados[index] = null as Local?;
                      } else {
                        print(
                          '⚠️ DEBUG: Índice $index fora dos limites ao limpar!',
                        );
                        _locaisSelecionados.add(null as Local?);
                      }
                    }

                    print(
                      '🔵 DEBUG: _locaisSelecionados.length depois: ${_locaisSelecionados.length}',
                    );
                    print(
                      '🔵 DEBUG: _selectedLocalIds.length depois: ${_selectedLocalIds.length}',
                    );

                    // Atualizar exibição
                    if (_selectedLocalIds.isNotEmpty) {
                      final selectedLocais = _locaisList
                          .where((l) => _selectedLocalIds.contains(l.id))
                          .toList();
                      _local = selectedLocais.map((l) => l.local).join(', ');
                      _localId = _selectedLocalIds.first;
                    } else {
                      _local = '';
                      _localId = null;
                    }
                  });
                },
                hintText: 'Digite para buscar local...',
                compareFn: (Local item1, Local item2) {
                  return item1.id == item2.id;
                },
              ),
            ),
            // Botão para remover este dropdown (se houver mais de um)
            if (_locaisSelecionados.length > 1)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 8),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (!mounted) return;
                      setState(() {
                        // Remover o local da lista de selecionados se existir
                        final localParaRemover = _locaisSelecionados[index];
                        if (localParaRemover != null) {
                          _selectedLocalIds.remove(localParaRemover.id);
                        }

                        // Remover o dropdown
                        _locaisSelecionados.removeAt(index);

                        // Garantir que sempre há pelo menos um dropdown
                        if (_locaisSelecionados.isEmpty) {
                          _locaisSelecionados = <Local?>[null];
                        }

                        // Atualizar exibição
                        if (_selectedLocalIds.isNotEmpty) {
                          final selectedLocais = _locaisList
                              .where((l) => _selectedLocalIds.contains(l.id))
                              .toList();
                          _local = selectedLocais
                              .map((l) => l.local)
                              .join(', ');
                          _localId = _selectedLocalIds.first;
                        } else {
                          _local = '';
                          _localId = null;
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      child: const Icon(
                        Icons.remove_circle,
                        color: Colors.red,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadSegmentosPorDivisao() async {
    if (_selectedDivisao == null || _selectedDivisao!.id.isEmpty) {
      setState(() {
        _segmentosList = [];
        _selectedSegmento = null;
        _segmentoId = null;
      });
      return;
    }

    try {
      final segmentos = await _segmentoService.getSegmentosPorDivisao(
        _selectedDivisao!.id,
      );

      // Filtrar segmentos pelo perfil do usuário (se não for root e tiver segmentos configurados)
      List<Segmento> segmentosFiltrados = segmentos;
      if (_usuarioAtual != null &&
          !_usuarioAtual!.isRoot &&
          _segmentoIdsPerfil.isNotEmpty) {
        segmentosFiltrados = segmentos
            .where((s) => _segmentoIdsPerfil.contains(s.id))
            .toList();
        print(
          '🔒 Segmentos filtrados pelo perfil: ${segmentosFiltrados.length} de ${segmentos.length}',
        );
      }

      setState(() {
        _segmentosList = segmentosFiltrados;

        // Se houver um segmentoId da tarefa e ele estiver na lista, selecioná-lo
        if (widget.task != null &&
            widget.task!.segmentoId != null &&
            widget.task!.segmentoId!.isNotEmpty) {
          try {
            final segmentoDaTarefa = segmentosFiltrados.firstWhere(
              (s) => s.id == widget.task!.segmentoId,
            );
            _selectedSegmento = segmentoDaTarefa;
            _segmentoId = segmentoDaTarefa.id;
            print(
              '✅ Segmento da tarefa selecionado: ${segmentoDaTarefa.segmento}',
            );
          } catch (e) {
            print(
              '⚠️ Segmento da tarefa (${widget.task!.segmentoId}) não encontrado na lista',
            );
            // Se o segmento selecionado anteriormente não estiver mais na lista, limpar seleção
            if (_selectedSegmento != null) {
              final aindaExiste = segmentosFiltrados.any(
                (s) => s.id == _selectedSegmento!.id,
              );
              if (!aindaExiste) {
                _selectedSegmento = null;
                _segmentoId = null;
              }
            }
          }
        } else if (widget.task == null && segmentosFiltrados.length == 1) {
          // Se for criar nova tarefa e houver apenas um segmento no perfil, pré-selecionar
          _selectedSegmento = segmentosFiltrados.first;
          _segmentoId = _selectedSegmento!.id;
          print(
            '✅ Segmento único do perfil pré-selecionado: ${_selectedSegmento!.segmento}',
          );
        } else {
          // Se o segmento selecionado anteriormente não estiver mais na lista, limpar seleção
          if (_selectedSegmento != null) {
            final aindaExiste = segmentosFiltrados.any(
              (s) => s.id == _selectedSegmento!.id,
            );
            if (!aindaExiste) {
              _selectedSegmento = null;
              _segmentoId = null;
            }
          }
        }
      });
    } catch (e) {
      print('Erro ao carregar segmentos por divisão: $e');
      setState(() {
        _segmentosList = [];
        _selectedSegmento = null;
        _segmentoId = null;
      });
    }
  }

  Widget _buildSegmentoDropdown() {
    return _buildSearchableDropdown<Segmento>(
      label: 'Segmento',
      key: _segmentoField,
      value: _segmentoNoFormulario,
      items: _segmentosList,
      getDisplayText: (segmento) => segmento.segmento,
      onChanged: (Segmento? value) {
        setState(() {
          _selectedSegmento = value;
          if (value != null) {
            _segmentoId = value.id;
          } else {
            _segmentoId = null;
          }
          // Recarregar tipos de atividade, executores, equipes e frotas quando segmento mudar
          _loadTiposAtividade();
          _loadExecutoresEquipesFiltrados();
          _loadFrotasFiltradas();
        });
      },
      validator: (value) {
        if (value == null) {
          return 'Selecione um segmento';
        }
        return null;
      },
      hintText: 'Digite para buscar segmento...',
      isRequired: true,
    );
  }

  Widget _buildCoordenadorDropdown() {
    // Encontrar o coordenador selecionado na lista
    Executor? coordenadorSelecionado;
    if (_coordenador.isNotEmpty && _coordenadoresList.isNotEmpty) {
      try {
        coordenadorSelecionado = _coordenadoresList.firstWhere(
          (c) => c.nomeCompleto == _coordenador || c.nome == _coordenador,
        );
      } catch (e) {
        coordenadorSelecionado = null;
      }
    }

    return _buildSearchableDropdown<Executor>(
      label: 'Coordenador',
      value: coordenadorSelecionado,
      items: _coordenadoresList,
      getDisplayText: (coordenador) =>
          coordenador.nomeCompleto ?? coordenador.nome,
      onChanged: (Executor? value) {
        setState(() {
          if (value != null) {
            _coordenador =
                value.nome; // Salvar apenas o nome, não o nome completo
          } else {
            _coordenador = '';
          }
        });
      },
      hintText: 'Digite para buscar coordenador...',
    );
  }

  /// Texto exibido no dropdown de frota: nome - placa (- modelo/marca se houver).
  String _frotaDisplayText(Frota frota) {
    final modelo = (frota.marca != null && frota.marca!.trim().isNotEmpty)
        ? ' - ${frota.marca!.trim()}'
        : '';
    return '${frota.nome} - ${frota.placa}$modelo';
  }

  Widget _buildFrotasSection() {
    // Garantir que sempre há pelo menos um dropdown
    if (_frotasSelecionadas.isEmpty) {
      _frotasSelecionadas = <Frota?>[null];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Frotas',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        // Lista de dropdowns lado a lado
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Dropdowns de frotas
            ...List.generate(_frotasSelecionadas.length, (index) {
              return _buildSingleFrotaDropdown(index);
            }),
            // Botão para adicionar mais dropdowns (sempre visível após os dropdowns)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    // Adicionar um novo dropdown vazio
                    _frotasSelecionadas.add(null as Frota?);
                  });
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: const Icon(
                    Icons.add_circle,
                    size: 24,
                    color: Colors.blue,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_frotasList.isEmpty &&
            (_regionalId != null || _divisaoId != null || _segmentoId != null))
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              'Nenhuma frota encontrada. Tente ajustar os filtros (Regional/Divisão/Segmento).',
              style: TextStyle(fontSize: 12, color: Colors.orange[700]),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
      ],
    );
  }

  Widget _buildSingleFrotaDropdown(int index) {
    // Verificar se o índice é válido
    if (index >= _frotasSelecionadas.length) {
      return const SizedBox.shrink();
    }

    final frotaSelecionada = _frotasSelecionadas[index];

    // Filtrar frotas disponíveis (todas as frotas menos as já selecionadas em outros dropdowns)
    // IMPORTANTE: Sempre incluir a frota selecionada neste dropdown específico
    final frotaSelecionadaId = frotaSelecionada?.id;

    // Criar lista de IDs já selecionados em OUTROS dropdowns (não este)
    final outrasFrotaIds = <String>{};
    for (int i = 0; i < _frotasSelecionadas.length; i++) {
      if (i != index && _frotasSelecionadas[i] != null) {
        outrasFrotaIds.add(_frotasSelecionadas[i]!.id);
      }
    }

    final frotasDisponiveis = _frotasList.where((frota) {
      // Sempre incluir a frota selecionada neste dropdown específico
      if (frotaSelecionadaId != null && frota.id == frotaSelecionadaId) {
        return true;
      }
      // Excluir apenas frotas selecionadas em OUTROS dropdowns
      return !outrasFrotaIds.contains(frota.id);
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: Responsive.isMobile(context) ? double.infinity : 450,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSearchableDropdown<Frota>(
                label: 'Frota ${index + 1}',
                value: frotaSelecionada,
                items: frotasDisponiveis,
                getDisplayText: (frota) => _frotaDisplayText(frota),
                onChanged: (Frota? value) {
                  setState(() {
                    final frotaAnterior = _frotasSelecionadas[index];
                    if (frotaAnterior != null) {
                      _selectedFrotaIds.remove(frotaAnterior.id);
                    }

                    _frotasSelecionadas[index] = value;
                    if (value != null) {
                      _selectedFrotaIds.add(value.id);
                      _frota = _frotasList
                          .where((f) => _selectedFrotaIds.contains(f.id))
                          .map((f) => '${f.nome} - ${f.placa}')
                          .join(', ');
                    } else {
                      // Se não há mais frotas selecionadas, limpar _frota
                      if (_selectedFrotaIds.isEmpty) {
                        _frota = '-N/A-';
                      } else {
                        _frota = _frotasList
                            .where((f) => _selectedFrotaIds.contains(f.id))
                            .map((f) => '${f.nome} - ${f.placa}')
                            .join(', ');
                      }
                    }
                    
                    // Filtrar períodos específicos por frota para conter apenas as selecionadas
                    _frotaPeriods = _frotaPeriods
                        .where((fp) => _selectedFrotaIds.contains(fp.frotaId))
                        .toList();
                  });
                },
                hintText: 'Digite para buscar frota...',
                compareFn: (Frota item1, Frota item2) {
                  return item1.id == item2.id;
                },
              ),
            ),
            // Botão para desmarcar frota (deixar sem frota neste slot)
            if (frotaSelecionada != null)
              IconButton(
                icon: Icon(
                  Icons.clear,
                  color: context.tfColors.textSecondary,
                  size: 20,
                ),
                onPressed: () {
                  final idRemovida = frotaSelecionada.id;
                  setState(() {
                    _selectedFrotaIds.remove(idRemovida);
                    _frotasSelecionadas[index] = null;
                    if (_selectedFrotaIds.isEmpty) {
                      _frota = '-N/A-';
                    } else {
                      _frota = _frotasList
                          .where((f) => _selectedFrotaIds.contains(f.id))
                          .map((f) => '${f.nome} - ${f.placa}')
                          .join(', ');
                    }
                    
                    // Filtrar períodos específicos por frota para conter apenas as selecionadas
                    _frotaPeriods = _frotaPeriods
                        .where((fp) => _selectedFrotaIds.contains(fp.frotaId))
                        .toList();
                  });
                },
                tooltip: 'Desmarcar frota (deixar sem frota)',
              ),
            // Botão para remover este dropdown (apenas se houver mais de um)
            if (_frotasSelecionadas.length > 1)
              IconButton(
                icon: const Icon(Icons.remove_circle, color: Colors.red),
                onPressed: () {
                  setState(() {
                    final frotaRemovida = _frotasSelecionadas[index];
                    if (frotaRemovida != null) {
                      _selectedFrotaIds.remove(frotaRemovida.id);
                    }
                    _frotasSelecionadas.removeAt(index);
                    // Atualizar _frota
                    if (_selectedFrotaIds.isEmpty) {
                      _frota = '-N/A-';
                    } else {
                      _frota = _frotasList
                          .where((f) => _selectedFrotaIds.contains(f.id))
                          .map((f) => '${f.nome} - ${f.placa}')
                          .join(', ');
                    }
                    
                    // Filtrar períodos específicos por frota para conter apenas as selecionadas
                    _frotaPeriods = _frotaPeriods
                        .where((fp) => _selectedFrotaIds.contains(fp.frotaId))
                        .toList();
                  });
                },
                tooltip: 'Remover frota',
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrotaDropdown() {
    // Deprecated - manter para compatibilidade
    // Encontrar a frota selecionada na lista
    Frota? frotaSelecionada = _selectedFrota;

    // Se não há frota selecionada mas há texto em _frota, tentar encontrar
    if (frotaSelecionada == null &&
        _frota.isNotEmpty &&
        _frota != '-N/A-' &&
        _frotasList.isNotEmpty) {
      try {
        frotaSelecionada = _frotasList.firstWhere(
          (f) =>
              f.nome == _frota ||
              f.placa == _frota ||
              '${f.nome} - ${f.placa}' == _frota ||
              f.nome.contains(_frota) ||
              _frota.contains(f.nome),
        );
        _selectedFrota = frotaSelecionada;
      } catch (e) {
        frotaSelecionada = null;
      }
    }

    return _buildSearchableDropdown<Frota>(
      label: 'Frota',
      value: frotaSelecionada,
      items: _frotasList,
      getDisplayText: (frota) {
        final tipoVeiculo = frota.tipoVeiculo.replaceAll('_', ' ');
        final emManutencao = frota.emManutencao ? ' (Em Manutenção)' : '';
        return '${frota.nome} - ${frota.placa} - $tipoVeiculo$emManutencao';
      },
      onChanged: (Frota? value) {
        setState(() {
          _selectedFrota = value;
          if (value != null) {
            _frota = '${value.nome} - ${value.placa}';
          } else {
            _frota = '-N/A-';
          }
        });
      },
      hintText: 'Digite para buscar frota...',
    );
  }

  Widget _buildTipoAtividadeDropdown() {
    return _buildSearchableDropdown<TipoAtividade>(
      label: 'Tipo',
      key: _tipoField,
      value: _tipoNoFormulario,
      items: _tiposAtividadeList,
      getDisplayText: (tipo) => '${tipo.codigo} - ${tipo.descricao}',
      onChanged: (TipoAtividade? value) {
        setState(() {
          if (value != null) {
            _tipo = value.codigo;
          }
        });
      },
      validator: (value) {
        if (value == null) {
          return 'Selecione um tipo de atividade';
        }
        return null;
      },
      hintText: 'Digite para buscar tipo...',
      isRequired: true,
    );
  }

  Widget _buildPrecisaSISwitch() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          'Precisa de SI',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: 12),
        Switch(
          value: _precisaSi,
          onChanged: (val) {
            setState(() {
              _precisaSi = val;
            });
          },
        ),
      ],
    );
  }

  /// Decoração padronizada de seção/card para os formulários do TaskFormDialog.
  BoxDecoration _tfSectionCardDecoration(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: colors.borderDefault),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// InputDecoration padronizada (ADD-02B2 + TFDS) compatível com os 3 temas.
  InputDecoration _tfInputDecoration({
    required String label,
    String? hintText,
    Widget? suffixIcon,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final focusColor = isDark ? colors.info : colors.primary;
    final enabledBorderColor = SapTableStyle.enabledBorderColor(context);

    return InputDecoration(
      labelText: label,
      hintText: hintText,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: TextStyle(
        color: colors.textSecondary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: TextStyle(
        color: isDark ? colors.textMuted : TFPrimitiveColors.slate500,
        fontSize: 13,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: enabledBorderColor),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 10,
      ),
      filled: true,
      fillColor: colors.surface,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: enabledBorderColor, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: focusColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.danger, width: 2),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Widget _buildDropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String?> onChanged,
  ) {
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    final baseTextStyle =
        Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final itemStyle = baseTextStyle.copyWith(
      fontSize: 14,
      color: colors.textPrimary,
    );
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: isClaro,
      dropdownColor: colors.surface,
      decoration: _tfInputDecoration(label: label),
      selectedItemBuilder: isClaro
          ? (context) => options
              .map(
                (option) => Text(
                  option,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: itemStyle,
                ),
              )
              .toList()
          : null,
      items: options
          .map(
            (option) => DropdownMenuItem(
              value: option,
              child: Text(
                option,
                maxLines: isClaro ? 1 : null,
                overflow: isClaro ? TextOverflow.ellipsis : null,
                style: itemStyle,
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
      style: itemStyle,
    );
  }

  // Widget genérico de dropdown com busca usando dropdown_search
  Widget _buildSearchableDropdown<T extends Object>({
    Key? key,
    required String label,
    required T? value,
    required List<T> items,
    required String Function(T) getDisplayText,
    required void Function(T?) onChanged,
    String? Function(T?)? validator,
    String? hintText,
    bool isRequired = false,
    bool Function(T, T)? compareFn,
  }) {
    final colors = context.tfColors;
    // Criar uma cópia da lista de itens para evitar problemas de referência
    final itemsList = List<T>.from(items);

    return DropdownSearch<T>(
      key: key,
      popupProps: PopupProps.menu(
        showSearchBox: true,
        searchFieldProps: TextFieldProps(
          autofocus: true,
          style: TextStyle(color: colors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText ?? 'Digite para buscar...',
            hintStyle: TextStyle(color: colors.textMuted),
            filled: true,
            fillColor: colors.surfaceSecondary,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
          ),
        ),
        menuProps: MenuProps(elevation: 4, backgroundColor: colors.surface),
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.of(context).size.height * 0.6, // 60% da altura da tela
          minHeight: 200,
        ),
      ),
      items: (String filter, LoadProps? loadProps) async {
        // Sempre retornar todos os itens - o filterFn vai fazer o filtro
        return List<T>.from(itemsList);
      },
      selectedItem: value,
      onChanged: onChanged,
      itemAsString: getDisplayText,
      compareFn:
          compareFn ??
          (T item1, T item2) {
            // Comparação padrão usando o texto de exibição
            return getDisplayText(item1) == getDisplayText(item2);
          },
      filterFn: (T item, String filter) {
        // Função de filtro que é chamada para cada item
        if (filter.isEmpty || filter.trim().isEmpty) {
          return true; // Mostrar todos quando não há filtro
        }
        final lowerFilter = filter.toLowerCase().trim();
        final displayText = getDisplayText(item).toLowerCase();
        return displayText.contains(lowerFilter);
      },
      validator: validator,
      decoratorProps: DropDownDecoratorProps(
        baseStyle: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
            .copyWith(fontSize: 14, color: colors.textPrimary),
        decoration: _tfInputDecoration(
          label: isRequired ? '$label *' : label,
          hintText: hintText ?? 'Digite para buscar...',
          suffixIcon: Icon(Icons.arrow_drop_down, color: colors.textSecondary),
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    String? value,
    ValueChanged<String> onChanged, {
    int maxLines = 1,
    TextEditingController? controller,
  }) {
    final colors = context.tfColors;
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? (value ?? '') : null,
      decoration: _tfInputDecoration(label: label),
      maxLines: maxLines,
      onChanged: onChanged,
      style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
          .copyWith(fontSize: 14, color: colors.textPrimary),
      validator: label == 'Tarefa'
          ? (value) => value == null || value.trim().isEmpty
              ? 'Campo obrigatório'
              : null
          : null,
    );
  }

  Widget _buildDateRangeField(
    String label,
    DateTime startDate,
    DateTime endDate,
    void Function(DateTime, DateTime) onChanged, {
    void Function(List<DateTimeRange>)? onMultiChanged,
  }) {
    final colors = context.tfColors;
    return InkWell(
      onTap: () async {
        if (onMultiChanged != null) {
          final ranges = await showTFMultiDateRangePicker(
            context: context,
            initialDateRange: DateTimeRange(start: startDate, end: endDate),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
            helpText: 'Selecione os períodos',
          );
          if (ranges != null && ranges.isNotEmpty) {
            onMultiChanged(ranges);
          }
          return;
        }
        final dateRange = await showTFDateRangePicker(
          context: context,
          initialDateRange: DateTimeRange(start: startDate, end: endDate),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          helpText: 'Selecione o período',
        );
        if (dateRange != null) {
          onChanged(dateRange.start, dateRange.end);
        }
      },
      child: InputDecorator(
        decoration: _tfInputDecoration(
          label: label,
          suffixIcon: Icon(Icons.date_range, color: colors.textSecondary),
        ),
        child: Text(
          '${startDate.day}/${startDate.month}/${startDate.year} - ${endDate.day}/${endDate.month}/${endDate.year}',
          style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
              .copyWith(fontSize: 14, color: colors.textPrimary),
        ),
      ),
    );
  }

  Widget _buildDateField(
    String label,
    DateTime value,
    ValueChanged<DateTime> onChanged,
  ) {
    final colors = context.tfColors;
    return InkWell(
      onTap: () async {
        final date = await showTFDataUnicaPicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          helpText: 'Selecione $label',
        );
        if (date != null) onChanged(date);
      },
      child: InputDecorator(
        decoration: _tfInputDecoration(
          label: label,
          suffixIcon: Icon(Icons.calendar_today, color: colors.textSecondary),
        ),
        child: Text(
          '${value.day}/${value.month}/${value.year}',
          style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
              .copyWith(fontSize: 14, color: colors.textPrimary),
        ),
      ),
    );
  }

  Widget _buildNumberField(
    String label,
    double? value,
    ValueChanged<double?> onChanged,
  ) {
    final colors = context.tfColors;
    return TextFormField(
      initialValue: value?.toString() ?? '',
      decoration: _tfInputDecoration(label: label),
      keyboardType: TextInputType.number,
      style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
          .copyWith(fontSize: 14, color: colors.textPrimary),
      onChanged: (value) {
        if (value.isEmpty) {
          onChanged(null);
        } else {
          onChanged(double.tryParse(value));
        }
      },
    );
  }

  /// Aguarda a aba da pendencia ser montada pelo TabBarView (que anima a troca)
  /// e entao valida os campos visiveis e rola ate o primeiro campo pendente.
  void _revelarPendencia(
    ({int tab, GlobalKey field}) pendencia, {
    int tentativa = 0,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tabController.index != pendencia.tab) return;
      final fieldContext = pendencia.field.currentContext;
      if (fieldContext == null || _tabController.indexIsChanging) {
        if (tentativa < 60) {
          _revelarPendencia(pendencia, tentativa: tentativa + 1);
          WidgetsBinding.instance.scheduleFrame();
        }
        return;
      }
      _formKey.currentState?.validate();
      Scrollable.ensureVisible(
        fieldContext,
        alignment: 0.12,
        duration: const Duration(milliseconds: 220),
      );
    });
  }

  Future<void> _save() async {
    if (!_initialValuesReady) return;
    final pendencia = _firstPendingField;
    if (pendencia != null) {
      if (!_showValidation) setState(() => _showValidation = true);
      FocusManager.instance.primaryFocus?.unfocus();
      _tabController.index = pendencia.tab;
      _revelarPendencia(pendencia);
      return;
    }

    if (_formKey.currentState!.validate()) {
      final modoResponsavel = _modoResponsavel;
      // Criar segmento inicial apenas para novas tarefas
      // Cada tarefa precisa ter pelo menos um segmento representando o período de execução
      List<GanttSegment> ganttSegments;

      final isSubtask = widget.parentTaskId != null;

      // Usar os segmentos editados no formulário
      ganttSegments = _ganttSegments;

      // Garantir que sempre há pelo menos um segmento
      if (ganttSegments.isEmpty) {
        String segmentType = _mapTaskTypeToSegmentType(_tipo);
        ganttSegments = [
          GanttSegment(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            label: _tarefa,
            tipo: segmentType,
            tipoPeriodo: 'EXECUCAO',
          ),
        ];
      }

      // Atualizar dataInicio e dataFim da tarefa baseado nos segmentos
      if (ganttSegments.isNotEmpty) {
        _dataInicio = ganttSegments
            .map((s) => s.dataInicio)
            .reduce((a, b) => a.isBefore(b) ? a : b);
        _dataFim = ganttSegments
            .map((s) => s.dataFim)
            .reduce((a, b) => a.isAfter(b) ? a : b);
      }

      // Filtrar períodos específicos por executor para conter apenas os selecionados
      if (modoResponsavel == 'executor') {
        _executorPeriods = _executorPeriods
            .where((ep) => _selectedExecutorIds.contains(ep.executorId))
            .toList();
      } else {
        _executorPeriods = [];
      }

      // Filtrar períodos específicos por frota para conter apenas as selecionadas
      if (_selectedFrotaIds.isNotEmpty) {
        _frotaPeriods = _frotaPeriods
            .where((fp) => _selectedFrotaIds.contains(fp.frotaId))
            .toList();
      } else {
        _frotaPeriods = [];
      }

      print(
        '💾 TaskFormDialog: Salvando tarefa com ${ganttSegments.length} segmentos',
      );
      for (var seg in ganttSegments) {
        print(
          '   - ${seg.dataInicio.toString().substring(0, 10)} até ${seg.dataFim.toString().substring(0, 10)} (${seg.tipo}, ${seg.tipoPeriodo})',
        );
      }

      print(
        '💾 TaskFormDialog: Salvando ${_executorPeriods.length} períodos por executor',
      );
      for (var ep in _executorPeriods) {
        print(
          '   - Executor: ${ep.executorNome} (${ep.periods.length} períodos)',
        );
      }
      print(
        '💾 TaskFormDialog: Salvando ${_frotaPeriods.length} períodos por frota',
      );
      for (var fp in _frotaPeriods) {
        print('   - Frota: ${fp.frotaNome} (${fp.periods.length} períodos)');
      }

      final task = Task(
        id: widget.task?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        statusId: _statusId,
        regionalId: _regionalId,
        divisaoId: _divisaoId,
        segmentoId: _segmentoId,
        localIds: _selectedLocalIds.toList(),
        executorIds: modoResponsavel == 'executor'
            ? _selectedExecutorIds.toList()
            : [],
        frotaIds: _selectedFrotaIds.toList(),
        equipeIds: modoResponsavel == 'equipe'
            ? _selectedEquipeIds.toList()
            : [],
        localId: _selectedLocalIds.isNotEmpty
            ? _selectedLocalIds.first
            : null, // Compatibilidade
        equipeId: _selectedEquipeIds.isNotEmpty
            ? _selectedEquipeIds.first
            : null, // Compatibilidade
        status: _status,
        statusNome: _selectedStatus?.status ?? '',
        regional: _regional,
        divisao: _divisao,
        locais: _locaisList
            .where((l) => _selectedLocalIds.contains(l.id))
            .map((l) => l.local)
            .toList(),
        tipo: _tipo,
        ordem: _ordem,
        tarefa: _tarefa,
        executores: modoResponsavel == 'executor'
            ? _executoresList
                  .where((e) => _selectedExecutorIds.contains(e.id))
                  .map((e) => e.nome)
                  .toList() // Salvar apenas o nome
            : [],
        equipes: modoResponsavel == 'equipe'
            ? _equipesList
                  .where((e) => _selectedEquipeIds.contains(e.id))
                  .map((e) => e.nome)
                  .toList()
            : [],
        executor:
            modoResponsavel == 'executor' && _selectedExecutorIds.isNotEmpty
            ? _executoresList
                  .where((e) => _selectedExecutorIds.contains(e.id))
                  .map((e) => e.nome)
                  .join(
                    ', ',
                  ) // Salvar TODOS os nomes separados por vírgula para manter compatibilidade
            : '', // Compatibilidade
        frota: _selectedFrotaIds.isNotEmpty
            ? _frotasList
                  .where((f) => _selectedFrotaIds.contains(f.id))
                  .map((f) => '${f.nome} - ${f.placa}')
                  .join(', ')
            : (_frota.isNotEmpty && _frota != '-N/A-' ? _frota : ''),
        coordenador: _coordenador,
        si: _si,
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        ganttSegments: ganttSegments,
        executorPeriods: _executorPeriods,
        frotaPeriods: _frotaPeriods,
        observacoes: _observacoes,
        horasPrevistas: _horasPrevistas,
        horasExecutadas: _horasExecutadas,
        prioridade: null,
        parentId: widget.parentTaskId ?? widget.task?.parentId,
        precisaSi: _precisaSi,
        notaSapIdsParaVincular: _notasSAPVinculadas.map((n) => n.id).toList(),
      );

      // Se for edição de tarefa existente, vincular em lote notas adicionais selecionadas
      if (widget.task != null && _notasSAPVinculadas.isNotEmpty) {
        try {
          await _notaSAPService.vincularNotasATarefaBatch(
            taskId: widget.task!.id,
            notaSapIds: _notasSAPVinculadas.map((n) => n.id).toList(),
          );
        } catch (e) {
          print('⚠️ [TaskFormDialog] Erro ao vincular notas adicionais do grupo na edição: $e');
        }
      }

      // Salvar posição do scroll antes de fechar o dialog
      _saveScrollPositions();

      if (_rascunhosApoios.isNotEmpty) {
        if (widget.task != null) {
          final errosApoio =
              await TaskApoioUiController.persistirRascunhosParaTask(
            taskId: widget.task!.id,
            taskTitulo: _tarefa,
            rascunhos: _rascunhosApoios,
            controller: _apoioFormController,
          );
          if (errosApoio.isNotEmpty) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Erro ao salvar solicitação de apoio: ${errosApoio.first}',
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }
        } else {
          TaskApoioUiController.anexarRascunhosANovaTask(
            task,
            _rascunhosApoios,
          );
        }
        widget.onRascunhosApoiosReady?.call(List.unmodifiable(_rascunhosApoios));
      }

      if (!mounted) return;
      Navigator.of(context).pop(task);
    }
  }

  Widget _buildExecutorEquipeDropdown() {
    final modoResponsavel = _modoResponsavel;

    Executor? executorSelecionado;

    // Tentar encontrar o executor na lista se já houver um selecionado
    // Sempre verificar se está na lista antes de usar para evitar erro de assertion
    if (modoResponsavel == 'executor' && _executoresList.isNotEmpty) {
      // Primeiro tentar por ID
      if (_selectedExecutorIds.isNotEmpty) {
        try {
          final found = _executoresList.firstWhere(
            (e) => _selectedExecutorIds.contains(e.id),
          );
          executorSelecionado = found;
        } catch (e) {
          executorSelecionado = null;
        }
      }

      // Se não encontrou por ID, tentar por nome
      if (executorSelecionado == null && _executor.isNotEmpty) {
        try {
          final found = _executoresList.firstWhere(
            (e) =>
                e.nome == _executor ||
                (e.nomeCompleto != null && e.nomeCompleto == _executor),
          );
          executorSelecionado = found;
        } catch (e) {
          executorSelecionado = null;
        }
      }
    }

    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Executor / Equipe',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (_isLoadingExecutoresEquipes)
          const CircularProgressIndicator()
        else
          DropdownButtonFormField<String>(
            initialValue: modoResponsavel,
            isExpanded: isClaro,
            dropdownColor: colors.surface,
            style: TextStyle(fontSize: 14, color: colors.textPrimary),
            decoration: _tfInputDecoration(label: 'Tipo'),
            selectedItemBuilder: isClaro
                ? (context) => const [
                    Text(
                      'Executor Individual',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Equipe',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ]
                : null,
            items: isClaro
                ? const [
                    DropdownMenuItem(
                      value: 'executor',
                      child: Text(
                        'Executor Individual',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'equipe',
                      child: Text(
                        'Equipe',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ]
                : const [
                    DropdownMenuItem(
                      value: 'executor',
                      child: Text('Executor Individual'),
                    ),
                    DropdownMenuItem(value: 'equipe', child: Text('Equipe')),
                  ],
            onChanged: (value) {
              setState(() {
                _tipoExecutorEquipe = value;
                if (value == 'executor') {
                  _usarEquipe = false;
                  _selectedEquipe = null;
                  _equipeId = null;
                  _executor = '';
                } else if (value == 'equipe') {
                  _usarEquipe = true;
                  _executor = '';
                  _executorPeriods = [];
                }
              });
            },
          ),
        const SizedBox(height: 12),
        if (modoResponsavel == 'executor')
          _buildExecutoresDropdown()
        else if (modoResponsavel == 'equipe')
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isLoadingExecutoresEquipes)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                DropdownButtonFormField<Equipe>(
                  initialValue: _equipeNoFormulario,
                  isExpanded: isClaro,
                  dropdownColor: colors.surface,
                  style: TextStyle(fontSize: 14, color: colors.textPrimary),
                  decoration: _tfInputDecoration(label: 'Equipe *').copyWith(
                    errorText: _equipePendente ? 'Selecione uma equipe' : null,
                  ),
                  items: _equipesList.isEmpty
                      ? [
                          DropdownMenuItem<Equipe>(
                            value: null,
                            enabled: false,
                            child: Text(
                              'Nenhuma equipe disponível para os filtros selecionados',
                              maxLines: isClaro ? 1 : null,
                              overflow: isClaro ? TextOverflow.ellipsis : null,
                            ),
                          ),
                        ]
                      : [
                          DropdownMenuItem<Equipe>(
                            value: null,
                            child: Text(
                              'Selecione uma equipe',
                              maxLines: isClaro ? 1 : null,
                              overflow: isClaro ? TextOverflow.ellipsis : null,
                            ),
                          ),
                          ..._equipesList.map((equipe) {
                            return DropdownMenuItem<Equipe>(
                              value: equipe,
                              child: Tooltip(
                                message: equipe.executores.isNotEmpty
                                    ? equipe.executores
                                          .map(
                                            (e) =>
                                                '${e.executorNome} (${e.papel})',
                                          )
                                          .join('\n')
                                    : 'Sem executores',
                                child: Text(
                                  equipe.nome,
                                  maxLines: isClaro ? 1 : null,
                                  overflow:
                                      isClaro ? TextOverflow.ellipsis : null,
                                ),
                              ),
                            );
                          }),
                        ],
                  onChanged: _equipesList.isEmpty
                      ? null
                      : (Equipe? value) {
                          setState(() {
                            if (value != null) {
                              bool adicionou = false;
                              for (var equipeExecutor in value.executores) {
                                // Encontra o Executor correspondente na _executoresList pelo ID
                                final executorObj = _executoresList.cast<Executor?>().firstWhere(
                                  (e) => e != null && e.id == equipeExecutor.executorId,
                                  orElse: () => null,
                                );
                                
                                if (executorObj != null && !_selectedExecutorIds.contains(executorObj.id)) {
                                  _selectedExecutorIds.add(executorObj.id);
                                  
                                  // Remover os nulos soltos na lista antes de adicionar
                                  if (_executoresSelecionados.length == 1 && _executoresSelecionados[0] == null) {
                                    _executoresSelecionados.clear();
                                  }
                                  
                                  _executoresSelecionados.add(executorObj);
                                  adicionou = true;
                                }
                              }
                              
                              if (adicionou) {
                                // Volta para a tela de executores para visualizar
                                _tipoExecutorEquipe = 'executor';
                                _usarEquipe = false;
                                _selectedEquipe = null;
                                _selectedEquipeIds.clear();
                                
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Executores da equipe ${value.nome} adicionados.')),
                                );
                              } else {
                                _selectedEquipe = null;
                                _selectedEquipeIds.clear();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Nenhum executor novo ou válido encontrado na equipe ${value.nome}.')),
                                );
                              }
                            } else {
                              _selectedEquipe = null;
                              _selectedEquipeIds.clear();
                            }
                          });
                        },
                  validator: (value) {
                    if (_equipePendente) {
                      return 'Selecione uma equipe';
                    }
                    return null;
                  },
                ),
              if (_equipesList.isEmpty && !_isLoadingExecutoresEquipes)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: Colors.orange[700],
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Nenhuma equipe disponível para os filtros selecionados.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          )
        else
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selecione o tipo (Executor Individual ou Equipe) para continuar.',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.tfColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (!_isLoadingExecutoresEquipes) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Executores disponíveis: ${_executoresList.length}',
                    style: TextStyle(fontSize: 11, color: context.tfColors.textMuted),
                  ),
                  Text(
                    'Equipes disponíveis: ${_equipesList.length}',
                    style: TextStyle(fontSize: 11, color: context.tfColors.textMuted),
                  ),
                ],
              ],
            ),
          ),
        if (_selectedEquipe != null &&
            _selectedEquipe!.executores.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Executores da equipe:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: context.tfColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          ..._selectedEquipe!.executores.map((equipeExecutor) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Row(
                children: [
                  Icon(
                    _getPapelIcon(equipeExecutor.papel),
                    size: 16,
                    color: context.tfColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${equipeExecutor.executorNome} (${_getPapelLabel(equipeExecutor.papel)})',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.tfColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildExecutoresDropdown() {
    // Garantir que sempre há pelo menos um dropdown
    if (_executoresSelecionados.isEmpty) {
      _executoresSelecionados = <Executor?>[null];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Executores *',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        // Lista de dropdowns lado a lado
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Dropdowns de executores
            ...List.generate(_executoresSelecionados.length, (index) {
              return _buildSingleExecutorDropdown(index);
            }),
            // Botão para adicionar mais dropdowns (sempre visível após os dropdowns)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    // Adicionar um novo dropdown vazio
                    _executoresSelecionados.add(null as Executor?);
                  });
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: const Icon(
                    Icons.add_circle,
                    size: 24,
                    color: Colors.blue,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_executoresList.isEmpty &&
            (_regionalId != null || _divisaoId != null || _segmentoId != null))
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              'Nenhum executor encontrado. Tente ajustar os filtros (Regional/Divisão/Segmento).',
              style: TextStyle(fontSize: 12, color: Colors.orange[700]),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
      ],
    );
  }

  Widget _buildSingleExecutorDropdown(int index) {
    // Verificar se o índice é válido
    if (index >= _executoresSelecionados.length) {
      return const SizedBox.shrink();
    }

    final executorSelecionado = _executoresSelecionados[index];

    // Filtrar executores disponíveis (todos os executores menos os já selecionados em outros dropdowns)
    // IMPORTANTE: Sempre incluir o executor selecionado neste dropdown específico
    final executorSelecionadoId = executorSelecionado?.id;

    // Criar lista de IDs já selecionados em OUTROS dropdowns (não este)
    final outrosExecutorIds = <String>{};
    for (int i = 0; i < _executoresSelecionados.length; i++) {
      if (i != index && _executoresSelecionados[i] != null) {
        outrosExecutorIds.add(_executoresSelecionados[i]!.id);
      }
    }

    final executoresDisponiveis = _executoresList.where((executor) {
      // Sempre incluir o executor selecionado neste dropdown específico
      if (executorSelecionadoId != null &&
          executor.id == executorSelecionadoId) {
        return true;
      }
      // Excluir apenas executores selecionados em OUTROS dropdowns
      return !outrosExecutorIds.contains(executor.id);
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: Responsive.isMobile(context) ? double.infinity : 450,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSearchableDropdown<Executor>(
                label: 'Executor ${index + 1}',
                value: executorSelecionado,
                items: executoresDisponiveis,
                getDisplayText: (executor) =>
                    executor.nomeCompleto ?? executor.nome,
                onChanged: (Executor? value) {
                  setState(() {
                    final executorAnterior = _executoresSelecionados[index];
                    if (executorAnterior != null) {
                      _selectedExecutorIds.remove(executorAnterior.id);
                    }

                    _executoresSelecionados[index] = value;
                    if (value != null) {
                      _selectedExecutorIds.add(value.id);
                      _executor = _executoresList
                          .where((e) => _selectedExecutorIds.contains(e.id))
                          .map((e) => e.nome) // Salvar apenas o nome
                          .join(', ');
                    } else {
                      // Se não há mais executores selecionados, limpar _executor
                      if (_selectedExecutorIds.isEmpty) {
                        _executor = '';
                      } else {
                        _executor = _executoresList
                            .where((e) => _selectedExecutorIds.contains(e.id))
                            .map((e) => e.nome) // Salvar apenas o nome
                            .join(', ');
                      }
                    }
                    _usarEquipe = false;
                    _selectedEquipe = null;
                    _selectedEquipeIds.clear();
                    
                    // Filtrar períodos específicos por executor para conter apenas os selecionados
                    _executorPeriods = _executorPeriods
                        .where((ep) => _selectedExecutorIds.contains(ep.executorId))
                        .toList();
                  });
                },
                hintText: 'Digite para buscar executor...',
                compareFn: (Executor item1, Executor item2) {
                  return item1.id == item2.id;
                },
              ),
            ),
            // Botão para remover este dropdown (apenas se houver mais de um)
            if (_executoresSelecionados.length > 1)
              IconButton(
                icon: const Icon(Icons.remove_circle, color: Colors.red),
                onPressed: () {
                  setState(() {
                    final executorRemovido = _executoresSelecionados[index];
                    if (executorRemovido != null) {
                      _selectedExecutorIds.remove(executorRemovido.id);
                    }
                    _executoresSelecionados.removeAt(index);
                    // Atualizar _executor
                    if (_selectedExecutorIds.isEmpty) {
                      _executor = '';
                    } else {
                      _executor = _executoresList
                          .where((e) => _selectedExecutorIds.contains(e.id))
                          .map((e) => e.nome) // Salvar apenas o nome
                          .join(', ');
                    }
                    
                    // Filtrar períodos específicos por executor para conter apenas os selecionados
                    _executorPeriods = _executorPeriods
                        .where((ep) => _selectedExecutorIds.contains(ep.executorId))
                        .toList();
                  });
                },
                tooltip: 'Remover executor',
              ),
          ],
        ),
      ),
    );
  }

  IconData _getPapelIcon(String papel) {
    switch (papel) {
      case 'FISCAL':
        return Icons.gavel;
      case 'TST':
        return Icons.health_and_safety;
      case 'ENCARREGADO':
        return Icons.badge;
      case 'EXECUTOR':
        return Icons.person;
      default:
        return Icons.person;
    }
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

  // Mapear tipo da tarefa para tipo válido de segmento
  String _mapTaskTypeToSegmentType(String taskType) {
    // Tipos válidos para segmentos: 'BEA', 'FER', 'COMP', 'TRN', 'BSL', 'APO', 'OUT', 'ADM'
    final upperType = taskType.toUpperCase();

    // Se o tipo da tarefa já é um tipo válido de segmento, usar diretamente
    const validSegmentTypes = [
      'BEA',
      'FER',
      'COMP',
      'TRN',
      'BSL',
      'APO',
      'OUT',
      'ADM',
    ];
    if (validSegmentTypes.contains(upperType)) {
      return upperType;
    }

    // Mapear tipos comuns de tarefa para tipos de segmento
    // Se não encontrar correspondência, usar 'OUT' (Outros) como padrão
    final typeMap = {
      'FER': 'FER',
      'COMP': 'COMP',
      'BSL': 'BSL',
      'TRN': 'TRN',
      'APO': 'APO',
      'ADM': 'ADM',
      'BEA': 'BEA',
    };

    return typeMap[upperType] ?? 'OUT';
  }

  // Widget para gerenciar períodos de execução (segmentos do Gantt)
  Widget _buildPeriodosSection() {
    final colors = context.tfColors;
    final hBorder = ActivityTableStyle.taskRowHorizontalBorder(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Períodos de Execução',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (_ganttSegments.isEmpty)
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Nenhum período cadastrado. Clique no botão + para adicionar.',
                  style: TextStyle(color: colors.textSecondary),
                ),
              ),
              // Botão para adicionar período quando não há nenhum
              Center(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        // Adicionar novo período baseado nas datas atuais ou último segmento
                        final lastSegment = _ganttSegments.isNotEmpty
                            ? _ganttSegments.last
                            : null;
                        final newStart =
                            lastSegment?.dataFim.add(const Duration(days: 1)) ??
                            _dataInicio;
                        final newEnd = newStart.add(const Duration(days: 1));

                        _ganttSegments.add(
                          GanttSegment(
                            dataInicio: newStart,
                            dataFim: newEnd,
                            label: _tarefa,
                            tipo: _mapTaskTypeToSegmentType(_tipo),
                            tipoPeriodo: 'EXECUCAO',
                          ),
                        );
                      });
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      child: const Icon(
                        Icons.add_circle,
                        size: 24,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          Column(
            children: [
              ...List.generate(_ganttSegments.length, (index) {
                return _buildPeriodoCard(index);
              }),
              // Botão para adicionar mais períodos (sempre visível após os períodos)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      // Adicionar novo período baseado nas datas atuais ou último segmento
                      final lastSegment = _ganttSegments.isNotEmpty
                          ? _ganttSegments.last
                          : null;
                      final newStart =
                          lastSegment?.dataFim.add(const Duration(days: 1)) ??
                          _dataInicio;
                      final newEnd = newStart.add(const Duration(days: 1));

                      _ganttSegments.add(
                        GanttSegment(
                          dataInicio: newStart,
                          dataFim: newEnd,
                          label: _tarefa,
                          tipo: _mapTaskTypeToSegmentType(_tipo),
                          tipoPeriodo: 'EXECUCAO',
                        ),
                      );
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(top: 8),
                    child: const Icon(
                      Icons.add_circle,
                      size: 24,
                      color: Colors.blue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 24),
        Divider(height: 1, thickness: hBorder.width, color: hBorder.color),
        const SizedBox(height: 20),
        // Seção de Períodos por Executor
        _buildExecutorPeriodsSection(),
        const SizedBox(height: 24),
        Divider(height: 1, thickness: hBorder.width, color: hBorder.color),
        const SizedBox(height: 20),
        // Seção de Períodos por Frota
        _buildFrotaPeriodsSection(),
      ],
    );
  }

  // Widget para gerenciar períodos específicos por executor
  Widget _buildExecutorPeriodsSection() {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isClaro = _isClaroTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Períodos Específicos por Executor',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Configure períodos diferentes para cada executor nesta tarefa',
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
        const SizedBox(height: 12),
        if (_executorPeriods.isEmpty)
          Padding(
            padding: EdgeInsets.all(isClaro ? spacing.md : 16.0),
            child: Column(
              crossAxisAlignment: isClaro
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.center,
              children: [
                Text(
                  'Nenhum período por executor configurado.',
                  textAlign: isClaro ? TextAlign.center : TextAlign.start,
                  style: TextStyle(color: colors.textSecondary),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    // Verificar se há executores selecionados
                    if (_selectedExecutorIds.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Selecione pelo menos um executor primeiro',
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }

                    setState(() {
                      // Criar períodos para cada executor selecionado
                      for (var executorId in _selectedExecutorIds) {
                        final executor = _executoresList.firstWhere(
                          (e) => e.id == executorId,
                          orElse: () => Executor(
                            id: executorId,
                            nome: 'Executor $executorId',
                          ),
                        );

                        // Criar período inicial baseado no primeiro segmento ou datas da tarefa
                        final baseSegments = _cloneTaskSegmentsOrFallback();
                        _executorPeriods.add(
                          ExecutorPeriod(
                            executorId: executorId,
                            executorNome: executor.nome,
                            periods: baseSegments,
                          ),
                        );
                      }
                    });
                  },
                  icon: const Icon(Icons.person_add),
                  label: const Text('Adicionar Períodos por Executor'),
                  style: isClaro
                      ? ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.lg,
                            vertical: spacing.md,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, chipConstraints) {
                  final maxChipLabelWidth = chipConstraints.maxWidth.isFinite
                      ? math.max(120.0, chipConstraints.maxWidth - 56.0)
                      : 260.0;
                  return Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: List.generate(_executorPeriods.length, (index) {
                      final ep = _executorPeriods[index];
                      final isSelected = _selectedExecutorPeriodIndex == index;
                      final hasConflict =
                          _executoresComConflito.contains(ep.executorId);
                      final chipText = ep.executorNome.split(' - ').first;

                      return ChoiceChip(
                        tooltip: isClaro ? ep.executorNome : null,
                        label: isClaro
                            ? ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: maxChipLabelWidth,
                                ),
                                child: Text(
                                  chipText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                            : Text(chipText),
                        selected: isSelected,
                        shape: hasConflict
                            ? RoundedRectangleBorder(
                                side: const BorderSide(
                                  color: Colors.red,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              )
                            : null,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedExecutorPeriodIndex = index;
                            });
                          }
                        },
                      );
                    }),
                  );
                },
              ),
              const SizedBox(height: 12),
              if (_selectedExecutorPeriodIndex >= 0 && _selectedExecutorPeriodIndex < _executorPeriods.length)
                _buildExecutorPeriodCard(_selectedExecutorPeriodIndex),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  if (_selectedExecutorIds.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Selecione pelo menos um executor primeiro',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }

                  // Verificar se o executor já tem período
                  final availableExecutors = _selectedExecutorIds.where((
                    executorId,
                  ) {
                    return !_executorPeriods.any(
                      (ep) => ep.executorId == executorId,
                    );
                  }).toList();

                  if (availableExecutors.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Todos os executores já têm períodos configurados',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }

                  setState(() {
                    // Adicionar período para o primeiro executor disponível
                    final executorId = availableExecutors.first;
                    final executor = _executoresList.firstWhere(
                      (e) => e.id == executorId,
                      orElse: () => Executor(
                        id: executorId,
                        nome: 'Executor $executorId',
                      ),
                    );

                    final baseSegments = _cloneTaskSegmentsOrFallback();
                    _executorPeriods.add(
                      ExecutorPeriod(
                        executorId: executorId,
                        executorNome: executor.nome,
                        periods: baseSegments,
                      ),
                    );
                    _selectedExecutorPeriodIndex = _executorPeriods.length - 1;
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text('Adicionar Executor'),
                style: isClaro
                    ? ElevatedButton.styleFrom(
                        backgroundColor: TFPrimitiveColors.blue100,
                        foregroundColor: TFPrimitiveColors.blue800,
                        minimumSize: const Size(0, 44),
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.lg,
                          vertical: spacing.md,
                        ),
                      )
                    : ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue[100],
                      ),
              ),
            ],
          ),
      ],
    );
  }

  // Widget para exibir e editar períodos de um executor específico
  Widget _buildExecutorPeriodCard(int index) {
    final executorPeriod = _executorPeriods[index];
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isClaro ? TFPrimitiveColors.blue50 : Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    executorPeriod.executorNome,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isClaro ? TFPrimitiveColors.blue800 : Colors.blue,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      _executorPeriods.removeAt(index);
                      if (_selectedExecutorPeriodIndex >= _executorPeriods.length) {
                        _selectedExecutorPeriodIndex = _executorPeriods.length - 1;
                      }
                      if (_selectedExecutorPeriodIndex < 0) {
                        _selectedExecutorPeriodIndex = 0;
                      }
                    });
                  },
                  tooltip: 'Remover Executor',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Períodos deste executor:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isClaro ? colors.textPrimary : null,
              ),
            ),
            const SizedBox(height: 8),
            if (executorPeriod.periods.isEmpty)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: isClaro
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          final effectiveTextScale = math.max(
                            1.0,
                            MediaQuery.of(context).textScaler.scale(1.0),
                          );
                          final infoRow = Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Nenhum período configurado. Use os períodos gerais da tarefa.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          );
                          final addButton = TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _executorPeriods[index] =
                                    executorPeriod.copyWith(
                                  periods: _cloneTaskSegmentsOrFallback(),
                                );
                              });
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Adicionar Período'),
                          );
                          if (constraints.maxWidth >=
                              520 * effectiveTextScale) {
                            return Row(
                              children: [
                                Expanded(child: infoRow),
                                const SizedBox(width: 8),
                                addButton,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              infoRow,
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: addButton,
                              ),
                            ],
                          );
                        },
                      )
                    : Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: context.tfColors.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Nenhum período configurado. Use os períodos gerais da tarefa.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.tfColors.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _executorPeriods[index] =
                                    executorPeriod.copyWith(
                                  periods: _cloneTaskSegmentsOrFallback(),
                                );
                              });
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Adicionar Período'),
                          ),
                        ],
                      ),
              )
            else
              Column(
                children: [
                  ...List.generate(executorPeriod.periods.length, (
                    periodIndex,
                  ) {
                    return _buildExecutorPeriodItemCard(index, periodIndex);
                  }),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        final lastPeriod = executorPeriod.periods.isNotEmpty
                            ? executorPeriod.periods.last
                            : null;
                        final newStart =
                            lastPeriod?.dataFim.add(const Duration(days: 1)) ??
                            _dataInicio;
                        // Manter horário do último fim ou usar 08:00 -> 17:00 padrão
                        final startHour = lastPeriod?.dataInicio.hour ?? 8;
                        final startMin = lastPeriod?.dataInicio.minute ?? 0;
                        final endHour = lastPeriod?.dataFim.hour ?? 17;
                        final endMin = lastPeriod?.dataFim.minute ?? 0;
                        final startWithTime = DateTime(
                          newStart.year,
                          newStart.month,
                          newStart.day,
                          startHour,
                          startMin,
                        );
                        final endWithTime = DateTime(
                          newStart.year,
                          newStart.month,
                          newStart.day,
                          endHour,
                          endMin,
                        );
                        final newEnd = endWithTime.isAfter(startWithTime)
                            ? endWithTime
                            : startWithTime.add(const Duration(hours: 1));

                        final newPeriod = GanttSegment(
                          dataInicio: startWithTime,
                          dataFim: newEnd,
                          label: _tarefa,
                          tipo: _mapTaskTypeToSegmentType(_tipo),
                          tipoPeriodo: 'EXECUCAO',
                        );

                        _executorPeriods[index] = executorPeriod.copyWith(
                          periods: [...executorPeriod.periods, newPeriod],
                        );
                      });
                    },
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    label: const Text('Adicionar Período'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // Widget para exibir e editar um período específico de um executor
  Widget _buildExecutorPeriodItemCard(int executorIndex, int periodIndex) {
    final executorPeriod = _executorPeriods[executorIndex];
    final segment = executorPeriod.periods[periodIndex];
    final isClaro = _isClaroTheme(context);

    String formatDateTime(DateTime dt) {
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString().substring(2);
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day/$month/$year $hour:$minute';
    }

    final startTimeButton = OutlinedButton.icon(
      icon: const Icon(Icons.access_time),
      label: Text(
        'Início ${formatDateTime(segment.dataInicio).split(' ').last}',
      ),
      onPressed: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(
            hour: segment.dataInicio.hour,
            minute: segment.dataInicio.minute,
          ),
        );
        if (picked != null) {
          setState(() {
            final newStart = DateTime(
              segment.dataInicio.year,
              segment.dataInicio.month,
              segment.dataInicio.day,
              picked.hour,
              picked.minute,
            );
            DateTime newEnd = segment.dataFim;
            if (newEnd.isBefore(newStart)) {
              newEnd = newStart.add(const Duration(hours: 1));
            }
            final periods = List<GanttSegment>.from(
              executorPeriod.periods,
            );
            periods[periodIndex] = segment.copyWith(
              dataInicio: newStart,
              dataFim: newEnd,
            );
            _executorPeriods[executorIndex] = executorPeriod.copyWith(
              periods: periods,
            );
          });
        }
      },
    );

    final endTimeButton = OutlinedButton.icon(
      icon: const Icon(Icons.access_time_filled),
      label: Text(
        'Fim ${formatDateTime(segment.dataFim).split(' ').last}',
      ),
      onPressed: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(
            hour: segment.dataFim.hour,
            minute: segment.dataFim.minute,
          ),
        );
        if (picked != null) {
          setState(() {
            final newEnd = DateTime(
              segment.dataFim.year,
              segment.dataFim.month,
              segment.dataFim.day,
              picked.hour,
              picked.minute,
            );
            DateTime newStart = segment.dataInicio;
            if (newEnd.isBefore(newStart)) {
              newStart = newEnd.subtract(
                const Duration(hours: 1),
              );
            }
            final periods = List<GanttSegment>.from(
              executorPeriod.periods,
            );
            periods[periodIndex] = segment.copyWith(
              dataInicio: newStart,
              dataFim: newEnd,
            );
            _executorPeriods[executorIndex] = executorPeriod.copyWith(
              periods: periods,
            );
          });
        }
      },
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isClaro)
                  Expanded(
                    child: Text(
                      'Período ${periodIndex + 1}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  Text(
                    'Período ${periodIndex + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                  onPressed: () {
                    setState(() {
                      final periods = List<GanttSegment>.from(
                        executorPeriod.periods,
                      );
                      periods.removeAt(periodIndex);
                      _executorPeriods[executorIndex] = executorPeriod.copyWith(
                        periods: periods,
                      );
                    });
                  },
                  tooltip: 'Remover Período',
                ),
              ],
            ),
            const SizedBox(height: 8),
            // DateRangePicker para o período (mantém horas atuais)
            InkWell(
              onTap: () async {
                final List<DateTimeRange>? ranges =
                    await showTFMultiDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                  initialDateRange: DateTimeRange(
                    start: segment.dataInicio,
                    end: segment.dataFim,
                  ),
                );
                if (ranges != null && ranges.isNotEmpty) {
                  setState(() {
                    final periods = List<GanttSegment>.from(
                      executorPeriod.periods,
                    );
                    DateTime withStartTime(DateTime d) => DateTime(
                          d.year,
                          d.month,
                          d.day,
                          segment.dataInicio.hour,
                          segment.dataInicio.minute,
                          segment.dataInicio.second,
                          segment.dataInicio.millisecond,
                          segment.dataInicio.microsecond,
                        );
                    DateTime withEndTime(DateTime d) => DateTime(
                          d.year,
                          d.month,
                          d.day,
                          segment.dataFim.hour,
                          segment.dataFim.minute,
                          segment.dataFim.second,
                          segment.dataFim.millisecond,
                          segment.dataFim.microsecond,
                        );
                    periods[periodIndex] = segment.copyWith(
                      dataInicio: withStartTime(ranges.first.start),
                      dataFim: withEndTime(ranges.first.end),
                    );
                    for (final extra in ranges.skip(1)) {
                      periods.add(
                        GanttSegment(
                          dataInicio: withStartTime(extra.start),
                          dataFim: withEndTime(extra.end),
                          label: segment.label,
                          tipo: segment.tipo,
                          tipoPeriodo: segment.tipoPeriodo,
                        ),
                      );
                    }
                    _executorPeriods[executorIndex] = executorPeriod.copyWith(
                      periods: periods,
                    );
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.tfColors.surfaceSecondary,
                  border: Border.all(color: context.tfColors.borderDefault),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today,
                      size: 16,
                      color: context.tfColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    if (isClaro)
                      Expanded(
                        child: Text(
                          '${formatDateTime(segment.dataInicio)} - ${formatDateTime(segment.dataFim)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.tfColors.textPrimary,
                          ),
                        ),
                      )
                    else
                      Text(
                        '${formatDateTime(segment.dataInicio)} - ${formatDateTime(segment.dataFim)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.tfColors.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Seletor de horas início/fim
            if (isClaro)
              LayoutBuilder(
                builder: (context, constraints) {
                  final effectiveTextScale = math.max(
                    1.0,
                    MediaQuery.of(context).textScaler.scale(1.0),
                  );
                  if (constraints.maxWidth >= 320 * effectiveTextScale) {
                    return Row(
                      children: [
                        Expanded(child: startTimeButton),
                        const SizedBox(width: 8),
                        Expanded(child: endTimeButton),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      startTimeButton,
                      const SizedBox(height: 8),
                      endTimeButton,
                    ],
                  );
                },
              )
            else
              Row(
                children: [
                  Expanded(child: startTimeButton),
                  const SizedBox(width: 8),
                  Expanded(child: endTimeButton),
                ],
              ),
            const SizedBox(height: 8),
            _buildDropdown(
              'Tipo Período',
              segment.tipoPeriodo,
              const ['EXECUCAO', 'PLANEJAMENTO', 'DESLOCAMENTO'],
              (value) {
                setState(() {
                  final periods = List<GanttSegment>.from(
                    executorPeriod.periods,
                  );
                  periods[periodIndex] = segment.copyWith(
                    tipoPeriodo: value,
                    dataFim: (value == 'DESLOCAMENTO' &&
                            segment.dataFim.isBefore(segment.dataInicio))
                        ? segment.dataInicio
                        : segment.dataFim,
                  );
                  _executorPeriods[executorIndex] = executorPeriod.copyWith(
                    periods: periods,
                  );
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // Widget para gerenciar períodos específicos por frota
  Widget _buildFrotaPeriodsSection() {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isClaro = _isClaroTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Períodos Específicos por Frota',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isClaro ? colors.textPrimary : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Configure períodos diferentes para cada frota nesta tarefa',
          style: TextStyle(
            fontSize: 12,
            color: isClaro ? colors.textSecondary : Colors.grey,
          ),
        ),
        const SizedBox(height: 12),
        if (_frotaPeriods.isEmpty)
          Padding(
            padding: EdgeInsets.all(isClaro ? spacing.md : 16.0),
            child: Column(
              crossAxisAlignment: isClaro
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.center,
              children: [
                Text(
                  'Nenhum período por frota configurado.',
                  textAlign: isClaro ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    color: isClaro ? colors.textSecondary : Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    if (_selectedFrotaIds.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Selecione pelo menos uma frota primeiro',
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }
                    setState(() {
                      for (var frotaId in _selectedFrotaIds) {
                        final frota = _frotasList.firstWhere(
                          (f) => f.id == frotaId,
                          orElse: () => Frota(
                            id: frotaId,
                            nome: 'Frota $frotaId',
                            placa: '',
                            tipoVeiculo: 'CARRO_LEVE',
                          ),
                        );
                        final baseSegments = _cloneTaskSegmentsOrFallback();
                        _frotaPeriods.add(
                          FrotaPeriod(
                            frotaId: frotaId,
                            frotaNome: frota.nome,
                            periods: baseSegments,
                          ),
                        );
                      }
                    });
                  },
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('Adicionar Períodos por Frota'),
                  style: isClaro
                      ? ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.lg,
                            vertical: spacing.md,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: isClaro
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              ...List.generate(_frotaPeriods.length, (index) {
                return _buildFrotaPeriodCard(index);
              }),
              ElevatedButton.icon(
                onPressed: () {
                  if (_selectedFrotaIds.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Selecione pelo menos uma frota primeiro',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }

                  final availableFrotas = _selectedFrotaIds.where((frotaId) {
                    return !_frotaPeriods.any((fp) => fp.frotaId == frotaId);
                  }).toList();

                  if (availableFrotas.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Todas as frotas já têm períodos configurados',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }

                  setState(() {
                    final frotaId = availableFrotas.first;
                    final frota = _frotasList.firstWhere(
                      (f) => f.id == frotaId,
                      orElse: () => Frota(
                        id: frotaId,
                        nome: 'Frota $frotaId',
                        placa: '',
                        tipoVeiculo: 'CARRO_LEVE',
                      ),
                    );
                    final baseSegments = _cloneTaskSegmentsOrFallback();
                    _frotaPeriods.add(
                      FrotaPeriod(
                        frotaId: frotaId,
                        frotaNome: frota.nome,
                        periods: baseSegments,
                      ),
                    );
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text('Adicionar Frota'),
                style: isClaro
                    ? ElevatedButton.styleFrom(
                        backgroundColor: TFPrimitiveColors.green100,
                        foregroundColor: const Color(0xFF166534),
                        minimumSize: const Size(0, 44),
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.lg,
                          vertical: spacing.md,
                        ),
                      )
                    : ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[100],
                      ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildFrotaPeriodCard(int index) {
    final frotaPeriod = _frotaPeriods[index];
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isClaro ? TFPrimitiveColors.green50 : Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    frotaPeriod.frotaNome,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isClaro ? const Color(0xFF166534) : Colors.green,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      _frotaPeriods.removeAt(index);
                    });
                  },
                  tooltip: 'Remover Frota',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Períodos desta frota:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isClaro ? colors.textPrimary : null,
              ),
            ),
            const SizedBox(height: 8),
            if (frotaPeriod.periods.isEmpty)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: isClaro
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          final effectiveTextScale = math.max(
                            1.0,
                            MediaQuery.of(context).textScaler.scale(1.0),
                          );
                          final infoRow = Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Nenhum período configurado. Use os períodos gerais da tarefa.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          );
                          final addButton = TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _frotaPeriods[index] = frotaPeriod.copyWith(
                                  periods: _cloneTaskSegmentsOrFallback(),
                                );
                              });
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Adicionar Período'),
                          );
                          if (constraints.maxWidth >=
                              520 * effectiveTextScale) {
                            return Row(
                              children: [
                                Expanded(child: infoRow),
                                const SizedBox(width: 8),
                                addButton,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              infoRow,
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: addButton,
                              ),
                            ],
                          );
                        },
                      )
                    : Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: context.tfColors.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Nenhum período configurado. Use os períodos gerais da tarefa.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.tfColors.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _frotaPeriods[index] = frotaPeriod.copyWith(
                                  periods: _cloneTaskSegmentsOrFallback(),
                                );
                              });
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Adicionar Período'),
                          ),
                        ],
                      ),
              )
            else
              Column(
                children: [
                  ...List.generate(frotaPeriod.periods.length, (periodIndex) {
                    return _buildFrotaPeriodItemCard(index, periodIndex);
                  }),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        final lastPeriod = frotaPeriod.periods.isNotEmpty
                            ? frotaPeriod.periods.last
                            : null;
                        final newStart =
                            lastPeriod?.dataFim.add(const Duration(days: 1)) ??
                            _dataInicio;
                        final startHour = lastPeriod?.dataInicio.hour ?? 8;
                        final startMin = lastPeriod?.dataInicio.minute ?? 0;
                        final endHour = lastPeriod?.dataFim.hour ?? 17;
                        final endMin = lastPeriod?.dataFim.minute ?? 0;
                        final startWithTime = DateTime(
                          newStart.year,
                          newStart.month,
                          newStart.day,
                          startHour,
                          startMin,
                        );
                        final endWithTime = DateTime(
                          newStart.year,
                          newStart.month,
                          newStart.day,
                          endHour,
                          endMin,
                        );
                        final newEnd = endWithTime.isAfter(startWithTime)
                            ? endWithTime
                            : startWithTime.add(const Duration(hours: 1));

                        final newPeriod = GanttSegment(
                          dataInicio: startWithTime,
                          dataFim: newEnd,
                          label: _tarefa,
                          tipo: _mapTaskTypeToSegmentType(_tipo),
                          tipoPeriodo: 'EXECUCAO',
                        );

                        _frotaPeriods[index] = frotaPeriod.copyWith(
                          periods: [...frotaPeriod.periods, newPeriod],
                        );
                      });
                    },
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    label: const Text('Adicionar Período'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrotaPeriodItemCard(int frotaIndex, int periodIndex) {
    final frotaPeriod = _frotaPeriods[frotaIndex];
    final segment = frotaPeriod.periods[periodIndex];
    final isClaro = _isClaroTheme(context);

    String formatDateTime(DateTime dt) {
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year.toString().substring(2);
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day/$month/$year $hour:$minute';
    }

    final startTimeButton = TextButton.icon(
      onPressed: () async {
        final startTime = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(segment.dataInicio),
        );
        if (startTime != null) {
          setState(() {
            final updatedStart = DateTime(
              segment.dataInicio.year,
              segment.dataInicio.month,
              segment.dataInicio.day,
              startTime.hour,
              startTime.minute,
            );
            DateTime updatedEnd = segment.dataFim;
            if (!segment.dataFim.isAfter(updatedStart)) {
              updatedEnd = updatedStart.add(
                const Duration(hours: 1),
              );
            }
            final periods = List<GanttSegment>.from(
              frotaPeriod.periods,
            );
            periods[periodIndex] = segment.copyWith(
              dataInicio: updatedStart,
              dataFim: updatedEnd,
            );
            _frotaPeriods[frotaIndex] = frotaPeriod.copyWith(
              periods: periods,
            );
          });
        }
      },
      icon: const Icon(Icons.access_time, size: 16),
      label: const Text('Início'),
    );

    final endTimeButton = TextButton.icon(
      onPressed: () async {
        final endTime = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(segment.dataFim),
        );
        if (endTime != null) {
          setState(() {
            DateTime updatedEnd = DateTime(
              segment.dataFim.year,
              segment.dataFim.month,
              segment.dataFim.day,
              endTime.hour,
              endTime.minute,
            );
            if (!updatedEnd.isAfter(segment.dataInicio)) {
              updatedEnd = segment.dataInicio.add(
                const Duration(hours: 1),
              );
            }
            final periods = List<GanttSegment>.from(
              frotaPeriod.periods,
            );
            periods[periodIndex] = segment.copyWith(
              dataFim: updatedEnd,
            );
            _frotaPeriods[frotaIndex] = frotaPeriod.copyWith(
              periods: periods,
            );
          });
        }
      },
      icon: const Icon(Icons.access_time_filled, size: 16),
      label: const Text('Fim'),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isClaro)
                  Expanded(
                    child: Text(
                      'Período ${periodIndex + 1}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  Text(
                    'Período ${periodIndex + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                  onPressed: () {
                    setState(() {
                      final periods = List<GanttSegment>.from(
                        frotaPeriod.periods,
                      );
                      periods.removeAt(periodIndex);
                      _frotaPeriods[frotaIndex] = frotaPeriod.copyWith(
                        periods: periods,
                      );
                    });
                  },
                  tooltip: 'Remover Período',
                ),
              ],
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () async {
                final List<DateTimeRange>? ranges =
                    await showTFMultiDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                  initialDateRange: DateTimeRange(
                    start: segment.dataInicio,
                    end: segment.dataFim,
                  ),
                );
                if (ranges != null && ranges.isNotEmpty) {
                  setState(() {
                    final periods = List<GanttSegment>.from(
                      frotaPeriod.periods,
                    );
                    DateTime withStartTime(DateTime d) => DateTime(
                          d.year,
                          d.month,
                          d.day,
                          segment.dataInicio.hour,
                          segment.dataInicio.minute,
                          segment.dataInicio.second,
                          segment.dataInicio.millisecond,
                          segment.dataInicio.microsecond,
                        );
                    DateTime withEndTime(DateTime d) => DateTime(
                          d.year,
                          d.month,
                          d.day,
                          segment.dataFim.hour,
                          segment.dataFim.minute,
                          segment.dataFim.second,
                          segment.dataFim.millisecond,
                          segment.dataFim.microsecond,
                        );
                    periods[periodIndex] = segment.copyWith(
                      dataInicio: withStartTime(ranges.first.start),
                      dataFim: withEndTime(ranges.first.end),
                    );
                    for (final extra in ranges.skip(1)) {
                      periods.add(
                        GanttSegment(
                          dataInicio: withStartTime(extra.start),
                          dataFim: withEndTime(extra.end),
                          label: segment.label,
                          tipo: segment.tipo,
                          tipoPeriodo: segment.tipoPeriodo,
                        ),
                      );
                    }
                    _frotaPeriods[frotaIndex] = frotaPeriod.copyWith(
                      periods: periods,
                    );
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: context.tfColors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.tfColors.borderDefault),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.date_range,
                      size: 16,
                      color: context.tfColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    if (isClaro)
                      Expanded(
                        child: Text(
                          '${formatDateTime(segment.dataInicio)}  —  ${formatDateTime(segment.dataFim)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.tfColors.textPrimary,
                          ),
                        ),
                      )
                    else
                      Text(
                        '${formatDateTime(segment.dataInicio)}  —  ${formatDateTime(segment.dataFim)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.tfColors.textPrimary,
                        ),
                      ),
                    if (isClaro)
                      const SizedBox(width: 8)
                    else
                      const Spacer(),
                    Icon(
                      Icons.edit_calendar,
                      size: 16,
                      color: context.tfColors.info,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (isClaro)
              LayoutBuilder(
                builder: (context, constraints) {
                  final effectiveTextScale = math.max(
                    1.0,
                    MediaQuery.of(context).textScaler.scale(1.0),
                  );
                  if (constraints.maxWidth >= 260 * effectiveTextScale) {
                    return Row(
                      children: [
                        Expanded(child: startTimeButton),
                        const SizedBox(width: 8),
                        Expanded(child: endTimeButton),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      startTimeButton,
                      const SizedBox(height: 4),
                      endTimeButton,
                    ],
                  );
                },
              )
            else
              Row(
                children: [
                  Expanded(child: startTimeButton),
                  const SizedBox(width: 8),
                  Expanded(child: endTimeButton),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodoCard(int index) {
    final segment = _ganttSegments[index];
    final isClaro = _isClaroTheme(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isClaro)
                  Expanded(
                    child: Text(
                      'Período ${index + 1}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  Text(
                    'Período ${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      _ganttSegments.removeAt(index);
                      // Atualizar dataInicio e dataFim da tarefa baseado nos segmentos restantes
                      if (_ganttSegments.isNotEmpty) {
                        _dataInicio = _ganttSegments
                            .map((s) => s.dataInicio)
                            .reduce((a, b) => a.isBefore(b) ? a : b);
                        _dataFim = _ganttSegments
                            .map((s) => s.dataFim)
                            .reduce((a, b) => a.isAfter(b) ? a : b);
                      } else {
                        // Se não houver mais segmentos, manter as datas atuais ou usar valores padrão
                        _dataInicio = widget.startDate;
                        _dataFim = widget.endDate;
                      }
                    });
                  },
                  tooltip: 'Remover Período',
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final effectiveTextScale = math.max(
                  1.0,
                  MediaQuery.of(context).textScaler.scale(1.0),
                );
                final stackDeslocamentoDates =
                    isClaro &&
                    constraints.maxWidth <
                        (effectiveTextScale >= 1.3 ? 440.0 : 340.0);
                DateTime preserveTime(DateTime picked, DateTime previous) =>
                    DateTime(
                      picked.year,
                      picked.month,
                      picked.day,
                      previous.hour,
                      previous.minute,
                      previous.second,
                      previous.millisecond,
                      previous.microsecond,
                    );
                final dataIdaField = _buildDateField(
                  'Data de Ida',
                  segment.dataInicio,
                  (date) {
                    setState(() {
                      _ganttSegments[index] = segment.copyWith(
                        dataInicio: preserveTime(date, segment.dataInicio),
                      );
                      // Atualizar dataInicio da tarefa
                      if (_ganttSegments.isNotEmpty) {
                        _dataInicio = _ganttSegments
                            .map((s) => s.dataInicio)
                            .reduce(
                              (a, b) => a.isBefore(b) ? a : b,
                            );
                      }
                    });
                  },
                );
                final dataVoltaField = _buildDateField(
                  'Data de Volta',
                  segment.dataFim,
                  (date) {
                    setState(() {
                      _ganttSegments[index] = segment.copyWith(
                        dataFim: preserveTime(date, segment.dataFim),
                      );
                      // Atualizar dataFim da tarefa
                      if (_ganttSegments.isNotEmpty) {
                        _dataFim = _ganttSegments
                            .map((s) => s.dataFim)
                            .reduce(
                              (a, b) => a.isAfter(b) ? a : b,
                            );
                      }
                    });
                  },
                );
                final dateField =
                    (segment.tipoPeriodo == 'EXECUCAO' ||
                            segment.tipoPeriodo == 'PLANEJAMENTO')
                        ? _buildDateRangeField(
                            'Período',
                            segment.dataInicio,
                            segment.dataFim,
                            (start, end) {},
                            onMultiChanged: (ranges) {
                              setState(() {
                                _ganttSegments[index] = segment.copyWith(
                                  dataInicio: preserveTime(
                                    ranges.first.start,
                                    segment.dataInicio,
                                  ),
                                  dataFim: preserveTime(
                                    ranges.first.end,
                                    segment.dataFim,
                                  ),
                                );
                                for (final extra in ranges.skip(1)) {
                                  _ganttSegments.add(
                                    GanttSegment(
                                      dataInicio: preserveTime(
                                        extra.start,
                                        segment.dataInicio,
                                      ),
                                      dataFim: preserveTime(
                                        extra.end,
                                        segment.dataFim,
                                      ),
                                      label: segment.label,
                                      tipo: segment.tipo,
                                      tipoPeriodo: segment.tipoPeriodo,
                                    ),
                                  );
                                }
                                // Atualizar dataInicio e dataFim da tarefa
                                if (_ganttSegments.isNotEmpty) {
                                  _dataInicio = _ganttSegments
                                      .map((s) => s.dataInicio)
                                      .reduce((a, b) => a.isBefore(b) ? a : b);
                                  _dataFim = _ganttSegments
                                      .map((s) => s.dataFim)
                                      .reduce((a, b) => a.isAfter(b) ? a : b);
                                }
                              });
                            },
                          )
                        : (stackDeslocamentoDates
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    dataIdaField,
                                    const SizedBox(height: 8),
                                    dataVoltaField,
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(child: dataIdaField),
                                    const SizedBox(width: 12),
                                    Expanded(child: dataVoltaField),
                                  ],
                                ));

                final tipoField = _buildDropdown(
                  'Tipo de Período',
                  segment.tipoPeriodo,
                  const ['EXECUCAO', 'PLANEJAMENTO', 'DESLOCAMENTO'],
                  (value) {
                    setState(() {
                      // Se mudou para DESLOCAMENTO, garantir apenas que data fim não seja anterior à data início
                      final newDataFim =
                          (value == 'DESLOCAMENTO' &&
                              segment.dataFim.isBefore(segment.dataInicio))
                          ? segment.dataInicio
                          : segment.dataFim;
                      _ganttSegments[index] = segment.copyWith(
                        tipoPeriodo: value,
                        dataFim: newDataFim,
                      );
                      // Atualizar dataFim da tarefa
                      if (_ganttSegments.isNotEmpty) {
                        _dataFim = _ganttSegments
                            .map((s) => s.dataFim)
                            .reduce((a, b) => a.isAfter(b) ? a : b);
                      }
                    });
                  },
                );

                if (constraints.maxWidth >= 560) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: dateField),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: tipoField),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    dateField,
                    const SizedBox(height: 8),
                    tipoField,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSapSectionHeader({
    required Widget title,
    required List<Widget> actions,
    required Widget legacyRow,
  }) {
    if (!_isClaroTheme(context)) {
      return legacyRow;
    }
    final spacing = context.tfSpacing;
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveTextScale = math.max(
          1.0,
          MediaQuery.of(context).textScaler.scale(1.0),
        );
        if (constraints.maxWidth >= 560 * effectiveTextScale) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: title),
              SizedBox(width: spacing.sm),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: actions,
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: actions,
            ),
          ],
        );
      },
    );
  }

  Widget _buildNotasSAPSection() {
    final colors = context.tfColors;
    final aviso = _avisoAdicionarNotaSAP;
    final notasFiltradas = filtrarVinculadasPorStatus(
      _notasSAPVinculadas,
      _filtroNotasVinculadas,
      (n) => n.estaAberta,
    );
    final notasTitle = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Notas SAP Vinculadas',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (_notasSAPVinculadas.isNotEmpty)
          VinculadasStatusBadges(
            total: _notasSAPVinculadas.length,
            emAberto: _notasSAPVinculadas.where((n) => n.estaAberta).length,
            concluidas: _notasSAPVinculadas.where((n) => n.estaConcluida).length,
            darkBackground: false,
            filtroAtivo: _filtroNotasVinculadas,
            onFiltroChanged: (f) => setState(() => _filtroNotasVinculadas = f),
          ),
      ],
    );
    final addNotaButton = ElevatedButton.icon(
      onPressed: _isAdicionandoNotaSAP ? null : () => _adicionarNotaSAP(),
      icon: const Icon(Icons.add),
      label: _isAdicionandoNotaSAP
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Adicionar Nota'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : TFPrimitiveColors.blue700,
        foregroundColor: Colors.white,
      ),
    );
    final removeNotasLabel = switch (_filtroNotasVinculadas) {
      FiltroStatusVinculadas.todas => 'Remover Todas',
      FiltroStatusVinculadas.abertas =>
        'Remover Em aberto (${notasFiltradas.length})',
      FiltroStatusVinculadas.concluidas =>
        'Remover Concluídas (${notasFiltradas.length})',
    };
    final removeNotasButton = OutlinedButton.icon(
      key: const ValueKey('task_form_remover_notas_btn'),
      onPressed: () => _removerTodasNotasSAP(),
      icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
      label: Text(removeNotasLabel, style: const TextStyle(color: Colors.red)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.red),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_grupoAtivo != null && _itensGrupo.isNotEmpty) ...[
            NotasGrupoProgramacaoPanel(
              notaOrigem: widget.notaSAP,
              grupo: _grupoAtivo!,
              itens: _itensGrupo,
              analises: _analisesGrupo,
              selectedNotaIds: _selectedNotasGrupoIds,
              onSelectionChanged: _onGrupoNotasSelectionChanged,
              dataProgramadaTarefa: _dataInicio,
              isEdicao: widget.task != null,
            ),
            const SizedBox(height: 16),
          ],
          _buildSapSectionHeader(
            title: notasTitle,
            actions: [
              addNotaButton,
              if (notasFiltradas.isNotEmpty) removeNotasButton,
            ],
            legacyRow: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: notasTitle),
                addNotaButton,
                if (notasFiltradas.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  removeNotasButton,
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (aviso != null) ...[
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Text(aviso, style: TextStyle(color: colors.textPrimary)),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_isLoadingNotasSAP)
            const Center(child: CircularProgressIndicator())
          else if (_notasSAPVinculadas.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.tfColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tfColors.borderDefault),
              ),
              child: Column(
                children: [
                  Icon(Icons.description, size: 48, color: context.tfColors.textMuted),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhuma nota SAP vinculada',
                    style: TextStyle(fontSize: 14, color: context.tfColors.textSecondary),
                  ),
                ],
              ),
            )
          else if (notasFiltradas.isEmpty)
            VinculadasFiltroVazioState(
              mensagem: _filtroNotasVinculadas == FiltroStatusVinculadas.abertas
                  ? 'Nenhuma nota em aberto vinculada.'
                  : 'Nenhuma nota concluída vinculada.',
              onMostrarTodas: () => setState(
                () => _filtroNotasVinculadas = FiltroStatusVinculadas.todas,
              ),
            )
          else
            NotasSapVinculadasList(
              notas: notasFiltradas,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              onRemoverNota: _removerNotaSAP,
            ),
            const SizedBox(height: 16),
            NotaSapAnalysisPanel(
              notas: _notasSAPVinculadas,
              currentEscopo: _tarefaController.text,
              currentObservacoes: _observacoesController.text,
              currentHoras: _horasPrevistas,
              onUsarEscopo: (novoEscopo) {
                setState(() {
                  _tarefaController.text = novoEscopo;
                  _tarefa = novoEscopo;
                });
              },
              onUsarDiagnostico: (novoDiag) {
                setState(() {
                  _observacoesController.text = novoDiag;
                  _observacoes = novoDiag;
                });
              },
              onUsarEstimativa: (horas) {
                setState(() {
                  _horasPrevistas = horas;
                });
              },
              onAbrirWorkspace: (nota) async {
                await NotaAnaliseWorkspace.abrir(
                  context,
                  nota: nota,
                );
              },
            ),
        ],
      ),
    );
  }

  String _formatDateNotaSAP(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // Retorna a cor do avatar baseada no status do usuário da nota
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
    if (status.contains('EMAM')) return Colors.yellow;

    // ANLS - Azul
    if (status.contains('ANLS')) return Colors.blue;

    // Padrão: cinza
    return Colors.grey;
  }

  // Retorna a cor do texto do avatar baseada no status do usuário da nota
  Color _getStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;

    final status = statusUsuario.toUpperCase();

    // Para EMAM (amarelo), usar texto preto para melhor contraste
    if (status.contains('EMAM')) return Colors.black;

    // Para os outros, usar texto branco
    return Colors.white;
  }

  List<String> _obterNomesLocaisTarefa() {
    final locais = <String>{};

    // 1. Locais selecionados nos dropdowns do formulário
    for (final l in _locaisSelecionados) {
      if (l != null && l.local.trim().isNotEmpty) {
        locais.add(l.local.trim());
      }
    }

    // 2. Do objeto task original
    final taskLocais = widget.task?.locais;
    if (taskLocais != null) {
      for (final l in taskLocais) {
        if (l.trim().isNotEmpty) locais.add(l.trim());
      }
    }

    // 3. Da string _local
    final localStr = _local;
    if (localStr != null && localStr.trim().isNotEmpty) {
      for (final part in localStr.split(',')) {
        final p = part.trim();
        if (p.isNotEmpty) locais.add(p);
      }
    }

    // 4. Dos IDs selecionados procurando na lista de locais disponíveis
    for (final id in _selectedLocalIds) {
      final match = _locaisList.where((l) => l.id == id).firstOrNull;
      if (match != null && match.local.trim().isNotEmpty) {
        locais.add(match.local.trim());
      }
    }

    return locais.toList();
  }

  Future<void> _adicionarNotaSAP() async {
    if (widget.task == null || _isAdicionandoNotaSAP) return;
    var repetirConsulta = false;
    setState(() {
      _isAdicionandoNotaSAP = true;
      _avisoAdicionarNotaSAP = null;
    });
    try {
      final (todasNotas, notasVinculadas) = await (
        _notaSAPService.getAllNotas(limit: 1000, propagarErro: true),
        _notaSAPService.getNotasPorTarefa(widget.task!.id),
      ).wait;
      if (!mounted) return;

      var notasElegiveis = todasNotas.where((n) {
        final status = n.statusSistema?.toUpperCase() ?? '';
        return !status.contains('MSEN');
      }).toList();

      // Restringir ao mesmo local da tarefa, se houver locais definidos
      final locaisTarefa = _obterNomesLocaisTarefa();
      if (locaisTarefa.isNotEmpty) {
        final localSet = locaisTarefa
            .map((l) => l.trim().toLowerCase())
            .where((l) => l.isNotEmpty)
            .toSet();
        notasElegiveis = notasElegiveis.where((n) {
          final notaLocalRaw = (n.local ?? n.localInstalacao ?? '')
              .trim()
              .toLowerCase();
          if (notaLocalRaw.isEmpty) return false;
          return localSet.any(
            (loc) => notaLocalRaw.contains(loc) || loc.contains(notaLocalRaw),
          );
        }).toList();
      }

      final vinculadas = notasVinculadas.map((nota) => nota.id).toSet();
      final notasDisponiveis = notasElegiveis
          .where((nota) => !vinculadas.contains(nota.id))
          .toList();
      setState(() {
        _notasSAPVinculadas = notasVinculadas;
        if (notasDisponiveis.isEmpty) {
          _avisoAdicionarNotaSAP = notasElegiveis.isNotEmpty
              ? 'Todas as notas elegíveis encontradas já estão vinculadas a esta tarefa.'
              : locaisTarefa.isEmpty
                  ? 'Nenhuma nota elegível encontrada.'
                  : 'Nenhuma nota elegível encontrada para os locais da tarefa.';
        }
      });
      if (notasDisponiveis.isEmpty) return;

      // Mostrar diálogo melhorado para selecionar nota(s)
      final notasSelecionadas = await showDialog<List<NotaSAP>>(
        context: context,
        builder: (context) => NotaSAPSelectionDialog(
          notas: notasDisponiveis,
          title: 'Selecionar Nota(s) SAP',
          taskTarefa: widget.task?.tarefa,
        ),
      );

      if (mounted && notasSelecionadas != null && notasSelecionadas.isNotEmpty) {
        try {
          // Vincular todas as notas selecionadas
          for (final nota in notasSelecionadas) {
            await _notaSAPService.vincularNotaATarefa(widget.task!.id, nota.id);
          }
          await _loadNotasSAP();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  notasSelecionadas.length == 1
                      ? 'Nota ${notasSelecionadas.first.nota} vinculada com sucesso'
                      : '${notasSelecionadas.length} notas vinculadas com sucesso',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular nota: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (_) {
      if (mounted) {
        repetirConsulta = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Adicionar Nota SAP'),
            content: const Text('Não foi possível carregar as notas SAP.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ) ?? false;
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAdicionandoNotaSAP = false;
        });
      } else {
        _isAdicionandoNotaSAP = false;
      }
    }
    if (repetirConsulta && mounted) await _adicionarNotaSAP();
  }

  Future<void> _removerTodosVinculos<T>({
    required String tituloPlural,
    required List<T> itens,
    required Future<void> Function(T item) desvincular,
    required Future<void> Function() recarregar,
    required VoidCallback limparLocal,
    bool somenteFiltradas = false,
    String? labelBotaoConfirmar,
  }) async {
    if (itens.isEmpty) return;

    final confirmActionLabel = labelBotaoConfirmar ??
        (somenteFiltradas ? 'Remover Filtradas' : 'Remover Todas');
    final mensagemConfirmacao = somenteFiltradas
        ? 'Deseja remover as ${itens.length} $tituloPlural exibidas no filtro atual? Os demais vínculos serão mantidos.'
        : 'Deseja remover todas as ${itens.length} $tituloPlural vinculadas a esta tarefa?';

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Remoção em Massa'),
        content: Text(mensagemConfirmacao),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(confirmActionLabel),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    if (widget.task == null) {
      setState(limparLocal);
      return;
    }

    int removidas = 0;
    int erros = 0;
    for (final item in List<T>.from(itens)) {
      try {
        await desvincular(item);
        removidas++;
      } catch (e) {
        erros++;
        debugPrint('⚠️ Erro ao desvincular item ($tituloPlural): $e');
      }
    }

    await recarregar();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            erros == 0
                ? '$removidas $tituloPlural removidas com sucesso'
                : '$removidas $tituloPlural removidas ($erros com erro)',
          ),
          backgroundColor: erros == 0 ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  Future<void> _removerTodasNotasSAP() {
    final notasAlvo = filtrarVinculadasPorStatus(
      _notasSAPVinculadas,
      _filtroNotasVinculadas,
      (n) => n.estaAberta,
    );
    final idsAlvo = notasAlvo.map((n) => n.id).toSet();
    final filtrando = _filtroNotasVinculadas != FiltroStatusVinculadas.todas;
    final labelConfirmar = switch (_filtroNotasVinculadas) {
      FiltroStatusVinculadas.todas => 'Remover Todas',
      FiltroStatusVinculadas.abertas => 'Remover Em aberto',
      FiltroStatusVinculadas.concluidas => 'Remover Concluídas',
    };
    return _removerTodosVinculos<NotaSAP>(
      tituloPlural: 'notas SAP',
      itens: notasAlvo,
      somenteFiltradas: filtrando,
      labelBotaoConfirmar: labelConfirmar,
      desvincular: (n) =>
          _notaSAPService.desvincularNotaDeTarefa(widget.task!.id, n.id),
      recarregar: () async {
        await _loadNotasSAP();
        await _loadOrdens();
      },
      limparLocal: () {
        if (!filtrando) {
          _notasSAPVinculadas.clear();
          _selectedNotasGrupoIds.clear();
          return;
        }
        _notasSAPVinculadas.removeWhere((n) => idsAlvo.contains(n.id));
        _selectedNotasGrupoIds.removeAll(idsAlvo);
      },
    );
  }

  Future<void> _removerTodasOrdens() {
    final ordensAlvo = filtrarVinculadasPorStatus(
      _ordensVinculadas,
      _filtroOrdensVinculadas,
      (o) => o.estaAberta,
    );
    final idsAlvo = ordensAlvo.map((o) => o.id).toSet();
    final filtrando = _filtroOrdensVinculadas != FiltroStatusVinculadas.todas;
    final labelConfirmar = switch (_filtroOrdensVinculadas) {
      FiltroStatusVinculadas.todas => 'Remover Todas',
      FiltroStatusVinculadas.abertas => 'Remover Em aberto',
      FiltroStatusVinculadas.concluidas => 'Remover Concluídas',
    };
    return _removerTodosVinculos<Ordem>(
      tituloPlural: 'ordens',
      itens: ordensAlvo,
      somenteFiltradas: filtrando,
      labelBotaoConfirmar: labelConfirmar,
      desvincular: (o) =>
          _ordemService.desvincularOrdemDeTarefa(widget.task!.id, o.id),
      recarregar: _loadOrdens,
      limparLocal: () {
        if (!filtrando) {
          _ordensVinculadas.clear();
          return;
        }
        _ordensVinculadas.removeWhere((o) => idsAlvo.contains(o.id));
      },
    );
  }

  Future<void> _removerTodasATs() => _removerTodosVinculos<AT>(
        tituloPlural: 'ATs',
        itens: _atsVinculadas,
        desvincular: (a) =>
            _atService.desvincularATDeTarefa(widget.task!.id, a.id),
        recarregar: _loadATs,
        limparLocal: () => _atsVinculadas.clear(),
      );

  Future<void> _removerTodasSIs() => _removerTodosVinculos<SI>(
        tituloPlural: 'SIs',
        itens: _sisVinculadas,
        desvincular: (s) =>
            _siService.desvincularSITarefa(widget.task!.id, s.id),
        recarregar: _loadSIs,
        limparLocal: () => _sisVinculadas.clear(),
      );

  Future<void> _removerNotaSAP(NotaSAP nota) async {
    if (widget.task == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Remoção'),
        content: Text('Deseja remover a nota ${nota.nota} desta tarefa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remover'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _notaSAPService.desvincularNotaDeTarefa(widget.task!.id, nota.id);
        await _loadNotasSAP();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Nota ${nota.nota} removida com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao remover nota: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _visualizarNotaSAP(NotaSAP nota) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Nota SAP: ${nota.nota}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInfoRowNotaSAP('Tipo', nota.tipo),
              _buildInfoRowNotaSAP('Prioridade', nota.textPrioridade),
              _buildInfoRowNotaSAP('Descrição', nota.descricao),
              _buildInfoRowNotaSAP('Local', nota.localInstalacao),
              _buildInfoRowNotaSAP('Sala', nota.sala),
              _buildInfoRowNotaSAP('Equipamento', nota.equipamento),
              _buildInfoRowNotaSAP('Status Sistema', nota.statusSistema),
              _buildInfoRowNotaSAP('Status Usuário', nota.statusUsuario),
              _buildInfoRowNotaSAP('Centro', nota.centro),
              _buildInfoRowNotaSAP('Executor', nota.denominacaoExecutor),
              if (nota.criadoEm != null)
                _buildInfoRowNotaSAP(
                  'Criado em',
                  _formatDateNotaSAP(nota.criadoEm!),
                ),
              if (nota.inicioDesejado != null)
                _buildInfoRowNotaSAP(
                  'Início Desejado',
                  _formatDateNotaSAP(nota.inicioDesejado!),
                ),
              if (nota.conclusaoDesejada != null)
                _buildInfoRowNotaSAP(
                  'Conclusão Desejada',
                  _formatDateNotaSAP(nota.conclusaoDesejada!),
                ),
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

  // Métodos para Ordens Vinculadas
  Future<void> _loadOrdens() async {
    if (widget.task == null) {
      print('⚠️ _loadOrdens: widget.task é null, não carregando');
      return;
    }

    if (!mounted) return;
    print('📋 Carregando ordens para tarefa ${widget.task!.id}...');
    setState(() {
      _isLoadingOrdens = true;
    });

    try {
      final ordens = await _ordemService.getOrdensPorTarefa(widget.task!.id);
      print('✅ Carregadas ${ordens.length} ordens vinculadas');
      if (!mounted) return;
      setState(() {
        _ordensVinculadas = ordens;
        _isLoadingOrdens = false;
      });
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar ordens: $e');
      print('   Stack trace: $stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoadingOrdens = false;
      });
    }
  }

  Future<void> _adicionarOrdem() async {
    if (widget.task == null) return;

    setState(() {
      _isAdicionandoOrdem = true;
    });

    try {
      final todasOrdens = await _ordemService.getAllOrdens(
        limit: null,
        offset: null,
        apenasAbertas: true,
      );
      // Considerar apenas ordens abertas (já filtradas no serviço)
      final ordensDisponiveis = todasOrdens
          .where((o) => !_ordensVinculadas.any((v) => v.id == o.id))
          .toList();

      if (ordensDisponiveis.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Todas as ordens já estão vinculadas ou não há ordens disponíveis',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Usar o diálogo de seleção de ordens
      final locaisTarefa = _obterNomesLocaisTarefa();
      final localPrincipal = locaisTarefa.isNotEmpty ? locaisTarefa.first : null;

      final ordensSelecionadas = await showDialog<List<Ordem>>(
        context: context,
        builder: (context) => OrdemSelectionDialog(
          ordens: ordensDisponiveis,
          title: 'Selecionar Ordem',
          taskTarefa: widget.task?.tarefa ?? _tarefa,
          taskLocal: localPrincipal,
        ),
      );

      if (ordensSelecionadas != null && ordensSelecionadas.isNotEmpty) {
        try {
          for (final ordem in ordensSelecionadas) {
            await _ordemService.vincularOrdemATarefa(widget.task!.id, ordem.id);
          }
          await _loadOrdens();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${ordensSelecionadas.length} ordem(ns) vinculada(s) com sucesso',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular ordem(ns): $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao adicionar ordem: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAdicionandoOrdem = false;
        });
      } else {
        _isAdicionandoOrdem = false;
      }
    }
  }

  Future<void> _removerOrdem(Ordem ordem) async {
    if (widget.task == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Remoção'),
        content: Text('Deseja remover a ordem ${ordem.ordem} desta tarefa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remover'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _ordemService.desvincularOrdemDeTarefa(widget.task!.id, ordem.id);
        await _loadOrdens();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ordem ${ordem.ordem} removida com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao remover ordem: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildOrdensSection() {
    final ordensFiltradas = filtrarVinculadasPorStatus(
      _ordensVinculadas,
      _filtroOrdensVinculadas,
      (o) => o.estaAberta,
    );
    final ordensTitle = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Ordens Vinculadas',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (_ordensVinculadas.isNotEmpty)
          VinculadasStatusBadges(
            total: _ordensVinculadas.length,
            emAberto: _ordensVinculadas.where((o) => o.estaAberta).length,
            concluidas: _ordensVinculadas.where((o) => o.estaConcluida).length,
            darkBackground: false,
            filtroAtivo: _filtroOrdensVinculadas,
            onFiltroChanged: (f) => setState(() => _filtroOrdensVinculadas = f),
          ),
      ],
    );
    final addOrdemButton = ElevatedButton.icon(
      onPressed: _isAdicionandoOrdem ? null : () => _adicionarOrdem(),
      icon: const Icon(Icons.add),
      label: _isAdicionandoOrdem
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Adicionar Ordem'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : TFPrimitiveColors.blue700,
        foregroundColor: Colors.white,
      ),
    );
    final removeOrdensLabel = switch (_filtroOrdensVinculadas) {
      FiltroStatusVinculadas.todas => 'Remover Todas',
      FiltroStatusVinculadas.abertas =>
        'Remover Em aberto (${ordensFiltradas.length})',
      FiltroStatusVinculadas.concluidas =>
        'Remover Concluídas (${ordensFiltradas.length})',
    };
    final removeOrdensButton = OutlinedButton.icon(
      key: const ValueKey('task_form_remover_ordens_btn'),
      onPressed: () => _removerTodasOrdens(),
      icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
      label: Text(removeOrdensLabel, style: const TextStyle(color: Colors.red)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.red),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSapSectionHeader(
            title: ordensTitle,
            actions: [
              addOrdemButton,
              if (ordensFiltradas.isNotEmpty) removeOrdensButton,
            ],
            legacyRow: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: ordensTitle),
                addOrdemButton,
                if (ordensFiltradas.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  removeOrdensButton,
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingOrdens)
            const Center(child: CircularProgressIndicator())
          else if (_ordensVinculadas.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.tfColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tfColors.borderDefault),
              ),
              child: Column(
                children: [
                  Icon(Icons.receipt_long, size: 48, color: context.tfColors.textMuted),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhuma ordem vinculada',
                    style: TextStyle(fontSize: 14, color: context.tfColors.textSecondary),
                  ),
                ],
              ),
            )
          else if (ordensFiltradas.isEmpty)
            VinculadasFiltroVazioState(
              mensagem: _filtroOrdensVinculadas == FiltroStatusVinculadas.abertas
                  ? 'Nenhuma ordem em aberto vinculada.'
                  : 'Nenhuma ordem concluída vinculada.',
              onMostrarTodas: () => setState(
                () => _filtroOrdensVinculadas = FiltroStatusVinculadas.todas,
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ordensFiltradas.length,
              itemBuilder: (context, index) {
                final ordem = ordensFiltradas[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          ordem.statusSistema?.contains('ABER') == true
                          ? Colors.orange
                          : ordem.statusSistema?.contains('LIB') == true
                          ? Colors.green
                          : Colors.grey,
                      child: Text(
                        ordem.tipo ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(child: Text('Ordem: ${ordem.ordem}')),
                        IconButton(
                          icon: const Icon(
                            Icons.copy,
                            size: 18,
                            color: Colors.blue,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () async {
                            await ClipboardHelper.copyAndNotify(
                              context,
                              ordem.ordem,
                              successMessage: 'Ordem copiada!',
                              errorMessage: 'Não foi possível copiar a ordem.',
                              duration: const Duration(seconds: 1),
                            );
                          },
                          tooltip: 'Copiar ordem',
                        ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ordem.textoBreve != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              ordem.textoBreve!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (ordem.localInstalacao != null || ordem.local != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Local: ${ordem.localInstalacao ?? ordem.local}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        if (ordem.sala != null && ordem.sala!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Sala: ${ordem.sala}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        if (ordem.tolerancia != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Tolerância: ${_formatDateOrdem(ordem.tolerancia!)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _removerOrdem(ordem),
                    ),
                    onTap: () => _visualizarOrdem(ordem),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  String _formatDateOrdem(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _visualizarOrdem(Ordem ordem) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ordem: ${ordem.ordem}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInfoRowNotaSAP('Tipo', ordem.tipo),
              _buildInfoRowNotaSAP('Status Sistema', ordem.statusSistema),
              _buildInfoRowNotaSAP('Status Usuário', ordem.statusUsuario),
              _buildInfoRowNotaSAP('Texto Breve', ordem.textoBreve),
              _buildInfoRowNotaSAP('Denominação Local', ordem.denominacaoLocalInstalacao),
              _buildInfoRowNotaSAP('Denominação Objeto', ordem.denominacaoObjeto),
              _buildInfoRowNotaSAP('Local Instalação', ordem.localInstalacao),
              _buildInfoRowNotaSAP('Sala', ordem.sala),
              _buildInfoRowNotaSAP('Local', ordem.local),
              if (ordem.tolerancia != null)
                _buildInfoRowNotaSAP('Tolerância', _formatDateOrdem(ordem.tolerancia!)),
              _buildInfoRowNotaSAP('Código SI', ordem.codigoSI),
              _buildInfoRowNotaSAP('GPM', ordem.gpm),
              if (ordem.inicioBase != null)
                _buildInfoRowNotaSAP('Início Base', _formatDateOrdem(ordem.inicioBase!)),
              if (ordem.fimBase != null)
                _buildInfoRowNotaSAP('Fim Base', _formatDateOrdem(ordem.fimBase!)),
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

  // Métodos para ATs Vinculadas
  Future<void> _loadATs() async {
    if (widget.task == null) {
      print('⚠️ _loadATs: widget.task é null, não carregando');
      return;
    }

    if (!mounted) return;
    print('📋 Carregando ATs para tarefa ${widget.task!.id}...');
    setState(() {
      _isLoadingATs = true;
    });

    try {
      final ats = await _atService.getATsPorTarefa(widget.task!.id);
      print('✅ Carregadas ${ats.length} ATs vinculadas');
      if (!mounted) return;
      setState(() {
        _atsVinculadas = ats;
        _isLoadingATs = false;
      });
    } catch (e, stackTrace) {
      print('❌ Erro ao carregar ATs: $e');
      print('   Stack trace: $stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoadingATs = false;
      });
    }
  }

  Future<void> _adicionarAT() async {
    if (widget.task == null) return;

    setState(() {
      _isAdicionandoAT = true;
    });

    try {
      // Buscar todas as ATs (já filtradas por centro de trabalho no serviço)
      final todasATs = await _atService.getAllATs(limit: 1000, offset: null);

      final atsDisponiveis = todasATs
          .where((at) => !_atsVinculadas.any((v) => v.id == at.id))
          .toList();

      if (atsDisponiveis.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Todas as ATs já estão vinculadas ou não há ATs disponíveis',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Usar o diálogo de seleção de ATs
      final locaisTarefa = _obterNomesLocaisTarefa();
      final localPrincipal = locaisTarefa.isNotEmpty ? locaisTarefa.first : null;

      final atsSelecionadas = await showDialog<List<AT>>(
        context: context,
        builder: (context) => ATSelectionDialog(
          ats: atsDisponiveis,
          title: 'Selecionar AT',
          taskTarefa: widget.task?.tarefa ?? _tarefa,
          taskLocal: localPrincipal,
        ),
      );

      if (atsSelecionadas != null && atsSelecionadas.isNotEmpty) {
        try {
          for (final at in atsSelecionadas) {
            await _atService.vincularATATarefa(widget.task!.id, at.id);
          }
          await _loadATs();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${atsSelecionadas.length} AT(s) vinculada(s) com sucesso',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular AT(s): $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao adicionar AT: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAdicionandoAT = false;
        });
      } else {
        _isAdicionandoAT = false;
      }
    }
  }

  Future<void> _removerAT(AT at) async {
    if (widget.task == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Remoção'),
        content: Text('Deseja remover a AT ${at.autorzTrab} desta tarefa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remover'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _atService.desvincularATDeTarefa(widget.task!.id, at.id);
        await _loadATs();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('AT ${at.autorzTrab} removida com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao remover AT: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildATsSection() {
    const atsTitle = Text(
      'ATs Vinculadas',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    );
    final addAtButton = ElevatedButton.icon(
      onPressed: _isAdicionandoAT ? null : () => _adicionarAT(),
      icon: const Icon(Icons.add),
      label: _isAdicionandoAT
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Adicionar AT'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : TFPrimitiveColors.blue700,
        foregroundColor: Colors.white,
      ),
    );
    final removeAtsButton = OutlinedButton.icon(
      onPressed: () => _removerTodasATs(),
      icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
      label: const Text('Remover Todas', style: TextStyle(color: Colors.red)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.red),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSapSectionHeader(
            title: atsTitle,
            actions: [
              addAtButton,
              if (_atsVinculadas.isNotEmpty) removeAtsButton,
            ],
            legacyRow: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                atsTitle,
                addAtButton,
                if (_atsVinculadas.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  removeAtsButton,
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingATs)
            const Center(child: CircularProgressIndicator())
          else if (_atsVinculadas.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.tfColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tfColors.borderDefault),
              ),
              child: Column(
                children: [
                  Icon(Icons.assignment, size: 48, color: context.tfColors.textMuted),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhuma AT vinculada',
                    style: TextStyle(fontSize: 14, color: context.tfColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _atsVinculadas.length,
              itemBuilder: (context, index) {
                final at = _atsVinculadas[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          at.statusSistema?.contains('ABER') == true
                          ? Colors.orange
                          : at.statusSistema?.contains('LIB') == true
                          ? Colors.green
                          : Colors.grey,
                      child: Text(
                        at.statusSistema?.substring(0, 1) ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text('AT: ${at.autorzTrab}'),
                    subtitle: Text(at.textoBreve ?? '-'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _removerAT(at),
                    ),
                    onTap: () {
                      // Mostrar detalhes da AT
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text('AT: ${at.autorzTrab}'),
                          content: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildInfoRowAT('Texto Breve', at.textoBreve),
                                _buildInfoRowAT('Local', at.localInstalacao),
                                _buildInfoRowAT(
                                  'Status Sistema',
                                  at.statusSistema,
                                ),
                                _buildInfoRowAT(
                                  'Status Usuário',
                                  at.statusUsuario,
                                ),
                                _buildInfoRowAT(
                                  'Centro de Trabalho',
                                  at.cntrTrab,
                                ),
                                if (at.dataInicio != null)
                                  _buildInfoRowAT(
                                    'Data Início',
                                    _formatDateAT(at.dataInicio!),
                                  ),
                                if (at.dataFim != null)
                                  _buildInfoRowAT(
                                    'Data Fim',
                                    _formatDateAT(at.dataFim!),
                                  ),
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
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRowAT(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value ?? '-')),
        ],
      ),
    );
  }

  String _formatDateAT(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Widget _buildInfoRowNotaSAP(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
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
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  // Métodos para SIs Vinculadas
  Future<void> _loadSIs() async {
    if (widget.task == null) {
      print('⚠️ _loadSIs: widget.task é null, não carregando');
      return;
    }

    if (!mounted) return;

    print('📋 Carregando SIs para tarefa ${widget.task!.id}...');

    try {
      setState(() {
        _isLoadingSIs = true;
      });

      final sis = await _siService.getSIsPorTarefa(widget.task!.id);
      print('✅ Carregadas ${sis.length} SIs vinculadas');

      if (mounted) {
        setState(() {
          _sisVinculadas = sis;
          _isLoadingSIs = false;
        });
      }
    } catch (e) {
      print('❌ Erro ao carregar SIs: $e');
      if (mounted) {
        setState(() {
          _isLoadingSIs = false;
        });
      }
    }
  }

  Future<void> _adicionarSI() async {
    if (widget.task == null) return;

    setState(() {
      _isAdicionandoSI = true;
    });

    try {
      // Buscar todas as SIs (já filtradas por centro de trabalho no serviço)
      final todasSIs = await _siService.getAllSIs(limit: 1000);

      final sisDisponiveis = todasSIs
          .where((si) => !_sisVinculadas.any((v) => v.id == si.id))
          .toList();

      if (sisDisponiveis.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Todas as SIs já estão vinculadas ou não há SIs disponíveis',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Usar o diálogo de seleção de SIs
      final locaisTarefa = _obterNomesLocaisTarefa();
      final localPrincipal = locaisTarefa.isNotEmpty ? locaisTarefa.first : null;

      final sisSelecionadas = await showDialog<List<SI>>(
        context: context,
        builder: (context) => SISelectionDialog(
          sis: sisDisponiveis,
          title: 'Selecionar SI',
          taskTarefa: widget.task?.tarefa ?? _tarefa,
          taskLocal: localPrincipal,
          taskLocais: locaisTarefa,
        ),
      );

      if (sisSelecionadas != null && sisSelecionadas.isNotEmpty) {
        try {
          for (final si in sisSelecionadas) {
            await _siService.vincularSITarefa(widget.task!.id, si.id);
          }
          await _loadSIs();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${sisSelecionadas.length} SI(s) vinculada(s) com sucesso',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Erro ao vincular SI(s): $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao buscar SIs: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAdicionandoSI = false;
        });
      } else {
        _isAdicionandoSI = false;
      }
    }
  }

  Future<void> _removerSI(SI si) async {
    if (widget.task == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Remoção'),
        content: Text('Deseja remover a SI ${si.solicitacao} desta tarefa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remover', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _siService.desvincularSITarefa(widget.task!.id, si.id);
        await _loadSIs();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('SI ${si.solicitacao} removida com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao remover SI: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildSIsSection() {
    const sisTitle = Text(
      'SIs Vinculadas',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    );
    final addSiButton = ElevatedButton.icon(
      onPressed: _isAdicionandoSI ? null : () => _adicionarSI(),
      icon: const Icon(Icons.add),
      label: _isAdicionandoSI
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Adicionar SI'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : TFPrimitiveColors.blue700,
        foregroundColor: Colors.white,
      ),
    );
    final removeSisButton = OutlinedButton.icon(
      onPressed: () => _removerTodasSIs(),
      icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
      label: const Text('Remover Todas', style: TextStyle(color: Colors.red)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.red),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSapSectionHeader(
            title: sisTitle,
            actions: [
              addSiButton,
              if (_sisVinculadas.isNotEmpty) removeSisButton,
            ],
            legacyRow: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                sisTitle,
                addSiButton,
                if (_sisVinculadas.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  removeSisButton,
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingSIs)
            const Center(child: CircularProgressIndicator())
          else if (_sisVinculadas.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.tfColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tfColors.borderDefault),
              ),
              child: Column(
                children: [
                  Icon(Icons.description, size: 48, color: context.tfColors.textMuted),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhuma SI vinculada',
                    style: TextStyle(fontSize: 14, color: context.tfColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _sisVinculadas.length,
              itemBuilder: (context, index) {
                final si = _sisVinculadas[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: si.statusSistema?.contains('CRI') == true
                          ? Colors.orange
                          : si.statusSistema?.contains('PREP') == true
                          ? Colors.green
                          : Colors.grey,
                      child: Text(
                        si.statusSistema?.substring(0, 1) ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text('SI: ${si.solicitacao}'),
                    subtitle: Text(si.textoBreve ?? '-'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _removerSI(si),
                    ),
                    onTap: () {
                      // Mostrar detalhes da SI
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text('SI: ${si.solicitacao}'),
                          content: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildInfoRowSI('Texto Breve', si.textoBreve),
                                _buildInfoRowSI('Local', si.localInstalacao),
                                _buildInfoRowSI(
                                  'Status Sistema',
                                  si.statusSistema,
                                ),
                                _buildInfoRowSI(
                                  'Status Usuário',
                                  si.statusUsuario,
                                ),
                                _buildInfoRowSI('Tipo', si.tipo),
                                _buildInfoRowSI(
                                  'Centro de Trabalho',
                                  si.cntrTrab,
                                ),
                                if (si.dataInicio != null)
                                  _buildInfoRowSI(
                                    'Data Início',
                                    _formatDateSI(si.dataInicio!),
                                  ),
                                if (si.dataFim != null)
                                  _buildInfoRowSI(
                                    'Data Fim',
                                    _formatDateSI(si.dataFim!),
                                  ),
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
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRowSI(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value ?? '-')),
        ],
      ),
    );
  }

  String _formatDateSI(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // Método auxiliar para construir Tab com badge
  Widget _buildTabWithBadge({
    required IconData icon,
    required String label,
    required int count,
    required BuildContext context,
  }) {
    final isDesktop = Responsive.isDesktop(context);
    final iconSize = isDesktop ? 20.0 : 18.0;
    final fontSize = isDesktop ? 13.0 : 11.0;

    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: iconSize),
          SizedBox(width: isDesktop ? 6 : 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(fontSize: fontSize),
            ),
          ),
          if (count > 0) ...[
            SizedBox(width: isDesktop ? 4 : 3),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: count > 9
                    ? (isDesktop ? 5 : 4)
                    : (isDesktop ? 6 : 5),
                vertical: 1,
              ),
              constraints: BoxConstraints(minWidth: isDesktop ? 18.0 : 16.0),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count > 99 ? '99+' : count.toString(),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isDesktop ? 9.0 : 8.0,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Método para construir o conteúdo do grupo SAP
  Widget _buildSAPGroupContent() {
    if (widget.task == null) {
      final colors = context.tfColors;
      final siOrigem = widget.siOrigem;
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.borderDefault),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.inventory_2, size: 64, color: colors.textMuted),
              const SizedBox(height: 16),
              if (siOrigem != null) ...[
                Text(
                  'SI de origem · ${siOrigem.solicitacao}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                siOrigem == null
                    ? 'Itens SAP podem ser vinculados após criar a tarefa'
                    : 'O vínculo com esta SI será tentado após criar a tarefa.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: colors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    // Mostrar o conteúdo baseado na sub-tab selecionada
    switch (_sapSubTab) {
      case 'notas':
        return _buildNotasSAPSection();
      case 'ordens':
        return _buildOrdensSection();
      case 'ats':
        return _buildATsSection();
      case 'sis':
        return _buildSIsSection();
      default:
        return _buildNotasSAPSection();
    }
  }

  // Método para construir a tab do grupo SAP
  Widget _buildSAPGroupTab(
    BuildContext context, {
    required bool useClaroLayout,
    required bool isWideTab,
    required bool isScrollable,
    required double tabFontSize,
    required double? tabHeight,
  }) {
    final totalCount =
        _notasSAPVinculadas.length +
        _ordensVinculadas.length +
        _atsVinculadas.length +
        _sisVinculadas.length;
    final sapLabel = Text(
      'SAP',
      softWrap: false,
      maxLines: 1,
      overflow: useClaroLayout ? TextOverflow.fade : TextOverflow.clip,
      style: TextStyle(fontSize: tabFontSize),
    );

    return Tab(
      height: tabHeight,
      child: Builder(
        builder: (tabContext) => PopupMenuButton<String>(
          offset: const Offset(0, 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(Icons.inventory_2, size: isWideTab ? 20.0 : 18.0),
                  if (totalCount > 0)
                    Positioned(
                      right: -6,
                      top: -6,
                      child: Container(
                        width: useClaroLayout ? null : (isWideTab ? 14.0 : 12.0),
                        height: useClaroLayout ? null : (isWideTab ? 14.0 : 12.0),
                        constraints: useClaroLayout
                            ? BoxConstraints(
                                minWidth: isWideTab ? 14.0 : 12.0,
                                minHeight: isWideTab ? 14.0 : 12.0,
                              )
                            : null,
                        padding: useClaroLayout
                            ? const EdgeInsets.symmetric(horizontal: 2)
                            : null,
                        decoration: useClaroLayout
                            ? BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(999),
                              )
                            : const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                        child: Center(
                          widthFactor: useClaroLayout ? 1.0 : null,
                          heightFactor: useClaroLayout ? 1.0 : null,
                          child: Text(
                            totalCount > 9 ? '9+' : totalCount.toString(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isWideTab ? 8.0 : 7.0,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(width: isWideTab ? 6 : 4),
              (useClaroLayout && !isScrollable)
                  ? Flexible(child: sapLabel)
                  : sapLabel,
              SizedBox(width: isWideTab ? 2 : 1),
              Icon(Icons.arrow_drop_down, size: isWideTab ? 16.0 : 14.0),
            ],
          ),
          itemBuilder: (context) {
            final colors = context.tfColors;
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final itemIconColor = isDark ? colors.info : colors.primary;
            return [
            PopupMenuItem<String>(
              value: 'notas',
              child: Row(
                children: [
                  Icon(
                    Icons.description,
                    size: 20,
                    color: itemIconColor,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Notas SAP', style: TextStyle(fontSize: 14)),
                  ),
                  if (_notasSAPVinculadas.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _notasSAPVinculadas.length > 99
                            ? '99+'
                            : _notasSAPVinculadas.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'ordens',
              child: Row(
                children: [
                  Icon(
                    Icons.receipt_long,
                    size: 20,
                    color: itemIconColor,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Ordens', style: TextStyle(fontSize: 14)),
                  ),
                  if (_ordensVinculadas.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _ordensVinculadas.length > 99
                            ? '99+'
                            : _ordensVinculadas.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'ats',
              child: Row(
                children: [
                  Icon(
                    Icons.assignment,
                    size: 20,
                    color: itemIconColor,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('ATs', style: TextStyle(fontSize: 14)),
                  ),
                  if (_atsVinculadas.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _atsVinculadas.length > 99
                            ? '99+'
                            : _atsVinculadas.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'sis',
              child: Row(
                children: [
                  Icon(Icons.info, size: 20, color: itemIconColor),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('SIs', style: TextStyle(fontSize: 14)),
                  ),
                  if (_sisVinculadas.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _sisVinculadas.length > 99
                            ? '99+'
                            : _sisVinculadas.length.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ];
          },
          onSelected: (value) {
            setState(() {
              _sapSubTab = value;
              // Calcular o índice correto da tab SAP dinamicamente
              // Tabs: Básicas(0), Respons.(1), Frota(2), Datas(3), Obs.(4), Anexos(5), [PEX/APR(6) se root], SAP(última)
              final sapTabIndex = _isUserRoot ? 7 : 6;
              // Mudar para a tab SAP
              if (sapTabIndex < _tabController.length) {
                _tabController.animateTo(sapTabIndex);
              } else {
                // Fallback: usar o último índice disponível
                _tabController.animateTo(_tabController.length - 1);
              }
            });
          },
        ),
      ),
    );
  }
}
