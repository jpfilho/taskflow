import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/comunidade.dart';
import '../services/theme_service.dart';

class ChatComunidadesList extends StatelessWidget {
  final List<Comunidade> comunidades;
  final Map<String, int> unreadPerCommunity;
  final Function(String?) onComunidadeSelected;
  final VoidCallback onRefresh;
  final VoidCallback? onMenuPressed;

  const ChatComunidadesList({
    super.key,
    required this.comunidades,
    this.unreadPerCommunity = const {},
    required this.onComunidadeSelected,
    required this.onRefresh,
    this.onMenuPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (ThemeService.getCurrentTheme() != AppTheme.light) {
      return _buildLegacyScaffold(context);
    }
    return _buildLightScaffold(context);
  }

  Widget _buildLightScaffold(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final headerColor =
        Theme.of(context).appBarTheme.backgroundColor ??
        TFPrimitiveColors.navy800;
    final headerButtonStyle = _headerIconButtonStyle(colors, radius, borders);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: headerColor,
        foregroundColor: colors.textInverse,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'Comunidades',
            maxLines: 1,
            softWrap: false,
            style: typography.sectionTitle.copyWith(
              color: colors.textInverse,
              fontSize: 18,
            ),
          ),
        ),
        leading: onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                tooltip: 'Abrir menu',
                onPressed: onMenuPressed,
                style: headerButtonStyle,
              )
            : null,
        actions: [
          Padding(
            padding: EdgeInsets.only(right: spacing.xs),
            child: IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Atualizar comunidades',
              onPressed: onRefresh,
              style: headerButtonStyle,
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (comunidades.isEmpty) {
            return const TFEmptyState(
              icon: Icons.groups_outlined,
              title: 'Nenhuma comunidade encontrada',
              description:
                  'Quando houver comunidades disponíveis, elas aparecerão aqui.',
              fullPage: true,
            );
          }

          final isCompactWidth = constraints.maxWidth < TFBreakpoints.xs;
          final isWideDesktop = constraints.maxWidth >= TFBreakpoints.md;
          final effectiveTextScale =
              MediaQuery.textScalerOf(context).scale(14) / 14;
          final stackUnreadBadge = isCompactWidth && effectiveTextScale >= 1.3;

          return ListView.separated(
            padding: EdgeInsets.symmetric(
              horizontal: isCompactWidth ? spacing.md : spacing.lg,
              vertical: isCompactWidth ? spacing.md : spacing.lg,
            ),
            itemCount: comunidades.length,
            separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
            itemBuilder: (context, index) {
              final comunidade = comunidades[index];
              final unread = unreadPerCommunity[comunidade.id] ?? 0;
              final itemId = comunidade.id ?? 'index_$index';
              final tile = _LightComunidadeTile(
                key: ValueKey<String>('chat_comunidade_item_$itemId'),
                badgeKey: ValueKey<String>('chat_comunidade_badge_$itemId'),
                comunidade: comunidade,
                unread: unread,
                stackUnreadBadge: stackUnreadBadge,
                onTap: () => onComunidadeSelected(comunidade.id),
              );

              if (isWideDesktop) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 880),
                    child: SizedBox(width: double.infinity, child: tile),
                  ),
                );
              }
              return tile;
            },
          );
        },
      ),
    );
  }

  ButtonStyle _headerIconButtonStyle(
    TFSemanticColors colors,
    TFRadius radius,
    TFBorders borders,
  ) {
    return ButtonStyle(
      foregroundColor: WidgetStatePropertyAll<Color>(colors.textInverse),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(44, 44)),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: radius.borderSm),
      ),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused)) {
          return colors.textInverse.withValues(alpha: 0.22);
        }
        if (states.contains(WidgetState.pressed)) {
          return colors.textInverse.withValues(alpha: 0.20);
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.textInverse.withValues(alpha: 0.12);
        }
        return null;
      }),
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: colors.textInverse,
            width: borders.widthFocus,
          );
        }
        return BorderSide.none;
      }),
    );
  }

  Widget _buildLegacyScaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comunidades'),
        backgroundColor: const Color(0xFF075E54), // Cor verde do WhatsApp
        foregroundColor: Colors.white,
        leading: onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: onMenuPressed,
              )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: onRefresh,
          ),
        ],
      ),
      body: comunidades.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.groups,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nenhuma comunidade encontrada',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: comunidades.length,
              itemBuilder: (context, index) {
                final comunidade = comunidades[index];
                final unread = unreadPerCommunity[comunidade.id] ?? 0;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF075E54),
                    child: Text(
                      comunidade.divisaoNome.isNotEmpty
                          ? comunidade.divisaoNome[0].toUpperCase()
                          : 'C',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    '${comunidade.divisaoNome} - ${comunidade.segmentoNome}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: comunidade.descricao != null
                      ? Text(comunidade.descricao!)
                      : Text(
                          '${comunidade.divisaoNome} • ${comunidade.segmentoNome}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (unread > 0)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : unread.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => onComunidadeSelected(comunidade.id),
                );
              },
            ),
    );
  }
}

class _LightComunidadeTile extends StatefulWidget {
  final Key badgeKey;
  final Comunidade comunidade;
  final int unread;
  final bool stackUnreadBadge;
  final VoidCallback onTap;

  const _LightComunidadeTile({
    super.key,
    required this.badgeKey,
    required this.comunidade,
    required this.unread,
    required this.stackUnreadBadge,
    required this.onTap,
  });

  @override
  State<_LightComunidadeTile> createState() => _LightComunidadeTileState();
}

class _LightComunidadeTileState extends State<_LightComunidadeTile> {
  bool _isFocused = false;
  bool _isHovered = false;

  String get _title =>
      '${widget.comunidade.divisaoNome} - ${widget.comunidade.segmentoNome}';

  String get _description {
    final desc = widget.comunidade.descricao?.trim();
    if (desc != null && desc.isNotEmpty) {
      return desc;
    }
    return '${widget.comunidade.divisaoNome} • ${widget.comunidade.segmentoNome}';
  }

  String get _initial => widget.comunidade.divisaoNome.isNotEmpty
      ? widget.comunidade.divisaoNome[0].toUpperCase()
      : 'C';

  static String _unreadSemanticsLabel(int unread) {
    if (unread == 1) {
      return '1 mensagem não lida';
    }
    if (unread > 99) {
      return 'Mais de 99 mensagens não lidas';
    }
    return '$unread mensagens não lidas';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;

    final borderColor = _isFocused
        ? colors.borderFocus
        : (_isHovered ? colors.borderStrong : colors.borderSubtle);
    final borderWidth = _isFocused ? borders.widthFocus : borders.widthSubtle;

    final Widget? unreadBadge = widget.unread > 0
        ? Semantics(
            label: _unreadSemanticsLabel(widget.unread),
            excludeSemantics: true,
            child: Container(
              key: widget.badgeKey,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xxs + 1,
              ),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: radius.borderFull,
              ),
              child: Text(
                widget.unread > 99 ? '99+' : widget.unread.toString(),
                textAlign: TextAlign.center,
                style: typography.labelMedium.copyWith(
                  color: colors.primaryForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        : null;

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: radius.borderMd,
            boxShadow: _isFocused
                ? [
                    BoxShadow(
                      color: colors.focus,
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius.borderMd,
              side: BorderSide(
                color: borderColor,
                width: borderWidth,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: radius.borderMd,
              hoverColor: colors.hover,
              focusColor: colors.focus,
              splashColor: colors.selected,
              highlightColor: colors.selected,
              onFocusChange: (focused) {
                if (_isFocused != focused) {
                  setState(() => _isFocused = focused);
                }
              },
              onHover: (hovered) {
                if (_isHovered != hovered) {
                  setState(() => _isHovered = hovered);
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.md,
                    vertical: spacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: TFPrimitiveColors.navy800,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _initial,
                              style: typography.sectionTitle.copyWith(
                                color: colors.textInverse,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _title,
                              style: typography.cardTitle.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                            SizedBox(height: spacing.xs),
                            Text(
                              _description,
                              style: typography.bodyMedium.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            if (unreadBadge != null &&
                                widget.stackUnreadBadge) ...[
                              SizedBox(height: spacing.sm),
                              unreadBadge,
                            ],
                          ],
                        ),
                      ),
                      if (unreadBadge != null && !widget.stackUnreadBadge) ...[
                        SizedBox(width: spacing.sm),
                        unreadBadge,
                      ],
                      SizedBox(width: spacing.xs),
                      ExcludeSemantics(
                        child: Icon(
                          TFIcons.chevronRight,
                          size: 20,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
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
