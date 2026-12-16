import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';

class DashboardNotaItem {
  final String? statusSistema;
  final String? textPrioridade;
  final String? tipo;
  final num? diasRestantes;

  const DashboardNotaItem({
    this.statusSistema,
    this.textPrioridade,
    this.tipo,
    this.diasRestantes,
  });
}

class DashboardOrdemItem {
  final String? statusSistema;
  final String? tipo;

  const DashboardOrdemItem({
    this.statusSistema,
    this.tipo,
  });
}

class DashboardATItem {
  final String? statusSistema;

  const DashboardATItem({
    this.statusSistema,
  });
}

class DashboardSIItem {
  final String? statusSistema;
  final String? tipo;

  const DashboardSIItem({
    this.statusSistema,
    this.tipo,
  });
}

class ComprehensiveDashboard extends StatefulWidget {
  final TaskService taskService;
  final List<Task>? filteredTasks;
  final Future<List<DashboardNotaItem>> Function()? notasLoader;
  final Future<List<DashboardOrdemItem>> Function()? ordensLoader;
  final Future<List<DashboardATItem>> Function()? atsLoader;
  final Future<List<DashboardSIItem>> Function()? sisLoader;

  const ComprehensiveDashboard({
    super.key,
    required this.taskService,
    this.filteredTasks,
    this.notasLoader,
    this.ordensLoader,
    this.atsLoader,
    this.sisLoader,
  });

  @override
  State<ComprehensiveDashboard> createState() => _ComprehensiveDashboardState();
}

class _ComprehensiveDashboardState extends State<ComprehensiveDashboard> {
  late final NotaSAPService _notaSAPService = NotaSAPService();
  late final OrdemService _ordemService = OrdemService();
  late final ATService _atService = ATService();
  late final SIService _siService = SIService();

  bool _isLoading = true;
  int _loadSeq = 0;
  String? _loadError;
  Map<String, dynamic> _stats = {};

  @override
  void didUpdateWidget(covariant ComprehensiveDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameTasksList(oldWidget.filteredTasks, widget.filteredTasks)) {
      _loadAllStats();
    }
  }

  bool _sameTasksList(List<Task>? a, List<Task>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].status != b[i].status) {
        return false;
      }
    }
    return true;
  }

  bool _isDarkTheme(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  bool _isAxiaTheme(BuildContext context) {
    final colors = context.tfColors;
    return colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
  }

  bool _isLightTheme(BuildContext context) {
    return !_isDarkTheme(context) && !_isAxiaTheme(context);
  }

  @override
  void initState() {
    super.initState();
    _loadAllStats();
  }

  Future<void> _loadAllStats() async {
    final seq = ++_loadSeq;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      // Carregar todas as estatísticas em paralelo
      final results = await Future.wait([
        _loadTaskStats(),
        _loadNotasStats(),
        _loadOrdensStats(),
        _loadATsStats(),
        _loadSIsStats(),
      ]);

      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _stats = {
          'tarefas': results[0],
          'notas': results[1],
          'ordens': results[2],
          'ats': results[3],
          'sis': results[4],
        };
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar estatísticas: $e');
      if (mounted && seq == _loadSeq) {
        setState(() {
          _isLoading = false;
          _loadError = 'Não foi possível carregar as estatísticas.';
        });
      }
    }
  }

  Future<Map<String, dynamic>> _loadTaskStats() async {
    final tasks = widget.filteredTasks ?? [];
    
    if (tasks.isEmpty && widget.filteredTasks == null) {
      return {
        'total': 0,
        'emAndamento': 0,
        'concluidas': 0,
        'programadas': 0,
        'vencidas': 0,
        'porStatus': <String, int>{},
        'porTipo': <String, int>{},
      };
    }

    final now = DateTime.now();
    int total = tasks.length;
    int emAndamento = 0;
    int concluidas = 0;
    int programadas = 0;
    int vencidas = 0;

    final porStatus = <String, int>{};
    final porTipo = <String, int>{};

    for (var task in tasks) {
      final status = task.status.toUpperCase();
      final currentStatusCount = porStatus[status] ?? 0;
      porStatus[status] = currentStatusCount + 1;

      final tipo = task.tipo;
      final currentTipoCount = porTipo[tipo] ?? 0;
      porTipo[tipo] = currentTipoCount + 1;

      if (status.contains('CONCLU') || status.contains('FINALIZ')) {
        concluidas++;
      } else if (status.contains('ANDAMENTO') || status.contains('EXEC')) {
        emAndamento++;
      } else if (task.dataInicio.isAfter(now)) {
        programadas++;
      }

      if (task.dataFim.isBefore(now) && !status.contains('CONCLU')) {
        vencidas++;
      }
    }

    return {
      'total': total,
      'emAndamento': emAndamento,
      'concluidas': concluidas,
      'programadas': programadas,
      'vencidas': vencidas,
      'porStatus': porStatus,
      'porTipo': porTipo,
    };
  }

  Future<Map<String, dynamic>> _loadNotasStats() async {
    final notas = widget.notasLoader != null
        ? await widget.notasLoader!()
        : (await _notaSAPService.getAllNotas())
            .map(
              (nota) => DashboardNotaItem(
                statusSistema: nota.statusSistema,
                textPrioridade: nota.textPrioridade,
                tipo: nota.tipo,
                diasRestantes: nota.diasRestantes,
              ),
            )
            .toList();

    int total = notas.length;
    int abertas = 0;
    int concluidas = 0;
    int vencidas = 0;
    int semPrazo = 0;
    int emRisco = 0;

    final porStatus = <String, int>{};
    final porPrioridade = <String, int>{};
    final porTipo = <String, int>{};

    for (var nota in notas) {
      final status = nota.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;

      final prioridade = nota.textPrioridade ?? 'Sem Prioridade';
      porPrioridade[prioridade] = (porPrioridade[prioridade] ?? 0) + 1;

      final tipo = nota.tipo ?? 'Sem Tipo';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;

      if (status.contains('MSEN')) {
        concluidas++;
      } else {
        abertas++;
      }

      final diasRestantes = nota.diasRestantes;
      if (diasRestantes == null) {
        semPrazo++;
      } else if (diasRestantes <= 0) {
        vencidas++;
      } else if (diasRestantes <= 30) {
        emRisco++;
      }
    }

    return {
      'total': total,
      'abertas': abertas,
      'concluidas': concluidas,
      'vencidas': vencidas,
      'semPrazo': semPrazo,
      'emRisco': emRisco,
      'porStatus': porStatus,
      'porPrioridade': porPrioridade,
      'porTipo': porTipo,
    };
  }

  Future<Map<String, dynamic>> _loadOrdensStats() async {
    final ordens = widget.ordensLoader != null
        ? await widget.ordensLoader!()
        : (await _ordemService.getAllOrdens())
            .map(
              (ordem) => DashboardOrdemItem(
                statusSistema: ordem.statusSistema,
                tipo: ordem.tipo,
              ),
            )
            .toList();

    int total = ordens.length;
    final porStatus = <String, int>{};
    final porTipo = <String, int>{};

    for (var ordem in ordens) {
      final status = ordem.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;

      final tipo = ordem.tipo ?? 'Sem Tipo';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;
    }

    return {
      'total': total,
      'porStatus': porStatus,
      'porTipo': porTipo,
    };
  }

  Future<Map<String, dynamic>> _loadATsStats() async {
    final ats = widget.atsLoader != null
        ? await widget.atsLoader!()
        : (await _atService.getAllATs())
            .map((at) => DashboardATItem(statusSistema: at.statusSistema))
            .toList();

    int total = ats.length;
    final porStatus = <String, int>{};

    for (var at in ats) {
      final status = at.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;
    }

    return {
      'total': total,
      'porStatus': porStatus,
    };
  }

  Future<Map<String, dynamic>> _loadSIsStats() async {
    final sis = widget.sisLoader != null
        ? await widget.sisLoader!()
        : (await _siService.getAllSIs())
            .map(
              (si) => DashboardSIItem(
                statusSistema: si.statusSistema,
                tipo: si.tipo,
              ),
            )
            .toList();

    int total = sis.length;
    final porStatus = <String, int>{};
    final porTipo = <String, int>{};

    for (var si in sis) {
      final status = si.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;

      final tipo = si.tipo ?? 'Sem Tipo';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;
    }

    return {
      'total': total,
      'porStatus': porStatus,
      'porTipo': porTipo,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);

    if (_isLoading) {
      return const Center(
        child: TFLoading(message: 'Carregando estatísticas consolidadas...'),
      );
    }

    if (_loadError != null && _stats.isEmpty) {
      return Center(
        child: TFEmptyState(
          icon: Icons.error_outline,
          title: 'Erro ao carregar painel',
          description: _loadError!,
          action: TFButton(
            label: 'Tentar novamente',
            variant: TFButtonVariant.primary,
            onPressed: _loadAllStats,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewportConstraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final isNarrow = viewportConstraints.maxWidth < 400;
            final scrollLightHeader = isLight &&
                viewportConstraints.maxHeight < 700 &&
                textScale >= 1.75;
            final contentPadding = isLight && isNarrow ? 12.0 : spacing.md;

            return Column(
              children: [
                if (!isLight)
                  TFPageHeader(
                    title: 'Dashboard Geral',
                    subtitle:
                        'Visão geral e consolidação operacional de atividades e integrações SAP.',
                    secondaryActions: [
                      TFIconButton(
                        icon: TFIcons.refresh,
                        tooltip: 'Atualizar Dados',
                        onPressed: _loadAllStats,
                      ),
                    ],
                  )
                else if (!scrollLightHeader)
                  _buildLightHeader(
                    context,
                    availableWidth: viewportConstraints.maxWidth,
                    isInlineScroll: false,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: isLight ? TFPrimitiveColors.navy800 : colors.primary,
                    onRefresh: _loadAllStats,
                    child: SingleChildScrollView(
                      key: const Key('dashboard_scroll_view'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.all(contentPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (scrollLightHeader) ...[
                            _buildLightHeader(
                              context,
                              availableWidth:
                                  viewportConstraints.maxWidth - (contentPadding * 2),
                              isInlineScroll: true,
                            ),
                            SizedBox(height: spacing.md),
                          ],
                          _buildOverviewCards(context),
                          SizedBox(height: spacing.md),
                          _buildTarefasSection(context),
                          SizedBox(height: spacing.md),
                          _buildNotasSection(context),
                          SizedBox(height: spacing.md),
                          _buildSAPSection(context),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLightHeader(
    BuildContext context, {
    required double availableWidth,
    required bool isInlineScroll,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final showLeadingBadge = availableWidth >= 420;
    final horizontalPadding = availableWidth < 400 ? 12.0 : spacing.md;
    final verticalPadding = availableWidth < 400 ? 12.0 : spacing.md;

    final headerContent = DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          left: BorderSide(color: TFPrimitiveColors.navy800, width: 4),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (showLeadingBadge) ...[
                  Container(
                    padding: EdgeInsets.all(spacing.sm),
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy800,
                      borderRadius: TFRadius.borderRadiusMd,
                    ),
                    child: const Icon(
                      Icons.dashboard_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                ],
                Expanded(
                  child: Text(
                    'Dashboard Geral',
                    style: typography.sectionTitle.copyWith(
                      color: TFPrimitiveColors.navy800,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: spacing.xs),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.navy50,
                    borderRadius: TFRadius.borderRadiusMd,
                    border: Border.all(
                      color: TFPrimitiveColors.navy800.withValues(alpha: 0.2),
                    ),
                  ),
                  child: TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Atualizar Dados',
                    onPressed: _loadAllStats,
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Text(
              'Visão geral e consolidação operacional de atividades e integrações SAP.',
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );

    if (isInlineScroll) {
      return Container(
        key: const Key('dashboard_light_header'),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(
            color: TFPrimitiveColors.navy800.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: TFRadius.borderRadiusMd,
          child: headerContent,
        ),
      );
    }

    return Container(
      key: const Key('dashboard_light_header'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(
            color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: headerContent,
    );
  }

  Widget _buildOverviewCards(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final isLight = _isLightTheme(context);

    final tarefas = _stats['tarefas'] as Map<String, dynamic>? ?? {};
    final notas = _stats['notas'] as Map<String, dynamic>? ?? {};
    final ordens = _stats['ordens'] as Map<String, dynamic>? ?? {};
    final ats = _stats['ats'] as Map<String, dynamic>? ?? {};
    final sis = _stats['sis'] as Map<String, dynamic>? ?? {};

    final totalGeral = (tarefas['total'] as int? ?? 0) +
        (notas['total'] as int? ?? 0) +
        (ordens['total'] as int? ?? 0) +
        (ats['total'] as int? ?? 0) +
        (sis['total'] as int? ?? 0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isDesktop = constraints.maxWidth >= TFBreakpoints.md;
        final isTablet = constraints.maxWidth >= TFBreakpoints.sm && !isDesktop;

        final desiredColumns = (isDesktop && textScale <= 1.25)
            ? 5
            : ((isDesktop || isTablet) ? 3 : 2);
        final minCardWidth = 105.0 * textScale.clamp(1.0, 2.5);
        final fittingColumns = ((constraints.maxWidth + spacing.sm) /
                (minCardWidth + spacing.sm))
            .floor()
            .clamp(1, desiredColumns);

        if (isLight) {
          final isCompactCard = constraints.maxWidth < 400 || textScale >= 1.5;
          final minHeight = isDesktop && textScale <= 1.1 ? 112.0 : 0.0;
          final cards = [
            _buildLightOverviewCard(
              context,
              cardKey: const Key('dashboard_kpi_total_geral'),
              title: 'Total Geral',
              value: totalGeral.toString(),
              icon: Icons.apps_rounded,
              accentColor: TFPrimitiveColors.navy800,
              isHighlight: true,
              isCompact: isCompactCard,
              minHeight: minHeight,
            ),
            _buildLightOverviewCard(
              context,
              cardKey: const Key('dashboard_kpi_tarefas'),
              title: 'Tarefas',
              value: (tarefas['total'] as int? ?? 0).toString(),
              icon: Icons.assignment_rounded,
              accentColor: TFPrimitiveColors.amber600,
              isCompact: isCompactCard,
              minHeight: minHeight,
            ),
            _buildLightOverviewCard(
              context,
              cardKey: const Key('dashboard_kpi_notas_sap'),
              title: 'Notas SAP',
              value: (notas['total'] as int? ?? 0).toString(),
              icon: Icons.description_rounded,
              accentColor: TFPrimitiveColors.blue600,
              isCompact: isCompactCard,
              minHeight: minHeight,
            ),
            _buildLightOverviewCard(
              context,
              cardKey: const Key('dashboard_kpi_ordens'),
              title: 'Ordens',
              value: (ordens['total'] as int? ?? 0).toString(),
              icon: Icons.receipt_long_rounded,
              accentColor: TFPrimitiveColors.navy700,
              isCompact: isCompactCard,
              minHeight: minHeight,
            ),
            _buildLightOverviewCard(
              context,
              cardKey: const Key('dashboard_kpi_ats_sis'),
              title: 'ATs + SIs',
              value: ((ats['total'] as int? ?? 0) + (sis['total'] as int? ?? 0))
                  .toString(),
              icon: Icons.engineering_rounded,
              accentColor: TFPrimitiveColors.green600,
              isCompact: isCompactCard,
              minHeight: minHeight,
            ),
          ];

          return _buildResponsiveCardRows(
            key: const Key('dashboard_overview_grid'),
            cards: cards,
            columns: fittingColumns,
            spacing: spacing.sm,
          );
        }

        final cards = [
          _buildOverviewCard(
            context,
            'Total Geral',
            totalGeral.toString(),
            Icons.apps_rounded,
            colors.primary,
            cardKey: const Key('dashboard_kpi_total_geral'),
          ),
          _buildOverviewCard(
            context,
            'Tarefas',
            (tarefas['total'] as int? ?? 0).toString(),
            Icons.assignment_rounded,
            colors.warning,
            cardKey: const Key('dashboard_kpi_tarefas'),
          ),
          _buildOverviewCard(
            context,
            'Notas SAP',
            (notas['total'] as int? ?? 0).toString(),
            Icons.description_rounded,
            colors.info,
            cardKey: const Key('dashboard_kpi_notas_sap'),
          ),
          _buildOverviewCard(
            context,
            'Ordens',
            (ordens['total'] as int? ?? 0).toString(),
            Icons.receipt_long_rounded,
            colors.info,
            cardKey: const Key('dashboard_kpi_ordens'),
          ),
          _buildOverviewCard(
            context,
            'ATs + SIs',
            ((ats['total'] as int? ?? 0) + (sis['total'] as int? ?? 0))
                .toString(),
            Icons.engineering_rounded,
            colors.success,
            cardKey: const Key('dashboard_kpi_ats_sis'),
          ),
        ];

        final preserveLegacyGrid =
            textScale <= 1.25 && constraints.maxWidth >= TFBreakpoints.sm;
        if (preserveLegacyGrid) {
          final crossAxisCount = isDesktop ? 5 : (isTablet ? 3 : 2);
          return GridView.count(
            key: const Key('dashboard_overview_grid'),
            crossAxisCount: crossAxisCount,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: spacing.sm,
            crossAxisSpacing: spacing.sm,
            childAspectRatio: isDesktop ? 1.6 : (isTablet ? 1.4 : 1.2),
            children: cards,
          );
        }

        return _buildResponsiveCardRows(
          key: const Key('dashboard_overview_grid'),
          cards: cards,
          columns: fittingColumns,
          spacing: spacing.sm,
        );
      },
    );
  }

  Widget _buildResponsiveCardRows({
    Key? key,
    required List<Widget> cards,
    required int columns,
    required double spacing,
  }) {
    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += columns) {
      final rowChildren = <Widget>[];
      for (int j = 0; j < columns; j++) {
        if (j > 0) {
          rowChildren.add(SizedBox(width: spacing));
        }
        final index = i + j;
        if (index < cards.length) {
          rowChildren.add(Expanded(child: cards[index]));
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      if (i > 0) {
        rows.add(SizedBox(height: spacing));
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
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildLightOverviewCard(
    BuildContext context, {
    required Key cardKey,
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
    bool isHighlight = false,
    required bool isCompact,
    required double minHeight,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final cardPadding = isCompact ? 12.0 : spacing.md;

    return Container(
      key: cardKey,
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: isHighlight ? TFPrimitiveColors.navy50 : colors.surface,
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(
          color: isHighlight
              ? TFPrimitiveColors.navy800.withValues(alpha: 0.28)
              : TFPrimitiveColors.navy800.withValues(alpha: 0.14),
        ),
        boxShadow: [
          BoxShadow(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: TFRadius.borderRadiusMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 3, color: accentColor),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: typography.bodySmall.copyWith(
                              color: isHighlight
                                  ? TFPrimitiveColors.navy800
                                  : colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: spacing.xs),
                        Container(
                          padding: EdgeInsets.all(spacing.xs),
                          decoration: BoxDecoration(
                            color: isHighlight
                                ? TFPrimitiveColors.navy800
                                : accentColor.withValues(alpha: 0.12),
                            borderRadius: TFRadius.borderRadiusSm,
                          ),
                          child: Icon(
                            icon,
                            color: isHighlight ? Colors.white : accentColor,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.sm),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: typography.sectionTitle.copyWith(
                          color: isHighlight
                              ? TFPrimitiveColors.navy800
                              : TFPrimitiveColors.navy900,
                          fontWeight: FontWeight.bold,
                          fontSize: isCompact ? 24 : 26,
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

  Widget _buildOverviewCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color, {
    Key? cardKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return KeyedSubtree(
      key: cardKey,
      child: TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: textScale > 1.25 ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: spacing.xs),
                Container(
                  padding: EdgeInsets.all(spacing.xs),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: TFRadius.borderRadiusSm,
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
              ],
            ),
            if (textScale > 1.25) SizedBox(height: spacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: typography.sectionTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 26,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTarefasSection(BuildContext context) {
    final colors = context.tfColors;
    final tarefas = _stats['tarefas'] as Map<String, dynamic>? ?? {};

    return _buildSectionCard(
      context,
      'Tarefas Operacionais',
      Icons.assignment_outlined,
      colors.warning,
      [
        _buildStatRow(context, 'Total', (tarefas['total'] as int? ?? 0).toString(), colors.info),
        _buildStatRow(context, 'Em Andamento', (tarefas['emAndamento'] as int? ?? 0).toString(), colors.warning),
        _buildStatRow(context, 'Concluídas', (tarefas['concluidas'] as int? ?? 0).toString(), colors.success),
        _buildStatRow(context, 'Programadas', (tarefas['programadas'] as int? ?? 0).toString(), colors.primary),
        if ((tarefas['vencidas'] as int? ?? 0) > 0)
          _buildStatRow(context, 'Vencidas', (tarefas['vencidas'] as int? ?? 0).toString(), colors.danger),
      ],
      _buildDistributionChart(context, tarefas['porStatus'] as Map<String, int>? ?? {}),
      sectionKey: const Key('dashboard_section_tarefas'),
    );
  }

  Widget _buildNotasSection(BuildContext context) {
    final colors = context.tfColors;
    final notas = _stats['notas'] as Map<String, dynamic>? ?? {};

    return _buildSectionCard(
      context,
      'Notas SAP',
      Icons.description_outlined,
      colors.info,
      [
        _buildStatRow(context, 'Total', (notas['total'] as int? ?? 0).toString(), colors.info),
        _buildStatRow(context, 'Abertas', (notas['abertas'] as int? ?? 0).toString(), colors.warning),
        _buildStatRow(context, 'Concluídas', (notas['concluidas'] as int? ?? 0).toString(), colors.success),
        _buildStatRow(context, 'Vencidas', (notas['vencidas'] as int? ?? 0).toString(), colors.danger),
        _buildStatRow(context, 'Em Risco', (notas['emRisco'] as int? ?? 0).toString(), colors.warning),
        _buildStatRow(context, 'Sem Prazo', (notas['semPrazo'] as int? ?? 0).toString(), colors.textSecondary),
      ],
      _buildDistributionChart(context, notas['porPrioridade'] as Map<String, int>? ?? {}),
      sectionKey: const Key('dashboard_section_notas'),
    );
  }

  Widget _buildSAPSection(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    final ordens = _stats['ordens'] as Map<String, dynamic>? ?? {};
    final ats = _stats['ats'] as Map<String, dynamic>? ?? {};
    final sis = _stats['sis'] as Map<String, dynamic>? ?? {};

    return LayoutBuilder(
      key: const Key('dashboard_section_sap'),
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < TFBreakpoints.sm;

        if (isMobile) {
          return Column(
            children: [
              _buildMiniCard(
                context,
                'Ordens SAP',
                (ordens['total'] as int? ?? 0).toString(),
                Icons.receipt_long_outlined,
                colors.info,
                cardKey: const Key('dashboard_mini_card_ordens'),
              ),
              SizedBox(height: spacing.sm),
              _buildMiniCard(
                context,
                'Autorizações de Trabalho (ATs)',
                (ats['total'] as int? ?? 0).toString(),
                Icons.engineering_outlined,
                colors.primary,
                cardKey: const Key('dashboard_mini_card_ats'),
              ),
              SizedBox(height: spacing.sm),
              _buildMiniCard(
                context,
                'Solicitações de Intervenção (SIs)',
                (sis['total'] as int? ?? 0).toString(),
                Icons.info_outline,
                colors.success,
                cardKey: const Key('dashboard_mini_card_sis'),
              ),
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildMiniCard(
                  context,
                  'Ordens SAP',
                  (ordens['total'] as int? ?? 0).toString(),
                  Icons.receipt_long_outlined,
                  colors.info,
                  cardKey: const Key('dashboard_mini_card_ordens'),
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: _buildMiniCard(
                  context,
                  'Autorizações de Trabalho (ATs)',
                  (ats['total'] as int? ?? 0).toString(),
                  Icons.engineering_outlined,
                  colors.primary,
                  cardKey: const Key('dashboard_mini_card_ats'),
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: _buildMiniCard(
                  context,
                  'Solicitações de Intervenção (SIs)',
                  (sis['total'] as int? ?? 0).toString(),
                  Icons.info_outline,
                  colors.success,
                  cardKey: const Key('dashboard_mini_card_sis'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionCard(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    List<Widget> stats,
    Widget? chart, {
    Key? sectionKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < TFBreakpoints.sm;
        final headerWidget = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(spacing.xs),
              decoration: BoxDecoration(
                color: isLight
                    ? TFPrimitiveColors.navy50
                    : color.withValues(alpha: 0.12),
                borderRadius: TFRadius.borderRadiusSm,
                border: isLight
                    ? Border.all(
                        color: TFPrimitiveColors.navy800.withValues(alpha: 0.16),
                      )
                    : null,
              ),
              child: Icon(
                icon,
                color: isLight ? TFPrimitiveColors.navy800 : color,
                size: 20,
              ),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                title,
                style: typography.sectionTitle.copyWith(
                  color: isLight ? TFPrimitiveColors.navy800 : colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );

        final bodyWidget = isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...stats,
                  if (chart != null) ...[
                    SizedBox(height: spacing.md),
                    chart,
                  ],
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(children: stats),
                  ),
                  if (chart != null) ...[
                    SizedBox(width: spacing.lg),
                    Expanded(
                      flex: 3,
                      child: chart,
                    ),
                  ],
                ],
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            headerWidget,
            if (isLight) ...[
              SizedBox(height: spacing.sm),
              Divider(
                height: 1,
                thickness: 1,
                color: TFPrimitiveColors.navy800.withValues(alpha: 0.10),
              ),
              SizedBox(height: spacing.sm),
            ] else
              SizedBox(height: spacing.md),
            bodyWidget,
          ],
        );
      },
    );

    if (isLight) {
      final textScale = MediaQuery.textScalerOf(context).scale(1.0);
      final screenWidth = MediaQuery.sizeOf(context).width;
      final cardPadding =
          (screenWidth < 400 || textScale >= 1.75) ? 12.0 : spacing.md;
      return Container(
        key: sectionKey,
        padding: EdgeInsets.all(cardPadding),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(
            color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
          ),
          boxShadow: [
            BoxShadow(
              color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: content,
      );
    }

    return KeyedSubtree(
      key: sectionKey,
      child: TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: content,
      ),
    );
  }

  Color _lightBadgeForeground(BuildContext context, Color semanticColor) {
    final colors = context.tfColors;
    if (semanticColor == colors.warning) return TFPrimitiveColors.amber700;
    if (semanticColor == colors.success) return TFPrimitiveColors.green700;
    if (semanticColor == colors.danger) return TFPrimitiveColors.red700;
    if (semanticColor == colors.primary || semanticColor == colors.info) {
      return TFPrimitiveColors.navy800;
    }
    return TFPrimitiveColors.slate700;
  }

  Color _lightBadgeBackground(BuildContext context, Color semanticColor) {
    final colors = context.tfColors;
    if (semanticColor == colors.warning) return TFPrimitiveColors.amber50;
    if (semanticColor == colors.success) return TFPrimitiveColors.green50;
    if (semanticColor == colors.danger) return TFPrimitiveColors.red50;
    if (semanticColor == colors.primary || semanticColor == colors.info) {
      return TFPrimitiveColors.navy50;
    }
    return TFPrimitiveColors.slate100;
  }

  Widget _buildStatRow(BuildContext context, String label, String value, Color color) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);

    final badgeForeground = isLight ? _lightBadgeForeground(context, color) : color;
    final badgeBackground = isLight
        ? _lightBadgeBackground(context, color)
        : color.withValues(alpha: 0.12);
    final badgeBorder = isLight
        ? badgeForeground.withValues(alpha: 0.22)
        : color.withValues(alpha: 0.2);

    return Container(
      padding: EdgeInsets.symmetric(vertical: spacing.xs),
      decoration: isLight
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.borderSubtle.withValues(alpha: 0.6),
                ),
              ),
            )
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: typography.bodyMedium.copyWith(
                color: isLight ? colors.textPrimary : colors.textSecondary,
                fontWeight: isLight ? FontWeight.w500 : null,
              ),
            ),
          ),
          SizedBox(width: spacing.sm),
          Container(
            padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: 3),
            decoration: BoxDecoration(
              color: badgeBackground,
              borderRadius: TFRadius.borderRadiusSm,
              border: Border.all(color: badgeBorder),
            ),
            child: Text(
              value,
              style: typography.bodySmall.copyWith(
                fontWeight: FontWeight.bold,
                color: badgeForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistributionChart(BuildContext context, Map<String, int> distribution) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    if (distribution.isEmpty) {
      return Center(
        child: Text(
          'Sem dados cadastrados',
          style: typography.caption.copyWith(color: colors.textSecondary),
        ),
      );
    }

    final total = distribution.values.fold(0, (a, b) => a + b);

    final chartContent = LayoutBuilder(
      builder: (context, constraints) {
        final useWrapHeader =
            textScale >= 1.5 && constraints.maxWidth < 360;

        return Column(
          children: distribution.entries.take(5).map((entry) {
            final percentage = total > 0 ? (entry.value / total * 100) : 0.0;
            final barColor = _getColorForStatus(context, entry.key);
            final countLabel = '${entry.value} (${percentage.toStringAsFixed(1)}%)';

            return Padding(
              padding: EdgeInsets.symmetric(
                vertical: isLight ? spacing.xs : spacing.xxs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (useWrapHeader)
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: spacing.sm,
                        runSpacing: spacing.xxs,
                        children: [
                          Text(
                            entry.key,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                              fontWeight: isLight ? FontWeight.w600 : null,
                            ),
                          ),
                          Text(
                            countLabel,
                            style: typography.caption.copyWith(
                              color: isLight
                                  ? TFPrimitiveColors.navy800
                                  : colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                              fontWeight: isLight ? FontWeight.w600 : null,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Text(
                          countLabel,
                          style: typography.caption.copyWith(
                            color: isLight
                                ? TFPrimitiveColors.navy800
                                : colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  SizedBox(height: spacing.xxs),
                  ClipRRect(
                    borderRadius: TFRadius.borderRadiusFull,
                    child: LinearProgressIndicator(
                      value: percentage / 100,
                      backgroundColor: isLight
                          ? TFPrimitiveColors.navy100.withValues(alpha: 0.7)
                          : colors.surfaceSecondary,
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      minHeight: isLight ? 8 : 6,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );

    if (isLight) {
      return Container(
        padding: EdgeInsets.all(spacing.sm),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: TFRadius.borderRadiusSm,
          border: Border.all(color: colors.borderSubtle),
        ),
        child: chartContent,
      );
    }

    return chartContent;
  }

  Widget _buildMiniCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color, {
    Key? cardKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    if (isLight) {
      final accentColor = color == colors.primary
          ? TFPrimitiveColors.navy800
          : color;
      return Container(
        key: cardKey,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(
            color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
          ),
          boxShadow: [
            BoxShadow(
              color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: TFRadius.borderRadiusMd,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: accentColor, width: 3.5),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(spacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(spacing.sm),
                    decoration: BoxDecoration(
                      color: accentColor == TFPrimitiveColors.navy800
                          ? TFPrimitiveColors.navy50
                          : accentColor.withValues(alpha: 0.12),
                      borderRadius: TFRadius.borderRadiusMd,
                    ),
                    child: Icon(icon, color: accentColor, size: 24),
                  ),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            value,
                            style: typography.sectionTitle.copyWith(
                              fontWeight: FontWeight.bold,
                              color: TFPrimitiveColors.navy900,
                            ),
                          ),
                        ),
                        SizedBox(height: spacing.xxs),
                        Text(
                          title,
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: cardKey,
      child: TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(spacing.sm),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: TFRadius.borderRadiusMd,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: typography.sectionTitle.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    title,
                    style: typography.caption.copyWith(color: colors.textSecondary),
                    maxLines: textScale > 1.25 ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getColorForStatus(BuildContext context, String status) {
    final colors = context.tfColors;
    final isLight = _isLightTheme(context);
    final upperStatus = status.toUpperCase();

    if (upperStatus.contains('CONCLU') || upperStatus.contains('FINALIZ') || upperStatus.contains('MSEN')) {
      return colors.success;
    } else if (upperStatus.contains('ANDAMENTO') || upperStatus.contains('EXEC') || upperStatus.contains('RISCO')) {
      return colors.warning;
    } else if (upperStatus.contains('PROG') || upperStatus.contains('PLAN') || upperStatus.contains('ALTA')) {
      return isLight ? TFPrimitiveColors.navy800 : colors.primary;
    } else if (upperStatus.contains('VENCI') || upperStatus.contains('ATRAS') || upperStatus.contains('MUITO')) {
      return colors.danger;
    }
    return colors.textSecondary;
  }
}

