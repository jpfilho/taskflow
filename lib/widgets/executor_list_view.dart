import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/executor.dart';
import '../services/executor_service.dart';
import 'executor_form_dialog.dart';

class ExecutorListView extends StatefulWidget {
  const ExecutorListView({super.key});

  @override
  State<ExecutorListView> createState() => _ExecutorListViewState();
}

class _ExecutorListViewState extends State<ExecutorListView> {
  ExecutorService? _executorServiceInstance;
  ExecutorService get _executorService =>
      _executorServiceInstance ??= ExecutorService();
  List<Executor> _executores = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;

  @override
  void initState() {
    super.initState();
    _loadExecutores();
  }

  Future<void> _loadExecutores() async {
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);

    try {
      final executores = await _executorService.getAllExecutores();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _executores = executores;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar executores: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar os executores.'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }
  }

  Future<void> _createExecutor() async {
    final result = await showDialog<Executor>(
      context: context,
      builder: (context) => const ExecutorFormDialog(),
    );

    if (result != null) {
      try {
        await _executorService.createExecutor(result);
        await _loadExecutores();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Executor criado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao criar executor: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateExecutor(Executor executor) async {
    final duplicated = executor.copyWith(
      id: '',
      nome: '${executor.nome} (Cópia)',
    );

    final result = await showDialog<Executor>(
      context: context,
      builder: (context) => ExecutorFormDialog(executor: duplicated),
    );

    if (result != null) {
      try {
        await _executorService.createExecutor(result);
        await _loadExecutores();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Executor duplicado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao duplicar executor: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editExecutor(Executor executor) async {
    final executorAtualizado = await _executorService.getExecutorById(executor.id);
    if (executorAtualizado == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao carregar dados do executor'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    final result = await showDialog<Executor>(
      context: context,
      builder: (context) => ExecutorFormDialog(executor: executorAtualizado),
    );

    if (result != null) {
      try {
        await _executorService.updateExecutor(executor.id, result);
        await _loadExecutores();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Executor atualizado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar executor: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteExecutor(Executor executor) async {
    if (_mutacaoEmAndamento) return;
    final confirmed = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message: 'Deseja realmente excluir o executor "${executor.nome}"?\n\n'
          'Matrícula: ${executor.matricula ?? "Não informada"}\n'
          'Função: ${executor.funcao ?? "Geral"}',
      confirmLabel: 'Excluir',
      isDestructive: true,
    );

    if (confirmed == true) {
      _mutacaoEmAndamento = true;
      try {
        await _executorService.deleteExecutor(executor.id);
        if (!mounted) return;
        await _loadExecutores();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Executor excluído com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir executor: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível excluir o executor.'),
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
    return ExecutorListContent(
      executores: _executores,
      isLoading: _isLoading,
      onBack: () => Navigator.of(context).maybePop(),
      onRefresh: _loadExecutores,
      onCreate: _createExecutor,
      onDuplicate: _duplicateExecutor,
      onEdit: _editExecutor,
      onDelete: _deleteExecutor,
    );
  }
}

/// Composição pura de apresentação da lista de executores.
///
/// Reaproveitada diretamente por [ExecutorListView], concentrando busca,
/// filtros multiescolha, paginação, tabela desktop e cartões mobile sem
/// dependência direta de serviços externos.
class ExecutorListContent extends StatefulWidget {
  final List<Executor> executores;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onRefresh;
  final VoidCallback? onCreate;
  final ValueChanged<Executor>? onDuplicate;
  final ValueChanged<Executor>? onEdit;
  final ValueChanged<Executor>? onDelete;
  final int itemsPerPage;

  const ExecutorListContent({
    super.key,
    required this.executores,
    this.isLoading = false,
    this.onBack,
    this.onRefresh,
    this.onCreate,
    this.onDuplicate,
    this.onEdit,
    this.onDelete,
    this.itemsPerPage = 10,
  });

  @override
  State<ExecutorListContent> createState() => _ExecutorListContentState();
}

class _ExecutorListContentState extends State<ExecutorListContent> {
  final TextEditingController _searchController = TextEditingController();
  List<Executor> _filteredExecutores = [];
  int _currentPage = 1;

  // Filtros multiescolha por coluna
  Set<String> _selectedEmpresas = {};
  Set<String> _selectedFuncoes = {};
  Set<String> _selectedDivisoes = {};
  Set<String> _selectedSegmentos = {};

  bool get _hasActiveFilters =>
      _selectedEmpresas.isNotEmpty ||
      _selectedFuncoes.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _filteredExecutores = _applyFilter(widget.executores);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant ExecutorListContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.executores != widget.executores ||
        oldWidget.itemsPerPage != widget.itemsPerPage) {
      _filteredExecutores = _applyFilter(widget.executores);
      _currentPage = 1;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  void _clearAllFilters() {
    setState(() {
      _selectedEmpresas.clear();
      _selectedFuncoes.clear();
      _selectedDivisoes.clear();
      _selectedSegmentos.clear();
      _searchController.clear();
      _currentPage = 1;
      _filteredExecutores = _applyFilter(widget.executores);
    });
  }

  List<String> _getUniqueEmpresas() {
    return widget.executores
        .map((e) => e.empresa?.trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueFuncoes() {
    return widget.executores
        .map((e) => e.funcao?.trim() ?? '')
        .where((f) => f.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueDivisoes() {
    return widget.executores
        .map((e) => e.divisao?.trim() ?? '')
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueSegmentos() {
    final segs = <String>{};
    for (final e in widget.executores) {
      for (final s in e.segmentos) {
        if (s.trim().isNotEmpty) segs.add(s.trim());
      }
    }
    return segs.toList()..sort();
  }

  List<Executor> _applyFilter(List<Executor> list) {
    final query = _searchController.text.toLowerCase().trim();

    return list.where((executor) {
      final empresaStr = executor.empresa?.trim() ?? '';
      final funcaoStr = executor.funcao?.trim() ?? '';
      final divisaoStr = executor.divisao?.trim() ?? '';

      // Filtros multiescolha
      if (_selectedEmpresas.isNotEmpty &&
          !_selectedEmpresas.contains(empresaStr)) {
        return false;
      }
      if (_selectedFuncoes.isNotEmpty &&
          !_selectedFuncoes.contains(funcaoStr)) {
        return false;
      }
      if (_selectedDivisoes.isNotEmpty &&
          !_selectedDivisoes.contains(divisaoStr)) {
        return false;
      }
      if (_selectedSegmentos.isNotEmpty &&
          !executor.segmentos
              .any((s) => _selectedSegmentos.contains(s.trim()))) {
        return false;
      }

      // Busca por texto
      if (query.isNotEmpty) {
        final matches = executor.nome.toLowerCase().contains(query) ||
            (executor.nomeCompleto?.toLowerCase().contains(query) ?? false) ||
            (executor.matricula?.toLowerCase().contains(query) ?? false) ||
            (executor.login?.toLowerCase().contains(query) ?? false) ||
            empresaStr.toLowerCase().contains(query) ||
            funcaoStr.toLowerCase().contains(query) ||
            divisaoStr.toLowerCase().contains(query) ||
            executor.segmentos.any((s) => s.toLowerCase().contains(query));
        if (!matches) return false;
      }

      return true;
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _currentPage = 1;
      _filteredExecutores = _applyFilter(widget.executores);
    });
  }

  List<Executor> get _paginatedExecutores {
    final startIndex = (_currentPage - 1) * widget.itemsPerPage;
    if (startIndex >= _filteredExecutores.length) return [];
    final endIndex =
        (startIndex + widget.itemsPerPage < _filteredExecutores.length)
            ? startIndex + widget.itemsPerPage
            : _filteredExecutores.length;
    return _filteredExecutores.sublist(startIndex, endIndex);
  }

  int get _totalPages =>
      (_filteredExecutores.length / widget.itemsPerPage).ceil().clamp(1, 9999);

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    if (_isClaroTheme(context, colors)) {
      return _buildClaroLayout(context);
    }
    return _buildLegacyLayout(context);
  }

  // ---------------------------------------------------------------------------
  // Apresentação no Tema Claro
  // ---------------------------------------------------------------------------

  Widget _buildClaroLayout(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final mediaQuery = MediaQuery.of(context);
    final viewportSize = mediaQuery.size;
    final isDesktop = viewportSize.width >= 768;
    final textScale = mediaQuery.textScaler.scale(14.0) / 14.0;
    final useScrollablePage =
        !isDesktop || viewportSize.height < 620 || textScale >= 1.5;

    if (useScrollablePage) {
      final horizontalPadding = isDesktop ? spacing.lg : spacing.md;
      final verticalPadding = isDesktop ? spacing.lg : spacing.md;

      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: SizedBox(height: verticalPadding)),
                  SliverToBoxAdapter(
                    child: _buildClaroHeader(context, isDesktop: isDesktop),
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: spacing.xs)),
                  SliverToBoxAdapter(
                    child: _buildClaroSearchSection(
                      context,
                      isDesktop: isDesktop,
                      textScale: textScale,
                    ),
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: spacing.sm)),
                  SliverToBoxAdapter(
                    child: _buildClaroFiltersSection(
                      context,
                      isDesktop: isDesktop,
                      textScale: textScale,
                    ),
                  ),
                  SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
                  if (widget.isLoading)
                    const SliverToBoxAdapter(
                      child: TFLoading(
                        mode: TFLoadingMode.section,
                        message: 'Carregando executores...',
                      ),
                    )
                  else if (_filteredExecutores.isEmpty)
                    SliverToBoxAdapter(
                      child: _buildClaroEmptyState(),
                    )
                  else if (isDesktop) ...[
                    SliverToBoxAdapter(
                      child: _buildClaroTableView(
                        context,
                        textScale: textScale,
                      ),
                    ),
                    if (_totalPages > 1)
                      SliverToBoxAdapter(
                        child: _buildClaroPaginationBar(context),
                      ),
                  ] else ...[
                    SliverList.separated(
                      itemCount: _paginatedExecutores.length,
                      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
                      itemBuilder: (context, index) => _buildClaroExecutorCard(
                        context,
                        _paginatedExecutores[index],
                        textScale: textScale,
                      ),
                    ),
                    if (_totalPages > 1)
                      SliverToBoxAdapter(
                        child: _buildClaroPaginationBar(context),
                      ),
                  ],
                  SliverToBoxAdapter(child: SizedBox(height: verticalPadding)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Padding(
            padding: EdgeInsets.all(spacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildClaroHeader(context, isDesktop: true),
                SizedBox(height: spacing.xs),
                _buildClaroSearchSection(
                  context,
                  isDesktop: true,
                  textScale: textScale,
                ),
                SizedBox(height: spacing.sm),
                _buildClaroFiltersSection(
                  context,
                  isDesktop: true,
                  textScale: textScale,
                ),
                SizedBox(height: spacing.md),
                Expanded(
                  child: widget.isLoading
                      ? const Center(
                          child: TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando executores...',
                          ),
                        )
                      : _filteredExecutores.isEmpty
                          ? _buildClaroEmptyState()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _buildClaroTableView(
                                    context,
                                    textScale: textScale,
                                  ),
                                ),
                                if (_totalPages > 1)
                                  _buildClaroPaginationBar(context),
                              ],
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    TFIconButtonVariant variant = TFIconButtonVariant.standard,
    double iconSize = 20.0,
  }) {
    final button = TFIconButton(
      icon: icon,
      tooltip: tooltip,
      variant: variant,
      iconSize: iconSize,
      onPressed: onPressed,
    );

    if (onPressed == null) {
      return SizedBox.square(
        dimension: 40.0,
        child: button,
      );
    }

    return SizedBox.square(
      dimension: 40.0,
      child: Actions(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onPressed();
              return null;
            },
          ),
        },
        child: Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          child: button,
        ),
      ),
    );
  }

  Widget _buildClaroHeader(
    BuildContext context, {
    required bool isDesktop,
  }) {
    final backButton = widget.onBack != null
        ? _buildClaroIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Voltar',
            variant: TFIconButtonVariant.subtle,
            onPressed: widget.onBack,
          )
        : null;

    final refreshButton = _buildClaroIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar',
      variant: TFIconButtonVariant.subtle,
      onPressed: widget.onRefresh,
    );

    final primaryAction = TFButton(
      label: 'Novo Executor',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      fullWidth: !isDesktop,
      semanticLabel: 'Novo Executor',
      onPressed: widget.onCreate,
    );

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: TFPageHeader(
        title: 'Executores',
        subtitle: 'Gestão cadastral de técnicos, operadores e lideranças',
        leading: backButton,
        primaryAction: primaryAction,
        secondaryActions: [refreshButton],
      ),
    );
  }

  Widget _buildClaroSearchSection(
    BuildContext context, {
    required bool isDesktop,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final hasSearchText = _searchController.text.isNotEmpty;
    final stackActions = !isDesktop || textScale > 1.25;

    final searchField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Buscar executores',
          style: typography.labelMedium.copyWith(
            color: colors.textPrimary,
          ),
        ),
        SizedBox(height: spacing.xs),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Buscar executores',
          child: TFTextField(
            controller: _searchController,
            hint:
                'Buscar por nome, matrícula, login, função, empresa ou divisão...',
            prefixIcon: Icon(TFIcons.search, color: colors.textSecondary),
            suffixIcon: hasSearchText
                ? Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _buildClaroIconButton(
                      icon: TFIcons.clear,
                      tooltip: 'Limpar busca',
                      variant: TFIconButtonVariant.standard,
                      iconSize: 18,
                      onPressed: () => _searchController.clear(),
                    ),
                  )
                : null,
          ),
        ),
      ],
    );

    final clearFiltersButton = TFButton(
      label: 'Limpar Filtros',
      variant: TFButtonVariant.secondary,
      leadingIcon: Icons.filter_alt_off,
      allowMultiline: true,
      fullWidth: stackActions,
      semanticLabel: 'Limpar Filtros',
      onPressed: _clearAllFilters,
    );

    if (stackActions) {
      return FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            searchField,
            if (_hasActiveFilters) ...[
              SizedBox(height: spacing.sm),
              clearFiltersButton,
            ],
          ],
        ),
      );
    }

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: searchField),
          if (_hasActiveFilters) ...[
            SizedBox(width: spacing.sm),
            clearFiltersButton,
          ],
        ],
      ),
    );
  }

  Widget _buildClaroFiltersSection(
    BuildContext context, {
    required bool isDesktop,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final filters = <Widget>[
      _ClaroFilterField(
        label: 'Empresa',
        selectedValues: _selectedEmpresas,
        options: _getUniqueEmpresas(),
        onChanged: (values) {
          setState(() {
            _selectedEmpresas = values;
            _currentPage = 1;
            _filteredExecutores = _applyFilter(widget.executores);
          });
        },
      ),
      _ClaroFilterField(
        label: 'Função',
        selectedValues: _selectedFuncoes,
        options: _getUniqueFuncoes(),
        onChanged: (values) {
          setState(() {
            _selectedFuncoes = values;
            _currentPage = 1;
            _filteredExecutores = _applyFilter(widget.executores);
          });
        },
      ),
      _ClaroFilterField(
        label: 'Divisão',
        selectedValues: _selectedDivisoes,
        options: _getUniqueDivisoes(),
        onChanged: (values) {
          setState(() {
            _selectedDivisoes = values;
            _currentPage = 1;
            _filteredExecutores = _applyFilter(widget.executores);
          });
        },
      ),
      _ClaroFilterField(
        label: 'Segmento',
        selectedValues: _selectedSegmentos,
        options: _getUniqueSegmentos(),
        onChanged: (values) {
          setState(() {
            _selectedSegmentos = values;
            _currentPage = 1;
            _filteredExecutores = _applyFilter(widget.executores);
          });
        },
      ),
    ];

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final double itemWidth;
          if (!isDesktop) {
            final useSingleColumn = maxWidth < 340 || textScale >= 1.8;
            itemWidth = useSingleColumn
                ? maxWidth
                : math.max(
                    150.0,
                    ((maxWidth - spacing.sm) / 2).floorToDouble(),
                  );
          } else {
            final desired = math.max(170.0, 170.0 * math.min(textScale, 1.5));
            itemWidth = math.min(desired, maxWidth);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Filtros',
                style: typography.labelMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: spacing.xs),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: filters
                    .map((field) => SizedBox(width: itemWidth, child: field))
                    .toList(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildClaroEmptyState() {
    final hasSearchQuery = _searchController.text.trim().isNotEmpty;
    return TFEmptyState(
      icon: TFIcons.search,
      title: widget.executores.isEmpty
          ? 'Nenhum executor cadastrado'
          : 'Nenhum executor encontrado',
      description: widget.executores.isEmpty
          ? 'Cadastre o primeiro colaborador para atribuição de tarefas e equipes.'
          : 'Tente refinar sua busca ou limpar os filtros ativos.',
      action: widget.executores.isEmpty
          ? TFButton(
              label: 'Cadastrar Primeiro Executor',
              leadingIcon: TFIcons.add,
              allowMultiline: true,
              onPressed: widget.onCreate,
            )
          : TFButton(
              label: hasSearchQuery ? 'Limpar Busca' : 'Limpar Filtros',
              variant: TFButtonVariant.secondary,
              allowMultiline: true,
              onPressed: hasSearchQuery
                  ? () => _searchController.clear()
                  : _clearAllFilters,
            ),
    );
  }

  Widget _buildClaroExecutorCard(
    BuildContext context,
    Executor executor, {
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final stackHeader = textScale >= 1.5;

    final statusBadge = TFStatusBadge(
      label: executor.ativo ? 'Ativo' : 'Inativo',
      severity:
          executor.ativo ? TFStatusSeverity.success : TFStatusSeverity.neutral,
      compact: true,
    );

    final nameBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          executor.nome,
          style: typography.cardTitle.copyWith(
            color: colors.textPrimary,
          ),
        ),
        if (executor.nomeCompleto != null &&
            executor.nomeCompleto!.trim().isNotEmpty &&
            executor.nomeCompleto!.trim() != executor.nome.trim()) ...[
          SizedBox(height: spacing.xxs),
          Text(
            executor.nomeCompleto!,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      container: true,
      child: TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (stackHeader) ...[
              nameBlock,
              SizedBox(height: spacing.xs),
              statusBadge,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameBlock),
                  SizedBox(width: spacing.sm),
                  statusBadge,
                ],
              ),
            SizedBox(height: spacing.sm),
            Text(
              'Função: ${executor.funcao ?? "-"} • Matrícula: ${executor.matricula ?? "-"}',
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            Text(
              'Divisão: ${executor.divisao ?? "-"} | Empresa: ${executor.empresa ?? "-"}',
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
            if (executor.segmentos.isNotEmpty) ...[
              SizedBox(height: spacing.xs),
              Text(
                'Segmentos: ${executor.segmentos.join(", ")}',
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
            SizedBox(height: spacing.sm),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            SizedBox(height: spacing.xs),
            FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: spacing.xs,
                  runSpacing: spacing.xs,
                  children: [
                    _buildClaroIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar ${executor.nome}',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: widget.onDuplicate != null
                          ? () => widget.onDuplicate!(executor)
                          : null,
                    ),
                    _buildClaroIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar ${executor.nome}',
                      variant: TFIconButtonVariant.standard,
                      onPressed: widget.onEdit != null
                          ? () => widget.onEdit!(executor)
                          : null,
                    ),
                    _buildClaroIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir ${executor.nome}',
                      variant: TFIconButtonVariant.danger,
                      onPressed: widget.onDelete != null
                          ? () => widget.onDelete!(executor)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClaroTableView(
    BuildContext context, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final scale = textScale.clamp(1.0, 1.5);
    final statusScale = textScale.clamp(1.0, 1.8);

    Widget headerLabel(String text) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );

    return TFDataTable<Executor>(
      items: _paginatedExecutores,
      columns: [
        TFDataColumn<Executor>(
          id: 'nome',
          label: headerLabel('Nome'),
          cellBuilder: (context, executor) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                executor.nome,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (executor.nomeCompleto != null &&
                  executor.nomeCompleto!.isNotEmpty)
                Text(
                  executor.nomeCompleto!,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        TFDataColumn<Executor>(
          id: 'matricula',
          label: headerLabel('Matrícula'),
          width: (120 * scale).roundToDouble(),
          cellBuilder: (context, executor) => Text(
            executor.matricula ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<Executor>(
          id: 'funcao',
          label: headerLabel('Função'),
          width: (150 * scale).roundToDouble(),
          cellBuilder: (context, executor) => Text(
            executor.funcao ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>(
          id: 'divisao',
          label: headerLabel('Divisão'),
          width: (140 * scale).roundToDouble(),
          cellBuilder: (context, executor) => Text(
            executor.divisao ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>(
          id: 'empresa',
          label: headerLabel('Empresa'),
          width: (140 * scale).roundToDouble(),
          cellBuilder: (context, executor) => Text(
            executor.empresa ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>(
          id: 'status',
          label: headerLabel('Status'),
          width: (116 * statusScale).roundToDouble(),
          cellBuilder: (context, executor) => TFStatusBadge(
            label: executor.ativo ? 'Ativo' : 'Inativo',
            severity: executor.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<Executor>(
          id: 'acoes',
          label: headerLabel('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, executor) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildClaroIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar ${executor.nome}',
                variant: TFIconButtonVariant.subtle,
                onPressed: widget.onDuplicate != null
                    ? () => widget.onDuplicate!(executor)
                    : null,
              ),
              _buildClaroIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar ${executor.nome}',
                variant: TFIconButtonVariant.standard,
                onPressed: widget.onEdit != null
                    ? () => widget.onEdit!(executor)
                    : null,
              ),
              _buildClaroIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir ${executor.nome}',
                variant: TFIconButtonVariant.danger,
                onPressed: widget.onDelete != null
                    ? () => widget.onDelete!(executor)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClaroPaginationBar(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.sm),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  'Página $_currentPage de $_totalPages (${_filteredExecutores.length} executores)',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildClaroIconButton(
                    icon: Icons.chevron_left,
                    tooltip: 'Página anterior',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: _currentPage > 1
                        ? () => setState(() => _currentPage--)
                        : null,
                  ),
                  SizedBox(width: spacing.xs),
                  _buildClaroIconButton(
                    icon: Icons.chevron_right,
                    tooltip: 'Próxima página',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: _currentPage < _totalPages
                        ? () => setState(() => _currentPage++)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Apresentação preservada para os demais temas (Escuro / Axia)
  // ---------------------------------------------------------------------------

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
                title: 'Executores',
                subtitle: 'Gestão cadastral de técnicos, operadores e lideranças',
                onBack: widget.onBack,
                primaryAction: TFButton(
                  label: 'Novo Executor',
                  leadingIcon: TFIcons.add,
                  onPressed: widget.onCreate,
                ),
                secondaryActions: [
                  TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Atualizar',
                    variant: TFIconButtonVariant.standard,
                    onPressed: widget.onRefresh,
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: _searchController,
                      hint:
                          'Buscar por nome, matrícula, login, função, empresa ou divisão...',
                      prefixIcon: const Icon(Icons.search),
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
                        label: 'Empresa',
                        selectedValues: _selectedEmpresas,
                        options: _getUniqueEmpresas(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedEmpresas = values;
                            _currentPage = 1;
                            _filteredExecutores =
                                _applyFilter(widget.executores);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Função',
                        selectedValues: _selectedFuncoes,
                        options: _getUniqueFuncoes(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedFuncoes = values;
                            _currentPage = 1;
                            _filteredExecutores =
                                _applyFilter(widget.executores);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Divisão',
                        selectedValues: _selectedDivisoes,
                        options: _getUniqueDivisoes(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedDivisoes = values;
                            _currentPage = 1;
                            _filteredExecutores =
                                _applyFilter(widget.executores);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Segmento',
                        selectedValues: _selectedSegmentos,
                        options: _getUniqueSegmentos(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedSegmentos = values;
                            _currentPage = 1;
                            _filteredExecutores =
                                _applyFilter(widget.executores);
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: spacing.md),
              Expanded(
                child: widget.isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando executores...',
                        ),
                      )
                    : _filteredExecutores.isEmpty
                        ? TFEmptyState(
                            icon: TFIcons.search,
                            title: widget.executores.isEmpty
                                ? 'Nenhum executor cadastrado'
                                : 'Nenhum executor encontrado',
                            description: widget.executores.isEmpty
                                ? 'Cadastre o primeiro colaborador para atribuição de tarefas e equipes.'
                                : 'Tente refinar sua busca.',
                            action: widget.executores.isEmpty
                                ? TFButton(
                                    label: 'Cadastrar Primeiro Executor',
                                    leadingIcon: TFIcons.add,
                                    onPressed: widget.onCreate,
                                  )
                                : TFButton(
                                    label: 'Limpar Busca',
                                    variant: TFButtonVariant.secondary,
                                    onPressed: () => _searchController.clear(),
                                  ),
                          )
                        : Padding(
                            padding:
                                EdgeInsets.symmetric(horizontal: spacing.md),
                            child: Column(
                              children: [
                                Expanded(
                                  child: isDesktop
                                      ? _buildLegacyTableView()
                                      : _buildLegacyCardsView(),
                                ),
                                if (_totalPages > 1) ...[
                                  SizedBox(height: spacing.sm),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Página $_currentPage de $_totalPages (${_filteredExecutores.length} executores)',
                                        style: typography.bodySmall.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          TFIconButton(
                                            icon: Icons.chevron_left,
                                            tooltip: 'Página anterior',
                                            variant:
                                                TFIconButtonVariant.standard,
                                            onPressed: _currentPage > 1
                                                ? () => setState(
                                                    () => _currentPage--)
                                                : null,
                                          ),
                                          SizedBox(width: spacing.xs),
                                          TFIconButton(
                                            icon: Icons.chevron_right,
                                            tooltip: 'Próxima página',
                                            variant:
                                                TFIconButtonVariant.standard,
                                            onPressed:
                                                _currentPage < _totalPages
                                                    ? () => setState(
                                                        () => _currentPage++)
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyCardsView() {
    final items = _paginatedExecutores;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final executor = items[index];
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
                        executor.nome,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    TFStatusBadge(
                      label: executor.ativo ? 'Ativo' : 'Inativo',
                      severity: executor.ativo
                          ? TFStatusSeverity.success
                          : TFStatusSeverity.neutral,
                      compact: true,
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'Função: ${executor.funcao ?? "-"} • Matrícula: ${executor.matricula ?? "-"}',
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'Divisão: ${executor.divisao ?? "-"} | Empresa: ${executor.empresa ?? "-"}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                if (executor.segmentos.isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    'Segmentos: ${executor.segmentos.join(", ")}',
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: spacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar executor',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: widget.onDuplicate != null
                          ? () => widget.onDuplicate!(executor)
                          : null,
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar',
                      variant: TFIconButtonVariant.standard,
                      onPressed: widget.onEdit != null
                          ? () => widget.onEdit!(executor)
                          : null,
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: widget.onDelete != null
                          ? () => widget.onDelete!(executor)
                          : null,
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

  Widget _buildLegacyTableView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<Executor>(
      items: _paginatedExecutores,
      columns: [
        TFDataColumn<Executor>.text(
          id: 'nome',
          title: 'Nome',
          cellBuilder: (context, executor) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                executor.nome,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (executor.nomeCompleto != null &&
                  executor.nomeCompleto!.isNotEmpty)
                Text(
                  executor.nomeCompleto!,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        TFDataColumn<Executor>.text(
          id: 'matricula',
          title: 'Matrícula',
          width: 120,
          cellBuilder: (context, executor) => Text(
            executor.matricula ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<Executor>.text(
          id: 'funcao',
          title: 'Função',
          width: 150,
          cellBuilder: (context, executor) => Text(
            executor.funcao ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>.text(
          id: 'divisao',
          title: 'Divisão',
          width: 140,
          cellBuilder: (context, executor) => Text(
            executor.divisao ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>.text(
          id: 'empresa',
          title: 'Empresa',
          width: 140,
          cellBuilder: (context, executor) => Text(
            executor.empresa ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Executor>(
          id: 'status',
          label: const Text('Status'),
          width: 110,
          cellBuilder: (context, executor) => TFStatusBadge(
            label: executor.ativo ? 'Ativo' : 'Inativo',
            severity: executor.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<Executor>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, executor) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar',
                variant: TFIconButtonVariant.subtle,
                onPressed: widget.onDuplicate != null
                    ? () => widget.onDuplicate!(executor)
                    : null,
              ),
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar',
                variant: TFIconButtonVariant.standard,
                onPressed: widget.onEdit != null
                    ? () => widget.onEdit!(executor)
                    : null,
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir',
                variant: TFIconButtonVariant.subtle,
                onPressed: widget.onDelete != null
                    ? () => widget.onDelete!(executor)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClaroFilterField extends StatefulWidget {
  final String label;
  final Set<String> selectedValues;
  final List<String> options;
  final ValueChanged<Set<String>> onChanged;

  const _ClaroFilterField({
    required this.label,
    required this.selectedValues,
    required this.options,
    required this.onChanged,
  });

  @override
  State<_ClaroFilterField> createState() => _ClaroFilterFieldState();
}

class _ClaroFilterFieldState extends State<_ClaroFilterField> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final selectionSummary = widget.selectedValues.isEmpty
        ? 'Todos'
        : widget.selectedValues.length == 1
            ? widget.selectedValues.first
            : '${widget.selectedValues.length} selecionados';

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Filtro ${widget.label}: $selectionSummary',
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (focused) {
          if (_hasFocus != focused) {
            setState(() => _hasFocus = focused);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TFRadius.r8 + 2),
            border: Border.all(
              color: _hasFocus ? colors.borderFocus : Colors.transparent,
              width: 1.5,
            ),
            boxShadow: _hasFocus
                ? [
                    BoxShadow(
                      color: colors.focus,
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: TFMultiSelectFilterField(
            label: widget.label,
            selectedValues: widget.selectedValues,
            options: widget.options,
            isCompact: true,
            onChanged: widget.onChanged,
          ),
        ),
      ),
    );
  }
}
