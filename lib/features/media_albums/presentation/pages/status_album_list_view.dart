import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/models/status_album.dart';
import '../../data/repositories/status_album_repository.dart';
import 'status_album_form_dialog.dart';

class StatusAlbumListView extends StatefulWidget {
  const StatusAlbumListView({super.key});

  @override
  State<StatusAlbumListView> createState() => _StatusAlbumListViewState();
}

class _StatusAlbumListViewState extends State<StatusAlbumListView> {
  StatusAlbumRepository? _repositoryInstance;
  StatusAlbumRepository get _repository =>
      _repositoryInstance ??= StatusAlbumRepository();
  List<StatusAlbum> _statusAlbums = [];
  List<StatusAlbum> _filteredStatusAlbums = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStatusAlbums();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStatusAlbums() async {
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);
    try {
      final status = await _repository.getAllStatusAlbums();
      if (!mounted || seq != _loadSeq) return;
      final filtered = StatusAlbumListContent.filterStatusAlbums(
        status,
        _searchController.text,
      );
      setState(() {
        _statusAlbums = status;
        _filteredStatusAlbums = filtered;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar status de álbum: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged() {
    setState(() {
      _filteredStatusAlbums = StatusAlbumListContent.filterStatusAlbums(
        _statusAlbums,
        _searchController.text,
      );
    });
  }

  Future<void> _createStatusAlbum() async {
    final result = await showDialog<StatusAlbum>(
      context: context,
      builder: (context) => const StatusAlbumFormDialog(),
    );

    if (result != null) {
      final created = await _repository.createStatusAlbum(result);
      if (created != null) {
        _loadStatusAlbums();
      }
    }
  }

  Future<void> _editStatusAlbum(StatusAlbum statusAlbum) async {
    final result = await showDialog<StatusAlbum>(
      context: context,
      builder: (context) => StatusAlbumFormDialog(statusAlbum: statusAlbum),
    );

    if (result != null) {
      final updated = await _repository.updateStatusAlbum(result.id, result);
      if (updated != null) {
        _loadStatusAlbums();
      }
    }
  }

  Future<void> _deleteStatusAlbum(StatusAlbum statusAlbum) async {
    if (_mutacaoEmAndamento) return;
    final confirmed = await TFModalDialog.confirm(
      context: context,
      title: 'Excluir Status de Álbum',
      message:
          'Tem certeza que deseja excluir o status "${statusAlbum.nome}"?',
      confirmLabel: 'Excluir',
      isDestructive: true,
    );

    if (confirmed == true) {
      _mutacaoEmAndamento = true;
      try {
        final success = await _repository.deleteStatusAlbum(statusAlbum.id);
        if (!mounted) return;
        if (success) {
          await _loadStatusAlbums();
        }
      } catch (e) {
        debugPrint('Erro ao excluir status de álbum: $e');
      } finally {
        _mutacaoEmAndamento = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StatusAlbumListContent(
      hasAnyStatusAlbums: _statusAlbums.isNotEmpty,
      filteredStatusAlbums: _filteredStatusAlbums,
      isLoading: _isLoading,
      searchController: _searchController,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createStatusAlbum,
      onRefresh: _loadStatusAlbums,
      onClearSearch: () => _searchController.clear(),
      onEdit: _editStatusAlbum,
      onDelete: _deleteStatusAlbum,
    );
  }
}

/// Composição visual pura da lista de status de álbuns.
///
/// Reutilizada diretamente por [StatusAlbumListView] sem acoplar estado de
/// repositório, permitindo validar layout responsivo e escalas de texto no
/// Tema Claro preservando integralmente a árvore legada nos temas Escuro e AXIA.
class StatusAlbumListContent extends StatelessWidget {
  final bool hasAnyStatusAlbums;
  final List<StatusAlbum> filteredStatusAlbums;
  final bool isLoading;
  final TextEditingController searchController;
  final VoidCallback onBack;
  final VoidCallback onCreate;
  final VoidCallback onRefresh;
  final VoidCallback onClearSearch;
  final ValueChanged<StatusAlbum> onEdit;
  final ValueChanged<StatusAlbum> onDelete;

  const StatusAlbumListContent({
    super.key,
    required this.hasAnyStatusAlbums,
    required this.filteredStatusAlbums,
    required this.isLoading,
    required this.searchController,
    required this.onBack,
    required this.onCreate,
    required this.onRefresh,
    required this.onClearSearch,
    required this.onEdit,
    required this.onDelete,
  });

  static List<StatusAlbum> filterStatusAlbums(
    List<StatusAlbum> source,
    String rawQuery,
  ) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return List<StatusAlbum>.of(source);
    }
    return source
        .where(
          (status) =>
              status.nome.toLowerCase().contains(query) ||
              (status.descricao?.toLowerCase().contains(query) ?? false),
        )
        .toList();
  }

  static String? normalizedHexColor(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed.toUpperCase();
  }

  static Color _resolveParsedColor(String? raw, Color fallback) {
    final normalized = normalizedHexColor(raw);
    if (normalized == null) {
      return fallback;
    }
    try {
      final clean = normalized.replaceFirst('#', '');
      if (clean.length == 6) {
        return Color(int.parse('0xFF$clean'));
      }
      if (clean.length == 8) {
        return Color(int.parse('0x$clean'));
      }
      return fallback;
    } catch (_) {
      return fallback;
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

  Widget _buildClaroRefreshButton() {
    return TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar',
      variant: TFIconButtonVariant.subtle,
      onPressed: onRefresh,
    );
  }

  Widget _buildColorSwatch(
    BuildContext context, {
    required Color color,
    required double size,
    required String semanticLabel,
  }) {
    final colors = context.tfColors;
    return Semantics(
      label: semanticLabel,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: colors.borderDefault, width: 1.0),
        ),
      ),
    );
  }

  Widget _buildColorTokenItem(
    BuildContext context, {
    required Color color,
    required String label,
    required String semanticLabel,
    required double swatchSize,
    required TextStyle textStyle,
  }) {
    final spacing = context.tfSpacing;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2.0),
          child: _buildColorSwatch(
            context,
            color: color,
            size: swatchSize,
            semanticLabel: semanticLabel,
          ),
        ),
        SizedBox(width: spacing.xs),
        Flexible(
          child: Text(
            label,
            softWrap: true,
            style: textStyle,
          ),
        ),
      ],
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
            final availableWidth =
                math.max(0.0, viewportWidth - (pagePadding * 2));
            final isTightWidth = availableWidth < 400.0;

            final useStackedHeader = isMobile ||
                (viewportWidth < TFBreakpoints.md && textScale >= 1.25) ||
                (viewportWidth < 1200.0 && textScale >= 1.6);
            final useCompactSearch =
                viewportWidth < TFBreakpoints.xs && textScale >= 1.4;
            final useScrollablePage = isMobile ||
                viewportWidth < TFBreakpoints.md ||
                viewportHeight < 700.0 ||
                textScale >= 1.35;
            final showTable = !isMobile;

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
                          message: 'Carregando status de álbuns...',
                        ),
                      ),
                    )
                  else if (filteredStatusAlbums.isEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroEmptyState(),
                      ),
                    )
                  else if (showTable)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding,
                        0,
                        pagePadding,
                        pagePadding,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _buildClaroDesktopTable(
                          context,
                          availableWidth: availableWidth,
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
                        pagePadding,
                      ),
                      sliver: SliverList.separated(
                        itemCount: filteredStatusAlbums.length,
                        separatorBuilder: (context, index) =>
                            SizedBox(height: spacing.sm),
                        itemBuilder: (context, index) => _buildClaroCard(
                          context,
                          filteredStatusAlbums[index],
                          isTightWidth: isTightWidth,
                          textScale: textScale,
                        ),
                      ),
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
                              message: 'Carregando status de álbuns...',
                            ),
                          )
                        : filteredStatusAlbums.isEmpty
                            ? Center(child: _buildClaroEmptyState())
                            : showTable
                                ? _buildClaroDesktopTable(
                                    context,
                                    availableWidth: availableWidth,
                                    textScale: textScale,
                                  )
                                : _buildClaroCardList(
                                    context,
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
    required double viewportWidth,
    required double textScale,
    required bool useStackedHeader,
  }) {
    if (!useStackedHeader) {
      return TFPageHeader(
        title: 'Status de Álbuns de Mídia',
        subtitle:
            'Classificação, badges e regras de conferência para álbuns fotográficos.',
        onBack: onBack,
        primaryAction: TFButton(
          label: 'Novo Status',
          leadingIcon: TFIcons.add,
          allowMultiline: true,
          onPressed: onCreate,
        ),
        secondaryActions: [
          _buildWrapIconButton(_buildClaroRefreshButton()),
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
                      'Status de Álbuns de Mídia',
                      softWrap: true,
                      style: (useCompactTitleStyle
                              ? typography.sectionTitle
                              : typography.pageTitle)
                          .copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'Classificação, badges e regras de conferência para álbuns fotográficos.',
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
                  label: 'Novo Status',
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
                  label: 'Novo Status',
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
                        'Buscar status por nome ou descrição',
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
                    ? 'Digite nome ou descrição'
                    : 'Buscar status por nome ou descrição...',
                prefixIcon: useCompactSearch
                    ? null
                    : Icon(
                        TFIcons.search,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                suffixIcon: (!useCompactSearch && hasQuery)
                    ? Center(
                        widthFactor: 1.0,
                        heightFactor: 1.0,
                        child: _buildWrapIconButton(
                          TFIconButton(
                            icon: TFIcons.close,
                            tooltip: 'Limpar busca',
                            variant: TFIconButtonVariant.standard,
                            iconSize: 16,
                            onPressed: onClearSearch,
                          ),
                        ),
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
                        filteredStatusAlbums.length == 1
                            ? '1 status encontrado'
                            : '${filteredStatusAlbums.length} status encontrados',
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

  Widget _buildClaroEmptyState() {
    final isFilteredEmpty = hasAnyStatusAlbums;
    return TFEmptyState(
      icon: Icons.tune_rounded,
      title: isFilteredEmpty
          ? 'Nenhum status encontrado'
          : 'Nenhum status cadastrado',
      description: isFilteredEmpty
          ? 'Nenhum status corresponde ao termo pesquisado.'
          : 'Cadastre os status para categorizar e conferir fotos de álbuns.',
      action: isFilteredEmpty
          ? TFButton(
              label: 'Limpar Busca',
              leadingIcon: TFIcons.clear,
              variant: TFButtonVariant.secondary,
              allowMultiline: true,
              onPressed: onClearSearch,
            )
          : TFButton(
              label: 'Novo Status',
              leadingIcon: TFIcons.add,
              variant: TFButtonVariant.primary,
              allowMultiline: true,
              onPressed: onCreate,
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
      itemCount: filteredStatusAlbums.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(
        context,
        filteredStatusAlbums[index],
        isTightWidth: isTightWidth,
        textScale: textScale,
      ),
    );
  }

  Widget _buildClaroCardColorMetadata(
    BuildContext context,
    StatusAlbum status,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final fundoHex = normalizedHexColor(status.corFundo);
    final textoHex = normalizedHexColor(status.corTexto);
    final fundoColor = _resolveParsedColor(status.corFundo, status.backgroundColor);
    final textoColor = _resolveParsedColor(status.corTexto, status.textColor);
    final labelStyle = typography.caption.copyWith(color: colors.textSecondary);

    final items = <Widget>[
      if (fundoHex != null)
        _buildColorTokenItem(
          context,
          color: fundoColor,
          label: 'Fundo: $fundoHex',
          semanticLabel: 'Cor de fundo $fundoHex',
          swatchSize: 12.0,
          textStyle: labelStyle,
        ),
      if (textoHex != null)
        _buildColorTokenItem(
          context,
          color: textoColor,
          label: 'Texto: $textoHex',
          semanticLabel: 'Cor do texto $textoHex',
          swatchSize: 12.0,
          textStyle: labelStyle,
        ),
      if (fundoHex == null && textoHex == null)
        _buildColorTokenItem(
          context,
          color: status.backgroundColor,
          label: 'Cor padrão',
          semanticLabel: 'Cor indicativa padrão',
          swatchSize: 12.0,
          textStyle: labelStyle,
        ),
    ];

    return Wrap(
      spacing: spacing.md,
      runSpacing: spacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: items,
    );
  }

  Widget _buildClaroCard(
    BuildContext context,
    StatusAlbum status, {
    required bool isTightWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final stackHeaderBadge = isTightWidth || textScale >= 1.4;
    final fundoHex = normalizedHexColor(status.corFundo);
    final fundoColor = _resolveParsedColor(status.corFundo, status.backgroundColor);

    final leadingSwatch = _buildColorSwatch(
      context,
      color: fundoColor,
      size: 14.0,
      semanticLabel: fundoHex != null
          ? 'Cor indicativa de fundo $fundoHex'
          : 'Cor indicativa padrão',
    );

    final activeBadge = TFStatusBadge(
      label: status.ativo ? 'Ativo' : 'Inativo',
      severity:
          status.ativo ? TFStatusSeverity.success : TFStatusSeverity.neutral,
      compact: true,
    );

    final hasDescription =
        status.descricao != null && status.descricao!.trim().isNotEmpty;

    return TFCard(
      key: ValueKey('claro-status-album-card-${status.id}'),
      variant: TFCardVariant.defaultCard,
      padding: EdgeInsets.symmetric(
        horizontal: isTightWidth ? spacing.md : spacing.base,
        vertical: spacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stackHeaderBadge) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: leadingSwatch,
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    status.nome,
                    softWrap: true,
                    style: typography.cardTitle.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.xs),
            activeBadge,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3.0),
                  child: leadingSwatch,
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    status.nome,
                    softWrap: true,
                    style: typography.cardTitle.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                SizedBox(width: spacing.sm),
                activeBadge,
              ],
            ),
          if (hasDescription) ...[
            SizedBox(height: spacing.xs),
            Text(
              status.descricao!,
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          SizedBox(height: spacing.xs),
          _buildClaroCardColorMetadata(context, status),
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
                    onPressed: () => onEdit(status),
                  ),
                ),
                _buildWrapIconButton(
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir',
                    variant: TFIconButtonVariant.danger,
                    onPressed: () => onDelete(status),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroTableColorCell(
    BuildContext context,
    StatusAlbum status, {
    required bool showLabeledHex,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final fundoHex = normalizedHexColor(status.corFundo);
    final textoHex = normalizedHexColor(status.corTexto);
    final fundoColor = _resolveParsedColor(status.corFundo, status.backgroundColor);
    final textoColor = _resolveParsedColor(status.corTexto, status.textColor);
    final labelStyle = typography.caption.copyWith(color: colors.textSecondary);

    final tooltipParts = <String>[
      if (fundoHex != null) 'Fundo: $fundoHex',
      if (textoHex != null) 'Texto: $textoHex',
      if (fundoHex == null && textoHex == null) 'Cor padrão',
    ];

    final rows = <Widget>[
      if (fundoHex != null)
        _buildColorTokenItem(
          context,
          color: fundoColor,
          label: showLabeledHex ? 'Fundo: $fundoHex' : fundoHex,
          semanticLabel: 'Cor de fundo $fundoHex',
          swatchSize: showLabeledHex ? 14.0 : 12.0,
          textStyle: labelStyle,
        ),
      if (textoHex != null)
        _buildColorTokenItem(
          context,
          color: textoColor,
          label: showLabeledHex ? 'Texto: $textoHex' : textoHex,
          semanticLabel: 'Cor do texto $textoHex',
          swatchSize: showLabeledHex ? 14.0 : 12.0,
          textStyle: labelStyle,
        ),
      if (fundoHex == null && textoHex == null)
        _buildColorTokenItem(
          context,
          color: status.backgroundColor,
          label: showLabeledHex ? 'Cor padrão' : 'Padrão',
          semanticLabel: 'Cor indicativa padrão',
          swatchSize: showLabeledHex ? 14.0 : 12.0,
          textStyle: labelStyle,
        ),
    ];

    return Tooltip(
      message: tooltipParts.join(' • '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) SizedBox(height: spacing.xxs),
            rows[i],
          ],
        ],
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
    final useCompactTable = textScale > 1.2;
    final showLabeledHex = availableWidth >= TFBreakpoints.md && textScale <= 1.2;

    final double corColumnWidth = showLabeledHex
        ? 208.0
        : (textScale >= 1.8
            ? 184.0
            : (textScale > 1.2 ? 158.0 : 132.0));
    final double ativoColumnWidth = textScale >= 1.8
        ? 176.0
        : (textScale > 1.2 ? 142.0 : 124.0);
    final double acoesColumnWidth = useCompactTable ? 112.0 : 124.0;

    Widget buildHeaderLabel(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TFDataTable<StatusAlbum>(
      items: filteredStatusAlbums,
      zebra: true,
      densityMode: useCompactTable ? TFDensityMode.compact : null,
      columns: [
        TFDataColumn<StatusAlbum>(
          id: 'cor',
          label: buildHeaderLabel('Cor'),
          width: corColumnWidth,
          cellBuilder: (context, status) => _buildClaroTableColorCell(
            context,
            status,
            showLabeledHex: showLabeledHex,
          ),
        ),
        TFDataColumn<StatusAlbum>(
          id: 'nome',
          label: buildHeaderLabel('Nome do Status'),
          cellBuilder: (context, status) => Text(
            status.nome,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<StatusAlbum>(
          id: 'descricao',
          label: buildHeaderLabel('Descrição'),
          cellBuilder: (context, status) {
            final hasDesc =
                status.descricao != null && status.descricao!.trim().isNotEmpty;
            return Text(
              hasDesc ? status.descricao! : '—',
              softWrap: true,
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            );
          },
        ),
        TFDataColumn<StatusAlbum>(
          id: 'ativo',
          label: buildHeaderLabel('Ativo'),
          width: ativoColumnWidth,
          cellBuilder: (context, status) => TFStatusBadge(
            label: status.ativo ? 'Ativo' : 'Inativo',
            severity: status.ativo
                ? TFStatusSeverity.success
                : TFStatusSeverity.neutral,
            compact: true,
          ),
        ),
        TFDataColumn<StatusAlbum>(
          id: 'acoes',
          label: buildHeaderLabel('Ações'),
          width: acoesColumnWidth,
          alignment: Alignment.centerRight,
          cellBuilder: (context, status) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildWrapIconButton(
                TFIconButton(
                  icon: TFIcons.edit,
                  tooltip: 'Editar Status',
                  variant: TFIconButtonVariant.standard,
                  onPressed: () => onEdit(status),
                ),
              ),
              SizedBox(width: spacing.xs),
              _buildWrapIconButton(
                TFIconButton(
                  icon: TFIcons.delete,
                  tooltip: 'Excluir Status',
                  variant: TFIconButtonVariant.danger,
                  onPressed: () => onDelete(status),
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

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            TFPageHeader(
              title: 'Status de Álbuns de Mídia',
              subtitle:
                  'Classificação, badges e regras de conferência para álbuns fotográficos.',
              onBack: onBack,
              primaryAction: TFButton(
                label: 'Novo Status',
                leadingIcon: TFIcons.add,
                onPressed: onCreate,
              ),
              secondaryActions: [
                TFIconButton(
                  icon: TFIcons.refresh,
                  tooltip: 'Atualizar',
                  onPressed: onRefresh,
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.xs,
              ),
              child: TFTextField(
                controller: searchController,
                hint: 'Buscar status por nome ou descrição...',
                prefixIcon: Icon(
                  TFIcons.search,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.md),
                child: _buildLegacyContent(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacyContent(BuildContext context) {
    final spacing = context.tfSpacing;

    if (isLoading) {
      return const Center(
        child: TFLoading(message: 'Carregando status de álbuns...'),
      );
    }

    if (filteredStatusAlbums.isEmpty) {
      return Center(
        child: TFEmptyState(
          title: searchController.text.isNotEmpty
              ? 'Nenhum status encontrado'
              : 'Nenhum status cadastrado',
          description: searchController.text.isNotEmpty
              ? 'Nenhum status corresponde ao termo pesquisado.'
              : 'Cadastre os status para categorizar e conferir fotos de álbuns.',
          icon: Icons.tune_rounded,
          action: TFButton(
            label: 'Novo Status',
            leadingIcon: TFIcons.add,
            onPressed: onCreate,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= TFBreakpoints.sm;

        if (!isDesktop) {
          // Lista mobile
          return ListView.separated(
            padding: EdgeInsets.symmetric(vertical: spacing.xs),
            itemCount: filteredStatusAlbums.length,
            separatorBuilder: (context, index) => SizedBox(height: spacing.xs),
            itemBuilder: (context, index) {
              final s = filteredStatusAlbums[index];
              return TFCard(
                padding: EdgeInsets.all(spacing.sm),
                child: Row(
                  children: [
                    _legacyColorPreview(s),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.nome,
                            style: context.tfTypography.bodyMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: context.tfColors.textPrimary,
                            ),
                          ),
                          if (s.descricao != null && s.descricao!.isNotEmpty)
                            Text(
                              s.descricao!,
                              style: context.tfTypography.caption.copyWith(
                                color: context.tfColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar',
                      onPressed: () => onEdit(s),
                    ),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir',
                      onPressed: () => onDelete(s),
                    ),
                  ],
                ),
              );
            },
          );
        }

        // Tabela Desktop
        return TFDataTable<StatusAlbum>(
          columns: [
            TFDataColumn.text(
              id: 'cor',
              title: 'Cor',
              width: 80,
              cellBuilder: (context, s) => _legacyColorPreview(s),
            ),
            TFDataColumn.text(
              id: 'nome',
              title: 'Nome do Status',
              cellBuilder: (context, s) => Text(
                s.nome,
                style: context.tfTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.tfColors.textPrimary,
                ),
              ),
            ),
            TFDataColumn.text(
              id: 'descricao',
              title: 'Descrição',
              cellBuilder: (context, s) => Text(
                s.descricao ?? '—',
                style: context.tfTypography.bodySmall.copyWith(
                  color: context.tfColors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TFDataColumn.text(
              id: 'ativo',
              title: 'Ativo',
              width: 90,
              cellBuilder: (context, s) => Icon(
                s.ativo ? TFIcons.success : Icons.cancel_outlined,
                color: s.ativo
                    ? context.tfColors.success
                    : context.tfColors.textSecondary,
                size: 18,
              ),
            ),
            TFDataColumn.text(
              id: 'acoes',
              title: 'Ações',
              width: 130,
              cellBuilder: (context, s) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TFIconButton(
                    icon: TFIcons.edit,
                    tooltip: 'Editar Status',
                    onPressed: () => onEdit(s),
                  ),
                  TFIconButton(
                    icon: TFIcons.delete,
                    tooltip: 'Excluir Status',
                    onPressed: () => onDelete(s),
                  ),
                ],
              ),
            ),
          ],
          items: filteredStatusAlbums,
        );
      },
    );
  }

  Widget _legacyColorPreview(StatusAlbum s) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: s.backgroundColor,
        borderRadius: TFRadius.borderRadiusFull,
      ),
      child: Text(
        s.nome,
        style: TextStyle(
          color: s.textColor,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
