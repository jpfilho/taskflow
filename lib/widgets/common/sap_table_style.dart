import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';
import '../../providers/theme_provider.dart';
import '../../services/theme_service.dart';
import 'activity_table_style.dart';

/// Padrões visuais compartilhados entre Notas SAP e Ordens SAP,
/// reutilizando diretamente os tokens do TFDS e os padrões aprovados de Atividades
/// (GANTT-H06, ADD-02B2, ADD-03, ADD-08C) sem acoplamento de regra de negócio.
class SapTableStyle {
  SapTableStyle._();

  static const double headingRowHeight = 38.0;
  static const double columnSpacing = 16.0;
  static const double horizontalMargin = 12.0;
  static const double dividerThickness = 1.2;

  /// Altura mínima das linhas respeitando a densidade escolhida pelo usuário no TFDS.
  static double dataRowMinHeight(BuildContext context) {
    switch (context.tfDensity.mode) {
      case TFDensityMode.dense:
        return 34.0;
      case TFDensityMode.compact:
        return 38.0;
      case TFDensityMode.comfortable:
        return 40.0;
    }
  }

  /// Altura máxima das linhas respeitando a densidade escolhida pelo usuário no TFDS.
  static double dataRowMaxHeight(BuildContext context) {
    switch (context.tfDensity.mode) {
      case TFDensityMode.dense:
        return 44.0;
      case TFDensityMode.compact:
        return 48.0;
      case TFDensityMode.comfortable:
        return 52.0;
    }
  }

  /// Cor navy corporativa harmonizada com HeaderBar e cabeçalho de Atividades.
  static Color headerNavy(BuildContext context) =>
      ThemeService.getBarBackgroundColorSync(ThemeProvider().currentTheme);

  /// Cor de destaque para controles primários da toolbar (navy no Claro/AXIA, primary no Escuro).
  static Color toolbarAccent(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? context.tfColors.primary : headerNavy(context);
  }

  /// Cor de links e ícones interativos com contraste WCAG AA reforçado no Tema Escuro.
  static Color linkColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF60A5FA) : context.tfColors.primary;
  }

  /// Borda habilitada de alto contraste (padrão ADD-02B2).
  static Color enabledBorderColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? context.tfColors.borderDefault : const Color(0xFFCBD5E1);
  }

  /// Divisória horizontal efetiva entre linhas (padrão GANTT-H06), aplicada via TableBorder
  /// para evitar que o dividerTheme do Material 3 suavize a linha.
  static TableBorder tableBorder(BuildContext context) {
    final side = ActivityTableStyle.taskRowHorizontalBorder(context);
    return TableBorder(
      horizontalInside: side,
      bottom: side,
    );
  }

  /// Estilo tipográfico do cabeçalho da tabela sobre fundo navy.
  static TextStyle headerTextStyle(BuildContext context) {
    return context.tfTypography.labelMedium.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2,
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

  /// Estilo padronizado para SegmentedButton de filtros rápidos (Grupo 1).
  static ButtonStyle quickFilterSegmentedStyle(BuildContext context) {
    final colors = context.tfColors;
    final accent = toolbarAccent(context);
    return SegmentedButton.styleFrom(
      visualDensity: const VisualDensity(horizontal: -3, vertical: -2),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    );
  }

  /// Estilo padronizado para SegmentedButton de modo de visualização (Grupo 2).
  static ButtonStyle viewModeSegmentedStyle(BuildContext context) {
    final colors = context.tfColors;
    final accent = toolbarAccent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SegmentedButton.styleFrom(
      visualDensity: const VisualDensity(horizontal: -3, vertical: -2),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: colors.surface,
      selectedBackgroundColor: accent.withValues(alpha: isDark ? 0.24 : 0.12),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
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
        color: isActive ? (isDark ? const Color(0xFF93C5FD) : accent) : colors.textSecondary,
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
          ? accent.withValues(alpha: isDark ? 0.16 : 0.06)
          : colors.surface,
      suffixIcon: Icon(
        Icons.keyboard_arrow_down_rounded,
        size: 18,
        color: isActive ? (isDark ? const Color(0xFF93C5FD) : accent) : colors.textPrimary,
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
        return accent.withValues(alpha: isDark ? 0.26 : 0.13);
      }
      if (states.contains(WidgetState.hovered)) {
        return accent.withValues(alpha: isDark ? 0.15 : 0.07);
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

  /// Envolve a DataTable aplicando cabeçalho navy, divisórias GANTT-H06 e densidade do TFDS.
  static Widget wrapDataTable(BuildContext context, {required Widget child}) {
    final baseTheme = Theme.of(context);
    final rowBorderColor = ActivityTableStyle.taskRowHorizontalBorder(context).color;
    return Theme(
      data: baseTheme.copyWith(
        dividerColor: rowBorderColor,
        dividerTheme: baseTheme.dividerTheme.copyWith(
          color: rowBorderColor,
          thickness: dividerThickness,
        ),
        dataTableTheme: baseTheme.dataTableTheme.copyWith(
          headingRowColor: WidgetStateProperty.all(headerNavy(context)),
          headingRowHeight: headingRowHeight,
          dataRowMinHeight: dataRowMinHeight(context),
          dataRowMaxHeight: dataRowMaxHeight(context),
          columnSpacing: columnSpacing,
          horizontalMargin: horizontalMargin,
          dividerThickness: dividerThickness,
          headingTextStyle: headerTextStyle(context),
        ),
      ),
      child: child,
    );
  }

  /// Barra de contexto unificada (ADD-03) com contagem e paginação rápida à direita.
  static Widget contextBar(
    BuildContext context, {
    required String entityLabel,
    required int totalCount,
    required int pageCount,
    required int currentPage,
    required int totalPages,
    VoidCallback? onPreviousPage,
    VoidCallback? onNextPage,
    List<Widget> extraLeading = const [],
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = toolbarAccent(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: enabledBorderColor(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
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
          if (onPreviousPage != null || onNextPage != null) ...[
            IconButton(
              tooltip: 'Página anterior',
              onPressed: onPreviousPage,
              icon: Icon(
                Icons.chevron_left,
                size: 18,
                color: onPreviousPage != null ? colors.textPrimary : colors.textDisabled,
              ),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            ),
          ],
          Text(
            'Página $currentPage de $totalPages',
            style: typography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          if (onPreviousPage != null || onNextPage != null) ...[
            IconButton(
              tooltip: 'Próxima página',
              onPressed: onNextPage,
              icon: Icon(
                Icons.chevron_right,
                size: 18,
                color: onNextPage != null ? colors.textPrimary : colors.textDisabled,
              ),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            ),
          ],
        ],
      ),
    );
  }

  /// Barra de paginação inferior compacta (36px) preservando a navegação conhecida no rodapé.
  static Widget compactPaginationBar(
    BuildContext context, {
    required int currentPage,
    required int totalPages,
    required VoidCallback? onPrevious,
    required VoidCallback? onNext,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: enabledBorderColor(context)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Página anterior',
            onPressed: onPrevious,
            icon: Icon(
              Icons.chevron_left,
              size: 18,
              color: onPrevious != null ? colors.textPrimary : colors.textDisabled,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          const SizedBox(width: 6),
          Text(
            'Página $currentPage de $totalPages',
            style: typography.labelMedium.copyWith(
              fontSize: 12,
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Próxima página',
            onPressed: onNext,
            icon: Icon(
              Icons.chevron_right,
              size: 18,
              color: onNext != null ? colors.textPrimary : colors.textDisabled,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }
}
