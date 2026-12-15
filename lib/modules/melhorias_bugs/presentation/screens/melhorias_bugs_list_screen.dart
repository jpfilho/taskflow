import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/melhoria_bug.dart';
import '../../../../models/versao.dart';
import '../../../../services/auth_service_simples.dart';
import '../../../../services/melhorias_bugs_service.dart';
import '../widgets/melhoria_bug_card.dart';
import '../widgets/melhoria_bug_form_dialog.dart';

class MelhoriasBugsListScreen extends StatefulWidget {
  final Future<List<Versao>> Function()? loadVersoes;
  final Future<List<MelhoriaBug>> Function({
    String? status,
    String? tipo,
    bool ativosApenas,
  })? loadItems;
  final Future<MelhoriaBug> Function(MelhoriaBug item)? saveItem;
  final bool? isProgramadorOverride;
  final Future<MelhoriaBug?> Function(
    BuildContext context,
    MelhoriaBug? item,
    List<Versao> versoes,
  )? openFormOverride;

  const MelhoriasBugsListScreen({
    super.key,
    this.loadVersoes,
    this.loadItems,
    this.saveItem,
    this.isProgramadorOverride,
    this.openFormOverride,
  });

  @override
  State<MelhoriasBugsListScreen> createState() => _MelhoriasBugsListScreenState();
}

class _MelhoriasBugsListScreenState extends State<MelhoriasBugsListScreen> {
  MelhoriasBugsService? _serviceInstance;
  AuthServiceSimples? _authServiceInstance;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  List<MelhoriaBug> _items = [];
  List<Versao> _versoes = [];
  bool _loading = true;
  String? _errorMessage;
  String? _filtroStatus;
  String? _filtroTipo;
  String? _filtroPrazo; // null | 'sem_prazo' | 'vencidos' | 'proximos'
  bool _apenasAtivos = true;
  String _searchTerm = '';

  // Controles de layout
  bool _mostrarMetricas = false; // Recolhido por padrão para dar foco total às solicitações
  bool _alertaProgramadorFechado = false;
  String _modoVisualizacao = 'tabela'; // 'tabela' ou 'cards'

  MelhoriasBugsService get _service =>
      _serviceInstance ??= MelhoriasBugsService();

  AuthServiceSimples get _authService =>
      _authServiceInstance ??= AuthServiceSimples();

  bool get _isProgramador {
    if (widget.isProgramadorOverride != null) {
      return widget.isProgramadorOverride!;
    }
    final user = _authService.currentUser;
    if (user == null) return false;
    final email = user.email.toLowerCase().trim();
    return email == 'jpfilho@axia.com.br' || user.isRoot;
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  double _effectiveTextScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No mobile, forçar modo cards
    if (TFBreakpoints.isMobile(context) && _modoVisualizacao == 'tabela') {
      _modoVisualizacao = 'cards';
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final versoes = widget.loadVersoes != null
          ? await widget.loadVersoes!()
          : await _service.getVersoes();
      final items = widget.loadItems != null
          ? await widget.loadItems!(
              status: _filtroStatus,
              tipo: _filtroTipo,
              ativosApenas: _apenasAtivos,
            )
          : await _service.getMelhoriasBugs(
              status: _filtroStatus,
              tipo: _filtroTipo,
              ativosApenas: _apenasAtivos,
            );
      if (mounted) {
        setState(() {
          _versoes = versoes;
          _items = items;
          _loading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _errorMessage = '$e';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar itens: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  List<MelhoriaBug> get _filteredItems {
    var list = _items;

    // Filtro por prazo
    if (_filtroPrazo == 'sem_prazo') {
      list = list.where((i) => i.prazo == null && i.isAberta).toList();
    } else if (_filtroPrazo == 'vencidos') {
      list = list.where((i) => i.isPrazoVencido).toList();
    } else if (_filtroPrazo == 'proximos') {
      list = list.where((i) => i.isPrazoProximo).toList();
    }

    final term = _searchTerm.trim().toLowerCase();
    if (term.isEmpty) return list;

    return list.where((item) {
      final matchTitle = item.titulo.toLowerCase().contains(term);
      final matchDesc = item.descricao?.toLowerCase().contains(term) ?? false;
      return matchTitle || matchDesc;
    }).toList();
  }

  void _openForm([MelhoriaBug? item]) async {
    final result = widget.openFormOverride != null
        ? await widget.openFormOverride!(context, item, _versoes)
        : await showDialog<MelhoriaBug>(
            context: context,
            builder: (ctx) => MelhoriaBugFormDialog(
              initial: item,
              versoes: _versoes,
              onSave: (mb) => widget.saveItem != null
                  ? widget.saveItem!(mb)
                  : _service.saveMelhoriaBug(mb),
            ),
          );
    if (result != null && mounted) _load();
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
    bool isCompact = false,
    bool expandText = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isClaro = _isClaroTheme(context);

    final textColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: typography.bodyMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
          ),
        ),
        Text(
          label,
          style: typography.caption.copyWith(
            color: colors.textSecondary,
            fontSize: 11,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return TFCard(
      variant: onTap != null ? TFCardVariant.interactive : TFCardVariant.defaultCard,
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 16,
        vertical: isCompact ? 8 : 10,
      ),
      child: Row(
        mainAxisSize: expandText ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isClaro ? 0.1 : 0.12),
              borderRadius: BorderRadius.circular(TFRadius.r8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          if (expandText) Flexible(child: textColumn) else textColumn,
        ],
      ),
    );
  }

  Widget _buildProgramadorAlertBanner(BuildContext context) {
    if (!_isProgramador || _alertaProgramadorFechado) return const SizedBox.shrink();

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;

    final itensAguardando = _items.where((i) => i.status == 'BACKLOG').length;
    final itensSemPrazo = _items.where((i) => i.prazo == null && i.isAberta).length;
    final itensVencidos = _items.where((i) => i.isPrazoVencido).length;
    final itensProximos = _items.where((i) => i.isPrazoProximo).length;

    final totalPendencias = itensAguardando + itensSemPrazo + itensVencidos;
    if (totalPendencias == 0 && itensProximos == 0) return const SizedBox.shrink();

    final primaryAccent = isClaro ? TFPrimitiveColors.navy800 : colors.primary;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 8),
      child: Container(
        key: const Key('melhorias_bugs_programador_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isClaro
              ? (itensVencidos > 0
                  ? colors.surface
                  : TFPrimitiveColors.navy50.withValues(alpha: 0.7))
              : colors.surfaceSecondary,
          borderRadius: BorderRadius.circular(isClaro ? 10 : TFRadius.r8),
          border: Border.all(
            color: itensVencidos > 0
                ? colors.danger.withValues(alpha: 0.35)
                : primaryAccent.withValues(alpha: isClaro ? 0.22 : 0.25),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.notifications_active_rounded,
              color: itensVencidos > 0 ? colors.danger : primaryAccent,
              size: 18,
            ),
            const SizedBox(width: 8),
            if (!isMobile) ...[
              Text(
                'Pendências:',
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (itensVencidos > 0) ...[
                      _buildAlertChip(
                        label: '$itensVencidos vencidos',
                        color: colors.danger,
                        icon: Icons.error_outline_rounded,
                        selected: _filtroPrazo == 'vencidos',
                        onTap: () {
                          setState(() {
                            _filtroPrazo = _filtroPrazo == 'vencidos' ? null : 'vencidos';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (itensSemPrazo > 0) ...[
                      _buildAlertChip(
                        label: '$itensSemPrazo sem prazo',
                        color: colors.warning,
                        icon: Icons.calendar_today_outlined,
                        selected: _filtroPrazo == 'sem_prazo',
                        onTap: () {
                          setState(() {
                            _filtroPrazo = _filtroPrazo == 'sem_prazo' ? null : 'sem_prazo';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (itensProximos > 0) ...[
                      _buildAlertChip(
                        label: '$itensProximos vencendo logo',
                        color: colors.info,
                        icon: Icons.access_time_rounded,
                        selected: _filtroPrazo == 'proximos',
                        onTap: () {
                          setState(() {
                            _filtroPrazo = _filtroPrazo == 'proximos' ? null : 'proximos';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (itensAguardando > 0) ...[
                      _buildAlertChip(
                        label: '$itensAguardando em análise',
                        color: primaryAccent,
                        icon: Icons.pending_actions_rounded,
                        selected: _filtroStatus == 'BACKLOG',
                        onTap: () {
                          setState(() {
                            _filtroStatus = _filtroStatus == 'BACKLOG' ? null : 'BACKLOG';
                          });
                          _load();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.close,
                size: 16,
                color: isClaro ? TFPrimitiveColors.navy800 : colors.textSecondary,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'Ocultar avisos',
              onPressed: () {
                setState(() => _alertaProgramadorFechado = true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertChip({
    required String label,
    required Color color,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final typography = context.tfTypography;
    final isClaro = _isClaroTheme(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TFRadius.r8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: isClaro ? 0.2 : 0.25)
              : (isClaro ? Colors.white : color.withValues(alpha: 0.1)),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(
            color: selected
                ? color
                : (isClaro ? color.withValues(alpha: 0.3) : Colors.transparent),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: typography.caption.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricasPanel(BuildContext context) {
    final colors = context.tfColors;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;

    final totalItems = _items.length;
    final bugsCriticos = _items.where((i) => i.tipo == kTipoBug && i.prioridade == 'CRITICA').length;
    final sugestoes = _items.where((i) => i.tipo == kTipoMelhoria).length;
    final roadmapCount = _versoes.length;
    final totalColor = isClaro ? TFPrimitiveColors.navy800 : colors.primary;

    if (isMobile) {
      return Padding(
        key: const Key('melhorias_bugs_metricas_panel'),
        padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildStatCard(
                label: 'Total Listado',
                value: totalItems.toString(),
                icon: Icons.analytics_outlined,
                color: totalColor,
                isCompact: true,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                label: 'Bugs Críticos',
                value: bugsCriticos.toString(),
                icon: Icons.bug_report_outlined,
                color: colors.danger,
                isCompact: true,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                label: 'Sugestões',
                value: sugestoes.toString(),
                icon: Icons.lightbulb_outline,
                color: colors.warning,
                isCompact: true,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                label: 'Roadmap',
                value: roadmapCount.toString(),
                icon: Icons.map_outlined,
                color: colors.info,
                isCompact: true,
              ),
            ],
          ),
        ),
      );
    }

    // No desktop/tablet: 2×2 quando compacto/escalado, 1×4 em telas largas
    return Padding(
      key: const Key('melhorias_bugs_metricas_panel'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final useTwoByTwo = constraints.maxWidth < 980 || textScale >= 1.35;
          final totalCard = _buildStatCard(
            label: 'Total Listado',
            value: totalItems.toString(),
            icon: Icons.analytics_outlined,
            color: totalColor,
            expandText: true,
          );
          final bugsCard = _buildStatCard(
            label: 'Bugs Críticos',
            value: bugsCriticos.toString(),
            icon: Icons.bug_report_outlined,
            color: colors.danger,
            expandText: true,
          );
          final sugestoesCard = _buildStatCard(
            label: 'Sugestões',
            value: sugestoes.toString(),
            icon: Icons.lightbulb_outline,
            color: colors.warning,
            expandText: true,
          );
          final roadmapCard = _buildStatCard(
            label: 'Versões Roadmap',
            value: roadmapCount.toString(),
            icon: Icons.map_outlined,
            color: colors.info,
            expandText: true,
          );

          if (useTwoByTwo) {
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: totalCard),
                    const SizedBox(width: 10),
                    Expanded(child: bugsCard),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: sugestoesCard),
                    const SizedBox(width: 10),
                    Expanded(child: roadmapCard),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: totalCard),
              const SizedBox(width: 10),
              Expanded(child: bugsCard),
              const SizedBox(width: 10),
              Expanded(child: sugestoesCard),
              const SizedBox(width: 10),
              Expanded(child: roadmapCard),
            ],
          );
        },
      ),
    );
  }

  Widget _buildIndicadoresButton({
    required BuildContext context,
    required TFSemanticColors colors,
    required bool isClaro,
  }) {
    final button = IconButton(
      key: const Key('melhorias_bugs_indicadores_btn'),
      icon: Icon(
        _mostrarMetricas ? Icons.dashboard_rounded : Icons.dashboard_outlined,
        size: 20,
        color: isClaro
            ? (_mostrarMetricas ? Colors.white : TFPrimitiveColors.navy800)
            : (_mostrarMetricas ? colors.primary : colors.textSecondary),
      ),
      tooltip: _mostrarMetricas ? 'Ocultar indicadores' : 'Exibir indicadores',
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      onPressed: () {
        setState(() => _mostrarMetricas = !_mostrarMetricas);
      },
    );

    if (!isClaro) return button;

    return Container(
      key: const Key('melhorias_bugs_claro_indicadores_shell'),
      decoration: BoxDecoration(
        color: _mostrarMetricas
            ? TFPrimitiveColors.navy800
            : TFPrimitiveColors.navy50,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(
          color: _mostrarMetricas
              ? TFPrimitiveColors.navy800
              : TFPrimitiveColors.navy800.withValues(alpha: 0.22),
        ),
      ),
      child: button,
    );
  }

  Widget _buildViewModeSwitcher({
    required BuildContext context,
    required TFSemanticColors colors,
    required bool isClaro,
  }) {
    final isTabela = _modoVisualizacao == 'tabela';
    final isCards = _modoVisualizacao == 'cards';

    return Container(
      key: const Key('melhorias_bugs_view_switcher'),
      padding: isClaro ? const EdgeInsets.all(2) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: isClaro ? TFPrimitiveColors.navy50 : colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(
          color: isClaro
              ? TFPrimitiveColors.navy800.withValues(alpha: 0.18)
              : colors.borderSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: isClaro && isTabela
                ? BoxDecoration(
                    color: TFPrimitiveColors.navy800,
                    borderRadius: BorderRadius.circular(6),
                  )
                : null,
            child: IconButton(
              icon: Icon(
                Icons.table_rows_rounded,
                size: 18,
                color: isClaro
                    ? (isTabela
                        ? Colors.white
                        : TFPrimitiveColors.navy800.withValues(alpha: 0.7))
                    : (isTabela ? colors.primary : colors.textSecondary),
              ),
              tooltip: 'Visualização em Tabela',
              onPressed: () => setState(() => _modoVisualizacao = 'tabela'),
            ),
          ),
          Container(
            decoration: isClaro && isCards
                ? BoxDecoration(
                    color: TFPrimitiveColors.navy800,
                    borderRadius: BorderRadius.circular(6),
                  )
                : null,
            child: IconButton(
              icon: Icon(
                Icons.grid_view_rounded,
                size: 18,
                color: isClaro
                    ? (isCards
                        ? Colors.white
                        : TFPrimitiveColors.navy800.withValues(alpha: 0.7))
                    : (isCards ? colors.primary : colors.textSecondary),
              ),
              tooltip: 'Visualização em Cards',
              onPressed: () => setState(() => _modoVisualizacao = 'cards'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final count = _filteredItems.length;
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 12, horizontalPad, 8),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final useStackedHeader =
              isMobile || constraints.maxWidth < 900 || textScale >= 1.35;

          final titleWidget = Text(
            'Central de Evolução',
            style: (isMobile ? typography.sectionTitle : typography.pageTitle).copyWith(
              color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
            softWrap: true,
          );

          final countBadge = Container(
            key: const Key('melhorias_bugs_count_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: isClaro
                  ? TFPrimitiveColors.navy800
                  : colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(TFRadius.r8),
            ),
            child: Text(
              '$count',
              style: typography.caption.copyWith(
                color: isClaro ? Colors.white : colors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          );

          final indicadoresButton = _buildIndicadoresButton(
            context: ctx,
            colors: colors,
            isClaro: isClaro,
          );

          final viewSwitcher = !isMobile
              ? _buildViewModeSwitcher(
                  context: ctx,
                  colors: colors,
                  isClaro: isClaro,
                )
              : null;

          final reportarButton = FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TFButton(
              key: const Key('melhorias_bugs_reportar_btn'),
              label: isMobile ? 'Reportar' : 'Reportar Item',
              leadingIcon: Icons.add_rounded,
              onPressed: () => _openForm(),
            ),
          );

          final Widget content;
          if (useStackedHeader) {
            content = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    titleWidget,
                    countBadge,
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    indicadoresButton,
                    if (viewSwitcher != null) viewSwitcher,
                    reportarButton,
                  ],
                ),
              ],
            );
          } else {
            content = Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(child: titleWidget),
                      const SizedBox(width: 8),
                      countBadge,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                indicadoresButton,
                if (viewSwitcher != null) ...[
                  const SizedBox(width: 8),
                  viewSwitcher,
                ],
                const SizedBox(width: 12),
                reportarButton,
              ],
            );
          }

          if (!isClaro) {
            return content;
          }

          return Container(
            key: const Key('melhorias_bugs_claro_header_surface'),
            padding: EdgeInsets.symmetric(
              horizontal: isMobile && textScale >= 1.5 ? 12 : 16,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TFPrimitiveColors.navy800.withValues(alpha: 0.16),
              ),
              boxShadow: [
                BoxShadow(
                  color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: content,
          );
        },
      ),
    );
  }

  Widget _buildFiltrosBar(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;
    final activeChipColor = isClaro ? TFPrimitiveColors.navy800 : colors.primary;

    final searchField = TFTextField(
      controller: _searchController,
      hint: 'Buscar por título ou descrição...',
      prefixIcon: Icon(
        Icons.search,
        color: isClaro ? TFPrimitiveColors.navy800 : colors.textSecondary,
        size: 20,
      ),
      suffixIcon: _searchTerm.isNotEmpty
          ? IconButton(
              icon: Icon(Icons.clear, color: colors.textSecondary, size: 18),
              tooltip: 'Limpar busca',
              onPressed: () {
                _searchController.clear();
                setState(() => _searchTerm = '');
              },
            )
          : null,
      onChanged: (val) => setState(() => _searchTerm = val),
    );

    final tipoDropdown = TFDropdown<String?>(
      label: 'Tipo',
      value: _filtroTipo,
      items: const [null, kTipoBug, kTipoMelhoria],
      displayText: (v) {
        if (v == null) return 'Todos os Tipos';
        return v == kTipoBug ? 'Bugs' : 'Melhorias';
      },
      onChanged: (v) {
        setState(() => _filtroTipo = v);
        _load();
      },
    );

    final statusDropdown = TFDropdown<String?>(
      label: 'Status',
      value: _filtroStatus,
      items: [null, ...kMelhoriasBugsStatusCodes],
      displayText: (v) {
        if (v == null) return 'Todos os Status';
        return melhoriaBugStatusLabel(v);
      },
      onChanged: (v) {
        setState(() => _filtroStatus = v);
        _load();
      },
    );

    final hasActiveFilters = _searchTerm.isNotEmpty ||
        _filtroTipo != null ||
        _filtroStatus != null ||
        _filtroPrazo != null;

    void clearAllFilters() {
      _searchController.clear();
      setState(() {
        _searchTerm = '';
        _filtroTipo = null;
        _filtroStatus = null;
        _filtroPrazo = null;
        _apenasAtivos = true;
      });
      _load();
    }

    final chipsRow = SingleChildScrollView(
      key: const Key('melhorias_bugs_filter_chips_scroll'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(
            label: 'Apenas Ativos',
            selected: _apenasAtivos,
            selectedColor: activeChipColor,
            onSelected: (v) {
              setState(() => _apenasAtivos = v);
              _load();
            },
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: 'Sem Prazo',
            selected: _filtroPrazo == 'sem_prazo',
            selectedColor: colors.warning,
            onSelected: (v) => setState(() => _filtroPrazo = v ? 'sem_prazo' : null),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: 'Vencidos',
            selected: _filtroPrazo == 'vencidos',
            selectedColor: colors.danger,
            onSelected: (v) => setState(() => _filtroPrazo = v ? 'vencidos' : null),
          ),
          const SizedBox(width: 6),
          _buildFilterChip(
            label: isMobile ? 'Vencendo logo' : 'Vencendo em breve',
            selected: _filtroPrazo == 'proximos',
            selectedColor: colors.info,
            onSelected: (v) => setState(() => _filtroPrazo = v ? 'proximos' : null),
          ),
          if (hasActiveFilters) ...[
            SizedBox(width: isMobile ? 8 : 12),
            if (isMobile)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: isClaro ? TFPrimitiveColors.navy800 : colors.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: clearAllFilters,
                child: const Text('Limpar', style: TextStyle(fontSize: 12)),
              )
            else
              TextButton.icon(
                icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                label: const Text('Limpar Filtros'),
                style: TextButton.styleFrom(
                  foregroundColor: isClaro ? TFPrimitiveColors.navy800 : colors.textSecondary,
                  textStyle: typography.caption.copyWith(fontWeight: FontWeight.bold),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                onPressed: clearAllFilters,
              ),
          ],
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, isMobile ? 8 : 12),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final Widget body;
          if (!isMobile) {
            final useTwoRowDesktopFilters =
                constraints.maxWidth < 960 || textScale >= 1.35;
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (useTwoRowDesktopFilters) ...[
                  searchField,
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: tipoDropdown),
                      const SizedBox(width: 10),
                      Expanded(child: statusDropdown),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(child: searchField),
                      const SizedBox(width: 10),
                      SizedBox(width: 170, child: tipoDropdown),
                      const SizedBox(width: 10),
                      SizedBox(width: 190, child: statusDropdown),
                    ],
                  ),
                const SizedBox(height: 8),
                chipsRow,
              ],
            );
          } else {
            final stackDropdowns =
                constraints.maxWidth < 400 || textScale >= 1.4;
            body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchField,
                const SizedBox(height: 8),
                if (stackDropdowns) ...[
                  tipoDropdown,
                  const SizedBox(height: 8),
                  statusDropdown,
                ] else
                  Row(
                    children: [
                      Expanded(child: tipoDropdown),
                      const SizedBox(width: 8),
                      Expanded(child: statusDropdown),
                    ],
                  ),
                const SizedBox(height: 8),
                chipsRow,
              ],
            );
          }

          if (!isClaro) return body;

          return Container(
            key: const Key('melhorias_bugs_claro_filters_surface'),
            padding: EdgeInsets.all(isMobile && textScale >= 1.5 ? 10 : 12),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
              ),
            ),
            child: body,
          );
        },
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required Color selectedColor,
    required ValueChanged<bool> onSelected,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isClaro = _isClaroTheme(context);

    return FilterChip(
      label: Text(label),
      selected: selected,
      backgroundColor: isClaro ? colors.surface : null,
      selectedColor: selectedColor.withValues(alpha: isClaro ? 0.14 : 0.15),
      checkmarkColor: selectedColor,
      side: isClaro
          ? BorderSide(
              color: selected
                  ? selectedColor.withValues(alpha: 0.55)
                  : colors.borderDefault,
            )
          : null,
      visualDensity: VisualDensity.compact,
      labelStyle: typography.caption.copyWith(
        color: selected
            ? selectedColor
            : (isClaro ? TFPrimitiveColors.navy900 : colors.textSecondary),
        fontWeight: selected
            ? FontWeight.bold
            : (isClaro ? FontWeight.w500 : FontWeight.normal),
        fontSize: 12,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      onSelected: onSelected,
    );
  }

  Widget _buildSafeCellBadge(Widget badge) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: badge,
    );
  }

  List<TFDataColumn<MelhoriaBug>> _buildTableColumns(
    BuildContext context, {
    double scale = 1.0,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isClaro = _isClaroTheme(context);

    Widget headerLabel(String text) {
      if (!isClaro) return Text(text);
      return Text(
        text,
        style: typography.caption.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return [
      TFDataColumn<MelhoriaBug>(
        id: 'tipo',
        label: headerLabel('Tipo'),
        width: 110 * scale,
        cellBuilder: (ctx, item) {
          final isBug = item.tipo == kTipoBug;
          return _buildSafeCellBadge(
            TFStatusBadge(
              label: isBug ? 'BUG' : 'MELHORIA',
              severity: isBug ? TFStatusSeverity.danger : TFStatusSeverity.info,
              icon: isBug ? Icons.bug_report_outlined : Icons.lightbulb_outline,
              compact: true,
            ),
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'prioridade',
        label: headerLabel('Prioridade'),
        width: 120 * scale,
        cellBuilder: (ctx, item) {
          if (item.prioridade == null || item.prioridade!.isEmpty) {
            return Text('—', style: typography.caption.copyWith(color: colors.textMuted));
          }
          final p = item.prioridade!;
          final severity = p == 'CRITICA'
              ? TFStatusSeverity.danger
              : p == 'ALTA'
                  ? TFStatusSeverity.warning
                  : p == 'MEDIA'
                      ? TFStatusSeverity.info
                      : TFStatusSeverity.neutral;
          final label = p == 'CRITICA'
              ? 'Crítica'
              : p == 'ALTA'
                  ? 'Alta'
                  : p == 'MEDIA'
                      ? 'Média'
                      : 'Baixa';
          return _buildSafeCellBadge(
            TFStatusBadge(label: label, severity: severity, compact: true),
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'titulo',
        label: headerLabel('Solicitação'),
        cellBuilder: (ctx, item) {
          final hasDesc = item.descricao != null && item.descricao!.isNotEmpty;
          if (scale >= 1.35) {
            return Text.rich(
              TextSpan(
                text: item.titulo,
                style: typography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
                ),
                children: hasDesc
                    ? [
                        TextSpan(
                          text: ' — ${item.descricao!}',
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ]
                    : null,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.titulo,
                style: typography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isClaro ? TFPrimitiveColors.navy900 : colors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (hasDesc) ...[
                const SizedBox(height: 2),
                Text(
                  item.descricao!,
                  style: typography.caption.copyWith(color: colors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'status',
        label: headerLabel('Status'),
        width: 150 * scale,
        cellBuilder: (ctx, item) {
          TFStatusSeverity sev;
          switch (item.status) {
            case 'BACKLOG':
              sev = TFStatusSeverity.neutral;
              break;
            case 'ANALISE':
              sev = TFStatusSeverity.info;
              break;
            case 'DESENVOLVIMENTO':
            case 'VALIDACAO':
              sev = TFStatusSeverity.warning;
              break;
            case 'CONCLUIDO':
              sev = TFStatusSeverity.success;
              break;
            case 'REABERTO':
            case 'REJEITADO':
              sev = TFStatusSeverity.danger;
              break;
            default:
              sev = TFStatusSeverity.neutral;
          }
          return _buildSafeCellBadge(
            TFStatusBadge(
              label: item.statusLabel,
              severity: sev,
              compact: true,
            ),
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'prazo',
        label: headerLabel('Prazo'),
        width: 140 * scale,
        cellBuilder: (ctx, item) {
          if (item.prazo == null) {
            if (item.isAberta) {
              return _buildSafeCellBadge(
                const TFStatusBadge(
                  label: 'Sem prazo',
                  severity: TFStatusSeverity.neutral,
                  icon: Icons.calendar_today_outlined,
                  compact: true,
                ),
              );
            }
            return Text('—', style: typography.caption.copyWith(color: colors.textMuted));
          }
          if (item.isPrazoVencido) {
            final dias = item.diasRestantesPrazo?.abs() ?? 0;
            return _buildSafeCellBadge(
              TFStatusBadge(
                label: dias == 0 ? 'Hoje' : '${dias}d atrás',
                severity: TFStatusSeverity.danger,
                icon: Icons.error_outline_rounded,
                compact: true,
              ),
            );
          }
          if (item.isPrazoProximo) {
            final dias = item.diasRestantesPrazo ?? 0;
            final txt = dias == 0 ? 'Hoje' : dias == 1 ? 'Amanhã' : 'Em ${dias}d';
            return _buildSafeCellBadge(
              TFStatusBadge(
                label: txt,
                severity: TFStatusSeverity.warning,
                icon: Icons.access_time_rounded,
                compact: true,
              ),
            );
          }
          return Text(
            DateFormat('dd/MM/yyyy').format(item.prazo!),
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'autor',
        label: headerLabel('Criado por'),
        width: 140 * scale,
        cellBuilder: (ctx, item) {
          if (item.createdBy == null || item.createdBy!.isEmpty) {
            return Text('—', style: typography.caption.copyWith(color: colors.textMuted));
          }
          return Text(
            item.createdBy!,
            style: typography.caption.copyWith(color: colors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        },
      ),
      TFDataColumn<MelhoriaBug>(
        id: 'acoes',
        label: headerLabel('Ações'),
        width: 76 * scale,
        alignment: Alignment.center,
        cellBuilder: (ctx, item) {
          return IconButton(
            icon: Icon(
              Icons.edit_outlined,
              size: 18,
              color: isClaro ? TFPrimitiveColors.navy800 : colors.primary,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'Visualizar / Editar',
            onPressed: () => _openForm(item),
          );
        },
      ),
    ];
  }

  Widget _buildStateContainer(BuildContext context, {required Widget child}) {
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    final isMobile = TFBreakpoints.isMobile(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;

    if (!isClaro) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 20),
        child: Center(child: child),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 24),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context) {
    if (_errorMessage == null || _filteredItems.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isMobile = TFBreakpoints.isMobile(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 8),
      child: Container(
        key: const Key('melhorias_bugs_error_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.dangerBackground,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: colors.danger.withValues(alpha: 0.35)),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: colors.danger),
            Text(
              'Falha ao atualizar lista.',
              style: typography.caption.copyWith(
                color: colors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: _load,
              style: TextButton.styleFrom(
                foregroundColor: colors.danger,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return _buildStateContainer(
      context,
      child: TFEmptyState(
        key: const Key('melhorias_bugs_error_state'),
        icon: Icons.error_outline_rounded,
        title: 'Erro ao carregar itens',
        description: _errorMessage ?? 'Não foi possível carregar as melhorias e bugs.',
        action: FittedBox(
          fit: BoxFit.scaleDown,
          child: TFButton(
            key: const Key('melhorias_bugs_retry_btn'),
            label: 'Tentar novamente',
            leadingIcon: Icons.refresh_rounded,
            variant: TFButtonVariant.secondary,
            onPressed: _load,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return _buildStateContainer(
      context,
      child: TFEmptyState(
        key: const Key('melhorias_bugs_empty_state'),
        icon: _searchTerm.isNotEmpty ? Icons.search_off_rounded : Icons.inbox_outlined,
        title: _searchTerm.isNotEmpty
            ? 'Nenhum resultado encontrado'
            : 'Nenhum item registrado',
        description: _searchTerm.isNotEmpty
            ? 'Nenhum item corresponde ao termo "$_searchTerm".'
            : 'Não há solicitações ou bugs para os filtros selecionados.',
        action: FittedBox(
          fit: BoxFit.scaleDown,
          child: TFButton(
            key: const Key('melhorias_bugs_empty_action_btn'),
            label: _searchTerm.isNotEmpty ? 'Limpar Busca' : 'Reportar Item',
            variant: TFButtonVariant.secondary,
            onPressed: _searchTerm.isNotEmpty
                ? () {
                    _searchController.clear();
                    setState(() => _searchTerm = '');
                  }
                : () => _openForm(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isMobile = TFBreakpoints.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final textScale = _effectiveTextScale(context);
    final horizontalPad = isMobile && textScale >= 1.5 ? 12.0 : 16.0;
    final displayItems = _filteredItems;

    return Scaffold(
      backgroundColor: colors.background,
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          key: const Key('melhorias_bugs_scroll_view'),
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Cabeçalho Principal Compacto (com Reportar posicionado sem obstruir cartões/estados)
            SliverToBoxAdapter(
              child: _buildHeader(context),
            ),

            // 2. Banner de Alertas do Programador (discreto e minimizável)
            SliverToBoxAdapter(
              child: _buildProgramadorAlertBanner(context),
            ),

            // 3. Indicadores / Métricas (colapsáveis)
            if (_mostrarMetricas)
              SliverToBoxAdapter(
                child: _buildMetricasPanel(context),
              ),

            // 4. Barra de Busca e Filtros
            SliverToBoxAdapter(
              child: _buildFiltrosBar(context),
            ),

            // 4.1 Banner de erro não obstrutivo quando já há itens carregados
            SliverToBoxAdapter(
              child: _buildErrorBanner(context),
            ),

            // 5. Lista de Solicitações (O Conteúdo Mais Importante!)
            if (_loading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildStateContainer(
                  context,
                  child: const TFLoading(message: 'Carregando melhorias e bugs...'),
                ),
              )
            else if (_errorMessage != null && displayItems.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildErrorState(context),
              )
            else if (displayItems.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyState(context),
              )
            else if (_modoVisualizacao == 'tabela' && !isMobile)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                  child: LayoutBuilder(
                    builder: (ctx, constraints) {
                      final scale = textScale.clamp(1.0, 2.0);
                      final minTableWidth = 960.0 * scale;
                      final tableWidth = math.max(constraints.maxWidth, minTableWidth);

                      Widget tableWidget = SizedBox(
                        width: tableWidth,
                        child: TFDataTable<MelhoriaBug>(
                          columns: _buildTableColumns(ctx, scale: scale),
                          items: displayItems,
                          zebra: true,
                          densityMode: TFDensityMode.compact,
                          onRowTap: (item) => _openForm(item),
                        ),
                      );

                      if (tableWidth > constraints.maxWidth) {
                        tableWidget = SingleChildScrollView(
                          key: const Key('melhorias_bugs_table_hscroll'),
                          scrollDirection: Axis.horizontal,
                          child: tableWidget,
                        );
                      }

                      if (!isClaro) return tableWidget;

                      return Container(
                        key: const Key('melhorias_bugs_claro_table_surface'),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: TFPrimitiveColors.navy900.withValues(alpha: 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: tableWidget,
                      );
                    },
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, idx) {
                      final item = displayItems[idx];
                      return MelhoriaBugCard(
                        item: item,
                        onTap: () => _openForm(item),
                        onEdit: () => _openForm(item),
                      );
                    },
                    childCount: displayItems.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
