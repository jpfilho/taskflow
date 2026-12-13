import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/empresa.dart';
import '../services/empresa_service.dart';
import 'empresa_form_dialog.dart';

class EmpresaListView extends StatefulWidget {
  const EmpresaListView({super.key});

  @override
  State<EmpresaListView> createState() => _EmpresaListViewState();
}

class _EmpresaListViewState extends State<EmpresaListView> {
  final EmpresaService _empresaService = EmpresaService();
  List<Empresa> _empresas = [];
  List<Empresa> _filteredEmpresas = [];
  bool _isLoading = true;
  bool _isTableView = true;
  final TextEditingController _searchController = TextEditingController();

  // Filtros multiescolha por coluna
  Set<String> _selectedRegionais = {};
  Set<String> _selectedDivisoes = {};
  Set<String> _selectedTipos = {};

  bool get _hasActiveFilters =>
      _selectedRegionais.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedTipos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  void _clearAllFilters() {
    setState(() {
      _selectedRegionais.clear();
      _selectedDivisoes.clear();
      _selectedTipos.clear();
      _searchController.clear();
      _filteredEmpresas = _applyFilter(_empresas);
    });
  }

  List<String> _getUniqueRegionais() {
    return _empresas
        .map((e) => e.regional.trim())
        .where((r) => r.isNotEmpty && r != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueDivisoes() {
    return _empresas
        .map((e) => e.divisao.trim())
        .where((d) => d.isNotEmpty && d != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    return _empresas
        .map((e) => e.tipo.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<Empresa> _applyFilter(List<Empresa> list) {
    final query = _searchController.text.trim().toLowerCase();

    return list.where((e) {
      final regStr = e.regional.trim();
      final divStr = e.divisao.trim();
      final tipoStr = e.tipo.trim();

      // Filtros multiescolha
      if (_selectedRegionais.isNotEmpty && !_selectedRegionais.contains(regStr)) {
        return false;
      }
      if (_selectedDivisoes.isNotEmpty && !_selectedDivisoes.contains(divStr)) {
        return false;
      }
      if (_selectedTipos.isNotEmpty && !_selectedTipos.contains(tipoStr)) {
        return false;
      }

      // Busca geral por texto
      if (query.isNotEmpty) {
        final matchEmp = e.empresa.toLowerCase().contains(query);
        final matchReg = regStr.toLowerCase().contains(query);
        final matchDiv = divStr.toLowerCase().contains(query);
        final matchTipo = tipoStr.toLowerCase().contains(query);
        if (!matchEmp && !matchReg && !matchDiv && !matchTipo) return false;
      }

      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadEmpresas();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEmpresas() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final empresas = await _empresaService.getAllEmpresas();
      if (!mounted) return;
      setState(() {
        _empresas = empresas;
        _filteredEmpresas = _applyFilter(empresas);
        _isLoading = false;
      });
    } catch (e) {
      print('Erro ao carregar empresas: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar empresas: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _onSearchChanged() {
    setState(() {
      _filteredEmpresas = _applyFilter(_empresas);
    });
  }

  Future<void> _createEmpresa() async {
    final result = await showDialog<Empresa>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const EmpresaFormDialog(),
    );

    if (result != null) {
      final created = await _empresaService.createEmpresa(result);
      if (created != null) {
        await _loadEmpresas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Empresa criada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao criar empresa.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateEmpresa(Empresa empresa) async {
    final duplicated = empresa.copyWith(
      id: '',
      empresa: '${empresa.empresa} (Cópia)',
    );

    final result = await showDialog<Empresa>(
      context: context,
      barrierDismissible: true,
      builder: (context) => EmpresaFormDialog(empresa: duplicated),
    );

    if (result != null) {
      final created = await _empresaService.createEmpresa(result);
      if (created != null) {
        await _loadEmpresas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Empresa duplicada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao duplicar empresa.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editEmpresa(Empresa empresa) async {
    final fetchedEmpresa = await _empresaService.getEmpresaById(empresa.id);
    if (fetchedEmpresa == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao carregar empresa para edição.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    final result = await showDialog<Empresa>(
      context: context,
      barrierDismissible: true,
      builder: (context) => EmpresaFormDialog(empresa: fetchedEmpresa),
    );

    if (result != null) {
      final updated = await _empresaService.updateEmpresa(empresa.id, result);
      if (updated != null) {
        await _loadEmpresas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Empresa atualizada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao atualizar empresa.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteEmpresa(Empresa empresa) async {
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir a empresa "${empresa.empresa}"?\n\n'
          'Regional: ${empresa.regional}\n'
          'Divisão: ${empresa.divisao}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      final deleted = await _empresaService.deleteEmpresa(empresa.id);
      if (deleted) {
        await _loadEmpresas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Empresa excluída com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir empresa.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return EmpresaListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyEmpresas: _empresas.isNotEmpty,
      filteredEmpresas: _filteredEmpresas,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedTipos: _selectedTipos,
      availableRegionais: _getUniqueRegionais(),
      availableDivisoes: _getUniqueDivisoes(),
      availableTipos: _getUniqueTipos(),
      onBack: () => Navigator.of(context).pop(),
      onCreate: _createEmpresa,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: _loadEmpresas,
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onTiposChanged: (values) {
        setState(() {
          _selectedTipos = values;
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onEdit: _editEmpresa,
      onDuplicate: _duplicateEmpresa,
      onDelete: _deleteEmpresa,
    );
  }
}

/// Composição visual pura da lista de empresas.
///
/// Reutilizada por [EmpresaListView] sem acoplar estado de serviço,
/// permitindo auditar layout responsivo e escalas de texto no Tema Claro
/// sem alterar outros temas nem componentes compartilhados.
class EmpresaListViewPresentation extends StatelessWidget {
  final TextEditingController searchController;
  final bool isLoading;
  final bool isTableView;
  final bool hasAnyEmpresas;
  final List<Empresa> filteredEmpresas;
  final bool hasActiveFilters;
  final Set<String> selectedRegionais;
  final Set<String> selectedDivisoes;
  final Set<String> selectedTipos;
  final List<String> availableRegionais;
  final List<String> availableDivisoes;
  final List<String> availableTipos;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final VoidCallback onClearAllFilters;
  final VoidCallback onClearSearch;
  final ValueChanged<Set<String>> onRegionaisChanged;
  final ValueChanged<Set<String>> onDivisoesChanged;
  final ValueChanged<Set<String>> onTiposChanged;
  final ValueChanged<Empresa> onEdit;
  final ValueChanged<Empresa> onDuplicate;
  final ValueChanged<Empresa> onDelete;

  const EmpresaListViewPresentation({
    super.key,
    required this.searchController,
    required this.isLoading,
    required this.isTableView,
    required this.hasAnyEmpresas,
    required this.filteredEmpresas,
    required this.hasActiveFilters,
    required this.selectedRegionais,
    required this.selectedDivisoes,
    required this.selectedTipos,
    required this.availableRegionais,
    required this.availableDivisoes,
    required this.availableTipos,
    required this.onBack,
    required this.onCreate,
    required this.onToggleView,
    required this.onRefresh,
    required this.onClearAllFilters,
    required this.onClearSearch,
    required this.onRegionaisChanged,
    required this.onDivisoesChanged,
    required this.onTiposChanged,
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
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;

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
            final isMobile = maxWidth < TFBreakpoints.sm;
            final pagePadding = isMobile ? spacing.sm : spacing.base;
            final availableWidth = math.max(0.0, maxWidth - (pagePadding * 2));
            final isTightWidth = availableWidth < 400;
            final showCards = isMobile || !isTableView;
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
                          message: 'Carregando empresas cadastradas...',
                        ),
                      ),
                    )
                  else if (filteredEmpresas.isEmpty)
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
                        itemCount: filteredEmpresas.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredEmpresas[index],
                          isTightWidth: isTightWidth,
                          textScale: textScale,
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
                            message: 'Carregando empresas cadastradas...',
                          )
                        : filteredEmpresas.isEmpty
                            ? _buildEmptyState(context, isClaro: true)
                            : showCards
                                ? _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                    textScale: textScale,
                                  )
                                : _buildDesktopTable(
                                    context,
                                    isClaro: true,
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
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useStackedHeader =
        availableWidth < TFBreakpoints.md || textScale > 1.35;
    final isNarrowZoomed = availableWidth < 360 && textScale >= 1.6;

    final toggleViewButton = TFIconButton(
      icon: isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
      tooltip: isTableView ? 'Visualizar em Lista' : 'Visualizar em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: onToggleView,
    );
    final refreshButton = TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Recarregar empresas',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
    final createButton = TFButton(
      label: 'Nova Empresa',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      fullWidth: isNarrowZoomed,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Empresas',
        subtitle:
            'Gerenciamento de empresas prestadoras e parceiras operacionais',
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
                      'Cadastro de Empresas',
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
                      'Gerenciamento de empresas prestadoras e parceiras operacionais',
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
    final stackClearAction =
        availableWidth < 560 || (textScale >= 1.8 && availableWidth < 760);

    final searchField = TFTextField(
      controller: searchController,
      hint: 'Buscar empresas por nome, regional ou divisão...',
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
    final canPlaceThree =
        availableWidth >= (minFieldWidth * 3) + (spacing.sm * 2);
    final canPlaceTwo =
        availableWidth >= (minFieldWidth * 2) + spacing.sm;

    final double fieldWidth;
    if (canPlaceThree &&
        availableWidth >= TFBreakpoints.md &&
        textScale <= 1.2) {
      fieldWidth = 200.0;
    } else if (canPlaceThree) {
      fieldWidth = math.min(
        280.0,
        (availableWidth - (spacing.sm * 2)) / 3,
      );
    } else if (canPlaceTwo) {
      fieldWidth = math.min(
        360.0,
        (availableWidth - spacing.sm) / 2,
      );
    } else {
      fieldWidth = availableWidth;
    }

    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: [
        SizedBox(
          width: fieldWidth,
          child: TFMultiSelectFilterField(
            label: 'Regional',
            selectedValues: selectedRegionais,
            options: availableRegionais,
            isCompact: true,
            onChanged: onRegionaisChanged,
          ),
        ),
        SizedBox(
          width: fieldWidth,
          child: TFMultiSelectFilterField(
            label: 'Divisão',
            selectedValues: selectedDivisoes,
            options: availableDivisoes,
            isCompact: true,
            onChanged: onDivisoesChanged,
          ),
        ),
        SizedBox(
          width: fieldWidth,
          child: TFMultiSelectFilterField(
            label: 'Tipo',
            selectedValues: selectedTipos,
            options: availableTipos,
            isCompact: true,
            onChanged: onTiposChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, {required bool isClaro}) {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyEmpresas
          ? 'Nenhuma empresa cadastrada'
          : 'Nenhuma empresa encontrada',
      description: !hasAnyEmpresas
          ? 'Cadastre a primeira empresa para iniciar a alocação de equipes.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyEmpresas
          ? TFButton(
              label: 'Cadastrar Primeira Empresa',
              leadingIcon: TFIcons.add,
              allowMultiline: isClaro,
              onPressed: onCreate,
            )
          : TFButton(
              label: 'Limpar Busca',
              variant: TFButtonVariant.secondary,
              allowMultiline: isClaro,
              onPressed: !isClaro
                  ? onClearSearch
                  : () {
                      if (searchController.text.trim().isNotEmpty) {
                        onClearSearch();
                      } else {
                        onClearAllFilters();
                      }
                    },
            ),
    );
  }

  Widget _buildClaroTipoBadge(BuildContext context, Empresa empresa) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isPropria = empresa.tipo == 'PROPRIA';
    final label = isPropria ? 'Própria' : 'Terceira';

    final Color bg =
        isPropria ? colors.infoBackground : colors.warningBackground;
    final Color fg =
        isPropria ? colors.primaryHover : TFPrimitiveColors.amber700;
    final Color border = isPropria ? colors.info : colors.warning;

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.xs,
          vertical: spacing.xxs,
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
          style: typography.micro.copyWith(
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
    required double textScale,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: filteredEmpresas.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredEmpresas[index],
        isTightWidth: isTightWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    Empresa empresa, {
    required bool isTightWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final stackHeaderBadge = isTightWidth || textScale >= 1.4;
    final regionalLabel = empresa.regional.isNotEmpty ? empresa.regional : '-';
    final divisaoLabel = empresa.divisao.isNotEmpty ? empresa.divisao : '-';

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stackHeaderBadge) ...[
            Text(
              empresa.empresa,
              softWrap: true,
              style: typography.cardTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: spacing.xs),
            _buildClaroTipoBadge(context, empresa),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    empresa.empresa,
                    softWrap: true,
                    style:
                        typography.cardTitle.copyWith(color: colors.textPrimary),
                  ),
                ),
                SizedBox(width: spacing.sm),
                _buildClaroTipoBadge(context, empresa),
              ],
            ),
          SizedBox(height: spacing.xs),
          if (stackHeaderBadge) ...[
            Text(
              'Regional: $regionalLabel',
              softWrap: true,
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
            ),
            SizedBox(height: spacing.xxs),
            Text(
              'Divisão: $divisaoLabel',
              softWrap: true,
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
            ),
          ] else
            Text(
              'Regional: $regionalLabel  •  Divisão: $divisaoLabel',
              softWrap: true,
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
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
                  onPressed: () => onEdit(empresa),
                ),
                TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: () => onDuplicate(empresa),
                ),
                TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir',
                  variant: TFIconButtonVariant.danger,
                  onPressed: () => onDelete(empresa),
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
                title: 'Cadastro de Empresas',
                subtitle:
                    'Gerenciamento de empresas prestadoras e parceiras operacionais',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Nova Empresa',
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
                    tooltip: 'Recarregar empresas',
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
                      hint: 'Buscar empresas por nome, regional ou divisão...',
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
                        label: 'Tipo',
                        selectedValues: selectedTipos,
                        options: availableTipos,
                        isCompact: true,
                        onChanged: onTiposChanged,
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
                        message: 'Carregando empresas cadastradas...',
                      )
                    : filteredEmpresas.isEmpty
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
    final double tipoColumnWidth = !isClaro
        ? 120.0
        : (useCompactTable ? 158.0 : (textScale > 1.1 ? 158.0 : 128.0));
    final double actionsColumnWidth = useCompactTable ? 140.0 : 160.0;

    Widget buildHeaderLabel(String text) {
      if (!isClaro) {
        return Text(text);
      }
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<Empresa>(
      items: filteredEmpresas,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<Empresa>(
          id: 'empresa',
          label: buildHeaderLabel('Empresa'),
          cellBuilder: (context, empresa) => Text(
            empresa.empresa,
            softWrap: isClaro ? true : null,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Empresa>(
          id: 'regional',
          label: buildHeaderLabel('Regional'),
          width: useCompactTable ? 138.0 : null,
          cellBuilder: (context, empresa) => Text(
            empresa.regional.isNotEmpty ? empresa.regional : '-',
            softWrap: isClaro ? true : null,
            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Empresa>(
          id: 'divisao',
          label: buildHeaderLabel('Divisão'),
          width: useCompactTable ? 134.0 : null,
          cellBuilder: (context, empresa) => Text(
            empresa.divisao.isNotEmpty ? empresa.divisao : '-',
            softWrap: isClaro ? true : null,
            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Empresa>(
          id: 'tipo',
          label: buildHeaderLabel('Tipo'),
          width: tipoColumnWidth,
          cellBuilder: (context, empresa) => isClaro
              ? _buildClaroTipoBadge(context, empresa)
              : TFStatusBadge(
                  label: empresa.tipo == 'PROPRIA' ? 'Própria' : 'Terceira',
                  severity: empresa.tipo == 'PROPRIA'
                      ? TFStatusSeverity.info
                      : TFStatusSeverity.warning,
                  compact: true,
                ),
        ),
        TFDataColumn<Empresa>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: actionsColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, empresa) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar empresa',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(empresa),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar empresa',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicate(empresa),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir empresa',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDelete(empresa),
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
      itemCount: filteredEmpresas.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final empresa = filteredEmpresas[index];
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
                      empresa.empresa,
                      style: typography.cardTitle
                          .copyWith(color: colors.textPrimary),
                    ),
                  ),
                  TFStatusBadge(
                    label: empresa.tipo == 'PROPRIA' ? 'Própria' : 'Terceira',
                    severity: empresa.tipo == 'PROPRIA'
                        ? TFStatusSeverity.info
                        : TFStatusSeverity.warning,
                    compact: true,
                  ),
                ],
              ),
              SizedBox(height: spacing.xs),
              Text(
                'Regional: ${empresa.regional.isNotEmpty ? empresa.regional : "-"}  •  Divisão: ${empresa.divisao.isNotEmpty ? empresa.divisao : "-"}',
                style:
                    typography.bodySmall.copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: spacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TFButton(
                    label: 'Editar',
                    leadingIcon: TFIcons.edit,
                    variant: TFButtonVariant.secondary,
                    onPressed: () => onEdit(empresa),
                  ),
                  SizedBox(width: spacing.xs),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(empresa),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(empresa),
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
