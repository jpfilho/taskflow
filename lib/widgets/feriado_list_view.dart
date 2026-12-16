import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/feriado.dart';
import '../services/feriado_service.dart';
import 'feriado_form_dialog.dart';

class FeriadoListView extends StatefulWidget {
  const FeriadoListView({super.key});

  @override
  State<FeriadoListView> createState() => _FeriadoListViewState();
}

class _FeriadoListViewState extends State<FeriadoListView> {
  FeriadoService? _feriadoServiceInstance;
  FeriadoService get _feriadoService =>
      _feriadoServiceInstance ??= FeriadoService();
  List<Feriado> _feriados = [];
  List<Feriado> _filteredFeriados = [];
  bool _isLoading = true;
  bool _isTableView = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _loadFeriados();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFeriados() async {
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);
    try {
      final feriados = await _feriadoService.getAllFeriados();
      if (!mounted || seq != _loadSeq) return;
      final query = _searchController.text;
      final filtered = query.trim().isEmpty
          ? feriados
          : feriados
              .where((f) => FeriadoListContent.matchesSearch(f, query))
              .toList();
      setState(() {
        _feriados = feriados;
        _filteredFeriados = filtered;
        _isLoading = false;
        _currentPage = 1;
      });
    } catch (e) {
      debugPrint('Erro ao carregar feriados: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar os feriados.'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text;
    setState(() {
      if (query.trim().isEmpty) {
        _filteredFeriados = _feriados;
      } else {
        _filteredFeriados = _feriados
            .where((f) => FeriadoListContent.matchesSearch(f, query))
            .toList();
      }
      _currentPage = 1;
    });
  }

  List<Feriado> get _paginatedFeriados {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex =
        (startIndex + _itemsPerPage).clamp(0, _filteredFeriados.length);
    if (startIndex >= _filteredFeriados.length) return [];
    return _filteredFeriados.sublist(startIndex, endIndex);
  }

  int get _totalPages =>
      (_filteredFeriados.length / _itemsPerPage).ceil().clamp(1, 9999);

  Future<void> _showFeriadoForm([Feriado? feriado]) async {
    await showDialog(
      context: context,
      builder: (context) => FeriadoFormDialog(
        feriado: feriado,
        onSaved: _loadFeriados,
      ),
    );
  }

  Future<void> _deleteFeriado(Feriado feriado) async {
    if (_mutacaoEmAndamento) return;
    final confirmed = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir o feriado "${feriado.descricao}"?\n\n'
          'Data: ${FeriadoListContent.formatDate(feriado.data)}\n'
          'Tipo: ${feriado.tipo}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirmed == true) {
      _mutacaoEmAndamento = true;
      try {
        await _feriadoService.deleteFeriado(feriado.id);
        if (!mounted) return;
        await _loadFeriados();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Feriado excluído com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir feriado: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível excluir o feriado.'),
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
    return FeriadoListContent(
      hasAnyFeriados: _feriados.isNotEmpty,
      filteredFeriados: _filteredFeriados,
      paginatedFeriados: _paginatedFeriados,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: () => _showFeriadoForm(),
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onRefresh: _loadFeriados,
      onClearSearch: () => _searchController.clear(),
      onEdit: (feriado) => _showFeriadoForm(feriado),
      onDelete: _deleteFeriado,
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

/// Composição visual pura da lista de feriados.
///
/// Reutilizada diretamente por [FeriadoListView] sem acoplar estado de serviço,
/// permitindo auditar apresentação responsiva e escalas de texto no Tema Claro
/// preservando a árvore legada nos temas Escuro e AXIA.
class FeriadoListContent extends StatelessWidget {
  final bool hasAnyFeriados;
  final List<Feriado> filteredFeriados;
  final List<Feriado> paginatedFeriados;
  final bool isLoading;
  final bool isTableView;
  final TextEditingController searchController;
  final int currentPage;
  final int totalPages;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<Feriado> onEdit;
  final ValueChanged<Feriado> onDelete;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;

  const FeriadoListContent({
    super.key,
    required this.hasAnyFeriados,
    required this.filteredFeriados,
    required this.paginatedFeriados,
    required this.isLoading,
    required this.isTableView,
    required this.searchController,
    required this.currentPage,
    required this.totalPages,
    required this.onBack,
    required this.onCreate,
    required this.onToggleView,
    required this.onRefresh,
    required this.onClearSearch,
    required this.onEdit,
    required this.onDelete,
    this.onPreviousPage,
    this.onNextPage,
  });

  static bool matchesSearch(Feriado feriado, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    return feriado.descricao.toLowerCase().contains(query) ||
        feriado.tipo.toLowerCase().contains(query) ||
        (feriado.pais?.toLowerCase().contains(query) ?? false) ||
        (feriado.estado?.toLowerCase().contains(query) ?? false) ||
        (feriado.cidade?.toLowerCase().contains(query) ?? false);
  }

  static String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  static String formatLocation(Feriado feriado) {
    final parts = <String>[];
    if (feriado.pais != null && feriado.pais!.isNotEmpty) {
      parts.add(feriado.pais!);
    }
    if (feriado.estado != null && feriado.estado!.isNotEmpty) {
      parts.add(feriado.estado!);
    }
    if (feriado.cidade != null && feriado.cidade!.isNotEmpty) {
      parts.add(feriado.cidade!);
    }
    return parts.isEmpty ? 'Nacional' : parts.join(' / ');
  }

  static TFStatusSeverity severityForTipo(String tipo) {
    switch (tipo) {
      case 'NACIONAL':
        return TFStatusSeverity.info;
      case 'ESTADUAL':
        return TFStatusSeverity.warning;
      case 'MUNICIPAL':
        return TFStatusSeverity.success;
      default:
        return TFStatusSeverity.neutral;
    }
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

  Widget _buildViewToggleButton() {
    return TFIconButton(
      icon: isTableView ? Icons.grid_view_rounded : Icons.table_chart_rounded,
      tooltip: isTableView ? 'Visualização em Cards' : 'Visualização em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: onToggleView,
    );
  }

  Widget _buildRefreshButton() {
    return TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Recarregar',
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
            final showPagination =
                totalPages > 1 && !isLoading && filteredFeriados.isNotEmpty;
            final showCards = isMobile || !isTableView;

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
                          message: 'Carregando feriados...',
                        ),
                      ),
                    )
                  else if (filteredFeriados.isEmpty)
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
                  else if (showCards)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        showPagination ? spacing.sm : pagePadding,
                      ),
                      sliver: SliverList.separated(
                        itemCount: paginatedFeriados.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          paginatedFeriados[index],
                          isTightWidth: isTightWidth,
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
                        child: _buildClaroDesktopTable(
                          context,
                          availableWidth: contentWidth,
                          textScale: textScale,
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
                        ? const TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando feriados...',
                          )
                        : filteredFeriados.isEmpty
                            ? _buildEmptyState(allowMultiline: true)
                            : showCards
                                ? _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                  )
                                : _buildClaroDesktopTable(
                                    context,
                                    availableWidth: contentWidth,
                                    textScale: textScale,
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
        title: 'Cadastro de Feriados',
        subtitle:
            'Gerencie o calendário de feriados nacionais, estaduais e municipais',
        onBack: onBack,
        primaryAction: TFButton(
          label: 'Novo Feriado',
          leadingIcon: TFIcons.add,
          allowMultiline: true,
          onPressed: onCreate,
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
                      'Cadastro de Feriados',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Gerencie o calendário de feriados nacionais, estaduais e municipais',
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
                  label: 'Novo Feriado',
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
                    _buildWrapIconButton(_buildViewToggleButton()),
                    _buildWrapIconButton(_buildRefreshButton()),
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
                _buildWrapIconButton(_buildViewToggleButton()),
                _buildWrapIconButton(_buildRefreshButton()),
                TFButton(
                  label: 'Novo Feriado',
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
                        'Buscar por descrição, tipo, estado ou cidade',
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
                    ? 'Digite descrição, tipo, estado ou cidade'
                    : 'Buscar por descrição, tipo, estado ou cidade...',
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
                        filteredFeriados.length == 1
                            ? '1 feriado encontrado'
                            : '${filteredFeriados.length} feriados encontrados',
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
      title: !hasAnyFeriados
          ? 'Nenhum feriado cadastrado'
          : 'Nenhum feriado encontrado',
      description: !hasAnyFeriados
          ? 'Cadastre o primeiro feriado para configurar os calendários.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyFeriados
          ? TFButton(
              label: 'Cadastrar Primeiro Feriado',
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

  Widget _buildClaroTipoBadge(BuildContext context, String tipo) {
    final theme = Theme.of(context);
    final tfTheme = context.tfTheme;
    final extensions = theme.extensions.values.toList();
    extensions.removeWhere((ext) => ext is TaskFlowThemeExtension);
    extensions.add(
      tfTheme.copyWith(
        colors: tfTheme.colors.copyWith(
          info: TFPrimitiveColors.blue700,
          warning: TFPrimitiveColors.amber700,
          success: TFPrimitiveColors.green700,
        ),
      ),
    );
    final badgeTheme = theme.copyWith(extensions: extensions);

    return Theme(
      data: badgeTheme,
      child: TFStatusBadge(
        label: tipo,
        severity: severityForTipo(tipo),
        compact: true,
      ),
    );
  }

  Widget _buildClaroDesktopTable(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final useCompactTable = availableWidth < TFBreakpoints.md && textScale > 1.2;
    final double dataColumnWidth = useCompactTable ? 112.0 : 130.0;
    final double tipoColumnWidth = useCompactTable
        ? 180.0
        : (textScale > 1.2 ? 188.0 : 140.0);
    final double actionsColumnWidth = useCompactTable ? 116.0 : 130.0;

    Widget buildHeaderLabel(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<Feriado>(
      items: paginatedFeriados,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<Feriado>(
          id: 'data',
          label: buildHeaderLabel('Data'),
          width: dataColumnWidth,
          cellBuilder: (context, feriado) => Text(
            formatDate(feriado.data),
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Feriado>(
          id: 'descricao',
          label: buildHeaderLabel('Descrição'),
          cellBuilder: (context, feriado) => Text(
            feriado.descricao,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<Feriado>(
          id: 'tipo',
          label: buildHeaderLabel('Tipo'),
          width: tipoColumnWidth,
          cellBuilder: (context, feriado) =>
              _buildClaroTipoBadge(context, feriado.tipo),
        ),
        TFDataColumn<Feriado>(
          id: 'localidade',
          label: buildHeaderLabel('Abrangência / Local'),
          cellBuilder: (context, feriado) => Text(
            formatLocation(feriado),
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Feriado>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: actionsColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, feriado) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar feriado',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(feriado),
              ),
              SizedBox(width: spacing.xs),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir feriado',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDelete(feriado),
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
      itemCount: paginatedFeriados.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        paginatedFeriados[index],
        isTightWidth: isTightWidth,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    Feriado feriado, {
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
                  formatDate(feriado.data),
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _buildClaroTipoBadge(context, feriado.tipo),
              ],
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            feriado.descricao,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              fontWeight: FontWeight.w500,
              color: colors.textPrimary,
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            formatLocation(feriado),
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
          SizedBox(height: spacing.xs),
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
                    onPressed: () => onEdit(feriado),
                  ),
                ),
                _buildWrapIconButton(
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDelete(feriado),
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
      'Página $currentPage de $totalPages (${filteredFeriados.length} itens)',
      softWrap: true,
      style: typography.bodySmall.copyWith(color: colors.textSecondary),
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
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isMobile = TFBreakpoints.isMobile(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? spacing.sm : spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TFPageHeader(
                title: 'Cadastro de Feriados',
                subtitle:
                    'Gerencie o calendário de feriados nacionais, estaduais e municipais',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Feriado',
                  leadingIcon: TFIcons.add,
                  size: isMobile ? TFButtonSize.small : TFButtonSize.medium,
                  onPressed: onCreate,
                ),
                secondaryActions: [
                  TFIconButton(
                    icon: isTableView
                        ? Icons.grid_view_rounded
                        : Icons.table_chart_rounded,
                    tooltip: isTableView
                        ? 'Visualização em Cards'
                        : 'Visualização em Tabela',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onToggleView,
                  ),
                  TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Recarregar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(bottom: spacing.base),
                child: TFTextField(
                  controller: searchController,
                  hint: 'Buscar por descrição, tipo, estado ou cidade...',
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
                        message: 'Carregando feriados...',
                      )
                    : filteredFeriados.isEmpty
                        ? _buildEmptyState(allowMultiline: false)
                        : (isMobile || !isTableView)
                            ? _buildLegacyMobileList(context)
                            : _buildLegacyDesktopTable(context),
              ),
              if (totalPages > 1 && !isLoading && filteredFeriados.isNotEmpty)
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

    return TFDataTable<Feriado>(
      items: paginatedFeriados,
      zebra: true,
      columns: [
        TFDataColumn<Feriado>.text(
          id: 'data',
          title: 'Data',
          width: 130,
          cellBuilder: (context, feriado) => Text(
            formatDate(feriado.data),
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Feriado>.text(
          id: 'descricao',
          title: 'Descrição',
          cellBuilder: (context, feriado) => Text(
            feriado.descricao,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<Feriado>(
          id: 'tipo',
          label: const Text('Tipo'),
          width: 140,
          cellBuilder: (context, feriado) => TFStatusBadge(
            label: feriado.tipo,
            severity: severityForTipo(feriado.tipo),
            compact: true,
          ),
        ),
        TFDataColumn<Feriado>.text(
          id: 'localidade',
          title: 'Abrangência / Local',
          cellBuilder: (context, feriado) => Text(
            formatLocation(feriado),
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Feriado>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 130,
          alignment: Alignment.centerRight,
          cellBuilder: (context, feriado) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar feriado',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(feriado),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir feriado',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDelete(feriado),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyMobileList(BuildContext context) {
    final items = paginatedFeriados;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final feriado = items[index];
        return TFCard(
          child: Padding(
            padding: EdgeInsets.all(spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatDate(feriado.data),
                      style: typography.bodyMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TFStatusBadge(
                      label: feriado.tipo,
                      severity: severityForTipo(feriado.tipo),
                      compact: true,
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  feriado.descricao,
                  style: typography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
                SizedBox(height: spacing.xs),
                Text(
                  formatLocation(feriado),
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                SizedBox(height: spacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar',
                      variant: TFIconButtonVariant.standard,
                      onPressed: () => onEdit(feriado),
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => onDelete(feriado),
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

  Widget _buildLegacyPagination(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(top: spacing.base),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Página $currentPage de $totalPages (${filteredFeriados.length} itens)',
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.chevronLeft,
                tooltip: 'Página anterior',
                variant: TFIconButtonVariant.subtle,
                onPressed: currentPage > 1 ? onPreviousPage : null,
              ),
              SizedBox(width: spacing.xs),
              TFIconButton(
                icon: TFIcons.chevronRight,
                tooltip: 'Próxima página',
                variant: TFIconButtonVariant.subtle,
                onPressed: currentPage < totalPages ? onNextPage : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
