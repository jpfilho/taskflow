import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../config/app_menu_config.dart';
import '../services/auth_service_simples.dart';
import '../services/theme_service.dart';
import '../design_system/taskflow_design_system.dart';
import 'perfil_usuario_view.dart';

/// Cores corporativas específicas por módulo (garantindo contraste e legibilidade perfeita)
Color _getModuleColor(int index, TFSemanticColors colors, {bool isDark = false}) {
  switch (index) {
    case 0:
      return colors.primary; // Programação / Atividades
    case 1:
      return isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5); // Equipe
    case 2:
      return isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488); // Frota
    case 20:
      return colors.success; // Horas SAP (Verde)
    case 27:
      return colors.warning; // Confirmação de Ordens (Âmbar)
    case 16:
      return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED); // Notas SAP
    case 17:
      return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8); // Ordens
    case 18:
      return isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB); // ATs
    case 19:
      return isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C); // SIs
    case 15:
      return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7); // Chat
    case 23:
      return isDark ? const Color(0xFFF472B6) : const Color(0xFFDB2777); // Mídia
    case 26:
      return colors.danger; // Bugs e Melhorias (Vermelho)
    default:
      return colors.primary;
  }
}

/// Subtítulo funcional e contextual de cada módulo
String _getModuleSubtitle(int index) {
  switch (index) {
    case 0:
      return 'Gantt & Tarefas';
    case 1:
      return 'Escala & Recursos';
    case 2:
      return 'Veículos & Controle';
    case 20:
      return 'Apontamento SAP';
    case 27:
      return 'Conferência Ordens';
    case 16:
      return 'Notas de Manutenção';
    case 17:
      return 'Ordens de Serviço';
    case 18:
      return 'Autorizações Trab.';
    case 19:
      return 'Solicitações Interv.';
    case 15:
      return 'Canais & Mensagens';
    case 23:
      return 'Álbuns de Imagens';
    case 26:
      return 'Chamados & Suporte';
    case 14:
      return 'Preferências';
    default:
      return 'Gestão Operacional';
  }
}

/// Tela inicial de atalhos no mobile em total conformidade com o TaskFlow Design System.
/// Substitui os fundos com blur e cards genéricos por superfícies flat + border oficiais.
class HomeShortcutsScreen extends StatelessWidget {
  final void Function(int index, {String? viewMode, int? selectedTab}) onShortcutTap;
  /// Quantidade de alertas críticos (opcional). Se > 0, exibe card de alertas.
  final int? criticalAlertsCount;

  const HomeShortcutsScreen({
    super.key,
    required this.onShortcutTap,
    this.criticalAlertsCount,
  });

  @override
  Widget build(BuildContext context) {
    final allItems = AppMenuConfig.getVisibleItemsForCurrentUser();
    final user = AuthServiceSimples().currentUser;
    final displayName = _displayName(user?.nome, user?.email);
    final isRoot = user?.isRoot ?? false;

    return buildPresentation(
      context,
      allItems: allItems,
      displayName: displayName,
      isRoot: isRoot,
    );
  }

  /// Corpo de apresentação puro para reutilização pelo [build] de produção e por
  /// testes de widget offline sem inicializar autenticação/SDK.
  @visibleForTesting
  Widget buildPresentation(
    BuildContext context, {
    required List<AppMenuItem> allItems,
    required String displayName,
    required bool isRoot,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isClaroEstreito =
            _isClaroTheme(context, colors) &&
            constraints.maxWidth < TFBreakpoints.xs;

        final roleBadge = Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: isRoot
                ? colors.danger.withValues(alpha: 0.12)
                : colors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            isRoot ? 'ADMINISTRADOR ROOT' : 'OPERADOR',
            style: typography.labelSmall.copyWith(
              color: isRoot ? colors.danger : colors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 10,
              letterSpacing: 0.5,
            ),
          ),
        );

        const syncIndicator = TFSyncIndicator(
          state: TFSyncState.online,
          compact: true,
        );

        final sectionTitle = Text(
          'MÓDULOS OPERACIONAIS',
          style: typography.labelSmall.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        );

        final sectionCount = Text(
          '${allItems.length} disponíveis',
          style: typography.labelSmall.copyWith(
            color: colors.textMuted,
          ),
        );

        return Scaffold(
          backgroundColor: colors.background,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header institucional com design limpo do TaskFlow
                Container(
                  padding: isClaroEstreito
                      ? EdgeInsets.all(spacing.md)
                      : EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg, spacing.md),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      bottom: BorderSide(color: colors.borderSubtle),
                    ),
                  ),
                  child: Row(
                    children: [
                      // Avatar elegante com borda e inicial
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.1),
                          borderRadius: TFRadius.borderRadiusMd,
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: isClaroEstreito
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Text(
                                      displayName.isNotEmpty
                                          ? displayName.substring(0, 1).toUpperCase()
                                          : 'U',
                                      style: typography.cardTitle.copyWith(
                                        color: colors.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  displayName.isNotEmpty ? displayName.substring(0, 1).toUpperCase() : 'U',
                                  style: typography.cardTitle.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      // Saudação e Papel do Usuário
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Olá, $displayName!',
                              style: typography.pageTitle.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                              maxLines: isClaroEstreito ? null : 1,
                              overflow: isClaroEstreito ? null : TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: spacing.sm,
                              runSpacing: spacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                roleBadge,
                                syncIndicator,
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Ação rápida: Perfil
                      IconButton(
                        icon: Icon(Icons.account_circle_outlined, color: colors.textSecondary, size: 26),
                        tooltip: 'Meu Perfil',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const PerfilUsuarioView()),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Conteúdo scrollável com os atalhos
                Expanded(
                  child: ListView(
                    padding: isClaroEstreito
                        ? EdgeInsets.fromLTRB(spacing.md, spacing.lg, spacing.md, spacing.xxxl)
                        : EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg, 100),
                    children: [
                      // Card de Alertas Críticos (quando houver)
                      if (criticalAlertsCount != null && criticalAlertsCount! > 0) ...[
                        _buildCriticalAlertsCard(
                          colors: colors,
                          typography: typography,
                          spacing: spacing,
                          focusableForClaro: isClaroEstreito,
                        ),
                        SizedBox(height: spacing.lg),
                      ],

                      // Título da Seção
                      if (isClaroEstreito)
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: spacing.sm,
                          runSpacing: spacing.xs,
                          children: [
                            sectionTitle,
                            sectionCount,
                          ],
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: sectionTitle),
                            const SizedBox(width: 8),
                            sectionCount,
                          ],
                        ),
                      SizedBox(height: spacing.md),

                      // Grid de Módulos Operacionais com TFCard oficial
                      if (allItems.isEmpty)
                        TFEmptyState(
                          icon: Icons.apps_outlined,
                          title: 'Nenhum módulo disponível',
                          description:
                              'Não há atalhos habilitados para este perfil.',
                        )
                      else if (isClaroEstreito)
                        _buildClaroEstreitoGrid(
                          items: allItems,
                          colors: colors,
                          typography: typography,
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.35,
                          ),
                          itemCount: allItems.length,
                          itemBuilder: (context, i) {
                            final item = allItems[i];
                            final isDarkTheme =
                                Theme.of(context).brightness == Brightness.dark;
                            final moduleColor = _getModuleColor(
                              item.index,
                              colors,
                              isDark: isDarkTheme,
                            );
                            final subtitle = _getModuleSubtitle(item.index);
                            final hasAlert = item.index == 0 && criticalAlertsCount != null && criticalAlertsCount! > 0;

                            return Semantics(
                              button: true,
                              label: item.label,
                              child: TFCard(
                                variant: TFCardVariant.interactive,
                                onTap: () => onShortcutTap(item.index),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Linha superior: Ícone com fundo temático + badge opcional
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: moduleColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            item.icon,
                                            color: moduleColor,
                                            size: 20,
                                          ),
                                        ),
                                        if (hasAlert)
                                          Flexible(
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: colors.danger,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '$criticalAlertsCount',
                                                style: TextStyle(
                                                  color: colors.dangerForeground,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          )
                                        else
                                          Icon(
                                            TFIcons.chevronRight,
                                            color: colors.textMuted.withValues(alpha: 0.5),
                                            size: 16,
                                          ),
                                      ],
                                    ),
                                    // Informações do Módulo
                                    Flexible(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.label,
                                            style: typography.bodyMedium.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: colors.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            subtitle,
                                            style: typography.labelSmall.copyWith(
                                              color: colors.textMuted,
                                              fontSize: 11,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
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
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Barra de navegação inferior corporativa do TaskFlow
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                top: BorderSide(color: colors.borderSubtle),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: isClaroEstreito
                ? Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 18,
                              child: _NavButton(
                                icon: Icons.home_rounded,
                                label: 'Início',
                                isSelected: true,
                                colors: colors,
                                typography: typography,
                                compact: true,
                                onTap: () {},
                              ),
                            ),
                            Expanded(
                              flex: 34,
                              child: _NavButton(
                                icon: Icons.grid_view_rounded,
                                label: 'Programação',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                compact: true,
                                onTap: () => onShortcutTap(0),
                              ),
                            ),
                            Expanded(
                              flex: 15,
                              child: _NavButton(
                                icon: Icons.dynamic_feed_rounded,
                                label: 'Feed',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                compact: true,
                                onTap: () => onShortcutTap(0, viewMode: 'feed', selectedTab: 4),
                              ),
                            ),
                            Expanded(
                              flex: 15,
                              child: _NavButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                compact: true,
                                onTap: () => onShortcutTap(15),
                              ),
                            ),
                            Expanded(
                              flex: 18,
                              child: _NavButton(
                                icon: Icons.settings_rounded,
                                label: 'Config',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                compact: true,
                                onTap: () => onShortcutTap(14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Expanded(
                              child: _NavButton(
                                icon: Icons.home_rounded,
                                label: 'Início',
                                isSelected: true,
                                colors: colors,
                                typography: typography,
                                onTap: () {},
                              ),
                            ),
                            Expanded(
                              child: _NavButton(
                                icon: Icons.grid_view_rounded,
                                label: 'Programação',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                onTap: () => onShortcutTap(0),
                              ),
                            ),
                            Expanded(
                              child: _NavButton(
                                icon: Icons.dynamic_feed_rounded,
                                label: 'Feed',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                onTap: () => onShortcutTap(0, viewMode: 'feed', selectedTab: 4),
                              ),
                            ),
                            Expanded(
                              child: _NavButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                onTap: () => onShortcutTap(15),
                              ),
                            ),
                            Expanded(
                              child: _NavButton(
                                icon: Icons.settings_rounded,
                                label: 'Config',
                                isSelected: false,
                                colors: colors,
                                typography: typography,
                                onTap: () => onShortcutTap(14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildCriticalAlertsCard({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required bool focusableForClaro,
  }) {
    final card = TFCard(
      variant: TFCardVariant.interactive,
      onTap: () => onShortcutTap(9),
      padding: EdgeInsets.all(spacing.md),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              color: colors.danger.withValues(alpha: 0.12),
              borderRadius: TFRadius.borderRadiusSm,
            ),
            child: Icon(TFIcons.warning, color: colors.danger, size: 22),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PENDÊNCIAS CRÍTICAS',
                  style: typography.labelSmall.copyWith(
                    color: colors.danger,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$criticalAlertsCount atividades requerem atenção imediata.',
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Icon(TFIcons.chevronRight, color: colors.textMuted, size: 18),
        ],
      ),
    );

    if (!focusableForClaro) {
      return card;
    }

    return _ClaroFocusableCard(
      colors: colors,
      onActivate: () => onShortcutTap(9),
      child: card,
    );
  }

  Widget _buildClaroEstreitoGrid({
    required List<AppMenuItem> items,
    required TFSemanticColors colors,
    required TFTypography typography,
  }) {
    const double gridGap = 10.0;
    final rows = <Widget>[];

    for (int i = 0; i < items.length; i += 2) {
      final first = items[i];
      final second = (i + 1 < items.length) ? items[i + 1] : null;

      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: gridGap));
      }

      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildClaroEstreitoCard(
                  item: first,
                  colors: colors,
                  typography: typography,
                ),
              ),
              const SizedBox(width: gridGap),
              Expanded(
                child: second != null
                    ? _buildClaroEstreitoCard(
                        item: second,
                        colors: colors,
                        typography: typography,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildClaroEstreitoCard({
    required AppMenuItem item,
    required TFSemanticColors colors,
    required TFTypography typography,
  }) {
    final moduleColor = _getModuleColor(item.index, colors, isDark: false);
    final subtitle = _getModuleSubtitle(item.index);
    final hasAlert = item.index == 0 && criticalAlertsCount != null && criticalAlertsCount! > 0;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 112),
      child: _ClaroFocusableCard(
        colors: colors,
        onActivate: () => onShortcutTap(item.index),
        child: TFCard(
          variant: TFCardVariant.interactive,
          onTap: () => onShortcutTap(item.index),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Linha superior: Ícone com fundo temático + badge opcional
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: moduleColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      item.icon,
                      color: moduleColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (hasAlert)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.danger,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$criticalAlertsCount',
                          style: TextStyle(
                            color: colors.dangerForeground,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )
                  else
                    Icon(
                      TFIcons.chevronRight,
                      color: colors.textMuted.withValues(alpha: 0.5),
                      size: 16,
                    ),
                ],
              ),
              // Informações do Módulo (sem elipse no Claro estreito)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: typography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: typography.labelSmall.copyWith(
                        color: colors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isClaroTheme(BuildContext context, TFSemanticColors colors) {
    if (ThemeService.getCurrentTheme() != AppTheme.light) {
      return false;
    }
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    if (colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
        theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite ||
        theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy) {
      return false;
    }
    return true;
  }

  static String _displayName(String? nome, String? email) {
    if (nome != null && nome.trim().isNotEmpty) {
      final parts = nome.trim().split(RegExp(r'\s+'));
      return parts.first;
    }
    if (email != null && email.trim().isNotEmpty) {
      final part = email.trim().split('@').first;
      if (part.isNotEmpty) {
        return part[0].toUpperCase() + part.substring(1).toLowerCase();
      }
    }
    return 'Usuário';
  }
}

class _ClaroFocusableCard extends StatefulWidget {
  final VoidCallback onActivate;
  final TFSemanticColors colors;
  final Widget child;

  const _ClaroFocusableCard({
    required this.onActivate,
    required this.colors,
    required this.child,
  });

  @override
  State<_ClaroFocusableCard> createState() => _ClaroFocusableCardState();
}

class _ClaroFocusableCardState extends State<_ClaroFocusableCard> {
  bool _hasFocusHighlight = false;

  void _handleActivate() {
    widget.onActivate();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              _handleActivate();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (ButtonActivateIntent intent) {
              _handleActivate();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (bool focused) {
          if (_hasFocusHighlight != focused) {
            setState(() => _hasFocusHighlight = focused);
          }
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: _hasFocusHighlight
              ? BoxDecoration(
                  borderRadius: TFRadius.borderRadiusMd,
                  border: Border.all(
                    color: widget.colors.borderFocus,
                    width: 2,
                  ),
                )
              : const BoxDecoration(),
          child: widget.child,
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final TFSemanticColors colors;
  final TFTypography typography;
  final bool compact;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.colors,
    required this.typography,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = colors.primary;
    final inactiveIconColor = colors.textMuted;
    final inactiveLabelColor = compact ? colors.textSecondary : colors.textMuted;
    final labelStyle = typography.labelSmall.copyWith(
      color: isSelected ? activeColor : inactiveLabelColor,
      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
      fontSize: 11,
    );

    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? activeColor : inactiveIconColor,
              size: 22,
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: labelStyle,
              ),
            ),
          ],
        ),
      ),
    );

    if (compact) {
      return Semantics(
        container: true,
        button: true,
        selected: isSelected,
        child: button,
      );
    }

    return button;
  }
}
