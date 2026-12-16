import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/theme_service.dart';
import 'chat_feedback_form.dart';

typedef ChatFeedbackItemsLoader =
    Future<List<Map<String, dynamic>>> Function(String taskId);

class ChatFeedbackItemPicker extends StatefulWidget {
  final String taskId;

  /// Pode vir pre-selecionado (ex: recuperar de um draft)
  final Set<String> initialSelectedNotaIds;
  final Set<String> initialSelectedOrdemIds;
  final bool initialIsGeralSelected;
  final Map<String, Map<String, dynamic>> initialFeedbacks;

  /// Injeção opcional de leitura de Notas e Ordens para testes.
  /// Quando omitidos, executa exatamente as consultas padrão no Supabase.
  final ChatFeedbackItemsLoader? notasLoader;
  final ChatFeedbackItemsLoader? ordensLoader;

  const ChatFeedbackItemPicker({
    super.key,
    required this.taskId,
    this.initialSelectedNotaIds = const {},
    this.initialSelectedOrdemIds = const {},
    this.initialIsGeralSelected = true,
    this.initialFeedbacks = const {},
    this.notasLoader,
    this.ordensLoader,
  });

  @override
  State<ChatFeedbackItemPicker> createState() => _ChatFeedbackItemPickerState();
}

class _ChatFeedbackItemPickerState extends State<ChatFeedbackItemPicker>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _filterFocusNode = FocusNode();

  // Estados de seleção
  late Set<String> _selectedNotaIds;
  late Set<String> _selectedOrdemIds;
  late bool _isGeralSelected;

  // Estados de preenchimento
  late Map<String, Map<String, dynamic>> _feedbacks;
  bool _isFilling = false;

  // Estados de dados
  bool _isLoading = true;
  int _loadRequestId = 0;
  String? _error;
  List<Map<String, dynamic>> _notas = [];
  List<Map<String, dynamic>> _ordens = [];

  // Filtros
  String _searchQuery = '';
  String _selectedFilter = 'all'; // 'all', 'pending', 'answered'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _selectedNotaIds = Set.from(widget.initialSelectedNotaIds);
    _selectedOrdemIds = Set.from(widget.initialSelectedOrdemIds);
    _isGeralSelected = widget.initialIsGeralSelected;
    _feedbacks = {
      for (final entry in widget.initialFeedbacks.entries)
        entry.key: Map<String, dynamic>.from(entry.value),
    };

    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _filterFocusNode.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _defaultLoadNotas(String taskId) async {
    final supabase = Supabase.instance.client;

    // 1. Carregar Notas
    final notasResponse = await supabase
        .from('tasks_notas_sap')
        .select('nota_sap_id, notas_sap(id, nota, descricao, sala)')
        .eq('task_id', taskId);

    return (notasResponse as List).map((item) {
      final nota = item['notas_sap'] as Map<String, dynamic>?;
      return <String, dynamic>{
        'id': item['nota_sap_id'],
        'nota': nota?['nota'] ?? '',
        'descricao': nota?['descricao'] ?? '',
        'sala': nota?['sala'] ?? '',
        'has_feedback':
            false, // Mock por enquanto. Na Etapa B2 integraremos a leitura real de chat_feedback_items
      };
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _defaultLoadOrdens(String taskId) async {
    final supabase = Supabase.instance.client;

    // 2. Carregar Ordens
    final ordensResponse = await supabase
        .from('tasks_ordens')
        .select('ordem_id, ordens(id, ordem, texto_breve, sala)')
        .eq('task_id', taskId);

    return (ordensResponse as List).map((item) {
      final ordem = item['ordens'] as Map<String, dynamic>?;
      return <String, dynamic>{
        'id': item['ordem_id'],
        'ordem': ordem?['ordem'] ?? '',
        'descricao': ordem?['texto_breve'] ?? '',
        'sala': ordem?['sala'] ?? '',
        'has_feedback': false, // Mock
      };
    }).toList();
  }

  Future<void> _loadData() async {
    final reqId = ++_loadRequestId;
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        (widget.notasLoader ?? _defaultLoadNotas)(widget.taskId),
        (widget.ordensLoader ?? _defaultLoadOrdens)(widget.taskId),
      ]);
      final loadedNotas = results[0];
      final loadedOrdens = results[1];
      final loadedNotaIds = loadedNotas
          .map((n) => n['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final loadedOrdemIds = loadedOrdens
          .map((o) => o['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      if (mounted && reqId == _loadRequestId) {
        setState(() {
          _notas = loadedNotas;
          _ordens = loadedOrdens;
          _selectedNotaIds.removeWhere((id) => !loadedNotaIds.contains(id));
          _selectedOrdemIds.removeWhere((id) => !loadedOrdemIds.contains(id));
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar itens para ChatFeedback: $e');
      if (mounted && reqId == _loadRequestId) {
        setState(() {
          _error =
              'Ocorreu um erro ao carregar notas e ordens.\nPor favor, tente novamente.';
          _isLoading = false;
        });
      }
    }
  }

  void _toggleNota(String id, bool? selected) {
    setState(() {
      if (selected == true) {
        _selectedNotaIds.add(id);
        _isGeralSelected = false;
      } else {
        _selectedNotaIds.remove(id);
      }
    });
  }

  void _toggleOrdem(String id, bool? selected) {
    setState(() {
      if (selected == true) {
        _selectedOrdemIds.add(id);
        _isGeralSelected = false;
      } else {
        _selectedOrdemIds.remove(id);
      }
    });
  }

  void _selectGeral() {
    setState(() {
      _isGeralSelected = true;
      _selectedNotaIds.clear();
      _selectedOrdemIds.clear();
    });
  }

  List<Map<String, dynamic>> _filterItems(
    List<Map<String, dynamic>> items,
    String numKey,
  ) {
    return items.where((item) {
      // 1. Busca textual
      final matchesSearch =
          _searchQuery.isEmpty ||
          (item[numKey]
                  ?.toString()
                  .toLowerCase()
                  .contains(_searchQuery.toLowerCase()) ??
              false) ||
          (item['descricao']
                  ?.toString()
                  .toLowerCase()
                  .contains(_searchQuery.toLowerCase()) ??
              false);

      // 2. Filtro de status
      bool matchesFilter = true;
      final bool isAnswered = item['has_feedback'] == true;

      if (_selectedFilter == 'pending') {
        matchesFilter = !isAnswered;
      } else if (_selectedFilter == 'answered') {
        matchesFilter = isAnswered;
      }

      return matchesSearch && matchesFilter;
    }).toList();
  }

  bool _hasDraftFeedback(String id) {
    final fb = _feedbacks[id];
    if (fb == null || fb.isEmpty) return false;
    final status = fb['status']?.toString().trim() ?? '';
    final comentario = fb['comentario']?.toString().trim() ?? '';
    final motivo = fb['motivoNaoExecucao']?.toString().trim() ?? '';
    final percentual = (fb['percentual'] as num?)?.toDouble() ?? 0.0;
    return (status.isNotEmpty && status != 'NÃO INFORMADO') ||
        comentario.isNotEmpty ||
        motivo.isNotEmpty ||
        percentual > 0;
  }

  int get _selectedDraftCount {
    int count = 0;
    for (final id in _selectedNotaIds) {
      if (_hasDraftFeedback(id)) count++;
    }
    for (final id in _selectedOrdemIds) {
      if (_hasDraftFeedback(id)) count++;
    }
    return count;
  }

  int get _totalSelected => _selectedNotaIds.length + _selectedOrdemIds.length;
  bool get _canProceed => _isGeralSelected || _totalSelected > 0;

  TaskFlowThemeExtension _resolveTFTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<TaskFlowThemeExtension>() ??
        (theme.brightness == Brightness.dark
            ? TaskFlowThemeExtension.dark()
            : TaskFlowThemeExtension.light());
  }

  bool _isClaroMode(BuildContext context, TaskFlowThemeExtension tfTheme) {
    final theme = Theme.of(context);
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        theme.brightness == Brightness.light &&
        tfTheme.colors.primary != ThemeService.axiaBlue &&
        theme.colorScheme.primary != ThemeService.axiaBlue;
  }

  InputDecoration _buildClaroInputDecoration({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
    String? hintText,
    int hintMaxLines = 2,
    Widget? prefixIcon,
    Widget? suffixIcon,
    EdgeInsetsGeometry? contentPadding,
  }) {
    final defaultBorder = OutlineInputBorder(
      borderRadius: radius.borderSm,
      borderSide: BorderSide(
        color: colors.borderDefault,
        width: borders.widthSubtle,
      ),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: radius.borderSm,
      borderSide: BorderSide(
        color: colors.borderFocus,
        width: borders.widthFocus,
      ),
    );

    return InputDecoration(
      hintText: hintText,
      hintMaxLines: hintMaxLines,
      hintStyle: typography.bodyMedium.copyWith(color: colors.textSecondary),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colors.surface,
      constraints: const BoxConstraints(minHeight: 48),
      contentPadding:
          contentPadding ??
          EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.md),
      border: defaultBorder,
      enabledBorder: defaultBorder,
      focusedBorder: focusedBorder,
    );
  }

  Widget _buildClaroPill({
    required String label,
    required Color background,
    required Color foreground,
    required Color borderColor,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
    IconData? icon,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius.borderXs,
        border: Border.all(color: borderColor, width: borders.widthSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            SizedBox(width: spacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: typography.labelSmall.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroStatusPills({
    required bool isAnswered,
    required bool isSelected,
    required bool hasDraft,
    required bool showSelectedPill,
    required TaskFlowThemeExtension tfTheme,
  }) {
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    return Wrap(
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        if (isAnswered)
          _buildClaroPill(
            label: 'Já avaliado',
            icon: Icons.check_circle_outline,
            background: colors.successBackground,
            foreground: TFPrimitiveColors.green700,
            borderColor: colors.success.withValues(alpha: 0.45),
            typography: typography,
            spacing: spacing,
            radius: radius,
            borders: borders,
          )
        else
          _buildClaroPill(
            label: 'Pendente',
            icon: Icons.schedule,
            background: colors.warningBackground,
            foreground: TFPrimitiveColors.amber700,
            borderColor: colors.warning.withValues(alpha: 0.5),
            typography: typography,
            spacing: spacing,
            radius: radius,
            borders: borders,
          ),
        if (showSelectedPill && isSelected)
          _buildClaroPill(
            label: 'Selecionado',
            icon: Icons.check,
            background: colors.primary,
            foreground: colors.primaryForeground,
            borderColor: colors.primary,
            typography: typography,
            spacing: spacing,
            radius: radius,
            borders: borders,
          ),
        if (hasDraft)
          _buildClaroPill(
            label: 'Rascunho',
            icon: Icons.edit_note,
            background: colors.infoBackground,
            foreground: TFPrimitiveColors.blue800,
            borderColor: colors.primary.withValues(alpha: 0.4),
            typography: typography,
            spacing: spacing,
            radius: radius,
            borders: borders,
          ),
      ],
    );
  }

  ButtonStyle _buildClaroSecondaryButtonStyle(
    TaskFlowThemeExtension tfTheme, {
    required bool isCompact,
  }) {
    final colors = tfTheme.colors;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    return TextButton.styleFrom(
      foregroundColor: colors.textPrimary,
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? spacing.sm : spacing.md,
        vertical: isCompact ? spacing.xs : spacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderSm,
        side: BorderSide(
          color: colors.borderDefault,
          width: borders.widthSubtle,
        ),
      ),
    );
  }

  ButtonStyle _buildClaroPrimaryButtonStyle(
    TaskFlowThemeExtension tfTheme, {
    required bool isCompact,
  }) {
    final colors = tfTheme.colors;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;

    return ElevatedButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.primaryForeground,
      disabledBackgroundColor: colors.disabled,
      disabledForegroundColor: colors.textDisabled,
      elevation: 0,
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? spacing.sm : spacing.xxl,
        vertical: isCompact ? spacing.xs : spacing.md,
      ),
      shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredNotas = _filterItems(_notas, 'nota');
    final filteredOrdens = _filterItems(_ordens, 'ordem');

    final tfTheme = _resolveTFTheme(context);
    final colors = tfTheme.colors;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final isClaro = _isClaroMode(context, tfTheme);

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final textScale = mediaQuery.textScaler.scale(1.0);
    final isMobile = screenWidth < 600;
    final isCompactClaro = isClaro && (isMobile || textScale > 1.15);

    final divider = isClaro
        ? Divider(height: 1, color: colors.borderSubtle)
        : const Divider(height: 1);

    return Dialog(
      key: const ValueKey('chat_feedback_picker_dialog'),
      backgroundColor: isClaro ? colors.surface : null,
      surfaceTintColor: isClaro ? Colors.transparent : null,
      shape: RoundedRectangleBorder(
        borderRadius: isClaro ? radius.borderMd : BorderRadius.circular(12),
        side: isClaro
            ? BorderSide(
                color: colors.borderDefault,
                width: borders.widthSubtle,
              )
            : BorderSide.none,
      ),
      insetPadding: isCompactClaro
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
          : (isMobile
                ? const EdgeInsets.all(16)
                : const EdgeInsets.symmetric(horizontal: 40, vertical: 24)),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: screenHeight * (isCompactClaro ? 0.94 : 0.9),
        ),
        child: Column(
          children: [
            _buildHeader(
              tfTheme: tfTheme,
              isClaro: isClaro,
              isCompactClaro: isCompactClaro,
            ),
            divider,
            if (_isLoading)
              Expanded(
                child: Center(
                  child: CircularProgressIndicator(
                    color: isClaro ? colors.primary : null,
                  ),
                ),
              )
            else if (_error != null)
              Expanded(
                child: _buildError(
                  tfTheme: tfTheme,
                  isClaro: isClaro,
                  isCompactClaro: isCompactClaro,
                ),
              )
            else if (_isFilling)
              Expanded(
                child: _buildFillingUI(
                  tfTheme: tfTheme,
                  isClaro: isClaro,
                  isCompactClaro: isCompactClaro,
                ),
              )
            else ...[
              if (isCompactClaro)
                Expanded(
                  child: NestedScrollView(
                    headerSliverBuilder: (context, _) => [
                      SliverToBoxAdapter(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildFiltersAndGeral(
                              tfTheme: tfTheme,
                              isClaro: isClaro,
                              isCompactClaro: isCompactClaro,
                            ),
                            divider,
                            _buildTabBar(
                              filteredNotasCount: filteredNotas.length,
                              filteredOrdensCount: filteredOrdens.length,
                              tfTheme: tfTheme,
                              isClaro: isClaro,
                              isCompactClaro: isCompactClaro,
                              textScale: textScale,
                            ),
                            divider,
                          ],
                        ),
                      ),
                    ],
                    body: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildList(
                          filteredNotas,
                          isNota: true,
                          isMobile: isMobile,
                          tfTheme: tfTheme,
                          isClaro: isClaro,
                        ),
                        _buildList(
                          filteredOrdens,
                          isNota: false,
                          isMobile: isMobile,
                          tfTheme: tfTheme,
                          isClaro: isClaro,
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                _buildFiltersAndGeral(
                  tfTheme: tfTheme,
                  isClaro: isClaro,
                  isCompactClaro: isCompactClaro,
                ),
                divider,
                _buildTabBar(
                  filteredNotasCount: filteredNotas.length,
                  filteredOrdensCount: filteredOrdens.length,
                  tfTheme: tfTheme,
                  isClaro: isClaro,
                  isCompactClaro: isCompactClaro,
                  textScale: textScale,
                ),
                divider,
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildList(
                        filteredNotas,
                        isNota: true,
                        isMobile: isMobile,
                        tfTheme: tfTheme,
                        isClaro: isClaro,
                      ),
                      _buildList(
                        filteredOrdens,
                        isNota: false,
                        isMobile: isMobile,
                        tfTheme: tfTheme,
                        isClaro: isClaro,
                      ),
                    ],
                  ),
                ),
              ],
              divider,
              _buildFooter(
                tfTheme: tfTheme,
                isClaro: isClaro,
                isCompactClaro: isCompactClaro,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
  }) {
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;

    return Padding(
      padding: isClaro
          ? EdgeInsets.symmetric(
              horizontal: isCompactClaro ? spacing.md : spacing.lg,
              vertical: isCompactClaro ? spacing.xs : spacing.sm,
            )
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (_isFilling)
            IconButton(
              icon: Icon(
                Icons.arrow_back,
                color: isClaro ? colors.textPrimary : null,
              ),
              tooltip: isClaro ? 'Voltar' : null,
              constraints: isClaro
                  ? const BoxConstraints(minWidth: 48, minHeight: 48)
                  : null,
              onPressed: () => setState(() => _isFilling = false),
            ),
          Expanded(
            child: Text(
              _isFilling ? 'Preencher Feedbacks' : 'Vincular e Avaliar Itens',
              style: isClaro
                  ? (isCompactClaro
                            ? typography.cardTitle
                            : typography.sectionTitle)
                        .copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        )
                  : const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close,
              color: isClaro ? colors.textSecondary : null,
            ),
            tooltip: isClaro ? 'Fechar' : null,
            constraints: isClaro
                ? const BoxConstraints(minWidth: 48, minHeight: 48)
                : null,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildError({
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
  }) {
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.error_outline,
          size: isClaro ? 44 : 48,
          color: isClaro ? colors.danger : Colors.red,
        ),
        SizedBox(height: isClaro ? spacing.md : 16),
        Text(
          _error!,
          textAlign: TextAlign.center,
          style: isClaro
              ? typography.bodyLarge.copyWith(color: colors.danger)
              : const TextStyle(color: Colors.red),
        ),
        SizedBox(height: isClaro ? spacing.lg : 16),
        ElevatedButton.icon(
          onPressed: _isLoading ? null : _loadData,
          style: isClaro
              ? _buildClaroPrimaryButtonStyle(
                  tfTheme,
                  isCompact: isCompactClaro,
                )
              : null,
          icon: const Icon(Icons.refresh),
          label: const Text('Tentar Novamente'),
        ),
      ],
    );

    if (!isClaro) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: content,
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.lg),
        child: content,
      ),
    );
  }

  Widget _buildTabBar({
    required int filteredNotasCount,
    required int filteredOrdensCount,
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
    required double textScale,
  }) {
    if (!isClaro) {
      final legacyAccent = tfTheme.colors.primary;
      return TabBar(
        key: const ValueKey('chat_feedback_picker_tab_bar'),
        controller: _tabController,
        labelColor: legacyAccent,
        unselectedLabelColor: Colors.grey,
        indicatorColor: legacyAccent,
        tabs: [
          Tab(
            key: const ValueKey('chat_feedback_picker_tab_notas'),
            text: 'Notas ($filteredNotasCount)',
          ),
          Tab(
            key: const ValueKey('chat_feedback_picker_tab_ordens'),
            text: 'Ordens ($filteredOrdensCount)',
          ),
        ],
      );
    }

    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    final hasTabSelection =
        _selectedNotaIds.isNotEmpty || _selectedOrdemIds.isNotEmpty;
    final double tabHeight = hasTabSelection
        ? math.max(56.0, 52.0 * textScale)
        : math.max(48.0, 38.0 * textScale);

    Widget buildClaroTab({
      required Key key,
      required String label,
      required int selectedCount,
    }) {
      return Tab(
        key: key,
        height: tabHeight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              softWrap: true,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (selectedCount > 0) ...[
              SizedBox(height: spacing.xxs),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.xs + 2,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: radius.borderFull,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.35),
                    width: borders.widthSubtle,
                  ),
                ),
                child: Text(
                  '$selectedCount sel.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.labelSmall.copyWith(
                    color: TFPrimitiveColors.blue800,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final baseTabStyle = isCompactClaro
        ? typography.labelMedium
        : typography.labelLarge;

    return Material(
      color: colors.surfaceSecondary,
      child: TabBar(
        key: const ValueKey('chat_feedback_picker_tab_bar'),
        controller: _tabController,
        labelColor: colors.primary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: colors.primary,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelPadding: EdgeInsets.symmetric(
          horizontal: isCompactClaro ? spacing.xs : spacing.md,
        ),
        labelStyle: baseTabStyle.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: baseTabStyle.copyWith(
          fontWeight: FontWeight.w500,
        ),
        tabs: [
          buildClaroTab(
            key: const ValueKey('chat_feedback_picker_tab_notas'),
            label: 'Notas ($filteredNotasCount)',
            selectedCount: _selectedNotaIds.length,
          ),
          buildClaroTab(
            key: const ValueKey('chat_feedback_picker_tab_ordens'),
            label: 'Ordens ($filteredOrdensCount)',
            selectedCount: _selectedOrdemIds.length,
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersAndGeral({
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
  }) {
    if (!isClaro) {
      final legacyColors = tfTheme.colors;
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Row do GERAL
            Material(
              color: _isGeralSelected
                  ? legacyColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: _isGeralSelected
                      ? legacyColors.primary
                      : legacyColors.borderDefault,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: RadioListTile<bool>(
                key: const ValueKey('chat_feedback_picker_geral_tile'),
                value: true,
                groupValue: _isGeralSelected,
                onChanged: (_) => _selectGeral(),
                title: const Text('Comentário Geral (Nenhum item específico)'),
                subtitle: const Text('Limpa todas as seleções abaixo'),
                activeColor: legacyColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            // Busca e Filtro
            LayoutBuilder(
              builder: (ctx, box) {
                final stackLegacy = box.maxWidth < 460;
                final searchField = TextField(
                  key: const ValueKey('chat_feedback_picker_search_field'),
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  decoration: InputDecoration(
                    hintText: 'Buscar por número ou descrição...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                );
                final filterField = DropdownButtonFormField<String>(
                  key: const ValueKey('chat_feedback_picker_status_filter'),
                  focusNode: _filterFocusNode,
                  isExpanded: true,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  initialValue: _selectedFilter,
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('Todos', overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: 'pending',
                      child: Text(
                        'Somente pendentes',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'answered',
                      child: Text(
                        'Já respondidos',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedFilter = val;
                      });
                    }
                  },
                );
                if (stackLegacy) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 8),
                      filterField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(flex: 2, child: searchField),
                    const SizedBox(width: 12),
                    Expanded(flex: 1, child: filterField),
                  ],
                );
              },
            ),
          ],
        ),
      );
    }

    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    final searchField = TextField(
      key: const ValueKey('chat_feedback_picker_search_field'),
      controller: _searchController,
      focusNode: _searchFocusNode,
      style: typography.bodyMedium.copyWith(color: colors.textPrimary),
      decoration: _buildClaroInputDecoration(
        colors: colors,
        typography: typography,
        spacing: spacing,
        radius: radius,
        borders: borders,
        hintText: 'Buscar por número ou descrição...',
        hintMaxLines: isCompactClaro ? 1 : 2,
        contentPadding: EdgeInsets.symmetric(
          horizontal: isCompactClaro ? spacing.sm : spacing.md,
          vertical: isCompactClaro ? spacing.xs : spacing.md,
        ),
        prefixIcon: Icon(Icons.search, color: colors.textSecondary),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                key: const ValueKey('chat_feedback_picker_search_clear'),
                icon: Icon(Icons.close, color: colors.textSecondary),
                tooltip: 'Limpar busca',
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
              )
            : null,
      ),
      onChanged: (val) {
        setState(() {
          _searchQuery = val;
        });
      },
    );

    final statusFilter = DropdownButtonFormField<String>(
      key: const ValueKey('chat_feedback_picker_status_filter'),
      focusNode: _filterFocusNode,
      focusColor: colors.focus,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      dropdownColor: colors.surfaceElevated,
      borderRadius: radius.borderSm,
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: colors.textSecondary,
      ),
      style: typography.bodyMedium.copyWith(color: colors.textPrimary),
      decoration: _buildClaroInputDecoration(
        colors: colors,
        typography: typography,
        spacing: spacing,
        radius: radius,
        borders: borders,
        contentPadding: EdgeInsets.symmetric(
          horizontal: isCompactClaro ? spacing.sm : spacing.md,
          vertical: spacing.xs,
        ),
      ),
      initialValue: _selectedFilter,
      items: const [
        DropdownMenuItem(
          value: 'all',
          child: Text('Todos', softWrap: true),
        ),
        DropdownMenuItem(
          value: 'pending',
          child: Text('Somente pendentes', softWrap: true),
        ),
        DropdownMenuItem(
          value: 'answered',
          child: Text('Já respondidos', softWrap: true),
        ),
      ],
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedFilter = val;
          });
        }
      },
    );

    return Padding(
      padding: isCompactClaro
          ? EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm)
          : EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row do GERAL
          Material(
            color: _isGeralSelected
                ? Color.alphaBlend(colors.selected, colors.surface)
                : colors.surface,
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: _isGeralSelected
                    ? colors.primary
                    : colors.borderDefault,
                width: _isGeralSelected
                    ? borders.widthDefault
                    : borders.widthSubtle,
              ),
              borderRadius: radius.borderSm,
            ),
            child: RadioGroup<bool>(
              groupValue: _isGeralSelected,
              onChanged: (value) {
                if (value == true) {
                  _selectGeral();
                }
              },
              child: RadioListTile<bool>(
                key: const ValueKey('chat_feedback_picker_geral_tile'),
                value: true,
                dense: isCompactClaro,
                visualDensity: isCompactClaro ? VisualDensity.compact : null,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: isCompactClaro ? spacing.xs : spacing.md,
                  vertical: isCompactClaro ? 0 : spacing.xxs,
                ),
                title: Text(
                  'Comentário Geral (Nenhum item específico)',
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Limpa todas as seleções abaixo',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                activeColor: colors.primary,
              ),
            ),
          ),
          SizedBox(height: isCompactClaro ? spacing.sm : spacing.lg),
          // Busca e Filtro
          if (isCompactClaro) ...[
            searchField,
            SizedBox(height: spacing.sm),
            statusFilter,
          ] else
            Row(
              children: [
                Expanded(flex: 2, child: searchField),
                SizedBox(width: spacing.md),
                Expanded(flex: 1, child: statusFilter),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<Map<String, dynamic>> items, {
    required bool isNota,
    required bool isMobile,
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
  }) {
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    if (items.isEmpty) {
      if (!isClaro) {
        return const Center(
          child: Text(
            'Nenhum item encontrado para esta aba/filtro.',
            style: TextStyle(color: Colors.grey),
          ),
        );
      }

      return ListView(
        key: PageStorageKey<String>(
          isNota
              ? 'chat_feedback_notas_empty_list'
              : 'chat_feedback_ordens_empty_list',
        ),
        padding: EdgeInsets.all(spacing.lg),
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 32,
                  color: colors.textSecondary,
                ),
                SizedBox(height: spacing.sm),
                Text(
                  'Nenhum item encontrado para esta aba/filtro.',
                  textAlign: TextAlign.center,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (isMobile) {
      return ListView.builder(
        key: PageStorageKey<String>(
          isNota ? 'chat_feedback_notas_list' : 'chat_feedback_ordens_list',
        ),
        padding: EdgeInsets.all(isClaro ? spacing.md : 12),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          final id = item['id']?.toString() ?? '';
          final isSelected = isNota
              ? _selectedNotaIds.contains(id)
              : _selectedOrdemIds.contains(id);
          final numKey = isNota ? 'nota' : 'ordem';
          final numStr = item[numKey];
          final descStr = item['descricao'] ?? '';
          final sala = item['sala'] ?? '';

          if (!isClaro) {
            return Card(
              key: ValueKey('chat_feedback_picker_item_$id'),
              elevation: 1,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: isSelected
                      ? colors.primary
                      : Colors.transparent,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: CheckboxListTile(
                value: isSelected,
                onChanged: (val) =>
                    isNota ? _toggleNota(id, val) : _toggleOrdem(id, val),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$numStr - $descStr',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (sala.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Sala: $sala',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    if (item['has_feedback'] == true)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Já avaliado',
                          style: TextStyle(fontSize: 10, color: Colors.green),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Pendente',
                          style: TextStyle(fontSize: 10, color: Colors.orange),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }

          final hasDraft = id.isNotEmpty && _hasDraftFeedback(id);
          final isAnswered = item['has_feedback'] == true;

          return Card(
            key: ValueKey('chat_feedback_picker_item_$id'),
            color: isSelected
                ? Color.alphaBlend(colors.selected, colors.surface)
                : colors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            margin: EdgeInsets.only(bottom: spacing.sm),
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: isSelected ? colors.primary : colors.borderDefault,
                width: isSelected ? borders.widthDefault : borders.widthSubtle,
              ),
              borderRadius: radius.borderSm,
            ),
            child: CheckboxListTile(
              value: isSelected,
              activeColor: colors.primary,
              checkColor: colors.primaryForeground,
              side: BorderSide(
                color: colors.borderStrong,
                width: borders.widthDefault,
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.xs,
              ),
              onChanged: (val) =>
                  isNota ? _toggleNota(id, val) : _toggleOrdem(id, val),
              title: Text(
                '$numStr - $descStr',
                style: typography.cardTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sala.isNotEmpty) ...[
                    SizedBox(height: spacing.xs),
                    Text(
                      'Sala: $sala',
                      style: typography.bodySmall.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  SizedBox(height: spacing.xs),
                  _buildClaroStatusPills(
                    isAnswered: isAnswered,
                    isSelected: isSelected,
                    hasDraft: hasDraft,
                    showSelectedPill: true,
                    tfTheme: tfTheme,
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Column(
      children: [
        Container(
          color: colors.surfaceSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const SizedBox(width: 48),
              Expanded(
                flex: 2,
                child: Text(
                  'Número',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  'Descrição',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'Sala',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'Status',
                  style: typography.labelMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        isClaro
            ? Divider(height: 1, color: colors.borderSubtle)
            : const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            itemCount: items.length,
            separatorBuilder: (context, index) => isClaro
                ? Divider(height: 1, color: colors.borderSubtle)
                : const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              final id = item['id']?.toString() ?? '';
              final isSelected = isNota
                  ? _selectedNotaIds.contains(id)
                  : _selectedOrdemIds.contains(id);
              final numKey = isNota ? 'nota' : 'ordem';
              final hasDraft = id.isNotEmpty && _hasDraftFeedback(id);
              final isAnswered = item['has_feedback'] == true;

              return InkWell(
                key: ValueKey('chat_feedback_picker_item_$id'),
                onTap: () => isNota
                    ? _toggleNota(id, !isSelected)
                    : _toggleOrdem(id, !isSelected),
                child: Container(
                  color: isClaro
                      ? (isSelected
                            ? Color.alphaBlend(colors.selected, colors.surface)
                            : colors.surface)
                      : (isSelected
                            ? colors.primary.withValues(alpha: 0.08)
                            : Colors.transparent),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Checkbox(
                          value: isSelected,
                          activeColor: isClaro ? colors.primary : null,
                          checkColor: isClaro ? colors.primaryForeground : null,
                          onChanged: (val) => isNota
                              ? _toggleNota(id, val)
                              : _toggleOrdem(id, val),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: SelectableText(
                          item[numKey]?.toString() ?? '',
                          style: isClaro
                              ? typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                )
                              : const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          item['descricao']?.toString() ?? '',
                          style: isClaro
                              ? typography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                )
                              : null,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item['sala']?.toString() ?? '-',
                          style: isClaro
                              ? typography.bodyMedium.copyWith(
                                  color: colors.textSecondary,
                                )
                              : null,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: isClaro
                            ? _buildClaroStatusPills(
                                isAnswered: isAnswered,
                                isSelected: isSelected,
                                hasDraft: hasDraft,
                                showSelectedPill: false,
                                tfTheme: tfTheme,
                              )
                            : Row(
                                children: [
                                  if (isAnswered)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        border: Border.all(
                                          color: Colors.green.shade200,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'Já avaliado',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        border: Border.all(
                                          color: Colors.orange.shade200,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'Pendente',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.orange,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFooter({
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
  }) {
    if (!isClaro) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (_isGeralSelected)
              const Text(
                'Modo Geral Selecionado',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              )
            else
              Text(
                '$_totalSelected item(ns) selecionado(s)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  key: const ValueKey('chat_feedback_picker_cancel_button'),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  key: const ValueKey('chat_feedback_picker_continue_button'),
                  onPressed: _canProceed ? _onProceed : null,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Continuar'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;

    final draftCount = _selectedDraftCount;
    final summary = _isGeralSelected
        ? Text(
            'Modo Geral Selecionado',
            style: typography.labelMedium.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$_totalSelected item(ns) selecionado(s)',
                style: typography.labelLarge.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_totalSelected > 0) ...[
                SizedBox(height: spacing.xxs),
                Text(
                  '${_selectedNotaIds.length} Nota(s) • ${_selectedOrdemIds.length} Ordem(ns)'
                  '${draftCount > 0 ? ' • $draftCount em rascunho' : ''}',
                  maxLines: isCompactClaro ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          );

    final cancelButton = TextButton(
      key: const ValueKey('chat_feedback_picker_cancel_button'),
      onPressed: () => Navigator.pop(context),
      style: _buildClaroSecondaryButtonStyle(
        tfTheme,
        isCompact: isCompactClaro,
      ),
      child: const Text('Cancelar', textAlign: TextAlign.center),
    );

    final continueButton = ElevatedButton(
      key: const ValueKey('chat_feedback_picker_continue_button'),
      onPressed: _canProceed ? _onProceed : null,
      style: _buildClaroPrimaryButtonStyle(
        tfTheme,
        isCompact: isCompactClaro,
      ),
      child: const Text('Continuar', textAlign: TextAlign.center),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isCompactClaro ? spacing.md : spacing.lg,
        vertical: isCompactClaro ? spacing.sm : spacing.md,
      ),
      child: isCompactClaro
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                summary,
                SizedBox(height: spacing.sm),
                Row(
                  children: [
                    Expanded(child: cancelButton),
                    SizedBox(width: spacing.sm),
                    Expanded(child: continueButton),
                  ],
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: summary),
                SizedBox(width: spacing.md),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  children: [cancelButton, continueButton],
                ),
              ],
            ),
    );
  }

  Widget _buildFillingUI({
    required TaskFlowThemeExtension tfTheme,
    required bool isClaro,
    required bool isCompactClaro,
  }) {
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;

    final List<Map<String, dynamic>> selectedNotasInfo = _notas
        .where((n) => _selectedNotaIds.contains(n['id']))
        .toList();

    final List<Map<String, dynamic>> selectedOrdensInfo = _ordens
        .where((o) => _selectedOrdemIds.contains(o['id']))
        .toList();

    void onConfirmAll() {
      final activeIds = {..._selectedNotaIds, ..._selectedOrdemIds};
      final filteredFeedbacks = <String, Map<String, dynamic>>{
        for (final entry in _feedbacks.entries)
          if (activeIds.contains(entry.key))
            entry.key: Map<String, dynamic>.from(entry.value),
      };
      Navigator.pop(context, {
        'isGeral': _isGeralSelected,
        'selectedNotaIds': _selectedNotaIds.toList(),
        'selectedOrdemIds': _selectedOrdemIds.toList(),
        'selectedNotasInfo': selectedNotasInfo,
        'selectedOrdensInfo': selectedOrdensInfo,
        'feedbacks': filteredFeedbacks,
      });
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(isCompactClaro ? spacing.md : 16),
            children: [
              if (selectedNotasInfo.isNotEmpty) ...[
                Text(
                  'Notas Selecionadas',
                  style: isClaro
                      ? typography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        )
                      : const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                ),
                const SizedBox(height: 8),
                ...selectedNotasInfo.map(
                  (n) => ChatFeedbackForm(
                    key: ValueKey('feedback_form_nota_${n['id']}'),
                    itemInfo: n,
                    refType: 'NOTA',
                    initialData: _feedbacks[n['id']],
                    onChanged: (data) => _feedbacks[n['id'].toString()] = data,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (selectedOrdensInfo.isNotEmpty) ...[
                Text(
                  'Ordens Selecionadas',
                  style: isClaro
                      ? typography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        )
                      : const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                ),
                const SizedBox(height: 8),
                ...selectedOrdensInfo.map(
                  (o) => ChatFeedbackForm(
                    key: ValueKey('feedback_form_ordem_${o['id']}'),
                    itemInfo: o,
                    refType: 'ORDEM',
                    initialData: _feedbacks[o['id']],
                    onChanged: (data) => _feedbacks[o['id'].toString()] = data,
                  ),
                ),
              ],
            ],
          ),
        ),
        isClaro
            ? Divider(height: 1, color: colors.borderSubtle)
            : const Divider(height: 1),
        if (!isClaro)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  key: const ValueKey('chat_feedback_picker_back_button'),
                  onPressed: () => setState(() => _isFilling = false),
                  child: const Text('Voltar'),
                ),
                ElevatedButton(
                  key: const ValueKey('chat_feedback_picker_confirm_button'),
                  onPressed: onConfirmAll,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Confirmar Tudo'),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCompactClaro ? spacing.md : spacing.lg,
              vertical: isCompactClaro ? spacing.sm : spacing.md,
            ),
            child: isCompactClaro
                ? Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          key: const ValueKey(
                            'chat_feedback_picker_back_button',
                          ),
                          onPressed: () => setState(() => _isFilling = false),
                          style: _buildClaroSecondaryButtonStyle(
                            tfTheme,
                            isCompact: true,
                          ),
                          child: const Text(
                            'Voltar',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      Expanded(
                        child: ElevatedButton(
                          key: const ValueKey(
                            'chat_feedback_picker_confirm_button',
                          ),
                          onPressed: onConfirmAll,
                          style: _buildClaroPrimaryButtonStyle(
                            tfTheme,
                            isCompact: true,
                          ),
                          child: const Text(
                            'Confirmar Tudo',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: spacing.sm,
                      runSpacing: spacing.sm,
                      children: [
                        TextButton(
                          key: const ValueKey(
                            'chat_feedback_picker_back_button',
                          ),
                          onPressed: () => setState(() => _isFilling = false),
                          style: _buildClaroSecondaryButtonStyle(
                            tfTheme,
                            isCompact: false,
                          ),
                          child: const Text(
                            'Voltar',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        ElevatedButton(
                          key: const ValueKey(
                            'chat_feedback_picker_confirm_button',
                          ),
                          onPressed: onConfirmAll,
                          style: _buildClaroPrimaryButtonStyle(
                            tfTheme,
                            isCompact: false,
                          ),
                          child: const Text(
                            'Confirmar Tudo',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
      ],
    );
  }

  void _onProceed() {
    if (_isGeralSelected) {
      Navigator.pop(context, {
        'isGeral': true,
        'selectedNotaIds': <String>[],
        'selectedOrdemIds': <String>[],
        'selectedNotasInfo': <Map<String, dynamic>>[],
        'selectedOrdensInfo': <Map<String, dynamic>>[],
        'feedbacks': <String, Map<String, dynamic>>{},
      });
      return;
    }

    setState(() {
      _isFilling = true;
    });
  }
}
