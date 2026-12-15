import 'dart:async';

import 'package:flutter/material.dart';

import '../../design_system/taskflow_design_system.dart';
import '../../providers/theme_provider.dart';
import '../../services/theme_service.dart';

/// Padrões visuais consolidados da tabela de Atividades (e reutilizáveis em
/// tabelas operacionais do TaskFlow).
///
/// Consolidação definitiva aprovada:
/// - Cabeçalho navy harmonizado com HeaderBar/Sidebar nos 3 temas (EXP-02)
/// - Títulos completos sem truncamento e sem perda de área útil (EXP-01)
/// - Tipografia de alta legibilidade sem truncamento extra (EXP-03 + ADD-04)
/// - Ícones de recursos inativos ajustados por tema (EXP-05)
/// - Fundos semânticos suaves + indicador lateral discreto de 3px (ADD-08C)
/// - Linhas horizontais reforçadas contínuas Tabela → Gantt (GANTT-H06)
/// - Divisórias de agrupamento navy 2px contínuas (ADD-09)
class ActivityTableStyle {
  ActivityTableStyle._();

  // ---------------------------------------------------------------------------
  // Cabeçalho das colunas (harmonizado com HeaderBar/Sidebar)
  // ---------------------------------------------------------------------------

  static final ValueNotifier<Color?> _barColor = ValueNotifier<Color?>(null);
  static StreamSubscription<String>? _barColorSub;

  static Future<void> _loadBarColor() async {
    final theme = ThemeProvider().currentTheme;
    _barColor.value =
        await ThemeService.getBarBackgroundColor(theme, barType: 'appbar');
  }

  static void _ensureBarColor() {
    if (_barColorSub != null) return;
    _barColorSub = ColorThemeNotifier()
        .colorChangeStream
        .where((barType) => barType == 'appbar')
        .listen((_) => _loadBarColor());
    _loadBarColor();
  }

  /// Container sólido do cabeçalho de colunas usando a cor efetiva do HeaderBar
  /// (tema ativo + eventual cor personalizada), sem gradiente e sem sombra.
  static Widget columnHeaderContainer({
    required double height,
    required Widget child,
  }) {
    _ensureBarColor();
    return ValueListenableBuilder<Color?>(
      valueListenable: _barColor,
      builder: (context, color, _) => Container(
        height: height,
        color: color ??
            ThemeService.getBarBackgroundColorSync(ThemeProvider().currentTheme),
        child: child,
      ),
    );
  }

  static EdgeInsets headerCellPadding(bool isMobile) => EdgeInsets.symmetric(
        horizontal: isMobile ? 3 : 3,
        vertical: 4,
      );

  /// Título de coluna completo sem truncamento e sem perda de área útil.
  static Widget headerLabel(String text, bool isMobile) {
    final label = Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: isMobile ? TextOverflow.ellipsis : TextOverflow.visible,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: isMobile ? 9 : 10.5,
        color: Colors.white,
        letterSpacing: isMobile ? 0.5 : 0.2,
      ),
    );
    if (isMobile) return label;
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: label,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tipografia e contraste de células (Claro, Escuro e AXIA)
  // ---------------------------------------------------------------------------

  static TextStyle taskTitleStyle(
    BuildContext context, {
    required bool isMobile,
    required String status,
  }) {
    final isActive = status == 'PROG' || status == 'ANDA';
    return TextStyle(
      fontSize: isMobile ? 10 : 12.0,
      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
      color: context.tfColors.textPrimary,
      height: 1.18,
    );
  }

  static const TextOverflow taskTitleOverflow = TextOverflow.fade;

  static Color primaryCellColor(BuildContext context) =>
      context.tfColors.textPrimary;

  static Color secondaryMetaColor(BuildContext context) =>
      context.tfColors.textSecondary;

  // ---------------------------------------------------------------------------
  // Cores semânticas suaves das linhas + indicador lateral discreto (ADD-08C)
  // ---------------------------------------------------------------------------

  static Color statusRowBackground(
    BuildContext context, {
    required String status,
    required Color statusColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (status == 'PROG') {
      return isDark ? context.tfColors.surface : Colors.white;
    }
    final isConc = status.toUpperCase().trim() == 'CONC';
    if (isDark) {
      final a = isConc ? 0.11 : 0.16;
      return Color.alphaBlend(
        statusColor.withValues(alpha: a),
        context.tfColors.surface,
      );
    }
    final a = isConc ? 0.06 : 0.10;
    return Color.alphaBlend(statusColor.withValues(alpha: a), Colors.white);
  }

  /// Barra lateral discreta (3px) na cor semântica do status.
  static BorderSide statusAccentLeftBorder(Color statusColor) =>
      BorderSide(color: statusColor.withValues(alpha: 0.78), width: 3);

  // ---------------------------------------------------------------------------
  // Linhas horizontais reforçadas (GANTT-H06) e divisórias de agrupamento
  // ---------------------------------------------------------------------------

  /// Linha horizontal comum entre atividades — claramente perceptível em todos
  /// os dias (úteis, fins de semana, feriados e trechos vazios) e nos 3 temas.
  static BorderSide taskRowHorizontalBorder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BorderSide(
      color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
      width: 1.2,
    );
  }

  /// Divisória de agrupamento (2px navy moderado), contínua Tabela → Gantt.
  static Widget groupDivider(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark
        ? const Color(0xFF64748B)
        : const Color(0xFF1E3A5F).withValues(alpha: 0.36);
    return Container(height: 2.0, width: double.infinity, color: color);
  }

  // ---------------------------------------------------------------------------
  // Ícones de recursos inativos (ajustado por tema)
  // ---------------------------------------------------------------------------

  static Color inactiveIconColor(BuildContext context, Color original) {
    if (Theme.of(context).brightness != Brightness.dark) return original;
    return context.tfColors.textDisabled;
  }
}
