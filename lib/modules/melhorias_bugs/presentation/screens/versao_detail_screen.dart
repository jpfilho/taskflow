import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/versao.dart';
import '../../../../models/melhoria_bug.dart';
import '../../../../services/melhorias_bugs_service.dart';
import '../widgets/melhoria_bug_card.dart';
import '../widgets/melhoria_bug_form_dialog.dart';

class VersaoDetailScreen extends StatefulWidget {
  final Versao versao;
  final VoidCallback? onChanged;
  final Future<List<Versao>> Function()? loadVersoes;
  final Future<List<MelhoriaBug>> Function(String versaoId)? loadItems;

  const VersaoDetailScreen({
    super.key,
    required this.versao,
    this.onChanged,
    this.loadVersoes,
    this.loadItems,
  });

  @override
  State<VersaoDetailScreen> createState() => _VersaoDetailScreenState();
}

class _VersaoDetailScreenState extends State<VersaoDetailScreen> {
  MelhoriasBugsService? _serviceInstance;
  MelhoriasBugsService get _service =>
      _serviceInstance ??= MelhoriasBugsService();

  final ScrollController _scrollController = ScrollController();
  List<MelhoriaBug> _items = [];
  List<Versao> _versoes = [];
  bool _loading = true;

  Versao get versao => widget.versao;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final versoes = await (widget.loadVersoes != null
          ? widget.loadVersoes!()
          : _service.getVersoes());
      final items = await (widget.loadItems != null
          ? widget.loadItems!(versao.id)
          : _service.getMelhoriasBugs(
              versaoId: versao.id,
              ativosApenas: false,
            ));
      if (mounted) {
        setState(() {
          _versoes = versoes;
          _items = items;
          _loading = false;
        });
        widget.onChanged?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar itens da versão: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _openForm([MelhoriaBug? item]) async {
    final result = await showDialog<MelhoriaBug>(
      context: context,
      builder: (ctx) => MelhoriaBugFormDialog(
        initial: item ??
            MelhoriaBug(
              id: '',
              tipo: kTipoMelhoria,
              titulo: '',
              status: 'BACKLOG',
              versaoId: versao.id,
            ),
        versoes: _versoes,
        onSave: (mb) => _service.saveMelhoriaBug(mb),
      ),
    );
    if (result != null) _load();
  }

  bool _isTaskFlowLightTheme(BuildContext context, TFSemanticColors colors) {
    final isLightBrightness = Theme.of(context).brightness == Brightness.light;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return isLightBrightness && !isAxia;
  }

  Widget _constrainWidth(Widget child, {required bool constrain}) {
    if (!constrain) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }

  Widget _buildLightPrimaryActionButton({
    required Key buttonKey,
    required String label,
    required TFSemanticColors colors,
    required TFTypography typography,
    bool fullWidth = false,
  }) {
    final button = FilledButton.icon(
      key: buttonKey,
      onPressed: () => _openForm(),
      icon: const Icon(Icons.add_rounded, size: 20),
      label: Text(
        label,
        style: typography.labelMedium.copyWith(
          color: colors.primaryForeground,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: TFPrimitiveColors.navy800,
        foregroundColor: colors.primaryForeground,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
        ),
        elevation: 0,
      ),
    );
    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }

  Widget _buildLightHeader({
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isCompact,
    required double horizontalPadding,
  }) {
    final backButton = DecoratedBox(
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy50,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(color: TFPrimitiveColors.navy100),
      ),
      child: IconButton(
        key: const ValueKey('versao_detail_back_button'),
        icon: const Icon(
          Icons.arrow_back_rounded,
          color: TFPrimitiveColors.navy800,
        ),
        tooltip: 'Voltar',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () => Navigator.of(context).pop(),
      ),
    );

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            versao.nome,
            style: (isCompact ? typography.sectionTitle : typography.pageTitle)
                .copyWith(
              color: TFPrimitiveColors.navy900,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Detalhes da versão e itens vinculados',
          style: typography.bodySmall.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    return Container(
      key: const ValueKey('versao_detail_header'),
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
      child: _constrainWidth(
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            isCompact ? 12 : 14,
            horizontalPadding,
            isCompact ? 12 : 14,
          ),
          child: isCompact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        backButton,
                        const SizedBox(width: 10),
                        Expanded(child: titleBlock),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildLightPrimaryActionButton(
                      buttonKey: const ValueKey('versao_detail_new_item_button'),
                      label: 'Novo Item',
                      colors: colors,
                      typography: typography,
                      fullWidth: true,
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    backButton,
                    const SizedBox(width: 12),
                    Expanded(child: titleBlock),
                    const SizedBox(width: 12),
                    _buildLightPrimaryActionButton(
                      buttonKey: const ValueKey('versao_detail_new_item_button'),
                      label: 'Novo Item',
                      colors: colors,
                      typography: typography,
                    ),
                  ],
                ),
        ),
        constrain: true,
      ),
    );
  }

  Widget _buildLightMetricTile({
    required Key tileKey,
    required IconData icon,
    required String label,
    required String value,
    required Color valueColor,
    required String helperText,
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isCompact,
  }) {
    return MergeSemantics(
      child: Container(
        key: tileKey,
        padding: EdgeInsets.all(isCompact ? 12 : 14),
        decoration: BoxDecoration(
          color: TFPrimitiveColors.navy50,
          borderRadius: TFRadius.borderRadiusSm,
          border: Border.all(color: TFPrimitiveColors.navy100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: typography.labelMedium.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: typography.sectionTitle.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              helperText,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightStatusBadge({
    required String label,
    required TFStatusSeverity severity,
    required IconData icon,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: TFStatusBadge(
        label: label,
        severity: severity,
        icon: icon,
        compact: true,
      ),
    );
  }

  Widget _buildLightSummaryCard({
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isCompact,
    required double horizontalPadding,
    required int total,
    required int concluidos,
    required double progresso,
    required String dataPrev,
  }) {
    final percentual = (progresso * 100).toInt();

    return _constrainWidth(
      Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          isCompact ? 12 : 16,
          horizontalPadding,
          16,
        ),
        child: KeyedSubtree(
          key: const ValueKey('versao_detail_summary_card'),
          child: TFCard(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 20,
              vertical: isCompact ? 14 : 20,
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (versao.descricao != null && versao.descricao!.isNotEmpty) ...[
                Text(
                  versao.descricao!,
                  style: typography.bodyLarge.copyWith(
                    color: colors.textPrimary,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: isCompact ? 12 : 16),
              ],
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(16) / 16;
                  final stackMetrics = constraints.maxWidth < 460 ||
                      (constraints.maxWidth < 600 && textScale >= 1.4);

                  final progressTile = _buildLightMetricTile(
                    tileKey: const ValueKey('versao_detail_progress_metric'),
                    icon: Icons.track_changes_rounded,
                    label: 'Progresso Geral',
                    value: '$percentual% Concluído',
                    valueColor: progresso == 1.0
                        ? TFPrimitiveColors.green700
                        : TFPrimitiveColors.navy800,
                    helperText: total == 0
                        ? 'Sem itens vinculados'
                        : '$concluidos de $total itens concluídos',
                    colors: colors,
                    typography: typography,
                    isCompact: isCompact,
                  );

                  final forecastTile = _buildLightMetricTile(
                    tileKey: const ValueKey('versao_detail_forecast_metric'),
                    icon: Icons.event_rounded,
                    label: 'Previsão de Entrega',
                    value: dataPrev,
                    valueColor: versao.dataPrevistaLancamento != null
                        ? TFPrimitiveColors.navy900
                        : colors.textSecondary,
                    helperText: versao.dataLancamento != null
                        ? 'Lançada em ${DateFormat('dd/MM/yyyy').format(versao.dataLancamento!)}'
                        : (versao.dataPrevistaLancamento != null
                            ? 'Data prevista do ciclo'
                            : 'Definição pendente'),
                    colors: colors,
                    typography: typography,
                    isCompact: isCompact,
                  );

                  if (stackMetrics) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        progressTile,
                        const SizedBox(height: 10),
                        forecastTile,
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: progressTile),
                      const SizedBox(width: 12),
                      Expanded(child: forecastTile),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: TFRadius.borderRadiusFull,
                child: LinearProgressIndicator(
                  key: const ValueKey('versao_detail_progress_bar'),
                  value: progresso,
                  minHeight: 10,
                  backgroundColor: TFPrimitiveColors.navy100,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    progresso == 1.0
                        ? colors.success
                        : TFPrimitiveColors.navy800,
                  ),
                  semanticsLabel: 'Progresso Geral',
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                key: const ValueKey('versao_detail_status_badges'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildLightStatusBadge(
                    label: '$concluidos concluídos',
                    severity: TFStatusSeverity.success,
                    icon: Icons.check_circle_outline,
                  ),
                  _buildLightStatusBadge(
                    label: '${total - concluidos} pendentes',
                    severity: TFStatusSeverity.warning,
                    icon: Icons.pending_actions_outlined,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
      constrain: true,
    );
  }

  Widget _buildLightSectionHeader({
    required TFTypography typography,
    required double horizontalPadding,
    required int total,
  }) {
    return _constrainWidth(
      Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          4,
          horizontalPadding,
          10,
        ),
        child: Wrap(
          key: const ValueKey('versao_detail_items_section_header'),
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.navy800,
                    borderRadius: TFRadius.borderRadiusFull,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'ITENS DESTA VERSÃO',
                      style: typography.labelSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: TFPrimitiveColors.navy800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Semantics(
              label: '$total itens vinculados',
              excludeSemantics: true,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy50,
                  borderRadius: TFRadius.borderRadiusFull,
                  border: Border.all(color: TFPrimitiveColors.navy100),
                ),
                child: Text(
                  total.toString(),
                  style: typography.micro.copyWith(
                    fontWeight: FontWeight.w700,
                    color: TFPrimitiveColors.navy800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      constrain: true,
    );
  }

  Widget _buildLightScaffold({
    required BuildContext context,
    required TFSemanticColors colors,
    required TFTypography typography,
    required int total,
    required int concluidos,
    required double progresso,
    required String dataPrev,
  }) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isCompact = viewportWidth < 600;
    final horizontalPadding = viewportWidth < 400 ? 12.0 : 20.0;

    final header = _buildLightHeader(
      colors: colors,
      typography: typography,
      isCompact: isCompact,
      horizontalPadding: horizontalPadding,
    );

    if (_loading) {
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const Expanded(
                child: Center(
                  child: TFLoading(message: 'Carregando detalhes da versão...'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final scrollView = RefreshIndicator(
      color: TFPrimitiveColors.navy800,
      onRefresh: _load,
      child: CustomScrollView(
        key: const ValueKey('versao_detail_scroll_view'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (isCompact) SliverToBoxAdapter(child: header),
          SliverToBoxAdapter(
            child: _buildLightSummaryCard(
              colors: colors,
              typography: typography,
              isCompact: isCompact,
              horizontalPadding: horizontalPadding,
              total: total,
              concluidos: concluidos,
              progresso: progresso,
              dataPrev: dataPrev,
            ),
          ),
          SliverToBoxAdapter(
            child: _buildLightSectionHeader(
              typography: typography,
              horizontalPadding: horizontalPadding,
              total: total,
            ),
          ),
          if (_items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _constrainWidth(
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    32,
                  ),
                  child: Center(
                    child: TFEmptyState(
                      icon: Icons.assignment_outlined,
                      title: 'Nenhum item vinculado',
                      description:
                          'Esta versão ainda não possui solicitações ou correções associadas.',
                      action: _buildLightPrimaryActionButton(
                        buttonKey:
                            const ValueKey('versao_detail_empty_add_button'),
                        label: 'Adicionar Item',
                        colors: colors,
                        typography: typography,
                      ),
                    ),
                  ),
                ),
                constrain: true,
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                0,
                horizontalPadding,
                32,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = _items[index];
                    return _constrainWidth(
                      MelhoriaBugCard(
                        item: item,
                        onTap: () => _openForm(item),
                        onEdit: () => _openForm(item),
                      ),
                      constrain: true,
                    );
                  },
                  childCount: _items.length,
                ),
              ),
            ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: isCompact
            ? scrollView
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(child: scrollView),
                ],
              ),
      ),
    );
  }

  Widget _buildDefaultScaffold({
    required BuildContext context,
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isMobile,
    required int total,
    required int concluidos,
    required double progresso,
    required String dataPrev,
  }) {
    final percentual = (progresso * 100).toInt();

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              key: const ValueKey('versao_detail_header'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('versao_detail_back_button'),
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colors.textPrimary,
                    ),
                    tooltip: 'Voltar',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            versao.nome,
                            style: typography.pageTitle.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Detalhes da versão e itens vinculados',
                          style: typography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isMobile)
                    KeyedSubtree(
                      key: const ValueKey('versao_detail_new_item_button'),
                      child: TFButton(
                        label: 'Novo Item',
                        leadingIcon: Icons.add_rounded,
                        onPressed: () => _openForm(),
                      ),
                    ),
                ],
              ),
            ),

            // Conteúdo
            Expanded(
              child: _loading
                  ? const Center(
                      child: TFLoading(
                        message: 'Carregando detalhes da versão...',
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: CustomScrollView(
                        key: const ValueKey('versao_detail_scroll_view'),
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          // Card de Resumo da Versão
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                              child: KeyedSubtree(
                                key: const ValueKey(
                                  'versao_detail_summary_card',
                                ),
                                child: TFCard(
                                  padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (versao.descricao != null &&
                                        versao.descricao!.isNotEmpty) ...[
                                      Text(
                                        versao.descricao!,
                                        style: typography.bodyLarge.copyWith(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        final textScale = MediaQuery.textScalerOf(
                                                context)
                                            .scale(16) /
                                            16;
                                        final stackMetrics =
                                            constraints.maxWidth < 420 ||
                                                (constraints.maxWidth < 560 &&
                                                    textScale >= 1.4);

                                        final progressBlock = MergeSemantics(
                                          child: Column(
                                            key: const ValueKey(
                                              'versao_detail_progress_metric',
                                            ),
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Progresso Geral',
                                                style: typography.labelMedium
                                                    .copyWith(
                                                  color: colors.textSecondary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '$percentual% Concluído',
                                                style: typography.sectionTitle
                                                    .copyWith(
                                                  color: colors.primary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );

                                        final forecastBlock = MergeSemantics(
                                          child: Column(
                                            key: const ValueKey(
                                              'versao_detail_forecast_metric',
                                            ),
                                            crossAxisAlignment: stackMetrics
                                                ? CrossAxisAlignment.start
                                                : CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                'Previsão de Entrega',
                                                style: typography.labelMedium
                                                    .copyWith(
                                                  color: colors.textSecondary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                dataPrev,
                                                style: typography.sectionTitle
                                                    .copyWith(
                                                  color: colors.textPrimary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (stackMetrics) {
                                          return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              progressBlock,
                                              const SizedBox(height: 12),
                                              forecastBlock,
                                            ],
                                          );
                                        }

                                        return Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Flexible(child: progressBlock),
                                            const SizedBox(width: 12),
                                            Flexible(child: forecastBlock),
                                          ],
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    ClipRRect(
                                      borderRadius: TFRadius.borderRadiusSm,
                                      child: LinearProgressIndicator(
                                        key: const ValueKey(
                                          'versao_detail_progress_bar',
                                        ),
                                        value: progresso,
                                        minHeight: 8,
                                        backgroundColor: colors.borderSubtle,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          progresso == 1.0
                                              ? colors.success
                                              : colors.primary,
                                        ),
                                        semanticsLabel: 'Progresso Geral',
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      key: const ValueKey(
                                        'versao_detail_status_badges',
                                      ),
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        TFStatusBadge(
                                          label: '$concluidos concluídos',
                                          severity: TFStatusSeverity.success,
                                          icon: Icons.check_circle_outline,
                                          compact: true,
                                        ),
                                        TFStatusBadge(
                                          label:
                                              '${total - concluidos} pendentes',
                                          severity: TFStatusSeverity.warning,
                                          icon: Icons.pending_actions_outlined,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            ),
                          ),

                          // Título da Seção
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Wrap(
                                key: const ValueKey(
                                  'versao_detail_items_section_header',
                                ),
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      'ITENS DESTA VERSÃO',
                                      style: typography.labelSmall.copyWith(
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.2,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Semantics(
                                    label: '$total itens vinculados',
                                    excludeSemantics: true,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceSecondary,
                                        borderRadius:
                                            TFRadius.borderRadiusFull,
                                        border: Border.all(
                                          color: colors.borderSubtle,
                                        ),
                                      ),
                                      child: Text(
                                        total.toString(),
                                        style: typography.micro.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: colors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Lista de Itens
                          if (_items.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: TFEmptyState(
                                  icon: Icons.assignment_outlined,
                                  title: 'Nenhum item vinculado',
                                  description:
                                      'Esta versão ainda não possui solicitações ou correções associadas.',
                                  action: TFButton(
                                    label: 'Adicionar Item',
                                    leadingIcon: Icons.add_rounded,
                                    onPressed: () => _openForm(),
                                  ),
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 96),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final item = _items[index];
                                    return MelhoriaBugCard(
                                      item: item,
                                      onTap: () => _openForm(item),
                                      onEdit: () => _openForm(item),
                                    );
                                  },
                                  childCount: _items.length,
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
      floatingActionButton: isMobile
          ? FloatingActionButton.extended(
              key: const ValueKey('versao_detail_new_item_button'),
              onPressed: () => _openForm(),
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              label: const Text('Novo Item'),
              icon: const Icon(Icons.add_rounded),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);

    final total = _items.length;
    final concluidos = _items.where((i) => i.status == 'CONCLUIDO').length;
    final progresso = total > 0 ? (concluidos / total) : 0.0;
    final dataPrev = versao.dataPrevistaLancamento != null
        ? DateFormat('dd/MM/yyyy').format(versao.dataPrevistaLancamento!)
        : 'Não definida';

    if (_isTaskFlowLightTheme(context, colors)) {
      return _buildLightScaffold(
        context: context,
        colors: colors,
        typography: typography,
        total: total,
        concluidos: concluidos,
        progresso: progresso,
        dataPrev: dataPrev,
      );
    }

    return _buildDefaultScaffold(
      context: context,
      colors: colors,
      typography: typography,
      isMobile: isMobile,
      total: total,
      concluidos: concluidos,
      progresso: progresso,
      dataPrev: dataPrev,
    );
  }
}
