import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../design_system/taskflow_design_system.dart';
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

class NotasSAPView extends StatefulWidget {
  final String? searchQuery;
  final String? modoVisualizacao;
  final ValueChanged<String>? onModoChange;
  final NotaSapAnaliseService? analiseService;
  final NotaSapTagService? tagService;

  const NotasSAPView({
    super.key,
    this.searchQuery,
    this.modoVisualizacao,
    this.onModoChange,
    this.analiseService,
    this.tagService,
  });

  @override
  State<NotasSAPView> createState() => _NotasSAPViewState();
}

class _NotasSAPViewState extends State<NotasSAPView> {
  final NotaSAPService _service = NotaSAPService();
  final StatusService _statusService = StatusService();
  late final NotaSapAnaliseService _analiseService;
  late final NotaSapTagService _tagService;
  Map<String, List<NotaSapTag>> _tagsMap = {};
  Set<String> _filtroTags = {};
  List<String> _tagsDisponiveisParaFiltro = [];
  Map<String, NotaSapResumoAnalise> _resumosAnalise = {};
  String? _filtroAnaliseStatus; // null = todas, 'sem_analise', 'nao_iniciada', 'em_analise', 'aguardando_informacao', 'concluida', 'cancelada'
  bool _filtroComAnexos = false;
  bool _filtroComComentarios = false;
  bool _filtroComMateriais = false;
  List<NotaSAP> _notas = [];
  List<NotaSAP> _todasNotas = []; // Todas as notas para calcular estatísticas
  Set<String> _notasProgramadasIds = {}; // IDs das notas vinculadas a tarefas
  Map<String, List<Map<String, dynamic>>> _notasProgramadasInfo = {}; // Lista de vinculações por nota
  Map<String, Status> _statusMap = {}; // Mapa de status (codigo -> Status)
  bool _isLoading = false;
  final Set<String> _notasVinculando = {}; // IDs das notas que estão sendo vinculadas
  Set<String> _notasSelecionadas = {}; // IDs das notas selecionadas para vinculação múltipla
  String? _filtroTipoNota = 'abertas'; // null = todas, 'abertas' = abertas, 'concluidas' = concluídas
  String? _filtroProgramacao; // null = todas, 'programadas' = programadas, 'nao_programadas' = não programadas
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
  final int _itensPorPagina = 50;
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
  bool _visualizacaoTabela = false; // false = cards, true = tabela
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
  final AuthServiceSimples _authService = AuthServiceSimples();
  final ExecutorService _executorService = ExecutorService();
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
    if (_filtroAnaliseStatus != null) count++;
    if (_filtroComAnexos) count++;
    if (_filtroComComentarios) count++;
    if (_filtroComMateriais) count++;
    return count;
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
    _analiseService = widget.analiseService ?? NotaSapAnaliseService();
    _tagService = widget.tagService ?? NotaSapTagService();
    _sincronizarScrolls();
    if (widget.modoVisualizacao != null) {
      _modoVisualizacao = widget.modoVisualizacao!;
      _visualizacaoTabela = widget.modoVisualizacao == 'tabela';
    }
    _searchQuery = widget.searchQuery ?? '';
    _loadTaskEditPermission();
    _verificarSegmentoLinhasTransmissao();
    _loadStatus();
    _initAndLoadNotas();
    // No desktop, tabela é o padrão
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Responsive.isDesktop(context)) {
        setState(() {
          _visualizacaoTabela = true;
          _modoVisualizacao = 'tabela';
        });
      } else {
        setState(() {
          _modoVisualizacao = 'cards';
        });
      }
    });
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
      _filtroAnaliseStatus = ScreenFilterCacheService.readNullableString(
        saved,
        'filtroAnaliseStatus',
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
      _filtrosExpandidos = ScreenFilterCacheService.readBool(
        saved,
        'filtrosExpandidos',
      );
    });
    if (_filtrosExpandidos && _opcoesFiltrosEstaoVazias()) {
      _loadFiltros();
    }
  }

  void _saveSavedFilters() {
    ScreenFilterCacheService.instance.saveFilters(_filterCacheKey, {
      'filtroTipoNota': _filtroTipoNota,
      'filtroProgramacao': _filtroProgramacao,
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
      'filtrosExpandidos': _filtrosExpandidos,
    });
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
    // Atualizar busca quando o searchQuery mudar
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() {
        _searchQuery = widget.searchQuery ?? '';
        _paginaAtual = 0;
      });
      _loadNotas();
      _loadTodasNotasParaEstatisticas();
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


  Future<void> _loadNotasProgramadas() async {
    try {
      final mapaVinculos = await _service.carregarMapaVinculosTarefas();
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

  Future<void> _loadFiltros() async {
    // Se já temos notas carregadas, calcular valores dos filtros a partir delas
    // Isso garante que os filtros sejam interdependentes baseados nos dados já filtrados
    if (_todasNotasOrdenadas.isNotEmpty) {
      final localSet = <String>{};
      final salaSet = <String>{};
      final tipoSet = <String>{};
      final notaSet = <String>{};
      final prioridadeSet = <String>{};
      final statusUsuarioSet = <String>{};
      final responsavelSet = <String>{};
      final gpmSet = <String>{};
      final statusTarefaSet = <String>{};
      
      for (var nota in _todasNotasOrdenadas) {
        if (nota.local != null && nota.local!.isNotEmpty) {
          localSet.add(nota.local!);
        }
        if (nota.sala != null && nota.sala!.isNotEmpty) {
          salaSet.add(nota.sala!);
        }
        if (nota.tipo != null && nota.tipo!.isNotEmpty) {
          tipoSet.add(nota.tipo!);
        }
        if (nota.nota.isNotEmpty) {
          notaSet.add(nota.nota);
        }
        if (nota.textPrioridade != null && nota.textPrioridade!.isNotEmpty) {
          prioridadeSet.add(nota.textPrioridade!);
        }
        if (nota.statusUsuario != null && nota.statusUsuario!.isNotEmpty) {
          statusUsuarioSet.add(nota.statusUsuario!);
        }
        if (nota.denominacaoExecutor != null && nota.denominacaoExecutor!.isNotEmpty) {
          responsavelSet.add(nota.denominacaoExecutor!);
        }
        if (nota.gpm != null && nota.gpm!.isNotEmpty) {
          gpmSet.add(nota.gpm!);
        }
        if (nota.tarefaStatus != null && nota.tarefaStatus!.isNotEmpty) {
          statusTarefaSet.add(nota.tarefaStatus!);
        }
      }

      // Considerar também a página atual (_notas) para capturar qualquer status já exibido
      for (var nota in _notas) {
        if (nota.tarefaStatus != null && nota.tarefaStatus!.isNotEmpty) {
          statusTarefaSet.add(nota.tarefaStatus!);
        }
      }
      
      setState(() {
        _locaisDisponiveis = localSet.toList()..sort();
        _salasDisponiveis = salaSet.toList()..sort();
        _tiposDisponiveis = tipoSet.toList()..sort();
        _notasDisponiveis = notaSet.toList()..sort();
        _prioridadesDisponiveis = prioridadeSet.toList()..sort();
      _statusUsuarioDisponiveis = statusUsuarioSet.toList()..sort();
        _responsaveisDisponiveis = responsavelSet.toList()..sort();
        _gpmsDisponiveis = gpmSet.toList()..sort();
      // Somar também os status das tarefas programadas já carregadas
      for (final entry in _notasProgramadasInfo.values) {
        for (final vinc in entry) {
          final tarefa = vinc['tarefa'] as Map<String, dynamic>?;
          final st = tarefa?['status'] as String?;
          if (st != null && st.trim().isNotEmpty) statusTarefaSet.add(st.trim());
        }
      }
      _statusTarefaDisponiveis = statusTarefaSet.toList()..sort();
      });
    } else {
      // Se não temos notas carregadas, buscar do serviço
      try {
        final valores = await _service.getValoresFiltros(
          filtroTipoNota: _filtroTipoNota,
          filtroLocais: _filtroLocais.isNotEmpty ? _filtroLocais.toList() : null,
          filtroSalas: _filtroSalas.isNotEmpty ? _filtroSalas.toList() : null,
          filtroTipos: _filtroTipos.isNotEmpty ? _filtroTipos.toList() : null,
          filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
          filtroPrioridades: _filtroPrioridades.isNotEmpty ? _filtroPrioridades.toList() : null,
          filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty ? _filtroStatusUsuario.toList() : null,
          filtroResponsaveis: _filtroResponsaveis.isNotEmpty ? _filtroResponsaveis.toList() : null,
          filtroGPMs: _filtroGPMs.isNotEmpty ? _filtroGPMs.toList() : null,
        );
        if (!mounted) return;
        setState(() {
          _locaisDisponiveis = valores['local'] ?? [];
          _salasDisponiveis = valores['sala'] ?? [];
          _tiposDisponiveis = valores['tipo'] ?? [];
          _notasDisponiveis = valores['nota'] ?? [];
          _prioridadesDisponiveis = valores['prioridade'] ?? [];
          _statusUsuarioDisponiveis = valores['status_usuario'] ?? [];
          _responsaveisDisponiveis = valores['responsavel'] ?? [];
          _gpmsDisponiveis = valores['gpm'] ?? [];
          _statusTarefaDisponiveis = valores['status_tarefa'] ?? [];
        });
      } catch (e, st) {
        debugPrint('❌ [NotasSAPView] Erro ao carregar opções dos filtros: $e');
        debugPrint('   Stack: $st');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Não foi possível carregar as opções dos filtros. Toque em Filtros novamente para tentar.'),
              backgroundColor: Colors.orange,
              action: SnackBarAction(
                label: 'Tentar',
                onPressed: () => _loadFiltros(),
              ),
            ),
          );
        }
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

  Widget _buildTagsChips(List<NotaSapTag> tags, {bool showEmptyPlaceholder = true}) {
    if (tags.isEmpty) {
      if (!showEmptyPlaceholder) return const SizedBox.shrink();
      return Text('-', style: TextStyle(color: Colors.grey.shade400, fontSize: 12));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const maxVisible = 3;
    final visiveis = tags.take(maxVisible).toList();
    final restantes = tags.skip(maxVisible).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...visiveis.map((tag) {
          final cor = _corDaTag(tag.cor);
          return Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: cor.withAlpha(25),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: cor.withAlpha(90), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: cor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tag.nome,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white.withAlpha(220) : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        if (restantes.isNotEmpty)
          Tooltip(
            message: restantes.map((t) => t.nome).join(', '),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? Colors.white12 : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade400, width: 0.8),
              ),
              child: Text(
                '+${restantes.length}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.grey.shade800,
                ),
              ),
            ),
          ),
      ],
    );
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
    final totalSw = Stopwatch()..start();
    print('⏱ [NotasSAPView] _loadNotas iniciado | pagina=$_paginaAtual | itensPorPagina=$_itensPorPagina');
    
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      // Garantir que as vinculações estejam carregadas para status e filtros de programação
      if (_notasProgramadasIds.isEmpty) {
        await _loadNotasProgramadas();
      }
      final querySw = Stopwatch()..start();
      // Carregar TODAS as notas (sem paginação) para ordenar corretamente
      var todasNotas = await _service.getAllNotas(
        filtroTipoNota: _filtroTipoNota,
        filtroLocais: _filtroLocais.isNotEmpty ? _filtroLocais.toList() : null,
        filtroSalas: _filtroSalas.isNotEmpty ? _filtroSalas.toList() : null,
        filtroTipos: _filtroTipos.isNotEmpty ? _filtroTipos.toList() : null,
        filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
        filtroPrioridades: _filtroPrioridades.isNotEmpty ? _filtroPrioridades.toList() : null,
        filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty ? _filtroStatusUsuario.toList() : null,
        filtroResponsaveis: _filtroResponsaveis.isNotEmpty ? _filtroResponsaveis.toList() : null,
        filtroGPMs: _filtroGPMs.isNotEmpty ? _filtroGPMs.toList() : null,
        limit: null, // Sem limite para carregar todas
        offset: null, // Sem offset
      );

      querySw.stop();
      print('⏱ [NotasSAPView] Query getAllNotas concluída em ${querySw.elapsedMilliseconds}ms | notas=${todasNotas.length}');

      final filterSw = Stopwatch()..start();
      // Aplicar filtro de programação (programadas/não programadas)
      if (_filtroProgramacao != null) {
        todasNotas = todasNotas.where((nota) {
          final isProgramada = _notasProgramadasIds.contains(nota.id);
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
          _resumosAnalise = {
            ..._resumosAnalise,
            ...resumos,
          };

          todasNotas = todasNotas.where((nota) {
            final resumo = _resumosAnalise[nota.id];
            
            if (_filtroAnaliseStatus != null) {
              if (_filtroAnaliseStatus == 'sem_analise') {
                if (resumo != null && resumo.status != NotaAnaliseStatus.naoIniciada) {
                  return false;
                }
              } else if (_filtroAnaliseStatus == 'nao_iniciada') {
                if (resumo != null && resumo.status != NotaAnaliseStatus.naoIniciada) {
                  return false;
                }
              } else {
                final statusStr = resumo?.status.name;
                if (statusStr != _filtroAnaliseStatus) {
                  return false;
                }
              }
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
        } catch (e) {
          print('⚠️ [NotasSAPView] Erro ao carregar resumos para filtro de análise: $e');
        }
      }

      // Aplicar filtro de Tags caso ativo (Requisitos 44, 45, 46, 47, 48)
      if (_filtroTags.isNotEmpty && todasNotas.isNotEmpty) {
        try {
          final idsTodas = todasNotas.map((n) => n.id).toList();
          final tagsMap = await _tagService.buscarTagsEmLote(
            idsTodas,
            forceRefresh: forceRefreshResumos,
          );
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
          print('⚠️ [NotasSAPView] Erro ao aplicar filtro de tags: $e');
        }
      }

      // Aplicar filtros de tarefas vinculadas (Status, Equipes com executores, Executores)
      todasNotas = _aplicarFiltrosTarefasVinculadas(todasNotas);

      filterSw.stop();
      print('⏱ [NotasSAPView] Filtros aplicados em ${filterSw.elapsedMilliseconds}ms | notas=${todasNotas.length}');

      final sortSw = Stopwatch()..start();
      // Ordenar TODAS as notas por prazo: pelos dias restantes em ordem crescente
      // Isso coloca automaticamente:
      // 1. Vencidas (negativas) primeiro: -219, -145, -114, -51 (do mais negativo para o menos negativo)
      // 2. Depois as que ainda não venceram (positivas): 49, 54, 54, 54 (em ordem crescente)
      // 3. Por último as sem prazo (NULL)
      todasNotas.sort((a, b) {
        final diasA = a.diasRestantes;
        final diasB = b.diasRestantes;
        
        // Se ambos são NULL, manter ordem original
        if (diasA == null && diasB == null) return 0;
        
        // Se A é NULL, A vai para o final
        if (diasA == null) return 1;
        
        // Se B é NULL, B vai para o final
        if (diasB == null) return -1;
        
        // Ambos têm prazo - ordenar pelos dias restantes em ordem crescente
        // compareTo já faz: negativos vêm antes de positivos, e ordena corretamente dentro de cada grupo
        return diasA.compareTo(diasB);
      });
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
      countSw.stop();
      print('⏱ [NotasSAPView] Contadores calculados em ${countSw.elapsedMilliseconds}ms');

      // Popular opções de status da tarefa
      _atualizarStatusTarefaDisponiveis();

      final paginationSw = Stopwatch()..start();
      // Aplicar paginação manualmente após ordenação
      final inicio = _paginaAtual * _itensPorPagina;
      final fim = (inicio + _itensPorPagina).clamp(0, todasNotas.length);
      final notas = todasNotas.sublist(inicio, fim);
      paginationSw.stop();
      print('⏱ [NotasSAPView] Paginação aplicada em ${paginationSw.elapsedMilliseconds}ms | página $_paginaAtual: notas ${inicio + 1} a $fim de $total');

      if (!mounted) return;
      final setStateSw = Stopwatch()..start();
      setState(() {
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
      print('❌ DEBUG _loadNotas: Erro: $e');
      print('   Stack trace: $stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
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

  // Aplicar ordenação e paginação nas notas já carregadas
  void _aplicarOrdenacaoEPaginacao() {
    if (_todasNotasOrdenadas.isEmpty) {
      _loadNotas();
      return;
    }

    // Ordenar todas as notas pela coluna selecionada
    _todasNotasOrdenadas.sort((a, b) {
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
          if (diasA == null) return _ordenacaoAscendente ? 1 : -1;
          if (diasB == null) return _ordenacaoAscendente ? -1 : 1;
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

    // Aplicar paginação
    final inicio = _paginaAtual * _itensPorPagina;
    final fim = (inicio + _itensPorPagina).clamp(0, _todasNotasOrdenadas.length);
    final notas = _todasNotasOrdenadas.sublist(inicio, fim);

    setState(() {
      _notas = notas;
    });

    // Atualizar resumos para a nova página
    _carregarResumosNotasVisiveis();
  }

  // Função auxiliar para decodificar bytes como UTF-8
  // O arquivo está em UTF-8, mas pode ter alguns bytes malformados

  Future<void> _loadTodasNotasParaEstatisticas() async {
    try {
      // OTIMIZAÇÃO: Reutilizar notas já carregadas em _loadNotas() se disponíveis
      // Isso evita uma segunda chamada ao getAllNotas que estava duplicando o tempo de carregamento
      List<NotaSAP> todasNotas;
      
      if (_todasNotasOrdenadas.isNotEmpty) {
        // Reutilizar notas já carregadas e filtradas
        todasNotas = List.from(_todasNotasOrdenadas);
        print('⏱ [NotasSAPView] _loadTodasNotasParaEstatisticas: Reutilizando ${todasNotas.length} notas já carregadas');
      } else {
        // Se não há notas carregadas, carregar agora (caso raro)
        print('⏱ [NotasSAPView] _loadTodasNotasParaEstatisticas: Carregando notas (cache vazio)');
        todasNotas = await _service.getAllNotas(
          filtroTipoNota: _filtroTipoNota,
          filtroLocais: _filtroLocais.isNotEmpty ? _filtroLocais.toList() : null,
          filtroTipos: _filtroTipos.isNotEmpty ? _filtroTipos.toList() : null,
          filtroNotas: _filtroNotas.isNotEmpty ? _filtroNotas.toList() : null,
          filtroPrioridades: _filtroPrioridades.isNotEmpty ? _filtroPrioridades.toList() : null,
          filtroStatusUsuario: _filtroStatusUsuario.isNotEmpty ? _filtroStatusUsuario.toList() : null,
          filtroResponsaveis: _filtroResponsaveis.isNotEmpty ? _filtroResponsaveis.toList() : null,
          filtroGPMs: _filtroGPMs.isNotEmpty ? _filtroGPMs.toList() : null,
          limit: null,
          offset: null,
        );

        // Aplicar filtro de programação (programadas/não programadas)
        if (_filtroProgramacao != null) {
          todasNotas = todasNotas.where((nota) {
            final isProgramada = _notasProgramadasIds.contains(nota.id);
            if (_filtroProgramacao == 'programadas') {
              return isProgramada;
            } else if (_filtroProgramacao == 'nao_programadas') {
              return !isProgramada;
            }
            return true;
          }).toList();
        }
      }

      // Aplicar filtros de tarefas vinculadas (Status, Equipes com executores, Executores)
      todasNotas = _aplicarFiltrosTarefasVinculadas(todasNotas);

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
            ButtonSegment(value: null, icon: Icon(Icons.all_inclusive)),
            ButtonSegment(value: 'abertas', icon: Icon(Icons.hourglass_empty)),
            ButtonSegment(value: 'concluidas', icon: Icon(Icons.check_circle)),
          ]
        : const [
            ButtonSegment(value: null, label: Text('Todas')),
            ButtonSegment(value: 'abertas', label: Text('Abertas')),
            ButtonSegment(value: 'concluidas', label: Text('Concluídas')),
          ];
    final programacaoSegments = isCompact
        ? const [
            ButtonSegment(value: null, icon: Icon(Icons.all_inclusive)),
            ButtonSegment(value: 'programadas', icon: Icon(Icons.event_available)),
            ButtonSegment(value: 'nao_programadas', icon: Icon(Icons.event_busy)),
          ]
        : const [
            ButtonSegment(value: null, label: Text('Todas')),
            ButtonSegment(value: 'programadas', label: Text('Programadas')),
            ButtonSegment(value: 'nao_programadas', label: Text('Não Programadas')),
          ];
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // Header com filtros principais (visualização controlada pelo footbar no mobile)
          Container(
            padding: EdgeInsets.all(isCompact ? spacing.sm : spacing.md),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(bottom: BorderSide(color: colors.borderSubtle)),
            ),
            child: Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!isCompact)
                  Text(
                    'Notas SAP',
                    style: typography.sectionTitle,
                  ),
                if (_modoVisualizacao != 'planejamento_macro' && _modoVisualizacao != 'dashboard') ...[
                  SegmentedButton<String?>(
                    segments: tipoNotaSegments,
                    selected: {_filtroTipoNota},
                    onSelectionChanged: (Set<String?> newSelection) {
                      setState(() {
                        _filtroTipoNota = newSelection.first;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    style: SegmentedButton.styleFrom(
                      backgroundColor: colors.surfaceSecondary,
                      selectedBackgroundColor: colors.primary,
                      selectedForegroundColor: Colors.white,
                      foregroundColor: colors.textSecondary,
                      side: BorderSide(color: colors.borderSubtle, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                  ),
                  SegmentedButton<String?>(
                    segments: programacaoSegments,
                    selected: {_filtroProgramacao},
                    onSelectionChanged: (Set<String?> newSelection) {
                      setState(() {
                        _filtroProgramacao = newSelection.first;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    style: SegmentedButton.styleFrom(
                      backgroundColor: colors.surfaceSecondary,
                      selectedBackgroundColor: colors.primary,
                      selectedForegroundColor: Colors.white,
                      foregroundColor: colors.textSecondary,
                      side: BorderSide(color: colors.borderSubtle, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                  ),
                  if (!isCompact) _buildTipoToggle(),
                ],
                if (!isCompact)
                  SegmentedButton<String>(
                    segments: viewOptions.map((opt) {
                      return ButtonSegment<String>(
                        value: opt.$1,
                        icon: Icon(opt.$2),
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
                    style: SegmentedButton.styleFrom(
                      backgroundColor: colors.surface,
                      selectedBackgroundColor: colors.primary.withValues(alpha: 0.12),
                      selectedForegroundColor: colors.primary,
                      foregroundColor: colors.textSecondary,
                      side: BorderSide(color: colors.borderSubtle, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                  )
                else
                  DropdownButtonHideUnderline(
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
                        icon: const Icon(Icons.arrow_drop_down),
                        dropdownColor: colors.surface,
                        items: viewOptions.map((opt) {
                          return DropdownMenuItem<String>(
                            value: opt.$1,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(opt.$2, size: 18, color: colors.primary),
                                const SizedBox(width: 8),
                                Text(opt.$3, style: typography.bodySmall),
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
                if (_modoVisualizacao != 'planejamento_macro') ...[
                  ElevatedButton.icon(
                    onPressed: () async {
                      setState(() {
                        _paginaAtual = 0;
                      });
                      await _loadNotasProgramadas();
                      await _loadNotas(forceRefreshResumos: true);
                      _loadTodasNotasParaEstatisticas();
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: isCompact ? const SizedBox.shrink() : const Text('Atualizar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: Size(isCompact ? 40 : 0, 36),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 10 : 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.filter_list, size: 18),
                    label: isCompact
                        ? const SizedBox.shrink()
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Filtros'),
                              if (_totalFiltrosAtivos() > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: colors.primary,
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
                      foregroundColor: colors.textPrimary,
                      side: BorderSide(color: colors.borderDefault),
                      minimumSize: Size(isCompact ? 40 : 0, 36),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 10 : 16,
                        vertical: 10,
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
                  OutlinedButton.icon(
                    icon: Icon(Icons.file_download_outlined, size: 18, color: colors.primary),
                    label: isCompact
                        ? const SizedBox.shrink()
                        : Text(
                            'Exportar',
                            style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.primary.withValues(alpha: 0.5)),
                      minimumSize: Size(isCompact ? 40 : 0, 36),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 10 : 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                    onPressed: _exportarNotas,
                  ),
                  if (_authService.currentUser?.isRoot == true) ...[
                    OutlinedButton.icon(
                      icon: const Icon(Icons.sell_outlined, size: 18),
                      label: isCompact ? const SizedBox.shrink() : const Text('Tags'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(color: colors.borderDefault),
                        minimumSize: Size(isCompact ? 40 : 0, 36),
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 10 : 16,
                          vertical: 10,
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
                if (!isCompact && _modoVisualizacao != 'planejamento_macro')
                  Text(
                    _filtrosExpandidos ? 'Ocultar' : 'Mostrar',
                    style: typography.caption.copyWith(color: colors.textSecondary),
                  ),
              ],
            ),
          ),

          // Filtros (versão revertida; pode gerar overflow no mobile)
          if (_modoVisualizacao != 'planejamento_macro')
            AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Container(
              padding: EdgeInsets.all(isMobile ? 8 : 16),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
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
                        _filtroAnaliseStatus = null;
                        _filtroComAnexos = false;
                        _filtroComComentarios = false;
                        _filtroComMateriais = false;
                        _paginaAtual = 0;
                      });
                      _saveSavedFilters();
                      _loadNotas();
                      _loadTodasNotasParaEstatisticas();
                    },
                    icon: Icon(Icons.clear, size: 16, color: colors.textSecondary),
                label: Text('Limpar filtros', style: typography.labelMedium.copyWith(color: colors.textPrimary)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.borderSubtle),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                ),
                  ),
                SizedBox(
                  width: isMobile ? double.infinity : 190,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _filtroAnaliseStatus,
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
              ],
            ),
        ),
        crossFadeState: _filtrosExpandidos ? CrossFadeState.showSecond : CrossFadeState.showFirst,
        duration: const Duration(milliseconds: 200),
          ),

          // Contador de resultados (não mostrar no dashboard nem no planejamento macro; ocultar no mobile)
          if (_modoVisualizacao != 'dashboard' && _modoVisualizacao != 'planejamento_macro' && !Responsive.isMobile(context))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  Row(
                      children: [
                        Text(
                          'Total: $_totalNotas notas (${_notas.length} nesta página)',
                          style: typography.bodyMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        if (_notasSelecionadas.isNotEmpty) ...[
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              border: Border.all(color: colors.primary.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle, size: 16, color: colors.primary),
                                const SizedBox(width: 6),
                                Text(
                                  '${_notasSelecionadas.length} selecionada${_notasSelecionadas.length > 1 ? 's' : ''}',
                                  style: typography.caption.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: colors.primary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _notasSelecionadas.clear();
                                    });
                                  },
                                  child: Icon(Icons.close, size: 16, color: colors.primary),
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
                              backgroundColor: colors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  const Spacer(),
                  Text(
                    'Página ${_paginaAtual + 1} de ${(_totalNotas / _itensPorPagina).ceil()}',
                    style: typography.bodyMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ),

          // Lista de notas (Cards ou Tabela)
          Expanded(
            child: _isLoading
                ? const Center(child: TFLoading(message: 'Carregando notas SAP...'))
                : _notas.isEmpty
                    ? Center(
                        child: TFEmptyState(
                          icon: Icons.description_outlined,
                          title: 'Nenhuma nota encontrada',
                          description: _totalNotas == 0
                              ? 'Não há notas cadastradas ou você não tem permissão para visualizá-las.'
                              : 'Nenhuma nota corresponde aos filtros selecionados (Total: $_totalNotas notas).',
                          action: (_filtroTipoNota != null ||
                                  _filtroLocais.isNotEmpty || _filtroTipos.isNotEmpty || _filtroNotas.isNotEmpty || _filtroPrioridades.isNotEmpty ||
                                  _filtroStatusUsuario.isNotEmpty || _filtroResponsaveis.isNotEmpty || _filtroGPMs.isNotEmpty)
                              ? ElevatedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _filtroTipoNota = null;
                                      _filtroProgramacao = null;
                                      _filtroLocais.clear();
                                      _filtroTipos.clear();
                                      _filtroNotas.clear();
                                      _filtroPrioridades.clear();
                                      _filtroStatusUsuario.clear();
                                      _filtroResponsaveis.clear();
                                      _filtroGPMs.clear();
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
                            notas: _todasNotasOrdenadas,
                            onNotaTap: (nota) => _mostrarDetalhesNota(nota),
                          )
                        : _modoVisualizacao == 'dashboard'
                            ? NotasSAPDashboardView(
                                key: ValueKey('dashboard_${_todasNotasOrdenadas.length}_${_filtroTipoNota}_${_filtroLocais.length}_${_filtroTipos.length}_${_filtroNotas.length}_${_filtroPrioridades.length}_${_filtroStatusUsuario.length}_${_filtroResponsaveis.length}_${_filtroGPMs.length}_$_searchQuery'),
                                notas: _todasNotasOrdenadas,
                                resumosAnalise: _resumosAnalise,
                                notasProgramadasIds: _notasProgramadasIds,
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
                                      _filtroAnaliseStatus = statusAnalise;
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
                                        centroTrabalho.trim().isNotEmpty &&
                                        centroTrabalho != 'Não informado') {
                                      _filtroResponsaveis.clear();
                                      _filtroResponsaveis.add(centroTrabalho);
                                    }
                                     _paginaAtual = 0;
                                     _aplicarOrdenacaoEPaginacao();
                                   });
                                   _saveSavedFilters();
                                 },
                                onRefresh: () {
                                  _loadNotas(forceRefreshResumos: true);
                                },
                              )
                            : _visualizacaoTabela
                                ? (_exibirGantt ? _buildSplitTabelaGanttView() : _buildTabelaView())
                                : ListView.builder(
                                itemCount: _notas.length,
                                itemBuilder: (context, index) {
                                  final nota = _notas[index];
                                  final isProgramada = _notasProgramadasIds.contains(nota.id);
                                  return _buildNotaCard(nota, isProgramada: isProgramada);
                                },
                              ),
          ),

          // Paginação (não mostrar no dashboard nem no planejamento macro)
          if (_modoVisualizacao != 'dashboard' && _modoVisualizacao != 'planejamento_macro' && _totalNotas > _itensPorPagina)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _paginaAtual > 0
                        ? () {
                            setState(() {
                              _paginaAtual--;
                            });
                            // Se já temos notas carregadas, apenas aplicar paginação
                            if (_todasNotasOrdenadas.isNotEmpty) {
                              _aplicarOrdenacaoEPaginacao();
                            } else {
                              _loadNotas();
                            }
                          }
                        : null,
                    icon: Icon(Icons.chevron_left, color: _paginaAtual > 0 ? colors.textPrimary : colors.textDisabled),
                  ),
                  Text(
                    'Página ${_paginaAtual + 1} de ${(_totalNotas / _itensPorPagina).ceil()}',
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  IconButton(
                    onPressed: (_paginaAtual + 1) * _itensPorPagina < _totalNotas
                        ? () {
                            setState(() {
                              _paginaAtual++;
                            });
                            // Se já temos notas carregadas, apenas aplicar paginação
                            if (_todasNotasOrdenadas.isNotEmpty) {
                              _aplicarOrdenacaoEPaginacao();
                            } else {
                              _loadNotas();
                            }
                          }
                        : null,
                    icon: Icon(
                      Icons.chevron_right,
                      color: (_paginaAtual + 1) * _itensPorPagina < _totalNotas ? colors.textPrimary : colors.textDisabled,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotaCard(NotaSAP nota, {bool isProgramada = false}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final programadasList = isProgramada ? _notasProgramadasInfo[nota.id] : null;
    // Pegar a vinculação mais recente para exibir no card (primeira da lista ordenada)
    final programadaInfo = programadasList?.isNotEmpty == true ? programadasList!.first : null;
    final tarefa = programadaInfo?['tarefa'] as Map<String, dynamic>?;
    final tarefaStatus = tarefa?['status'] as String?;
    final statusColor = tarefaStatus != null ? _getTaskStatusColor(tarefaStatus) : null;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      color: isProgramada && statusColor != null 
          ? statusColor.withOpacity(0.06) 
          : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: ExpansionTile(
        leading: Stack(
          children: [
            CircleAvatar(
              backgroundColor: _getStatusColor(nota.statusSistema),
              child: Text(
                nota.tipo ?? '?',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            if (isProgramada && statusColor != null)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Nota: ${nota.nota}',
                style: typography.cardTitle.copyWith(color: colors.textPrimary),
              ),
            ),
            IconButton(
              icon: Icon(Icons.copy, size: 18, color: colors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarNota(nota.nota),
              tooltip: 'Copiar nota',
            ),
            const SizedBox(width: 8),
            isProgramada && tarefaStatus != null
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
                  ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (nota.descricao != null)
              Text(
                nota.descricao!,
                style: typography.bodyMedium.copyWith(color: colors.textSecondary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            if (isProgramada && tarefa != null) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _navegarParaTarefa(tarefa['id'] as String?),
                borderRadius: BorderRadius.circular(TFRadius.r4),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor != null 
                        ? statusColor.withOpacity(0.12)
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(TFRadius.r4),
                    border: Border.all(
                      color: statusColor ?? colors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor ?? colors.primary,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        child: Text(
                          tarefaStatus ?? 'N/A',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tarefa: ${tarefa['tarefa'] ?? 'N/A'}',
                          style: typography.bodyMedium.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        size: 14,
                        color: colors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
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
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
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
              const SizedBox(height: 6),
              _buildTagsChips(_tagsMap[nota.id]!),
            ],
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Tipo', nota.tipo),
                _buildInfoRow('Prioridade', nota.textPrioridade),
                _buildInfoRow('Ordem', nota.ordem),
                _buildInfoRow('Local', nota.localInstalacao),
                _buildInfoRow('Sala', nota.sala),
                _buildInfoRow('Equipamento', nota.equipamento),
                _buildInfoRow('Status Usuário', nota.statusUsuario),
                _buildInfoRow('Centro', nota.centro),
                _buildInfoRow('Executor', nota.denominacaoExecutor),
                if (nota.inicioDesejado != null)
                  _buildInfoRow('Início Desejado', _formatDate(nota.inicioDesejado!)),
                if (nota.conclusaoDesejada != null)
                  _buildInfoRow('Conclusão Desejada', _formatDate(nota.conclusaoDesejada!)),
                if (nota.dataReferencia != null)
                  _buildInfoRow('Data Referência', _formatDate(nota.dataReferencia!)),
                
                // Informações das tarefas vinculadas (se programada)
                if (isProgramada && programadasList != null && programadasList.isNotEmpty) ...[
                  const Divider(height: 32),
                  Text(
                    'Tarefas Vinculadas (${programadasList.length})',
                    style: typography.sectionTitle.copyWith(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  // Mostrar todas as vinculações
                  ...programadasList.asMap().entries.map((entry) {
                    final index = entry.key;
                    final vinculacao = entry.value;
                    final tarefaVinculada = vinculacao['tarefa'] as Map<String, dynamic>?;
                    final vinculadoEm = vinculacao['vinculado_em'] as DateTime?;
                    final statusTarefa = tarefaVinculada?['status'] as String?;
                    final statusColorTarefa = statusTarefa != null ? _getTaskStatusColor(statusTarefa) : null;
                    
                    return Container(
                      margin: EdgeInsets.only(bottom: index < programadasList.length - 1 ? 16 : 0),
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
                              InkWell(
                                onTap: () => _navegarParaTarefa(tarefaVinculada?['id'] as String?),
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
                          _buildInfoRow('Tarefa', tarefaVinculada?['tarefa']?.toString()),
                          _buildInfoRow('Regional', tarefaVinculada?['regional']?.toString()),
                          _buildInfoRow('Divisão', tarefaVinculada?['divisao']?.toString()),
                          _buildInfoRow('Local', tarefaVinculada?['local']?.toString()),
                          _buildInfoRow('Tipo', tarefaVinculada?['tipo']?.toString()),
                          _buildInfoRow('Ordem', tarefaVinculada?['ordem']?.toString()),
                          if (tarefaVinculada?['data_inicio'] != null && tarefaVinculada?['data_fim'] != null)
                            _buildInfoRow(
                              'Período',
                              '${_formatDate(tarefaVinculada!['data_inicio'] is String ? DateTime.parse(tarefaVinculada['data_inicio']) : tarefaVinculada['data_inicio'] as DateTime)} - ${_formatDate(tarefaVinculada['data_fim'] is String ? DateTime.parse(tarefaVinculada['data_fim']) : tarefaVinculada['data_fim'] as DateTime)}',
                            ),
                          if (vinculadoEm != null)
                            _buildInfoRow(
                              'Vinculado em',
                              '${_formatDate(vinculadoEm)} ${vinculadoEm.hour.toString().padLeft(2, '0')}:${vinculadoEm.minute.toString().padLeft(2, '0')}',
                            ),
                        ],
                      ),
                    );
                  }),
                ],
                
                const SizedBox(height: 16),
                // Botões de ação
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _abrirPrevisaoIndividual(nota),
                      icon: const Icon(Icons.calendar_month, size: 18),
                      label: const Text('Previsão'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        side: BorderSide(color: colors.borderSubtle),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _mostrarDetalhesNota(nota),
                      icon: const Icon(Icons.analytics_outlined, size: 18),
                      label: const Text('Análise'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        side: BorderSide(color: colors.borderSubtle),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _canEditTasks ? () => _criarTarefaDaNota(nota) : null,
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        side: BorderSide(color: colors.borderSubtle),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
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
          Expanded(
            child: Text(
              value,
              maxLines: label == 'Detalhes' ? null : 3,
              overflow: label == 'Detalhes' ? TextOverflow.visible : TextOverflow.ellipsis,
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
        if (label == 'Tags') {
          await _atualizarTagsDisponiveisFiltro();
        }
        // Calcular opções disponíveis dinamicamente no momento de abrir o diálogo
        var opcoesAtualizadas = calcularOpcoesDisponiveis(label);
        // No mobile, se opções vazias e notas ainda não carregadas, forçar carregamento dos filtros
        if (opcoesAtualizadas.isEmpty && _todasNotasOrdenadas.isEmpty) {
          await _loadFiltros();
          if (!mounted) return;
          opcoesAtualizadas = _getOpcoesParaFiltro(label);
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
        decoration: InputDecoration(
          labelText: label,
          labelStyle: typography.caption.copyWith(color: colors.textSecondary),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
            borderSide: BorderSide(color: colors.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
            borderSide: BorderSide(color: colors.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
            borderSide: BorderSide(color: colors.primary),
          ),
          filled: true,
          fillColor: colors.surface,
          suffixIcon: Icon(Icons.arrow_drop_down, color: colors.textSecondary),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
        child: Text(
          selectedValues.isEmpty
              ? 'Todos'
              : selectedValues.length == 1
                  ? selectedValues.first
                  : '${selectedValues.length} selecionado(s)',
          style: typography.bodyMedium.copyWith(
            color: selectedValues.isEmpty ? colors.textSecondary : colors.textPrimary,
          ),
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
          await _loadNotasProgramadas();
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
        showDialog(
          context: context,
          builder: (context) => TaskViewDialog(
            task: task,
            onEdit: (t) => _editarTarefaVinculada(t),
            onUpdated: (updatedTask) {
              _loadNotasProgramadas();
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
            child: DataTable(
          sortColumnIndex: _sortColumnIndex,
          sortAscending: _ordenacaoAscendente,
          headingRowColor: WidgetStateProperty.all(colors.surfaceSecondary),
          dataRowMinHeight: 48,
          dataRowMaxHeight: 68,
          columns: [
            DataColumn( // 0. Checkbox "selecionar todos" — sem onSort
              label: Checkbox(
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
            DataColumn(label: Text('Ações', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary))), // 1. Ações (não ordena)
            DataColumn( // 2. Análise técnica e Tags
              label: Text('Análise / Tags', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 3. Status tarefa
              label: Text('Status', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn(label: Text('Tarefa Vinculada', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary))), // 3. não ordena
            DataColumn( // 4. Local
              label: Text('Local', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 5. Sala
              label: Text('Sala', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 6. Descrição
              label: Text('Descrição', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 7. Tipo
              label: Text('Tipo', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 8. Prazo
              label: Text('Prazo', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 9. Nota
              label: Text('Nota', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 10. Criado em
              label: Text('Criado em', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 11. Prioridade
              label: Text('Prioridade', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 12. Status Usuário
              label: Text('Status Usuário', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 13. Responsável
              label: Text('Responsável', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 14. Local da Instalação
              label: Text('Local da Instalação', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 15. Ordem
              label: Text('Ordem', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 16. Centro Trabalho
              label: Text('Centro Trabalho', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 17. GPM
              label: Text('GPM', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn( // 18. Status do Sistema
              label: Text('Status do Sistema', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary)),
              onSort: (col, asc) => setState(() { _sortColumnIndex = col; _ordenacaoAscendente = asc; _paginaAtual = 0; _aplicarOrdenacaoEPaginacao(); }),
            ),
            DataColumn(label: Text('Detalhes', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary))), // 19. Detalhes (não ordena)
            DataColumn(label: Text('Tags', style: typography.labelMedium.copyWith(fontWeight: FontWeight.bold, color: colors.textPrimary))), // 20. Tags (não ordena)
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
            
            final isSelected = _notasSelecionadas.contains(nota.id);
            return DataRow(
              selected: isSelected,
              color: isProgramada && statusColor != null
                  ? WidgetStateProperty.all(statusColor.withOpacity(0.08))
                  : null,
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
                                      color: totalVinculacoes > 1 ? colors.warning : colors.primary,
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
                                Icon(
                                  totalVinculacoes > 1 ? Icons.list : Icons.open_in_new,
                                  size: 14,
                                  color: totalVinculacoes > 1 ? colors.warning : colors.primary,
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
);
  }

  // Construir badge de prazo
  Widget _buildPrazoBadge(NotaSAP nota) {
    final colors = context.tfColors;

    if (nota.dataVencimento == null || nota.diasRestantes == null) {
      return Text('-', style: TextStyle(color: colors.textDisabled));
    }

    final diasRestantes = nota.diasRestantes!;
    final dataVencimento = nota.dataVencimento!;
    
    // Determinar severidade sem alterar cálculo de prazo
    final TFStatusSeverity severity;
    if (diasRestantes <= 0) {
      severity = TFStatusSeverity.danger;
    } else if (diasRestantes <= 30) {
      severity = TFStatusSeverity.danger;
    } else if (diasRestantes <= 90) {
      severity = TFStatusSeverity.warning;
    } else {
      severity = TFStatusSeverity.info;
    }

    final label = diasRestantes < 0
        ? '${_formatDate(dataVencimento)} ($diasRestantes d)'
        : diasRestantes == 0
            ? '${_formatDate(dataVencimento)} (Hoje)'
            : '${_formatDate(dataVencimento)} ($diasRestantes d)';

    final bool isAtrasada = diasRestantes < 0;
    final Color? customColor = isAtrasada
        ? (Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.shade200
            : Colors.black)
        : null;

    return TFStatusBadge(
      label: label,
      severity: severity,
      customColor: customColor,
      icon: Icons.calendar_today,
      compact: true,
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
          await _loadNotasProgramadas();
          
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
                          await _loadNotasProgramadas();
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
      
      // Buscar tarefas disponíveis
      final taskService = TaskService();
      final todasTarefas = await taskService.getAllTasks();

      if (todasTarefas.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            const SnackBar(
              content: Text('Não há tarefas disponíveis para vincular'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Filtrar tarefas já vinculadas a qualquer uma das notas selecionadas
      final tarefasVinculadasSet = <String>{};
      for (final nota in notasSelecionadas) {
        final tarefasVinculadas = await _service.getTarefasPorNota(nota.id);
        tarefasVinculadasSet.addAll(tarefasVinculadas);
      }

      var tarefasDisponiveis = todasTarefas
          .where((t) => !tarefasVinculadasSet.contains(t.id))
          .toList();

      // Filtrar tarefas do mesmo local (se houver local comum)
      if (localComum != null && localComum.isNotEmpty) {
        tarefasDisponiveis = tarefasDisponiveis
            .where((t) => t.locais.contains(localComum))
            .toList();
      }

      if (tarefasDisponiveis.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Text(
                localComum != null && localComum.isNotEmpty
                    ? 'Não há tarefas disponíveis do mesmo local ($localComum) para vincular'
                    : 'Todas as tarefas já estão vinculadas às notas selecionadas',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Remover do conjunto de processamento antes de abrir o diálogo
      if (mounted) {
        setState(() {
          for (final id in notaIds) {
            _notasVinculando.remove(id);
          }
        });
      }

      if (!mounted) {
        return;
      }

      // Mostrar diálogo de seleção de tarefa
      final tarefaSelecionada = await showDialog<Task>(
        context: context,
        barrierDismissible: true,
        builder: (context) => TaskSelectionDialog(
          tasks: tarefasDisponiveis,
          title: 'Vincular ${notaIds.length} Nota${notaIds.length > 1 ? 's' : ''} a Tarefa',
          notaSapNumero: notasSelecionadas.length == 1 ? notasSelecionadas.first.nota : null,
        ),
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

        // Vincular todas as notas selecionadas
        int vinculadasComSucesso = 0;
        int vinculadasComErro = 0;

        for (int i = 0; i < notasSelecionadas.length; i++) {
          final nota = notasSelecionadas[i];
          try {
            await _service.vincularNotaATarefa(tarefaSelecionada.id, nota.id);
            vinculadasComSucesso++;
            notasProcessadas++;
            
            // Atualizar progresso no diálogo
            if (mounted && setDialogState != null) {
              setDialogState!(() {});
            }
          } catch (e) {
            print('❌ Erro ao vincular nota ${nota.nota}: $e');
            vinculadasComErro++;
            notasProcessadas++;
            
            // Atualizar progresso mesmo em caso de erro
            if (mounted && setDialogState != null) {
              setDialogState!(() {});
            }
          }
        }

        // Fechar diálogo de progresso
        if (mounted) {
          Navigator.of(progressDialogContext, rootNavigator: true).pop();
        }

        // Recarregar notas programadas
        await _loadNotasProgramadas();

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
      // Executar operações em paralelo para ser mais rápido
      final taskService = TaskService();
      final results = await Future.wait([
        taskService.getAllTasks(),
        _service.getTarefasPorNota(notaIdParaVincular),
      ]);
      
      final todasTarefas = results[0] as List<Task>;
      final tarefasVinculadas = results[1] as List<String>;
      
      if (todasTarefas.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            const SnackBar(
              content: Text('Não há tarefas disponíveis para vincular'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      
      // Filtrar tarefas já vinculadas
      var tarefasDisponiveis = todasTarefas
          .where((t) => !tarefasVinculadas.contains(t.id))
          .toList();
      
      // Filtrar tarefas do mesmo local da nota (se a nota tiver local)
      if (notaLocalParaFiltro != null && notaLocalParaFiltro.isNotEmpty) {
        tarefasDisponiveis = tarefasDisponiveis
            .where((t) => t.locais.contains(notaLocalParaFiltro))
            .toList();
      }
      
      if (tarefasDisponiveis.isEmpty) {
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Text(
                notaLocalParaFiltro != null && notaLocalParaFiltro.isNotEmpty
                    ? 'Não há tarefas disponíveis do mesmo local ($notaLocalParaFiltro) para vincular'
                    : 'Todas as tarefas já estão vinculadas a esta nota',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      
      // Remover do conjunto de processamento antes de abrir o diálogo
      if (mounted) {
        setState(() {
          _notasVinculando.remove(notaIdParaVincular);
        });
      }
      
      // Mostrar diálogo imediatamente
      if (!mounted) {
        return;
      }
      
      final tarefaSelecionada = await showDialog<Task>(
        context: context,
        barrierDismissible: true,
        builder: (context) => TaskSelectionDialog(
          tasks: tarefasDisponiveis,
          title: 'Vincular Nota a Tarefa',
          notaSapNumero: notaNumeroParaVincular,
        ),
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
          await _loadNotasProgramadas();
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

