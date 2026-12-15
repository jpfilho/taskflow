import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../design_system/taskflow_design_system.dart';
import '../models/confirmacao.dart';
import '../models/confirmacao_sap.dart';
import '../services/confirmacao_sap_service.dart';
import '../services/confirmacao_service.dart';
import '../services/sap_robo_sync_service.dart';
import '../utils/responsive.dart';
import 'common/sap_robo_sync_badge.dart';
import 'common/sap_table_style.dart';
import 'confirmacao_form_dialog.dart';
import 'confirmacao_sap_view.dart';

class ConfirmacaoOrdensView extends StatefulWidget {
  final ConfirmacaoService? service;
  final ConfirmacaoSapService? sapService;

  const ConfirmacaoOrdensView({
    super.key,
    this.service,
    this.sapService,
  });

  @override
  State<ConfirmacaoOrdensView> createState() => _ConfirmacaoOrdensViewState();
}

class _ConfirmacaoOrdensViewState extends State<ConfirmacaoOrdensView> {
  ConfirmacaoService? _defaultService;
  ConfirmacaoService get _service =>
      widget.service ?? (_defaultService ??= ConfirmacaoService());

  List<Confirmacao> _confirmacoes = [];
  bool _isLoading = false;
  final Set<String> _deletingIds = {};
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _mobileListScrollController = ScrollController();
  final ScrollController _tableVerticalScrollController = ScrollController();
  final ScrollController _tableHorizontalScrollController = ScrollController();
  Timer? _debounce;
  int _totalCount = 0;
  int _currentPage = 0;
  final int _pageSize = 50;
  ConfirmacaoSap? _selectedSapRow;
  int _roboSyncRefreshSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mobileListScrollController.dispose();
    _tableVerticalScrollController.dispose();
    _tableHorizontalScrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  bool _isLightClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia =
        colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final searchTerm =
          _searchController.text.isNotEmpty ? _searchController.text : null;
      final result = await _service.listWithCount(
        search: searchTerm,
        page: _currentPage,
        pageSize: _pageSize,
      );

      final confirmacoes = result['items'] as List<Confirmacao>;
      final count = result['total'] as int;

      if (confirmacoes.isEmpty && count > 0 && _currentPage > 0) {
        final maxValidPage = (count - 1) ~/ _pageSize;
        if (maxValidPage < _currentPage) {
          _currentPage = maxValidPage;
          await _loadData();
          return;
        }
      }

      if (mounted) {
        setState(() {
          _confirmacoes = confirmacoes;
          _totalCount = count;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Erro ao carregar confirmações: $e');
      if (mounted) {
        final isClaro = _isLightClaroTheme(context);
        final dangerColor = isClaro ? context.tfColors.danger : Colors.red;
        setState(() => _isLoading = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: const Text('Erro ao carregar dados'),
            backgroundColor: dangerColor,
          ),
        );
      }
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _currentPage = 0;
      _loadData();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    _currentPage = 0;
    _loadData();
  }

  Future<void> _showFormDialog({
    Confirmacao? confirmacao,
    ConfirmacaoSap? sapData,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmacaoFormDialog(
        confirmacao: confirmacao,
        sapData: sapData,
        service: widget.service,
        sapService: widget.sapService,
      ),
    );

    if (result == true) {
      _loadData();
    }
  }

  Future<void> _deleteConfirmacao(Confirmacao confirmacao) async {
    final isClaro = _isLightClaroTheme(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => isClaro
          ? _buildClaroDeleteDialog(dialogContext, confirmacao)
          : _buildLegacyDeleteDialog(dialogContext, confirmacao),
    );

    if (confirmed == true) {
      setState(() => _deletingIds.add(confirmacao.id));
      try {
        await _service.delete(confirmacao.id);
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Confirmação excluída com sucesso')),
          );
          await _loadData();
        }
      } catch (e) {
        if (kDebugMode) debugPrint('❌ Erro ao excluir confirmação: $e');
        if (mounted) {
          final dangerColor =
              _isLightClaroTheme(context) ? context.tfColors.danger : Colors.red;
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: const Text('Erro ao excluir confirmação'),
              backgroundColor: dangerColor,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _deletingIds.remove(confirmacao.id));
        }
      }
    }
  }

  Widget _buildLegacyDeleteDialog(
    BuildContext dialogContext,
    Confirmacao confirmacao,
  ) {
    return AlertDialog(
      title: const Text('Confirmar Exclusão'),
      content: Text(
        'Deseja realmente excluir a confirmação da ordem ${confirmacao.ordem ?? "sem número"}?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Excluir'),
        ),
      ],
    );
  }

  Widget _buildClaroDeleteDialog(
    BuildContext dialogContext,
    Confirmacao confirmacao,
  ) {
    final colors = dialogContext.tfColors;
    final typography = dialogContext.tfTypography;
    final spacing = dialogContext.tfSpacing;
    final radius = dialogContext.tfRadius;
    final borders = dialogContext.tfBorders;

    return AlertDialog(
      key: const ValueKey('confirmacao_ordens_delete_dialog'),
      scrollable: true,
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderLg,
        side: borders.sideSubtle(colors.borderDefault),
      ),
      title: Text(
        'Confirmar Exclusão',
        style: typography.sectionTitle.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        'Deseja realmente excluir a confirmação da ordem ${confirmacao.ordem ?? "sem número"}?',
        style: typography.bodyMedium.copyWith(color: colors.textPrimary),
      ),
      actionsOverflowButtonSpacing: spacing.sm,
      actions: [
        TFButton(
          label: 'Cancelar',
          variant: TFButtonVariant.secondary,
          allowMultiline: true,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
        TFButton(
          label: 'Excluir',
          variant: TFButtonVariant.danger,
          allowMultiline: true,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
      ],
    );
  }

  ({String code, TFStatusSeverity severity, String detail})? _parseSapStatus(
    String? rawStatus,
  ) {
    if (rawStatus == null || rawStatus.trim().isEmpty) return null;
    final upper = rawStatus.toUpperCase();
    String? code;
    TFStatusSeverity severity = TFStatusSeverity.neutral;
    if (upper.startsWith('SAP_OK')) {
      code = 'SAP_OK';
      severity = TFStatusSeverity.success;
    } else if (upper.startsWith('SAP_E')) {
      code = 'SAP_E';
      severity = TFStatusSeverity.danger;
    } else if (upper.startsWith('SCRIPT_E')) {
      code = 'SCRIPT_E';
      severity = TFStatusSeverity.danger;
    } else if (upper.startsWith('SAP_W')) {
      code = 'SAP_W';
      severity = TFStatusSeverity.warning;
    } else if (upper.startsWith('SAP_I')) {
      code = 'SAP_I';
      severity = TFStatusSeverity.info;
    }

    if (code == null) return null;
    final detail = rawStatus
        .replaceFirst(RegExp('^$code\\s*\\|?\\s*', caseSensitive: false), '')
        .trim();
    return (code: code, severity: severity, detail: detail);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isClaro = _isLightClaroTheme(context);
    final colors = context.tfColors;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: colors.background,
        body: Column(
          children: [
            if (isClaro) _buildClaroHeader() else _buildLegacyHeader(isMobile),
            if (isClaro) _buildClaroTabBar() else _buildLegacyTabBar(),
            Align(
              alignment: Alignment.centerLeft,
              child: SapRoboSyncBadge(
                tabela: SapRoboTabela.confirmacoes,
                refreshTrigger: _roboSyncRefreshSeq,
                outerPadding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  // Tab 1: Confirmações
                  Column(
                    children: [
                      Expanded(
                        child: _isLoading
                            ? const Center(
                                child: TFLoading(
                                  message: 'Carregando confirmações...',
                                ),
                              )
                            : _totalCount == 0
                            ? _buildEmptyState()
                            : isMobile
                            ? (isClaro
                                  ? _buildClaroMobileList()
                                  : _buildLegacyMobileList())
                            : (isClaro
                                  ? _buildClaroDesktopTable()
                                  : _buildLegacyDesktopTable()),
                      ),
                      if (_totalCount > _pageSize)
                        _buildPagination(isClaro: isClaro),
                    ],
                  ),
                  // Tab 2: SAP (Tabela)
                  ConfirmacaoSapView(
                    service: widget.sapService,
                    showRoboSyncBadge: false,
                    onSelect: (row) {
                      _selectedSapRow = row;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: isClaro
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _showFormDialog(sapData: _selectedSapRow),
                backgroundColor: colors.primary,
                foregroundColor: colors.primaryForeground,
                icon: const Icon(Icons.add),
                label: const Text('Nova Confirmação'),
              ),
      ),
    );
  }

  Widget _buildLegacyTabBar() {
    final colors = context.tfColors;
    return Container(
      color: colors.surface,
      child: TabBar(
        tabs: const [
          Tab(text: 'Confirmações'),
          Tab(text: 'SAP (Tabela)'),
        ],
        labelColor: colors.primary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: colors.primary,
      ),
    );
  }

  Widget _buildClaroTabBar() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompact = MediaQuery.sizeOf(context).width < TFBreakpoints.sm;
    final tabHeight = math.max(46.0, 34.0 * textScale);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: borders.sideSubtle(colors.borderSubtle),
        ),
      ),
      child: TabBar(
        key: const ValueKey('confirmacao_ordens_tab_bar'),
        labelPadding: EdgeInsets.symmetric(
          horizontal: isCompact ? spacing.xs + spacing.xxs : spacing.lg,
        ),
        labelStyle: typography.labelMedium.copyWith(
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: typography.labelMedium.copyWith(
          fontWeight: FontWeight.w500,
        ),
        labelColor: TFPrimitiveColors.navy800,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: TFPrimitiveColors.navy800,
        indicatorWeight: 2.5,
        dividerColor: Colors.transparent,
        tabs: [
          Tab(
            height: tabHeight,
            child: const Text(
              'Confirmações',
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Tab(
            height: tabHeight,
            child: const Text(
              'SAP (Tabela)',
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroHeader() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < TFBreakpoints.sm;
        final stackToolbar =
            isCompact || (constraints.maxWidth < 900 && textScale >= 1.8);

        final searchField = TextField(
          key: const ValueKey('confirmacao_ordens_search_field'),
          controller: _searchController,
          style: typography.bodyMedium.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Buscar por ordem, matrícula ou nome',
            hintStyle: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
            prefixIcon: Icon(Icons.search, color: colors.textSecondary),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Limpar busca',
                    focusColor: colors.focus,
                    hoverColor: colors.hover,
                    icon: Icon(Icons.clear, color: colors.textSecondary),
                    onPressed: _clearSearch,
                  )
                : null,
            filled: true,
            fillColor: colors.surface,
            border: OutlineInputBorder(
              borderRadius: radius.borderSm,
              borderSide: borders.sideSubtle(colors.borderDefault),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius.borderSm,
              borderSide: borders.sideSubtle(colors.borderDefault),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius.borderSm,
              borderSide: borders.sideFocus(colors.borderFocus),
            ),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              vertical: spacing.sm + spacing.xxs,
              horizontal: spacing.md,
            ),
          ),
          onChanged: _onSearchChanged,
        );

        final novaConfirmacaoButton = TFButton(
          key: const ValueKey('confirmacao_ordens_nova_button'),
          label: 'Nova Confirmação',
          leadingIcon: Icons.add,
          variant: TFButtonVariant.primary,
          fullWidth: stackToolbar,
          allowMultiline: true,
          onPressed: () => _showFormDialog(sapData: _selectedSapRow),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: const ValueKey('confirmacao_ordens_claro_header'),
              color: TFPrimitiveColors.navy800,
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? spacing.md : spacing.lg,
                vertical: isCompact ? spacing.xs + spacing.xxs : spacing.md,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.fact_check,
                    size: isCompact ? 20 : 24,
                    color: Colors.white,
                  ),
                  SizedBox(width: isCompact ? spacing.sm : spacing.md),
                  Expanded(
                    child: Text(
                      'Confirmação de Ordens (IW41)',
                      style:
                          (isCompact
                                  ? typography.cardTitle
                                  : typography.pageTitle)
                              .copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    onPressed: () {
                      setState(() => _roboSyncRefreshSeq++);
                      _loadData();
                    },
                    tooltip: 'Atualizar',
                    visualDensity: isCompact
                        ? VisualDensity.compact
                        : VisualDensity.standard,
                  ),
                ],
              ),
            ),
            Container(
              key: const ValueKey('confirmacao_ordens_claro_toolbar'),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? spacing.md : spacing.lg,
                vertical: isCompact ? spacing.sm : spacing.md,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  bottom: borders.sideSubtle(colors.borderSubtle),
                ),
              ),
              child: stackToolbar
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        novaConfirmacaoButton,
                        SizedBox(height: spacing.sm),
                        searchField,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: searchField),
                        SizedBox(width: spacing.md),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.55,
                          ),
                          child: novaConfirmacaoButton,
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLegacyHeader(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check, size: 28, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Confirmação de Ordens (IW41)',
                  style: typography.pageTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: Icon(Icons.refresh, color: colors.textSecondary),
                onPressed: () {
                  setState(() => _roboSyncRefreshSeq++);
                  _loadData();
                },
                tooltip: 'Atualizar',
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            style: typography.bodyMedium.copyWith(color: colors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Buscar por ordem, matrícula ou nome',
              hintStyle: typography.bodyMedium.copyWith(color: colors.textMuted),
              prefixIcon: Icon(Icons.search, color: colors.textSecondary),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: colors.textSecondary),
                      onPressed: _clearSearch,
                    )
                  : null,
              filled: true,
              fillColor: colors.surfaceSecondary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 12,
              ),
            ),
            onChanged: _onSearchChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const TFEmptyState(
      icon: Icons.inbox,
      title: 'Nenhuma confirmação encontrada',
      description:
          'Não há confirmações cadastradas ou correspondentes aos filtros aplicados.',
    );
  }

  Widget _buildClaroMobileList() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrowCard = constraints.maxWidth < 420 || textScale >= 1.5;

        return Scrollbar(
          controller: _mobileListScrollController,
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView.builder(
              key: const ValueKey('confirmacao_ordens_mobile_list'),
              controller: _mobileListScrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(isNarrowCard ? spacing.md : spacing.lg),
              itemCount: _confirmacoes.length,
              itemBuilder: (context, index) {
                final conf = _confirmacoes[index];
                final isConfirmed =
                    conf.confirmacaoFinal == 'S' ||
                    conf.confirmacaoFinal == 'SIM';

                return Padding(
                  padding: EdgeInsets.only(bottom: spacing.md),
                  child: TFCard(
                    variant: TFCardVariant.interactive,
                    onTap: () => _showFormDialog(confirmacao: conf),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                'Ordem: ${conf.ordem ?? "-"}',
                                style: typography.cardTitle.copyWith(
                                  color: TFPrimitiveColors.navy800,
                                  fontWeight: FontWeight.w700,
                                ),
                                softWrap: true,
                              ),
                            ),
                            if (_deletingIds.contains(conf.id))
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              PopupMenuButton<String>(
                                tooltip: 'Mais ações',
                                icon: Icon(
                                  Icons.more_vert,
                                  color: colors.textSecondary,
                                ),
                                itemBuilder: (context) => [
                                  PopupMenuItem<String>(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.edit,
                                          size: 18,
                                          color: colors.primary,
                                        ),
                                        SizedBox(width: spacing.sm),
                                        const Flexible(
                                          child: Text(
                                            'Editar',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.delete,
                                          size: 18,
                                          color: colors.danger,
                                        ),
                                        SizedBox(width: spacing.sm),
                                        Flexible(
                                          child: Text(
                                            'Excluir',
                                            style: TextStyle(
                                              color: colors.danger,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _showFormDialog(confirmacao: conf);
                                  } else if (value == 'delete') {
                                    _deleteConfirmacao(conf);
                                  }
                                },
                              ),
                          ],
                        ),
                        Divider(
                          height: spacing.lg,
                          color: colors.borderSubtle,
                        ),
                        _buildClaroInfoRow(
                          'Operação',
                          '${conf.operacao2 ?? "-"} / ${conf.subOper ?? "-"}',
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Centro Trabalho',
                          conf.centroDeTrabalho,
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Nome',
                          conf.nomes,
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Matrícula',
                          conf.nPessoal,
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Trabalho Real',
                          '${conf.formatTrabReal()} ${conf.unid ?? ""}',
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Início',
                          '${conf.formatDate(conf.datInicioExec)} ${conf.formatTime(conf.horaInicio)}',
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Fim',
                          '${conf.formatDate(conf.datFimExec)} ${conf.formatTime(conf.horaFim)}',
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroInfoRow(
                          'Data Lançamento',
                          conf.formatDate(conf.dataLancamento),
                          isNarrowCard: isNarrowCard,
                        ),
                        _buildClaroMobileStatusRow(
                          conf.status,
                          isNarrowCard: isNarrowCard,
                        ),
                        if (conf.confirmacaoFinal != null)
                          Padding(
                            padding: EdgeInsets.only(top: spacing.sm),
                            child: _buildClaroConfirmacaoFinalPill(
                              label: isConfirmed
                                  ? 'Conf. Final: ${conf.confirmacaoFinal}'
                                  : 'Conf. Parcial (${conf.confirmacaoFinal})',
                              isConfirmed: isConfirmed,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaroInfoRow(
    String label,
    String? value, {
    required bool isNarrowCard,
  }) {
    if (value == null || value == '-') return const SizedBox.shrink();
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (isNarrowCard) {
      return Padding(
        padding: EdgeInsets.only(bottom: spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label:',
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
              softWrap: true,
            ),
            SizedBox(height: spacing.xxs),
            Text(
              value,
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
              softWrap: true,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              '$label:',
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroMobileStatusRow(
    String? rawStatus, {
    required bool isNarrowCard,
  }) {
    if (rawStatus == null || rawStatus.trim().isEmpty || rawStatus == '-') {
      return const SizedBox.shrink();
    }
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final parsed = _parseSapStatus(rawStatus);

    final Widget statusContent = parsed == null
        ? Text(
            rawStatus,
            style: typography.bodySmall.copyWith(color: colors.textPrimary),
            softWrap: true,
          )
        : Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TFStatusBadge(
                label: parsed.code,
                severity: parsed.severity,
                compact: true,
              ),
              if (parsed.detail.isNotEmpty)
                Text(
                  parsed.detail,
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
            ],
          );

    if (isNarrowCard) {
      return Padding(
        padding: EdgeInsets.only(bottom: spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Status:',
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            statusContent,
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              'Status:',
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: statusContent),
        ],
      ),
    );
  }

  Widget _buildClaroConfirmacaoFinalPill({
    required String label,
    required bool isConfirmed,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    final bg = isConfirmed ? colors.successBackground : colors.warningBackground;
    final borderColor = isConfirmed ? colors.success : colors.warning;
    final fg = isConfirmed ? TFPrimitiveColors.green700 : colors.warningForeground;

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xxs + 1,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius.borderXs,
          border: Border.all(color: borderColor.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: typography.micro.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
          ),
          softWrap: true,
        ),
      ),
    );
  }

  Widget _buildLegacyMobileList() {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _confirmacoes.length,
        itemBuilder: (context, index) {
          final conf = _confirmacoes[index];
          final isConfirmed =
              conf.confirmacaoFinal == 'S' || conf.confirmacaoFinal == 'SIM';

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TFCard(
              onTap: () => _showFormDialog(confirmacao: conf),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ordem: ${conf.ordem ?? "-"}',
                          style: typography.cardTitle.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: Icon(Icons.more_vert, color: colors.textSecondary),
                        itemBuilder: (context) => [
                          PopupMenuItem<String>(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, size: 18, color: colors.primary),
                                const SizedBox(width: 8),
                                const Text('Editar'),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete,
                                  size: 18,
                                  color: colors.danger,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Excluir',
                                  style: TextStyle(color: colors.danger),
                                ),
                              ],
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showFormDialog(confirmacao: conf);
                          } else if (value == 'delete') {
                            _deleteConfirmacao(conf);
                          }
                        },
                      ),
                    ],
                  ),
                  Divider(height: 16, color: colors.borderSubtle),
                  _buildLegacyInfoRow(
                    'Operação',
                    '${conf.operacao2 ?? "-"} / ${conf.subOper ?? "-"}',
                  ),
                  _buildLegacyInfoRow('Centro Trabalho', conf.centroDeTrabalho),
                  _buildLegacyInfoRow('Nome', conf.nomes),
                  _buildLegacyInfoRow('Matrícula', conf.nPessoal),
                  _buildLegacyInfoRow(
                    'Trabalho Real',
                    '${conf.formatTrabReal()} ${conf.unid ?? ""}',
                  ),
                  _buildLegacyInfoRow(
                    'Início',
                    '${conf.formatDate(conf.datInicioExec)} ${conf.formatTime(conf.horaInicio)}',
                  ),
                  _buildLegacyInfoRow(
                    'Fim',
                    '${conf.formatDate(conf.datFimExec)} ${conf.formatTime(conf.horaFim)}',
                  ),
                  _buildLegacyInfoRow(
                    'Data Lançamento',
                    conf.formatDate(conf.dataLancamento),
                  ),
                  _buildLegacyInfoRow('Status', conf.status),
                  if (conf.confirmacaoFinal != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TFStatusBadge(
                        label: isConfirmed
                            ? 'Conf. Final: ${conf.confirmacaoFinal}'
                            : 'Conf. Parcial (${conf.confirmacaoFinal})',
                        severity: isConfirmed
                            ? TFStatusSeverity.success
                            : TFStatusSeverity.warning,
                        compact: true,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLegacyInfoRow(String label, String? value) {
    if (value == null || value == '-') return const SizedBox.shrink();
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSapStatusCell(String? rawStatus) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    if (rawStatus == null || rawStatus.trim().isEmpty) {
      return Text(
        '-',
        style: typography.bodySmall.copyWith(color: colors.textDisabled),
      );
    }
    final parsed = _parseSapStatus(rawStatus);
    if (parsed == null) {
      return Text(
        rawStatus,
        style: typography.bodySmall.copyWith(color: colors.textPrimary),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TFStatusBadge(
          label: parsed.code,
          severity: parsed.severity,
          compact: true,
        ),
        if (parsed.detail.isNotEmpty) ...[
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Tooltip(
              message: rawStatus,
              child: Text(
                parsed.detail,
                style: typography.bodySmall.copyWith(color: colors.textPrimary),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<DataColumn> _buildTableColumns(TextStyle headerStyle) {
    return [
      DataColumn(label: Text('Ações', style: headerStyle)),
      DataColumn(label: Text('Ordem', style: headerStyle)),
      DataColumn(label: Text('Operação', style: headerStyle)),
      DataColumn(label: Text('Centro Trabalho', style: headerStyle)),
      DataColumn(label: Text('Nome', style: headerStyle)),
      DataColumn(label: Text('Matrícula', style: headerStyle)),
      DataColumn(numeric: true, label: Text('Trab. Real', style: headerStyle)),
      DataColumn(label: Text('Início', style: headerStyle)),
      DataColumn(label: Text('Fim', style: headerStyle)),
      DataColumn(label: Text('Data Lanç.', style: headerStyle)),
      DataColumn(
        label: Tooltip(
          message:
              'Retorno do processamento SAP IW41 (SAP_OK, SAP_E, SCRIPT_E, SAP_W, SAP_I)',
          child: Text('Status SAP', style: headerStyle),
        ),
      ),
      DataColumn(
        label: Tooltip(
          message:
              'Flag Confirmação Final da IW41 (campo confirmacao_final): SIM encerra a operação no SAP; NAO indica confirmação parcial (pode coexistir com SAP_OK).',
          child: Text('Conf. Final', style: headerStyle),
        ),
      ),
    ];
  }

  List<DataRow> _buildTableRows() {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return _confirmacoes.map((conf) {
      final isConfirmed =
          conf.confirmacaoFinal == 'S' || conf.confirmacaoFinal == 'SIM';

      return DataRow(
        color: SapTableStyle.rowColor(
          context,
          isSelected: false,
          isProgramada: false,
        ),
        cells: [
          DataCell(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.edit,
                    size: 17,
                    color: SapTableStyle.linkColor(context),
                  ),
                  onPressed: () => _showFormDialog(confirmacao: conf),
                  tooltip: 'Editar',
                  visualDensity: VisualDensity.compact,
                ),
                _deletingIds.contains(conf.id)
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        icon: Icon(
                          Icons.delete,
                          size: 17,
                          color: colors.danger,
                        ),
                        onPressed: () => _deleteConfirmacao(conf),
                        tooltip: 'Excluir',
                        visualDensity: VisualDensity.compact,
                      ),
              ],
            ),
          ),
          DataCell(
            Text(
              conf.ordem ?? '-',
              style: typography.bodySmall.copyWith(
                color: SapTableStyle.linkColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DataCell(
            Text(
              '${conf.operacao2 ?? "-"} / ${conf.subOper ?? "-"}',
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(
            Text(
              conf.centroDeTrabalho ?? '-',
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(
            Text(
              conf.nomes ?? '-',
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(
            Text(
              conf.nPessoal ?? '-',
              style: typography.bodySmall.copyWith(color: colors.textSecondary),
            ),
          ),
          DataCell(
            Text(
              '${conf.formatTrabReal()} ${conf.unid ?? ""}',
              style: typography.bodySmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DataCell(
            Text(
              '${conf.formatDate(conf.datInicioExec)} ${conf.formatTime(conf.horaInicio)}',
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(
            Text(
              '${conf.formatDate(conf.datFimExec)} ${conf.formatTime(conf.horaFim)}',
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(
            Text(
              conf.formatDate(conf.dataLancamento),
              style: typography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          DataCell(_buildSapStatusCell(conf.status)),
          DataCell(
            conf.confirmacaoFinal != null
                ? Tooltip(
                    message: isConfirmed
                        ? 'Confirmação Final (SIM): encerra a operação no SAP IW41'
                        : 'Confirmação Parcial (NAO): operação permanece aberta para novos apontamentos no SAP IW41',
                    child: TFStatusBadge(
                      label: conf.confirmacaoFinal!,
                      severity: isConfirmed
                          ? TFStatusSeverity.success
                          : TFStatusSeverity.neutral,
                      compact: true,
                    ),
                  )
                : Text(
                    '-',
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
          ),
        ],
      );
    }).toList();
  }

  Widget _buildClaroDesktopTable() {
    final colors = context.tfColors;
    final headerStyle = SapTableStyle.headerTextStyle(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final headingRowHeight = math.max(
      SapTableStyle.headingRowHeight,
      32.0 * textScale,
    );
    final dataRowMinHeight = math.max(
      SapTableStyle.dataRowMinHeight(context),
      34.0 * textScale,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          color: colors.surface,
          child: Scrollbar(
            controller: _tableHorizontalScrollController,
            thumbVisibility: true,
            interactive: true,
            notificationPredicate: (notification) =>
                notification.metrics.axis == Axis.horizontal,
            child: Scrollbar(
              controller: _tableVerticalScrollController,
              thumbVisibility: true,
              interactive: true,
              notificationPredicate: (notification) =>
                  notification.metrics.axis == Axis.vertical,
              child: SingleChildScrollView(
                key: const ValueKey('confirmacao_ordens_table_vertical_scroll'),
                controller: _tableVerticalScrollController,
                scrollDirection: Axis.vertical,
                child: SingleChildScrollView(
                  key: const ValueKey(
                    'confirmacao_ordens_table_horizontal_scroll',
                  ),
                  controller: _tableHorizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth,
                    ),
                    child: SapTableStyle.wrapDataTable(
                      context,
                      child: DataTable(
                        border: SapTableStyle.tableBorder(context),
                        horizontalMargin: SapTableStyle.horizontalMargin,
                        columnSpacing: SapTableStyle.columnSpacing,
                        headingRowColor: WidgetStateProperty.all(
                          SapTableStyle.headerNavy(context),
                        ),
                        headingRowHeight: headingRowHeight,
                        dataRowMinHeight: dataRowMinHeight,
                        dataRowMaxHeight: double.infinity,
                        dividerThickness: SapTableStyle.dividerThickness,
                        columns: _buildTableColumns(headerStyle),
                        rows: _buildTableRows(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegacyDesktopTable() {
    final colors = context.tfColors;
    final headerStyle = SapTableStyle.headerTextStyle(context);

    return Container(
      color: colors.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: SapTableStyle.wrapDataTable(
            context,
            child: DataTable(
              border: SapTableStyle.tableBorder(context),
              horizontalMargin: SapTableStyle.horizontalMargin,
              columnSpacing: SapTableStyle.columnSpacing,
              headingRowColor: WidgetStateProperty.all(
                SapTableStyle.headerNavy(context),
              ),
              headingRowHeight: SapTableStyle.headingRowHeight,
              dataRowMinHeight: SapTableStyle.dataRowMinHeight(context),
              dataRowMaxHeight: SapTableStyle.dataRowMaxHeight(context),
              dividerThickness: SapTableStyle.dividerThickness,
              columns: _buildTableColumns(headerStyle),
              rows: _buildTableRows(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPagination({required bool isClaro}) {
    final totalPages = (_totalCount / _pageSize).ceil().clamp(1, 999999);
    if (isClaro) {
      return _buildClaroPagination(totalPages);
    }
    return SapTableStyle.compactPaginationBar(
      context,
      currentPage: _currentPage + 1,
      totalPages: totalPages,
      onPrevious: _currentPage > 0
          ? () {
              setState(() => _currentPage--);
              _loadData();
            }
          : null,
      onNext: _currentPage < totalPages - 1
          ? () {
              setState(() => _currentPage++);
              _loadData();
            }
          : null,
    );
  }

  Widget _buildClaroPagination(int totalPages) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final hasPrevious = _currentPage > 0;
    final hasNext = _currentPage < totalPages - 1;

    return Container(
      key: const ValueKey('confirmacao_ordens_pagination_bar'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: borders.sideSubtle(colors.borderDefault),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Página anterior',
            focusColor: colors.focus,
            hoverColor: colors.hover,
            onPressed: hasPrevious
                ? () {
                    setState(() => _currentPage--);
                    _loadData();
                  }
                : null,
            icon: Icon(
              Icons.chevron_left,
              color: hasPrevious
                  ? TFPrimitiveColors.navy800
                  : colors.textDisabled,
            ),
          ),
          Flexible(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: spacing.xs),
              child: Text(
                'Página ${_currentPage + 1} de $totalPages',
                style: typography.labelMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Próxima página',
            focusColor: colors.focus,
            hoverColor: colors.hover,
            onPressed: hasNext
                ? () {
                    setState(() => _currentPage++);
                    _loadData();
                  }
                : null,
            icon: Icon(
              Icons.chevron_right,
              color: hasNext ? TFPrimitiveColors.navy800 : colors.textDisabled,
            ),
          ),
        ],
      ),
    );
  }
}
