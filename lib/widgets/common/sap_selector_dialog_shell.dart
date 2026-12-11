import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';

/// Shell visual compartilhado leve para os seletores de entidades do TaskFlow
/// (`TaskSelectionDialog`, `NotaSAPSelectionDialog`, `OrdemSelectionDialog`,
/// `SISelectionDialog`, `ATSelectionDialog` e `TagSelectorDialog`).
///
/// Responsabilidade estritamente visual (TFDS + Dark Mode + AXIA + identidade
/// navy corporativa). Não acopla modelos, filtros, paginação ou regras de
/// negócio específicas de cada entidade.
class EntitySelectorDialogShell extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? headerExtra;
  final Widget? searchAndFilters;
  final Widget body;
  final Widget? footer;
  final double? maxWidth;
  final double? maxHeight;
  final bool useExpandedBody;

  const EntitySelectorDialogShell({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.search,
    this.headerExtra,
    this.searchAndFilters,
    required this.body,
    this.footer,
    this.maxWidth,
    this.maxHeight,
    this.useExpandedBody = true,
  });

  /// Resolve [TFSemanticColors] com fallback seguro para contextos sem extension.
  static TFSemanticColors resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  /// Cor do cabeçalho navy corporativo (respeitando identidade AXIA).
  static Color headerNavyColor(BuildContext context) {
    final isAxia =
        Theme.of(context).colorScheme.primary.toARGB32() ==
        TFPrimitiveColors.axiaBlue.toARGB32();
    return isAxia ? TFPrimitiveColors.axiaNavy : TFPrimitiveColors.navy800;
  }

  /// Decoração padronizada para campos de busca dentro dos seletores.
  static InputDecoration searchDecoration(
    BuildContext context, {
    required String hintText,
    Widget? suffixIcon,
  }) {
    final colors = resolveColors(context);
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: colors.textMuted, fontSize: 13.5),
      prefixIcon: Icon(Icons.search, color: colors.textSecondary, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
      ),
    );
  }

  /// Decoração padronizada para seletores/botões de filtro na barra de filtros.
  static BoxDecoration filterBoxDecoration(
    BuildContext context, {
    bool isActive = false,
  }) {
    final colors = resolveColors(context);
    return BoxDecoration(
      color: isActive ? colors.selected : colors.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: isActive ? colors.primary : colors.borderDefault,
        width: isActive ? 1.4 : 1.0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveColors(context);
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 600;
    final headerBg = headerNavyColor(context);

    final resolvedWidth = maxWidth ?? (isMobile ? size.width * 0.96 : 1120.0);
    final resolvedHeight =
        maxHeight ?? (isMobile ? size.height * 0.92 : size.height * 0.88);

    return Dialog(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 8 : 24,
        vertical: isMobile ? 12 : 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: resolvedWidth,
          maxHeight: resolvedHeight,
        ),
        child: Column(
          mainAxisSize: useExpandedBody ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho navy corporativo
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 14 : 20,
                vertical: isMobile ? 12 : 14,
              ),
              decoration: BoxDecoration(
                color: headerBg,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: isMobile ? 15 : 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (headerExtra != null) ...[
                    const SizedBox(width: 8),
                    headerExtra!,
                  ],
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Barra de busca e filtros (opcional)
            if (searchAndFilters != null)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  border: Border(
                    bottom: BorderSide(color: colors.borderSubtle),
                  ),
                ),
                child: searchAndFilters!,
              ),

            // Conteúdo principal
            if (useExpandedBody)
              Expanded(child: body)
            else
              Flexible(child: body),

            // Rodapé (opcional)
            if (footer != null)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  border: Border(
                    top: BorderSide(color: colors.borderSubtle),
                  ),
                ),
                child: footer!,
              ),
          ],
        ),
      ),
    );
  }
}
