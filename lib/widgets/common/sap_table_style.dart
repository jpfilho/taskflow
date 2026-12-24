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

  /// Valor padrão de linhas exibidas por página em Notas SAP e Ordens SAP.
  static const int defaultRowsPerPage = 50;

  /// Única fonte de opções de linhas por página compartilhada por Notas SAP e Ordens SAP.
  static const List<int> rowsPerPageOptions = <int>[
    50,
    100,
    200,
    300,
    400,
    500,
    1000,
  ];

  /// Formata um inteiro no padrão pt-BR com separador de milhar (ex.: 1000 -> "1.000").
  static String formatPtBrInt(int value) {
    final isNegative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return isNegative ? '-${buffer.toString()}' : buffer.toString();
  }

  /// Calcula o total de páginas para [totalCount] registros com [rowsPerPage] por página.
  static int calculateTotalPages(int totalCount, int rowsPerPage) {
    if (totalCount <= 0) return 1;
    final safeRows = rowsPerPage <= 0 ? defaultRowsPerPage : rowsPerPage;
    return (totalCount / safeRows).ceil();
  }

  /// Formata o intervalo exibido em pt-BR (ex.: "1–50 de 1.051", "1.001–1.051 de 1.051").
  static String formatRangeSummary({
    required int totalCount,
    required int pageCount,
    required int currentPage,
    required int rowsPerPage,
  }) {
    final safeTotal = totalCount < 0 ? 0 : totalCount;
    if (safeTotal == 0 || pageCount <= 0) {
      return '0 de ${formatPtBrInt(safeTotal)}';
    }
    final safePage = currentPage < 1 ? 1 : currentPage;
    final safeRows = rowsPerPage <= 0 ? defaultRowsPerPage : rowsPerPage;
    final start = ((safePage - 1) * safeRows) + 1;
    final clampedStart = start.clamp(1, safeTotal);
    final end = (clampedStart + pageCount - 1).clamp(clampedStart, safeTotal);
    return '${formatPtBrInt(clampedStart)}–${formatPtBrInt(end)} de ${formatPtBrInt(safeTotal)}';
  }

  /// Seletor comum de quantidade de linhas por página (única fonte de opções).
  /// Exibe valores formatados em pt-BR (ex.: "1.000") mantendo o valor inteiro na paginação.
  static Widget rowsPerPageSelector(
    BuildContext context, {
    required int value,
    required ValueChanged<int> onChanged,
    Key? dropdownKey,
    bool showLabel = true,
    FocusNode? focusNode,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final accent = toolbarAccent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveValue =
        rowsPerPageOptions.contains(value) ? value : defaultRowsPerPage;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showLabel)
          ExcludeSemantics(
            child: Text(
              'Linhas por página',
              softWrap: true,
              style: typography.caption.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
        Tooltip(
          message: 'Linhas por página',
          excludeFromSemantics: true,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Linhas por página',
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: enabledBorderColor(context)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  key: dropdownKey,
                  value: effectiveValue,
                  focusNode: focusNode,
                  isDense: true,
                  dropdownColor: colors.surface,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  focusColor: accent.withValues(alpha: isDark ? 0.24 : 0.12),
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: colors.textPrimary,
                  ),
                  style: typography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  items: rowsPerPageOptions.map((option) {
                    return DropdownMenuItem<int>(
                      value: option,
                      child: Text(
                        formatPtBrInt(option),
                        style: typography.labelMedium.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (selected) {
                    if (selected != null && selected != effectiveValue) {
                      onChanged(selected);
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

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

  /// Formata a contagem total usando [singularEntityLabel] apenas quando o total
  /// geral for exatamente 1 e um substantivo singular explícito for informado.
  /// Preserva [entityLabel] (plural) para zero, valores maiores que 1 e chamadores
  /// legados que não informarem [singularEntityLabel].
  static String formatTotalCountLabel({
    required int totalCount,
    required String entityLabel,
    String? singularEntityLabel,
  }) {
    final safeTotalCount = totalCount < 0 ? 0 : totalCount;
    final singular = singularEntityLabel?.trim();
    final label =
        (safeTotalCount == 1 && singular != null && singular.isNotEmpty)
            ? singular
            : entityLabel;
    return '${formatPtBrInt(safeTotalCount)} $label';
  }

  /// Barra de contexto unificada (ADD-03) com contagem, intervalo exibido,
  /// seletor de linhas por página e paginação rápida à direita.
  static Widget contextBar(
    BuildContext context, {
    required String entityLabel,
    String? singularEntityLabel,
    required int totalCount,
    required int pageCount,
    required int currentPage,
    required int totalPages,
    int? rowsPerPage,
    ValueChanged<int>? onRowsPerPageChanged,
    Key? rowsPerPageKey,
    VoidCallback? onPreviousPage,
    VoidCallback? onNextPage,
    bool showPaginationControls = true,
    List<Widget> extraLeading = const [],
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = toolbarAccent(context);
    final safeTotalCount = totalCount < 0 ? 0 : totalCount;
    final safePageCount = pageCount < 0 ? 0 : pageCount;
    final safeTotalPages = rowsPerPage != null
        ? calculateTotalPages(safeTotalCount, rowsPerPage)
        : (totalPages < 1 ? 1 : totalPages);
    final safeCurrentPage = currentPage.clamp(1, safeTotalPages);
    final rangeSummary = rowsPerPage != null
        ? formatRangeSummary(
            totalCount: safeTotalCount,
            pageCount: safePageCount,
            currentPage: safeCurrentPage,
            rowsPerPage: rowsPerPage,
          )
        : null;

    final countBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.22 : 0.10),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.45 : 0.25),
        ),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            formatTotalCountLabel(
              totalCount: safeTotalCount,
              entityLabel: entityLabel,
              singularEntityLabel: singularEntityLabel,
            ),
            softWrap: true,
            style: typography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : accent,
            ),
          ),
          if (rangeSummary != null)
            Text(
              '• Exibindo $rangeSummary',
              softWrap: true,
              style: typography.caption.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          Text(
            '• ${formatPtBrInt(safePageCount)} nesta página',
            softWrap: true,
            style: typography.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );

    final paginationControls = Wrap(
      alignment: WrapAlignment.center,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: [
        if (onPreviousPage != null || onNextPage != null)
          IconButton(
            tooltip: 'Página anterior',
            onPressed: onPreviousPage,
            icon: Icon(
              Icons.chevron_left,
              size: 18,
              color: onPreviousPage != null
                  ? colors.textPrimary
                  : colors.textDisabled,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          ),
        Text(
          'Página ${formatPtBrInt(safeCurrentPage)} de ${formatPtBrInt(safeTotalPages)}',
          textAlign: TextAlign.center,
          softWrap: true,
          style: typography.labelMedium.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        if (onPreviousPage != null || onNextPage != null)
          IconButton(
            tooltip: 'Próxima página',
            onPressed: onNextPage,
            icon: Icon(
              Icons.chevron_right,
              size: 18,
              color: onNextPage != null
                  ? colors.textPrimary
                  : colors.textDisabled,
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth.isFinite && constraints.maxWidth < 420;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 8 : 14,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              bottom: BorderSide(color: enabledBorderColor(context), width: 1),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  countBadge,
                  ...extraLeading,
                ],
              ),
              if ((rowsPerPage != null && onRowsPerPageChanged != null) ||
                  showPaginationControls)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (rowsPerPage != null && onRowsPerPageChanged != null)
                      rowsPerPageSelector(
                        context,
                        value: rowsPerPage,
                        onChanged: onRowsPerPageChanged,
                        dropdownKey: rowsPerPageKey,
                      ),
                    if (showPaginationControls) paginationControls,
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  /// Barra de paginação inferior compacta (mín. 36px) preservando a navegação conhecida no rodapé.
  static Widget compactPaginationBar(
    BuildContext context, {
    required int currentPage,
    required int totalPages,
    required VoidCallback? onPrevious,
    required VoidCallback? onNext,
    int? rowsPerPage,
    ValueChanged<int>? onRowsPerPageChanged,
    Key? rowsPerPageKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final safeCurrentPage = currentPage.clamp(1, safeTotalPages);

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: enabledBorderColor(context)),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          if (rowsPerPage != null && onRowsPerPageChanged != null)
            rowsPerPageSelector(
              context,
              value: rowsPerPage,
              onChanged: onRowsPerPageChanged,
              dropdownKey: rowsPerPageKey,
            ),
          Wrap(
            alignment: WrapAlignment.center,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              IconButton(
                tooltip: 'Página anterior',
                onPressed: onPrevious,
                icon: Icon(
                  Icons.chevron_left,
                  size: 18,
                  color: onPrevious != null
                      ? colors.textPrimary
                      : colors.textDisabled,
                ),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
              Text(
                'Página ${formatPtBrInt(safeCurrentPage)} de ${formatPtBrInt(safeTotalPages)}',
                textAlign: TextAlign.center,
                softWrap: true,
                style: typography.labelMedium.copyWith(
                  fontSize: 12,
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                tooltip: 'Próxima página',
                onPressed: onNext,
                icon: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: onNext != null
                      ? colors.textPrimary
                      : colors.textDisabled,
                ),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
