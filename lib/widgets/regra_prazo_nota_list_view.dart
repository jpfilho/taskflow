import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/regra_prazo_nota.dart';
import '../models/segmento.dart';
import '../services/regra_prazo_nota_service.dart';
import '../services/segmento_service.dart';
import 'regra_prazo_nota_form_dialog.dart';

class RegraPrazoNotaListView extends StatefulWidget {
  const RegraPrazoNotaListView({super.key});

  @override
  State<RegraPrazoNotaListView> createState() => _RegraPrazoNotaListViewState();
}

class _RegraPrazoNotaListViewState extends State<RegraPrazoNotaListView> {
  RegraPrazoNotaService? _serviceInstance;
  SegmentoService? _segmentoServiceInstance;
  RegraPrazoNotaService get _service =>
      _serviceInstance ??= RegraPrazoNotaService();
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();
  List<RegraPrazoNota> _regrasList = [];
  List<RegraPrazoNota> _filteredRegrasList = [];
  Map<String, Segmento> _segmentosMap = {};
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _loadRegras();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRegras() async {
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        _service.getAllRegras(),
        _segmentoService.getAllSegmentos(),
      ]);

      final regrasList = results[0] as List<RegraPrazoNota>;
      final segmentosList = results[1] as List<Segmento>;

      final segmentosMap = <String, Segmento>{};
      for (var segmento in segmentosList) {
        segmentosMap[segmento.id] = segmento;
      }

      if (!mounted || seq != _loadSeq) return;
      final filtered = RegraPrazoNotaListContent.filterRegras(
        regrasList,
        segmentosMap,
        _searchController.text,
      );
      setState(() {
        _regrasList = regrasList;
        _filteredRegrasList = filtered;
        _segmentosMap = segmentosMap;
        _isLoading = false;
        _currentPage = 1;
      });
    } catch (e) {
      debugPrint('Erro ao carregar regras de prazo: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar as regras de prazo.'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }
  }

  void _onSearchChanged() {
    setState(() {
      _currentPage = 1;
      _filteredRegrasList = RegraPrazoNotaListContent.filterRegras(
        _regrasList,
        _segmentosMap,
        _searchController.text,
      );
    });
  }

  List<RegraPrazoNota> get _paginatedRegras {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    if (startIndex >= _filteredRegrasList.length) return [];
    final endIndex = (startIndex + _itemsPerPage < _filteredRegrasList.length)
        ? startIndex + _itemsPerPage
        : _filteredRegrasList.length;
    return _filteredRegrasList.sublist(startIndex, endIndex);
  }

  int get _totalPages =>
      (_filteredRegrasList.length / _itemsPerPage).ceil().clamp(1, 9999);

  Future<void> _createRegra() async {
    final result = await showDialog<RegraPrazoNota>(
      context: context,
      builder: (context) => const RegraPrazoNotaFormDialog(),
    );

    if (result != null) {
      try {
        final created = await _service.createRegra(result);
        if (created != null) {
          await _loadRegras();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regra de prazo criada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao criar regra: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editRegra(RegraPrazoNota regra) async {
    final result = await showDialog<RegraPrazoNota>(
      context: context,
      builder: (context) => RegraPrazoNotaFormDialog(regra: regra),
    );

    if (result != null) {
      try {
        final updated = await _service.updateRegra(regra.id, result);
        if (updated != null) {
          await _loadRegras();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regra de prazo atualizada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar regra: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteRegra(RegraPrazoNota regra) async {
    if (_mutacaoEmAndamento) return;
    final confirmed = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message: 'Deseja realmente excluir a regra de prazo?\n\n'
          'Prioridade: ${regra.prioridade}\n'
          'Dias de Prazo: ${regra.diasPrazo} dias\n'
          'Data Base: ${regra.dataReferenciaLabel}',
      confirmLabel: 'Excluir',
      isDestructive: true,
    );

    if (confirmed == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted = await _service.deleteRegra(regra.id);
        if (!mounted) return;
        if (deleted) {
          await _loadRegras();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Regra de prazo excluída com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir regra de prazo'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir regra: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir regra de prazo.'),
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
    return RegraPrazoNotaListContent(
      hasAnyRegras: _regrasList.isNotEmpty,
      filteredRegras: _filteredRegrasList,
      paginatedRegras: _paginatedRegras,
      segmentosMap: _segmentosMap,
      isLoading: _isLoading,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createRegra,
      onRefresh: _loadRegras,
      onClearSearch: () => _searchController.clear(),
      onEdit: _editRegra,
      onDelete: _deleteRegra,
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

/// Composição visual pura da lista de regras de prazo para notas.
///
/// Reutilizada diretamente por [RegraPrazoNotaListView] sem acoplar estado de
/// serviço, permitindo validar apresentação responsiva e escalas de texto no
/// Tema Claro preservando integralmente a árvore legada nos temas Escuro e AXIA.
class RegraPrazoNotaListContent extends StatelessWidget {
  final bool hasAnyRegras;
  final List<RegraPrazoNota> filteredRegras;
  final List<RegraPrazoNota> paginatedRegras;
  final Map<String, Segmento> segmentosMap;
  final bool isLoading;
  final TextEditingController searchController;
  final int currentPage;
  final int totalPages;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<RegraPrazoNota> onEdit;
  final ValueChanged<RegraPrazoNota> onDelete;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;

  const RegraPrazoNotaListContent({
    super.key,
    required this.hasAnyRegras,
    required this.filteredRegras,
    required this.paginatedRegras,
    required this.segmentosMap,
    required this.isLoading,
    required this.searchController,
    required this.currentPage,
    required this.totalPages,
    required this.onBack,
    required this.onCreate,
    required this.onRefresh,
    required this.onClearSearch,
    required this.onEdit,
    required this.onDelete,
    this.onPreviousPage,
    this.onNextPage,
  });

  static String formatSegmentosNomes(
    List<String> segmentoIds,
    Map<String, Segmento> segmentosMap,
  ) {
    if (segmentoIds.isEmpty) return 'Todos os Segmentos';
    return segmentoIds
        .map((id) => segmentosMap[id]?.segmento ?? 'Não identificado')
        .join(', ');
  }

  static String formatPrazo(int diasPrazo) {
    return '$diasPrazo dias';
  }

  static bool matchesSearch(
    RegraPrazoNota regra,
    Map<String, Segmento> segmentosMap,
    String rawQuery,
  ) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    final segmentosNomes =
        formatSegmentosNomes(regra.segmentoIds, segmentosMap).toLowerCase();
    return regra.prioridade.toLowerCase().contains(query) ||
        regra.dataReferenciaLabel.toLowerCase().contains(query) ||
        segmentosNomes.contains(query) ||
        (regra.descricao?.toLowerCase().contains(query) ?? false);
  }

  static List<RegraPrazoNota> filterRegras(
    List<RegraPrazoNota> source,
    Map<String, Segmento> segmentosMap,
    String rawQuery,
  ) {
    if (rawQuery.trim().isEmpty) {
      return List<RegraPrazoNota>.of(source);
    }
    return source
        .where((regra) => matchesSearch(regra, segmentosMap, rawQuery))
        .toList();
  }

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

  Widget _buildWrapIconButton(Widget iconButton) {
    return SizedBox(
      width: 40.0,
      height: 40.0,
      child: iconButton,
    );
  }

  Widget _buildClaroRefreshButton() {
    return TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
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
            final contentWidth =
                (viewportWidth - (pagePadding * 2)).clamp(0.0, double.infinity);
            final isTightWidth = contentWidth < 400.0;

            final useStackedHeader = isMobile ||
                (viewportWidth < TFBreakpoints.md && textScale >= 1.25) ||
                (viewportWidth < 1200.0 && textScale >= 1.6);
            final useCompactSearch =
                viewportWidth < TFBreakpoints.xs && textScale >= 1.4;
            final useScrollablePage = isMobile ||
                viewportWidth < TFBreakpoints.md ||
                viewportHeight < 700.0 ||
                textScale >= 1.35;
            final useTable = viewportWidth >= TFBreakpoints.md &&
                !(viewportWidth < 1200.0 && textScale >= 1.6);
            final showPagination =
                totalPages > 1 && !isLoading && filteredRegras.isNotEmpty;

            final header = _buildClaroHeader(
              context,
              viewportWidth: viewportWidth,
              textScale: textScale,
              useStackedHeader: useStackedHeader,
            );
            final searchSection = _buildClaroSearchSection(
              context,
              useCompactSearch: useCompactSearch,
            );
            final pagination = showPagination
                ? _buildClaroPagination(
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
                      sliver: const SliverToBoxAdapter(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando regras de prazo...',
                        ),
                      ),
                    )
                  else if (filteredRegras.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildEmptyState(allowMultiline: true),
                      ),
                    )
                  else if (useTable)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        showPagination ? spacing.sm : pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroDesktopTable(
                          context,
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
                        showPagination ? spacing.sm : pagePadding,
                      ),
                      sliver: SliverList.separated(
                        itemCount: paginatedRegras.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          paginatedRegras[index],
                          isTightWidth: isTightWidth,
                        ),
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
                        ? const Center(
                            child: TFLoading(
                              mode: TFLoadingMode.section,
                              message: 'Carregando regras de prazo...',
                            ),
                          )
                        : filteredRegras.isEmpty
                            ? _buildEmptyState(allowMultiline: true)
                            : useTable
                                ? _buildClaroDesktopTable(
                                    context,
                                    textScale: textScale,
                                  )
                                : _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                  ),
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

  Widget _buildClaroHeader(
    BuildContext context, {
    required double viewportWidth,
    required double textScale,
    required bool useStackedHeader,
  }) {
    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Regras de Prazo para Notas',
        subtitle:
            'Parametrização administrativa dos prazos de atendimento por prioridade',
        onBack: onBack,
        primaryAction: TFButton(
          label: 'Nova Regra',
          leadingIcon: TFIcons.add,
          allowMultiline: true,
          onPressed: onCreate,
        ),
        secondaryActions: [
          _buildClaroRefreshButton(),
        ],
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final useCompactTitleStyle = viewportWidth < 360.0 && textScale >= 1.8;
    final isNarrowZoomed = viewportWidth < 380.0 && textScale >= 1.6;

    return Padding(
      padding: EdgeInsets.only(
        bottom: useCompactTitleStyle ? spacing.sm : spacing.base,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWrapIconButton(
                TFIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Voltar',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: onBack,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Regras de Prazo para Notas',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Parametrização administrativa dos prazos de atendimento por prioridade',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.bodySmall
                              : typography.bodyMedium)
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: useCompactTitleStyle ? spacing.sm : spacing.md),
          if (isNarrowZoomed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TFButton(
                  label: 'Nova Regra',
                  leadingIcon: TFIcons.add,
                  fullWidth: true,
                  allowMultiline: true,
                  onPressed: onCreate,
                ),
                SizedBox(height: spacing.xs),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildWrapIconButton(_buildClaroRefreshButton()),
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
                _buildWrapIconButton(_buildClaroRefreshButton()),
                TFButton(
                  label: 'Nova Regra',
                  leadingIcon: TFIcons.add,
                  allowMultiline: true,
                  onPressed: onCreate,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildClaroSearchSection(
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
                        'Buscar por prioridade, data base, segmento ou descrição',
                        softWrap: true,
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
                    ? 'Digite prioridade, data base, segmento ou descrição'
                    : 'Buscar por prioridade, data base, segmento ou descrição...',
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
                        filteredRegras.length == 1
                            ? '1 regra encontrada'
                            : '${filteredRegras.length} regras encontradas',
                        softWrap: true,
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

  Widget _buildEmptyState({required bool allowMultiline}) {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyRegras
          ? 'Nenhuma regra de prazo cadastrada'
          : 'Nenhuma regra encontrada',
      description: !hasAnyRegras
          ? 'Cadastre a primeira regra para automação dos prazos de notas.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyRegras
          ? TFButton(
              label: 'Criar Primeira Regra',
              leadingIcon: TFIcons.add,
              allowMultiline: allowMultiline,
              onPressed: onCreate,
            )
          : TFButton(
              label: 'Limpar Busca',
              variant: TFButtonVariant.secondary,
              allowMultiline: allowMultiline,
              onPressed: onClearSearch,
            ),
    );
  }

  Widget _buildClaroStatusBadge(BuildContext context, bool ativo) {
    if (!ativo) {
      return const TFStatusBadge(
        label: 'Inativa',
        severity: TFStatusSeverity.neutral,
        compact: true,
      );
    }

    final theme = Theme.of(context);
    final tfTheme = context.tfTheme;
    final extensions = theme.extensions.values.toList();
    extensions.removeWhere((ext) => ext is TaskFlowThemeExtension);
    extensions.add(
      tfTheme.copyWith(
        colors: tfTheme.colors.copyWith(
          success: TFPrimitiveColors.green700,
        ),
      ),
    );
    final badgeTheme = theme.copyWith(extensions: extensions);

    return Theme(
      data: badgeTheme,
      child: const TFStatusBadge(
        label: 'Ativa',
        severity: TFStatusSeverity.success,
        compact: true,
      ),
    );
  }

  Widget _buildClaroDesktopTable(
    BuildContext context, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isZoomed = textScale > 1.2;

    Widget buildHeaderLabel(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<RegraPrazoNota>(
      items: paginatedRegras,
      zebra: true,
      densityMode: isZoomed ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<RegraPrazoNota>(
          id: 'prioridade',
          label: buildHeaderLabel('Prioridade'),
          width: isZoomed ? 180.0 : 148.0,
          cellBuilder: (context, regra) => Text(
            regra.prioridade,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'prazo',
          label: buildHeaderLabel('Prazo'),
          width: isZoomed ? 132.0 : 108.0,
          cellBuilder: (context, regra) => Text(
            formatPrazo(regra.diasPrazo),
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'referencia',
          label: buildHeaderLabel('Data de Referência'),
          width: isZoomed ? 216.0 : 176.0,
          cellBuilder: (context, regra) => Text(
            regra.dataReferenciaLabel,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'segmentos',
          label: buildHeaderLabel('Segmentos'),
          cellBuilder: (context, regra) => Text(
            formatSegmentosNomes(regra.segmentoIds, segmentosMap),
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'status',
          label: buildHeaderLabel('Status'),
          width: isZoomed ? 130.0 : 106.0,
          cellBuilder: (context, regra) =>
              _buildClaroStatusBadge(context, regra.ativo),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'descricao',
          label: buildHeaderLabel('Descrição'),
          cellBuilder: (context, regra) => Text(
            regra.descricao ?? '-',
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: 130.0,
          alignment: Alignment.centerRight,
          cellBuilder: (context, regra) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(regra),
              ),
              SizedBox(width: spacing.xs),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDelete(regra),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClaroCardList(
    BuildContext context, {
    required bool isTightWidth,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: paginatedRegras.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        paginatedRegras[index],
        isTightWidth: isTightWidth,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    RegraPrazoNota regra, {
    required bool isTightWidth,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              children: [
                Text(
                  regra.prioridade,
                  softWrap: true,
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                _buildClaroStatusBadge(context, regra.ativo),
              ],
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            'Prazo: ${formatPrazo(regra.diasPrazo)}',
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.xxs),
          Text(
            'Data de Referência: ${regra.dataReferenciaLabel}',
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            'Segmentos: ${formatSegmentosNomes(regra.segmentoIds, segmentosMap)}',
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
          if (regra.descricao != null && regra.descricao!.isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Text(
              regra.descricao!,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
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
                _buildWrapIconButton(
                  TFIconButton(
                    icon: TFIcons.edit,
                    tooltip: 'Editar',
                    variant: TFIconButtonVariant.standard,
                    onPressed: () => onEdit(regra),
                  ),
                ),
                _buildWrapIconButton(
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDelete(regra),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroPagination(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final useStackedPagination =
        availableWidth < 480.0 || (availableWidth < 720.0 && textScale >= 1.35);

    final summaryText = Text(
      'Página $currentPage de $totalPages (${filteredRegras.length} itens)',
      softWrap: true,
      style: typography.bodySmall.copyWith(
        color: colors.textSecondary,
      ),
    );

    final controls = Wrap(
      alignment: useStackedPagination ? WrapAlignment.start : WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        _buildWrapIconButton(
          TFIconButton(
            icon: TFIcons.chevronLeft,
            tooltip: 'Página anterior',
            variant: TFIconButtonVariant.subtle,
            onPressed: currentPage > 1 ? onPreviousPage : null,
          ),
        ),
        _buildWrapIconButton(
          TFIconButton(
            icon: TFIcons.chevronRight,
            tooltip: 'Próxima página',
            variant: TFIconButtonVariant.subtle,
            onPressed: currentPage < totalPages ? onNextPage : null,
          ),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(top: spacing.sm),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: availableWidth < 400.0 ? spacing.xs : spacing.sm,
          vertical: spacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(color: colors.borderSubtle),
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
      ),
    );
  }

  Widget _buildLegacyLayout(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TFPageHeader(
                title: 'Regras de Prazo para Notas',
                subtitle:
                    'Parametrização administrativa dos prazos de atendimento por prioridade',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Nova Regra',
                  leadingIcon: TFIcons.add,
                  onPressed: onCreate,
                ),
                secondaryActions: [
                  TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Atualizar',
                    variant: TFIconButtonVariant.standard,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              TFTextField(
                controller: searchController,
                hint:
                    'Buscar por prioridade, data base, segmento ou descrição...',
                prefixIcon: const Icon(Icons.search),
              ),
              SizedBox(height: spacing.md),
              Expanded(
                child: isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando regras de prazo...',
                        ),
                      )
                    : filteredRegras.isEmpty
                        ? _buildEmptyState(allowMultiline: false)
                        : Column(
                            children: [
                              Expanded(
                                child: isDesktop
                                    ? _buildLegacyTableView(context)
                                    : _buildLegacyCardsView(context),
                              ),
                              if (totalPages > 1) ...[
                                SizedBox(height: spacing.sm),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Página $currentPage de $totalPages (${filteredRegras.length} itens)',
                                      style: typography.bodySmall.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        TFIconButton(
                                          icon: Icons.chevron_left,
                                          tooltip: 'Página anterior',
                                          variant: TFIconButtonVariant.standard,
                                          onPressed: currentPage > 1
                                              ? onPreviousPage
                                              : null,
                                        ),
                                        SizedBox(width: spacing.xs),
                                        TFIconButton(
                                          icon: Icons.chevron_right,
                                          tooltip: 'Próxima página',
                                          variant: TFIconButtonVariant.standard,
                                          onPressed: currentPage < totalPages
                                              ? onNextPage
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: spacing.sm),
                              ],
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyCardsView(BuildContext context) {
    final items = paginatedRegras;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final regra = items[index];
        return TFCard(
          child: Padding(
            padding: EdgeInsets.all(spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        regra.prioridade,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    TFStatusBadge(
                      label: regra.ativo ? 'Ativa' : 'Inativa',
                      severity: regra.ativo
                          ? TFStatusSeverity.success
                          : TFStatusSeverity.neutral,
                      compact: true,
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'Prazo: ${regra.diasPrazo} dias • Base: ${regra.dataReferenciaLabel}',
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'Segmentos: ${formatSegmentosNomes(regra.segmentoIds, segmentosMap)}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                if (regra.descricao != null && regra.descricao!.isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    regra.descricao!,
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                SizedBox(height: spacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar',
                      variant: TFIconButtonVariant.standard,
                      onPressed: () => onEdit(regra),
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => onDelete(regra),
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

    return TFDataTable<RegraPrazoNota>(
      items: paginatedRegras,
      columns: [
        TFDataColumn<RegraPrazoNota>.text(
          id: 'prioridade',
          title: 'Prioridade',
          width: 140,
          cellBuilder: (context, regra) => Text(
            regra.prioridade,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>.text(
          id: 'prazo',
          title: 'Prazo',
          width: 110,
          cellBuilder: (context, regra) => Text(
            '${regra.diasPrazo} dias',
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>.text(
          id: 'referencia',
          title: 'Data de Referência',
          width: 180,
          cellBuilder: (context, regra) => Text(
            regra.dataReferenciaLabel,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<RegraPrazoNota>.text(
          id: 'segmentos',
          title: 'Segmentos',
          cellBuilder: (context, regra) => Text(
            formatSegmentosNomes(regra.segmentoIds, segmentosMap),
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'status',
          label: const Text('Status'),
          width: 110,
          cellBuilder: (context, regra) => TFStatusBadge(
            label: regra.ativo ? 'Ativa' : 'Inativa',
            severity: regra.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<RegraPrazoNota>.text(
          id: 'descricao',
          title: 'Descrição',
          cellBuilder: (context, regra) => Text(
            regra.descricao ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TFDataColumn<RegraPrazoNota>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 130,
          alignment: Alignment.centerRight,
          cellBuilder: (context, regra) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(regra),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDelete(regra),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
