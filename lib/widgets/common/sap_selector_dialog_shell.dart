import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';
import 'activity_table_style.dart';
import 'sap_table_style.dart';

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
  final Widget? compactFooter;
  final double? maxWidth;
  final double? maxHeight;
  final bool useExpandedBody;
  final bool constrainFiltersWhenHeightReduced;

  const EntitySelectorDialogShell({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.search,
    this.headerExtra,
    this.searchAndFilters,
    required this.body,
    this.footer,
    this.compactFooter,
    this.maxWidth,
    this.maxHeight,
    this.useExpandedBody = true,
    this.constrainFiltersWhenHeightReduced = false,
  });

  /// Resolve [TFSemanticColors] com fallback seguro para contextos sem extension.
  static TFSemanticColors resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  /// Largura equilibrada para seletores com múltiplas colunas técnicas
  /// (evita redimensionamentos abruptos durante buscas e preserva respiro).
  static double preferredWidth(BuildContext context, {bool compact = false}) {
    final w = MediaQuery.of(context).size.width;
    if (w < 600) return w * 0.96;
    if (compact) return (w * 0.72).clamp(640.0, 800.0);
    return (w * 0.88).clamp(880.0, 1280.0);
  }

  /// Altura estável para seletores (evita saltos visuais durante filtros/buscas).
  static double preferredHeight(BuildContext context, {bool compact = false}) {
    final h = MediaQuery.of(context).size.height;
    if (MediaQuery.of(context).size.width < 600) return h * 0.92;
    if (compact) return (h * 0.80).clamp(420.0, 680.0);
    return (h * 0.84).clamp(540.0, 780.0);
  }

  /// Divisória horizontal GANTT-H06 reutilizada de [SapTableStyle] / [ActivityTableStyle].
  static TableBorder tableBorder(BuildContext context) =>
      SapTableStyle.tableBorder(context);

  /// Estilo tipográfico branco sobre cabeçalho navy corporativo.
  static TextStyle tableHeaderTextStyle(BuildContext context) =>
      SapTableStyle.headerTextStyle(context);

  /// Cor dinâmica de linha selecionada e hover (padrão ADD-06 + TFDS).
  static WidgetStateProperty<Color?> rowColor(
    BuildContext context, {
    required bool isSelected,
  }) => SapTableStyle.rowColor(
    context,
    isSelected: isSelected,
    isProgramada: false,
  );

  /// Envolve a DataTable interna com cabeçalho navy corporativo, divisórias
  /// GANTT-H06, densidade TFDS e contraste WCAG AA nos 3 temas.
  static Widget wrapSelectorTable(BuildContext context, {required Widget child}) {
    final baseTheme = Theme.of(context);
    final colors = resolveColors(context);
    final rowBorderColor =
        ActivityTableStyle.taskRowHorizontalBorder(context).color;
    final headerBg = headerNavyColor(context);
    return Theme(
      data: baseTheme.copyWith(
        dividerColor: rowBorderColor,
        dividerTheme: baseTheme.dividerTheme.copyWith(
          color: rowBorderColor,
          thickness: SapTableStyle.dividerThickness,
        ),
        checkboxTheme: baseTheme.checkboxTheme.copyWith(
          side: BorderSide(color: colors.borderStrong, width: 1.5),
        ),
        dataTableTheme: baseTheme.dataTableTheme.copyWith(
          headingRowColor: WidgetStateProperty.all(headerBg),
          headingRowHeight: SapTableStyle.headingRowHeight,
          dataRowMinHeight: SapTableStyle.dataRowMinHeight(context),
          dataRowMaxHeight: SapTableStyle.dataRowMaxHeight(context),
          columnSpacing: SapTableStyle.columnSpacing,
          horizontalMargin: SapTableStyle.horizontalMargin,
          dividerThickness: SapTableStyle.dividerThickness,
          headingTextStyle: tableHeaderTextStyle(context),
          dataTextStyle: TextStyle(fontSize: 12.5, color: colors.textPrimary),
        ),
      ),
      child: child,
    );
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

    Widget buildContents({
      required bool useAdaptiveLayout,
      bool compactHeight = false,
      double? compactFooterHeight,
    }) {
      final filters = searchAndFilters == null
          ? null
          : Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 16,
                vertical: compactHeight ? 4 : 10,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: searchAndFilters!,
            );

      final effectiveFooter =
          compactHeight && compactFooter != null ? compactFooter : footer;

      return Column(
        mainAxisSize: useExpandedBody ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabeçalho navy corporativo
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 14 : 20,
              vertical: compactHeight ? 4 : (isMobile ? 12 : 14),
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
          if (filters != null)
            if (useAdaptiveLayout)
              Flexible(
                flex: compactHeight ? 1 : 2,
                child: filters,
              )
            else
              filters,

          // Conteúdo principal
          if (useExpandedBody)
            Expanded(
              flex: useAdaptiveLayout ? (compactHeight ? 1 : 3) : 1,
              child: body,
            )
          else
            Flexible(child: body),

          // Rodapé (opcional)
          if (effectiveFooter != null)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 12 : 16,
                vertical: compactHeight ? 4 : 10,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  top: BorderSide(color: colors.borderSubtle),
                ),
              ),
              child: useAdaptiveLayout
                  ? ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: compactFooterHeight ?? double.infinity,
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        child: effectiveFooter,
                      ),
                    )
                  : effectiveFooter,
            ),
        ],
      );
    }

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
        child: constrainFiltersWhenHeightReduced
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final hasBoundedHeight = constraints.hasBoundedHeight;
                  final height = constraints.maxHeight;
                  final compactHeight = hasBoundedHeight && height < 400;
                  final compactFooterHeight = compactHeight
                      ? (height * 0.26).clamp(0.0, 90.0)
                      : null;
                  return buildContents(
                    useAdaptiveLayout: hasBoundedHeight,
                    compactHeight: compactHeight,
                    compactFooterHeight: compactFooterHeight,
                  );
                },
              )
            : buildContents(useAdaptiveLayout: false),
      ),
    );
  }
}
