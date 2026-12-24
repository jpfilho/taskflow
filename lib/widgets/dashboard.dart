import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../services/theme_service.dart';
import '../utils/responsive.dart';
import '../services/tipo_atividade_service.dart';
import '../models/tipo_atividade.dart';
import '../services/status_service.dart';
import '../models/status.dart';
import '../features/warnings/warnings.dart';

class Dashboard extends StatefulWidget {
  final TaskService taskService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  /// Mapa taskId -> alertas (opcional). Se null, usa mock para contadores.
  final Map<String, List<TaskWarning>>? warningsByTaskId;
  final AppTheme? activeTheme;
  final StatusService? statusService;
  final TipoAtividadeService? tipoAtividadeService;

  const Dashboard({
    super.key,
    required this.taskService,
    this.filteredTasks,
    this.warningsByTaskId,
    this.activeTheme,
    this.statusService,
    this.tipoAtividadeService,
  });

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Map<String, Color> _statusColors = const {};
  Map<String, String> _tipoDescricoes = const {};
  int _metadadosRequestId = 0;

  StatusService get _statusService => widget.statusService ?? StatusService();
  TipoAtividadeService get _tipoAtividadeService =>
      widget.tipoAtividadeService ?? TipoAtividadeService();

  @override
  void initState() {
    super.initState();
    _carregarMetadados();
  }

  @override
  void didUpdateWidget(covariant Dashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.statusService != widget.statusService ||
        oldWidget.tipoAtividadeService != widget.tipoAtividadeService) {
      _carregarMetadados();
    }
  }

  Future<void> _carregarMetadados() async {
    final requestId = ++_metadadosRequestId;
    final statusFuture = _statusService.getAllStatus().catchError((_) => <Status>[]);
    final tiposFuture =
        _tipoAtividadeService.getTiposAtividadeAtivos().catchError((_) => <TipoAtividade>[]);

    final results = await Future.wait([statusFuture, tiposFuture]);
    if (!mounted || requestId != _metadadosRequestId) return;

    final statusList = results[0] as List<Status>;
    final tiposList = results[1] as List<TipoAtividade>;

    final nextStatusColors = <String, Color>{};
    for (final s in statusList) {
      nextStatusColors[s.codigo.toUpperCase()] = _hexToColor(s.cor);
    }

    final nextTipoDescricoes = <String, String>{};
    for (final t in tiposList) {
      nextTipoDescricoes[t.codigo.toUpperCase()] = t.descricao;
    }

    setState(() {
      _statusColors = nextStatusColors;
      _tipoDescricoes = nextTipoDescricoes;
    });
  }

  bool _isLightTheme(BuildContext context) {
    final effectiveTheme = widget.activeTheme ?? ThemeService.getCurrentTheme();
    if (effectiveTheme != AppTheme.light) return false;
    return widget.activeTheme == AppTheme.light ||
        Theme.of(context).brightness == Brightness.light;
  }

  /// Interseção única entre [warningsByTaskId] e as tarefas do recorte atual.
  /// Preserva uma entrada por tarefa distinta presente em [tasks] com ao menos
  /// um alerta ativo, evitando contagem ou listagem de itens fora do filtro.
  Map<String, List<TaskWarning>> _scopedWarningsForTasks(List<Task> tasks) {
    final source = widget.warningsByTaskId;
    if (source == null || source.isEmpty || tasks.isEmpty) {
      return const <String, List<TaskWarning>>{};
    }
    final scoped = <String, List<TaskWarning>>{};
    for (final task in tasks) {
      if (scoped.containsKey(task.id)) continue;
      final warnings = source[task.id];
      if (warnings != null && warnings.isNotEmpty) {
        scoped[task.id] = warnings;
      }
    }
    return scoped;
  }

  // Calcular estatísticas a partir de uma lista de tarefas
  Map<String, dynamic> _calculateStatsFromTasks(List<Task> tasks) {
    final now = DateTime.now();
    int total = tasks.length;
    int emAndamento = 0;
    int concluidas = 0;
    int programadas = 0;
    int canceladas = 0;
    int atrasadas = 0;
    int venceHoje = 0;
    int semExecutor = 0;
    int semLocal = 0;
    int semCoordenador = 0;

    final Map<String, int> porStatus = {};
    final Map<String, int> porTipo = {};
    final Map<String, int> porRegional = {};
    final Map<String, int> porExecutor = {};
    final Map<String, int> porLocal = {};
    final Map<String, int> porCoordenador = {};
    final List<int> duracoesDias = [];
    final List<int> diasAtraso = [];
    final List<Task> atrasadasList = [];
    final List<Task> venceHojeList = [];
    final List<Task> semExecutorList = [];
    final List<Task> semLocalList = [];
    final List<Task> semCoordenadorList = [];
    final List<Task> canceladasList = [];
    final List<Task> emAndamentoList = [];
    final List<Task> programadasList = [];
    final List<Task> concluidasList = [];
    DateTime? minInicio;
    DateTime? maxFim;

    for (var task in tasks) {
      final status = task.status.trim();
      final statusUpper = status.toUpperCase();
      final isConcluida = statusUpper.contains('CONC') || statusUpper.contains('RPAR');
      final isAndamento = statusUpper.contains('ANDA');
      final isProgramada = statusUpper.contains('PROG');
      final isCancelada = statusUpper.contains('CANC');

      if (isConcluida) {
        concluidas++;
        concluidasList.add(task);
      } else if (isAndamento) {
        emAndamento++;
        emAndamentoList.add(task);
      } else if (isProgramada) {
        programadas++;
        programadasList.add(task);
      } else if (isCancelada) {
        canceladas++;
        canceladasList.add(task);
      }

      porStatus[status.isEmpty ? 'Sem Status' : status] = (porStatus[status.isEmpty ? 'Sem Status' : status] ?? 0) + 1;
      porTipo[task.tipo.isEmpty ? 'Sem Tipo' : task.tipo] = (porTipo[task.tipo.isEmpty ? 'Sem Tipo' : task.tipo] ?? 0) + 1;
      porRegional[task.regional.isEmpty ? 'Sem Regional' : task.regional] =
          (porRegional[task.regional.isEmpty ? 'Sem Regional' : task.regional] ?? 0) + 1;

      final executorKey = task.executores.isNotEmpty ? task.executores.join(', ') : (task.executor.isEmpty ? 'Sem Executor' : task.executor);
      porExecutor[executorKey] = (porExecutor[executorKey] ?? 0) + 1;

      final localKey = task.locais.isNotEmpty ? task.locais.first : 'Sem Local';
      porLocal[localKey] = (porLocal[localKey] ?? 0) + 1;
      final coordKey = task.coordenador.isNotEmpty ? task.coordenador : 'Sem Coordenador';
      porCoordenador[coordKey] = (porCoordenador[coordKey] ?? 0) + 1;

      if (task.executor.isEmpty && task.executores.isEmpty) semExecutor++;
      if (localKey == 'Sem Local') semLocal++;
      if (task.coordenador.isEmpty) semCoordenador++;
      if (task.executor.isEmpty && task.executores.isEmpty) semExecutorList.add(task);
      if (localKey == 'Sem Local') semLocalList.add(task);
      if (task.coordenador.isEmpty) semCoordenadorList.add(task);

      // Prazos e datas
      final fim = task.dataFim;
      if (!isConcluida && !isCancelada && (isAndamento || isProgramada) && fim.isBefore(now)) {
        atrasadas++;
        atrasadasList.add(task);
        diasAtraso.add(now.difference(fim).inDays);
      } else if (!isConcluida && !isCancelada &&
          fim.year == now.year &&
          fim.month == now.month &&
          fim.day == now.day) {
        venceHoje++;
        venceHojeList.add(task);
      }

      // Duração (fim - início) em dias
      final duracao = task.dataFim.difference(task.dataInicio).inDays;
      if (duracao >= 0) {
        duracoesDias.add(duracao);
      }

      final currentMin = minInicio;
      if (currentMin == null || task.dataInicio.isBefore(currentMin)) {
        minInicio = task.dataInicio;
      }
      final currentMax = maxFim;
      if (currentMax == null || task.dataFim.isAfter(currentMax)) {
        maxFim = task.dataFim;
      }
    }

    final mediaDuracao = duracoesDias.isEmpty
        ? 0
        : (duracoesDias.reduce((a, b) => a + b) / duracoesDias.length).toDouble();
    final atrasoMedio =
        diasAtraso.isEmpty ? 0 : (diasAtraso.reduce((a, b) => a + b) / diasAtraso.length).toDouble();
    final startRange = minInicio;
    final endRange = maxFim;
    final diasIntervalo = (startRange != null && endRange != null)
        ? endRange.difference(startRange).inDays.abs() + 1
        : 1;
    final produtividadeDia = diasIntervalo > 0 ? total / diasIntervalo : total.toDouble();
    final eficiencia =
        (concluidas + atrasadas) == 0 ? 0 : (concluidas / (concluidas + atrasadas));

    return {
      'total': total,
      'emAndamento': emAndamento,
      'concluidas': concluidas,
      'programadas': programadas,
      'canceladas': canceladas,
      'atrasadas': atrasadas,
      'venceHoje': venceHoje,
      'semExecutor': semExecutor,
      'semLocal': semLocal,
      'semCoordenador': semCoordenador,
      'mediaDuracaoDias': mediaDuracao,
      'atrasoMedioDias': atrasoMedio,
      'produtividadeDia': produtividadeDia,
      'eficiencia': eficiencia,
      'listaAtrasadas': atrasadasList,
      'listaVenceHoje': venceHojeList,
      'listaSemExecutor': semExecutorList,
      'listaSemLocal': semLocalList,
      'listaSemCoordenador': semCoordenadorList,
      'listaCanceladas': canceladasList,
      'listaEmAndamento': emAndamentoList,
      'listaProgramadas': programadasList,
      'listaConcluidas': concluidasList,
      'listaTotal': tasks,
      'porStatus': porStatus,
      'porTipo': porTipo,
      'porRegional': porRegional,
      'porExecutor': porExecutor,
      'porLocal': porLocal,
      'porCoordenador': porCoordenador,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    // IMPORTANTE: Sempre usar filteredTasks quando disponível para evitar crash
    // Se filteredTasks não foi fornecido, usar lista vazia em vez de buscar todas as tarefas
    final tasksToUse = widget.filteredTasks ?? [];

    if (tasksToUse.isEmpty && widget.filteredTasks == null) {
      return const Center(
        child: TFEmptyState(
          icon: Icons.info_outline,
          title: 'Nenhuma tarefa disponível',
          description: 'Aplique filtros para ver as estatísticas.',
        ),
      );
    }

    // Calcular estatísticas a partir das tarefas filtradas
    final stats = _calculateStatsFromTasks(tasksToUse);
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSummaryCards(context, stats, isMobile, _statusColors),
          const SizedBox(height: TFSpacing.s16),
          _buildDetailedStats(context, stats, isMobile),
        ],
      ),
    );
  }

  Widget _buildSummaryCards(BuildContext context, Map<String, dynamic> stats, bool isMobile, Map<String, Color> statusColors) {
    final colors = context.tfColors;
    Color resolve(String code, Color fallback) => statusColors[code.toUpperCase()] ?? fallback;

    // Função auxiliar para converter dinamicamente para List<Task> com proteção
    List<Task> asTaskList(dynamic v) {
      if (v == null) return <Task>[];
      if (v is List<Task>) return v;
      if (v is List) {
        try {
          return v.whereType<Task>().toList();
        } catch (e) {
          return <Task>[];
        }
      }
      return <Task>[];
    }
    
    final listaTotal = asTaskList(stats['listaTotal']);
    final listaEmAndamento = asTaskList(stats['listaEmAndamento']);
    final listaConcluidas = asTaskList(stats['listaConcluidas']);
    final listaProgramadas = asTaskList(stats['listaProgramadas']);
    final listaCanceladas = asTaskList(stats['listaCanceladas']);

    final scopedWarnings = _scopedWarningsForTasks(listaTotal);
    int highCount = 0, mediumCount = 0, lowCount = 0;
    final tasksWithWarnings = scopedWarnings.length;
    for (final list in scopedWarnings.values) {
      for (final w in list) {
        switch (w.severity.toUpperCase()) {
          case 'HIGH': highCount++; break;
          case 'MEDIUM': mediumCount++; break;
          case 'LOW': lowCount++; break;
        }
      }
    }

    final cards = <Widget>[
      _buildStatCard(
        context,
        'Total',
        stats['total'].toString(),
        Icons.assignment,
        colors.primary,
        isMobile,
        onTap: () => _showTaskList(context, 'Todas as tarefas', listaTotal),
      ),
      _buildStatCard(
        context,
        'Em Andamento',
        stats['emAndamento'].toString(),
        Icons.schedule,
        resolve('ANDA', colors.warning),
        isMobile,
        onTap: () => _showTaskList(context, 'Em andamento', listaEmAndamento),
      ),
      _buildStatCard(
        context,
        'Concluídas',
        stats['concluidas'].toString(),
        Icons.check_circle,
        resolve('CONC', resolve('RPAR', colors.success)),
        isMobile,
        onTap: () => _showTaskList(context, 'Concluídas', listaConcluidas),
      ),
      _buildStatCard(
        context,
        'Programadas',
        stats['programadas'].toString(),
        Icons.event,
        resolve('PROG', colors.info),
        isMobile,
        onTap: () => _showTaskList(context, 'Programadas', listaProgramadas),
      ),
      _buildStatCard(
        context,
        'Canceladas',
        stats['canceladas'].toString(),
        Icons.cancel,
        resolve('CANC', colors.danger),
        isMobile,
        onTap: () => _showTaskList(context, 'Canceladas', listaCanceladas),
      ),
      _buildAlertasCard(
        context,
        isMobile,
        tasksWithWarnings: tasksWithWarnings,
        highCount: highCount,
        mediumCount: mediumCount,
        lowCount: lowCount,
        scopedWarnings: scopedWarnings,
        listaTotal: listaTotal,
      ),
    ];

    if (!_isLightTheme(context)) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = constraints.maxWidth < TFBreakpoints.sm
              ? 2
              : (constraints.maxWidth < TFBreakpoints.lg ? 3 : 6);
          return GridView.count(
            crossAxisCount: crossAxisCount,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: TFSpacing.s8,
            crossAxisSpacing: TFSpacing.s8,
            childAspectRatio: isMobile ? 1.3 : 1.5,
            children: cards,
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
        final int crossAxisCount;
        if (constraints.maxWidth >= TFBreakpoints.lg) {
          crossAxisCount = textScale >= 1.8 ? 3 : 6;
        } else if (constraints.maxWidth >= TFBreakpoints.sm) {
          crossAxisCount = textScale >= 1.8 ? 2 : 3;
        } else {
          crossAxisCount =
              (constraints.maxWidth < 360 && textScale >= 1.8) ? 1 : 2;
        }

        final rows = <Widget>[];
        for (var i = 0; i < cards.length; i += crossAxisCount) {
          if (rows.isNotEmpty) {
            rows.add(const SizedBox(height: TFSpacing.s8));
          }
          if (crossAxisCount == 1) {
            rows.add(cards[i]);
            continue;
          }
          final rowChildren = <Widget>[];
          for (var col = 0; col < crossAxisCount; col++) {
            if (col > 0) {
              rowChildren.add(const SizedBox(width: TFSpacing.s8));
            }
            final idx = i + col;
            rowChildren.add(
              Expanded(
                child: idx < cards.length ? cards[idx] : const SizedBox.shrink(),
              ),
            );
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rowChildren,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }

  Widget _buildAlertasCard(
    BuildContext context,
    bool isMobile, {
    required int tasksWithWarnings,
    required int highCount,
    required int mediumCount,
    required int lowCount,
    required Map<String, List<TaskWarning>> scopedWarnings,
    required List<Task> listaTotal,
  }) {
    final colors = context.tfColors;
    final color = tasksWithWarnings > 0 ? colors.warning : colors.textSecondary;
    return _buildStatCard(
      context,
      'Alertas Ativos',
      tasksWithWarnings.toString(),
      Icons.warning_amber_rounded,
      color,
      isMobile,
      subtitle: highCount > 0 || mediumCount > 0 || lowCount > 0
          ? 'Alta: $highCount  Média: $mediumCount  Baixa: $lowCount'
          : null,
      onTap: tasksWithWarnings > 0
          ? () => _showAlertasConsolidados(context, scopedWarnings, listaTotal)
          : null,
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile, {
    VoidCallback? onTap,
    String? subtitle,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    final content = TFCard(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: isMobile ? 32 : 38,
            height: isMobile ? 32 : 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: isMobile ? 18 : 22),
          ),
          const SizedBox(height: TFSpacing.s4),
          Text(
            value,
            style: typography.cardTitle.copyWith(
              fontSize: isMobile ? 20 : 26,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: typography.caption.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: typography.caption.copyWith(
                fontSize: isMobile ? 9 : 10,
                color: isLight ? colors.textSecondary : colors.textMuted,
              ),
              textAlign: TextAlign.center,
              softWrap: true,
              maxLines: isLight ? null : 2,
              overflow: isLight ? null : TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return content;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(TFRadius.r8),
      onTap: onTap,
      child: content,
    );
  }

  Widget _buildDetailedStats(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    int asInt(dynamic v) => v is num ? v.toInt() : 0;
    Map<String, int> asMapInt(dynamic v) {
      if (v is Map) {
        return v.map<String, int>((key, value) {
          final k = key.toString();
          final val = value is num ? value.toInt() : 0;
          return MapEntry(k, val);
        });
      }
      return {};
    }

    final total = asInt(stats['total']);
    final porStatus = asMapInt(stats['porStatus']);
    final porTipo = asMapInt(stats['porTipo']);
    final porRegional = asMapInt(stats['porRegional']);
    final porExecutor = asMapInt(stats['porExecutor']);
    final porLocal = asMapInt(stats['porLocal']);
    final porCoordenador = asMapInt(stats['porCoordenador']);
    final atrasadas = asInt(stats['atrasadas']);
    final venceHoje = asInt(stats['venceHoje']);
    final semExecutor = asInt(stats['semExecutor']);
    final semLocal = asInt(stats['semLocal']);
    final semCoordenador = asInt(stats['semCoordenador']);
    final mediaDuracao = stats['mediaDuracaoDias'] is num ? (stats['mediaDuracaoDias'] as num).toDouble() : 0.0;
    
    // Função auxiliar para converter dinamicamente para List<Task> com proteção
    List<Task> asTaskList(dynamic v) {
      if (v == null) return <Task>[];
      if (v is List<Task>) return v;
      if (v is List) {
        try {
          return v.whereType<Task>().toList();
        } catch (e) {
          return <Task>[];
        }
      }
      return <Task>[];
    }
    
    final listaAtrasadas = asTaskList(stats['listaAtrasadas']);
    final listaVenceHoje = asTaskList(stats['listaVenceHoje']);
    final listaSemExecutor = asTaskList(stats['listaSemExecutor']);
    final listaSemLocal = asTaskList(stats['listaSemLocal']);
    final listaSemCoordenador = asTaskList(stats['listaSemCoordenador']);
    final listaCanceladas = asTaskList(stats['listaCanceladas']);

    final cardWidth = isMobile ? double.infinity : 420.0;
    final colors = context.tfColors;

    return Wrap(
      spacing: TFSpacing.s12,
      runSpacing: TFSpacing.s12,
      children: [
        _buildSectionCard(
          context,
          'Alertas rápidos',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Wrap(
                spacing: TFSpacing.s8,
                runSpacing: TFSpacing.s8,
                children: [
                  _buildChipInfo(context, 'Atrasadas', atrasadas, colors.danger, () => _showTaskList(context, 'Atrasadas', listaAtrasadas)),
                  _buildChipInfo(context, 'Vencem hoje', venceHoje, colors.warning, () => _showTaskList(context, 'Vencem hoje', listaVenceHoje)),
                  _buildChipInfo(context, 'Sem executor', semExecutor, colors.info, () => _showTaskList(context, 'Sem executor', listaSemExecutor)),
                  _buildChipInfo(context, 'Sem local', semLocal, colors.textSecondary, () => _showTaskList(context, 'Sem local', listaSemLocal)),
                  _buildChipInfo(context, 'Sem coordenador', semCoordenador, colors.primary, () => _showTaskList(context, 'Sem coordenador', listaSemCoordenador)),
                  _buildChipInfo(context, 'Duração média (dias)', mediaDuracao.toStringAsFixed(1), colors.primary, null),
                ],
              ),
            ],
          ),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Distribuição por Status',
          _buildStatusDistribution(context, porStatus, total, isMobile),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Distribuição por Tipo',
          _buildTypeDistribution(context, porTipo, isMobile),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Distribuição por Regional',
          _buildRegionalDistribution(context, porRegional, isMobile),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Top Executores',
          _buildTopList(context, porExecutor, isMobile, maxItems: 5),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Top Locais',
          _buildTopList(context, porLocal, isMobile, maxItems: 5),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Distribuição por Coordenador',
          _buildTopList(context, porCoordenador, isMobile, maxItems: 8),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Canceladas',
          _buildTaskPreviewList(context, listaCanceladas, isMobile),
          isMobile,
          width: cardWidth,
        ),
        _buildSectionCard(
          context,
          'Produtividade & Eficiência',
          _buildProductivityIndicators(context, stats, isMobile),
          isMobile,
          width: cardWidth,
        ),
      ],
    );
  }

  Widget _buildChipInfo(BuildContext context, String label, Object value, Color color, VoidCallback? onTap) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    final labelWidget = Text(
      '$label: $value',
      style: typography.caption.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w700,
      ),
      softWrap: true,
    );

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: TFSpacing.s8, vertical: TFSpacing.s4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(TFRadius.rFull),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          if (isLight) Flexible(child: labelWidget) else labelWidget,
        ],
      ),
    );

    if (onTap == null) return chip;

    return InkWell(
      borderRadius: BorderRadius.circular(TFRadius.rFull),
      onTap: onTap,
      child: chip,
    );
  }

  void _showTaskList(BuildContext context, String title, List<Task> tasks) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);
    final screenSize = MediaQuery.of(context).size;
    final isCompactDialog = isLight && screenSize.width < 600;
    final dialogHeight = isLight
        ? (screenSize.height * (screenSize.height < 700 ? 0.48 : 0.55))
            .clamp(200.0, 440.0)
            .toDouble()
        : 440.0;
    final maxTasks = 500;
    final tasksToShow = tasks.length > maxTasks ? tasks.take(maxTasks).toList() : tasks;
    final hasMore = tasks.length > maxTasks;
    
    final statusColors = Map<String, Color>.from(_statusColors);

    showDialog(
      context: context,
      builder: (context) {
        Color resolveStatusColor(String status) {
          final key = status.toUpperCase();
          if (statusColors.containsKey(key)) return statusColors[key]!;
          if (key.contains('CONC') || key.contains('RPAR')) return colors.success;
          if (key.contains('ANDA')) return colors.warning;
          if (key.contains('PROG')) return colors.info;
          if (key.contains('CANC')) return colors.danger;
          return colors.textSecondary;
        }

        return AlertDialog(
              backgroundColor: colors.surface,
              insetPadding: isCompactDialog
                  ? const EdgeInsets.symmetric(
                      horizontal: TFSpacing.s16,
                      vertical: TFSpacing.s16,
                    )
                  : const EdgeInsets.symmetric(horizontal: 40.0, vertical: 24.0),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r12)),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: typography.sectionTitle,
                  ),
                  if (hasMore)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Mostrando $maxTasks de ${tasks.length} tarefas',
                        style: typography.caption.copyWith(color: colors.textSecondary),
                      ),
                    ),
                ],
              ),
              content: SizedBox(
                width: 560,
                height: dialogHeight,
                child: tasksToShow.isEmpty
                    ? Center(
                        child: Text(
                          'Nenhuma tarefa encontrada.',
                          style: typography.bodySmall.copyWith(color: colors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        itemCount: tasksToShow.length,
                        separatorBuilder: (_, __) => const SizedBox(height: TFSpacing.s4),
                        itemBuilder: (context, index) {
                          final t = tasksToShow[index];
                          final status = t.status.isNotEmpty ? t.status : '—';
                          final statusColor = resolveStatusColor(status);

                          return Container(
                            decoration: BoxDecoration(
                              color: colors.surfaceSecondary,
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            padding: const EdgeInsets.all(TFSpacing.s8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  margin: const EdgeInsets.only(top: 6, right: 10),
                                  decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.tarefa,
                                        maxLines: isLight ? null : 2,
                                        overflow: isLight ? null : TextOverflow.ellipsis,
                                        softWrap: true,
                                        style: typography.bodyMedium.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          _buildTag(context, 'Status', status, statusColor),
                                          _buildTag(
                                            context,
                                            'Executor',
                                            t.executores.isNotEmpty
                                                ? t.executores.join(', ')
                                                : (t.executor.isNotEmpty ? t.executor : '—'),
                                            colors.primary,
                                            wrap: true,
                                          ),
                                          _buildTag(
                                            context,
                                            'Início',
                                            '${t.dataInicio.day}/${t.dataInicio.month}/${t.dataInicio.year}',
                                            colors.textSecondary,
                                          ),
                                          _buildTag(
                                            context,
                                            'Fim',
                                            '${t.dataFim.day}/${t.dataFim.month}/${t.dataFim.year}',
                                            colors.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              actionsPadding: const EdgeInsets.symmetric(horizontal: TFSpacing.s12, vertical: TFSpacing.s8),
              actions: [
                TFButton(
                  label: 'Fechar',
                  variant: TFButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            );
      },
    );
  }

  void _showAlertasConsolidados(
    BuildContext context,
    Map<String, List<TaskWarning>> scopedWarnings,
    List<Task> listaTotal,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);
    final screenSize = MediaQuery.of(context).size;
    final tasksById = {for (final t in listaTotal) t.id: t};
    final entries = scopedWarnings.entries.toList();
    if (entries.isEmpty) return;

    final isMobile = screenSize.width < 600;
    if (isMobile) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: colors.surface,
        builder: (ctx) => DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) => Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TFSpacing.s12,
              vertical: TFSpacing.s8,
            ),
            child: _buildAlertasConsolidadosContent(
              context: ctx,
              entries: entries,
              tasksById: tasksById,
              scrollController: scrollController,
              isLight: isLight,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      );
    } else {
      final dialogHeight = isLight
          ? (screenSize.height * 0.55).clamp(220.0, 400.0).toDouble()
          : 400.0;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TFRadius.r12)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: colors.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Alertas Ativos', style: typography.sectionTitle),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            height: dialogHeight,
            child: _buildAlertasConsolidadosContent(
              context: ctx,
              entries: entries,
              tasksById: tasksById,
              isLight: isLight,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
          actions: [
            TFButton(
              label: 'Fechar',
              variant: TFButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildAlertasConsolidadosContent({
    required BuildContext context,
    required List<MapEntry<String, List<TaskWarning>>> entries,
    required Map<String, Task> tasksById,
    ScrollController? scrollController,
    bool isLight = false,
    VoidCallback? onClose,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onClose != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TFIconButton(
                  icon: Icons.close,
                  tooltip: 'Fechar',
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final taskId = entries[index].key;
              final warnings = entries[index].value;
              final task = tasksById[taskId];
              final label = task?.tarefa ?? taskId;
              final maxSev = WarningSeverityTheme.maxSeverity(warnings);
              final color = WarningSeverityTheme.colorForSeverity(maxSev);
              final tileShape = RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
                side: BorderSide(color: color.withValues(alpha: 0.4)),
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: TFSpacing.s4),
                child: Material(
                  color: colors.surfaceSecondary,
                  shape: tileShape,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                    leading: Container(
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          '${warnings.length}',
                          style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 12),
                        ),
                      ),
                    ),
                    title: Text(
                      label,
                      maxLines: isLight ? null : 2,
                      overflow: isLight ? null : TextOverflow.ellipsis,
                      softWrap: true,
                      style: typography.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${warnings.length} alerta(s) · ${WarningSeverityTheme.labelForSeverity(maxSev)}',
                      style: typography.caption.copyWith(color: colors.textSecondary),
                    ),
                    onTap: () {
                      showWarningsPanel(
                        context: context,
                        taskTarefaLabel: label,
                        warnings: warnings,
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _hexToColor(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.blueGrey;
    try {
      String value = hex.trim();
      if (value.startsWith('#')) value = value.substring(1);
      if (value.length == 6) value = 'ff$value';
      return Color(int.parse(value, radix: 16));
    } catch (e) {
      return Colors.blueGrey;
    }
  }

  Widget _buildProductivityIndicators(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return 0.0;
    }

    final atrasoMedio = asDouble(stats['atrasoMedioDias']);
    final prodDia = asDouble(stats['produtividadeDia']);
    final eficiencia = asDouble(stats['eficiencia']);
    final concluidas = stats['concluidas'] ?? 0;
    final total = stats['total'] ?? 0;
    final taxaConclusao = total == 0 ? 0.0 : (concluidas / total);

    Widget buildItem(String title, String value, Color color, IconData icon) {
      return Container(
        padding: EdgeInsets.all(isMobile ? TFSpacing.s4 : TFSpacing.s8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: isMobile ? 18 : 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: typography.caption.copyWith(fontWeight: FontWeight.w600, color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: typography.cardTitle.copyWith(fontSize: isMobile ? 13 : 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final isLight = _isLightTheme(context);
    final itemConclusao = buildItem(
      'Taxa de conclusão',
      '${(taxaConclusao * 100).toStringAsFixed(1)}%',
      colors.success,
      Icons.trending_up,
    );
    final itemProdutividade = buildItem(
      'Produtividade/dia',
      prodDia.toStringAsFixed(2),
      colors.primary,
      Icons.bar_chart,
    );
    final itemEficiencia = buildItem(
      'Eficiência (CONC / CONC+ATR)',
      '${(eficiencia * 100).toStringAsFixed(1)}%',
      colors.info,
      Icons.speed,
    );
    final itemAtraso = buildItem(
      'Atraso médio (dias)',
      atrasoMedio.toStringAsFixed(1),
      colors.danger,
      Icons.timer,
    );

    if (isLight) {
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
      if (isMobile && textScale >= 1.8) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            itemConclusao,
            const SizedBox(height: 8),
            itemProdutividade,
            const SizedBox(height: 8),
            itemEficiencia,
            const SizedBox(height: 8),
            itemAtraso,
          ],
        );
      }

      return Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: itemConclusao),
                const SizedBox(width: 8),
                Expanded(child: itemProdutividade),
              ],
            ),
          ),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: itemEficiencia),
                const SizedBox(width: 8),
                Expanded(child: itemAtraso),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: itemConclusao),
            const SizedBox(width: 8),
            Expanded(child: itemProdutividade),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: itemEficiencia),
            const SizedBox(width: 8),
            Expanded(child: itemAtraso),
          ],
        ),
      ],
    );
  }

  Widget _buildTaskPreviewList(BuildContext context, List<Task> tasks, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    if (tasks.isEmpty) {
      return Text(
        'Nenhuma tarefa',
        style: typography.bodySmall.copyWith(color: colors.textSecondary),
      );
    }
    return Column(
      children: tasks.take(5).map((t) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: isLight ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  t.tarefa,
                  maxLines: isLight ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t.status.isNotEmpty ? t.status : '—',
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTag(BuildContext context, String label, String value, Color color, {bool wrap = false}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    if (isLight) {
      return Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(TFRadius.r4),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label: ',
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              TextSpan(
                text: value,
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          softWrap: true,
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(TFRadius.r4),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: wrap
          ? RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: typography.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: typography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$label: ',
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                Text(
                  value,
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSectionCard(BuildContext context, String title, Widget child, bool isMobile, {double? width}) {
    return SizedBox(
      width: width ?? (isMobile ? double.infinity : 480.0),
      child: TFCard(
        padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(context, title, isMobile),
            const SizedBox(height: TFSpacing.s8),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildTopList(BuildContext context, Map<String, int> data, bool isMobile, {int maxItems = 5}) {
    return DashboardTopRankingList(
      data: data,
      isMobile: isMobile,
      activeTheme: widget.activeTheme ?? ThemeService.getCurrentTheme(),
      maxItems: maxItems,
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title, bool isMobile) {
    final typography = context.tfTypography;
    return Text(
      title,
      style: typography.cardTitle.copyWith(
        fontSize: isMobile ? 14 : 16,
      ),
    );
  }

  Widget _buildStatusDistribution(BuildContext context, Map<String, int> distribution, int total, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    String statusDescricao(String sigla) {
      final key = sigla.trim().toUpperCase();
      const map = {
        'ANDA': 'Em Andamento',
        'ANDAMENTO': 'Em Andamento',
        'PROG': 'Programada',
        'PROGR': 'Programada',
        'CONC': 'Concluída',
        'RPAR': 'Realizado Parcialmente',
        'CANC': 'Cancelada',
      };
      return map[key] ?? sigla;
    }

    if (!isLight) {
      return Column(
        children: distribution.entries.map((entry) {
          final percentage = total > 0 ? (entry.value / total * 100) : 0.0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: isMobile ? 70 : 90,
                  child: Text(
                    statusDescricao(entry.key),
                    style: typography.caption,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(TFRadius.rFull),
                    child: LinearProgressIndicator(
                      value: percentage / 100,
                      minHeight: 8,
                      backgroundColor: colors.surfaceSecondary,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        entry.key.contains('ANDA') ? colors.warning :
                        entry.key.contains('CONC') || entry.key.contains('RPAR') ? colors.success :
                        entry.key.contains('CANC') ? colors.danger :
                        colors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entry.value} (${percentage.toStringAsFixed(1)}%)',
                  style: typography.caption.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
        final useStackedLayout =
            isMobile ||
            (constraints.hasBoundedWidth && constraints.maxWidth < 360.0) ||
            textScale > 1.25;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: distribution.entries.map((entry) {
            final percentage = total > 0 ? (entry.value / total * 100) : 0.0;
            final label = statusDescricao(entry.key);
            final metricText = '${entry.value} (${percentage.toStringAsFixed(1)}%)';
            final barColor = entry.key.contains('ANDA')
                ? colors.warning
                : entry.key.contains('CONC') || entry.key.contains('RPAR')
                    ? colors.success
                    : entry.key.contains('CANC')
                        ? colors.danger
                        : colors.primary;

            final progressBar = ClipRRect(
              borderRadius: BorderRadius.circular(TFRadius.rFull),
              child: LinearProgressIndicator(
                value: percentage / 100,
                minHeight: 8,
                backgroundColor: colors.surfaceSecondary,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            );

            if (useStackedLayout) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: typography.caption,
                            softWrap: true,
                          ),
                        ),
                        const SizedBox(width: TFSpacing.s8),
                        Text(
                          metricText,
                          textAlign: TextAlign.right,
                          style: typography.caption.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: TFSpacing.s4),
                    progressBar,
                  ],
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 150,
                    child: Text(
                      label,
                      style: typography.caption,
                      softWrap: true,
                    ),
                  ),
                  const SizedBox(width: TFSpacing.s8),
                  Expanded(child: progressBar),
                  const SizedBox(width: TFSpacing.s8),
                  Text(
                    metricText,
                    style: typography.caption.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildKeyValueDistributionRow(
    BuildContext context,
    String label,
    int count,
  ) {
    final typography = context.tfTypography;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: typography.bodySmall,
              softWrap: true,
            ),
          ),
          const SizedBox(width: TFSpacing.s8),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text(
              count.toString(),
              textAlign: TextAlign.right,
              style: typography.bodySmall.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeDistribution(BuildContext context, Map<String, int> distribution, bool isMobile) {
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    String tipoDescricao(String sigla) {
      final key = sigla.trim().toUpperCase();
      return _tipoDescricoes[key] ?? sigla;
    }

    return Column(
      children: distribution.entries.map((entry) {
        final label = tipoDescricao(entry.key);
        if (isLight) {
          return _buildKeyValueDistributionRow(context, label, entry.value);
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: typography.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                entry.value.toString(),
                style: typography.bodySmall.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRegionalDistribution(BuildContext context, Map<String, int> distribution, bool isMobile) {
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);

    return Column(
      children: distribution.entries.map((entry) {
        if (isLight) {
          return _buildKeyValueDistributionRow(context, entry.key, entry.value);
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                entry.key,
                style: typography.bodySmall,
              ),
              Text(
                entry.value.toString(),
                style: typography.bodySmall.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Componente testável dos três rankings do Dashboard de Atividades
/// (`Top Executores`, `Top Locais` e `Distribuição por Coordenador`).
///
/// Pode ser montado de forma isolada sem Supabase.
/// Evolução exclusiva do tema Claro (excluindo Escuro e AXIA):
/// - Em largura estreita: nome na linha superior com contagem alinhada à direita
///   (com quebra de linha e suporte a texto ampliado) e barra proporcional abaixo.
/// - Em desktop: preserva densidade e alinhamento existentes, adicionando tooltip
///   para leitura de nomes truncados.
/// Nos temas Escuro e AXIA preserva integralmente o layout original.
class DashboardTopRankingList extends StatelessWidget {
  /// Limiar de largura interna de conteúdo abaixo do qual o layout estreito
  /// é ativado no tema Claro. No desktop, o card do Dashboard tem largura fixa
  /// de 420px (~394px úteis internos), ficando acima deste limiar.
  static const double narrowContentWidthThreshold = 380.0;

  final Map<String, int> data;
  final bool isMobile;
  final AppTheme activeTheme;
  final int maxItems;

  const DashboardTopRankingList({
    super.key,
    required this.data,
    required this.isMobile,
    required this.activeTheme,
    this.maxItems = 5,
  });

  /// Ordena e limita as entradas exatamente como no ranking original:
  /// ordem decrescente de valor, preservando a ordem existente em empates
  /// (ordenação estável de `List.sort`) e respeitando [maxItems].
  static List<MapEntry<String, int>> sortedTopEntries(
    Map<String, int> data, {
    int maxItems = 5,
  }) {
    if (data.isEmpty || maxItems <= 0) {
      return const <MapEntry<String, int>>[];
    }
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(maxItems).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final top = sortedTopEntries(data, maxItems: maxItems);
    if (top.isEmpty) {
      return Text(
        'Nenhum dado disponível',
        style: typography.bodySmall.copyWith(color: colors.textSecondary),
      );
    }

    final maxValue = top.first.value;
    if (activeTheme != AppTheme.light) {
      return _buildHorizontalList(
        top,
        maxValue,
        colors,
        typography,
        comTooltip: false,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveIsNarrow =
            isMobile ||
            (constraints.hasBoundedWidth &&
                constraints.maxWidth < narrowContentWidthThreshold);

        if (effectiveIsNarrow) {
          return _buildLightNarrowList(top, maxValue, colors, typography);
        }

        return _buildHorizontalList(
          top,
          maxValue,
          colors,
          typography,
          comTooltip: true,
        );
      },
    );
  }

  Widget _buildProgressBar(double pct, TFSemanticColors colors) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(TFRadius.rFull),
      child: LinearProgressIndicator(
        value: pct,
        minHeight: 8,
        backgroundColor: colors.surfaceSecondary,
        valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
      ),
    );
  }

  Widget _buildLightNarrowList(
    List<MapEntry<String, int>> top,
    int maxValue,
    TFSemanticColors colors,
    TFTypography typography,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: top.map((e) {
        final pct = maxValue == 0 ? 0.0 : e.value / maxValue;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      e.key,
                      style: typography.bodySmall.copyWith(
                        color: colors.textPrimary,
                      ),
                      softWrap: true,
                    ),
                  ),
                  const SizedBox(width: TFSpacing.s8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 28),
                    child: Text(
                      e.value.toString(),
                      textAlign: TextAlign.right,
                      style: typography.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: TFSpacing.s4),
              _buildProgressBar(pct, colors),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHorizontalList(
    List<MapEntry<String, int>> top,
    int maxValue,
    TFSemanticColors colors,
    TFTypography typography, {
    required bool comTooltip,
  }) {
    return Column(
      children: top.map((e) {
        final pct = maxValue == 0 ? 0.0 : e.value / maxValue;
        final label = Text(
          e.key,
          style: typography.bodySmall,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: comTooltip
                    ? Tooltip(
                        message: e.key,
                        waitDuration: const Duration(milliseconds: 300),
                        child: label,
                      )
                    : label,
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 80,
                child: Text(
                  e.value.toString(),
                  textAlign: TextAlign.right,
                  style: typography.bodySmall.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _buildProgressBar(pct, colors),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}




