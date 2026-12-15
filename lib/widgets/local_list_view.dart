import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/local.dart';
import '../services/local_service.dart';
import 'local_form_dialog.dart';

class LocalListView extends StatefulWidget {
  const LocalListView({super.key});

  @override
  State<LocalListView> createState() => _LocalListViewState();
}

class _LocalListViewState extends State<LocalListView> {
  final LocalService _localService = LocalService();
  List<Local> _locais = [];
  List<Local> _filteredLocais = [];
  bool _isLoading = true;
  bool _isTableView = true;
  final TextEditingController _searchController = TextEditingController();

  // Filtros multiescolha por coluna
  Set<String> _selectedRegionais = {};
  Set<String> _selectedDivisoes = {};
  Set<String> _selectedSegmentos = {};

  bool get _hasActiveFilters =>
      _selectedRegionais.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  void _clearAllFilters() {
    _selectedRegionais.clear();
    _selectedDivisoes.clear();
    _selectedSegmentos.clear();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    setState(() {
      _filteredLocais = _filterLocais(_locais);
    });
  }

  List<String> _getUniqueRegionais() =>
      LocalListViewPresentation.uniqueRegionais(_locais);

  List<String> _getUniqueDivisoes() =>
      LocalListViewPresentation.uniqueDivisoes(_locais);

  List<String> _getUniqueSegmentos() =>
      LocalListViewPresentation.uniqueSegmentos(_locais);

  @override
  void initState() {
    super.initState();
    _loadLocais();
    _searchController.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Local> _filterLocais(List<Local> source) {
    final query = _searchController.text;
    return source
        .where(
          (l) => LocalListViewPresentation.matchesLocal(
            local: l,
            rawQuery: query,
            selectedRegionais: _selectedRegionais,
            selectedDivisoes: _selectedDivisoes,
            selectedSegmentos: _selectedSegmentos,
          ),
        )
        .toList();
  }

  Future<void> _loadLocais() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final locais = await _localService.getAllLocais();
      if (!mounted) return;
      setState(() {
        _locais = locais;
        _filteredLocais = locais;
        _isLoading = false;
      });
    } catch (e) {
      print('Erro ao carregar locais: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar locais: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredLocais = _filterLocais(_locais);
    });
  }

  Future<void> _createLocal() async {
    final result = await showDialog<Local>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const LocalFormDialog(),
    );

    if (result != null) {
      final created = await _localService.createLocal(result);
      if (created != null) {
        await _loadLocais();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Local criado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao criar local.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateLocal(Local local) async {
    final duplicated = local.copyWith(
      id: '',
      local: '${local.local} (Cópia)',
    );

    final result = await showDialog<Local>(
      context: context,
      barrierDismissible: true,
      builder: (context) => LocalFormDialog(local: duplicated),
    );

    if (result != null) {
      final created = await _localService.createLocal(result);
      if (created != null) {
        await _loadLocais();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Local duplicado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao duplicar local.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editLocal(Local local) async {
    final result = await showDialog<Local>(
      context: context,
      barrierDismissible: true,
      builder: (context) => LocalFormDialog(local: local),
    );

    if (result != null) {
      final updated = await _localService.updateLocal(local.id, result);
      if (updated != null) {
        await _loadLocais();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Local atualizado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao atualizar local.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteLocal(Local local) async {
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir o local "${local.local}"?\n\n'
          'Associações: ${local.associacoesDescricao}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      final deleted = await _localService.deleteLocal(local.id);
      if (deleted) {
        await _loadLocais();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Local excluído com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir local.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LocalListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyLocais: _locais.isNotEmpty,
      filteredLocais: _filteredLocais,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais: _getUniqueRegionais(),
      availableDivisoes: _getUniqueDivisoes(),
      availableSegmentos: _getUniqueSegmentos(),
      onBack: () => Navigator.of(context).pop(),
      onCreate: _createLocal,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: _loadLocais,
      onSearchChanged: (_) => _applyFilters(),
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _filteredLocais = _filterLocais(_locais);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredLocais = _filterLocais(_locais);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _filteredLocais = _filterLocais(_locais);
        });
      },
      onEdit: _editLocal,
      onDuplicate: _duplicateLocal,
      onDelete: _deleteLocal,
    );
  }
}

/// Composição visual pura da lista de locais.
///
/// Reutilizada por [LocalListView] sem acoplar estado de serviço, sessão ou
/// autorização, permitindo auditar apresentação responsiva e escalas de texto.
class LocalListViewPresentation extends StatelessWidget {
  final TextEditingController searchController;
  final bool isLoading;
  final bool isTableView;
  final bool hasAnyLocais;
  final List<Local> filteredLocais;
  final bool hasActiveFilters;
  final Set<String> selectedRegionais;
  final Set<String> selectedDivisoes;
  final Set<String> selectedSegmentos;
  final List<String> availableRegionais;
  final List<String> availableDivisoes;
  final List<String> availableSegmentos;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback onClearAllFilters;
  final VoidCallback onClearSearch;
  final ValueChanged<Set<String>> onRegionaisChanged;
  final ValueChanged<Set<String>> onDivisoesChanged;
  final ValueChanged<Set<String>> onSegmentosChanged;
  final ValueChanged<Local> onEdit;
  final ValueChanged<Local> onDuplicate;
  final ValueChanged<Local> onDelete;

  const LocalListViewPresentation({
    super.key,
    required this.searchController,
    required this.isLoading,
    required this.isTableView,
    required this.hasAnyLocais,
    required this.filteredLocais,
    required this.hasActiveFilters,
    required this.selectedRegionais,
    required this.selectedDivisoes,
    required this.selectedSegmentos,
    required this.availableRegionais,
    required this.availableDivisoes,
    required this.availableSegmentos,
    required this.onBack,
    required this.onCreate,
    required this.onToggleView,
    required this.onRefresh,
    this.onSearchChanged,
    required this.onClearAllFilters,
    required this.onClearSearch,
    required this.onRegionaisChanged,
    required this.onDivisoesChanged,
    required this.onSegmentosChanged,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  static String normalizeSearchText(String text) {
    var result = text.toLowerCase().trim();
    const withDiacritics = 'áàâãäéèêëíìîïóòôõöúùûüçñýÿ';
    const withoutDiacritics = 'aaaaaeeeeiiiiooooouuuucnyy';
    for (int i = 0; i < withDiacritics.length; i++) {
      result = result.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return result;
  }

  static List<String> uniqueRegionais(List<Local> locais) {
    return locais
        .map((l) => l.regional.trim())
        .where((r) => r.isNotEmpty && r != '-')
        .toSet()
        .toList()
      ..sort();
  }

  static List<String> uniqueDivisoes(List<Local> locais) {
    return locais
        .map((l) => l.divisao.trim())
        .where((d) => d.isNotEmpty && d != '-')
        .toSet()
        .toList()
      ..sort();
  }

  static List<String> uniqueSegmentos(List<Local> locais) {
    return locais
        .map((l) => l.segmento.trim())
        .where((s) => s.isNotEmpty && s != '-')
        .toSet()
        .toList()
      ..sort();
  }

  static bool matchesLocal({
    required Local local,
    required String rawQuery,
    Set<String> selectedRegionais = const {},
    Set<String> selectedDivisoes = const {},
    Set<String> selectedSegmentos = const {},
  }) {
    final regionalStr = local.regional.trim();
    final divisaoStr = local.divisao.trim();
    final segmentoStr = local.segmento.trim();

    if (selectedRegionais.isNotEmpty &&
        !selectedRegionais.contains(regionalStr)) {
      return false;
    }
    if (selectedDivisoes.isNotEmpty &&
        !selectedDivisoes.contains(divisaoStr)) {
      return false;
    }
    if (selectedSegmentos.isNotEmpty &&
        !selectedSegmentos.contains(segmentoStr)) {
      return false;
    }

    final query = normalizeSearchText(rawQuery);
    if (query.isEmpty) return true;

    final tokens =
        query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return true;

    final parts = <String>[
      local.local,
      local.descricao ?? '',
      local.localInstalacaoSap ?? '',
      local.regional,
      local.divisao,
      local.segmento,
      local.associacoesDescricao,
      if (local.paraTodaRegional) 'toda regional',
      if (local.paraTodaDivisao) 'toda divisao toda divisão',
      local.local.replaceAll(RegExp(r'[^a-zA-Z0-9]'), ''),
      if (local.localInstalacaoSap != null)
        local.localInstalacaoSap!.replaceAll(RegExp(r'[^a-zA-Z0-9]'), ''),
    ];

    final fullSearchableText = normalizeSearchText(parts.join(' '));

    return tokens.every((token) {
      final cleanToken = token.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      return fullSearchableText.contains(token) ||
          (cleanToken.isNotEmpty && fullSearchableText.contains(cleanToken));
    });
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

  Widget _buildClaroLayout(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;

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
            final useScrollablePage = maxWidth < TFBreakpoints.md ||
                maxHeight < 700 ||
                textScale >= 1.35;
            final showCards = isMobile || !isTableView;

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
                          message: 'Carregando locais...',
                        ),
                      ),
                    )
                  else if (filteredLocais.isEmpty)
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
                        itemCount: filteredLocais.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredLocais[index],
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
                  SizedBox(height: spacing.sm),
                  filtersSection,
                  SizedBox(height: spacing.base),
                  Expanded(
                    child: isLoading
                        ? const TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando locais...',
                          )
                        : filteredLocais.isEmpty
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
      tooltip: 'Recarregar locais',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
    final createButton = TFButton(
      label: 'Novo Local',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Locais',
        subtitle:
            'Locais físicos, subestações e instalações operacionais integradas',
        onBack: onBack,
        primaryAction: createButton,
        secondaryActions: [toggleViewButton, refreshButton],
      );
    }

    final useCompactTitleStyle = availableWidth < 360 && textScale >= 1.8;

    return Padding(
      padding: EdgeInsets.only(
        bottom: useCompactTitleStyle ? spacing.xs : spacing.sm,
      ),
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
                      'Cadastro de Locais',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Locais físicos, subestações e instalações operacionais integradas',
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
        availableWidth < 560 || (textScale >= 1.5 && availableWidth < 800);

    final searchField = TFTextField(
      controller: searchController,
      hint: 'Buscar por local, descrição, SAP ou regional...',
      prefixIcon: Icon(TFIcons.search, size: 18, color: colors.textSecondary),
      onChanged: onSearchChanged,
    );

    final clearButton = TFButton(
      label: 'Limpar Filtros',
      variant: TFButtonVariant.secondary,
      leadingIcon: Icons.filter_alt_off,
      allowMultiline: true,
      fullWidth: availableWidth < 560,
      onPressed: onClearAllFilters,
    );

    if (stackClearAction) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          searchField,
          if (hasActiveFilters) ...[
            SizedBox(height: spacing.xs),
            if (availableWidth < 560)
              clearButton
            else
              Align(alignment: Alignment.centerLeft, child: clearButton),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: searchField),
        if (hasActiveFilters) ...[
          SizedBox(width: spacing.sm),
          clearButton,
        ],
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
    final canPlaceThree =
        availableWidth >= (minFieldWidth * 3) + (spacing.sm * 2);
    final canPlaceTwo = availableWidth >= (minFieldWidth * 2) + spacing.sm;

    final double fieldWidth;
    if (availableWidth >= TFBreakpoints.md && textScale <= 1.2) {
      fieldWidth = 220.0;
    } else if (canPlaceThree) {
      fieldWidth = math.min(280.0, (availableWidth - (spacing.sm * 2)) / 3);
    } else if (canPlaceTwo) {
      fieldWidth = math.min(340.0, (availableWidth - spacing.sm) / 2);
    } else {
      fieldWidth = availableWidth;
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

    final divisaoFilter = SizedBox(
      width: fieldWidth,
      child: TFMultiSelectFilterField(
        label: 'Divisão',
        selectedValues: selectedDivisoes,
        options: availableDivisoes,
        isCompact: true,
        onChanged: onDivisoesChanged,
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
        divisaoFilter,
        segmentoFilter,
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, {required bool isClaro}) {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyLocais
          ? 'Nenhum local cadastrado'
          : 'Nenhum local encontrado',
      description: !hasAnyLocais
          ? 'Cadastre o primeiro local para associar às tarefas operacionais.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyLocais
          ? TFButton(
              label: 'Cadastrar Primeiro Local',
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

  Widget _buildClaroSapBadge(BuildContext context, String sapCode) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Semantics(
      label: 'Instalação SAP: $sapCode',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xxs + 1,
        ),
        decoration: BoxDecoration(
          color: colors.infoBackground,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(
            color: colors.info.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
        child: Text(
          sapCode,
          softWrap: true,
          style: typography.labelSmall.copyWith(
            color: colors.primaryHover,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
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
      itemCount: filteredLocais.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredLocais[index],
        isTightWidth: isTightWidth,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    Local local, {
    required bool isTightWidth,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final hasSap = local.localInstalacaoSap != null &&
        local.localInstalacaoSap!.isNotEmpty;
    final hasDescricao = local.descricao != null && local.descricao!.isNotEmpty;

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
            local.local,
            softWrap: true,
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
          ),
          if (hasSap) ...[
            SizedBox(height: spacing.xs),
            _buildClaroSapBadge(context, local.localInstalacaoSap!),
          ],
          if (hasDescricao) ...[
            SizedBox(height: spacing.xs),
            Text(
              local.descricao!,
              softWrap: true,
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
            ),
          ],
          SizedBox(height: spacing.xs),
          Text(
            local.associacoesDescricao,
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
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
                  onPressed: () => onEdit(local),
                ),
                TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: () => onDuplicate(local),
                ),
                TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir',
                  variant: TFIconButtonVariant.danger,
                  onPressed: () => onDelete(local),
                ),
              ],
            ),
          ),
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
                title: 'Cadastro de Locais',
                subtitle:
                    'Locais físicos, subestações e instalações operacionais integradas',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Local',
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
                    tooltip: 'Recarregar locais',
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
                      hint: 'Buscar por local, descrição, SAP ou regional...',
                      prefixIcon: Icon(
                        TFIcons.search,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      onChanged: onSearchChanged,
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
                        label: 'Divisão',
                        selectedValues: selectedDivisoes,
                        options: availableDivisoes,
                        isCompact: true,
                        onChanged: onDivisoesChanged,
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
                        message: 'Carregando locais...',
                      )
                    : filteredLocais.isEmpty
                        ? _buildEmptyState(context, isClaro: false)
                        : (isMobile || !isTableView)
                            ? _buildLegacyMobileList(context)
                            : _buildDesktopTable(
                                context,
                                isClaro: false,
                                availableWidth:
                                    MediaQuery.sizeOf(context).width,
                              ),
              ),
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
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useCompactTable =
        isClaro && availableWidth < 860 && availableWidth >= 680;

    double? localWidth;
    double? descricaoWidth;
    double sapWidth = 140.0;
    double? associacoesWidth;
    double actionsWidth = 160.0;

    if (useCompactTable) {
      final tableInnerWidth = math.max(680.0, availableWidth - 2.0);
      actionsWidth = 140.0;
      final remainingWidth = tableInnerWidth - actionsWidth;
      localWidth = (remainingWidth * 0.25).floorToDouble();
      descricaoWidth = (remainingWidth * 0.26).floorToDouble();
      sapWidth = (remainingWidth * 0.22).floorToDouble();
      associacoesWidth =
          remainingWidth - localWidth - descricaoWidth - sapWidth;
    }

    Widget headerLabel(String title) {
      if (!isClaro) {
        return Text(title);
      }
      return Text(
        title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<Local>(
      items: filteredLocais,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<Local>(
          id: 'local',
          label: headerLabel('Local'),
          width: localWidth,
          cellBuilder: (context, local) => Text(
            local.local,
            softWrap: isClaro ? true : null,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Local>(
          id: 'descricao',
          label: headerLabel('Descrição'),
          width: descricaoWidth,
          cellBuilder: (context, local) => Text(
            local.descricao != null && local.descricao!.isNotEmpty
                ? local.descricao!
                : '-',
            softWrap: isClaro ? true : null,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Local>(
          id: 'sap',
          label: headerLabel('Instalação SAP'),
          width: sapWidth,
          cellBuilder: (context, local) => Text(
            local.localInstalacaoSap != null &&
                    local.localInstalacaoSap!.isNotEmpty
                ? local.localInstalacaoSap!
                : '-',
            softWrap: isClaro ? true : null,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
              fontFamily: 'monospace',
            ),
          ),
        ),
        TFDataColumn<Local>(
          id: 'associacoes',
          label: headerLabel('Associações'),
          width: associacoesWidth,
          cellBuilder: (context, local) => Text(
            local.associacoesDescricao,
            softWrap: isClaro ? true : null,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
        TFDataColumn<Local>(
          id: 'acoes',
          label: headerLabel('Ações'),
          width: actionsWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, local) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar local',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(local),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar local',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicate(local),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir local',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDelete(local),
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
      itemCount: filteredLocais.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final local = filteredLocais[index];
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
                      local.local,
                      style: typography.cardTitle.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (local.localInstalacaoSap != null &&
                      local.localInstalacaoSap!.isNotEmpty)
                    TFStatusBadge(
                      label: local.localInstalacaoSap!,
                      severity: TFStatusSeverity.info,
                      compact: true,
                    ),
                ],
              ),
              if (local.descricao != null && local.descricao!.isNotEmpty) ...[
                SizedBox(height: spacing.xs),
                Text(
                  local.descricao!,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              SizedBox(height: spacing.xs),
              Text(
                local.associacoesDescricao,
                style: typography.bodySmall.copyWith(
                  color: colors.textMuted,
                  fontStyle: FontStyle.italic,
                ),
              ),
              SizedBox(height: spacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TFButton(
                    label: 'Editar',
                    leadingIcon: TFIcons.edit,
                    variant: TFButtonVariant.secondary,
                    onPressed: () => onEdit(local),
                  ),
                  SizedBox(width: spacing.xs),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(local),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(local),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
