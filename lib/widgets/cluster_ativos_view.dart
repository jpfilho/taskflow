import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/task.dart';
import '../services/cluster_service.dart';
import '../services/task_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/auth_service_simples.dart';
import '../services/executor_service.dart';
import '../utils/responsive.dart';
import 'task_form_dialog.dart';
import 'multi_select_filter_dialog.dart';
import 'cluster_visualizador_grafico.dart';

class ClusterAtivosView extends StatefulWidget {
  final Future<List<AtivoCluster>> Function({required bool apenasNaoProgramados})?
      clustersLoader;
  final Future<bool> Function()? canEditTasksLoader;
  final Future<Task?> Function(
    BuildContext context, {
    required DateTime startDate,
    required DateTime endDate,
    NotaSAP? notaSAP,
    Ordem? ordem,
  })? taskDialogBuilder;
  final Future<Task> Function(Task task)? createTaskCallback;
  final Future<void> Function(String taskId, String notaId)? vincularNotaCallback;
  final Future<void> Function(String taskId, String ordemId)? vincularOrdemCallback;

  const ClusterAtivosView({
    super.key,
    this.clustersLoader,
    this.canEditTasksLoader,
    this.taskDialogBuilder,
    this.createTaskCallback,
    this.vincularNotaCallback,
    this.vincularOrdemCallback,
  });

  @override
  State<ClusterAtivosView> createState() => _ClusterAtivosViewState();
}

class _ClusterAtivosViewState extends State<ClusterAtivosView> {
  ClusterService? _clusterServiceInstance;
  TaskService? _taskServiceInstance;
  NotaSAPService? _notaSapServiceInstance;
  OrdemService? _ordemServiceInstance;
  AuthServiceSimples? _authServiceInstance;
  ExecutorService? _executorServiceInstance;

  ClusterService get _clusterService =>
      _clusterServiceInstance ??= ClusterService();
  TaskService get _taskService => _taskServiceInstance ??= TaskService();
  NotaSAPService get _notaSapService =>
      _notaSapServiceInstance ??= NotaSAPService();
  OrdemService get _ordemService => _ordemServiceInstance ??= OrdemService();
  AuthServiceSimples get _authService =>
      _authServiceInstance ??= AuthServiceSimples();
  ExecutorService get _executorService =>
      _executorServiceInstance ??= ExecutorService();

  List<AtivoCluster> _clusters = [];
  List<AtivoCluster> _filteredClusters = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _programandoCluster = false;
  String? _loadError;
  bool _apenasNaoProgramados = true;
  String _searchQuery = '';
  String _ordenacao = 'prazo'; // 'prazo' ou 'volume'
  bool _canEditTasks = false;
  bool _isCheckingPermission = true;
  bool _isGraphView = false;

  final Set<String> _selectedFiltroLocal = {};
  final Set<String> _selectedFiltroSala = {};
  List<String> _locaisDisponiveis = [];
  List<String> _salasDisponiveis = [];

  // Mapa para guardar seleção de Notas SAP por chave do cluster (id da nota)
  final Map<String, Set<String>> _selectedNotasIds = {};
  // Mapa para guardar seleção de Ordens por chave do cluster (id da ordem)
  final Map<String, Set<String>> _selectedOrdensIds = {};

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _loadClusters();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    try {
      if (widget.canEditTasksLoader != null) {
        _canEditTasks = await widget.canEditTasksLoader!();
      } else {
        final user = _authService.currentUser;
        if (user == null) {
          _canEditTasks = false;
        } else if (user.isRoot) {
          _canEditTasks = true;
        } else {
          _canEditTasks =
              await _executorService.isCoordenadorOuGerentePorLogin(user.email);
        }
      }
    } catch (e) {
      debugPrint('Erro ao checar permissões na tela de clusters: $e');
      _canEditTasks = false;
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingPermission = false;
        });
      }
    }
  }

  Future<void> _loadClusters() async {
    if (!mounted) return;
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final clusters = widget.clustersLoader != null
          ? await widget.clustersLoader!(
              apenasNaoProgramados: _apenasNaoProgramados,
            )
          : await _clusterService.getClustersAtivos(
              apenasNaoProgramados: _apenasNaoProgramados,
            );

      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _clusters = clusters;

        // Obter locais e salas únicos ordenados
        _locaisDisponiveis = clusters
            .map((c) => c.local)
            .where((l) => l.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        _salasDisponiveis = clusters
            .map((c) => c.sala)
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        _applyFiltersAndSort();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar clusters: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
      final isLight = _isTaskFlowLightTheme(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar clusters: $e'),
          backgroundColor: isLight ? TFPrimitiveColors.red700 : Colors.red,
        ),
      );
    }
  }

  void _applyFiltersAndSort() {
    List<AtivoCluster> filtrados = List<AtivoCluster>.from(_clusters);

    // 1. Filtro de pesquisa
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtrados = filtrados.where((cluster) {
        final matchLocal = cluster.local.toLowerCase().contains(query);
        final matchSala = cluster.sala.toLowerCase().contains(query);
        final matchNotas = cluster.notas.any((n) =>
            n.nota.toLowerCase().contains(query) ||
            (n.descricao?.toLowerCase().contains(query) ?? false));
        final matchOrdens = cluster.ordens.any((o) =>
            o.ordem.toLowerCase().contains(query) ||
            (o.textoBreve?.toLowerCase().contains(query) ?? false));
        return matchLocal || matchSala || matchNotas || matchOrdens;
      }).toList();
    }

    // 1.1. Filtro de Local selecionado
    if (_selectedFiltroLocal.isNotEmpty) {
      filtrados =
          filtrados.where((c) => _selectedFiltroLocal.contains(c.local)).toList();
    }

    // 1.2. Filtro de Sala selecionada
    if (_selectedFiltroSala.isNotEmpty) {
      filtrados =
          filtrados.where((c) => _selectedFiltroSala.contains(c.sala)).toList();
    }

    // 2. Ordenação
    if (_ordenacao == 'prazo') {
      filtrados.sort((a, b) {
        if (a.prazoCritico == null && b.prazoCritico == null) return 0;
        if (a.prazoCritico == null) return 1;
        if (b.prazoCritico == null) return -1;
        return a.prazoCritico!.compareTo(b.prazoCritico!);
      });
    } else if (_ordenacao == 'volume') {
      filtrados.sort((a, b) => b.totalDemandas.compareTo(a.totalDemandas));
    }

    // 3. Inicializar estruturas de seleção (marcar por padrão apenas as não programadas)
    for (final cluster in filtrados) {
      if (!_selectedNotasIds.containsKey(cluster.localKey)) {
        _selectedNotasIds[cluster.localKey] = cluster.notas
            .where((n) => !cluster.tarefasNotas.containsKey(n.id))
            .map((n) => n.id)
            .toSet();
      }
      if (!_selectedOrdensIds.containsKey(cluster.localKey)) {
        _selectedOrdensIds[cluster.localKey] = cluster.ordens
            .where((o) => !cluster.tarefasOrdens.containsKey(o.id))
            .map((o) => o.id)
            .toSet();
      }
    }

    _filteredClusters = filtrados;
  }

  void _toggleSelectAll(AtivoCluster cluster, bool select) {
    setState(() {
      if (select) {
        _selectedNotasIds[cluster.localKey] =
            cluster.notas.map((n) => n.id).toSet();
        _selectedOrdensIds[cluster.localKey] =
            cluster.ordens.map((o) => o.id).toSet();
      } else {
        _selectedNotasIds[cluster.localKey] = {};
        _selectedOrdensIds[cluster.localKey] = {};
      }
    });
  }

  Future<void> _programarCluster(AtivoCluster cluster) async {
    final isLight = _isTaskFlowLightTheme(context);
    if (!_canEditTasks) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Permissão negada. Apenas coordenadores ou gerentes podem programar tarefas.',
          ),
          backgroundColor: isLight ? TFPrimitiveColors.red700 : Colors.red,
        ),
      );
      return;
    }

    final selecionadasNotas = cluster.notas
        .where((n) => _selectedNotasIds[cluster.localKey]?.contains(n.id) ?? false)
        .toList();

    final selecionadasOrdens = cluster.ordens
        .where((o) => _selectedOrdensIds[cluster.localKey]?.contains(o.id) ?? false)
        .toList();

    if (selecionadasNotas.isEmpty && selecionadasOrdens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Selecione pelo menos uma demanda para programar.'),
          backgroundColor: isLight ? TFPrimitiveColors.amber700 : Colors.orange,
        ),
      );
      return;
    }

    // Encontrar demanda principal para pré-preenchimento
    NotaSAP? notaPrincipal;
    Ordem? ordemPrincipal;
    DateTime dataInicio = DateTime.now();
    DateTime dataFim = DateTime.now().add(const Duration(days: 1));

    if (selecionadasNotas.isNotEmpty) {
      notaPrincipal = selecionadasNotas.first;
      dataInicio = notaPrincipal.inicioDesejado ?? dataInicio;
      dataFim =
          notaPrincipal.conclusaoDesejada ?? dataInicio.add(const Duration(days: 1));
    } else if (selecionadasOrdens.isNotEmpty) {
      ordemPrincipal = selecionadasOrdens.first;
      dataInicio = ordemPrincipal.inicioBase ?? dataInicio;
      dataFim = ordemPrincipal.fimBase ?? dataInicio.add(const Duration(days: 1));
    }

    if (!mounted || _programandoCluster) return;
    _programandoCluster = true;

    try {
      // Abrir o diálogo de tarefas
      final taskCriada = widget.taskDialogBuilder != null
          ? await widget.taskDialogBuilder!(
              context,
              startDate: dataInicio,
              endDate: dataFim,
              notaSAP: notaPrincipal,
              ordem: ordemPrincipal,
            )
          : await showDialog<Task>(
              context: context,
              builder: (context) => TaskFormDialog(
                startDate: dataInicio,
                endDate: dataFim,
                notaSAP: notaPrincipal,
                ordem: ordemPrincipal,
              ),
            );

      if (taskCriada == null || !mounted) return;

      // Mostrar diálogo de progresso (executando criação e vínculos exatamente 1x)
      final int totalItens = 1 + selecionadasNotas.length + selecionadasOrdens.length;
      int itensProcessados = 0;
      String statusMsg = 'Criando tarefa...';
      bool execucaoIniciada = false;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (dialogCtx, setDialogState) {
              if (!execucaoIniciada) {
                execucaoIniciada = true;
                Future.microtask(() async {
                  void updateProgress(String msg) {
                    itensProcessados++;
                    if (dialogCtx.mounted) {
                      setDialogState(() {
                        statusMsg = msg;
                      });
                    }
                  }

                  try {
                    // 1. Criar a tarefa no banco de dados
                    final createdTask = widget.createTaskCallback != null
                        ? await widget.createTaskCallback!(taskCriada)
                        : await _taskService.createTask(taskCriada);
                    updateProgress(
                      'Vinculando demandas... (${itensProcessados + 1}/$totalItens)',
                    );

                    // 2. Vincular todas as Notas SAP selecionadas
                    for (final nota in selecionadasNotas) {
                      if (widget.vincularNotaCallback != null) {
                        await widget.vincularNotaCallback!(createdTask.id, nota.id);
                      } else {
                        await _notaSapService.vincularNotaATarefa(
                          createdTask.id,
                          nota.id,
                        );
                      }
                      updateProgress(
                        'Vinculando Notas SAP... (${itensProcessados + 1}/$totalItens)',
                      );
                    }

                    // 3. Vincular todas as Ordens selecionadas
                    for (final ordem in selecionadasOrdens) {
                      if (widget.vincularOrdemCallback != null) {
                        await widget.vincularOrdemCallback!(
                          createdTask.id,
                          ordem.id,
                        );
                      } else {
                        await _ordemService.vincularOrdemATarefa(
                          createdTask.id,
                          ordem.id,
                        );
                      }
                      updateProgress(
                        'Vinculando Ordens... (${itensProcessados + 1}/$totalItens)',
                      );
                    }

                    // Fechar diálogo de progresso
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }

                    // Recarregar clusters
                    _loadClusters();

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Tarefa programada e vinculações efetuadas com sucesso!',
                          ),
                          backgroundColor:
                              isLight ? TFPrimitiveColors.green700 : Colors.green,
                        ),
                      );
                    }
                  } catch (e) {
                    debugPrint('[ClusterAtivosView] Erro ao programar cluster: $e');
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Não foi possível salvar a programação.'),
                          backgroundColor:
                              isLight ? TFPrimitiveColors.red700 : Colors.red,
                        ),
                      );
                    }
                  }
                });
              }

              return AlertDialog(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      color: isLight ? TFPrimitiveColors.navy800 : null,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Programando Ativo',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      statusMsg,
                      style: TextStyle(
                        color: isLight
                            ? _resolveColors(context).textSecondary
                            : Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: itensProcessados / totalItens,
                      backgroundColor: _resolveColors(context).surfaceSecondary,
                      color: isLight ? TFPrimitiveColors.navy800 : null,
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } finally {
      _programandoCluster = false;
    }
  }

  TFSemanticColors _resolveColors(BuildContext ctx) {
    final ext = Theme.of(ctx).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(ctx).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  /// Identifica exclusivamente o tema Claro do TaskFlow (excluindo Escuro e AXIA).
  bool _isTaskFlowLightTheme(BuildContext ctx) {
    final theme = Theme.of(ctx);
    if (theme.brightness != Brightness.light) return false;
    final colors = _resolveColors(ctx);
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  Color _getPrazoColor(int? dias, TFSemanticColors colors) {
    if (dias == null) return colors.textMuted;
    if (dias <= 0) return colors.danger;
    if (dias <= 7) return colors.warning;
    return colors.success;
  }

  ({Color background, Color foreground, Color border}) _getLightPrazoPalette(
    int? dias,
    TFSemanticColors colors,
  ) {
    if (dias == null) {
      return (
        background: colors.surfaceSecondary,
        foreground: colors.textSecondary,
        border: colors.borderDefault,
      );
    }
    if (dias <= 0) {
      return (
        background: TFPrimitiveColors.red50,
        foreground: TFPrimitiveColors.red700,
        border: TFPrimitiveColors.red100,
      );
    }
    if (dias <= 7) {
      return (
        background: TFPrimitiveColors.amber50,
        foreground: TFPrimitiveColors.amber700,
        border: TFPrimitiveColors.amber100,
      );
    }
    return (
      background: TFPrimitiveColors.green50,
      foreground: TFPrimitiveColors.green700,
      border: TFPrimitiveColors.green100,
    );
  }

  String _formatPrazoText(int? diasRestantes) {
    if (diasRestantes == null) return 'Sem prazo definido';
    if (diasRestantes < 0) {
      return 'Vencida há ${diasRestantes.abs()} dias';
    }
    return 'Vence em $diasRestantes dias';
  }

  Widget _buildMultiSelectFilterField(
    String label,
    Set<String> selectedValues,
    List<String> options,
    Function(Set<String>) onChanged, {
    String? searchHint,
    bool isLight = false,
    bool isCompact = false,
  }) {
    final colors = _resolveColors(context);
    final hasSelection = selectedValues.isNotEmpty;
    return InkWell(
      borderRadius: BorderRadius.circular(isLight ? 10 : 4),
      onTap: () {
        showDialog<Set<String>>(
          context: context,
          builder: (context) => MultiSelectFilterDialog(
            title: label,
            options: options,
            selectedValues: selectedValues,
            onSelectionChanged: onChanged,
            searchHint: searchHint,
          ),
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: isLight && hasSelection
                ? TFPrimitiveColors.navy800
                : colors.textSecondary,
            fontWeight: isLight ? FontWeight.w600 : null,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(isLight ? 10 : 4),
            borderSide: BorderSide(
              color: isLight && hasSelection
                  ? TFPrimitiveColors.navy800
                  : colors.borderDefault,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(isLight ? 10 : 4),
            borderSide: BorderSide(
              color: isLight && hasSelection
                  ? TFPrimitiveColors.navy800
                  : colors.borderDefault,
              width: isLight && hasSelection ? 1.5 : 1.0,
            ),
          ),
          filled: true,
          fillColor: isLight
              ? (hasSelection ? TFPrimitiveColors.navy50 : colors.surface)
              : colors.surface,
          suffixIcon: Icon(
            Icons.arrow_drop_down,
            color: isLight && hasSelection
                ? TFPrimitiveColors.navy800
                : colors.textSecondary,
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: isCompact ? 12 : 16,
          ),
        ),
        child: Text(
          selectedValues.isEmpty
              ? 'Todos'
              : selectedValues.length == 1
                  ? selectedValues.first
                  : '${selectedValues.length} selecionado(s)',
          style: TextStyle(
            color: selectedValues.isEmpty
                ? (isLight ? colors.textSecondary : colors.textMuted)
                : (isLight ? TFPrimitiveColors.navy900 : colors.textPrimary),
            fontSize: isCompact ? 13 : 14,
            fontWeight:
                isLight && hasSelection ? FontWeight.w600 : FontWeight.normal,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = _isTaskFlowLightTheme(context);
    final colors = _resolveColors(context);
    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final effectiveWidth = mediaSize.width / math.max(1.0, textScale);
    final isCompact = effectiveWidth < 420 || mediaSize.width < 600;
    final useSingleScrollPage =
        isLight || effectiveWidth < 600 || mediaSize.height < 720;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: isLight
          ? _buildLightAppBar(textScale: textScale, isCompact: isCompact)
          : AppBar(
              title: const Text('Clusterização de Ativos'),
              actions: [
                IconButton(
                  icon: Icon(_isGraphView ? Icons.list : Icons.hub_outlined),
                  onPressed: () {
                    setState(() {
                      _isGraphView = !_isGraphView;
                    });
                  },
                  tooltip: _isGraphView
                      ? 'Visualizar Lista'
                      : 'Visualizar Grafo/Relações',
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _loadClusters,
                  tooltip: 'Recarregar dados',
                ),
              ],
            ),
      body: _isCheckingPermission
          ? Center(
              child: CircularProgressIndicator(
                color: isLight ? TFPrimitiveColors.navy800 : null,
              ),
            )
          : useSingleScrollPage
              ? _buildResponsiveBody(
                  context,
                  isLight: isLight,
                  colors: colors,
                  mediaSize: mediaSize,
                  textScale: textScale,
                  effectiveWidth: effectiveWidth,
                  isCompact: isCompact,
                )
              : _buildLegacyDesktopBody(context, colors),
    );
  }

  PreferredSizeWidget _buildLightAppBar({
    required double textScale,
    required bool isCompact,
  }) {
    final toolbarHeight = textScale > 1.5
        ? 76.0
        : (textScale > 1.2 ? 64.0 : kToolbarHeight);

    return AppBar(
      toolbarHeight: toolbarHeight,
      backgroundColor: TFPrimitiveColors.navy800,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: isCompact ? 12 : 16,
      title: Text(
        'Clusterização de Ativos',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: textScale > 1.5 ? 14 : (isCompact ? 16 : 18),
          height: 1.15,
          letterSpacing: -0.2,
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(_isGraphView ? Icons.list : Icons.hub_outlined),
          color: Colors.white,
          onPressed: () {
            setState(() {
              _isGraphView = !_isGraphView;
            });
          },
          tooltip: _isGraphView
              ? 'Visualizar Lista'
              : 'Visualizar Grafo/Relações',
        ),
        IconButton(
          icon: const Icon(Icons.refresh),
          color: Colors.white,
          onPressed: _loadClusters,
          tooltip: 'Recarregar dados',
        ),
      ],
    );
  }

  Widget _buildResponsiveBody(
    BuildContext context, {
    required bool isLight,
    required TFSemanticColors colors,
    required Size mediaSize,
    required double textScale,
    required double effectiveWidth,
    required bool isCompact,
  }) {
    if (_isGraphView) {
      final useDesktopGraphSplit =
          effectiveWidth >= 700 && mediaSize.height >= 760;
      if (useDesktopGraphSplit) {
        return Column(
          children: [
            _buildFilterPanel(
              isLight: isLight,
              colors: colors,
              isCompact: isCompact,
              textScale: textScale,
            ),
            Expanded(
              child: _buildGraphOrFeedback(isLight: isLight, colors: colors),
            ),
          ],
        );
      }

      // Em larguras estreitas / zoom alto, permite rolar filtros + grafo sem overflow
      return SingleChildScrollView(
        key: const ValueKey('cluster_ativos_graph_scroll'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildFilterPanel(
              isLight: isLight,
              colors: colors,
              isCompact: isCompact,
              textScale: textScale,
            ),
            _buildGraphOrFeedback(
              isLight: isLight,
              colors: colors,
              shrinkWrapVertical: true,
            ),
          ],
        ),
      );
    }

    if (isLight && _isLoading && (isCompact || mediaSize.height < 720)) {
      return Center(
        key: const ValueKey('cluster_ativos_loading_state'),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: TFPrimitiveColors.navy800,
              ),
              const SizedBox(height: 12),
              Text(
                'Carregando ativos...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final int columns;
    if (effectiveWidth < 600) {
      columns = 1;
    } else if (effectiveWidth < 960) {
      columns = 2;
    } else {
      columns = 3;
    }

    final horizontalPad = isCompact ? 12.0 : 16.0;

    return CustomScrollView(
      key: const ValueKey('cluster_ativos_list_scroll'),
      slivers: [
        SliverToBoxAdapter(
          child: _buildFilterPanel(
            isLight: isLight,
            colors: colors,
            isCompact: isCompact,
            textScale: textScale,
          ),
        ),
        if (_isLoading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              key: isLight
                  ? const ValueKey('cluster_ativos_loading_state')
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: CircularProgressIndicator(
                  color: isLight ? TFPrimitiveColors.navy800 : null,
                ),
              ),
            ),
          )
        else if (_loadError != null && _filteredClusters.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildErrorState(isLight: isLight, colors: colors),
          )
        else if (_filteredClusters.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(isLight: isLight, colors: colors),
          )
        else if (columns == 1)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 20),
            sliver: SliverList.separated(
              itemCount: _filteredClusters.length,
              separatorBuilder: (_, __) => SizedBox(height: isCompact ? 12 : 16),
              itemBuilder: (context, index) {
                final cluster = _filteredClusters[index];
                final hasSelection =
                    (_selectedNotasIds[cluster.localKey]?.isNotEmpty ?? false) ||
                        (_selectedOrdensIds[cluster.localKey]?.isNotEmpty ??
                            false);
                return isLight
                    ? _buildLightClusterCard(
                        cluster,
                        hasSelection,
                        isCompact: isCompact,
                        autoHeight: true,
                      )
                    : _buildClusterCard(
                        cluster,
                        hasSelection,
                        autoHeight: true,
                        isCompact: isCompact,
                      );
              },
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 20),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                mainAxisExtent: textScale > 1.2 ? 460 : 395,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final cluster = _filteredClusters[index];
                  final hasSelection =
                      (_selectedNotasIds[cluster.localKey]?.isNotEmpty ??
                              false) ||
                          (_selectedOrdensIds[cluster.localKey]?.isNotEmpty ??
                              false);
                  return isLight
                      ? _buildLightClusterCard(
                          cluster,
                          hasSelection,
                          isCompact: isCompact,
                          autoHeight: false,
                        )
                      : _buildClusterCard(
                          cluster,
                          hasSelection,
                          autoHeight: false,
                          isCompact: isCompact,
                        );
                },
                childCount: _filteredClusters.length,
              ),
            ),
          ),
      ],
    );
  }

  /// Mantém estrutura desktop exata de 9d5af11 para temas Escuro e AXIA.
  Widget _buildLegacyDesktopBody(BuildContext context, TFSemanticColors colors) {
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);

    return Column(
      children: [
        _buildFilterPanel(
          isLight: false,
          colors: colors,
          isCompact: false,
          textScale: 1.0,
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null && _filteredClusters.isEmpty
                  ? _buildErrorState(isLight: false, colors: colors)
                  : _filteredClusters.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum ativo com demandas pendentes encontrado.',
                          ),
                        )
                      : _isGraphView
                          ? ClusterVisualizadorGrafico(
                              clusters: _filteredClusters,
                              canEditTasks: _canEditTasks,
                              onProgramar: (cluster, notas, ordens) {
                                setState(() {
                                  _selectedNotasIds[cluster.localKey] =
                                      notas.map((n) => n.id).toSet();
                                  _selectedOrdensIds[cluster.localKey] =
                                      ordens.map((o) => o.id).toSet();
                                });
                                _programarCluster(cluster);
                              },
                            )
                          : GridView.builder(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16.0),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount:
                                    isMobile ? 1 : (isTablet ? 2 : 3),
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                childAspectRatio: 1.15,
                              ),
                              itemCount: _filteredClusters.length,
                              itemBuilder: (context, index) {
                                final cluster = _filteredClusters[index];
                                final hasSelection =
                                    (_selectedNotasIds[cluster.localKey]
                                                ?.isNotEmpty ??
                                            false) ||
                                        (_selectedOrdensIds[cluster.localKey]
                                                ?.isNotEmpty ??
                                            false);

                                return _buildClusterCard(cluster, hasSelection);
                              },
                            ),
        ),
      ],
    );
  }

  Widget _buildGraphOrFeedback({
    required bool isLight,
    required TFSemanticColors colors,
    bool shrinkWrapVertical = false,
  }) {
    if (_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: CircularProgressIndicator(
            color: isLight ? TFPrimitiveColors.navy800 : null,
          ),
        ),
      );
    }
    if (_loadError != null && _filteredClusters.isEmpty) {
      return _buildErrorState(isLight: isLight, colors: colors);
    }
    if (_filteredClusters.isEmpty) {
      return _buildEmptyState(isLight: isLight, colors: colors);
    }
    return ClusterVisualizadorGrafico(
      clusters: _filteredClusters,
      canEditTasks: _canEditTasks,
      shrinkWrapVertical: shrinkWrapVertical,
      onProgramar: (cluster, notas, ordens) {
        setState(() {
          _selectedNotasIds[cluster.localKey] = notas.map((n) => n.id).toSet();
          _selectedOrdensIds[cluster.localKey] =
              ordens.map((o) => o.id).toSet();
        });
        _programarCluster(cluster);
      },
    );
  }

  Widget _buildEmptyState({
    required bool isLight,
    required TFSemanticColors colors,
  }) {
    if (!isLight) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text(
            'Nenhum ativo com demandas pendentes encontrado.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: TFPrimitiveColors.navy50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: TFPrimitiveColors.navy800,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhum ativo com demandas pendentes encontrado.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState({
    required bool isLight,
    required TFSemanticColors colors,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isLight ? TFPrimitiveColors.red100 : colors.danger,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: isLight ? TFPrimitiveColors.red700 : colors.danger,
                size: 32,
              ),
              const SizedBox(height: 12),
              Text(
                'Não foi possível carregar os clusters.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _loadError ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _loadClusters,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Tentar novamente', softWrap: true),
                style: isLight
                    ? ElevatedButton.styleFrom(
                        backgroundColor: TFPrimitiveColors.navy800,
                        foregroundColor: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPanel({
    required bool isLight,
    required TFSemanticColors colors,
    required bool isCompact,
    required double textScale,
  }) {
    final outerMargin = isLight
        ? EdgeInsets.fromLTRB(
            isCompact ? 12 : 16,
            isCompact ? 12 : 16,
            isCompact ? 12 : 16,
            isCompact ? 8 : 12,
          )
        : const EdgeInsets.all(16.0);
    final innerPad = isLight && isCompact ? 12.0 : 16.0;
    final sectionGap = isLight && isCompact ? 12.0 : 16.0;

    return Card(
      key: const ValueKey('cluster_ativos_filter_card'),
      margin: outerMargin,
      elevation: isLight ? 0 : 2,
      color: isLight ? colors.surface : null,
      surfaceTintColor: isLight ? Colors.transparent : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isLight ? 14 : 12),
        side: isLight
            ? BorderSide(color: colors.borderSubtle, width: 1.0)
            : BorderSide.none,
      ),
      child: Padding(
        padding: EdgeInsets.all(innerPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchController,
              style: isLight
                  ? TextStyle(color: colors.textPrimary, fontSize: 14)
                  : null,
              decoration: isLight
                  ? InputDecoration(
                      labelText: 'Buscar por local, sala, nota ou ordem',
                      labelStyle: TextStyle(color: colors.textSecondary),
                      floatingLabelStyle: const TextStyle(
                        color: TFPrimitiveColors.navy800,
                        fontWeight: FontWeight.w600,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: TFPrimitiveColors.navy800,
                      ),
                      filled: true,
                      fillColor: colors.surfaceSecondary,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: isCompact ? 12 : 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: TFPrimitiveColors.navy800,
                          width: 1.8,
                        ),
                      ),
                    )
                  : const InputDecoration(
                      labelText: 'Buscar por local, sala, nota ou ordem',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.trim();
                  _applyFiltersAndSort();
                });
              },
            ),
            SizedBox(height: sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final useRow = constraints.maxWidth > 600 && textScale <= 1.6;
                if (useRow) {
                  return Row(
                    children: [
                      Expanded(
                        child: _buildMultiSelectFilterField(
                          'Local',
                          _selectedFiltroLocal,
                          _locaisDisponiveis,
                          (val) {
                            setState(() {
                              _selectedFiltroLocal.clear();
                              _selectedFiltroLocal.addAll(val);
                              _applyFiltersAndSort();
                            });
                          },
                          searchHint: 'Pesquisar local...',
                          isLight: isLight,
                          isCompact: isCompact,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildMultiSelectFilterField(
                          'Sala',
                          _selectedFiltroSala,
                          _salasDisponiveis,
                          (val) {
                            setState(() {
                              _selectedFiltroSala.clear();
                              _selectedFiltroSala.addAll(val);
                              _applyFiltersAndSort();
                            });
                          },
                          searchHint: 'Pesquisar sala...',
                          isLight: isLight,
                          isCompact: isCompact,
                        ),
                      ),
                    ],
                  );
                } else {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildMultiSelectFilterField(
                        'Local',
                        _selectedFiltroLocal,
                        _locaisDisponiveis,
                        (val) {
                          setState(() {
                            _selectedFiltroLocal.clear();
                            _selectedFiltroLocal.addAll(val);
                            _applyFiltersAndSort();
                          });
                        },
                        searchHint: 'Pesquisar local...',
                        isLight: isLight,
                        isCompact: isCompact,
                      ),
                      SizedBox(height: isCompact ? 10 : 16),
                      _buildMultiSelectFilterField(
                        'Sala',
                        _selectedFiltroSala,
                        _salasDisponiveis,
                        (val) {
                          setState(() {
                            _selectedFiltroSala.clear();
                            _selectedFiltroSala.addAll(val);
                            _applyFiltersAndSort();
                          });
                        },
                        searchHint: 'Pesquisar sala...',
                        isLight: isLight,
                        isCompact: isCompact,
                      ),
                    ],
                  );
                }
              },
            ),
            SizedBox(height: sectionGap),
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrowControls =
                    constraints.maxWidth < 720 || textScale > 1.2;

                if (!isNarrowControls && !isLight) {
                  // Preserva exatamente o layout horizontal desktop original para Escuro e AXIA
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Ordenar por: ',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Prazo Crítico'),
                            selected: _ordenacao == 'prazo',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _ordenacao = 'prazo';
                                  _applyFiltersAndSort();
                                });
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Volume de Demandas'),
                            selected: _ordenacao == 'volume',
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _ordenacao = 'volume';
                                  _applyFiltersAndSort();
                                });
                              }
                            },
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const Text('Apenas Não Programados: '),
                          Switch(
                            value: _apenasNaoProgramados,
                            onChanged: (value) {
                              setState(() {
                                _apenasNaoProgramados = value;
                              });
                              _loadClusters();
                            },
                          ),
                        ],
                      ),
                    ],
                  );
                }

                Widget buildSortChip({
                  required String label,
                  required String value,
                }) {
                  final selected = _ordenacao == value;
                  if (!isLight) {
                    return ChoiceChip(
                      label: Text(
                        label,
                        softWrap: true,
                        style: isCompact ? const TextStyle(fontSize: 12) : null,
                      ),
                      selected: selected,
                      showCheckmark: !isCompact,
                      onSelected: (isSel) {
                        if (isSel) {
                          setState(() {
                            _ordenacao = value;
                            _applyFiltersAndSort();
                          });
                        }
                      },
                    );
                  }
                  return ChoiceChip(
                    label: Text(
                      label,
                      softWrap: true,
                      style: TextStyle(
                        color:
                            selected ? Colors.white : TFPrimitiveColors.navy900,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: isCompact ? 12 : 13,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: !isCompact,
                    checkmarkColor: Colors.white,
                    selectedColor: TFPrimitiveColors.navy800,
                    backgroundColor: colors.surfaceSecondary,
                    side: BorderSide(
                      color: selected
                          ? TFPrimitiveColors.navy800
                          : colors.borderDefault,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 8 : 10,
                      vertical: isCompact ? 6 : 8,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (isSel) {
                      if (isSel) {
                        setState(() {
                          _ordenacao = value;
                          _applyFiltersAndSort();
                        });
                      }
                    },
                  );
                }

                Widget buildNaoProgramadosControl({required bool stacked}) {
                  final switchWidget = Switch(
                    value: _apenasNaoProgramados,
                    thumbColor: isLight
                        ? WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return Colors.white;
                            }
                            return colors.surface;
                          })
                        : null,
                    trackColor: isLight
                        ? WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return TFPrimitiveColors.navy800;
                            }
                            return colors.borderDefault;
                          })
                        : null,
                    onChanged: (value) {
                      setState(() {
                        _apenasNaoProgramados = value;
                      });
                      _loadClusters();
                    },
                  );

                  final labelText = Text(
                    'Apenas Não Programados',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: isCompact ? 12.5 : 13,
                      fontWeight: FontWeight.w600,
                      color: isLight ? TFPrimitiveColors.navy900 : null,
                    ),
                  );

                  final content = InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _apenasNaoProgramados = !_apenasNaoProgramados;
                      });
                      _loadClusters();
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: stacked ? 10 : 8,
                        vertical: stacked ? 4 : 2,
                      ),
                      child: Row(
                        mainAxisSize:
                            stacked ? MainAxisSize.max : MainAxisSize.min,
                        children: [
                          if (stacked)
                            Expanded(child: labelText)
                          else
                            labelText,
                          const SizedBox(width: 8),
                          switchWidget,
                        ],
                      ),
                    ),
                  );

                  if (!isLight) {
                    return content;
                  }

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: _apenasNaoProgramados
                          ? TFPrimitiveColors.navy50
                          : colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _apenasNaoProgramados
                            ? TFPrimitiveColors.navy100
                            : colors.borderSubtle,
                      ),
                    ),
                    child: content,
                  );
                }

                if (!isNarrowControls) {
                  // Light theme desktop horizontal layout
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Ordenar por:',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: TFPrimitiveColors.navy900,
                              ),
                            ),
                            buildSortChip(
                              label: 'Prazo Crítico',
                              value: 'prazo',
                            ),
                            buildSortChip(
                              label: 'Volume de Demandas',
                              value: 'volume',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      buildNaoProgramadosControl(stacked: false),
                    ],
                  );
                }

                // Narrow / zoomed responsive layout (320/200, 390/160, 768/160)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ordenar por:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: isCompact ? 12.5 : 13,
                        color: isLight ? TFPrimitiveColors.navy900 : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        buildSortChip(
                          label: 'Prazo Crítico',
                          value: 'prazo',
                        ),
                        buildSortChip(
                          label: 'Volume de Demandas',
                          value: 'volume',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    buildNaoProgramadosControl(stacked: true),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Card modernizado exclusivamente para o Tema Claro (TFDS + Identidade Navy).
  Widget _buildLightClusterCard(
    AtivoCluster cluster,
    bool hasSelection, {
    required bool isCompact,
    required bool autoHeight,
  }) {
    final colors = _resolveColors(context);
    final prazoText = _formatPrazoText(cluster.diasRestantes);
    final prazoPalette = _getLightPrazoPalette(cluster.diasRestantes, colors);
    final allSelected =
        (_selectedNotasIds[cluster.localKey]?.length == cluster.notas.length) &&
            (_selectedOrdensIds[cluster.localKey]?.length ==
                cluster.ordens.length) &&
            (cluster.notas.isNotEmpty || cluster.ordens.isNotEmpty);

    final demandItems = <Widget>[
      ...cluster.notas.map((n) {
        final isSelected =
            _selectedNotasIds[cluster.localKey]?.contains(n.id) ?? false;
        final statusParts = <String>[];
        if (n.statusSistema != null && n.statusSistema!.isNotEmpty) {
          statusParts.add(n.statusSistema!);
        }
        if (n.statusUsuario != null && n.statusUsuario!.isNotEmpty) {
          statusParts.add(n.statusUsuario!);
        }
        final statusString =
            statusParts.isNotEmpty ? ' [${statusParts.join(' / ')}]' : '';
        final isProgramada = cluster.tarefasNotas.containsKey(n.id);

        return _buildLightDemandRow(
          isSelected: isSelected,
          title: 'Nota ${n.nota}$statusString',
          description: n.descricao ?? '',
          icon: Icons.push_pin_outlined,
          iconColor: TFPrimitiveColors.navy800,
          iconBg: TFPrimitiveColors.navy50,
          isCompact: isCompact,
          programadaLabel: isProgramada
              ? '📅 Programada: ${cluster.tarefasNotas[n.id]?['tarefa']} (${cluster.tarefasNotas[n.id]?['status']})'
              : null,
          programadaBg: TFPrimitiveColors.navy50,
          programadaBorder: TFPrimitiveColors.navy100,
          programadaFg: TFPrimitiveColors.navy800,
          onChanged: (val) {
            setState(() {
              if (val == true) {
                _selectedNotasIds[cluster.localKey]?.add(n.id);
              } else {
                _selectedNotasIds[cluster.localKey]?.remove(n.id);
              }
            });
          },
        );
      }),
      ...cluster.ordens.map((o) {
        final isSelected =
            _selectedOrdensIds[cluster.localKey]?.contains(o.id) ?? false;
        final statusParts = <String>[];
        if (o.statusSistema != null && o.statusSistema!.isNotEmpty) {
          statusParts.add(o.statusSistema!);
        }
        if (o.statusUsuario != null && o.statusUsuario!.isNotEmpty) {
          statusParts.add(o.statusUsuario!);
        }
        final statusString =
            statusParts.isNotEmpty ? ' [${statusParts.join(' / ')}]' : '';
        final isProgramada = cluster.tarefasOrdens.containsKey(o.id);

        return _buildLightDemandRow(
          isSelected: isSelected,
          title: 'Ordem ${o.ordem}$statusString',
          description: o.textoBreve ?? '',
          icon: Icons.receipt_long_outlined,
          iconColor: TFPrimitiveColors.green700,
          iconBg: TFPrimitiveColors.green50,
          isCompact: isCompact,
          programadaLabel: isProgramada
              ? '📅 Programada: ${cluster.tarefasOrdens[o.id]?['tarefa']} (${cluster.tarefasOrdens[o.id]?['status']})'
              : null,
          programadaBg: TFPrimitiveColors.green50,
          programadaBorder: TFPrimitiveColors.green100,
          programadaFg: TFPrimitiveColors.green700,
          onChanged: (val) {
            setState(() {
              if (val == true) {
                _selectedOrdensIds[cluster.localKey]?.add(o.id);
              } else {
                _selectedOrdensIds[cluster.localKey]?.remove(o.id);
              }
            });
          },
        );
      }),
    ];

    final demandsSection = autoHeight
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: demandItems,
            ),
          )
        : Expanded(
            child: ListView(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              children: demandItems,
            ),
          );

    return Card(
      key: ValueKey('cluster_card_${cluster.localKey}'),
      margin: EdgeInsets.zero,
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasSelection ? TFPrimitiveColors.navy800 : colors.borderSubtle,
          width: hasSelection ? 1.8 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          mainAxisSize: autoHeight ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Navy-tinted do Card
            Container(
              padding: EdgeInsets.all(isCompact ? 12.0 : 14.0),
              decoration: const BoxDecoration(
                color: TFPrimitiveColors.navy50,
                border: Border(
                  bottom: BorderSide(
                    color: TFPrimitiveColors.navy100,
                    width: 1.0,
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy800,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.place,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cluster.local,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: isCompact ? 13.5 : 14.5,
                            color: TFPrimitiveColors.navy900,
                            height: 1.25,
                          ),
                          maxLines: isCompact ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sala: ${cluster.sala}',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: isCompact ? 12 : 12.5,
                            fontWeight: FontWeight.w500,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Linha de Prazo e Contagem com Wrap responsivo e contraste AA
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 12.0 : 14.0,
                vertical: 10.0,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: prazoPalette.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: prazoPalette.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule,
                            size: 14,
                            color: prazoPalette.foreground,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              prazoText,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: isCompact ? 11.5 : 12,
                                fontWeight: FontWeight.w700,
                                color: prazoPalette.foreground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Text(
                        '${cluster.totalDemandas} Demanda(s)',
                        softWrap: true,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: isCompact ? 11.5 : 12,
                          color: TFPrimitiveColors.navy900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: colors.borderSubtle),
            // Listagem de demandas
            demandsSection,
            Divider(height: 1, color: colors.borderSubtle),
            // Footer com Ações responsivo
            Container(
              color: colors.surfaceSecondary,
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10.0 : 12.0,
                vertical: 8.0,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _toggleSelectAll(cluster, !allSelected),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: allSelected,
                              activeColor: TFPrimitiveColors.navy800,
                              onChanged: (val) {
                                _toggleSelectAll(cluster, val ?? false);
                              },
                            ),
                            Text(
                              'Todas',
                              style: TextStyle(
                                fontSize: isCompact ? 12 : 12.5,
                                fontWeight: FontWeight.w600,
                                color: TFPrimitiveColors.navy900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      key: ValueKey('cluster_programar_${cluster.localKey}'),
                      onPressed:
                          hasSelection ? () => _programarCluster(cluster) : null,
                      icon: const Icon(Icons.flash_on, size: 16),
                      label: Text(
                        'Programar',
                        softWrap: true,
                        style: TextStyle(
                          fontSize: isCompact ? 12 : 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TFPrimitiveColors.navy800,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: colors.disabled,
                        disabledForegroundColor: colors.textDisabled,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightDemandRow({
    required bool isSelected,
    required String title,
    required String description,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required bool isCompact,
    required String? programadaLabel,
    required Color programadaBg,
    required Color programadaBorder,
    required Color programadaFg,
    required ValueChanged<bool?> onChanged,
  }) {
    final colors = _resolveColors(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged(!isSelected),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 2.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: isSelected,
              activeColor: TFPrimitiveColors.navy800,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: onChanged,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isCompact)
                        Padding(
                          padding: const EdgeInsets.only(top: 2, right: 6),
                          child: Icon(icon, size: 14, color: iconColor),
                        ),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: isCompact ? 12 : 12.5,
                            color: colors.textPrimary,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: isCompact ? 11.5 : 11.5,
                        color: colors.textSecondary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (programadaLabel != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: programadaBg,
                        border: Border.all(color: programadaBorder),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        programadaLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: programadaFg,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!isCompact) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: iconColor, size: 15),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Card preservado para temas Escuro e AXIA (equivalência visual com 9d5af11).
  Widget _buildClusterCard(
    AtivoCluster cluster,
    bool hasSelection, {
    bool autoHeight = false,
    bool isCompact = false,
  }) {
    final colors = _resolveColors(context);
    final prazoText = _formatPrazoText(cluster.diasRestantes);
    final colorPrazo = _getPrazoColor(cluster.diasRestantes, colors);

    final demandListChildren = <Widget>[
      if (cluster.notas.isNotEmpty) ...[
        ...cluster.notas.map((n) {
          final isSelected =
              _selectedNotasIds[cluster.localKey]?.contains(n.id) ?? false;
          return CheckboxListTile(
            value: isSelected,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Builder(builder: (context) {
              final statusParts = <String>[];
              if (n.statusSistema != null && n.statusSistema!.isNotEmpty) {
                statusParts.add(n.statusSistema!);
              }
              if (n.statusUsuario != null && n.statusUsuario!.isNotEmpty) {
                statusParts.add(n.statusUsuario!);
              }
              final statusString =
                  statusParts.isNotEmpty ? ' [${statusParts.join(' / ')}]' : '';
              return Text(
                'Nota ${n.nota}$statusString',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
              );
            }),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.descricao ?? '',
                  style: const TextStyle(fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (cluster.tarefasNotas.containsKey(n.id)) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: colors.infoBackground,
                      border:
                          Border.all(color: colors.info.withValues(alpha: 0.3)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '📅 Programada: ${cluster.tarefasNotas[n.id]?['tarefa']} (${cluster.tarefasNotas[n.id]?['status']})',
                      style: TextStyle(
                        fontSize: 8.5,
                        color: colors.info,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            secondary: const Icon(Icons.push_pin, color: Colors.blue, size: 16),
            onChanged: (val) {
              setState(() {
                if (val == true) {
                  _selectedNotasIds[cluster.localKey]?.add(n.id);
                } else {
                  _selectedNotasIds[cluster.localKey]?.remove(n.id);
                }
              });
            },
          );
        }),
      ],
      if (cluster.ordens.isNotEmpty) ...[
        ...cluster.ordens.map((o) {
          final isSelected =
              _selectedOrdensIds[cluster.localKey]?.contains(o.id) ?? false;
          return CheckboxListTile(
            value: isSelected,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Builder(builder: (context) {
              final statusParts = <String>[];
              if (o.statusSistema != null && o.statusSistema!.isNotEmpty) {
                statusParts.add(o.statusSistema!);
              }
              if (o.statusUsuario != null && o.statusUsuario!.isNotEmpty) {
                statusParts.add(o.statusUsuario!);
              }
              final statusString =
                  statusParts.isNotEmpty ? ' [${statusParts.join(' / ')}]' : '';
              return Text(
                'Ordem ${o.ordem}$statusString',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
              );
            }),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.textoBreve ?? '',
                  style: const TextStyle(fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (cluster.tarefasOrdens.containsKey(o.id)) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: colors.successBackground,
                      border: Border.all(
                        color: colors.success.withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '📅 Programada: ${cluster.tarefasOrdens[o.id]?['tarefa']} (${cluster.tarefasOrdens[o.id]?['status']})',
                      style: TextStyle(
                        fontSize: 8.5,
                        color: colors.success,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            secondary: const Icon(Icons.receipt, color: Colors.green, size: 16),
            onChanged: (val) {
              setState(() {
                if (val == true) {
                  _selectedOrdensIds[cluster.localKey]?.add(o.id);
                } else {
                  _selectedOrdensIds[cluster.localKey]?.remove(o.id);
                }
              });
            },
          );
        }),
      ],
    ];

    final prazoChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorPrazo.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 14, color: colorPrazo),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              prazoText,
              softWrap: true,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: colorPrazo,
              ),
            ),
          ),
        ],
      ),
    );

    final countText = Text(
      '${cluster.totalDemandas} Demanda(s)',
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
    );

    return Card(
      key: ValueKey('cluster_card_${cluster.localKey}'),
      color: colors.surface,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasSelection ? colors.primary : colors.borderDefault,
          width: hasSelection ? 2.0 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: autoHeight ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header do Card
          Container(
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: colors.infoBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.place, color: colors.info, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cluster.local,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: colors.textPrimary,
                        ),
                        maxLines: isCompact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Sala: ${cluster.sala}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11,
                        ),
                        maxLines: isCompact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Corpo com Badges e Informações de Prazo
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
            child: isCompact
                ? SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [prazoChip, countText],
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: prazoChip),
                      const SizedBox(width: 8),
                      countText,
                    ],
                  ),
          ),
          const Divider(height: 1),
          // Listagem de demandas
          if (autoHeight)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: demandListChildren,
              ),
            )
          else
            Expanded(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                children: demandListChildren,
              ),
            ),
          const Divider(height: 1),
          // Footer com Ações
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: isCompact
                ? SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: (_selectedNotasIds[cluster.localKey]
                                          ?.length ==
                                      cluster.notas.length) &&
                                  (_selectedOrdensIds[cluster.localKey]
                                          ?.length ==
                                      cluster.ordens.length),
                              onChanged: (val) {
                                _toggleSelectAll(cluster, val ?? false);
                              },
                            ),
                            const Text('Todas', style: TextStyle(fontSize: 11)),
                          ],
                        ),
                        ElevatedButton.icon(
                          key: ValueKey('cluster_programar_${cluster.localKey}'),
                          onPressed: hasSelection
                              ? () => _programarCluster(cluster)
                              : null,
                          icon: const Icon(Icons.flash_on, size: 16),
                          label: const Text(
                            'Programar',
                            style: TextStyle(fontSize: 11),
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: (_selectedNotasIds[cluster.localKey]
                                        ?.length ==
                                    cluster.notas.length) &&
                                (_selectedOrdensIds[cluster.localKey]?.length ==
                                    cluster.ordens.length),
                            onChanged: (val) {
                              _toggleSelectAll(cluster, val ?? false);
                            },
                          ),
                          const Text('Todas', style: TextStyle(fontSize: 11)),
                        ],
                      ),
                      ElevatedButton.icon(
                        key: ValueKey('cluster_programar_${cluster.localKey}'),
                        onPressed: hasSelection
                            ? () => _programarCluster(cluster)
                            : null,
                        icon: const Icon(Icons.flash_on, size: 16),
                        label: const Text(
                          'Programar',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
