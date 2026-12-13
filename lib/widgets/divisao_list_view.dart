import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/divisao.dart';
import '../services/divisao_service.dart';
import 'divisao_form_dialog.dart';

class DivisaoListView extends StatefulWidget {
  const DivisaoListView({super.key});

  @override
  State<DivisaoListView> createState() => _DivisaoListViewState();
}

class _DivisaoListViewState extends State<DivisaoListView> {
  final DivisaoService _divisaoService = DivisaoService();
  List<Divisao> _divisoes = [];
  List<Divisao> _filteredDivisoes = [];
  bool _isLoading = true;
  bool _isTableView = true;
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  // Filtros multiescolha por coluna
  Set<String> _selectedRegionais = {};
  Set<String> _selectedSegmentos = {};

  bool get _hasActiveFilters =>
      _selectedRegionais.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  void _clearAllFilters() {
    setState(() {
      _selectedRegionais.clear();
      _selectedSegmentos.clear();
      _searchController.clear();
      _currentPage = 1;
      _filteredDivisoes = _applyFilter(_divisoes);
    });
  }

  List<String> _getUniqueRegionais() {
    final regs = <String>{};
    for (final d in _divisoes) {
      if (d.regional.trim().isNotEmpty) regs.add(d.regional.trim());
      for (final r in d.regionais) {
        if (r.trim().isNotEmpty) regs.add(r.trim());
      }
    }
    return regs.toList()..sort();
  }

  List<String> _getUniqueSegmentos() {
    final segs = <String>{};
    for (final d in _divisoes) {
      for (final s in d.segmentos) {
        if (s.trim().isNotEmpty) segs.add(s.trim());
      }
    }
    return segs.toList()..sort();
  }

  List<Divisao> _applyFilter(List<Divisao> list) {
    final query = _searchController.text.trim().toLowerCase();

    return list.where((d) {
      // Filtro de Regional
      if (_selectedRegionais.isNotEmpty) {
        final matchesReg = _selectedRegionais.contains(d.regional.trim()) ||
            d.regionais.any((r) => _selectedRegionais.contains(r.trim()));
        if (!matchesReg) return false;
      }

      // Filtro de Segmentos
      if (_selectedSegmentos.isNotEmpty) {
        final matchesSeg = d.segmentos.any((s) => _selectedSegmentos.contains(s.trim()));
        if (!matchesSeg) return false;
      }

      // Busca por texto
      if (query.isNotEmpty) {
        final matchDiv = d.divisao.toLowerCase().contains(query);
        final matchReg = d.regional.toLowerCase().contains(query) ||
            d.regionais.any((r) => r.toLowerCase().contains(query));
        final matchSeg = d.segmentos.any((s) => s.toLowerCase().contains(query));
        if (!matchDiv && !matchReg && !matchSeg) return false;
      }

      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadDivisoes();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDivisoes() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final divisoes = await _divisaoService.getAllDivisoes();
      setState(() {
        _divisoes = divisoes;
        _filteredDivisoes = _applyFilter(divisoes);
        _isLoading = false;
        _currentPage = 1;
      });
    } catch (e) {
      print('Erro ao carregar divisões: $e');
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar divisões: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onSearchChanged() {
    setState(() {
      _currentPage = 1;
      _filteredDivisoes = _applyFilter(_divisoes);
    });
  }

  List<Divisao> get _paginatedDivisoes {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex = startIndex + _itemsPerPage;
    return _filteredDivisoes.length > startIndex
        ? _filteredDivisoes.sublist(
            startIndex,
            endIndex > _filteredDivisoes.length ? _filteredDivisoes.length : endIndex,
          )
        : [];
  }

  int get _totalPages => (_filteredDivisoes.length / _itemsPerPage).ceil();

  Future<void> _createDivisao() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const DivisaoFormDialog(),
    );

    if (result != null && result['divisao'] != null) {
      try {
        final divisao = result['divisao'] as Divisao;
        final telegramChatIds = result['telegram_chat_ids'] as Map<String, String>?;

        final created = await _divisaoService.createDivisao(divisao, telegramChatIds: telegramChatIds);
        if (created != null) {
          await _loadDivisoes();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(telegramChatIds != null && telegramChatIds.isNotEmpty
                    ? 'Divisão criada e Chat IDs do Telegram cadastrados com sucesso!'
                    : 'Divisão criada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e.toString().replaceFirst('Exception: ', '').replaceFirst('PostgrestException: ', ''),
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }
  }

  Future<void> _editDivisao(Divisao divisao) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: true,
      builder: (context) => DivisaoFormDialog(divisao: divisao),
    );

    if (result != null && result['divisao'] != null) {
      try {
        final divisaoResult = result['divisao'] as Divisao;
        final telegramChatIds = result['telegram_chat_ids'] as Map<String, String>?;

        final updated = await _divisaoService.updateDivisao(divisao.id, divisaoResult, telegramChatIds: telegramChatIds);
        if (updated != null) {
          await _loadDivisoes();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(telegramChatIds != null && telegramChatIds.isNotEmpty
                    ? 'Divisão atualizada e Chat IDs do Telegram cadastrados com sucesso!'
                    : 'Divisão atualizada com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e.toString().replaceFirst('Exception: ', '').replaceFirst('PostgrestException: ', ''),
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateDivisao(Divisao divisao) async {
    final duplicated = divisao.copyWith(
      id: '',
      divisao: '${divisao.divisao} (Cópia)',
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: true,
      builder: (context) => DivisaoFormDialog(divisao: duplicated),
    );

    if (result != null && result['divisao'] != null) {
      try {
        final divisaoResult = result['divisao'] as Divisao;
        final telegramChatIds = result['telegram_chat_ids'] as Map<String, String>?;

        final created = await _divisaoService.createDivisao(divisaoResult, telegramChatIds: telegramChatIds);
        if (created != null) {
          await _loadDivisoes();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(telegramChatIds != null && telegramChatIds.isNotEmpty
                    ? 'Divisão duplicada e Chat IDs cadastrados!'
                    : 'Divisão duplicada com sucesso!'),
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

  Future<void> _deleteDivisao(Divisao divisao) async {
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir a divisão "${divisao.divisao}"?\n\n'
          'Regional: ${divisao.regional}\n'
          'Segmentos: ${divisao.segmentos.isEmpty ? "Nenhum" : divisao.segmentos.join(", ")}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      final deleted = await _divisaoService.deleteDivisao(divisao.id);
      if (deleted) {
        await _loadDivisoes();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Divisão excluída com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir divisão.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DivisaoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyDivisoes: _divisoes.isNotEmpty,
      paginatedDivisoes: _paginatedDivisoes,
      totalFilteredCount: _filteredDivisoes.length,
      currentPage: _currentPage,
      totalPages: _totalPages,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais: _getUniqueRegionais(),
      availableSegmentos: _getUniqueSegmentos(),
      onBack: () => Navigator.of(context).pop(),
      onCreate: _createDivisao,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: _loadDivisoes,
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _currentPage = 1;
          _filteredDivisoes = _applyFilter(_divisoes);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _currentPage = 1;
          _filteredDivisoes = _applyFilter(_divisoes);
        });
      },
      onEdit: _editDivisao,
      onDuplicate: _duplicateDivisao,
      onDelete: _deleteDivisao,
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

class DivisaoListViewPresentation extends StatelessWidget {
  final TextEditingController searchController;
  final bool isLoading;
  final bool isTableView;
  final bool hasAnyDivisoes;
  final List<Divisao> paginatedDivisoes;
  final int totalFilteredCount;
  final int currentPage;
  final int totalPages;
  final bool hasActiveFilters;
  final Set<String> selectedRegionais;
  final Set<String> selectedSegmentos;
  final List<String> availableRegionais;
  final List<String> availableSegmentos;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final VoidCallback onClearAllFilters;
  final VoidCallback onClearSearch;
  final ValueChanged<Set<String>> onRegionaisChanged;
  final ValueChanged<Set<String>> onSegmentosChanged;
  final ValueChanged<Divisao> onEdit;
  final ValueChanged<Divisao> onDuplicate;
  final ValueChanged<Divisao> onDelete;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onNextPage;

  const DivisaoListViewPresentation({
    super.key,
    required this.searchController,
    required this.isLoading,
    required this.isTableView,
    required this.hasAnyDivisoes,
    required this.paginatedDivisoes,
    required this.totalFilteredCount,
    required this.currentPage,
    required this.totalPages,
    required this.hasActiveFilters,
    required this.selectedRegionais,
    required this.selectedSegmentos,
    required this.availableRegionais,
    required this.availableSegmentos,
    required this.onBack,
    required this.onCreate,
    required this.onToggleView,
    required this.onRefresh,
    required this.onClearAllFilters,
    required this.onClearSearch,
    required this.onRegionaisChanged,
    required this.onSegmentosChanged,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
    required this.onPreviousPage,
    required this.onNextPage,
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
    final isMobile = TFBreakpoints.isMobile(context);
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final pagePadding = isMobile ? spacing.sm : spacing.base;
    final showPagination =
        totalPages > 1 && !isLoading && totalFilteredCount > 0;
    final showCards = isMobile || !isTableView;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.of(context).size.width;
            final maxHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.of(context).size.height;
            final availableWidth = math.max(0.0, maxWidth - (pagePadding * 2));
            final isTightWidth = availableWidth < 400;
            final useScrollablePage = maxWidth < TFBreakpoints.md ||
                maxHeight < 700 ||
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
            final filtersSection = _buildClaroFiltersSection(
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
                          SizedBox(height: spacing.sm),
                          filtersSection,
                          SizedBox(height: spacing.base),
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
                          message: 'Carregando divisões...',
                        ),
                      ),
                    )
                  else if (totalFilteredCount == 0)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildEmptyState(context, isClaro: true),
                      ),
                    )
                  else if (showCards)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverList.separated(
                        itemCount: paginatedDivisoes.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          paginatedDivisoes[index],
                          isTightWidth: isTightWidth,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildDesktopTable(
                          context,
                          isClaro: true,
                          availableWidth: availableWidth,
                          textScale: textScale,
                        ),
                      ),
                    ),
                  if (showPagination)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        spacing.sm,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroPagination(
                          context,
                          availableWidth: availableWidth,
                          textScale: textScale,
                        ),
                      ),
                    )
                  else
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
                  SizedBox(height: spacing.sm),
                  filtersSection,
                  SizedBox(height: spacing.base),
                  Expanded(
                    child: isLoading
                        ? const TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando divisões...',
                          )
                        : totalFilteredCount == 0
                            ? _buildEmptyState(context, isClaro: true)
                            : showCards
                                ? _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                  )
                                : _buildDesktopTable(
                                    context,
                                    isClaro: true,
                                    availableWidth: availableWidth,
                                    textScale: textScale,
                                  ),
                  ),
                  if (showPagination)
                    _buildClaroPagination(
                      context,
                      availableWidth: availableWidth,
                      textScale: textScale,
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
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useStackedHeader =
        availableWidth < TFBreakpoints.md || textScale > 1.35;

    final toggleViewButton = TFIconButton(
      icon: isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
      tooltip: isTableView ? 'Visualizar em Lista' : 'Visualizar em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: onToggleView,
    );
    final refreshButton = TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Recarregar divisões',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
    final createButton = TFButton(
      label: 'Nova Divisão',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Divisões',
        subtitle: 'Gerenciamento operacional de divisões, regionais e segmentos',
        onBack: onBack,
        primaryAction: createButton,
        secondaryActions: [toggleViewButton, refreshButton],
      );
    }

    final useCompactTitleStyle = availableWidth < 360 && textScale >= 1.8;

    return Padding(
      padding: EdgeInsets.only(bottom: useCompactTitleStyle ? spacing.xs : spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                      'Cadastro de Divisões',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Gerenciamento operacional de divisões, regionais e segmentos',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.bodySmall
                              : typography.bodyMedium)
                          .copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: useCompactTitleStyle ? spacing.xs : spacing.sm),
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
    final stackClearAction =
        availableWidth < 560 || (textScale >= 1.8 && availableWidth < 760);

    final searchField = TFTextField(
      controller: searchController,
      hint: 'Buscar por divisão, regional ou segmento...',
      prefixIcon: Icon(TFIcons.search, size: 18, color: colors.textSecondary),
    );

    if (!hasActiveFilters) {
      return searchField;
    }

    if (stackClearAction) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          searchField,
          SizedBox(height: spacing.xs),
          TFButton(
            label: 'Limpar Filtros',
            variant: TFButtonVariant.secondary,
            leadingIcon: Icons.filter_alt_off,
            allowMultiline: true,
            fullWidth: true,
            onPressed: onClearAllFilters,
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: searchField),
        SizedBox(width: spacing.sm),
        TFButton(
          label: 'Limpar Filtros',
          variant: TFButtonVariant.secondary,
          leadingIcon: Icons.filter_alt_off,
          allowMultiline: true,
          onPressed: onClearAllFilters,
        ),
      ],
    );
  }

  Widget _buildClaroFiltersSection(
    BuildContext context, {
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final minFieldWidth =
        (180.0 * textScale.clamp(1.0, 2.0)).clamp(180.0, 280.0);
    final canPlaceSideBySide =
        availableWidth >= (minFieldWidth * 2) + spacing.sm;

    final double fieldWidth;
    if (!canPlaceSideBySide) {
      fieldWidth = availableWidth;
    } else if (availableWidth >= TFBreakpoints.md && textScale <= 1.2) {
      fieldWidth = 220.0;
    } else {
      fieldWidth = math.min(340.0, (availableWidth - spacing.sm) / 2);
    }

    final regionalFilter = SizedBox(
      width: fieldWidth,
      child: TFMultiSelectFilterField(
        label: 'Regional',
        selectedValues: selectedRegionais,
        options: availableRegionais,
        isCompact: true,
        onChanged: onRegionaisChanged,
      ),
    );

    final segmentoFilter = SizedBox(
      width: fieldWidth,
      child: TFMultiSelectFilterField(
        label: 'Segmento',
        selectedValues: selectedSegmentos,
        options: availableSegmentos,
        isCompact: true,
        onChanged: onSegmentosChanged,
      ),
    );

    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: [
        regionalFilter,
        segmentoFilter,
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, {required bool isClaro}) {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyDivisoes
          ? 'Nenhuma divisão cadastrada'
          : 'Nenhuma divisão encontrada',
      description: !hasAnyDivisoes
          ? 'Cadastre a primeira divisão operacional para começar.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyDivisoes
          ? TFButton(
              label: 'Cadastrar Primeira Divisão',
              leadingIcon: TFIcons.add,
              allowMultiline: isClaro,
              onPressed: onCreate,
            )
          : TFButton(
              label: 'Limpar Busca',
              variant: TFButtonVariant.secondary,
              allowMultiline: isClaro,
              onPressed: onClearSearch,
            ),
    );
  }

  Widget _buildClaroBadge({
    required BuildContext context,
    required String label,
    required TFStatusSeverity severity,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final (Color bg, Color fg, Color border) = switch (severity) {
      TFStatusSeverity.info => (
          colors.infoBackground,
          colors.primaryHover,
          colors.info,
        ),
      TFStatusSeverity.neutral => (
          colors.surfaceSecondary,
          colors.textSecondary,
          colors.borderDefault,
        ),
      TFStatusSeverity.success => (
          colors.successBackground,
          colors.success,
          colors.success,
        ),
      TFStatusSeverity.warning => (
          colors.warningBackground,
          colors.warning,
          colors.warning,
        ),
      TFStatusSeverity.danger => (
          colors.dangerBackground,
          colors.danger,
          colors.danger,
        ),
    };

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xxs + 1,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(
            color: border.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          softWrap: true,
          style: typography.labelSmall.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildClaroCardList(
    BuildContext context, {
    required bool isTightWidth,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: paginatedDivisoes.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        paginatedDivisoes[index],
        isTightWidth: isTightWidth,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    Divisao divisao, {
    required bool isTightWidth,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final regionaisLabels = divisao.regionais.isNotEmpty
        ? divisao.regionais
        : (divisao.regional.isNotEmpty ? [divisao.regional] : const <String>[]);

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            divisao.divisao,
            softWrap: true,
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
          ),
          if (regionaisLabels.isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: regionaisLabels
                  .map(
                    (reg) => _buildClaroBadge(
                      context: context,
                      label: reg,
                      severity: TFStatusSeverity.info,
                    ),
                  )
                  .toList(),
            ),
          ],
          if (divisao.segmentos.isNotEmpty) ...[
            SizedBox(height: spacing.xs),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: divisao.segmentos
                  .map(
                    (seg) => _buildClaroBadge(
                      context: context,
                      label: seg,
                      severity: TFStatusSeverity.neutral,
                    ),
                  )
                  .toList(),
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
                  onPressed: () => onEdit(divisao),
                ),
                TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: () => onDuplicate(divisao),
                ),
                TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir',
                  variant: TFIconButtonVariant.danger,
                  onPressed: () => onDelete(divisao),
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
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isTight = availableWidth < 420;
    final stackControls =
        availableWidth < 560 || (textScale >= 1.4 && availableWidth < 760);

    final summaryText = Text(
      'Mostrando ${paginatedDivisoes.length} de $totalFilteredCount divisões',
      softWrap: true,
      style: typography.bodySmall.copyWith(
        color: colors.textSecondary,
      ),
    );

    final controls = Wrap(
      alignment: stackControls ? WrapAlignment.center : WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        TFButton(
          label: 'Anterior',
          variant: TFButtonVariant.ghost,
          allowMultiline: true,
          onPressed: onPreviousPage,
        ),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
          child: Text(
            '$currentPage',
            style: typography.bodySmall.copyWith(
              color: colors.primaryForeground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFButton(
          label: 'Próximo',
          variant: TFButtonVariant.ghost,
          allowMultiline: true,
          onPressed: onNextPage,
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isTight ? spacing.sm : spacing.base,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      child: stackControls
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
                SizedBox(width: spacing.sm),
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
                title: 'Cadastro de Divisões',
                subtitle:
                    'Gerenciamento operacional de divisões, regionais e segmentos',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Nova Divisão',
                  leadingIcon: TFIcons.add,
                  onPressed: onCreate,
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
                    tooltip: 'Recarregar divisões',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: searchController,
                      hint: 'Buscar por divisão, regional ou segmento...',
                      prefixIcon: Icon(
                        TFIcons.search,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  if (hasActiveFilters) ...[
                    SizedBox(width: spacing.sm),
                    TFButton(
                      label: 'Limpar Filtros',
                      variant: TFButtonVariant.secondary,
                      leadingIcon: Icons.filter_alt_off,
                      onPressed: onClearAllFilters,
                    ),
                  ],
                ],
              ),
              SizedBox(height: spacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Regional',
                        selectedValues: selectedRegionais,
                        options: availableRegionais,
                        isCompact: true,
                        onChanged: onRegionaisChanged,
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Segmento',
                        selectedValues: selectedSegmentos,
                        options: availableSegmentos,
                        isCompact: true,
                        onChanged: onSegmentosChanged,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: spacing.base),
              Expanded(
                child: isLoading
                    ? const TFLoading(
                        mode: TFLoadingMode.section,
                        message: 'Carregando divisões...',
                      )
                    : totalFilteredCount == 0
                        ? _buildEmptyState(context, isClaro: false)
                        : (isMobile || !isTableView)
                            ? _buildLegacyMobileList(context)
                            : _buildDesktopTable(
                                context,
                                isClaro: false,
                                availableWidth:
                                    MediaQuery.of(context).size.width,
                                textScale: 1.0,
                              ),
              ),
              if (totalPages > 1 && !isLoading && totalFilteredCount > 0)
                _buildLegacyPagination(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopTable(
    BuildContext context, {
    required bool isClaro,
    required double availableWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useCompactTable =
        isClaro && availableWidth < TFBreakpoints.md && textScale > 1.2;
    final actionsColumnWidth = useCompactTable ? 144.0 : 160.0;

    return TFDataTable<Divisao>(
      items: paginatedDivisoes,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<Divisao>.text(
          id: 'divisao',
          title: 'Divisão',
          cellBuilder: (context, divisao) => Text(
            divisao.divisao,
            softWrap: isClaro ? true : null,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Divisao>(
          id: 'regional',
          label: const Text('Regionais'),
          cellBuilder: (context, divisao) => divisao.regionais.isEmpty
              ? Text(
                  divisao.regional.isEmpty ? '-' : divisao.regional,
                  softWrap: isClaro ? true : null,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textSecondary,
                  ),
                )
              : Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: divisao.regionais
                      .map(
                        (reg) => isClaro
                            ? _buildClaroBadge(
                                context: context,
                                label: reg,
                                severity: TFStatusSeverity.info,
                              )
                            : TFStatusBadge(
                                label: reg,
                                severity: TFStatusSeverity.info,
                                compact: true,
                              ),
                      )
                      .toList(),
                ),
        ),
        TFDataColumn<Divisao>(
          id: 'segmentos',
          label: const Text('Segmentos'),
          cellBuilder: (context, divisao) => divisao.segmentos.isEmpty
              ? Text(
                  '-',
                  style: typography.bodySmall.copyWith(color: colors.textMuted),
                )
              : Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: divisao.segmentos
                      .map(
                        (seg) => isClaro
                            ? _buildClaroBadge(
                                context: context,
                                label: seg,
                                severity: TFStatusSeverity.neutral,
                              )
                            : TFStatusBadge(
                                label: seg,
                                severity: TFStatusSeverity.neutral,
                                compact: true,
                              ),
                      )
                      .toList(),
                ),
        ),
        TFDataColumn<Divisao>(
          id: 'acoes',
          label: const Text('Ações'),
          width: actionsColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, divisao) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar divisão',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(divisao),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar divisão',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicate(divisao),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir divisão',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDelete(divisao),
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
      itemCount: paginatedDivisoes.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final divisao = paginatedDivisoes[index];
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
                      divisao.divisao,
                      style: typography.cardTitle.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (divisao.regionais.isNotEmpty)
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: divisao.regionais
                          .map(
                            (reg) => TFStatusBadge(
                              label: reg,
                              severity: TFStatusSeverity.info,
                              compact: true,
                            ),
                          )
                          .toList(),
                    )
                  else if (divisao.regional.isNotEmpty)
                    TFStatusBadge(
                      label: divisao.regional,
                      severity: TFStatusSeverity.info,
                      compact: true,
                    ),
                ],
              ),
              if (divisao.segmentos.isNotEmpty) ...[
                SizedBox(height: spacing.xs),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: divisao.segmentos
                      .map(
                        (seg) => TFStatusBadge(
                          label: seg,
                          severity: TFStatusSeverity.neutral,
                          compact: true,
                        ),
                      )
                      .toList(),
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
                    onPressed: () => onEdit(divisao),
                  ),
                  SizedBox(width: spacing.xs),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(divisao),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(divisao),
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Mostrando ${paginatedDivisoes.length} de $totalFilteredCount divisões',
            style: context.tfTypography.bodySmall.copyWith(
              color: context.tfColors.textSecondary,
            ),
          ),
          Row(
            children: [
              TFButton(
                label: 'Anterior',
                variant: TFButtonVariant.ghost,
                onPressed: onPreviousPage,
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
                onPressed: onNextPage,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
