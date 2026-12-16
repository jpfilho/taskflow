import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/centro_trabalho.dart';
import '../services/centro_trabalho_service.dart';
import 'centro_trabalho_form_dialog.dart';

class CentroTrabalhoListView extends StatefulWidget {
  const CentroTrabalhoListView({super.key});

  @override
  State<CentroTrabalhoListView> createState() => _CentroTrabalhoListViewState();
}

class _CentroTrabalhoListViewState extends State<CentroTrabalhoListView> {
  CentroTrabalhoService? _centroTrabalhoServiceInstance;
  CentroTrabalhoService get _centroTrabalhoService =>
      _centroTrabalhoServiceInstance ??= CentroTrabalhoService();
  List<CentroTrabalho> _centrosTrabalho = [];
  List<CentroTrabalho> _filteredCentrosTrabalho = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  bool _isTableView = false; // false = lista (cards), true = tabela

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
      _filteredCentrosTrabalho = _applyFilter(_centrosTrabalho);
    });
  }

  List<String> _getUniqueRegionais() =>
      CentroTrabalhoListViewPresentation.uniqueRegionais(_centrosTrabalho);

  List<String> _getUniqueDivisoes() =>
      CentroTrabalhoListViewPresentation.uniqueDivisoes(_centrosTrabalho);

  List<String> _getUniqueSegmentos() =>
      CentroTrabalhoListViewPresentation.uniqueSegmentos(_centrosTrabalho);

  List<CentroTrabalho> _applyFilter(List<CentroTrabalho> list) {
    return CentroTrabalhoListViewPresentation.applyFilter(
      source: list,
      rawQuery: _searchController.text,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadCentrosTrabalho();
    _searchController.addListener(_onSearchChanged);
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
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCentrosTrabalho() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
    });

    try {
      final centrosTrabalho = await _centroTrabalhoService.getAllCentrosTrabalho();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _centrosTrabalho = centrosTrabalho;
        _filteredCentrosTrabalho = _applyFilter(centrosTrabalho);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar centros de trabalho: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                const Text('Não foi possível carregar os centros de trabalho.'),
            backgroundColor: colors.danger,
          ),
        );
      });
    }
  }

  void _onSearchChanged() {
    setState(() {
      _filteredCentrosTrabalho = _applyFilter(_centrosTrabalho);
    });
  }

  Future<void> _createCentroTrabalho() async {
    final result = await showDialog<CentroTrabalho>(
      context: context,
      builder: (context) => const CentroTrabalhoFormDialog(),
    );

    if (result != null) {
      final created = await _centroTrabalhoService.createCentroTrabalho(result);
      if (created.id.isNotEmpty) {
        await _loadCentrosTrabalho();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Centro de Trabalho criado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao criar centro de trabalho'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateCentroTrabalho(CentroTrabalho centroTrabalho) async {
    final duplicated = centroTrabalho.copyWith(
      id: '',
      centroTrabalho: '${centroTrabalho.centroTrabalho} (Cópia)',
    );

    final result = await showDialog<CentroTrabalho>(
      context: context,
      builder: (context) => CentroTrabalhoFormDialog(centroTrabalho: duplicated),
    );

    if (result != null) {
      final created = await _centroTrabalhoService.createCentroTrabalho(result);
      if (created.id.isNotEmpty) {
        await _loadCentrosTrabalho();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Centro de Trabalho duplicado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao duplicar centro de trabalho'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _editCentroTrabalho(CentroTrabalho centroTrabalho) async {
    final result = await showDialog<CentroTrabalho>(
      context: context,
      builder: (context) => CentroTrabalhoFormDialog(centroTrabalho: centroTrabalho),
    );

    if (result != null) {
      final updated = await _centroTrabalhoService.updateCentroTrabalho(result);
      if (updated.id.isNotEmpty) {
        await _loadCentrosTrabalho();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Centro de Trabalho atualizado com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao atualizar centro de trabalho'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteCentroTrabalho(CentroTrabalho centroTrabalho) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message: 'Deseja realmente excluir o centro de trabalho "${centroTrabalho.centroTrabalho}"?\n\n'
          'Vínculos: ${_getVinculosDescricao(centroTrabalho)}',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted =
            await _centroTrabalhoService.deleteCentroTrabalho(centroTrabalho.id);
        if (!mounted) return;
        if (deleted) {
          await _loadCentrosTrabalho();
          if (mounted) {
            final colors = context.tfColors;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Centro de Trabalho excluído com sucesso!'),
                backgroundColor: colors.success,
              ),
            );
          }
        } else {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir centro de trabalho'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir centro de trabalho: $e');
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir centro de trabalho'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } finally {
        _mutacaoEmAndamento = false;
      }
    }
  }

  String _getVinculosDescricao(CentroTrabalho centroTrabalho) =>
      CentroTrabalhoListViewPresentation.vinculosDescricao(centroTrabalho);

  @override
  Widget build(BuildContext context) {
    return CentroTrabalhoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyCentrosTrabalho: _centrosTrabalho.isNotEmpty,
      filteredCentrosTrabalho: _filteredCentrosTrabalho,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais: _getUniqueRegionais(),
      availableDivisoes: _getUniqueDivisoes(),
      availableSegmentos: _getUniqueSegmentos(),
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createCentroTrabalho,
      onRefresh: _loadCentrosTrabalho,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _filteredCentrosTrabalho = _applyFilter(_centrosTrabalho);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredCentrosTrabalho = _applyFilter(_centrosTrabalho);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _filteredCentrosTrabalho = _applyFilter(_centrosTrabalho);
        });
      },
      onEdit: _editCentroTrabalho,
      onDuplicate: _duplicateCentroTrabalho,
      onDelete: _deleteCentroTrabalho,
    );
  }
}

/// Composição visual pura da lista de centros de trabalho.
///
/// Reutilizada por [CentroTrabalhoListView] sem acoplar estado de serviço,
/// permitindo validar layout responsivo e escalas de texto no Tema Claro
/// preservando integralmente a apresentação anterior nos temas Escuro e AXIA.
class CentroTrabalhoListViewPresentation extends StatelessWidget {
  final TextEditingController searchController;
  final bool isLoading;
  final bool isTableView;
  final bool hasAnyCentrosTrabalho;
  final List<CentroTrabalho> filteredCentrosTrabalho;
  final bool hasActiveFilters;
  final Set<String> selectedRegionais;
  final Set<String> selectedDivisoes;
  final Set<String> selectedSegmentos;
  final List<String> availableRegionais;
  final List<String> availableDivisoes;
  final List<String> availableSegmentos;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onRefresh;
  final VoidCallback onToggleView;
  final VoidCallback onClearAllFilters;
  final VoidCallback onClearSearch;
  final ValueChanged<Set<String>> onRegionaisChanged;
  final ValueChanged<Set<String>> onDivisoesChanged;
  final ValueChanged<Set<String>> onSegmentosChanged;
  final ValueChanged<CentroTrabalho> onEdit;
  final ValueChanged<CentroTrabalho> onDuplicate;
  final ValueChanged<CentroTrabalho> onDelete;

  const CentroTrabalhoListViewPresentation({
    super.key,
    required this.searchController,
    required this.isLoading,
    required this.isTableView,
    required this.hasAnyCentrosTrabalho,
    required this.filteredCentrosTrabalho,
    required this.hasActiveFilters,
    required this.selectedRegionais,
    required this.selectedDivisoes,
    required this.selectedSegmentos,
    required this.availableRegionais,
    required this.availableDivisoes,
    required this.availableSegmentos,
    required this.onBack,
    required this.onCreate,
    required this.onRefresh,
    required this.onToggleView,
    required this.onClearAllFilters,
    required this.onClearSearch,
    required this.onRegionaisChanged,
    required this.onDivisoesChanged,
    required this.onSegmentosChanged,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  static List<String> uniqueRegionais(List<CentroTrabalho> centros) {
    return centros
        .map((c) => c.regional?.trim() ?? '')
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  static List<String> uniqueDivisoes(List<CentroTrabalho> centros) {
    return centros
        .map((c) => c.divisao?.trim() ?? '')
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  static List<String> uniqueSegmentos(List<CentroTrabalho> centros) {
    return centros
        .map((c) => c.segmento?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  static List<CentroTrabalho> applyFilter({
    required List<CentroTrabalho> source,
    required String rawQuery,
    Set<String> selectedRegionais = const {},
    Set<String> selectedDivisoes = const {},
    Set<String> selectedSegmentos = const {},
  }) {
    final query = rawQuery.trim().toLowerCase();

    return source.where((c) {
      final regStr = c.regional?.trim() ?? '';
      final divStr = c.divisao?.trim() ?? '';
      final segStr = c.segmento?.trim() ?? '';

      // Filtros multiescolha
      if (selectedRegionais.isNotEmpty && !selectedRegionais.contains(regStr)) {
        return false;
      }
      if (selectedDivisoes.isNotEmpty && !selectedDivisoes.contains(divStr)) {
        return false;
      }
      if (selectedSegmentos.isNotEmpty && !selectedSegmentos.contains(segStr)) {
        return false;
      }

      // Busca geral por texto
      if (query.isNotEmpty) {
        final matchCt = c.centroTrabalho.toLowerCase().contains(query);
        final matchDesc = c.descricao?.toLowerCase().contains(query) ?? false;
        final matchGpm = c.gpm?.toString().toLowerCase().contains(query) ?? false;
        final matchReg = regStr.toLowerCase().contains(query);
        final matchDiv = divStr.toLowerCase().contains(query);
        final matchSeg = segStr.toLowerCase().contains(query);
        if (!matchCt && !matchDesc && !matchGpm && !matchReg && !matchDiv && !matchSeg) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  static String vinculosDescricao(CentroTrabalho centroTrabalho) {
    final partes = <String>[];
    if (centroTrabalho.regional != null && centroTrabalho.regional!.isNotEmpty) {
      partes.add('Regional: ${centroTrabalho.regional}');
    }
    if (centroTrabalho.divisao != null && centroTrabalho.divisao!.isNotEmpty) {
      partes.add('Divisão: ${centroTrabalho.divisao}');
    }
    if (centroTrabalho.segmento != null && centroTrabalho.segmento!.isNotEmpty) {
      partes.add('Segmento: ${centroTrabalho.segmento}');
    }
    return partes.isEmpty ? 'Nenhum' : partes.join(', ');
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
            final pagePadding = isMobile ? spacing.sm : spacing.lg;
            final availableWidth = math.max(0.0, maxWidth - (pagePadding * 2));
            final isTightWidth = availableWidth < 400;
            final useScrollablePage = maxWidth < TFBreakpoints.md ||
                maxHeight < 700 ||
                textScale >= 1.35;

            final header = _buildClaroHeader(
              context,
              maxWidth: maxWidth,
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
                          message: 'Carregando centros de trabalho...',
                        ),
                      ),
                    )
                  else if (filteredCentrosTrabalho.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroEmptyState(context),
                      ),
                    )
                  else if (isTableView)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroTableView(
                          context,
                          textScale: textScale,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverList.separated(
                        itemCount: filteredCentrosTrabalho.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredCentrosTrabalho[index],
                          availableWidth: availableWidth,
                          isTightWidth: isTightWidth,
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
                  SizedBox(height: spacing.md),
                  searchSection,
                  SizedBox(height: spacing.sm),
                  filtersSection,
                  SizedBox(height: spacing.md),
                  Expanded(
                    child: isLoading
                        ? const Center(
                            child: TFLoading(
                              mode: TFLoadingMode.section,
                              message: 'Carregando centros de trabalho...',
                            ),
                          )
                        : filteredCentrosTrabalho.isEmpty
                            ? Center(child: _buildClaroEmptyState(context))
                            : isTableView
                                ? _buildClaroTableView(
                                    context,
                                    textScale: textScale,
                                  )
                                : _buildClaroCardList(
                                    context,
                                    availableWidth: availableWidth,
                                    isTightWidth: isTightWidth,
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
    required double maxWidth,
    required double availableWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final useStackedHeader = maxWidth < TFBreakpoints.md || textScale > 1.35;

    final refreshButton = TFButton(
      label: 'Atualizar',
      leadingIcon: TFIcons.refresh,
      variant: TFButtonVariant.secondary,
      allowMultiline: true,
      onPressed: onRefresh,
    );
    final createButton = TFButton(
      label: 'Novo Centro de Trabalho',
      leadingIcon: TFIcons.add,
      variant: TFButtonVariant.primary,
      allowMultiline: true,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Cadastro de Centros de Trabalho',
        subtitle:
            'Gestão de bases operacionais, regionais e divisões vinculadas',
        onBack: onBack,
        primaryAction: createButton,
        secondaryActions: [refreshButton],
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
                      'Cadastro de Centros de Trabalho',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Gestão de bases operacionais, regionais e divisões vinculadas',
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
              refreshButton,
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
      hint: 'Buscar por centro de trabalho ou descrição...',
      prefixIcon: Icon(TFIcons.search, size: 18, color: colors.textSecondary),
    );

    final viewToggleButton = SizedBox(
      width: 40,
      height: 40,
      child: TFIconButton(
        icon: isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
        tooltip: isTableView ? 'Visualizar em Cards' : 'Visualizar em Tabela',
        variant: TFIconButtonVariant.subtle,
        onPressed: onToggleView,
      ),
    );

    if (stackClearAction) {
      final searchRow = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: searchField),
          SizedBox(width: spacing.sm),
          viewToggleButton,
        ],
      );

      if (!hasActiveFilters) {
        return searchRow;
      }

      final clearFullWidth = availableWidth < 400;
      final clearButton = TFButton(
        label: 'Limpar Filtros',
        variant: TFButtonVariant.secondary,
        leadingIcon: Icons.filter_alt_off,
        allowMultiline: true,
        fullWidth: clearFullWidth,
        onPressed: onClearAllFilters,
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          searchRow,
          SizedBox(height: spacing.xs),
          if (clearFullWidth)
            clearButton
          else
            Align(
              alignment: Alignment.centerLeft,
              child: clearButton,
            ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: searchField),
        if (hasActiveFilters) ...[
          SizedBox(width: spacing.sm),
          TFButton(
            label: 'Limpar Filtros',
            variant: TFButtonVariant.secondary,
            leadingIcon: Icons.filter_alt_off,
            allowMultiline: true,
            onPressed: onClearAllFilters,
          ),
        ],
        SizedBox(width: spacing.sm),
        viewToggleButton,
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
        (148.0 * textScale.clamp(1.0, 2.0)).clamp(150.0, 260.0);
    final canPlaceThree =
        availableWidth >= (minFieldWidth * 3) + (spacing.sm * 2);
    final canPlaceTwo = availableWidth >= (minFieldWidth * 2) + spacing.sm;

    final double fieldWidth;
    if (availableWidth >= TFBreakpoints.md && textScale <= 1.2) {
      fieldWidth = 220.0;
    } else if (canPlaceThree) {
      fieldWidth = math
          .min(280.0, (availableWidth - (spacing.sm * 2)) / 3)
          .floorToDouble();
    } else if (canPlaceTwo) {
      fieldWidth = math
          .min(360.0, (availableWidth - spacing.sm) / 2)
          .floorToDouble();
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
            label: 'Segmento',
            selectedValues: selectedSegmentos,
            options: availableSegmentos,
            isCompact: true,
            onChanged: onSegmentosChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildClaroEmptyState(BuildContext context) {
    return TFEmptyState(
      icon: Icons.place_outlined,
      title: !hasAnyCentrosTrabalho
          ? 'Nenhum centro de trabalho cadastrado'
          : 'Nenhum centro de trabalho encontrado',
      description: !hasAnyCentrosTrabalho
          ? 'Comece cadastrando a primeira base operacional da empresa.'
          : 'Nenhum registro corresponde aos filtros pesquisados.',
      action: !hasAnyCentrosTrabalho
          ? TFButton(
              label: 'Cadastrar Primeiro Centro',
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

  Widget _buildClaroCardList(
    BuildContext context, {
    required double availableWidth,
    required bool isTightWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: filteredCentrosTrabalho.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredCentrosTrabalho[index],
        availableWidth: availableWidth,
        isTightWidth: isTightWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    CentroTrabalho centro, {
    required double availableWidth,
    required bool isTightWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final stackActions = availableWidth < 560 || textScale >= 1.4;

    final hasDescricao =
        centro.descricao != null && centro.descricao!.isNotEmpty;
    final hasRegional = centro.regional != null && centro.regional!.isNotEmpty;
    final hasDivisao = centro.divisao != null && centro.divisao!.isNotEmpty;
    final hasSegmento = centro.segmento != null && centro.segmento!.isNotEmpty;
    final hasAnyChip =
        centro.gpm != null || hasRegional || hasDivisao || hasSegmento;

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          centro.centroTrabalho,
          softWrap: true,
          style: typography.cardTitle.copyWith(color: colors.textPrimary),
        ),
        if (hasDescricao) ...[
          SizedBox(height: spacing.xxs),
          Text(
            centro.descricao!,
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ],
        if (hasAnyChip) ...[
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            children: [
              if (centro.gpm != null)
                _buildClaroInfoChip(
                  context,
                  Icons.numbers_rounded,
                  'GPM ${centro.gpm}',
                ),
              if (hasRegional)
                _buildClaroInfoChip(
                  context,
                  Icons.business_outlined,
                  centro.regional!,
                ),
              if (hasDivisao)
                _buildClaroInfoChip(
                  context,
                  Icons.domain_outlined,
                  centro.divisao!,
                ),
              if (hasSegmento)
                _buildClaroInfoChip(
                  context,
                  Icons.apartment_outlined,
                  centro.segmento!,
                ),
            ],
          ),
        ],
      ],
    );

    final actionsWrap = Wrap(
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
            tooltip: 'Editar "${centro.centroTrabalho}"',
            variant: TFIconButtonVariant.standard,
            onPressed: () => onEdit(centro),
          ),
        ),
        SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: Icons.copy_rounded,
            tooltip: 'Duplicar "${centro.centroTrabalho}"',
            variant: TFIconButtonVariant.subtle,
            onPressed: () => onDuplicate(centro),
          ),
        ),
        SizedBox(
          width: 40,
          height: 40,
          child: TFIconButton(
            icon: TFIcons.delete,
            tooltip: 'Excluir "${centro.centroTrabalho}"',
            variant: TFIconButtonVariant.danger,
            onPressed: () => onDelete(centro),
          ),
        ),
      ],
    );

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: stackActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                details,
                SizedBox(height: spacing.sm),
                actionsWrap,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: details),
                SizedBox(width: spacing.sm),
                actionsWrap,
              ],
            ),
    );
  }

  Widget _buildClaroInfoChip(
    BuildContext context,
    IconData icon,
    String label,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.xs + spacing.xxs,
        vertical: spacing.xxs + 1,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 12, color: colors.textSecondary),
          ),
          SizedBox(width: spacing.xs),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: typography.micro.copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroTableView(
    BuildContext context, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isZoomed = textScale > 1.25;

    Widget headerLabel(String title) {
      return Text(
        title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<CentroTrabalho>(
      items: filteredCentrosTrabalho,
      zebra: true,
      columns: [
        TFDataColumn<CentroTrabalho>(
          id: 'centroTrabalho',
          label: headerLabel('Centro de Trabalho'),
          width: isZoomed ? 230.0 : null,
          cellBuilder: (context, centro) => Text(
            centro.centroTrabalho,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'descricao',
          label: headerLabel('Descrição'),
          width: isZoomed ? 220.0 : null,
          cellBuilder: (context, centro) => Text(
            centro.descricao != null && centro.descricao!.isNotEmpty
                ? centro.descricao!
                : '-',
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'gpm',
          label: headerLabel('GPM'),
          width: isZoomed ? 104.0 : 90.0,
          numeric: true,
          cellBuilder: (context, centro) => Text(
            centro.gpm != null ? centro.gpm.toString() : '-',
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'regional',
          label: headerLabel('Regional'),
          width: isZoomed ? 160.0 : 130.0,
          cellBuilder: (context, centro) => Text(
            centro.regional != null && centro.regional!.isNotEmpty
                ? centro.regional!
                : '-',
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'divisao',
          label: headerLabel('Divisão'),
          width: isZoomed ? 160.0 : 140.0,
          cellBuilder: (context, centro) => Text(
            centro.divisao != null && centro.divisao!.isNotEmpty
                ? centro.divisao!
                : '-',
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'segmento',
          label: headerLabel('Segmento'),
          width: isZoomed ? 170.0 : 150.0,
          cellBuilder: (context, centro) => Text(
            centro.segmento != null && centro.segmento!.isNotEmpty
                ? centro.segmento!
                : '-',
            softWrap: true,
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'acoes',
          label: headerLabel('Ações'),
          width: 160.0,
          alignment: Alignment.centerRight,
          cellBuilder: (context, centro) => Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing.xxs,
            runSpacing: spacing.xxs,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: TFIcons.edit,
                  tooltip: 'Editar "${centro.centroTrabalho}"',
                  variant: TFIconButtonVariant.standard,
                  iconSize: 18,
                  onPressed: () => onEdit(centro),
                ),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: Icons.copy_rounded,
                  tooltip: 'Duplicar "${centro.centroTrabalho}"',
                  variant: TFIconButtonVariant.subtle,
                  iconSize: 18,
                  onPressed: () => onDuplicate(centro),
                ),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir "${centro.centroTrabalho}"',
                  variant: TFIconButtonVariant.danger,
                  iconSize: 18,
                  onPressed: () => onDelete(centro),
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
                title: 'Cadastro de Centros de Trabalho',
                subtitle: 'Gestão de bases operacionais, regionais e divisões vinculadas',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Centro de Trabalho',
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

              // 2. Barra de Busca e Alternância
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: searchController,
                      hint: 'Buscar por centro de trabalho ou descrição...',
                      prefixIcon: const Icon(TFIcons.search),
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
                  SizedBox(width: spacing.sm),
                  TFIconButton(
                    icon: isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
                    tooltip: isTableView ? 'Visualizar em Cards' : 'Visualizar em Tabela',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onToggleView,
                  ),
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

              SizedBox(height: spacing.md),

              // 3. Conteúdo Principal
              Expanded(
                child: isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando centros de trabalho...',
                        ),
                      )
                    : filteredCentrosTrabalho.isEmpty
                        ? Center(
                            child: TFEmptyState(
                              icon: Icons.place_outlined,
                              title: !hasAnyCentrosTrabalho
                                  ? 'Nenhum centro de trabalho cadastrado'
                                  : 'Nenhum centro de trabalho encontrado',
                              description: !hasAnyCentrosTrabalho
                                  ? 'Comece cadastrando a primeira base operacional da empresa.'
                                  : 'Nenhum registro corresponde aos filtros pesquisados.',
                              action: !hasAnyCentrosTrabalho
                                  ? TFButton(
                                      label: 'Cadastrar Primeiro Centro',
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
      itemCount: filteredCentrosTrabalho.length,
      itemBuilder: (context, index) {
        final centro = filteredCentrosTrabalho[index];
        return Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: TFCard(
            variant: TFCardVariant.defaultCard,
            padding: EdgeInsets.symmetric(horizontal: spacing.base, vertical: spacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        centro.centroTrabalho,
                        style: typography.cardTitle.copyWith(color: colors.textPrimary),
                      ),
                      if (centro.descricao != null && centro.descricao!.isNotEmpty) ...[
                        SizedBox(height: spacing.xxs),
                        Text(
                          centro.descricao!,
                          style: typography.bodySmall.copyWith(color: colors.textSecondary),
                        ),
                      ],
                      SizedBox(height: spacing.xs),
                      Wrap(
                        spacing: spacing.sm,
                        runSpacing: spacing.xxs,
                        children: [
                          if (centro.gpm != null)
                            _buildLegacyInfoChip(context, Icons.numbers_rounded, 'GPM ${centro.gpm}'),
                          if (centro.regional != null && centro.regional!.isNotEmpty)
                            _buildLegacyInfoChip(context, Icons.business_outlined, centro.regional!),
                          if (centro.divisao != null && centro.divisao!.isNotEmpty)
                            _buildLegacyInfoChip(context, Icons.domain_outlined, centro.divisao!),
                          if (centro.segmento != null && centro.segmento!.isNotEmpty)
                            _buildLegacyInfoChip(context, Icons.apartment_outlined, centro.segmento!),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar "${centro.centroTrabalho}"',
                      variant: TFIconButtonVariant.standard,
                      onPressed: () => onEdit(centro),
                    ),
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar "${centro.centroTrabalho}"',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => onDuplicate(centro),
                    ),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir "${centro.centroTrabalho}"',
                      variant: TFIconButtonVariant.danger,
                      onPressed: () => onDelete(centro),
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

  Widget _buildLegacyInfoChip(BuildContext context, IconData icon, String label) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: colors.textSecondary),
          SizedBox(width: spacing.xxs),
          Text(
            label,
            style: typography.micro.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyTableView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<CentroTrabalho>(
      items: filteredCentrosTrabalho,
      zebra: true,
      columns: [
        TFDataColumn<CentroTrabalho>.text(
          id: 'centroTrabalho',
          title: 'Centro de Trabalho',
          cellBuilder: (context, centro) => Text(
            centro.centroTrabalho,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<CentroTrabalho>.text(
          id: 'descricao',
          title: 'Descrição',
          cellBuilder: (context, centro) => Text(
            centro.descricao != null && centro.descricao!.isNotEmpty
                ? centro.descricao!
                : '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>.text(
          id: 'gpm',
          title: 'GPM',
          width: 90,
          numeric: true,
          cellBuilder: (context, centro) => Text(
            centro.gpm != null ? centro.gpm.toString() : '-',
            style: typography.bodySmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<CentroTrabalho>.text(
          id: 'regional',
          title: 'Regional',
          width: 130,
          cellBuilder: (context, centro) => Text(
            centro.regional != null && centro.regional!.isNotEmpty ? centro.regional! : '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>.text(
          id: 'divisao',
          title: 'Divisão',
          width: 140,
          cellBuilder: (context, centro) => Text(
            centro.divisao != null && centro.divisao!.isNotEmpty ? centro.divisao! : '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>.text(
          id: 'segmento',
          title: 'Segmento',
          width: 150,
          cellBuilder: (context, centro) => Text(
            centro.segmento != null && centro.segmento!.isNotEmpty ? centro.segmento! : '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<CentroTrabalho>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, centro) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar "${centro.centroTrabalho}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: () => onEdit(centro),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar "${centro.centroTrabalho}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed: () => onDuplicate(centro),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir "${centro.centroTrabalho}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: () => onDelete(centro),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
