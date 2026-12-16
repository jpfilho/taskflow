import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/tipo_atividade.dart';
import '../services/tipo_atividade_service.dart';
import 'tipo_atividade_form_dialog.dart';

class TipoAtividadeListView extends StatefulWidget {
  const TipoAtividadeListView({super.key});

  @override
  State<TipoAtividadeListView> createState() => _TipoAtividadeListViewState();
}

class _TipoAtividadeListViewState extends State<TipoAtividadeListView> {
  TipoAtividadeService? _tipoAtividadeServiceInstance;
  TipoAtividadeService get _tipoAtividadeService =>
      _tipoAtividadeServiceInstance ??= TipoAtividadeService();
  List<TipoAtividade> _tiposAtividade = [];
  List<TipoAtividade> _filteredTiposAtividade = [];
  bool _isLoading = true;
  bool _isTableView = true;
  int _loadSeq = 0;
  int _searchSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadTiposAtividade();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTiposAtividade() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
    });

    try {
      final tipos = await _tipoAtividadeService.getAllTiposAtividade();
      if (!mounted || seq != _loadSeq) return;
      final query = _searchController.text.trim().toLowerCase();
      final filtered = query.isEmpty
          ? tipos
          : tipos
              .where(
                (t) =>
                    t.codigo.toLowerCase().contains(query) ||
                    t.descricao.toLowerCase().contains(query),
              )
              .toList();
      setState(() {
        _tiposAtividade = tipos;
        _filteredTiposAtividade = filtered;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar tipos de atividade: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar os tipos de atividade.'),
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
        _filteredTiposAtividade = _tiposAtividade;
      });
    } else {
      _searchTiposAtividade(query);
    }
  }

  Future<void> _searchTiposAtividade(String query) async {
    final seq = ++_searchSeq;
    try {
      final results = await _tipoAtividadeService.searchTiposAtividade(query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _filteredTiposAtividade = results;
      });
    } catch (e) {
      debugPrint('Erro ao buscar tipos de atividade: $e');
    }
  }

  Future<void> _createTipoAtividade() async {
    final result = await showDialog<TipoAtividade>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const TipoAtividadeFormDialog(),
    );

    if (result != null) {
      final created = await _tipoAtividadeService.createTipoAtividade(result);
      if (created != null) {
        await _loadTiposAtividade();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tipo de atividade criado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao criar tipo de atividade.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateTipoAtividade(TipoAtividade tipoAtividade) async {
    final tipoAtualizado = await _tipoAtividadeService.getTipoAtividadeById(tipoAtividade.id);
    if (tipoAtualizado == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao carregar dados do tipo de atividade'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    final duplicated = tipoAtualizado.copyWith(
      id: '',
      codigo: '${tipoAtualizado.codigo}CP',
      descricao: '${tipoAtualizado.descricao} (Cópia)',
    );

    final result = await showDialog<TipoAtividade>(
      context: context,
      barrierDismissible: true,
      builder: (context) => TipoAtividadeFormDialog(tipoAtividade: duplicated),
    );

    if (result != null) {
      final created = await _tipoAtividadeService.createTipoAtividade(result);
      if (created != null) {
        await _loadTiposAtividade();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tipo de atividade duplicado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao duplicar tipo de atividade.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editTipoAtividade(TipoAtividade tipoAtividade) async {
    final tipoAtualizado = await _tipoAtividadeService.getTipoAtividadeById(tipoAtividade.id);
    if (tipoAtualizado == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao carregar dados do tipo de atividade'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    final result = await showDialog<TipoAtividade>(
      context: context,
      barrierDismissible: true,
      builder: (context) => TipoAtividadeFormDialog(tipoAtividade: tipoAtualizado),
    );

    if (result != null) {
      final updated = await _tipoAtividadeService.updateTipoAtividade(tipoAtividade.id, result);
      if (updated != null) {
        await _loadTiposAtividade();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tipo de atividade atualizado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao atualizar tipo de atividade.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteTipoAtividade(TipoAtividade tipoAtividade) async {
    if (_mutacaoEmAndamento) return;
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar exclusão',
      message: 'Deseja realmente excluir o tipo de atividade "${tipoAtividade.descricao}" (${tipoAtividade.codigo})?',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );

    if (confirm == true) {
      _mutacaoEmAndamento = true;
      try {
        final deleted =
            await _tipoAtividadeService.deleteTipoAtividade(tipoAtividade.id);
        if (!mounted) return;
        if (deleted) {
          await _loadTiposAtividade();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Tipo de atividade excluído com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir tipo de atividade.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir tipo de atividade: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir tipo de atividade.'),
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
    return TipoAtividadeListViewPresentation(
      hasAnyTiposAtividade: _tiposAtividade.isNotEmpty,
      filteredTiposAtividade: _filteredTiposAtividade,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      onBack: () => Navigator.of(context).pop(),
      onCreate: _createTipoAtividade,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: _loadTiposAtividade,
      onClearSearch: () => _searchController.clear(),
      onEdit: _editTipoAtividade,
      onDuplicate: _duplicateTipoAtividade,
      onDelete: _deleteTipoAtividade,
    );
  }
}

/// Composição visual pura da lista de tipos de atividade.
///
/// Reutilizada por [TipoAtividadeListView] sem acoplar estado de serviço,
/// permitindo auditar layout responsivo e escalas de texto no Tema Claro
/// sem alterar outros temas nem componentes compartilhados.
class TipoAtividadeListViewPresentation extends StatelessWidget {
  final bool hasAnyTiposAtividade;
  final List<TipoAtividade> filteredTiposAtividade;
  final bool isLoading;
  final bool isTableView;
  final TextEditingController searchController;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onToggleView;
  final VoidCallback onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<TipoAtividade> onEdit;
  final ValueChanged<TipoAtividade> onDuplicate;
  final ValueChanged<TipoAtividade> onDelete;

  const TipoAtividadeListViewPresentation({
    super.key,
    required this.hasAnyTiposAtividade,
    required this.filteredTiposAtividade,
    required this.isLoading,
    required this.isTableView,
    required this.searchController,
    required this.onBack,
    required this.onCreate,
    required this.onToggleView,
    required this.onRefresh,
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

  Color _parseColor(String? hex) {
    if (hex == null || hex.trim().isEmpty) {
      return Colors.grey;
    }
    try {
      final normalized = hex.trim().replaceFirst('#', '');
      if (normalized.length == 6) {
        return Color(int.parse('0xFF$normalized'));
      }
      if (normalized.length == 8) {
        return Color(int.parse('0x$normalized'));
      }
      return Colors.grey;
    } catch (_) {
      return Colors.grey;
    }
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
            final useCompactSearch =
                maxWidth < TFBreakpoints.xs && textScale >= 1.4;

            final header = _buildClaroHeader(
              context,
              availableWidth: availableWidth,
              textScale: textScale,
            );
            final searchSection = _buildClaroSearchSection(
              context,
              useCompactSearch: useCompactSearch,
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
                          searchSection,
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
                          message: 'Carregando tipos de atividade...',
                        ),
                      ),
                    )
                  else if (filteredTiposAtividade.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildEmptyState(isClaro: true),
                      ),
                    )
                  else if (showCards)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverList.separated(
                        itemCount: filteredTiposAtividade.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredTiposAtividade[index],
                          isTightWidth: isTightWidth,
                          textScale: textScale,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroDesktopTable(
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
                  searchSection,
                  Expanded(
                    child: isLoading
                        ? const TFLoading(
                            mode: TFLoadingMode.section,
                            message: 'Carregando tipos de atividade...',
                          )
                        : filteredTiposAtividade.isEmpty
                            ? _buildEmptyState(isClaro: true)
                            : showCards
                                ? _buildClaroCardList(
                                    context,
                                    isTightWidth: isTightWidth,
                                    textScale: textScale,
                                  )
                                : _buildClaroDesktopTable(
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
      tooltip: 'Recarregar tipos',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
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
    final useCompactTitleStyle = availableWidth < 360 && textScale >= 1.8;

    final toggleViewButton = _buildViewToggleButton();
    final refreshButton = _buildRefreshButton();
    final createButton = TFButton(
      label: 'Novo Tipo',
      leadingIcon: TFIcons.add,
      allowMultiline: true,
      fullWidth: isNarrowZoomed,
      onPressed: onCreate,
    );

    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Tipos de Atividade',
        subtitle:
            'Configuração de categorias, cores do Gantt e segmentos operacionais',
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
                      'Tipos de Atividade',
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
                      'Configuração de categorias, cores do Gantt e segmentos operacionais',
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
                        'Buscar por código ou descrição',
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
                    ? 'Digite código ou descrição'
                    : 'Buscar por código ou descrição...',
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
                        filteredTiposAtividade.length == 1
                            ? '1 tipo de atividade encontrado'
                            : '${filteredTiposAtividade.length} tipos de atividade encontrados',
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

  Widget _buildEmptyState({required bool isClaro}) {
    return TFEmptyState(
      icon: TFIcons.search,
      title: !hasAnyTiposAtividade
          ? 'Nenhum tipo cadastrado'
          : 'Nenhum tipo de atividade encontrado',
      description: !hasAnyTiposAtividade
          ? 'Cadastre o primeiro tipo de atividade para parametrizar tarefas.'
          : 'Tente buscar por outro termo ou limpe o campo de busca.',
      action: !hasAnyTiposAtividade
          ? TFButton(
              label: 'Cadastrar Primeiro Tipo',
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

  Widget _buildClaroStatusBadge(BuildContext context, bool ativo) {
    if (!ativo) {
      return const TFStatusBadge(
        label: 'Inativo',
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
        label: 'Ativo',
        severity: TFStatusSeverity.success,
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
    final useCompactTable =
        availableWidth < TFBreakpoints.md && textScale > 1.2;
    final double codigoColumnWidth = useCompactTable
        ? 136.0
        : (textScale >= 1.6 ? 168.0 : (textScale > 1.1 ? 140.0 : 120.0));
    final double corColumnWidth =
        useCompactTable ? 80.0 : (textScale >= 1.8 ? 104.0 : 80.0);
    final double statusColumnWidth = useCompactTable
        ? 144.0
        : (textScale >= 1.8 ? 184.0 : (textScale > 1.1 ? 150.0 : 116.0));
    final double actionsColumnWidth = useCompactTable ? 140.0 : 160.0;

    Widget buildHeaderLabel(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<TipoAtividade>(
      items: filteredTiposAtividade,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<TipoAtividade>(
          id: 'codigo',
          label: buildHeaderLabel('Código'),
          width: codigoColumnWidth,
          cellBuilder: (context, tipo) => Text(
            tipo.codigo,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'descricao',
          label: buildHeaderLabel('Descrição'),
          cellBuilder: (context, tipo) => Text(
            tipo.descricao,
            softWrap: true,
            style: typography.bodyMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'cor',
          label: buildHeaderLabel('Cor'),
          width: corColumnWidth,
          cellBuilder: (context, tipo) => Semantics(
            label: tipo.cor != null && tipo.cor!.isNotEmpty
                ? 'Cor ${tipo.cor}'
                : 'Cor padrão',
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _parseColor(tipo.cor),
                shape: BoxShape.circle,
                border: Border.all(color: colors.borderSubtle),
              ),
            ),
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'status',
          label: buildHeaderLabel('Status'),
          width: statusColumnWidth,
          cellBuilder: (context, tipo) =>
              _buildClaroStatusBadge(context, tipo.ativo),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: actionsColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, tipo) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar tipo',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(tipo),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar tipo',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicate(tipo),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir tipo',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDelete(tipo),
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
      itemCount: filteredTiposAtividade.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredTiposAtividade[index],
        isTightWidth: isTightWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    TipoAtividade tipo, {
    required bool isTightWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final stackHeaderBadge = isTightWidth || textScale >= 1.4;

    final colorDot = Semantics(
      label: tipo.cor != null && tipo.cor!.isNotEmpty
          ? 'Cor ${tipo.cor}'
          : 'Cor padrão',
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: _parseColor(tipo.cor),
          shape: BoxShape.circle,
          border: Border.all(color: colors.borderSubtle),
        ),
      ),
    );

    final statusBadge = _buildClaroStatusBadge(context, tipo.ativo);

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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: colorDot,
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    tipo.codigo,
                    softWrap: true,
                    style:
                        typography.cardTitle.copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            statusBadge,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: colorDot,
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    tipo.codigo,
                    softWrap: true,
                    style:
                        typography.cardTitle.copyWith(color: colors.textPrimary),
                  ),
                ),
                SizedBox(width: spacing.sm),
                statusBadge,
              ],
            ),
          SizedBox(height: spacing.xs),
          Text(
            tipo.descricao,
            softWrap: true,
            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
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
                  onPressed: () => onEdit(tipo),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(tipo),
                  ),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(tipo),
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
                title: 'Tipos de Atividade',
                subtitle:
                    'Configuração de categorias, cores do Gantt e segmentos operacionais',
                onBack: onBack,
                primaryAction: TFButton(
                  label: 'Novo Tipo',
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
                    tooltip: 'Recarregar tipos',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(bottom: spacing.base),
                child: TFTextField(
                  controller: searchController,
                  hint: 'Buscar por código ou descrição...',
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
                        message: 'Carregando tipos de atividade...',
                      )
                    : filteredTiposAtividade.isEmpty
                        ? _buildEmptyState(isClaro: false)
                        : (isMobile || !isTableView)
                            ? _buildLegacyMobileList(context)
                            : _buildLegacyDesktopTable(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyDesktopTable(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<TipoAtividade>(
      items: filteredTiposAtividade,
      zebra: true,
      columns: [
        TFDataColumn<TipoAtividade>.text(
          id: 'codigo',
          title: 'Código',
          width: 120,
          cellBuilder: (context, tipo) => Text(
            tipo.codigo,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TFDataColumn<TipoAtividade>.text(
          id: 'descricao',
          title: 'Descrição',
          cellBuilder: (context, tipo) => Text(
            tipo.descricao,
            style: typography.bodyMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'cor',
          label: const Text('Cor'),
          width: 80,
          cellBuilder: (context, tipo) => Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: tipo.cor != null && tipo.cor!.isNotEmpty
                  ? Color(int.parse(tipo.cor!.replaceFirst('#', '0xFF')))
                  : Colors.grey,
              shape: BoxShape.circle,
              border: Border.all(color: colors.borderSubtle),
            ),
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'status',
          label: const Text('Status'),
          width: 110,
          cellBuilder: (context, tipo) => TFStatusBadge(
            label: tipo.ativo ? 'Ativo' : 'Inativo',
            severity: tipo.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<TipoAtividade>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, tipo) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar tipo',
                variant: TFIconButtonVariant.standard,
                onPressed: () => onEdit(tipo),
              ),
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar tipo',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => onDuplicate(tipo),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir tipo',
                variant: TFIconButtonVariant.danger,
                onPressed: () => onDelete(tipo),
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
      itemCount: filteredTiposAtividade.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final tipo = filteredTiposAtividade[index];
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
                  Row(
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: tipo.cor != null && tipo.cor!.isNotEmpty
                              ? Color(
                                  int.parse(
                                    tipo.cor!.replaceFirst('#', '0xFF'),
                                  ),
                                )
                              : Colors.grey,
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      Text(
                        tipo.codigo,
                        style: typography.cardTitle
                            .copyWith(color: colors.textPrimary),
                      ),
                    ],
                  ),
                  TFStatusBadge(
                    label: tipo.ativo ? 'Ativo' : 'Inativo',
                    severity: tipo.ativo
                        ? TFStatusSeverity.success
                        : TFStatusSeverity.neutral,
                    compact: true,
                  ),
                ],
              ),
              SizedBox(height: spacing.xs),
              Text(
                tipo.descricao,
                style:
                    typography.bodyMedium.copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: spacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TFButton(
                    label: 'Editar',
                    leadingIcon: TFIcons.edit,
                    variant: TFButtonVariant.secondary,
                    onPressed: () => onEdit(tipo),
                  ),
                  SizedBox(width: spacing.xs),
                  TFIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'Duplicar',
                    variant: TFIconButtonVariant.subtle,
                    onPressed: () => onDuplicate(tipo),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(tipo),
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
