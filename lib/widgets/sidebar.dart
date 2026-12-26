import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../utils/responsive.dart';
import '../services/theme_service.dart';
import '../services/melhorias_bugs_service.dart';
import '../providers/theme_provider.dart';

class Sidebar extends StatefulWidget {
  final bool isExpanded;
  final VoidCallback onToggle;
  final Function(int)? onItemSelected;
  final int? selectedIndex;
  final VoidCallback? onExport;
  final bool isRoot; // Indica se o usuário é root
  final bool showGtd; // Módulo GTD (root ou jpfilho@axia.com.br)
  final bool showGtdAndSupressao; // GTD e Supressão de Vegetação (root ou jpfilho@axia.com.br)
  final bool showAiAssistants; // Assistentes IA (exclusivo jpfilho@axia.com.br)
  final double? customWidth; // Largura customizada opcional (ex: preencher Drawer)
  /// Contagem opcional do badge "Melhorias e Bugs" injetada na fronteira do widget.
  /// Quando `null`, preserva o carregamento padrão via [MelhoriasBugsService].
  final int? melhoriasBugsCountOverride;
  /// Slots opcionais (topo/rodapé) integrados ao scroll unificado do tema Claro
  /// quando o [Sidebar] está embutido no Drawer em altura curta/escala ampliada.
  final ({Widget? header, Widget? footer})? claroDrawerScrollSlots;

  const Sidebar({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    this.onItemSelected,
    this.selectedIndex,
    this.onExport,
    this.isRoot = false,
    this.showGtd = false,
    this.showGtdAndSupressao = false,
    this.showAiAssistants = false,
    this.customWidth,
    this.melhoriasBugsCountOverride,
    this.claroDrawerScrollSlots,
  });

  /// Indica se o Sidebar deve usar o layout evoluído exclusivo do tema Claro,
  /// preservando Escuro e AXIA sem alterações.
  static bool shouldUseLightThemeLayout(
    BuildContext context, {
    bool isLightThemeSelected = true,
  }) {
    if (!isLightThemeSelected) return false;
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;

    final ext = theme.extension<TaskFlowThemeExtension>();
    final colors = ext?.colors ?? TFSemanticColors.light();
    if (colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
        theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy ||
        theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite) {
      return false;
    }
    return true;
  }

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final ScrollController _scrollController = ScrollController();
  int get selectedIndex => widget.selectedIndex ?? 0;
  int _melhoriasBugsCount = 0;

  int get _effectiveMelhoriasBugsCount =>
      widget.melhoriasBugsCountOverride ?? _melhoriasBugsCount;

  @override
  void initState() {
    super.initState();
    if (widget.melhoriasBugsCountOverride == null) {
      _loadMelhoriasBugsBadge();
    }
  }

  @override
  void didUpdateWidget(covariant Sidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.melhoriasBugsCountOverride == null) {
      _loadMelhoriasBugsBadge();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMelhoriasBugsBadge() async {
    try {
      final emAberto = await MelhoriasBugsService().countAbertos();
      if (mounted) {
        setState(() => _melhoriasBugsCount = emAberto);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final collapsedWidth = isMobile ? 50.0 : 60.0;
    final expandedWidth = isMobile ? 200.0 : 240.0;
    final currentWidth = widget.customWidth ?? (widget.isExpanded ? expandedWidth : collapsedWidth);
    final iconSize = isMobile ? 20.0 : 24.0;
    final buttonHeight = isMobile ? 32.0 : 36.0;
    final iconContainerSize = isMobile ? 36.0 : 44.0;

    final themeProvider = ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    final selectedColor = ThemeService.getBarSelectedColor(currentTheme);
    final useClaroLayout = Sidebar.shouldUseLightThemeLayout(
      context,
      isLightThemeSelected: currentTheme == AppTheme.light,
    );

    return StreamBuilder<String>(
      stream: ColorThemeNotifier().colorChangeStream.where((barType) => barType == 'sidebar'),
      builder: (context, streamSnapshot) {
        return FutureBuilder<Map<String, Color>>(
          future: Future.wait([
            ThemeService.getBarBackgroundColor(currentTheme, barType: 'sidebar'),
            ThemeService.getBarIconColor(currentTheme, barType: 'sidebar'),
          ]).then((colors) => {
            'background': colors[0],
            'icon': colors[1],
          }),
          builder: (context, snapshot) {
            final backgroundColor = snapshot.data?['background'] ?? ThemeService.getBarBackgroundColorSync(currentTheme);
            final iconColor = snapshot.data?['icon'] ?? ThemeService.getBarIconColorSync(currentTheme);

            if (useClaroLayout) {
              final claroCollapsedWidth = isMobile ? 56.0 : 60.0;
              final claroWidth = widget.customWidth ??
                  (widget.isExpanded ? expandedWidth : claroCollapsedWidth);
              return _buildClaroSidebar(
                context: context,
                isMobile: isMobile,
                currentWidth: claroWidth,
                iconSize: isMobile ? 20.0 : 22.0,
                backgroundColor: backgroundColor,
                iconColor: iconColor,
                selectedColor: selectedColor,
              );
            }

            return _buildLegacySidebar(
              isMobile: isMobile,
              currentWidth: currentWidth,
              iconSize: iconSize,
              buttonHeight: buttonHeight,
              iconContainerSize: iconContainerSize,
              backgroundColor: backgroundColor,
              iconColor: iconColor,
              selectedColor: selectedColor,
            );
          },
        );
      },
    );
  }

  Widget _buildClaroSidebar({
    required BuildContext context,
    required bool isMobile,
    required double currentWidth,
    required double iconSize,
    required Color backgroundColor,
    required Color iconColor,
    required Color selectedColor,
  }) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      width: currentWidth,
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Material(
        color: backgroundColor,
        clipBehavior: Clip.hardEdge,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth =
                constraints.maxWidth.isFinite ? constraints.maxWidth : currentWidth;
            final availableHeight = constraints.maxHeight;
            final showExpandedContent = widget.isExpanded && availableWidth >= 140.0;
            final drawerHeader = widget.claroDrawerScrollSlots?.header;
            final drawerFooter = widget.claroDrawerScrollSlots?.footer;
            final hasDrawerScrollSlots =
                drawerHeader != null || drawerFooter != null;
            final useUnifiedScroll = hasDrawerScrollSlots ||
                (availableHeight.isFinite &&
                    (availableHeight < 440.0 ||
                        (isMobile && textScale >= 1.35) ||
                        (availableHeight < 560.0 && textScale >= 1.5)));

            final header = _buildClaroHeader(
              isMobile: isMobile,
              showExpandedContent: showExpandedContent,
              iconColor: iconColor,
            );
            final exportButton = _buildClaroExportButton(
              isMobile: isMobile,
              showExpandedContent: showExpandedContent,
              backgroundColor: backgroundColor,
              iconColor: iconColor,
            );
            final navItems = _buildClaroNavigationChildren(
              isMobile: isMobile,
              showExpandedContent: showExpandedContent,
              availableWidth: availableWidth,
              iconSize: iconSize,
              iconColor: iconColor,
              selectedColor: selectedColor,
            );

            if (useUnifiedScroll) {
              return Scrollbar(
                controller: _scrollController,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  primary: false,
                  padding: EdgeInsets.only(
                    bottom: drawerFooter != null ? 0 : 12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (drawerHeader != null) drawerHeader,
                      header,
                      exportButton,
                      SizedBox(height: isMobile ? 8 : 12),
                      ...navItems,
                      if (drawerFooter != null) ...[
                        const SizedBox(height: 8),
                        drawerFooter,
                      ],
                    ],
                  ),
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                exportButton,
                SizedBox(height: isMobile ? 8 : 12),
                Expanded(
                  child: Scrollbar(
                    controller: _scrollController,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      primary: false,
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: navItems,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _ensureVisibleOnFocus(BuildContext targetContext, bool hasFocus) {
    if (!hasFocus || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (targetContext.mounted && Scrollable.maybeOf(targetContext) != null) {
        Scrollable.ensureVisible(
          targetContext,
          alignment: 0.2,
          duration: Duration.zero,
        );
      }
    });
  }

  Widget _buildClaroHeader({
    required bool isMobile,
    required bool showExpandedContent,
    required Color iconColor,
  }) {
    final toggleTooltip = widget.isExpanded ? 'Recolher menu' : 'Expandir menu';
    final toggleButton = Builder(
      builder: (buttonContext) => Tooltip(
        message: toggleTooltip,
        excludeFromSemantics: true,
        child: Focus(
          canRequestFocus: false,
          onFocusChange: (focused) =>
              _ensureVisibleOnFocus(buttonContext, focused),
          child: IconButton(
            onPressed: widget.onToggle,
            icon: Semantics(
              label: toggleTooltip,
              child: ExcludeSemantics(
                child: Icon(
                  widget.isExpanded ? Icons.chevron_left : Icons.menu,
                  size: isMobile ? 20 : 22,
                  color: iconColor,
                ),
              ),
            ),
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused)) {
                  return iconColor.withValues(alpha: 0.24);
                }
                if (states.contains(WidgetState.hovered)) {
                  return iconColor.withValues(alpha: 0.18);
                }
                return iconColor.withValues(alpha: 0.12);
              }),
              foregroundColor: WidgetStatePropertyAll(iconColor),
              minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
              padding: const WidgetStatePropertyAll(EdgeInsets.zero),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: WidgetStateProperty.resolveWith((states) {
                return RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: states.contains(WidgetState.focused)
                      ? BorderSide(color: iconColor, width: 2)
                      : BorderSide.none,
                );
              }),
            ),
          ),
        ),
      ),
    );

    if (!showExpandedContent) {
      return Padding(
        padding: EdgeInsets.fromLTRB(6, isMobile ? 8 : 10, 6, 8),
        child: Center(child: toggleButton),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 12 : 14,
        isMobile ? 10 : 12,
        isMobile ? 8 : 10,
        isMobile ? 8 : 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Menu',
                softWrap: true,
                style: TextStyle(
                  color: iconColor,
                  fontSize: isMobile ? 14 : 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  height: 1.25,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          toggleButton,
        ],
      ),
    );
  }

  Widget _buildClaroExportButton({
    required bool isMobile,
    required bool showExpandedContent,
    required Color backgroundColor,
    required Color iconColor,
  }) {
    final button = Builder(
      builder: (buttonContext) => ElevatedButton(
        onPressed: widget.onExport,
        onFocusChange: (focused) =>
            _ensureVisibleOnFocus(buttonContext, focused),
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return iconColor.withValues(alpha: 0.45);
            }
            return iconColor;
          }),
          foregroundColor: WidgetStatePropertyAll(backgroundColor),
          padding: WidgetStatePropertyAll(
            showExpandedContent
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                : EdgeInsets.zero,
          ),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          elevation: const WidgetStatePropertyAll(1.5),
          shape: WidgetStateProperty.resolveWith((states) {
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: states.contains(WidgetState.focused)
                  ? const BorderSide(color: TFPrimitiveColors.blue300, width: 2.5)
                  : BorderSide.none,
            );
          }),
        ),
        child: Semantics(
          label: 'Exportar',
          child: ExcludeSemantics(
            child: showExpandedContent
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.download, size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Exportar',
                          softWrap: true,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isMobile ? 12 : 13,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  )
                : const Icon(Icons.download, size: 20),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: showExpandedContent ? (isMobile ? 8 : 10) : 6,
      ),
      child: Tooltip(
        message: 'Exportar',
        excludeFromSemantics: true,
        child: showExpandedContent
            ? SizedBox(width: double.infinity, child: button)
            : Center(child: button),
      ),
    );
  }

  Widget _buildClaroDivider(bool isMobile, Color iconColor) {
    return Divider(
      height: isMobile ? 14 : 18,
      thickness: 1,
      indent: isMobile ? 8 : 12,
      endIndent: isMobile ? 8 : 12,
      color: iconColor.withValues(alpha: 0.22),
    );
  }

  List<Widget> _buildClaroNavigationChildren({
    required bool isMobile,
    required bool showExpandedContent,
    required double availableWidth,
    required double iconSize,
    required Color iconColor,
    required Color selectedColor,
  }) {
    Widget item(
      IconData icon,
      int index,
      String label, {
      int? badgeCount,
    }) {
      return _ClaroSidebarItem(
        icon: icon,
        label: label,
        isSelected: selectedIndex == index,
        showExpandedContent: showExpandedContent,
        availableWidth: availableWidth,
        isMobile: isMobile,
        iconSize: iconSize,
        iconColor: iconColor,
        selectedColor: selectedColor,
        badgeCount: badgeCount,
        onTap: () => widget.onItemSelected?.call(index),
      );
    }

    return [
      // Sempre visível para todos
      item(Icons.grid_view, 0, 'Atividades'),
      item(Icons.people, 1, 'Equipe'),
      item(Icons.directions_car, 2, 'Frota'),
      _buildClaroDivider(isMobile, iconColor),
      // Horas e Confirmação de Ordens - disponíveis para todos os usuários
      item(Icons.access_time, 20, 'Horas'),
      item(Icons.fact_check, 27, 'Confirmação de Ordens'),
      // Apenas para root
      if (widget.isRoot) ...[
        item(Icons.dashboard, 4, 'Dashboard'),
        item(Icons.description, 5, 'Documento'),
        item(Icons.list, 6, 'Lista'),
        item(Icons.pie_chart, 7, 'Gráfico'),
        item(Icons.arrow_forward, 8, 'Avançar'),
        item(Icons.notifications_active, 9, 'Alertas'),
        item(Icons.history, 10, 'Histórico'),
        item(Icons.checklist, 12, 'Checklist'),
        item(Icons.attach_money, 13, 'Custos'),
      ],
      _buildClaroDivider(isMobile, iconColor),
      // Sempre visível para todos
      item(Icons.description, 16, 'Notas SAP'),
      item(Icons.list_alt, 17, 'Ordens'),
      item(Icons.assignment, 18, 'ATs'),
      item(Icons.description, 19, 'SIs'),
      if (widget.isRoot || widget.showGtdAndSupressao) ...[
        _buildClaroDivider(isMobile, iconColor),
        if (widget.isRoot)
          item(Icons.alt_route, 21, 'Linhas de Transmissão'),
        if (widget.showGtdAndSupressao)
          item(Icons.eco, 22, 'Supressão de Vegetação'),
      ],
      _buildClaroDivider(isMobile, iconColor),
      // Documentos - apenas root
      if (widget.isRoot)
        item(Icons.folder, 24, 'Documentos'),
      // Álbuns de Mídia - disponível para todos
      item(Icons.photo_library, 23, 'Álbuns de Imagens'),
      if (widget.showGtd) ...[
        _buildClaroDivider(isMobile, iconColor),
        item(Icons.check_circle_outline, 25, 'GTD'),
      ],
      _buildClaroDivider(isMobile, iconColor),
      item(
        Icons.bug_report,
        26,
        'Melhorias e Bugs',
        badgeCount: _effectiveMelhoriasBugsCount,
      ),
      if (widget.showAiAssistants)
        item(
          Icons.smart_toy,
          28,
          'Assistentes IA',
        ),
    ];
  }

  Widget _buildLegacySidebar({
    required bool isMobile,
    required double currentWidth,
    required double iconSize,
    required double buttonHeight,
    required double iconContainerSize,
    required Color backgroundColor,
    required Color iconColor,
    required Color selectedColor,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      width: currentWidth,
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          // Botão de toggle (menu/close)
          Container(
            margin: EdgeInsets.all(isMobile ? 8 : 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: IconButton(
              icon: Icon(
                widget.isExpanded ? Icons.chevron_left : Icons.menu,
                size: isMobile ? 20 : 24,
                color: iconColor,
              ),
              onPressed: widget.onToggle,
              padding: EdgeInsets.all(isMobile ? 8 : 12),
              constraints: BoxConstraints(
                minWidth: iconContainerSize,
                minHeight: iconContainerSize,
              ),
            ),
          ),
          SizedBox(height: isMobile ? 4 : 8),
          // Botão Export
          Container(
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12),
            child: ElevatedButton(
              onPressed: widget.onExport,
              style: ElevatedButton.styleFrom(
                backgroundColor: iconColor,
                foregroundColor: backgroundColor,
                padding: EdgeInsets.symmetric(vertical: isMobile ? 8 : 10),
                minimumSize: Size(double.infinity, buttonHeight),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 2,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.download, size: 18),
                  if (widget.isExpanded) ...[
                    const SizedBox(width: 8),
                    Text(
                      'Exportar',
                      style: TextStyle(
                        fontSize: isMobile ? 11 : 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: isMobile ? 8 : 16),
          // Ícones verticais
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Sempre visível para todos
                  _buildSidebarIcon(Icons.grid_view, 0, 'Atividades', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(Icons.people, 1, 'Equipe', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(Icons.directions_car, 2, 'Frota', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  // Divider após Frota
                  Divider(
                    height: isMobile ? 16 : 24,
                    thickness: 1,
                    indent: isMobile ? 8 : 12,
                    endIndent: isMobile ? 8 : 12,
                    color: iconColor.withOpacity(0.2),
                  ),
                  // Horas - disponível para todos os usuários
                  _buildSidebarIcon(Icons.access_time, 20, 'Horas', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  // Confirmação de Ordens - disponível para todos os usuários
                  _buildSidebarIcon(Icons.fact_check, 27, 'Confirmação de Ordens', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  // Apenas para root
                  if (widget.isRoot) ...[
                    _buildSidebarIcon(Icons.dashboard, 4, 'Dashboard', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.description, 5, 'Documento', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.list, 6, 'Lista', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.pie_chart, 7, 'Gráfico', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.arrow_forward, 8, 'Avançar', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.notifications_active, 9, 'Alertas', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.history, 10, 'Histórico', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.checklist, 12, 'Checklist', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    _buildSidebarIcon(Icons.attach_money, 13, 'Custos', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  ],
                  // Divider antes de Notas SAP
                  Divider(
                    height: isMobile ? 16 : 24,
                    thickness: 1,
                    indent: isMobile ? 8 : 12,
                    endIndent: isMobile ? 8 : 12,
                    color: iconColor.withOpacity(0.2),
                  ),
                  // Sempre visível para todos
                  _buildSidebarIcon(Icons.description, 16, 'Notas SAP', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(Icons.list_alt, 17, 'Ordens', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(Icons.assignment, 18, 'ATs', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(Icons.description, 19, 'SIs', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  Divider(
                    height: isMobile ? 16 : 24,
                    thickness: 1,
                    indent: isMobile ? 8 : 12,
                    endIndent: isMobile ? 8 : 12,
                    color: iconColor.withOpacity(0.2),
                  ),
                  // _buildSidebarIcon(Icons.checklist_rtl, 3, 'Demandas', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  if (widget.isRoot || widget.showGtdAndSupressao) ...[
                    Divider(
                      height: isMobile ? 16 : 24,
                      thickness: 1,
                      indent: isMobile ? 8 : 12,
                      endIndent: isMobile ? 8 : 12,
                      color: iconColor.withOpacity(0.2),
                    ),
                    if (widget.isRoot)
                      _buildSidebarIcon(Icons.alt_route, 21, 'Linhas de Transmissão', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                    if (widget.showGtdAndSupressao)
                      _buildSidebarIcon(Icons.eco, 22, 'Supressão de Vegetação', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  ],
                  // Divider antes de Documentos/Álbuns
                  Divider(
                    height: isMobile ? 16 : 24,
                    thickness: 1,
                    indent: isMobile ? 8 : 12,
                    endIndent: isMobile ? 8 : 12,
                    color: iconColor.withOpacity(0.2),
                  ),
                  // Documentos - apenas root (como demais restritos)
                  if (widget.isRoot)
                    _buildSidebarIcon(Icons.folder, 24, 'Documentos', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  // Álbuns de Mídia - disponível para todos
                  _buildSidebarIcon(Icons.photo_library, 23, 'Álbuns de Imagens', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  if (widget.showGtd) ...[
                    Divider(
                      height: isMobile ? 16 : 24,
                      thickness: 1,
                      indent: isMobile ? 8 : 12,
                      endIndent: isMobile ? 8 : 12,
                      color: iconColor.withOpacity(0.2),
                    ),
                    _buildSidebarIcon(Icons.check_circle_outline, 25, 'GTD', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  ],
                  Divider(
                    height: isMobile ? 16 : 24,
                    thickness: 1,
                    indent: isMobile ? 8 : 12,
                    endIndent: isMobile ? 8 : 12,
                    color: iconColor.withOpacity(0.2),
                  ),
                  // _buildSidebarIcon(Icons.account_tree, 29, 'Projetos', isMobile, iconSize, iconContainerSize, iconColor, selectedColor),
                  _buildSidebarIcon(
                    Icons.bug_report,
                    26,
                    'Melhorias e Bugs',
                    isMobile,
                    iconSize,
                    iconContainerSize,
                    iconColor,
                    selectedColor,
                    badgeCount: _effectiveMelhoriasBugsCount,
                  ),
                  if (widget.showAiAssistants)
                    _buildSidebarIcon(
                      Icons.smart_toy,
                      28,
                      'Assistentes IA',
                      isMobile,
                      iconSize,
                      iconContainerSize,
                      iconColor,
                      selectedColor,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarIcon(
    IconData icon,
    int index,
    String tooltip,
    bool isMobile,
    double iconSize,
    double containerSize,
    Color iconColor,
    Color selectedColor, {
    int? badgeCount,
  }) {
    final isSelected = selectedIndex == index;
    final hasBadge = badgeCount != null && badgeCount > 0;

    Widget iconWidget = Icon(
      icon,
      color: isSelected ? iconColor : iconColor.withValues(alpha: 0.7),
      size: iconSize,
    );

    if (hasBadge && !widget.isExpanded) {
      iconWidget = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          iconWidget,
          Positioned(
            right: -8,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Center(
                child: Text(
                  badgeCount > 99 ? '99+' : badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 4 : 8),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: () {
            widget.onItemSelected?.call(index);
          },
          child: Container(
            width: double.infinity,
            height: containerSize,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 4 : 8),
            padding: EdgeInsets.symmetric(horizontal: widget.isExpanded ? 12 : 0),
            decoration: BoxDecoration(
              color: isSelected 
                  ? selectedColor
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isSelected
                  ? Border.all(color: iconColor.withValues(alpha: 0.3), width: 1)
                  : null,
            ),
            child: widget.isExpanded
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        color: isSelected ? iconColor : iconColor.withValues(alpha: 0.7),
                        size: iconSize,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tooltip,
                          style: TextStyle(
                            color: isSelected ? iconColor : iconColor.withValues(alpha: 0.8),
                            fontSize: isMobile ? 11 : 12,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      if (hasBadge)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 2,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Text(
                            badgeCount > 99 ? '99+' : badgeCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  )
                : Center(child: iconWidget),
          ),
        ),
      ),
    );
  }
}

class _ClaroSidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool showExpandedContent;
  final double availableWidth;
  final bool isMobile;
  final double iconSize;
  final Color iconColor;
  final Color selectedColor;
  final int? badgeCount;
  final VoidCallback onTap;

  const _ClaroSidebarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.showExpandedContent,
    required this.availableWidth,
    required this.isMobile,
    required this.iconSize,
    required this.iconColor,
    required this.selectedColor,
    required this.onTap,
    this.badgeCount,
  });

  @override
  State<_ClaroSidebarItem> createState() => _ClaroSidebarItemState();
}

class _ClaroSidebarItemState extends State<_ClaroSidebarItem> {
  bool _isFocused = false;
  bool _isHovered = false;

  void _handleFocusChange(bool focused) {
    if (_isFocused != focused) {
      setState(() => _isFocused = focused);
    }
    if (focused && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Scrollable.maybeOf(context) != null) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.35,
            duration: Duration.zero,
          );
        }
      });
    }
  }

  Widget _buildExpandedBadge(String badgeText) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      constraints: const BoxConstraints(minWidth: 22, minHeight: 20),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.red700,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Text(
        badgeText,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }

  Widget _buildCompactIcon({
    required BuildContext context,
    required bool hasBadge,
    required String badgeText,
  }) {
    final baseIcon = Icon(
      widget.icon,
      color: widget.isSelected
          ? widget.iconColor
          : widget.iconColor.withValues(alpha: 0.85),
      size: widget.iconSize,
    );

    if (!hasBadge) {
      return baseIcon;
    }

    final compactBadgeScaler =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        baseIcon,
        Positioned(
          right: -10,
          top: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
            constraints: const BoxConstraints(minWidth: 18, minHeight: 16),
            decoration: BoxDecoration(
              color: TFPrimitiveColors.red700,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white, width: 1),
            ),
            child: Center(
              child: Text(
                badgeText,
                textScaler: compactBadgeScaler,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= 1.5;
    final hasBadge = widget.badgeCount != null && widget.badgeCount! > 0;
    final badgeText = hasBadge
        ? (widget.badgeCount! > 99 ? '99+' : widget.badgeCount!.toString())
        : '';
    final stackExpandedBadge = hasBadge &&
        (isLargeText ||
            widget.availableWidth < 185.0 ||
            (widget.availableWidth < 250.0 && textScale >= 1.35));
    final semanticLabel = hasBadge
        ? '${widget.label}, $badgeText em aberto'
        : widget.label;
    final tooltipMessage =
        hasBadge ? '${widget.label} ($badgeText)' : widget.label;

    final horizontalMargin =
        widget.showExpandedContent ? (widget.isMobile ? 6.0 : 8.0) : 6.0;
    final labelText = Text(
      widget.label,
      softWrap: true,
      style: TextStyle(
        color: widget.isSelected
            ? widget.iconColor
            : widget.iconColor.withValues(alpha: 0.92),
        fontSize: widget.isMobile ? 12.5 : 13.0,
        fontWeight: widget.isSelected ? FontWeight.w700 : FontWeight.w500,
        height: 1.25,
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalMargin,
        0,
        horizontalMargin,
        widget.isMobile ? 4 : 6,
      ),
      child: Semantics(
        container: true,
        button: true,
        selected: widget.isSelected,
        enabled: true,
        label: semanticLabel,
        child: Tooltip(
          message: tooltipMessage,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              onFocusChange: _handleFocusChange,
              onHover: (hovered) {
                if (_isHovered != hovered) {
                  setState(() => _isHovered = hovered);
                }
              },
              borderRadius: BorderRadius.circular(8),
              hoverColor: widget.iconColor.withValues(alpha: 0.10),
              focusColor: widget.iconColor.withValues(alpha: 0.16),
              splashColor: widget.iconColor.withValues(alpha: 0.18),
              highlightColor: widget.iconColor.withValues(alpha: 0.12),
              child: ExcludeSemantics(
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    minHeight: !widget.showExpandedContent && hasBadge
                        ? 48.0
                        : 44.0,
                  ),
                  padding: widget.showExpandedContent
                      ? EdgeInsets.symmetric(
                          horizontal: widget.isMobile ? 10 : 12,
                          vertical: widget.isMobile ? 9 : 10,
                        )
                      : const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: widget.isSelected
                        ? widget.selectedColor
                        : (_isFocused
                            ? widget.iconColor.withValues(alpha: 0.14)
                            : (_isHovered
                                ? widget.iconColor.withValues(alpha: 0.08)
                                : Colors.transparent)),
                    borderRadius: BorderRadius.circular(8),
                    border: _isFocused
                        ? Border.all(color: widget.iconColor, width: 2)
                        : (widget.isSelected
                            ? Border.all(
                                color: widget.iconColor.withValues(alpha: 0.45),
                                width: 1,
                              )
                            : null),
                  ),
                  child: widget.showExpandedContent
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (widget.isSelected) ...[
                              Container(
                                width: 3,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: widget.iconColor,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              SizedBox(width: isLargeText ? 6 : 8),
                            ],
                            Icon(
                              widget.icon,
                              color: widget.isSelected
                                  ? widget.iconColor
                                  : widget.iconColor.withValues(alpha: 0.85),
                              size: widget.iconSize,
                            ),
                            SizedBox(width: isLargeText ? 8 : 10),
                            Expanded(
                              child: stackExpandedBadge
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        labelText,
                                        const SizedBox(height: 4),
                                        _buildExpandedBadge(badgeText),
                                      ],
                                    )
                                  : labelText,
                            ),
                            if (hasBadge && !stackExpandedBadge) ...[
                              const SizedBox(width: 8),
                              _buildExpandedBadge(badgeText),
                            ],
                          ],
                        )
                      : Center(
                          child: _buildCompactIcon(
                            context: context,
                            hasBadge: hasBadge,
                            badgeText: badgeText,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


