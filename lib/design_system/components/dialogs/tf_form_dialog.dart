import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../foundations/tf_breakpoints.dart';
import '../../foundations/tf_colors.dart';
import '../../foundations/tf_density.dart';
import '../../foundations/tf_icons.dart';
import '../../foundations/tf_radius.dart';
import '../../theme/taskflow_theme_extension.dart';
import '../buttons/tf_button.dart';
import '../buttons/tf_icon_button.dart';

/// Diálogo de formulário oficial do TaskFlow Design System.
///
/// Padroniza todos os modais de criação e edição administrativa (`*FormDialog`).
/// Cuida de:
/// - Estrutura consistente com Header semântico e botão de fechar.
/// - Scroll vertical interno com tratamento para teclado virtual no Mobile.
/// - Rodapé com hierarquia visual estrita: secundário (Cancelar) e primário (Salvar).
/// - Feedback visual de salvamento assíncrono (`isSaving`), desativando duplo clique.
/// - Largura máxima recomendada de 540px no Desktop/Tablet e adaptativa no Mobile.
class TFFormDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback onCancel;
  final FutureOr<void> Function() onSave;
  final String cancelLabel;
  final String saveLabel;
  final bool isSaving;
  final double maxWidth;
  final GlobalKey<FormState>? formKey;

  const TFFormDialog({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    required this.onCancel,
    required this.onSave,
    this.cancelLabel = 'Cancelar',
    this.saveLabel = 'Salvar',
    this.isSaving = false,
    this.maxWidth = 540.0,
    this.formKey,
  });

  /// Método estático para exibição padronizada do formulário em diálogo modal.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = false,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isMobile = TFBreakpoints.isMobile(context);

    final dialogContent = Container(
      width: isMobile ? double.infinity : maxWidth,
      constraints: BoxConstraints(
        maxWidth: maxWidth,
        maxHeight: MediaQuery.of(context).size.height * (isMobile ? 0.92 : 0.85),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: TFRadius.borderRadiusLg,
        border: Border.all(color: colors.borderDefault),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header do Diálogo
          Container(
            padding: EdgeInsets.symmetric(horizontal: spacing.lg, vertical: spacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary.withValues(alpha: 0.4),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(TFRadius.r16)),
              border: Border(bottom: BorderSide(color: colors.borderSubtle)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        SizedBox(height: spacing.xxs),
                        Text(
                          subtitle!,
                          style: typography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                TFIconButton(
                  icon: TFIcons.close,
                  tooltip: 'Fechar',
                  variant: TFIconButtonVariant.subtle,
                  iconSize: 18,
                  onPressed: isSaving ? null : onCancel,
                ),
              ],
            ),
          ),

          // 2. Body com Scroll Interno
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(spacing.lg),
              child: formKey != null
                  ? Form(key: formKey, child: child)
                  : child,
            ),
          ),

          // 3. Footer com Ações
          if (_isLightTheme(context))
            _buildLightFooter(context)
          else
            _buildDefaultFooter(context),
        ],
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? spacing.sm : spacing.lg,
        vertical: spacing.lg,
      ),
      elevation: 0,
      child: dialogContent,
    );
  }

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  double _measureSingleLineWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  bool _fitsInSingleRow(BuildContext context, double maxFooterWidth) {
    if (!maxFooterWidth.isFinite) {
      return true;
    }
    if (cancelLabel.contains('\n') || saveLabel.contains('\n')) {
      return false;
    }

    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final density = context.tfDensity;

    final availableRowWidth = maxFooterWidth - (spacing.lg * 2);
    if (availableRowWidth <= 0) {
      return false;
    }

    final double buttonHeight = switch (density.mode) {
      TFDensityMode.dense => 34.0,
      TFDensityMode.comfortable => 44.0,
      TFDensityMode.compact => 40.0,
    };
    const double iconSize = 18.0;
    final double horizontalButtonPadding = spacing.base * 2;
    final effectiveLabelStyle =
        DefaultTextStyle.of(context).style.merge(typography.labelMedium);

    final cancelTextWidth = _measureSingleLineWidth(
      context,
      cancelLabel,
      effectiveLabelStyle,
    );
    final saveTextWidth = _measureSingleLineWidth(
      context,
      saveLabel,
      effectiveLabelStyle,
    );

    final cancelButtonWidth = math.max(
      buttonHeight,
      cancelTextWidth + horizontalButtonPadding + 2.0,
    );
    final saveExtraWidth = isSaving ? iconSize + spacing.sm : 0.0;
    final saveButtonWidth = math.max(
      buttonHeight,
      saveTextWidth + saveExtraWidth + horizontalButtonPadding,
    );

    final neededWidth = cancelButtonWidth + spacing.sm + saveButtonWidth + 2.0;
    return neededWidth <= availableRowWidth;
  }

  Widget _buildDefaultFooter(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.lg, vertical: spacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary.withValues(alpha: 0.3),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(TFRadius.r16)),
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TFButton(
            label: cancelLabel,
            variant: TFButtonVariant.secondary,
            onPressed: isSaving ? null : onCancel,
          ),
          SizedBox(width: spacing.sm),
          TFButton(
            label: saveLabel,
            variant: TFButtonVariant.primary,
            loading: isSaving,
            onPressed: isSaving ? null : onSave,
          ),
        ],
      ),
    );
  }

  Widget _buildLightFooter(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (_fitsInSingleRow(context, constraints.maxWidth)) {
          return _buildDefaultFooter(context);
        }

        return Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
          decoration: BoxDecoration(
            color: colors.surfaceSecondary.withValues(alpha: 0.3),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(TFRadius.r16)),
            border: Border(top: BorderSide(color: colors.borderSubtle)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TFButton(
                label: cancelLabel,
                variant: TFButtonVariant.secondary,
                fullWidth: true,
                allowMultiline: true,
                onPressed: isSaving ? null : onCancel,
              ),
              SizedBox(height: spacing.sm),
              TFButton(
                label: saveLabel,
                variant: TFButtonVariant.primary,
                loading: isSaving,
                fullWidth: true,
                allowMultiline: true,
                onPressed: isSaving ? null : onSave,
              ),
            ],
          ),
        );
      },
    );
  }
}
