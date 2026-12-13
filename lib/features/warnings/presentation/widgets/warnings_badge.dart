import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/models/task_warning.dart';
import 'warning_severity_theme.dart';

/// Badge que agrega quantidade de alertas; cor pela maior severidade; clique abre painel.
/// Tooltip omitido na tabela para evitar assertion no MouseTracker (muitos tooltips em lista).
class WarningsBadge extends StatelessWidget {
  final List<TaskWarning> warnings;
  final VoidCallback onTap;
  final bool isMobile;
  final Color? rowBackgroundColor;
  final bool enableTooltip;
  final bool useThemeColors;

  const WarningsBadge({
    super.key,
    required this.warnings,
    required this.onTap,
    this.isMobile = false,
    this.rowBackgroundColor,
    this.enableTooltip = false,
    this.useThemeColors = false,
  });

  TFSemanticColors _resolveSemanticColors(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<TaskFlowThemeExtension>()?.colors ??
        (theme.brightness == Brightness.dark
            ? TFSemanticColors.dark()
            : TFSemanticColors.light());
  }

  bool _isDarkSurface(BuildContext context, TFSemanticColors colors) {
    if (rowBackgroundColor != null) {
      final blended = Color.alphaBlend(rowBackgroundColor!, colors.surface);
      return ThemeData.estimateBrightnessForColor(blended) == Brightness.dark;
    }
    return Theme.of(context).brightness == Brightness.dark ||
        ThemeData.estimateBrightnessForColor(colors.surface) == Brightness.dark;
  }

  Color _resolveThemeSeverityColor(
    String severity,
    TFSemanticColors colors, {
    required bool isDarkSurface,
    required bool isDarkTheme,
  }) {
    switch (severity.toUpperCase()) {
      case 'HIGH':
        return isDarkSurface
            ? (isDarkTheme ? colors.danger : TFPrimitiveColors.red500)
            : (isDarkTheme ? TFPrimitiveColors.red600 : colors.danger);
      case 'MEDIUM':
        return isDarkSurface ? Colors.orange.shade500 : Colors.orange.shade900;
      case 'LOW':
        return isDarkSurface
            ? (isDarkTheme ? colors.warning : TFPrimitiveColors.amber400)
            : TFPrimitiveColors.amber700;
      default:
        return isDarkSurface
            ? (isDarkTheme ? colors.textSecondary : TFPrimitiveColors.slate300)
            : (isDarkTheme ? TFPrimitiveColors.slate600 : colors.textSecondary);
    }
  }

  Color _resolveThemeCountTextColor(
    TFSemanticColors colors, {
    required bool isDarkSurface,
    required bool isDarkTheme,
  }) {
    return isDarkSurface == isDarkTheme
        ? colors.textPrimary
        : colors.textInverse;
  }

  Color _resolveThemeEmptyIconColor(
    TFSemanticColors colors, {
    required bool isDarkSurface,
    required bool isDarkTheme,
  }) {
    if (isDarkSurface) {
      return isDarkTheme ? colors.textMuted : TFPrimitiveColors.slate400;
    }
    return isDarkTheme ? TFPrimitiveColors.slate600 : colors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    final cellWidth = isMobile ? 45.0 : 50.0;
    final tfColors = useThemeColors ? _resolveSemanticColors(context) : null;

    if (warnings.isEmpty) {
      final Color emptyIconColor;
      if (useThemeColors) {
        final colors = tfColors!;
        final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
        final isDarkSurface = _isDarkSurface(context, colors);
        emptyIconColor = _resolveThemeEmptyIconColor(
          colors,
          isDarkSurface: isDarkSurface,
          isDarkTheme: isDarkTheme,
        );
      } else {
        emptyIconColor = Colors.grey.shade400;
      }
      return SizedBox(
        width: cellWidth,
        child: Center(
          child: Icon(
            Icons.check_circle_outline,
            size: isMobile ? 12 : 14,
            color: emptyIconColor,
          ),
        ),
      );
    }

    final count = warnings.length;
    final maxSev = WarningSeverityTheme.maxSeverity(warnings);

    final Color iconColor;
    final Color textColor;
    final Color borderColor;

    if (useThemeColors) {
      final colors = tfColors!;
      final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
      final isDarkSurface = _isDarkSurface(context, colors);
      iconColor = _resolveThemeSeverityColor(
        maxSev,
        colors,
        isDarkSurface: isDarkSurface,
        isDarkTheme: isDarkTheme,
      );
      textColor = _resolveThemeCountTextColor(
        colors,
        isDarkSurface: isDarkSurface,
        isDarkTheme: isDarkTheme,
      );
      borderColor = colors.borderDefault;
    } else {
      final legacyColor = WarningSeverityTheme.colorForSeverity(maxSev);
      iconColor = legacyColor;
      textColor = rowBackgroundColor != null && rowBackgroundColor != Colors.white
          ? Colors.grey.shade800
          : legacyColor;
      borderColor = Colors.grey.shade300;
    }

    final content = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: cellWidth,
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 3 : 6, vertical: isMobile ? 4 : 8),
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: borderColor, width: 0.5),
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.warning_amber_rounded, size: isMobile ? 14 : 16, color: iconColor),
              SizedBox(width: isMobile ? 2 : 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: isMobile ? 10 : 11,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (enableTooltip) {
      final tooltipMessage = warnings.map((w) => '${w.warningCode}: ${w.message}').join('\n');
      return Tooltip(
        message: tooltipMessage,
        preferBelow: false,
        waitDuration: const Duration(milliseconds: 500),
        child: SizedBox(width: cellWidth, height: double.infinity, child: content),
      );
    }
    return SizedBox(width: cellWidth, height: double.infinity, child: content);
  }
}
