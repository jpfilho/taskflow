import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/regional.dart';
import '../services/regional_service.dart';
import 'regional_form_dialog.dart';

class RegionalListView extends StatefulWidget {
  const RegionalListView({super.key});

  @override
  State<RegionalListView> createState() => _RegionalListViewState();
}

class _RegionalListViewState extends State<RegionalListView> {
  RegionalService? _regionalServiceInstance;
  RegionalService get _regionalService =>
      _regionalServiceInstance ??= RegionalService();
  List<Regional> _regionais = [];
  List<Regional> _filteredRegionais = [];
  bool _isLoading = true;
  bool _isTableView = true;
  int _loadSeq = 0;
  int _searchSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _loadRegionais();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRegionais() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
    });

    try {
      final regionais = await _regionalService.getAllRegionais();
      if (!mounted || seq != _loadSeq) return;
      final query = _searchController.text.trim().toLowerCase();
      final filtered = query.isEmpty
          ? regionais
          : regionais
              .where(
                (r) =>
                    r.regional.toLowerCase().contains(query) ||
                    r.divisao.toLowerCase().contains(query) ||
                    r.empresa.toLowerCase().contains(query),
              )
              .toList();
      setState(() {
        _regionais = regionais;
        _filteredRegionais = filtered;
        _isLoading = false;
        _currentPage = 1;
      });
    } catch (e) {
      debugPrint('Erro ao carregar regionais: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar as regionais.'),
            backgroundColor: Colors.red,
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
        _filteredRegionais = _regionais;
        _currentPage = 1;
      });
    } else {
      _searchRegionais(query);
    }
  }

  Future<void> _searchRegionais(String query) async {
    final seq = ++_searchSeq;
    try {
      final results = await _regionalService.searchRegionais(query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _filteredRegionais = results;
        _currentPage = 1;
      });
    } catch (e) {
      debugPrint('Erro ao buscar regionais: $e');
    }
  }

  List<Regional> get _paginatedRegionais {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex = startIndex + _itemsPerPage;
    return _filteredRegionais.length > startIndex
        ? _filteredRegionais.sublist(
            startIndex,
            endIndex > _filteredRegionais.length ? _filteredRegionais.length : endIndex,
          )
        : [];
  }

  int get _totalPages => (_filteredRegionais.length / _itemsPerPage).ceil();

  Future<void> _createRegional() async {
    final result = await showDialog<Regional>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const RegionalFormDialog(),
    );

    if (result != null) {
      try {
        final created = await _regionalService.createRegional(result);
        if (created != null) {
          await _loadRegionais();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regional criada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _editRegional(Regional regional) async {
    final result = await showDialog<Regional>(
      context: context,
      barrierDismissible: true,
      builder: (context) => RegionalFormDialog(regional: regional),
    );

    if (result != null) {
      try {
        final updated = await _regionalService.updateRegional(regional.id, result);
        if (updated != null) {
          await _loadRegionais();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regional atualizada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateRegional(Regional regional) async {
    final duplicated = regional.copyWith(
      id: '',
      regional: '${regional.regional} (Cópia)',
    );

    final result = await showDialog<Regional>(
      context: context,
      barrierDismissible: true,
      builder: (context) => RegionalFormDialog(regional: duplicated),
    );

    if (result != null) {
      try {
        final created = await _regionalService.createRegional(result);
        if (created != null) {
          await _loadRegionais();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regional duplicada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteRegional(Regional regional) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir a regional "${regional.regional}"?\n\n'
          'Sigla: ${regional.divisao}\n'
          'Empresa: ${regional.empresa}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted = await _regionalService.deleteRegional(regional.id);
        if (!mounted) return;
        if (deleted) {
          await _loadRegionais();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regional excluída com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir regional.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir regional: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir regional.'),
              backgroundColor: Colors.red,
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
    return RegionalListContent(
      hasAnyRegionais: _regionais.isNotEmpty,
      filteredRegionais: _filteredRegionais,
      paginatedRegionais: _paginatedRegionais,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: () => Navigator.of(context).pop(),
      onCreateRegional: _createRegional,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: _loadRegionais,
      onClearSearch: () => _searchController.clear(),
      onEditRegional: _editRegional,
      onDuplicateRegional: _duplicateRegional,
      onDeleteRegional: _deleteRegional,
      onPreviousPage: _currentPage > 1
          ? () => setState(() => _currentPage--)
          : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

/// Composição visual pura da lista de regionais.
///
/// Reutilizada por [RegionalListView] sem acoplar estado de serviço,
/// permitindo auditar apresentação responsiva e escalas de texto.
class RegionalListContent extends StatelessWidget {
  final bool hasAnyRegionais;
  final List<Regional> filteredRegionais;
  final List<Regional> paginatedRegionais;
  final bool isLoading;
  final bool isTableView;
  final TextEditingController searchController;
  final int currentPage;
  final int totalPages;
  final VoidCallback onBack;
  final VoidCallback onCreateRegional;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<Regional> onEditRegional;
  final ValueChanged<Regional> onDuplicateRegional;
  final ValueChanged<Regional> onDeleteRegional;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;

  const RegionalListContent({
    super.key,
    required this.hasAnyRegionais,
    required this.filteredRegionais,
    required this.paginatedRegionais,
    required this.isLoading,
    required this.isTableView,
    required this.searchController,
    required this.currentPage,
    required this.totalPages,
    required this.onBack,
    required this.onCreateRegional,
    required this.onToggleView,
    required this.onRefresh,
    required this.onClearSearch,
    required this.onEditRegional,
    required this.onDuplicateRegional,
    required this.onDeleteRegional,
    this.onPreviousPage,
    this.onNextPage,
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

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    if (_isClaroTheme(context, colors)) {
      return _buildClaroLayout(context);
    }
    return _buildLegacyLayout(context);
  }

  Widget _buildClaroLayout(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;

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
            final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
            final isMobile = viewportWidth < TFBreakpoints.sm;
            final pagePadding = isMobile ? spacing.sm : spacing.base;
            final contentWidth =
                (viewportWidth - (pagePadding * 2)).clamp(0.0, double.infinity);

            final useStackedHeader = isMobile ||
                (viewportWidth < TFBreakpoints.md && textScale >= 1.35) ||
                (viewportWidth < 1200 && textScale >= 1.6);
            final useCompactSearch =
                viewportWidth < TFBreakpoints.xs && textScale >= 1.4;
            final useScrollablePage = isMobile ||
                viewportHeight < 680 ||
                (textScale >= 1.4 && viewportHeight < 760);
            final showPagination =
                totalPages > 1 && !isLoading && filteredRegionais.isNotEmpty;
            final showCards = isMobile || !isTableView;

            final header = _buildHeader(
              context,
              viewportWidth: viewportWidth,
              textScale: textScale,
              useStackedHeader: useStackedHeader,
            );
            final searchSection = _buildSearchSection(
              context,
              useCompactSearch: useCompactSearch,
            );
            final pagination = showPagination
                ? _buildPagination(
                    context,
                    availableWidth: contentWidth,
                    textScale: textScale,
                  )
                : null;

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
                          searchSection,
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
                      sliver: const SliverFillRemaining(
                        hasScrollBody: false,
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando regionais...',
                        ),
                      ),
                    )
                  else if (filteredRegionais.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(),
                      ),
                    )
                  else if (showCards)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        showPagination ? spacing.sm : pagePadding,
                      ),
                      sliver: SliverList.separated(
                        itemCount: paginatedRegionais.length,
                        separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildRegionalCard(
                          context,
                          paginatedRegionais[index],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        showPagination ? spacing.sm : pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildDesktopTable(context),
                      ),
                    ),
                  if (pagination != null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(child: pagination),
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
                  searchSection,
                  Expanded(
                    child: isLoading
                        ? const TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando regionais...',
                          )
                        : filteredRegionais.isEmpty
                            ? _buildEmptyState()
                            : showCards
                                ? _buildCardList(context)
                                : _buildDesktopTable(context),
                  ),
                  if (pagination != null) pagination,
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildViewToggleButton() {
    return TFIconButton(
      icon: isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
      tooltip: isTableView ? 'Visualizar em Lista' : 'Visualizar em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: onToggleView,
    );
  }

  Widget _buildRefreshButton() {
    return TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Recarregar regionais',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required double viewportWidth,
    required double textScale,
    required bool useStackedHeader,
  }) {
    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Regionais',
        subtitle: 'Gerenciamento operacional de regionais e divisões',
        onBack: onBack,
        primaryAction: TFButton(
          label: 'Nova Regional',
          leadingIcon: TFIcons.add,
          allowMultiline: true,
          onPressed: onCreateRegional,
        ),
        secondaryActions: [
          _buildViewToggleButton(),
          _buildRefreshButton(),
        ],
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isNarrowZoomed = viewportWidth < 380 && textScale >= 1.6;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TFIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Voltar',
                variant: TFIconButtonVariant.subtle,
                onPressed: onBack,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Cadastro de Regionais',
                      style: typography.pageTitle.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Gerenciamento operacional de regionais e divisões',
                      style: typography.bodyMedium.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          if (isNarrowZoomed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TFButton(
                  label: 'Nova Regional',
                  leadingIcon: TFIcons.add,
                  fullWidth: true,
                  allowMultiline: true,
                  onPressed: onCreateRegional,
                ),
                SizedBox(height: spacing.xs),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: _buildViewToggleButton(),
                    ),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: _buildRefreshButton(),
                    ),
                  ],
                ),
              ],
            )
          else
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: _buildViewToggleButton(),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: _buildRefreshButton(),
                ),
                TFButton(
                  label: 'Nova Regional',
                  leadingIcon: TFIcons.add,
                  allowMultiline: true,
                  onPressed: onCreateRegional,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSearchSection(
    BuildContext context, {
    required bool useCompactSearch,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.base),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: searchController,
        builder: (context, value, _) {
          final hasQuery = value.text.isNotEmpty;
          final hasActiveFilter = value.text.trim().isNotEmpty;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (useCompactSearch) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      TFIcons.search,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    SizedBox(width: spacing.xs),
                    Expanded(
                      child: Text(
                        'Buscar por regional, sigla ou empresa',
                        style: typography.labelMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
              ],
              TFTextField(
                controller: searchController,
                hint: useCompactSearch
                    ? 'Digite regional, sigla ou empresa'
                    : 'Buscar por regional, sigla ou empresa...',
                prefixIcon: useCompactSearch
                    ? null
                    : Icon(
                        TFIcons.search,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                suffixIcon: (!useCompactSearch && hasQuery)
                    ? IconButton(
                        icon: Icon(
                          TFIcons.close,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                        onPressed: onClearSearch,
                        tooltip: 'Limpar busca',
                      )
                    : null,
              ),
              if ((hasActiveFilter && !isLoading) ||
                  (useCompactSearch && hasQuery)) ...[
                SizedBox(height: spacing.xs),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  children: [
                    if (hasActiveFilter && !isLoading)
                      Text(
                        filteredRegionais.length == 1
                            ? '1 regional encontrada'
                            : '${filteredRegionais.length} regionais encontradas',
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    if (useCompactSearch && hasQuery)
                      TFButton(
                        label: 'Limpar busca',
                        leadingIcon: TFIcons.close,
                        variant: TFButtonVariant.secondary,
                        allowMultiline: true,
                        onPressed: onClearSearch,
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyRegionais
          ? 'Nenhuma regional cadastrada'
          : 'Nenhuma regional encontrada',
      description: !hasAnyRegionais
          ? 'Cadastre a primeira regional operacional para começar.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyRegionais
          ? TFButton(
              label: 'Cadastrar Primeira Regional',
              leadingIcon: TFIcons.add,
              allowMultiline: true,
              onPressed: onCreateRegional,
            )
          : TFButton(
              label: 'Limpar Busca',
              variant: TFButtonVariant.secondary,
              allowMultiline: true,
              onPressed: onClearSearch,
            ),
    );
  }

  Widget _buildDesktopTable(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFDataTable<Regional>(
      items: paginatedRegionais,
      zebra: true,
      columns: [
        TFDataColumn<Regional>(
          id: 'regional',
          label: const Text(
            'Regional',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          cellBuilder: (context, regional) => Text(
            regional.regional,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            softWrap: true,
          ),
        ),
        TFDataColumn<Regional>(
          id: 'sigla',
          label: const Text(
            'Sigla',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          cellBuilder: (context, regional) => Text(
            regional.divisao.isNotEmpty ? regional.divisao : '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            softWrap: true,
          ),
        ),
        TFDataColumn<Regional>(
          id: 'empresa',
          label: const Text(
            'Empresa',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          cellBuilder: (context, regional) => Text(
            regional.empresa.isNotEmpty ? regional.empresa : '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            softWrap: true,
          ),
        ),
        TFDataColumn<Regional>(
          id: 'acoes',
          label: const Text(
            'Ações',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          width: 168,
          alignment: Alignment.centerRight,
          cellBuilder: (context, regional) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar regional',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEditRegional(regional),
              ),
              SizedBox(width: spacing.xxs),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar regional',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicateRegional(regional),
              ),
              SizedBox(width: spacing.xxs),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir regional',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDeleteRegional(regional),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCardList(BuildContext context) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: paginatedRegionais.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildRegionalCard(
        context,
        paginatedRegionais[index],
      ),
    );
  }

  Widget _buildRegionalCard(BuildContext context, Regional regional) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            regional.regional,
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
            softWrap: true,
          ),
          if (regional.divisao.isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Semantics(
              label: 'Sigla: ${regional.divisao}',
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: TFRadius.borderRadiusXs,
                  border: Border.all(
                    color: colors.borderDefault.withValues(alpha: 0.6),
                    width: 1.0,
                  ),
                ),
                child: Text(
                  regional.divisao,
                  style: typography.labelSmall.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  softWrap: true,
                ),
              ),
            ),
          ],
          if (regional.empresa.isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Text(
              'Empresa: ${regional.empresa}',
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
              softWrap: true,
            ),
          ],
          SizedBox(height: spacing.sm),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: [
                TFButton(
                  label: 'Editar',
                  leadingIcon: TFIcons.edit,
                  variant: TFButtonVariant.secondary,
                  allowMultiline: true,
                  onPressed: () => onEditRegional(regional),
                ),
                TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar regional',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: () => onDuplicateRegional(regional),
                ),
                TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir regional',
                  variant: TFIconButtonVariant.danger,
                  onPressed: () => onDeleteRegional(regional),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPagination(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useStackedPagination = availableWidth < 720 || textScale >= 1.35;

    final summaryText = Text(
      'Mostrando ${paginatedRegionais.length} de ${filteredRegionais.length} regionais',
      style: typography.bodySmall.copyWith(
        color: colors.textSecondary,
      ),
      softWrap: true,
    );

    final pageBadge = Semantics(
      label: 'Página $currentPage de $totalPages',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
        child: Text(
          '$currentPage / $totalPages',
          style: typography.bodySmall.copyWith(
            color: colors.primaryForeground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    final controls = Wrap(
      alignment:
          useStackedPagination ? WrapAlignment.spaceBetween : WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        TFButton(
          label: 'Anterior',
          variant: TFButtonVariant.ghost,
          allowMultiline: true,
          onPressed: currentPage > 1 ? onPreviousPage : null,
        ),
        pageBadge,
        TFButton(
          label: 'Próximo',
          variant: TFButtonVariant.ghost,
          allowMultiline: true,
          onPressed: currentPage < totalPages ? onNextPage : null,
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: availableWidth < 400 ? spacing.sm : spacing.base,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      child: useStackedPagination
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                summaryText,
                SizedBox(height: spacing.xs),
                controls,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: summaryText),
                SizedBox(width: spacing.md),
                controls,
              ],
            ),
    );
  }

  Widget _buildLegacyLayout(BuildContext context) {
    final isMobile = TFBreakpoints.isMobile(context);
    final spacing = context.tfSpacing;
    final colors = context.tfColors;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? spacing.sm : spacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TFPageHeader(
                title: 'Cadastro de Regionais',
                subtitle: 'Gerenciamento operacional de regionais e divisões',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Nova Regional',
                  leadingIcon: TFIcons.add,
                  onPressed: onCreateRegional,
                ),
                secondaryActions: [
                  TFIconButton(
                    icon: isTableView
                        ? Icons.view_list_rounded
                        : Icons.table_chart_rounded,
                    tooltip: isTableView
                        ? 'Visualizar em Lista'
                        : 'Visualizar em Tabela',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onToggleView,
                  ),
                  TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Recarregar regionais',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(bottom: spacing.base),
                child: TFTextField(
                  controller: searchController,
                  hint: 'Buscar por regional, sigla ou empresa...',
                  prefixIcon: Icon(
                    TFIcons.search,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  suffixIcon: searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            TFIcons.close,
                            size: 16,
                            color: colors.textMuted,
                          ),
                          onPressed: onClearSearch,
                          tooltip: 'Limpar busca',
                        )
                      : null,
                ),
              ),
              Expanded(
                child: isLoading
                    ? const TFLoading(
                        mode: TFLoadingMode.section,
                        message: 'Carregando regionais...',
                      )
                    : filteredRegionais.isEmpty
                        ? TFEmptyState(
                            icon: TFIcons.search,
                            title: !hasAnyRegionais
                                ? 'Nenhuma regional cadastrada'
                                : 'Nenhuma regional encontrada',
                            description: !hasAnyRegionais
                                ? 'Cadastre a primeira regional operacional para começar.'
                                : 'Tente buscar por outro termo ou limpe o campo de busca.',
                            action: !hasAnyRegionais
                                ? TFButton(
                                    label: 'Cadastrar Primeira Regional',
                                    leadingIcon: TFIcons.add,
                                    onPressed: onCreateRegional,
                                  )
                                : TFButton(
                                    label: 'Limpar Busca',
                                    variant: TFButtonVariant.secondary,
                                    onPressed: onClearSearch,
                                  ),
                          )
                        : (isMobile || !isTableView)
                            ? _buildLegacyMobileList(context)
                            : _buildLegacyDesktopTable(context),
              ),
              if (totalPages > 1 && !isLoading && filteredRegionais.isNotEmpty)
                _buildLegacyPagination(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyDesktopTable(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<Regional>(
      items: paginatedRegionais,
      zebra: true,
      columns: [
        TFDataColumn<Regional>.text(
          id: 'regional',
          title: 'Regional',
          cellBuilder: (context, regional) => Text(
            regional.regional,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Regional>.text(
          id: 'sigla',
          title: 'Sigla',
          cellBuilder: (context, regional) => Text(
            regional.divisao.isNotEmpty ? regional.divisao : '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Regional>.text(
          id: 'empresa',
          title: 'Empresa',
          cellBuilder: (context, regional) => Text(
            regional.empresa.isNotEmpty ? regional.empresa : '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Regional>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, regional) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar regional',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEditRegional(regional),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar regional',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicateRegional(regional),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir regional',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDeleteRegional(regional),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyMobileList(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return ListView.separated(
      itemCount: paginatedRegionais.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final regional = paginatedRegionais[index];
        return TFCard(
          variant: TFCardVariant.defaultCard,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.base,
            vertical: spacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      regional.regional,
                      style: typography.cardTitle.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (regional.divisao.isNotEmpty)
                    TFStatusBadge(
                      label: regional.divisao,
                      severity: TFStatusSeverity.neutral,
                      compact: true,
                    ),
                ],
              ),
              if (regional.empresa.isNotEmpty) ...[
                SizedBox(height: spacing.xs),
                Text(
                  'Empresa: ${regional.empresa}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              SizedBox(height: spacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TFButton(
                    label: 'Editar',
                    leadingIcon: TFIcons.edit,
                    variant: TFButtonVariant.secondary,
                    onPressed: () => onEditRegional(regional),
                  ),
                  SizedBox(width: spacing.xs),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicateRegional(regional),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDeleteRegional(regional),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLegacyPagination(BuildContext context) {
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.base,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: context.tfColors.surface,
        border: Border(
          top: BorderSide(color: context.tfColors.borderSubtle, width: 1),
        ),
      ),
      child: Wrap(
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Mostrando ${paginatedRegionais.length} de ${filteredRegionais.length} regionais',
            style: context.tfTypography.bodySmall.copyWith(
              color: context.tfColors.textSecondary,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFButton(
                label: 'Anterior',
                variant: TFButtonVariant.ghost,
                onPressed: currentPage > 1 ? onPreviousPage : null,
              ),
              SizedBox(width: spacing.xs),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xs,
                ),
                decoration: BoxDecoration(
                  color: context.tfColors.primary,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                ),
                child: Text(
                  '$currentPage',
                  style: context.tfTypography.bodySmall.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              TFButton(
                label: 'Próximo',
                variant: TFButtonVariant.ghost,
                onPressed: currentPage < totalPages ? onNextPage : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
