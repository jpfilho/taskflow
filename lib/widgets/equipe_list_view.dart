import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/equipe.dart';
import '../services/auth_service_simples.dart';
import '../services/equipe_service.dart';
import '../services/performance_monitor.dart';
import 'equipe_form_dialog.dart';

class EquipeListView extends StatefulWidget {
  const EquipeListView({super.key});

  @override
  State<EquipeListView> createState() => _EquipeListViewState();
}

class _EquipeListViewState extends State<EquipeListView> {
  EquipeService? _equipeServiceInstance;
  EquipeService get _equipeService =>
      _equipeServiceInstance ??= EquipeService();
  List<Equipe> _equipes = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;

  @override
  void initState() {
    super.initState();
    _loadEquipes();
  }

  Future<void> _loadEquipes() async {
    final seq = ++_loadSeq;
    PerformanceMonitor.start('EquipeListView._loadEquipes');
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = AuthServiceSimples().currentUser;
      final List<Equipe> equipes;

      if (currentUser != null &&
          !currentUser.isRoot &&
          (currentUser.regionalIds.isNotEmpty ||
              currentUser.divisaoIds.isNotEmpty ||
              currentUser.segmentoIds.isNotEmpty)) {
        equipes = await _equipeService.getEquipesPorPerfilUsuario(
          regionalIds: currentUser.regionalIds,
          divisaoIds: currentUser.divisaoIds,
          segmentoIds: currentUser.segmentoIds,
          includeInativas: true,
        );
      } else {
        equipes = await _equipeService.getAllEquipes();
      }

      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _equipes = equipes;
        _isLoading = false;
      });
      PerformanceMonitor.stop('EquipeListView._loadEquipes');
    } catch (e) {
      PerformanceMonitor.stop('EquipeListView._loadEquipes');
      debugPrint('Erro ao carregar equipes: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível carregar as equipes.'),
            backgroundColor: colors.danger,
          ),
        );
      });
    }
  }

  Future<void> _createEquipe() async {
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => const EquipeFormDialog(),
    );

    if (result != null) {
      final created = await _equipeService.createEquipe(result);
      if (created != null) {
        await _loadEquipes();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Equipe criada com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao criar equipe.'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateEquipe(Equipe equipe) async {
    final equipeAtualizada = await _equipeService.getEquipeById(equipe.id);
    if (equipeAtualizada == null) {
      if (mounted) {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Erro ao carregar dados da equipe'),
            backgroundColor: colors.danger,
          ),
        );
      }
      return;
    }

    final duplicated = equipeAtualizada.copyWith(
      id: '',
      nome: '${equipeAtualizada.nome} (Cópia)',
      executores: [],
    );

    if (!mounted) return;
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => EquipeFormDialog(equipe: duplicated),
    );

    if (result != null) {
      final created = await _equipeService.createEquipe(result);
      if (created != null) {
        await _loadEquipes();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Equipe duplicada com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao duplicar equipe'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _editEquipe(Equipe equipe) async {
    final equipeAtualizada = await _equipeService.getEquipeById(equipe.id);
    if (equipeAtualizada == null) {
      if (mounted) {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Erro ao carregar dados da equipe'),
            backgroundColor: colors.danger,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => EquipeFormDialog(equipe: equipeAtualizada),
    );

    if (result != null) {
      final updated = await _equipeService.updateEquipe(equipe.id, result);
      if (updated != null) {
        await _loadEquipes();
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Equipe atualizada com sucesso!'),
              backgroundColor: colors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao atualizar equipe.'),
              backgroundColor: colors.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteEquipe(Equipe equipe) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message:
          'Deseja realmente excluir a equipe "${equipe.nome}"?\nEsta ação não poderá ser desfeita.',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted = await _equipeService.deleteEquipe(equipe.id);
        if (!mounted) return;
        if (deleted) {
          await _loadEquipes();
          if (mounted) {
            final colors = context.tfColors;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Equipe excluída com sucesso!'),
                backgroundColor: colors.success,
              ),
            );
          }
        } else {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir equipe.'),
              backgroundColor: colors.danger,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir equipe: $e');
        if (mounted) {
          final colors = context.tfColors;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir equipe.'),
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
    return EquipeListContent(
      equipes: _equipes,
      isLoading: _isLoading,
      onBack: () => Navigator.of(context).maybePop(),
      onRefresh: _loadEquipes,
      onCreate: _createEquipe,
      onDuplicate: _duplicateEquipe,
      onEdit: _editEquipe,
      onDelete: _deleteEquipe,
    );
  }
}

/// Composição pura de apresentação da lista de equipes.
///
/// Reaproveitada diretamente por [EquipeListView], concentrando busca,
/// filtros multiescolha, alternância entre tabela e cartões e ações
/// delegadas sem dependência direta de serviços ou autenticação.
class EquipeListContent extends StatefulWidget {
  final List<Equipe> equipes;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onRefresh;
  final VoidCallback? onCreate;
  final ValueChanged<Equipe>? onDuplicate;
  final ValueChanged<Equipe>? onEdit;
  final ValueChanged<Equipe>? onDelete;

  const EquipeListContent({
    super.key,
    required this.equipes,
    this.isLoading = false,
    this.onBack,
    this.onRefresh,
    this.onCreate,
    this.onDuplicate,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<EquipeListContent> createState() => _EquipeListContentState();
}

class _EquipeListContentState extends State<EquipeListContent> {
  List<Equipe> _filteredEquipes = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isTableView = true;
  Timer? _searchDebounce;

  // Filtros multiescolha por coluna
  Set<String> _selectedTipos = {};
  Set<String> _selectedRegionais = {};
  Set<String> _selectedDivisoes = {};
  Set<String> _selectedSegmentos = {};

  bool get _hasColumnFilters =>
      _selectedTipos.isNotEmpty ||
      _selectedRegionais.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedSegmentos.isNotEmpty;

  bool get _hasActiveFilters =>
      _hasColumnFilters || _searchController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _filteredEquipes = _applyFilter(widget.equipes);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant EquipeListContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.equipes != widget.equipes ||
        oldWidget.isLoading != widget.isLoading) {
      _filteredEquipes = _applyFilter(widget.equipes);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _clearAllFilters() {
    setState(() {
      _selectedTipos.clear();
      _selectedRegionais.clear();
      _selectedDivisoes.clear();
      _selectedSegmentos.clear();
      _searchController.clear();
      _searchDebounce?.cancel();
      _filteredEquipes = _applyFilter(widget.equipes);
    });
  }

  List<String> _getUniqueTipos() {
    return widget.equipes
        .map((e) => _getTipoLabel(e.tipo))
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueRegionais() {
    return widget.equipes
        .map((e) => e.regional?.trim() ?? '')
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueDivisoes() {
    return widget.equipes
        .map((e) => e.divisao?.trim() ?? '')
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueSegmentos() {
    return widget.equipes
        .map((e) => e.segmento?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<Equipe> _applyFilter(List<Equipe> list) {
    final query = _searchController.text.trim().toLowerCase();

    return list.where((e) {
      final tipoLabel = _getTipoLabel(e.tipo);
      final regionalStr = e.regional?.trim() ?? '';
      final divisaoStr = e.divisao?.trim() ?? '';
      final segmentoStr = e.segmento?.trim() ?? '';

      // Filtros multiescolha
      if (_selectedTipos.isNotEmpty && !_selectedTipos.contains(tipoLabel)) {
        return false;
      }
      if (_selectedRegionais.isNotEmpty &&
          !_selectedRegionais.contains(regionalStr)) {
        return false;
      }
      if (_selectedDivisoes.isNotEmpty &&
          !_selectedDivisoes.contains(divisaoStr)) {
        return false;
      }
      if (_selectedSegmentos.isNotEmpty &&
          !_selectedSegmentos.contains(segmentoStr)) {
        return false;
      }

      // Busca geral por texto
      if (query.isNotEmpty) {
        final matchNome = e.nome.toLowerCase().contains(query);
        final matchDesc = e.descricao?.toLowerCase().contains(query) ?? false;
        final matchExec = e.executores.any(
          (ex) => ex.executorNome.toLowerCase().contains(query),
        );
        final matchReg = regionalStr.toLowerCase().contains(query);
        final matchDiv = divisaoStr.toLowerCase().contains(query);
        final matchSeg = segmentoStr.toLowerCase().contains(query);
        if (!matchNome &&
            !matchDesc &&
            !matchExec &&
            !matchReg &&
            !matchDiv &&
            !matchSeg) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  void _onSearchChanged() {
    if (_searchDebounce?.isActive ?? false) _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _filteredEquipes = _applyFilter(widget.equipes);
        });
      }
    });
  }

  String _getTipoLabel(String tipo) {
    return tipo == 'FIXA' ? 'Fixa' : 'Flexível';
  }

  String _getPapelLabel(String papel) {
    switch (papel) {
      case 'FISCAL':
        return 'Fiscal';
      case 'TST':
        return 'TST';
      case 'ENCARREGADO':
        return 'Encarregado';
      case 'EXECUTOR':
        return 'Executor';
      default:
        return papel;
    }
  }

  IconData _getPapelIcon(String papel) {
    switch (papel) {
      case 'FISCAL':
        return Icons.gavel_rounded;
      case 'TST':
        return Icons.health_and_safety_rounded;
      case 'ENCARREGADO':
        return Icons.badge_rounded;
      case 'EXECUTOR':
        return Icons.person_rounded;
      default:
        return Icons.person_outline_rounded;
    }
  }

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    final colors = context.tfColors;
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
    return iconWidth + textWidth + (spacing.base * 2) + 8.0;
  }

  Widget _buildFilterStrip(
    BuildContext context, {
    double? fieldWidth,
  }) {
    final spacing = context.tfSpacing;
    final effectiveWidth = fieldWidth ?? 170.0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          SizedBox(
            width: effectiveWidth,
            child: TFMultiSelectFilterField(
              label: 'Tipo de Equipe',
              selectedValues: _selectedTipos,
              options: _getUniqueTipos(),
              isCompact: true,
              onChanged: (values) {
                setState(() {
                  _selectedTipos = values;
                  _filteredEquipes = _applyFilter(widget.equipes);
                });
              },
            ),
          ),
          SizedBox(width: spacing.sm),
          SizedBox(
            width: effectiveWidth,
            child: TFMultiSelectFilterField(
              label: 'Regional',
              selectedValues: _selectedRegionais,
              options: _getUniqueRegionais(),
              isCompact: true,
              onChanged: (values) {
                setState(() {
                  _selectedRegionais = values;
                  _filteredEquipes = _applyFilter(widget.equipes);
                });
              },
            ),
          ),
          SizedBox(width: spacing.sm),
          SizedBox(
            width: effectiveWidth,
            child: TFMultiSelectFilterField(
              label: 'Divisão',
              selectedValues: _selectedDivisoes,
              options: _getUniqueDivisoes(),
              isCompact: true,
              onChanged: (values) {
                setState(() {
                  _selectedDivisoes = values;
                  _filteredEquipes = _applyFilter(widget.equipes);
                });
              },
            ),
          ),
          SizedBox(width: spacing.sm),
          SizedBox(
            width: effectiveWidth,
            child: TFMultiSelectFilterField(
              label: 'Segmento',
              selectedValues: _selectedSegmentos,
              options: _getUniqueSegmentos(),
              isCompact: true,
              onChanged: (values) {
                setState(() {
                  _selectedSegmentos = values;
                  _filteredEquipes = _applyFilter(widget.equipes);
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroHeader(BuildContext context, double availableWidth) {
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final atualizarWidth = _estimateButtonWidth(context, 'Atualizar');
    final novaEquipeWidth = _estimateButtonWidth(context, 'Nova Equipe');
    final actionsRowWidth = atualizarWidth + spacing.sm + novaEquipeWidth;

    final canUseInlineHeader = availableWidth >= TFBreakpoints.md &&
        textScale <= 1.15 &&
        (availableWidth - actionsRowWidth - spacing.base) >= 360.0;

    if (canUseInlineHeader) {
      return TFPageHeader(
        title: 'Cadastro de Equipes',
        subtitle:
            'Gestão de equipes fixas e flexíveis, executores e lideranças',
        onBack: widget.onBack,
        primaryAction: TFButton(
          label: 'Nova Equipe',
          leadingIcon: TFIcons.add,
          variant: TFButtonVariant.primary,
          onPressed: widget.onCreate,
        ),
        secondaryActions: [
          TFButton(
            label: 'Atualizar',
            leadingIcon: TFIcons.refresh,
            variant: TFButtonVariant.secondary,
            onPressed: widget.onRefresh,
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
          title: 'Cadastro de Equipes',
          subtitle:
              'Gestão de equipes fixas e flexíveis, executores e lideranças',
          onBack: widget.onBack,
        ),
        if (actionsFitSideBySide)
          Row(
            mainAxisAlignment: availableWidth >= TFBreakpoints.sm
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              TFButton(
                label: 'Atualizar',
                leadingIcon: TFIcons.refresh,
                variant: TFButtonVariant.secondary,
                onPressed: widget.onRefresh,
              ),
              SizedBox(width: spacing.sm),
              if (availableWidth < TFBreakpoints.sm)
                Expanded(
                  child: TFButton(
                    label: 'Nova Equipe',
                    leadingIcon: TFIcons.add,
                    variant: TFButtonVariant.primary,
                    onPressed: widget.onCreate,
                  ),
                )
              else
                TFButton(
                  label: 'Nova Equipe',
                  leadingIcon: TFIcons.add,
                  variant: TFButtonVariant.primary,
                  onPressed: widget.onCreate,
                ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TFButton(
                label: 'Nova Equipe',
                leadingIcon: TFIcons.add,
                variant: TFButtonVariant.primary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: widget.onCreate,
              ),
              SizedBox(height: spacing.sm),
              TFButton(
                label: 'Atualizar',
                leadingIcon: TFIcons.refresh,
                variant: TFButtonVariant.secondary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: widget.onRefresh,
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildClaroSearchBar(BuildContext context, double availableWidth) {
    final spacing = context.tfSpacing;
    final viewToggle = TFIconButton(
      icon: _isTableView ? Icons.view_list_rounded : Icons.table_chart_rounded,
      tooltip: _isTableView ? 'Visualizar em Cards' : 'Visualizar em Tabela',
      variant: TFIconButtonVariant.subtle,
      onPressed: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
    );

    final searchField = TFTextField(
      controller: _searchController,
      hint: 'Pesquisar equipes por nome, executor ou descrição...',
      prefixIcon: const Icon(TFIcons.search),
    );

    if (!_hasActiveFilters) {
      return Row(
        children: [
          Expanded(child: searchField),
          SizedBox(width: spacing.sm),
          viewToggle,
        ],
      );
    }

    final clearWidth = _estimateButtonWidth(context, 'Limpar Filtros');
    final fitsInlineClear =
        (availableWidth - clearWidth - 40.0 - (spacing.sm * 2)) >= 220.0;

    if (fitsInlineClear) {
      return Row(
        children: [
          Expanded(child: searchField),
          SizedBox(width: spacing.sm),
          TFButton(
            label: 'Limpar Filtros',
            variant: TFButtonVariant.secondary,
            leadingIcon: Icons.filter_alt_off,
            onPressed: _clearAllFilters,
          ),
          SizedBox(width: spacing.sm),
          viewToggle,
        ],
      );
    }

    final isCompactWidth = availableWidth < TFBreakpoints.sm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: searchField),
            SizedBox(width: spacing.sm),
            viewToggle,
          ],
        ),
        SizedBox(height: spacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: TFButton(
            label: 'Limpar Filtros',
            variant: TFButtonVariant.secondary,
            leadingIcon: Icons.filter_alt_off,
            fullWidth: isCompactWidth,
            allowMultiline: true,
            onPressed: _clearAllFilters,
          ),
        ),
      ],
    );
  }

  Widget _buildClaroEmptyState() {
    return TFEmptyState(
      icon: Icons.groups_outlined,
      title: widget.equipes.isEmpty
          ? 'Nenhuma equipe cadastrada'
          : 'Nenhuma equipe encontrada',
      description: widget.equipes.isEmpty
          ? 'Comece cadastrando a primeira equipe de campo da empresa.'
          : 'Não existem equipes compatíveis com os filtros atuais.',
      action: widget.equipes.isEmpty
          ? TFButton(
              label: 'Cadastrar Primeira Equipe',
              leadingIcon: TFIcons.add,
              variant: TFButtonVariant.primary,
              allowMultiline: true,
              onPressed: widget.onCreate,
            )
          : TFButton(
              label: _hasColumnFilters ? 'Limpar Filtros' : 'Limpar Busca',
              leadingIcon: TFIcons.clear,
              variant: TFButtonVariant.secondary,
              allowMultiline: true,
              onPressed: _clearAllFilters,
            ),
    );
  }

  Widget _buildClaroBody(BuildContext context) {
    final spacing = context.tfSpacing;
    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final pagePad = mediaSize.width < TFBreakpoints.xs ? spacing.md : spacing.lg;
    final useScrollablePage = mediaSize.width < TFBreakpoints.md ||
        mediaSize.height < 700.0 ||
        textScale > 1.25;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pagePad),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final filterFieldWidth = math.min(
            availableWidth,
            (170.0 * textScale.clamp(1.0, 1.5)).roundToDouble(),
          );

          final headerWidget = _buildClaroHeader(context, availableWidth);
          final searchWidget = _buildClaroSearchBar(context, availableWidth);
          final filtersWidget = _buildFilterStrip(
            context,
            fieldWidth: filterFieldWidth,
          );

          if (useScrollablePage) {
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: pagePad)),
                SliverToBoxAdapter(child: headerWidget),
                SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
                SliverToBoxAdapter(child: searchWidget),
                SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
                SliverToBoxAdapter(child: filtersWidget),
                SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
                if (widget.isLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: TFLoading(
                        mode: TFLoadingMode.section,
                        message: 'Carregando equipes...',
                      ),
                    ),
                  )
                else if (_filteredEquipes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: _buildClaroEmptyState()),
                  )
                else if (_isTableView)
                  SliverToBoxAdapter(
                    child: _buildClaroTableView(context, availableWidth),
                  )
                else
                  SliverList.builder(
                    itemCount: _filteredEquipes.length,
                    itemBuilder: (context, index) => _buildClaroCardItem(
                      _filteredEquipes[index],
                    ),
                  ),
                SliverToBoxAdapter(child: SizedBox(height: pagePad)),
              ],
            );
          }

          return Padding(
            padding: EdgeInsets.symmetric(vertical: pagePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerWidget,
                SizedBox(height: spacing.md),
                searchWidget,
                SizedBox(height: spacing.sm),
                filtersWidget,
                SizedBox(height: spacing.md),
                Expanded(
                  child: widget.isLoading
                      ? const Center(
                          child: TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando equipes...',
                          ),
                        )
                      : _filteredEquipes.isEmpty
                          ? Center(child: _buildClaroEmptyState())
                          : _isTableView
                              ? _buildClaroTableView(context, availableWidth)
                              : _buildClaroListView(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isDesktop = TFBreakpoints.isDesktop(context);

    if (_isLightTheme(context)) {
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: _buildClaroBody(context),
        ),
      );
    }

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
                title: 'Cadastro de Equipes',
                subtitle:
                    'Gestão de equipes fixas e flexíveis, executores e lideranças',
                onBack: widget.onBack,
                primaryAction: TFButton(
                  label: 'Nova Equipe',
                  leadingIcon: TFIcons.add,
                  variant: TFButtonVariant.primary,
                  onPressed: widget.onCreate,
                ),
                secondaryActions: [
                  TFButton(
                    label: 'Atualizar',
                    leadingIcon: TFIcons.refresh,
                    variant: TFButtonVariant.secondary,
                    onPressed: widget.onRefresh,
                  ),
                ],
              ),

              SizedBox(height: spacing.md),

              // 2. Barra de Busca e Alternância
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: _searchController,
                      hint:
                          'Pesquisar equipes por nome, executor ou descrição...',
                      prefixIcon: const Icon(TFIcons.search),
                    ),
                  ),
                  if (_hasActiveFilters) ...[
                    SizedBox(width: spacing.sm),
                    TFButton(
                      label: 'Limpar Filtros',
                      variant: TFButtonVariant.secondary,
                      leadingIcon: Icons.filter_alt_off,
                      onPressed: _clearAllFilters,
                    ),
                  ],
                  SizedBox(width: spacing.sm),
                  TFIconButton(
                    icon: _isTableView
                        ? Icons.view_list_rounded
                        : Icons.table_chart_rounded,
                    tooltip: _isTableView
                        ? 'Visualizar em Cards'
                        : 'Visualizar em Tabela',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () {
                      setState(() {
                        _isTableView = !_isTableView;
                      });
                    },
                  ),
                ],
              ),

              SizedBox(height: spacing.sm),

              _buildFilterStrip(context),

              SizedBox(height: spacing.md),

              // 3. Conteúdo Principal
              Expanded(
                child: widget.isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando equipes...',
                        ),
                      )
                    : _filteredEquipes.isEmpty
                        ? Center(
                            child: TFEmptyState(
                              icon: Icons.groups_outlined,
                              title: widget.equipes.isEmpty
                                  ? 'Nenhuma equipe cadastrada'
                                  : 'Nenhuma equipe encontrada',
                              description: widget.equipes.isEmpty
                                  ? 'Comece cadastrando a primeira equipe de campo da empresa.'
                                  : 'Não existem equipes compatíveis com os filtros atuais.',
                              action: widget.equipes.isEmpty
                                  ? TFButton(
                                      label: 'Cadastrar Primeira Equipe',
                                      leadingIcon: TFIcons.add,
                                      variant: TFButtonVariant.primary,
                                      onPressed: widget.onCreate,
                                    )
                                  : TFButton(
                                      label: 'Limpar Busca',
                                      leadingIcon: TFIcons.clear,
                                      variant: TFButtonVariant.secondary,
                                      onPressed: () =>
                                          _searchController.clear(),
                                    ),
                            ),
                          )
                        : _isTableView || isDesktop
                            ? _buildTableView()
                            : _buildListView(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeaderLabel(String title) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
  }

  Widget _buildTableTextCell(
    String? value,
    TextStyle style, {
    int maxLines = 2,
  }) {
    final trimmed = value?.trim() ?? '';
    final displayText = trimmed.isNotEmpty ? trimmed : '-';
    final textWidget = Text(
      displayText,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      softWrap: true,
      style: style,
    );
    if (displayText == '-') {
      return textWidget;
    }
    return Tooltip(
      message: displayText,
      child: textWidget,
    );
  }

  Widget _buildClaroTableView(BuildContext context, double availableWidth) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final colScale = textScale.clamp(1.0, 2.0);
    double scaledWidth(double base) => (base * colScale).ceilToDouble();

    final tipoWidth = scaledWidth(100.0);
    final regionalWidth = scaledWidth(130.0);
    final divisaoWidth = scaledWidth(120.0);
    final segmentoWidth = scaledWidth(130.0);
    final executoresWidth = scaledWidth(148.0);
    final statusWidth = scaledWidth(115.0);
    final acoesWidth = math.max(160.0, scaledWidth(84.0));

    final fixedColumnsWidth = tipoWidth +
        regionalWidth +
        divisaoWidth +
        segmentoWidth +
        executoresWidth +
        statusWidth +
        acoesWidth;
    final desiredMinNomeWidth =
        (220.0 * textScale.clamp(1.0, 1.5)).roundToDouble();
    final double? nomeWidth =
        (availableWidth - fixedColumnsWidth) >= desiredMinNomeWidth
            ? null
            : desiredMinNomeWidth;

    return TFDataTable<Equipe>(
      items: _filteredEquipes,
      zebra: true,
      columns: [
        TFDataColumn<Equipe>(
          id: 'nome',
          label: _buildTableHeaderLabel('Equipe'),
          width: nomeWidth,
          cellBuilder: (context, equipe) => _buildTableTextCell(
            equipe.nome,
            typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'tipo',
          label: _buildTableHeaderLabel('Tipo'),
          width: tipoWidth,
          cellBuilder: (context, equipe) => _buildTableTextCell(
            _getTipoLabel(equipe.tipo),
            typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'regional',
          label: _buildTableHeaderLabel('Regional'),
          width: regionalWidth,
          cellBuilder: (context, equipe) => _buildTableTextCell(
            equipe.regional,
            typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'divisao',
          label: _buildTableHeaderLabel('Divisão'),
          width: divisaoWidth,
          cellBuilder: (context, equipe) => _buildTableTextCell(
            equipe.divisao,
            typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'segmento',
          label: _buildTableHeaderLabel('Segmento'),
          width: segmentoWidth,
          cellBuilder: (context, equipe) => _buildTableTextCell(
            equipe.segmento,
            typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'executores',
          label: _buildTableHeaderLabel('Executores'),
          width: executoresWidth,
          cellBuilder: (context, equipe) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: colors.textSecondary,
              ),
              SizedBox(width: spacing.xxs),
              Flexible(
                child: Text(
                  '${equipe.executores.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'status',
          label: _buildTableHeaderLabel('Status'),
          width: statusWidth,
          cellBuilder: (context, equipe) => TFStatusBadge(
            label: equipe.ativo ? 'Ativa' : 'Inativa',
            severity: equipe.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'acoes',
          label: _buildTableHeaderLabel('Ações'),
          width: acoesWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, equipe) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar "${equipe.nome}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: widget.onEdit != null
                    ? () => widget.onEdit!(equipe)
                    : null,
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar "${equipe.nome}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed: widget.onDuplicate != null
                    ? () => widget.onDuplicate!(equipe)
                    : null,
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir "${equipe.nome}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: widget.onDelete != null
                    ? () => widget.onDelete!(equipe)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClaroCardItem(Equipe equipe) {
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: _ClaroEquipeCard(
        key: ValueKey('claro-equipe-card-${equipe.id}'),
        equipe: equipe,
        tipoLabel: _getTipoLabel(equipe.tipo),
        getPapelLabel: _getPapelLabel,
        getPapelIcon: _getPapelIcon,
        onEdit: widget.onEdit != null ? () => widget.onEdit!(equipe) : null,
        onDuplicate: widget.onDuplicate != null
            ? () => widget.onDuplicate!(equipe)
            : null,
        onDelete:
            widget.onDelete != null ? () => widget.onDelete!(equipe) : null,
      ),
    );
  }

  Widget _buildClaroListView() {
    return ListView.builder(
      itemCount: _filteredEquipes.length,
      itemBuilder: (context, index) => _buildClaroCardItem(
        _filteredEquipes[index],
      ),
    );
  }

  Widget _buildTableView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFDataTable<Equipe>(
      items: _filteredEquipes,
      zebra: true,
      columns: [
        TFDataColumn<Equipe>.text(
          id: 'nome',
          title: 'Equipe',
          cellBuilder: (context, equipe) => Text(
            equipe.nome,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        TFDataColumn<Equipe>.text(
          id: 'tipo',
          title: 'Tipo',
          width: 100,
          cellBuilder: (context, equipe) => Text(
            _getTipoLabel(equipe.tipo),
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>.text(
          id: 'regional',
          title: 'Regional',
          width: 120,
          cellBuilder: (context, equipe) => Text(
            equipe.regional ?? '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>.text(
          id: 'divisao',
          title: 'Divisão',
          width: 120,
          cellBuilder: (context, equipe) => Text(
            equipe.divisao ?? '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>.text(
          id: 'segmento',
          title: 'Segmento',
          width: 120,
          cellBuilder: (context, equipe) => Text(
            equipe.segmento ?? '-',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        TFDataColumn<Equipe>.text(
          id: 'executores',
          title: 'Executores',
          width: 110,
          cellBuilder: (context, equipe) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: colors.textSecondary,
              ),
              SizedBox(width: spacing.xxs),
              Text(
                '${equipe.executores.length}',
                style: typography.bodySmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'status',
          label: const Text('Status'),
          width: 110,
          cellBuilder: (context, equipe) => TFStatusBadge(
            label: equipe.ativo ? 'Ativa' : 'Inativa',
            severity: equipe.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<Equipe>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, equipe) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar "${equipe.nome}"',
                variant: TFIconButtonVariant.standard,
                iconSize: 18,
                onPressed: widget.onEdit != null
                    ? () => widget.onEdit!(equipe)
                    : null,
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar "${equipe.nome}"',
                variant: TFIconButtonVariant.subtle,
                iconSize: 18,
                onPressed: widget.onDuplicate != null
                    ? () => widget.onDuplicate!(equipe)
                    : null,
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir "${equipe.nome}"',
                variant: TFIconButtonVariant.danger,
                iconSize: 18,
                onPressed: widget.onDelete != null
                    ? () => widget.onDelete!(equipe)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildListView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return ListView.builder(
      itemCount: _filteredEquipes.length,
      itemBuilder: (context, index) {
        final equipe = _filteredEquipes[index];
        return Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: TFCard(
            variant: TFCardVariant.defaultCard,
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.symmetric(
                horizontal: spacing.base,
                vertical: spacing.xs,
              ),
              leading: TFStatusBadge(
                label: equipe.ativo ? 'Ativa' : 'Inativa',
                severity: equipe.ativo
                    ? TFStatusSeverity.success
                    : TFStatusSeverity.neutral,
                compact: true,
              ),
              title: Text(
                equipe.nome,
                style: typography.cardTitle.copyWith(color: colors.textPrimary),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: spacing.xxs),
                  Text(
                    'Tipo: ${_getTipoLabel(equipe.tipo)} • Executores: ${equipe.executores.length}',
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  if (equipe.regional != null ||
                      equipe.divisao != null ||
                      equipe.segmento != null) ...[
                    SizedBox(height: spacing.xxs),
                    Text(
                      [
                        if (equipe.regional != null)
                          'Regional: ${equipe.regional}',
                        if (equipe.divisao != null)
                          'Divisão: ${equipe.divisao}',
                        if (equipe.segmento != null)
                          'Segmento: ${equipe.segmento}',
                      ].join(' • '),
                      style: typography.micro.copyWith(color: colors.textMuted),
                    ),
                  ],
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TFIconButton(
                    icon: TFIcons.edit,
                    tooltip: 'Editar "${equipe.nome}"',
                    variant: TFIconButtonVariant.standard,
                    onPressed: widget.onEdit != null
                        ? () => widget.onEdit!(equipe)
                        : null,
                  ),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar "${equipe.nome}"',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: widget.onDuplicate != null
                        ? () => widget.onDuplicate!(equipe)
                        : null,
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir "${equipe.nome}"',
                    variant: TFIconButtonVariant.danger,
                    onPressed: widget.onDelete != null
                        ? () => widget.onDelete!(equipe)
                        : null,
                  ),
                ],
              ),
              children: [
                if (equipe.executores.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(spacing.base),
                    child: Text(
                      'Nenhum executor vinculado a esta equipe',
                      style: typography.bodySmall.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  )
                else
                  ...equipe.executores.map((equipeExecutor) {
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        _getPapelIcon(equipeExecutor.papel),
                        size: 18,
                        color: colors.primary,
                      ),
                      title: Text(
                        equipeExecutor.executorNome,
                        style: typography.bodyMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      trailing: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.xs,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: TFRadius.borderRadiusSm,
                          border: Border.all(color: colors.borderSubtle),
                        ),
                        child: Text(
                          _getPapelLabel(equipeExecutor.papel),
                          style: typography.micro.copyWith(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ClaroEquipeCard extends StatefulWidget {
  final Equipe equipe;
  final String tipoLabel;
  final String Function(String papel) getPapelLabel;
  final IconData Function(String papel) getPapelIcon;
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onDelete;

  const _ClaroEquipeCard({
    super.key,
    required this.equipe,
    required this.tipoLabel,
    required this.getPapelLabel,
    required this.getPapelIcon,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  State<_ClaroEquipeCard> createState() => _ClaroEquipeCardState();
}

class _ClaroEquipeCardState extends State<_ClaroEquipeCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final equipe = widget.equipe;
    final isCompact = MediaQuery.sizeOf(context).width < TFBreakpoints.xs;
    final horizontalPadding = isCompact ? spacing.md : spacing.base;

    final escopoParts = <String>[
      if (equipe.regional != null) 'Regional: ${equipe.regional}',
      if (equipe.divisao != null) 'Divisão: ${equipe.divisao}',
      if (equipe.segmento != null) 'Segmento: ${equipe.segmento}',
    ];

    return TFCard(
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: TFRadius.borderRadiusMd,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              expanded: _expanded,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _expanded = !_expanded;
                  });
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    spacing.md,
                    horizontalPadding,
                    spacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Padding(
                              padding: EdgeInsets.only(right: spacing.sm),
                              child: TFStatusBadge(
                                label: equipe.ativo ? 'Ativa' : 'Inativa',
                                severity: equipe.ativo
                                    ? TFStatusSeverity.success
                                    : TFStatusSeverity.neutral,
                                compact: true,
                              ),
                            ),
                          ),
                          Icon(
                            _expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        equipe.nome,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                        softWrap: true,
                      ),
                      SizedBox(height: spacing.xxs),
                      Text(
                        'Tipo: ${widget.tipoLabel} • Executores: ${equipe.executores.length}',
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                        softWrap: true,
                      ),
                      if (escopoParts.isNotEmpty) ...[
                        SizedBox(height: spacing.xxs),
                        Text(
                          escopoParts.join(' • '),
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                          softWrap: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: spacing.xs,
                  runSpacing: spacing.xs,
                  children: [
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar "${equipe.nome}"',
                      variant: TFIconButtonVariant.standard,
                      onPressed: widget.onEdit,
                    ),
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar "${equipe.nome}"',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: widget.onDuplicate,
                    ),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir "${equipe.nome}"',
                      variant: TFIconButtonVariant.danger,
                      onPressed: widget.onDelete,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              if (equipe.executores.isEmpty)
                Padding(
                  padding: EdgeInsets.all(horizontalPadding),
                  child: Text(
                    'Nenhum executor vinculado a esta equipe',
                    style: typography.bodySmall.copyWith(
                      color: colors.textMuted,
                    ),
                    softWrap: true,
                  ),
                )
              else
                for (final equipeExecutor in equipe.executores)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: spacing.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            widget.getPapelIcon(equipeExecutor.papel),
                            size: 18,
                            color: colors.primary,
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Wrap(
                            spacing: spacing.sm,
                            runSpacing: spacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                equipeExecutor.executorNome,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                                softWrap: true,
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.xs,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: TFRadius.borderRadiusSm,
                                  border: Border.all(
                                    color: colors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  widget.getPapelLabel(equipeExecutor.papel),
                                  style: typography.micro.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
