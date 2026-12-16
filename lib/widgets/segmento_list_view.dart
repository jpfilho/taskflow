import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/segmento.dart';
import '../services/segmento_service.dart';
import 'segmento_form_dialog.dart';

class SegmentoListView extends StatefulWidget {
  const SegmentoListView({super.key});

  @override
  State<SegmentoListView> createState() => _SegmentoListViewState();
}

class _SegmentoListViewState extends State<SegmentoListView> {
  SegmentoService? _segmentoServiceInstance;
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();
  List<Segmento> _segmentos = [];
  List<Segmento> _filteredSegmentos = [];
  bool _isLoading = true;
  bool _isTableView = true;
  bool _hasExplicitViewMode = false;
  int _loadSeq = 0;
  int _searchSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSegmentos();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSegmentos() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
    });

    try {
      final segmentos = await _segmentoService.getAllSegmentos();
      if (!mounted || seq != _loadSeq) return;
      final query = _searchController.text.trim().toLowerCase();
      final filtered = query.isEmpty
          ? segmentos
          : segmentos
              .where((s) => s.segmento.toLowerCase().contains(query))
              .toList();
      setState(() {
        _segmentos = segmentos;
        _filteredSegmentos = filtered;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar segmentos: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível carregar os segmentos.'),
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
        _filteredSegmentos = _segmentos;
      });
    } else {
      _searchSegmentos(query);
    }
  }

  Future<void> _searchSegmentos(String query) async {
    final seq = ++_searchSeq;
    try {
      final results = await _segmentoService.searchSegmentos(query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _filteredSegmentos = results;
      });
    } catch (e) {
      debugPrint('Erro ao buscar segmentos: $e');
    }
  }

  Future<void> _createSegmento() async {
    final result = await showDialog<Segmento>(
      context: context,
      builder: (context) => const SegmentoFormDialog(),
    );

    if (result != null) {
      final created = await _segmentoService.createSegmento(result);
      if (created != null) {
        await _loadSegmentos();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Segmento criado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao criar segmento'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _editSegmento(Segmento segmento) async {
    final result = await showDialog<Segmento>(
      context: context,
      builder: (context) => SegmentoFormDialog(segmento: segmento),
    );

    if (result != null) {
      final updated = await _segmentoService.updateSegmento(segmento.id, result);
      if (updated != null) {
        await _loadSegmentos();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Segmento atualizado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao atualizar segmento'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateSegmento(Segmento segmento) async {
    final duplicated = segmento.copyWith(
      id: '',
      segmento: '${segmento.segmento} (Cópia)',
    );

    final result = await showDialog<Segmento>(
      context: context,
      builder: (context) => SegmentoFormDialog(segmento: duplicated),
    );

    if (result != null) {
      final created = await _segmentoService.createSegmento(result);
      if (created != null) {
        await _loadSegmentos();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Segmento duplicado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao duplicar segmento'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteSegmento(Segmento segmento) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message: 'Deseja realmente excluir o segmento "${segmento.segmento}"?\nEsta ação não poderá ser desfeita.',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted = await _segmentoService.deleteSegmento(segmento.id);
        if (!mounted) return;
        if (deleted) {
          await _loadSegmentos();
          if (mounted) {
            final colors = context.tfColors;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Segmento excluído com sucesso!'),
                backgroundColor: colors.success,
              ),
            );
          }
        } else {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir segmento'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir segmento: $e');
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir segmento'),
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
    return SegmentoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasExplicitViewMode: _hasExplicitViewMode,
      hasAnySegmentos: _segmentos.isNotEmpty,
      filteredSegmentos: _filteredSegmentos,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createSegmento,
      onRefresh: _loadSegmentos,
      onToggleView: (nextIsTableView) {
        setState(() {
          _isTableView = nextIsTableView;
          _hasExplicitViewMode = true;
        });
      },
      onClearSearch: () => _searchController.clear(),
      onEdit: _editSegmento,
      onDuplicate: _duplicateSegmento,
      onDelete: _deleteSegmento,
    );
  }
}

/// Composição visual pura da lista de segmentos.
///
/// Reutilizada por [SegmentoListView] sem acoplar estado de serviço,
/// permitindo validar layout responsivo e escalas de texto no Tema Claro
/// sem alterar os temas Escuro e AXIA nem componentes compartilhados.
class SegmentoListViewPresentation extends StatelessWidget {
  final TextEditingController searchController;
  final bool isLoading;
  final bool isTableView;
  final bool hasExplicitViewMode;
  final bool hasAnySegmentos;
  final List<Segmento> filteredSegmentos;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onRefresh;
  final ValueChanged<bool> onToggleView;
  final VoidCallback onClearSearch;
  final ValueChanged<Segmento> onEdit;
  final ValueChanged<Segmento> onDuplicate;
  final ValueChanged<Segmento> onDelete;

  const SegmentoListViewPresentation({
    super.key,
    required this.searchController,
    required this.isLoading,
    required this.isTableView,
    this.hasExplicitViewMode = false,
    required this.hasAnySegmentos,
    required this.filteredSegmentos,
    required this.onBack,
    required this.onCreate,
    required this.onRefresh,
    required this.onToggleView,
    required this.onClearSearch,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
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
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final maxHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height;
            final textScale =
                MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
            final isMobile = maxWidth < TFBreakpoints.sm;
            final pagePadding = isMobile ? spacing.sm : spacing.base;
            final availableWidth = math.max(0.0, maxWidth - (pagePadding * 2));
            final isTightWidth = availableWidth < 400;
            final effectiveTableView =
                hasExplicitViewMode ? isTableView : !isMobile;
            final useScrollablePage = isMobile ||
                maxWidth < TFBreakpoints.md ||
                maxHeight < 700 ||
                textScale >= 1.35;

            final header = _buildClaroHeader(
              context,
              availableWidth: availableWidth,
              textScale: textScale,
              effectiveTableView: effectiveTableView,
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
                          SizedBox(height: spacing.sm),
                          searchSection,
                          SizedBox(height: spacing.md),
                        ],
                      ),
                    ),
                  ),
                  if (isLoading)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: pagePadding,
                        vertical: spacing.lg,
                      ),
                      sliver: const SliverToBoxAdapter(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando segmentos...',
                        ),
                      ),
                    )
                  else if (filteredSegmentos.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildEmptyState(isClaro: true),
                      ),
                    )
                  else if (!effectiveTableView)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverList.separated(
                        itemCount: filteredSegmentos.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredSegmentos[index],
                          isTightWidth: isTightWidth,
                          textScale: textScale,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroTableView(
                          context,
                          availableWidth: availableWidth,
                          textScale: textScale,
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(child: SizedBox(height: pagePadding)),
                ],
              );
            }

            return Padding(
              padding: EdgeInsets.all(pagePadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  SizedBox(height: spacing.sm),
                  searchSection,
                  SizedBox(height: spacing.md),
                  Expanded(
                    child: isLoading
                        ? const Center(
                            child: TFLoading(
                              mode: TFLoadingMode.section,
                              message: 'Carregando segmentos...',
                            ),
                          )
                        : filteredSegmentos.isEmpty
                            ? Center(child: _buildEmptyState(isClaro: true))
                            : !effectiveTableView
                                ? _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                    textScale: textScale,
                                  )
                                : _buildClaroTableView(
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
    required bool effectiveTableView,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useStackedHeader =
        availableWidth < TFBreakpoints.md || textScale > 1.35;
    final isNarrowZoomed = availableWidth < 360 && textScale >= 1.6;
    final useCompactTitleStyle = availableWidth < 360 && textScale >= 1.8;

    final toggleViewButton = TFIconButton(
      icon: effectiveTableView
          ? Icons.view_list_rounded
          : Icons.table_chart_rounded,
      tooltip: effectiveTableView
          ? 'Visualizar em Cards'
          : 'Visualizar em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: () => onToggleView(!effectiveTableView),
    );
    final refreshButton = TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
    final createButton = TFButton(
      label: 'Novo Segmento',
      leadingIcon: TFIcons.add,
      variant: TFButtonVariant.primary,
      allowMultiline: true,
      fullWidth: isNarrowZoomed,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Segmentos',
        subtitle: 'Categorias e especialidades de atuação operacional',
        onBack: onBack,
        primaryAction: createButton,
        secondaryActions: [toggleViewButton, refreshButton],
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: useCompactTitleStyle ? spacing.xs : spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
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
                      'Cadastro de Segmentos',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Categorias e especialidades de atuação operacional',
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
          SizedBox(height: useCompactTitleStyle ? spacing.xs : spacing.sm),
          if (isNarrowZoomed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                createButton,
                SizedBox(height: spacing.xs),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: toggleViewButton,
                    ),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: refreshButton,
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
                  child: toggleViewButton,
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: refreshButton,
                ),
                createButton,
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildClaroSearchSection(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useCompactSearch = availableWidth < 460 && textScale >= 1.4;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: searchController,
      builder: (context, value, _) {
        final hasQuery = value.text.isNotEmpty;
        final hasActiveFilter = value.text.trim().isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TFTextField(
              controller: searchController,
              hint: 'Pesquisar segmentos por nome ou descrição...',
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
                      tooltip: 'Limpar busca',
                      onPressed: onClearSearch,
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
                      filteredSegmentos.length == 1
                          ? '1 segmento encontrado'
                          : '${filteredSegmentos.length} segmentos encontrados',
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
    );
  }

  Widget _buildEmptyState({required bool isClaro}) {
    return TFEmptyState(
      icon: Icons.category_outlined,
      title: !hasAnySegmentos
          ? 'Nenhum segmento cadastrado'
          : 'Nenhum segmento encontrado',
      description: !hasAnySegmentos
          ? 'Comece cadastrando o primeiro segmento da empresa.'
          : 'Não existem segmentos compatíveis com os filtros atuais.',
      action: !hasAnySegmentos
          ? TFButton(
              label: 'Cadastrar Primeiro Segmento',
              leadingIcon: TFIcons.add,
              variant: TFButtonVariant.primary,
              allowMultiline: isClaro,
              onPressed: onCreate,
            )
          : TFButton(
              label: 'Limpar Busca',
              leadingIcon: TFIcons.clear,
              variant: TFButtonVariant.secondary,
              allowMultiline: isClaro,
              onPressed: onClearSearch,
            ),
    );
  }

  Widget _buildColorBadge(
    BuildContext context,
    Segmento item, {
    required bool showFallback,
  }) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final hasColor = item.cor != null && item.cor!.isNotEmpty;
    if (!hasColor && !showFallback) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: item.backgroundColor,
        borderRadius: TFRadius.borderRadiusSm,
      ),
      child: Text(
        hasColor ? item.cor! : '#PADRÃO',
        softWrap: true,
        style: typography.micro.copyWith(
          color: item.textColor,
          fontWeight: FontWeight.bold,
        ),
      ),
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
    final useCompactTable =
        availableWidth < TFBreakpoints.md && textScale > 1.2;
    final double corColumnWidth = useCompactTable ? 176.0 : 184.0;
    final double actionsColumnWidth = useCompactTable ? 152.0 : 160.0;

    Widget buildHeaderLabel(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<Segmento>(
      items: filteredSegmentos,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<Segmento>(
          id: 'segmento',
          label: buildHeaderLabel('Segmento'),
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: item.backgroundColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.borderSubtle,
                    width: 1,
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              Flexible(
                child: Text(
                  item.segmento,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Segmento>(
          id: 'descricao',
          label: buildHeaderLabel('Descrição'),
          cellBuilder: (context, item) {
            final hasDescription =
                item.descricao != null && item.descricao!.isNotEmpty;
            return Text(
              hasDescription ? item.descricao! : 'Sem descrição',
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: hasDescription
                    ? colors.textSecondary
                    : colors.textMuted,
                fontStyle: hasDescription ? FontStyle.normal : FontStyle.italic,
              ),
            );
          },
        ),
        TFDataColumn<Segmento>(
          id: 'cor',
          label: buildHeaderLabel('Identificador Visual'),
          width: corColumnWidth,
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: _buildColorBadge(context, item, showFallback: true),
              ),
            ],
          ),
        ),
        TFDataColumn<Segmento>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: actionsColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar "${item.segmento}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: () => onEdit(item),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar "${item.segmento}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed: () => onDuplicate(item),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir "${item.segmento}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: () => onDelete(item),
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
    required double textScale,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: filteredSegmentos.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredSegmentos[index],
        isTightWidth: isTightWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    Segmento item, {
    required bool isTightWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final hasColor = item.cor != null && item.cor!.isNotEmpty;
    final hasDescription = item.descricao != null && item.descricao!.isNotEmpty;
    final stackBadge = isTightWidth || textScale >= 1.4;

    return TFCard(
      key: ValueKey('claro-segmento-card-${item.id}'),
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: spacing.xs),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: item.backgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  item.segmento,
                  softWrap: true,
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (hasColor && !stackBadge) ...[
                SizedBox(width: spacing.sm),
                _buildColorBadge(context, item, showFallback: false),
              ],
            ],
          ),
          if (hasColor && stackBadge) ...[
            SizedBox(height: spacing.xs),
            _buildColorBadge(context, item, showFallback: false),
          ],
          if (hasDescription) ...[
            SizedBox(height: spacing.xs),
            Text(
              item.descricao!,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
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
                SizedBox(
                  width: 40,
                  height: 40,
                  child: TFIconButton(
                    icon: TFIcons.edit,
                    tooltip: 'Editar "${item.segmento}"',
                    variant: TFIconButtonVariant.standard,
                    onPressed: () => onEdit(item),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar "${item.segmento}"',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(item),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir "${item.segmento}"',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(item),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
              // 1. Header Oficial do TFDS
              TFPageHeader(
                title: 'Cadastro de Segmentos',
                subtitle: 'Categorias e especialidades de atuação operacional',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Segmento',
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

              // 2. Barra de Busca e Alternância Tabela/Card
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: searchController,
                      hint: 'Pesquisar segmentos por nome ou descrição...',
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
                    onPressed: () => onToggleView(!isTableView),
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
                          message: 'Carregando segmentos...',
                        ),
                      )
                    : filteredSegmentos.isEmpty
                        ? Center(child: _buildEmptyState(isClaro: false))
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

  Widget _buildLegacyTableView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFDataTable<Segmento>(
      items: filteredSegmentos,
      zebra: true,
      columns: [
        TFDataColumn<Segmento>.text(
          id: 'segmento',
          title: 'Segmento',
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: item.backgroundColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.borderSubtle,
                    width: 1,
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              Text(
                item.segmento,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Segmento>.text(
          id: 'descricao',
          title: 'Descrição',
          cellBuilder: (context, item) => Text(
            item.descricao != null && item.descricao!.isNotEmpty
                ? item.descricao!
                : 'Sem descrição',
            style: typography.bodySmall.copyWith(
              color: item.descricao != null && item.descricao!.isNotEmpty
                  ? colors.textSecondary
                  : colors.textMuted,
              fontStyle: item.descricao != null && item.descricao!.isNotEmpty
                  ? FontStyle.normal
                  : FontStyle.italic,
            ),
          ),
        ),
        TFDataColumn<Segmento>.text(
          id: 'cor',
          title: 'Identificador Visual',
          width: 160,
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: item.backgroundColor,
                  borderRadius: TFRadius.borderRadiusSm,
                ),
                child: Text(
                  item.cor != null && item.cor!.isNotEmpty
                      ? item.cor!
                      : '#PADRÃO',
                  style: typography.micro.copyWith(
                    color: item.textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Segmento>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, item) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar "${item.segmento}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: () => onEdit(item),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar "${item.segmento}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed: () => onDuplicate(item),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir "${item.segmento}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: () => onDelete(item),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyListView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return ListView.builder(
      itemCount: filteredSegmentos.length,
      itemBuilder: (context, index) {
        final item = filteredSegmentos[index];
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: item.backgroundColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: colors.borderSubtle),
                            ),
                          ),
                          SizedBox(width: spacing.xs),
                          Expanded(
                            child: Text(
                              item.segmento,
                              style: typography.cardTitle.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          if (item.cor != null && item.cor!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: item.backgroundColor,
                                borderRadius: TFRadius.borderRadiusSm,
                              ),
                              child: Text(
                                item.cor!,
                                style: typography.micro.copyWith(
                                  color: item.textColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (item.descricao != null &&
                          item.descricao!.isNotEmpty) ...[
                        SizedBox(height: spacing.xxs),
                        Text(
                          item.descricao!,
                          style: typography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar "${item.segmento}"',
                      variant: TFIconButtonVariant.standard,
                      onPressed: () => onEdit(item),
                    ),
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar "${item.segmento}"',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => onDuplicate(item),
                    ),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir "${item.segmento}"',
                      variant: TFIconButtonVariant.danger,
                      onPressed: () => onDelete(item),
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
}
