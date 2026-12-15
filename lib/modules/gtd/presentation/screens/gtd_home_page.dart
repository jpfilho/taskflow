import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../data/gtd_sync_service.dart';
import '../../domain/gtd_session.dart';
import '../tabs/gtd_capture_tab.dart';
import '../tabs/gtd_process_tab.dart';
import '../tabs/gtd_agora_tab.dart';
import '../tabs/gtd_someday_tab.dart';
import '../tabs/gtd_projects_tab.dart';
import '../tabs/gtd_weekly_review_tab.dart';
import '../tabs/gtd_panel_tab.dart';
import '../tabs/gtd_andamento_tab.dart';

class _GtdHomeTabSpec {
  final IconData icon;
  final String label;

  const _GtdHomeTabSpec({required this.icon, required this.label});
}

const List<_GtdHomeTabSpec> _kGtdHomeTabs = [
  _GtdHomeTabSpec(icon: Icons.dashboard_rounded, label: 'Painel'),
  _GtdHomeTabSpec(icon: Icons.inbox, label: 'Capturar'),
  _GtdHomeTabSpec(icon: Icons.tune, label: 'Processar'),
  _GtdHomeTabSpec(icon: Icons.play_circle_fill, label: 'Agora'),
  _GtdHomeTabSpec(icon: Icons.schedule, label: 'Algum dia'),
  _GtdHomeTabSpec(icon: Icons.note_alt_outlined, label: 'Em andamento'),
  _GtdHomeTabSpec(icon: Icons.folder, label: 'Projetos'),
  _GtdHomeTabSpec(icon: Icons.calendar_view_week, label: 'Revisão'),
];

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
@visibleForTesting
bool isClaroGtdHomeTheme(BuildContext context) {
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

/// Página principal GTD com abas: Painel, Capturar, Processar, Agora, Algum dia, Em andamento, Projetos, Revisão.
class GtdHomePage extends StatefulWidget {
  const GtdHomePage({
    super.key,
    this.canAccessOverride,
    this.currentUserIdOverride,
    this.initializeSyncOverride,
    this.tabBuildersOverride,
  });

  @visibleForTesting
  final bool? canAccessOverride;

  @visibleForTesting
  final String? currentUserIdOverride;

  @visibleForTesting
  final Future<void> Function(String userId)? initializeSyncOverride;

  @visibleForTesting
  final List<Widget> Function(TabController controller)? tabBuildersOverride;

  @override
  State<GtdHomePage> createState() => _GtdHomePageState();
}

class _GtdHomePageState extends State<GtdHomePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _syncReady = false;

  bool get _canAccess => widget.canAccessOverride ?? GtdSession.canAccessGtd;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _kGtdHomeTabs.length, vsync: this);
    _initSync();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initSync() async {
    if (!_canAccess) {
      if (mounted) setState(() => _syncReady = true);
      return;
    }
    final userId = widget.currentUserIdOverride ?? GtdSession.currentUserId;
    if (userId != null) {
      if (widget.initializeSyncOverride != null) {
        await widget.initializeSyncOverride!(userId);
      } else {
        await GtdSyncService.instance().initialize(userId);
      }
    }
    if (mounted) setState(() => _syncReady = true);
  }

  List<Widget> _buildTabChildren() {
    if (widget.tabBuildersOverride != null) {
      final children = widget.tabBuildersOverride!(_tabController);
      assert(children.length == _kGtdHomeTabs.length);
      return children;
    }
    return [
      GtdPanelTab(
        onGoToTab: _tabController.animateTo,
        tabController: _tabController,
      ),
      GtdCaptureTab(tabController: _tabController),
      const GtdProcessTab(),
      const GtdAgoraTab(),
      const GtdSomedayTab(),
      const GtdAndamentoTab(),
      const GtdProjectsTab(),
      const GtdWeeklyReviewTab(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = isClaroGtdHomeTheme(context);

    if (!_canAccess) {
      if (!isClaro) {
        return const Scaffold(
          body: Center(child: Text('Acesso ao GTD não permitido. Faça login.')),
        );
      }
      final ext =
          Theme.of(context).extension<TaskFlowThemeExtension>() ??
          TaskFlowThemeExtension.light();
      return Scaffold(
        backgroundColor: ext.colors.background,
        body: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(ext.spacing.lg),
            child: Text(
              'Acesso ao GTD não permitido. Faça login.',
              textAlign: TextAlign.center,
              style: ext.typography.bodyLarge.copyWith(
                color: ext.colors.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    if (!isClaro) {
      return _buildLegacyScaffold();
    }

    return _buildClaroScaffold(context);
  }

  Widget _buildLegacyScaffold() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GTD'),
        elevation: 0,
        scrolledUnderElevation: 2,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: _kGtdHomeTabs
              .map((tab) => Tab(icon: Icon(tab.icon), text: tab.label))
              .toList(growable: false),
        ),
      ),
      body: _syncReady
          ? TabBarView(
              controller: _tabController,
              children: _buildTabChildren(),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildClaroScaffold(BuildContext context) {
    final ext =
        Theme.of(context).extension<TaskFlowThemeExtension>() ??
        TaskFlowThemeExtension.light();
    final colors = ext.colors;
    final typography = ext.typography;
    final spacing = ext.spacing;
    final radius = ext.radius;

    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompactWidth = mediaSize.width < 420;
    final isLargeText = textScale >= 1.5;

    final titleFontSize = isCompactWidth
        ? 20.0
        : (typography.pageTitle.fontSize ?? 22.0);
    final toolbarHeight = math.max(
      56.0,
      (titleFontSize * textScale * 1.25 + 20.0).ceilToDouble(),
    );

    final tabFontSize = (isCompactWidth || isLargeText) ? 12.0 : 13.0;
    final tabIconSize = (isCompactWidth && isLargeText) ? 16.0 : 18.0;
    final scaledTabLineHeight = tabFontSize * textScale * 1.25;
    final tabHeight = math.max(
      48.0,
      (math.max(tabIconSize, scaledTabLineHeight) + 24.0).ceilToDouble(),
    );

    final tabLabelStyle = typography.labelMedium.copyWith(
      fontSize: tabFontSize,
      fontWeight: FontWeight.w700,
      height: 1.25,
    );
    final tabUnselectedLabelStyle = typography.labelMedium.copyWith(
      fontSize: tabFontSize,
      fontWeight: FontWeight.w500,
      height: 1.25,
    );

    final tabBar = TabBar(
      key: const ValueKey('gtd_home_claro_tabbar'),
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: EdgeInsets.symmetric(
        horizontal: isCompactWidth ? spacing.xs : spacing.sm,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      labelColor: TFPrimitiveColors.navy800,
      unselectedLabelColor: colors.textSecondary,
      labelStyle: tabLabelStyle,
      unselectedLabelStyle: tabUnselectedLabelStyle,
      indicatorSize: TabBarIndicatorSize.tab,
      indicatorWeight: 3,
      indicator: BoxDecoration(
        color: TFPrimitiveColors.navy50,
        border: Border(
          bottom: BorderSide(color: colors.primary, width: 3),
        ),
      ),
      dividerColor: colors.borderSubtle,
      dividerHeight: 1,
      splashBorderRadius: BorderRadius.circular(radius.sm),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return colors.focus;
        }
        if (states.contains(WidgetState.pressed)) {
          return colors.selected;
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.hover;
        }
        return null;
      }),
      tabs: [
        for (int index = 0; index < _kGtdHomeTabs.length; index++)
          Tab(
            height: tabHeight,
            child: _GtdClaroTabContent(
              key: ValueKey('gtd_home_claro_tab_content_$index'),
              pillKey: ValueKey('gtd_home_claro_tab_pill_$index'),
              icon: _kGtdHomeTabs[index].icon,
              label: _kGtdHomeTabs[index].label,
              iconSize: tabIconSize,
              horizontalPadding: (isCompactWidth && isLargeText)
                  ? spacing.xs + spacing.xxs
                  : (isCompactWidth ? spacing.sm : spacing.md),
              gap: (isCompactWidth && isLargeText)
                  ? spacing.xs
                  : spacing.xs + spacing.xxs,
              focusBorderColor: colors.borderFocus,
              borderRadius: radius.sm,
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        key: const ValueKey('gtd_home_claro_header'),
        toolbarHeight: toolbarHeight,
        backgroundColor: TFPrimitiveColors.navy800,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: colors.textPrimary.withValues(alpha: 0.16),
        elevation: 0,
        scrolledUnderElevation: 2,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: isCompactWidth ? 28 : 32,
                height: isCompactWidth ? 28 : 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(radius.sm),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Icon(
                  Icons.checklist_rounded,
                  size: isCompactWidth ? 16 : 18,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(width: spacing.sm),
            Flexible(
              child: Text(
                'GTD',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: typography.pageTitle.copyWith(
                  fontSize: titleFontSize,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: tabBar.preferredSize,
          child: Material(
            key: const ValueKey('gtd_home_claro_tabbar_surface'),
            color: colors.surface,
            child: tabBar,
          ),
        ),
      ),
      body: _syncReady
          ? TabBarView(
              controller: _tabController,
              children: _buildTabChildren(),
            )
          : const Center(
              child: CircularProgressIndicator(
                color: TFPrimitiveColors.navy800,
              ),
            ),
    );
  }
}

class _GtdClaroTabContent extends StatelessWidget {
  const _GtdClaroTabContent({
    super.key,
    required this.pillKey,
    required this.icon,
    required this.label,
    required this.iconSize,
    required this.horizontalPadding,
    required this.gap,
    required this.focusBorderColor,
    required this.borderRadius,
  });

  final Key pillKey;
  final IconData icon;
  final String label;
  final double iconSize;
  final double horizontalPadding;
  final double gap;
  final Color focusBorderColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final hasPrimaryFocus = Focus.maybeOf(context)?.hasPrimaryFocus ?? false;

    return Container(
      key: pillKey,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: TFSpacing.s4,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: hasPrimaryFocus ? focusBorderColor : Colors.transparent,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize),
          SizedBox(width: gap),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
          ),
        ],
      ),
    );
  }
}
