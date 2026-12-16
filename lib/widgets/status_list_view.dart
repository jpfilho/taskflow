import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/status.dart';
import '../services/status_service.dart';
import 'status_form_dialog.dart';

class StatusListView extends StatefulWidget {
  const StatusListView({super.key});

  @override
  State<StatusListView> createState() => _StatusListViewState();
}

class _StatusListViewState extends State<StatusListView> {
  StatusService? _statusServiceInstance;
  StatusService get _statusService =>
      _statusServiceInstance ??= StatusService();
  List<Status> _statusList = [];
  List<Status> _filteredStatusList = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  int _searchSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  bool _isTableView = false; // false = lista (cards), true = tabela

  StreamSubscription<String>? _statusChangeSubscription;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _searchController.addListener(_onSearchChanged);
    // Escutar mudanças nos status sem quebrar offline quando Supabase não estiver ativo
    try {
      _statusChangeSubscription = _statusService.statusChangeStream.listen((_) {
        _loadStatus(); // Recarregar quando houver mudança
      });
    } catch (e) {
      debugPrint('Status stream indisponível: $e');
    }
    // No desktop, tabela é o padrão
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && TFBreakpoints.isDesktop(context)) {
        setState(() {
          _isTableView = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _statusChangeSubscription?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
    });

    try {
      final statusList = await _statusService.getAllStatus();
      if (!mounted || seq != _loadSeq) return;
      final query = _searchController.text.trim().toLowerCase();
      final filtered = query.isEmpty
          ? statusList
          : statusList
              .where(
                (s) =>
                    s.status.toLowerCase().contains(query) ||
                    s.codigo.toLowerCase().contains(query),
              )
              .toList();
      setState(() {
        _statusList = statusList;
        _filteredStatusList = filtered;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar status: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível carregar os status.'),
            backgroundColor: colors.danger,
          ),
        );
      });
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _searchSeq++;
      setState(() {
        _filteredStatusList = _statusList;
      });
    } else {
      _searchStatus(query);
    }
  }

  Future<void> _searchStatus(String query) async {
    final seq = ++_searchSeq;
    try {
      final results = await _statusService.searchStatus(query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _filteredStatusList = results;
      });
    } catch (e) {
      debugPrint('Erro ao buscar status: $e');
    }
  }

  Future<void> _createStatus() async {
    final result = await showDialog<Status>(
      context: context,
      builder: (context) => const StatusFormDialog(),
    );

    if (result != null) {
      final created = await _statusService.createStatus(result);
      if (created != null) {
        await _loadStatus();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Status criado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao criar status'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _editStatus(Status status) async {
    final result = await showDialog<Status>(
      context: context,
      builder: (context) => StatusFormDialog(status: status),
    );

    if (result != null) {
      final updated = await _statusService.updateStatus(status.id, result);
      if (updated != null) {
        await _loadStatus();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Status atualizado com sucesso! Cor: ${updated.cor}'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao atualizar status'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateStatus(Status status) async {
    final duplicated = status.copyWith(
      id: '',
      codigo: '${status.codigo}CP',
      status: '${status.status} (Cópia)',
    );

    final result = await showDialog<Status>(
      context: context,
      builder: (context) => StatusFormDialog(status: duplicated),
    );

    if (result != null) {
      final created = await _statusService.createStatus(result);
      if (created != null) {
        await _loadStatus();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Status duplicado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao duplicar status'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteStatus(Status status) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message: 'Deseja realmente excluir o status "${status.status}" (${status.codigo})?',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted = await _statusService.deleteStatus(status.id);
        if (!mounted) return;
        if (deleted) {
          await _loadStatus();
          if (mounted) {
            final colors = context.tfColors;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Status excluído com sucesso!'),
                backgroundColor: colors.success,
              ),
            );
          }
        } else {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir status'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir status: $e');
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir status'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } finally {
        _mutacaoEmAndamento = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StatusListContent(
      hasAnyStatus: _statusList.isNotEmpty,
      filteredStatusList: _filteredStatusList,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createStatus,
      onRefresh: _loadStatus,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onClearSearch: () => _searchController.clear(),
      onEdit: _editStatus,
      onDuplicate: _duplicateStatus,
      onDelete: _deleteStatus,
    );
  }
}

/// Composição visual pura da lista de status.
///
/// Reutilizada por [StatusListView] sem acoplar estado de serviço ou
/// configuração externa, permitindo auditar apresentação responsiva e escalas
/// de texto no Tema Claro mantendo intacta a árvore visual em Escuro e AXIA.
class StatusListContent extends StatelessWidget {
  final bool hasAnyStatus;
  final List<Status> filteredStatusList;
  final bool isLoading;
  final bool isTableView;
  final TextEditingController searchController;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final VoidCallback? onToggleView;
  final VoidCallback? onClearSearch;
  final ValueChanged<Status>? onEdit;
  final ValueChanged<Status>? onDuplicate;
  final ValueChanged<Status>? onDelete;

  const StatusListContent({
    super.key,
    required this.hasAnyStatus,
    required this.filteredStatusList,
    required this.isLoading,
    required this.isTableView,
    required this.searchController,
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onToggleView,
    this.onClearSearch,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
  });

  bool _isClaroTheme(BuildContext context, TFSemanticColors colors) {
    if (Theme.of(context).brightness != Brightness.light) {
      return false;
    }
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  double _measureSingleLineWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  double _estimateButtonWidth(
    BuildContext context,
    String label, {
    bool hasLeadingIcon = true,
  }) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final baseStyle = DefaultTextStyle.of(context).style;
    final textWidth = _measureSingleLineWidth(
      context,
      label,
      baseStyle.merge(typography.labelMedium),
    );
    final iconWidth = hasLeadingIcon ? (18.0 + spacing.sm) : 0.0;
    final horizontalPad = math.min(spacing.base, spacing.md) * 2;
    return iconWidth + textWidth + horizontalPad + 8.0;
  }

  double _contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  Color _badgeForegroundColor(Color backgroundColor, TFSemanticColors colors) {
    const lightCandidate = Colors.white;
    final darkCandidate = colors.textPrimary;
    final lightContrast = _contrastRatio(backgroundColor, lightCandidate);
    final darkContrast = _contrastRatio(backgroundColor, darkCandidate);

    if (darkContrast >= lightContrast) {
      if (darkContrast >= 4.5) {
        return darkCandidate;
      }
      final blackContrast = _contrastRatio(backgroundColor, Colors.black);
      return blackContrast >= lightContrast ? Colors.black : lightCandidate;
    }

    if (lightContrast >= 4.5) {
      return lightCandidate;
    }
    final blackContrast = _contrastRatio(backgroundColor, Colors.black);
    return blackContrast > lightContrast ? Colors.black : lightCandidate;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    if (_isClaroTheme(context, colors)) {
      return _buildClaroLayout(context);
    }
    return _buildLegacyLayout(context);
  }

  Widget _buildClaroLayout(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewportWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final viewportHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height;
            final textScale =
                MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
            final isMobile = viewportWidth < TFBreakpoints.sm;
            final pagePadding = isMobile ? spacing.sm : spacing.lg;
            final availableWidth =
                math.max(0.0, viewportWidth - (pagePadding * 2));
            final useScrollablePage = viewportWidth < TFBreakpoints.md ||
                viewportHeight < 700.0 ||
                textScale >= 1.35;

            final header = _buildClaroHeader(
              context,
              availableWidth: availableWidth,
              textScale: textScale,
            );
            final searchSection = _buildClaroSearchSection(
              context,
              availableWidth: availableWidth,
              textScale: textScale,
            );

            if (useScrollablePage) {
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      pagePadding,
                      pagePadding,
                      pagePadding,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          header,
                          SizedBox(height: spacing.md),
                          searchSection,
                          SizedBox(height: spacing.md),
                        ],
                      ),
                    ),
                  ),
                  if (isLoading)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: const SliverToBoxAdapter(
                        child: Center(
                          child: TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando status cadastrados...',
                          ),
                        ),
                      ),
                    )
                  else if (filteredStatusList.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Center(child: _buildClaroEmptyState()),
                      ),
                    )
                  else if (isTableView)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroTableView(
                          context,
                          availableWidth: availableWidth,
                          textScale: textScale,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverList.separated(
                        itemCount: filteredStatusList.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroStatusCard(
                          context,
                          filteredStatusList[index],
                          availableWidth: availableWidth,
                          textScale: textScale,
                        ),
                      ),
                    ),
                ],
              );
            }

            return Padding(
              padding: EdgeInsets.all(pagePadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  SizedBox(height: spacing.md),
                  searchSection,
                  SizedBox(height: spacing.md),
                  Expanded(
                    child: isLoading
                        ? const Center(
                            child: TFLoading(
                              mode: TFLoadingMode.section,
                              message: 'Carregando status cadastrados...',
                            ),
                          )
                        : filteredStatusList.isEmpty
                            ? Center(child: _buildClaroEmptyState())
                            : isTableView
                                ? _buildClaroTableView(
                                    context,
                                    availableWidth: availableWidth,
                                    textScale: textScale,
                                  )
                                : _buildClaroListView(
                                    context,
                                    availableWidth: availableWidth,
                                    textScale: textScale,
                                  ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildClaroHeader(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final atualizarWidth = _estimateButtonWidth(context, 'Atualizar');
    final novoStatusWidth = _estimateButtonWidth(context, 'Novo Status');
    final actionsRowWidth = atualizarWidth + spacing.sm + novoStatusWidth;

    final canUseInlineHeader = availableWidth >= TFBreakpoints.md &&
        textScale <= 1.15 &&
        (availableWidth - actionsRowWidth - spacing.base) >= 360.0;

    if (canUseInlineHeader) {
      return TFPageHeader(
        title: 'Cadastro de Status',
        subtitle:
            'Gestão de códigos, cores indicativas e estados operacionais do sistema',
        onBack: onBack,
        primaryAction: TFButton(
          label: 'Novo Status',
          leadingIcon: TFIcons.add,
          variant: TFButtonVariant.primary,
          allowMultiline: true,
          onPressed: onCreate,
        ),
        secondaryActions: [
          TFButton(
            label: 'Atualizar',
            leadingIcon: TFIcons.refresh,
            variant: TFButtonVariant.secondary,
            allowMultiline: true,
            onPressed: onRefresh,
          ),
        ],
      );
    }

    final actionsFitSideBySide = actionsRowWidth <= availableWidth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TFPageHeader(
          title: 'Cadastro de Status',
          subtitle:
              'Gestão de códigos, cores indicativas e estados operacionais do sistema',
          onBack: onBack,
        ),
        if (actionsFitSideBySide)
          Wrap(
            alignment: availableWidth >= TFBreakpoints.sm
                ? WrapAlignment.end
                : WrapAlignment.start,
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TFButton(
                label: 'Atualizar',
                leadingIcon: TFIcons.refresh,
                variant: TFButtonVariant.secondary,
                allowMultiline: true,
                onPressed: onRefresh,
              ),
              TFButton(
                label: 'Novo Status',
                leadingIcon: TFIcons.add,
                variant: TFButtonVariant.primary,
                allowMultiline: true,
                onPressed: onCreate,
              ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TFButton(
                label: 'Novo Status',
                leadingIcon: TFIcons.add,
                variant: TFButtonVariant.primary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: onCreate,
              ),
              SizedBox(height: spacing.sm),
              TFButton(
                label: 'Atualizar',
                leadingIcon: TFIcons.refresh,
                variant: TFButtonVariant.secondary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: onRefresh,
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildClaroSearchSection(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final useCompactSearch = availableWidth < 360.0 && textScale >= 1.5;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: searchController,
      builder: (context, value, _) {
        final hasQuery = value.text.isNotEmpty;
        final viewToggle = SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: isTableView
                ? Icons.view_list_rounded
                : Icons.table_chart_rounded,
            tooltip: isTableView
                ? 'Visualizar em Cards'
                : 'Visualizar em Tabela',
            variant: TFIconButtonVariant.subtle,
            onPressed: onToggleView,
          ),
        );

        final searchField = TFTextField(
          controller: searchController,
          hint: 'Buscar status por código ou nome...',
          prefixIcon: useCompactSearch
              ? null
              : Icon(
                  TFIcons.search,
                  size: 18,
                  color: colors.textSecondary,
                ),
          suffixIcon: (!useCompactSearch && hasQuery)
              ? Center(
                  widthFactor: 1.0,
                  heightFactor: 1.0,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: TFIconButton(
                      icon: TFIcons.close,
                      tooltip: 'Limpar busca',
                      variant: TFIconButtonVariant.standard,
                      iconSize: 16,
                      onPressed: onClearSearch,
                    ),
                  ),
                )
              : null,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: searchField),
                SizedBox(width: spacing.sm),
                viewToggle,
              ],
            ),
            if (useCompactSearch &&
                hasQuery &&
                (isLoading || filteredStatusList.isNotEmpty)) ...[
              SizedBox(height: spacing.xs),
              TFButton(
                label: 'Limpar Busca',
                leadingIcon: TFIcons.clear,
                variant: TFButtonVariant.secondary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: onClearSearch,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildClaroEmptyState() {
    return TFEmptyState(
      icon: TFIcons.task,
      title: !hasAnyStatus
          ? 'Nenhum status cadastrado'
          : 'Nenhum status encontrado',
      description: !hasAnyStatus
          ? 'Comece cadastrando o primeiro status operacional do TaskFlow.'
          : 'Nenhum status corresponde aos termos pesquisados.',
      action: !hasAnyStatus
          ? TFButton(
              label: 'Cadastrar Primeiro Status',
              leadingIcon: TFIcons.add,
              variant: TFButtonVariant.primary,
              allowMultiline: true,
              onPressed: onCreate,
            )
          : TFButton(
              label: 'Limpar Busca',
              leadingIcon: TFIcons.clear,
              variant: TFButtonVariant.secondary,
              allowMultiline: true,
              onPressed: onClearSearch,
            ),
    );
  }

  Widget _buildClaroActionWrap(
    BuildContext context,
    Status status, {
    WrapAlignment alignment = WrapAlignment.end,
  }) {
    final spacing = context.tfSpacing;
    return Wrap(
      alignment: alignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: TFIcons.edit,
            tooltip: 'Editar status "${status.status}"',
            variant: TFIconButtonVariant.standard,
            onPressed: onEdit != null ? () => onEdit!(status) : null,
          ),
        ),
        SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: Icons.copy_rounded,
            tooltip: 'Duplicar status "${status.status}"',
            variant: TFIconButtonVariant.subtle,
            onPressed: onDuplicate != null ? () => onDuplicate!(status) : null,
          ),
        ),
        SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: TFIcons.delete,
            tooltip: 'Excluir status "${status.status}"',
            variant: TFIconButtonVariant.danger,
            onPressed: onDelete != null ? () => onDelete!(status) : null,
          ),
        ),
      ],
    );
  }

  Widget _buildClaroListView(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: filteredStatusList.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroStatusCard(
        context,
        filteredStatusList[index],
        availableWidth: availableWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroStatusCard(
    BuildContext context,
    Status status, {
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isTightWidth = availableWidth < 400.0;
    final useCompactCard = availableWidth < 560.0 || textScale >= 1.35;

    final codeBadge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs,
      ),
      decoration: BoxDecoration(
        color: status.color,
        borderRadius: TFRadius.borderRadiusSm,
      ),
      child: Text(
        status.codigo,
        style: typography.labelSmall.copyWith(
          color: _badgeForegroundColor(status.color, colors),
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    final colorIndicator = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: status.color,
            shape: BoxShape.circle,
            border: Border.all(color: colors.borderSubtle, width: 1),
          ),
        ),
        SizedBox(width: spacing.xxs),
        Flexible(
          child: Text(
            status.cor,
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
      ],
    );

    if (useCompactCard) {
      return TFCard(
        key: ValueKey('claro-status-card-${status.id}'),
        variant: TFCardVariant.defaultCard,
        padding: EdgeInsets.symmetric(
          horizontal: isTightWidth ? spacing.md : spacing.base,
          vertical: spacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                codeBadge,
                colorIndicator,
              ],
            ),
            SizedBox(height: spacing.xs),
            Text(
              status.status,
              softWrap: true,
              style: typography.cardTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: spacing.sm),
            SizedBox(
              width: double.infinity,
              child: _buildClaroActionWrap(context, status),
            ),
          ],
        ),
      );
    }

    return TFCard(
      key: ValueKey('claro-status-card-${status.id}'),
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.base,
        vertical: spacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          codeBadge,
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  status.status,
                  softWrap: true,
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                SizedBox(height: spacing.xxs),
                colorIndicator,
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          _buildClaroActionWrap(context, status),
        ],
      ),
    );
  }

  Widget _buildTableHeaderLabel(String title) {
    return Text(
      title,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildClaroTableView(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final baseStyle = DefaultTextStyle.of(context).style;
    final headerStyle = baseStyle.merge(
      typography.labelMedium.copyWith(fontWeight: FontWeight.w600),
    );
    final colScale = textScale.clamp(1.0, 2.0);
    double scaledWidth(double base) => (base * colScale).ceilToDouble();

    double headerRequiredWidth(String title) {
      return _measureSingleLineWidth(context, title, headerStyle) +
          (spacing.md * 2) +
          8.0;
    }

    final codigoWidth = math.max(
      scaledWidth(110.0),
      headerRequiredWidth('Código'),
    );
    final corHeaderWidth = headerRequiredWidth('Cor Indicativa');
    final corSampleWidth = 16.0 +
        spacing.xs +
        _measureSingleLineWidth(
          context,
          '#FFFFFF',
          baseStyle.merge(typography.bodySmall),
        ) +
        (spacing.md * 2) +
        8.0;
    final corWidth = math.max(
      scaledWidth(160.0),
      math.max(corHeaderWidth, corSampleWidth),
    );
    final acoesWidth = math.max(
      160.0,
      math.max(scaledWidth(96.0), headerRequiredWidth('Ações')),
    );

    final fixedColumnsWidth = codigoWidth + corWidth + acoesWidth;
    final desiredMinStatusWidth =
        (220.0 * textScale.clamp(1.0, 1.5)).roundToDouble();
    final double? statusWidth =
        (availableWidth - fixedColumnsWidth) >= desiredMinStatusWidth
            ? null
            : desiredMinStatusWidth;

    return TFDataTable<Status>(
      items: filteredStatusList,
      zebra: true,
      columns: [
        TFDataColumn<Status>(
          id: 'codigo',
          label: _buildTableHeaderLabel('Código'),
          width: codigoWidth,
          cellBuilder: (context, status) => Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm,
              vertical: spacing.xxs,
            ),
            decoration: BoxDecoration(
              color: status.color,
              borderRadius: TFRadius.borderRadiusSm,
            ),
            child: Text(
              status.codigo,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: typography.labelSmall.copyWith(
                color: _badgeForegroundColor(status.color, colors),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        TFDataColumn<Status>(
          id: 'status',
          label: _buildTableHeaderLabel('Status'),
          width: statusWidth,
          cellBuilder: (context, status) => Tooltip(
            message: status.status,
            child: Text(
              status.status,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              softWrap: true,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        TFDataColumn<Status>(
          id: 'cor',
          label: _buildTableHeaderLabel('Cor Indicativa'),
          width: corWidth,
          cellBuilder: (context, status) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: status.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.borderSubtle, width: 1),
                ),
              ),
              SizedBox(width: spacing.xs),
              Flexible(
                child: Text(
                  status.cor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Status>(
          id: 'acoes',
          label: _buildTableHeaderLabel('Ações'),
          width: acoesWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, status) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: TFIcons.edit,
                  tooltip: 'Editar status "${status.status}"',
                  variant: TFIconButtonVariant.standard,
                  iconSize: 18,
                  onPressed: onEdit != null ? () => onEdit!(status) : null,
                ),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar status "${status.status}"',
                  variant: TFIconButtonVariant.subtle,
                  iconSize: 18,
                  onPressed:
                      onDuplicate != null ? () => onDuplicate!(status) : null,
                ),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir status "${status.status}"',
                  variant: TFIconButtonVariant.danger,
                  iconSize: 18,
                  onPressed: onDelete != null ? () => onDelete!(status) : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyLayout(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isDesktop = TFBreakpoints.isDesktop(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Page Header oficial TFDS
              TFPageHeader(
                title: 'Cadastro de Status',
                subtitle:
                    'Gestão de códigos, cores indicativas e estados operacionais do sistema',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Status',
                  leadingIcon: TFIcons.add,
                  variant: TFButtonVariant.primary,
                  onPressed: onCreate,
                ),
                secondaryActions: [
                  TFButton(
                    label: 'Atualizar',
                    leadingIcon: TFIcons.refresh,
                    variant: TFButtonVariant.secondary,
                    onPressed: onRefresh,
                  ),
                ],
              ),

              SizedBox(height: spacing.md),

              // 2. Barra de Busca e Alternância de Visualização
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: searchController,
                      hint: 'Buscar status por código ou nome...',
                      prefixIcon: const Icon(TFIcons.search),
                      suffixIcon: searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(TFIcons.close, size: 16),
                              onPressed: onClearSearch,
                            )
                          : null,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  TFIconButton(
                    icon: isTableView
                        ? Icons.view_list_rounded
                        : Icons.table_chart_rounded,
                    tooltip: isTableView
                        ? 'Visualizar em Cards'
                        : 'Visualizar em Tabela',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onToggleView,
                  ),
                ],
              ),

              SizedBox(height: spacing.md),

              // 3. Conteúdo Principal
              Expanded(
                child: isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando status cadastrados...',
                        ),
                      )
                    : filteredStatusList.isEmpty
                        ? Center(
                            child: TFEmptyState(
                              icon: TFIcons.task,
                              title: !hasAnyStatus
                                  ? 'Nenhum status cadastrado'
                                  : 'Nenhum status encontrado',
                              description: !hasAnyStatus
                                  ? 'Comece cadastrando o primeiro status operacional do TaskFlow.'
                                  : 'Nenhum status corresponde aos termos pesquisados.',
                              action: !hasAnyStatus
                                  ? TFButton(
                                      label: 'Cadastrar Primeiro Status',
                                      leadingIcon: TFIcons.add,
                                      variant: TFButtonVariant.primary,
                                      onPressed: onCreate,
                                    )
                                  : TFButton(
                                      label: 'Limpar Busca',
                                      leadingIcon: TFIcons.clear,
                                      variant: TFButtonVariant.secondary,
                                      onPressed: onClearSearch,
                                    ),
                            ),
                          )
                        : isTableView || isDesktop
                            ? _buildLegacyTableView(context)
                            : _buildLegacyListView(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyListView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return ListView.builder(
      itemCount: filteredStatusList.length,
      itemBuilder: (context, index) {
        final status = filteredStatusList[index];
        return Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: TFCard(
            variant: TFCardVariant.defaultCard,
            padding: EdgeInsets.symmetric(
              horizontal: spacing.base,
              vertical: spacing.sm,
            ),
            child: Row(
              children: [
                // Identificador visual de cor e código
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.sm,
                    vertical: spacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: status.color,
                    borderRadius: TFRadius.borderRadiusSm,
                  ),
                  child: Text(
                    status.codigo,
                    style: typography.labelSmall.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(width: spacing.md),
                // Nome e cor
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        status.status,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      SizedBox(height: spacing.xxs),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: status.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.borderSubtle,
                                width: 1,
                              ),
                            ),
                          ),
                          SizedBox(width: spacing.xxs),
                          Text(
                            status.cor,
                            style: typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Ações
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar status "${status.status}"',
                      variant: TFIconButtonVariant.standard,
                      onPressed: onEdit != null ? () => onEdit!(status) : null,
                    ),
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar status "${status.status}"',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: onDuplicate != null
                          ? () => onDuplicate!(status)
                          : null,
                    ),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir status "${status.status}"',
                      variant: TFIconButtonVariant.danger,
                      onPressed:
                          onDelete != null ? () => onDelete!(status) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegacyTableView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFDataTable<Status>(
      items: filteredStatusList,
      zebra: true,
      columns: [
        TFDataColumn<Status>(
          id: 'codigo',
          label: const Text('Código'),
          width: 110,
          cellBuilder: (context, status) => Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm,
              vertical: spacing.xxs,
            ),
            decoration: BoxDecoration(
              color: status.color,
              borderRadius: TFRadius.borderRadiusSm,
            ),
            child: Text(
              status.codigo,
              style: typography.labelSmall.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        TFDataColumn<Status>.text(
          id: 'status',
          title: 'Status',
          cellBuilder: (context, status) => Text(
            status.status,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<Status>(
          id: 'cor',
          label: const Text('Cor Indicativa'),
          width: 160,
          cellBuilder: (context, status) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: status.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.borderSubtle, width: 1),
                ),
              ),
              SizedBox(width: spacing.xs),
              Text(
                status.cor,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Status>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, status) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar status "${status.status}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: onEdit != null ? () => onEdit!(status) : null,
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar status "${status.status}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed:
                    onDuplicate != null ? () => onDuplicate!(status) : null,
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir status "${status.status}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: onDelete != null ? () => onDelete!(status) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
