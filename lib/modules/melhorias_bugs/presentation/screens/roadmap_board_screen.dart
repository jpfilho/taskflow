import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/versao.dart';
import '../../../../models/melhoria_bug.dart';
import '../../../../services/melhorias_bugs_service.dart';
import 'versao_detail_screen.dart';
import '../widgets/versao_form_dialog.dart';

class RoadmapBoardScreen extends StatefulWidget {
  final Future<List<Versao>> Function()? loadVersoes;
  final Future<List<MelhoriaBug>> Function(String versaoId)? loadItensPorVersao;
  final ValueChanged<Versao?>? onOpenVersaoForm;
  final ValueChanged<Versao>? onOpenVersaoDetail;

  const RoadmapBoardScreen({
    super.key,
    this.loadVersoes,
    this.loadItensPorVersao,
    this.onOpenVersaoForm,
    this.onOpenVersaoDetail,
  });

  @override
  State<RoadmapBoardScreen> createState() => _RoadmapBoardScreenState();
}

class _RoadmapBoardScreenState extends State<RoadmapBoardScreen> {
  static const double _kLightContentMaxWidth = 1040.0;

  late final MelhoriasBugsService _service = MelhoriasBugsService();
  final ScrollController _scrollController = ScrollController();
  List<Versao> _versoes = [];
  Map<String, List<MelhoriaBug>> _itensPorVersao = {};
  bool _loading = true;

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
      final versoes = await (widget.loadVersoes?.call() ?? _service.getVersoes());
      final map = <String, List<MelhoriaBug>>{};
      for (final v in versoes) {
        final itens = await (widget.loadItensPorVersao?.call(v.id) ??
            _service.getMelhoriasBugs(versaoId: v.id, ativosApenas: false));
        map[v.id] = itens;
      }
      if (mounted) {
        setState(() {
          _versoes = versoes;
          _itensPorVersao = map;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar roadmap: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _openVersaoForm([Versao? v]) async {
    if (widget.onOpenVersaoForm != null) {
      widget.onOpenVersaoForm!(v);
      return;
    }
    final result = await showDialog<Versao>(
      context: context,
      builder: (ctx) => VersaoFormDialog(
        initial: v,
        onSave: (versao) => _service.saveVersao(versao),
      ),
    );
    if (result != null) _load();
  }

  void _openVersaoDetail(Versao v) async {
    if (widget.onOpenVersaoDetail != null) {
      widget.onOpenVersaoDetail!(v);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => VersaoDetailScreen(versao: v, onChanged: _load),
      ),
    );
    _load();
  }

  bool _isTaskFlowLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return theme.brightness == Brightness.light &&
        colors.background != TFPrimitiveColors.axiaOffWhite &&
        colors.primary != TFPrimitiveColors.axiaBlue;
  }

  @override
  Widget build(BuildContext context) {
    if (!_isTaskFlowLightTheme(context)) {
      return _buildLegacyScaffold(context);
    }
    return _buildLightScaffold(context);
  }

  Widget _buildLightScaffold(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Scaffold(
      backgroundColor: colors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final isVeryCompact =
              maxWidth < 380 || (maxWidth < 460 && textScale >= 1.6);
          final isCompact =
              maxWidth < 640 || (maxWidth < 820 && textScale >= 1.5);
          final isWideDesktop = maxWidth >= 960 && textScale <= 1.35;
          final horizontalPadding = maxWidth < 400
              ? 12.0
              : (maxWidth < 768 ? 16.0 : 24.0);

          return RefreshIndicator(
            color: TFPrimitiveColors.navy800,
            onRefresh: _load,
            child: CustomScrollView(
              key: const Key('roadmap_claro_scroll_view'),
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _centeredLightContainer(
                    horizontalPadding: horizontalPadding,
                    topPadding: isVeryCompact ? 12.0 : 20.0,
                    bottomPadding: isVeryCompact ? 12.0 : 16.0,
                    child: _buildLightHeader(
                      colors: colors,
                      typography: typography,
                      isVeryCompact: isVeryCompact,
                      isCompact: isCompact,
                    ),
                  ),
                ),
                if (_loading)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: EdgeInsets.all(horizontalPadding),
                      child: const Center(
                        child: TFLoading(
                          message: 'Carregando roadmap do sistema...',
                        ),
                      ),
                    ),
                  )
                else if (_versoes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _centeredLightContainer(
                      horizontalPadding: horizontalPadding,
                      topPadding: 8.0,
                      bottomPadding: 24.0,
                      child: Center(
                        child: TFEmptyState(
                          icon: Icons.map_outlined,
                          title: 'Nenhuma versão no roadmap',
                          description:
                              'Cadastre a primeira versão para organizar o plano de releases do sistema.',
                          action: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: _buildLightPrimaryButton(
                              key: const Key('roadmap_claro_criar_versao_button'),
                              label: 'Criar Versão',
                              colors: colors,
                              typography: typography,
                              onPressed: () => _openVersaoForm(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.only(bottom: isVeryCompact ? 24.0 : 36.0),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final v = _versoes[index];
                          return _centeredLightContainer(
                            horizontalPadding: horizontalPadding,
                            bottomPadding: 12.0,
                            child: _buildLightVersaoCard(
                              versao: v,
                              itens: _itensPorVersao[v.id] ?? const [],
                              colors: colors,
                              typography: typography,
                              isVeryCompact: isVeryCompact,
                              isWideDesktop: isWideDesktop,
                            ),
                          );
                        },
                        childCount: _versoes.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _centeredLightContainer({
    required double horizontalPadding,
    double topPadding = 0.0,
    double bottomPadding = 0.0,
    required Widget child,
  }) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _kLightContentMaxWidth),
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              topPadding,
              horizontalPadding,
              bottomPadding,
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildLightHeader({
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isVeryCompact,
    required bool isCompact,
  }) {
    int totalConcluidos = 0;
    int totalPendentes = 0;
    for (final v in _versoes) {
      final itens = _itensPorVersao[v.id] ?? const <MelhoriaBug>[];
      final concluidos = itens.where((i) => i.status == 'CONCLUIDO').length;
      totalConcluidos += concluidos;
      totalPendentes += itens.length - concluidos;
    }

    final headerPadding = isVeryCompact ? 14.0 : 20.0;
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isVeryCompact) ...[
          _buildLightInfoPill(
            icon: Icons.map_outlined,
            label: 'Cronograma de Releases',
            backgroundColor: TFPrimitiveColors.navy50,
            borderColor: TFPrimitiveColors.navy100,
            foregroundColor: TFPrimitiveColors.navy800,
            typography: typography,
          ),
          const SizedBox(height: 10),
        ],
        Text(
          'Roadmap de Lançamentos',
          style: typography.pageTitle.copyWith(
            color: TFPrimitiveColors.navy900,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Acompanhe o cronograma de releases e entregas do TaskFlow.',
          style: typography.bodySmall.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    final actionButton = _buildLightPrimaryButton(
      key: const Key('roadmap_claro_nova_versao_button'),
      label: 'Nova Versão',
      colors: colors,
      typography: typography,
      onPressed: () => _openVersaoForm(),
    );

    return Container(
      key: const Key('roadmap_claro_header'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 4,
              color: TFPrimitiveColors.navy800,
            ),
            Padding(
              padding: EdgeInsets.all(headerPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isCompact) ...[
                    titleBlock,
                    const SizedBox(height: 14),
                    if (isVeryCompact)
                      SizedBox(width: double.infinity, child: actionButton)
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: actionButton,
                      ),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: titleBlock),
                        const SizedBox(width: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: actionButton,
                        ),
                      ],
                    ),
                  if (!_loading && _versoes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Divider(height: 1, color: colors.borderSubtle),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildLightInfoPill(
                          icon: Icons.layers_outlined,
                          label:
                              '${_versoes.length} ${_versoes.length == 1 ? 'versão' : 'versões'}',
                          backgroundColor: TFPrimitiveColors.navy50,
                          borderColor: TFPrimitiveColors.navy100,
                          foregroundColor: TFPrimitiveColors.navy800,
                          typography: typography,
                        ),
                        _buildLightInfoPill(
                          icon: Icons.check_circle_outline,
                          label: '$totalConcluidos concluídos',
                          backgroundColor: TFPrimitiveColors.green50,
                          borderColor: TFPrimitiveColors.green100,
                          foregroundColor: TFPrimitiveColors.green700,
                          typography: typography,
                        ),
                        _buildLightInfoPill(
                          icon: Icons.pending_actions_outlined,
                          label: '$totalPendentes pendentes',
                          backgroundColor: TFPrimitiveColors.amber50,
                          borderColor: TFPrimitiveColors.amber100,
                          foregroundColor: TFPrimitiveColors.amber700,
                          typography: typography,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightPrimaryButton({
    required Key key,
    required String label,
    required TFSemanticColors colors,
    required TFTypography typography,
    required VoidCallback onPressed,
  }) {
    return FilledButton(
      key: key,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: TFPrimitiveColors.navy800,
        foregroundColor: colors.primaryForeground,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
        ),
        textStyle: typography.labelLarge.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_rounded, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightInfoPill({
    required IconData icon,
    required String label,
    required Color backgroundColor,
    required Color borderColor,
    required Color foregroundColor,
    required TFTypography typography,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightVersaoCard({
    required Versao versao,
    required List<MelhoriaBug> itens,
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isVeryCompact,
    required bool isWideDesktop,
  }) {
    final total = itens.length;
    final concluidos = itens.where((i) => i.status == 'CONCLUIDO').length;
    final pendentes = total - concluidos;
    final progresso = total > 0 ? (concluidos / total) : 0.0;
    final percentual = (progresso * 100).toInt();
    final isConcluida = total > 0 && progresso == 1.0;
    final dataPrev = versao.dataPrevistaLancamento != null
        ? DateFormat('dd/MM/yyyy').format(versao.dataPrevistaLancamento!)
        : 'A definir';
    final accentColor = isConcluida ? colors.success : TFPrimitiveColors.navy800;
    final cardPadding = isVeryCompact ? 14.0 : 20.0;

    final metadataPills = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _buildLightInfoPill(
          icon: Icons.calendar_today_outlined,
          label: 'Previsão: $dataPrev',
          backgroundColor: TFPrimitiveColors.navy50,
          borderColor: TFPrimitiveColors.navy100,
          foregroundColor: TFPrimitiveColors.navy800,
          typography: typography,
        ),
        _buildLightInfoPill(
          icon: Icons.list_alt_outlined,
          label: '$total ${total == 1 ? 'item' : 'itens'}',
          backgroundColor: colors.surfaceSecondary,
          borderColor: colors.borderSubtle,
          foregroundColor: colors.textSecondary,
          typography: typography,
        ),
      ],
    );

    final editButton = IconButton(
      key: Key('roadmap_claro_editar_${versao.id}'),
      icon: const Icon(
        Icons.edit_outlined,
        size: 20,
        color: TFPrimitiveColors.navy800,
      ),
      tooltip: 'Editar Versão',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () => _openVersaoForm(versao),
    );

    final progressSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                'Progresso de Conclusão',
                style: typography.labelMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: TFPrimitiveColors.navy900,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$percentual%',
              style: typography.labelLarge.copyWith(
                fontWeight: FontWeight.w700,
                color: accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: TFRadius.borderRadiusSm,
          child: LinearProgressIndicator(
            value: progresso,
            minHeight: 8,
            backgroundColor: TFPrimitiveColors.navy100,
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TFStatusBadge(
                label: '$concluidos concluídos',
                severity: TFStatusSeverity.success,
                icon: Icons.check_circle_outline,
                compact: true,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TFStatusBadge(
                label: '$pendentes pendentes',
                severity: TFStatusSeverity.warning,
                icon: Icons.pending_actions_outlined,
                compact: true,
              ),
            ),
          ],
        ),
      ],
    );

    return TFCard(
      key: Key('roadmap_claro_card_${versao.id}'),
      variant: TFCardVariant.interactive,
      onTap: () => _openVersaoDetail(versao),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: TFRadius.borderRadiusSm,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: accentColor,
                width: 4,
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(cardPadding),
            child: isWideDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              versao.nome,
                              style: typography.sectionTitle.copyWith(
                                fontWeight: FontWeight.w700,
                                color: TFPrimitiveColors.navy900,
                              ),
                            ),
                            const SizedBox(height: 8),
                            metadataPills,
                            if (versao.descricao != null &&
                                versao.descricao!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(
                                versao.descricao!,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textSecondary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 4,
                        child: progressSection,
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          editButton,
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: colors.textMuted,
                          ),
                        ],
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                versao.nome,
                                style: typography.sectionTitle.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: TFPrimitiveColors.navy900,
                                ),
                              ),
                            ),
                          ),
                          editButton,
                        ],
                      ),
                      const SizedBox(height: 6),
                      metadataPills,
                      if (versao.descricao != null &&
                          versao.descricao!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          versao.descricao!,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 14),
                      progressSection,
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyScaffold(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Roadmap de Lançamentos',
                        style: typography.pageTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Acompanhe o cronograma de releases e entregas do TaskFlow.',
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isMobile)
                  TFButton(
                    label: 'Nova Versão',
                    leadingIcon: Icons.add_rounded,
                    onPressed: () => _openVersaoForm(),
                  ),
              ],
            ),
          ),

          // Conteúdo
          Expanded(
            child: _loading
                ? const Center(child: TFLoading(message: 'Carregando roadmap do sistema...'))
                : _versoes.isEmpty
                    ? Center(
                        child: TFEmptyState(
                          icon: Icons.map_outlined,
                          title: 'Nenhuma versão no roadmap',
                          description: 'Cadastre a primeira versão para organizar o plano de releases do sistema.',
                          action: TFButton(
                            label: 'Criar Versão',
                            leadingIcon: Icons.add_rounded,
                            onPressed: () => _openVersaoForm(),
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount: _versoes.length,
                          itemBuilder: (context, index) {
                            final v = _versoes[index];
                            final itens = _itensPorVersao[v.id] ?? [];
                            final total = itens.length;
                            final concluidos = itens.where((i) => i.status == 'CONCLUIDO').length;
                            final progresso = total > 0 ? (concluidos / total) : 0.0;
                            final dataPrev = v.dataPrevistaLancamento != null
                                ? DateFormat('dd/MM/yyyy').format(v.dataPrevistaLancamento!)
                                : 'A definir';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TFCard(
                                variant: TFCardVariant.interactive,
                                onTap: () => _openVersaoDetail(v),
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                v.nome,
                                                style: typography.sectionTitle.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: colors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.calendar_today_outlined,
                                                    size: 14,
                                                    color: colors.primary,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'Previsão: $dataPrev',
                                                    style: typography.bodySmall.copyWith(
                                                      color: colors.primary,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 20,
                                            color: colors.textSecondary,
                                          ),
                                          tooltip: 'Editar Versão',
                                          onPressed: () => _openVersaoForm(v),
                                        ),
                                      ],
                                    ),
                                    if (v.descricao != null && v.descricao!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        v.descricao!,
                                        style: typography.bodyMedium.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: 16),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Progresso de Conclusão',
                                          style: typography.labelMedium.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${(progresso * 100).toInt()}%',
                                          style: typography.labelLarge.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: colors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: TFRadius.borderRadiusSm,
                                      child: LinearProgressIndicator(
                                        value: progresso,
                                        minHeight: 8,
                                        backgroundColor: colors.borderSubtle,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          progresso == 1.0 ? colors.success : colors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        TFStatusBadge(
                                          label: '$concluidos concluídos',
                                          severity: TFStatusSeverity.success,
                                          icon: Icons.check_circle_outline,
                                          compact: true,
                                        ),
                                        const SizedBox(width: 8),
                                        TFStatusBadge(
                                          label: '${total - concluidos} pendentes',
                                          severity: TFStatusSeverity.warning,
                                          icon: Icons.pending_actions_outlined,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: isMobile
          ? FloatingActionButton.extended(
              onPressed: () => _openVersaoForm(),
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              label: const Text('Nova Versão'),
              icon: const Icon(Icons.add_rounded),
            )
          : null,
    );
  }
}
