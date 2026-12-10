import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';
import '../../providers/theme_provider.dart';
import '../../services/theme_service.dart';
import 'activity_table_style.dart';

/// Padrões visuais compartilhados entre Notas SAP e Ordens SAP,
/// alinhados diretamente à evolução visual aprovada de Atividades (GANTT-H06, ADD-02B2, ADD-03, ADD-08C).
class SapTableStyle {
  SapTableStyle._();

  static const double headingRowHeight = 40.0;
  static const double dataRowMinHeight = 42.0;
  static const double dataRowMaxHeight = 56.0;
  static const double columnSpacing = 18.0;
  static const double horizontalMargin = 14.0;
  static const double dividerThickness = 1.2;

  /// Cor navy corporativa harmonizada com HeaderBar e cabeçalho de Atividades.
  static Color headerNavy(BuildContext context) =>
      ThemeService.getBarBackgroundColorSync(ThemeProvider().currentTheme);

  /// Cor de destaque para controles primários da toolbar (navy no Claro/AXIA, primary no Escuro).
  static Color toolbarAccent(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? context.tfColors.primary : headerNavy(context);
  }

  /// Borda habilitada de alto contraste (padrão ADD-02B2).
  static Color enabledBorderColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? context.tfColors.borderDefault : const Color(0xFFCBD5E1);
  }

  /// Cor das divisórias horizontais entre linhas (padrão GANTT-H06).
  static Color rowDividerColor(BuildContext context) =>
      ActivityTableStyle.taskRowHorizontalBorder(context).color;

  /// Estilo tipográfico do cabeçalho da tabela sobre fundo navy.
  static TextStyle headerTextStyle(BuildContext context) {
    return context.tfTypography.labelMedium.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.25,
      color: Colors.white,
    );
  }

  /// Tema do Checkbox dentro do cabeçalho navy.
  static CheckboxThemeData headerCheckboxTheme() {
    return CheckboxThemeData(
      side: const BorderSide(color: Colors.white70, width: 1.5),
      checkColor: WidgetStateProperty.all(const Color(0xFF1E3A5F)),
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return Colors.transparent;
      }),
    );
  }

  /// Estilo padronizado para SegmentedButton de filtros rápidos (Todas/Abertas/Concluídas).
  static ButtonStyle quickFilterSegmentedStyle(BuildContext context) {
    final colors = context.tfColors;
    final accent = toolbarAccent(context);
    return SegmentedButton.styleFrom(
      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
      backgroundColor: colors.surfaceSecondary,
      selectedBackgroundColor: accent,
      selectedForegroundColor: Colors.white,
      foregroundColor: colors.textPrimary,
      textStyle: context.tfTypography.labelMedium.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: enabledBorderColor(context), width: 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }

  /// Estilo padronizado para SegmentedButton de modo de visualização (Tabela/Cards/etc.).
  static ButtonStyle viewModeSegmentedStyle(BuildContext context) {
    final colors = context.tfColors;
    final accent = toolbarAccent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SegmentedButton.styleFrom(
      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
      backgroundColor: colors.surface,
      selectedBackgroundColor: accent.withValues(alpha: isDark ? 0.22 : 0.12),
      selectedForegroundColor: isDark ? Colors.white : accent,
      foregroundColor: colors.textSecondary,
      textStyle: context.tfTypography.labelMedium.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: enabledBorderColor(context), width: 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }

  /// Decoração compacta de alto contraste para campos de filtro (padrão ADD-02B2).
  static InputDecoration filterFieldDecoration(
    BuildContext context, {
    required String label,
    required bool isActive,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = toolbarAccent(context);
    final borderColor = isActive ? accent : enabledBorderColor(context);

    return InputDecoration(
      labelText: label,
      isDense: true,
      labelStyle: typography.labelMedium.copyWith(
        fontSize: 11.5,
        fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
        color: isActive ? (isDark ? colors.primary : accent) : colors.textSecondary,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: borderColor, width: isActive ? 1.4 : 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: borderColor, width: isActive ? 1.4 : 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      filled: true,
      fillColor: isActive
          ? accent.withValues(alpha: isDark ? 0.14 : 0.06)
          : colors.surface,
      suffixIcon: Icon(
        Icons.keyboard_arrow_down_rounded,
        size: 18,
        color: isActive ? (isDark ? colors.primary : accent) : colors.textPrimary,
      ),
      suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );
  }

  /// Cor dinâmica da linha com hover claro, seleção e fundo semântico suave (ADD-06 + ADD-08C).
  static WidgetStateProperty<Color?> rowColor(
    BuildContext context, {
    required bool isSelected,
    required bool isProgramada,
    Color? statusColor,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = toolbarAccent(context);
    return WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.selected) || isSelected) {
        return accent.withValues(alpha: isDark ? 0.24 : 0.12);
      }
      if (states.contains(WidgetState.hovered)) {
        return accent.withValues(alpha: isDark ? 0.14 : 0.06);
      }
      if (isProgramada && statusColor != null) {
        return statusColor.withValues(alpha: isDark ? 0.14 : 0.08);
      }
      if (isProgramada) {
        return colors.primary.withValues(alpha: isDark ? 0.10 : 0.05);
      }
      return null;
    });
  }

  /// Envolve a DataTable para aplicar divisórias GANTT-H06 e ícones de ordenação brancos no cabeçalho navy.
  static Widget wrapDataTable(BuildContext context, {required Widget child}) {
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        dividerColor: rowDividerColor(context),
        dataTableTheme: baseTheme.dataTableTheme.copyWith(
          headingRowColor: WidgetStateProperty.all(headerNavy(context)),
          headingRowHeight: headingRowHeight,
          dataRowMinHeight: dataRowMinHeight,
          dataRowMaxHeight: dataRowMaxHeight,
          columnSpacing: columnSpacing,
          horizontalMargin: horizontalMargin,
          dividerThickness: dividerThickness,
          headingTextStyle: headerTextStyle(context),
        ),
      ),
      child: child,
    );
  }

  /// Barra de contexto unificada (ADD-03) com pill de contagem e paginação à direita.
  static Widget contextBar(
    BuildContext context, {
    required String entityLabel,
    required int totalCount,
    required int pageCount,
    required int currentPage,
    required int totalPages,
    List<Widget> extraLeading = const [],
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = toolbarAccent(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: enabledBorderColor(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
              borderRadius: BorderRadius.circular(TFRadius.r8),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.45 : 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$totalCount $entityLabel',
                  style: typography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : accent,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '• $pageCount nesta página',
                  style: typography.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ...extraLeading,
          const Spacer(),
          Text(
            'Página $currentPage de $totalPages',
            style: typography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
