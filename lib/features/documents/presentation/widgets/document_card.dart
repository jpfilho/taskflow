import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/components/buttons/tf_icon_button.dart';
import '../../../../design_system/components/cards/tf_card.dart';
import '../../../../design_system/components/status/tf_status_badge.dart';
import '../../../../design_system/foundations/tf_colors.dart';
import '../../../../design_system/foundations/tf_icons.dart';
import '../../../../design_system/foundations/tf_radius.dart';
import '../../../../design_system/theme/taskflow_theme_extension.dart';
import '../../data/models/document.dart';
import '../../data/models/document_status.dart';
import 'document_status_badge.dart';

class DocumentCard extends StatelessWidget {
  final Document document;
  final VoidCallback? onTap;
  final VoidCallback? onDownload;

  const DocumentCard({
    super.key,
    required this.document,
    this.onTap,
    this.onDownload,
  });

  bool _isTaskFlowLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    return colors.primary != TFPrimitiveColors.axiaBlue &&
        colors.background != TFPrimitiveColors.axiaOffWhite &&
        colors.textPrimary != TFPrimitiveColors.axiaNavy;
  }

  @override
  Widget build(BuildContext context) {
    if (_isTaskFlowLightTheme(context)) {
      return _buildLightCard(context);
    }
    return _buildLegacyCard(context);
  }

  Widget _buildLegacyCard(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    final createdAt = DateFormat('dd/MM/yyyy').format(document.createdAt);
    final mimeLabel = document.file.extension?.toUpperCase() ?? document.file.mimeType;
    final iconData = _iconForMime(document.file.mimeType, document.file.extension);
    final iconColor = _colorForMime(context, document.file.mimeType, document.file.extension);

    return TFCard(
      padding: EdgeInsets.all(spacing.sm),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: TFRadius.borderRadiusSm,
                ),
                child: Icon(iconData, color: iconColor, size: 24),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: spacing.xs, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: TFRadius.borderRadiusSm,
                          ),
                          child: Text(
                            mimeLabel,
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (document.statusDocument != null) ...[
                          SizedBox(width: spacing.xs),
                          DocumentStatusBadge(status: document.statusDocument),
                        ],
                      ],
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      document.title,
                      style: typography.cardTitle.copyWith(color: colors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (document.description != null && document.description!.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: spacing.xxs),
                        child: Text(
                          document.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: typography.bodySmall.copyWith(color: colors.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
              if (onDownload != null || onTap != null)
                TFIconButton(
                  icon: TFIcons.download,
                  tooltip: 'Baixar Documento',
                  onPressed: onDownload ?? onTap,
                ),
            ],
          ),
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xxs,
            children: [
              if (document.hierarchyPath.isNotEmpty)
                _metaChip(context, document.hierarchyPath, Icons.account_tree_outlined),
              _metaChip(context, 'Criado em: $createdAt', Icons.calendar_today_outlined),
              if (document.creatorName != null && document.creatorName!.isNotEmpty)
                _metaChip(context, document.creatorName!, Icons.person_outline_rounded),
              if (document.tags.isNotEmpty)
                ...document.tags.take(3).map(
                  (t) => _metaChip(context, '#$t', null),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLightCard(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final createdAt = DateFormat('dd/MM/yyyy').format(document.createdAt);
    final mimeLabel = document.file.extension?.toUpperCase() ?? document.file.mimeType;
    final iconData = _iconForMime(document.file.mimeType, document.file.extension);
    final iconColor = _colorForMime(context, document.file.mimeType, document.file.extension);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 360 || textScale > 1.25;
        final cardPadding = isCompact ? spacing.sm : spacing.md;
        final iconBoxSize = isCompact ? 38.0 : 44.0;
        final iconGlyphSize = isCompact ? 20.0 : 24.0;

        final mimePill = Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xxs),
          decoration: BoxDecoration(
            color: TFPrimitiveColors.navy50,
            borderRadius: TFRadius.borderRadiusSm,
            border: Border.all(
              color: TFPrimitiveColors.navy800.withValues(alpha: 0.18),
            ),
          ),
          child: Text(
            mimeLabel,
            softWrap: true,
            style: typography.caption.copyWith(
              color: TFPrimitiveColors.navy800,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

        final downloadButton = (onDownload != null || onTap != null)
            ? TFIconButton(
                icon: TFIcons.download,
                tooltip: 'Baixar Documento',
                variant: TFIconButtonVariant.subtle,
                onPressed: onDownload ?? onTap,
              )
            : null;

        return TFCard(
          variant: onTap != null ? TFCardVariant.interactive : TFCardVariant.defaultCard,
          padding: EdgeInsets.all(cardPadding),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isCompact) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        borderRadius: TFRadius.borderRadiusSm,
                      ),
                      child: Icon(iconData, color: iconColor, size: iconGlyphSize),
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: mimePill,
                      ),
                    ),
                    if (downloadButton != null) ...[
                      SizedBox(width: spacing.xs),
                      downloadButton,
                    ],
                  ],
                ),
                if (document.statusDocument != null) ...[
                  SizedBox(height: spacing.xs),
                  _buildLightStatusBadge(context, document.statusDocument!),
                ],
                SizedBox(height: spacing.xs),
                Text(
                  document.title,
                  style: typography.cardTitle.copyWith(color: colors.textPrimary),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                if (document.description != null && document.description!.isNotEmpty) ...[
                  SizedBox(height: spacing.xxs),
                  Text(
                    document.description!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: typography.bodySmall.copyWith(color: colors.textSecondary),
                  ),
                ],
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        borderRadius: TFRadius.borderRadiusSm,
                      ),
                      child: Icon(iconData, color: iconColor, size: iconGlyphSize),
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: spacing.xs,
                            runSpacing: spacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              mimePill,
                              if (document.statusDocument != null)
                                _buildLightStatusBadge(context, document.statusDocument!),
                            ],
                          ),
                          SizedBox(height: spacing.xs),
                          Text(
                            document.title,
                            style: typography.cardTitle.copyWith(color: colors.textPrimary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (document.description != null && document.description!.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: spacing.xxs),
                              child: Text(
                                document.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: typography.bodySmall.copyWith(color: colors.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (downloadButton != null) ...[
                      SizedBox(width: spacing.xs),
                      downloadButton,
                    ],
                  ],
                ),
              ],
              SizedBox(height: spacing.sm),
              Divider(color: colors.borderSubtle, height: 1),
              SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: [
                  if (document.hierarchyPath.isNotEmpty)
                    _lightMetaChip(
                      context,
                      document.hierarchyPath,
                      Icons.account_tree_outlined,
                      isHierarchy: true,
                    ),
                  _lightMetaChip(
                    context,
                    'Criado em: $createdAt',
                    Icons.calendar_today_outlined,
                  ),
                  if (document.creatorName != null && document.creatorName!.isNotEmpty)
                    _lightMetaChip(
                      context,
                      document.creatorName!,
                      Icons.person_outline_rounded,
                    ),
                  if (document.tags.isNotEmpty)
                    ...document.tags.take(3).map(
                      (t) => _lightMetaChip(context, '#$t', null),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static const double _minStatusTextContrast = 4.5;

  static double _contrastRatio(Color a, Color b) {
    final lumA = a.computeLuminance();
    final lumB = b.computeLuminance();
    final lighter = lumA > lumB ? lumA : lumB;
    final darker = lumA > lumB ? lumB : lumA;
    return (lighter + 0.05) / (darker + 0.05);
  }

  static Color _resolveAccessibleTextColor(
    Color preferredForeground,
    Color background,
    TFSemanticColors colors,
  ) {
    final effectiveBg = background.a < 1.0
        ? Color.alphaBlend(background, colors.surface)
        : background;
    final effectiveFg = preferredForeground.a < 1.0
        ? Color.alphaBlend(preferredForeground, effectiveBg)
        : preferredForeground;

    if (_contrastRatio(effectiveFg, effectiveBg) >= _minStatusTextContrast) {
      return preferredForeground;
    }

    final darkRatio = _contrastRatio(colors.textPrimary, effectiveBg);
    final lightRatio = _contrastRatio(colors.textInverse, effectiveBg);
    final preferredFallback =
        darkRatio >= lightRatio ? colors.textPrimary : colors.textInverse;
    final preferredFallbackRatio =
        darkRatio >= lightRatio ? darkRatio : lightRatio;

    if (preferredFallbackRatio >= _minStatusTextContrast) {
      return preferredFallback;
    }

    final deepDarkRatio =
        _contrastRatio(TFPrimitiveColors.slate950, effectiveBg);
    if (deepDarkRatio >= _minStatusTextContrast) {
      return TFPrimitiveColors.slate950;
    }

    final blackRatio = _contrastRatio(Colors.black, effectiveBg);
    final whiteRatio = _contrastRatio(Colors.white, effectiveBg);
    return blackRatio >= whiteRatio ? Colors.black : Colors.white;
  }

  Widget _buildLightStatusBadge(BuildContext context, DocumentStatus status) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (status.corFundo != null && status.corFundo!.isNotEmpty) {
      final bg = status.backgroundColor;
      final fg = _resolveAccessibleTextColor(status.textColor, bg, colors);

      return Semantics(
        label: 'Status: ${status.nome}',
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: TFRadius.borderRadiusFull,
          ),
          child: Text(
            status.nome,
            softWrap: true,
            style: typography.caption.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final severity = DocumentStatusBadge.mapSeverity(status.nome);
    final (Color bg, Color fg, Color border) = switch (severity) {
      TFStatusSeverity.neutral => (
          colors.surfaceSecondary,
          colors.textSecondary,
          colors.borderDefault,
        ),
      TFStatusSeverity.info => (
          colors.infoBackground,
          TFPrimitiveColors.blue700,
          colors.info,
        ),
      TFStatusSeverity.success => (
          colors.successBackground,
          TFPrimitiveColors.green700,
          colors.success,
        ),
      TFStatusSeverity.warning => (
          colors.warningBackground,
          TFPrimitiveColors.amber700,
          colors.warning,
        ),
      TFStatusSeverity.danger => (
          colors.dangerBackground,
          TFPrimitiveColors.red700,
          colors.danger,
        ),
    };
    final resolvedFg = _resolveAccessibleTextColor(fg, bg, colors);

    return Semantics(
      label: 'Status: ${status.nome}',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(color: border.withValues(alpha: 0.35), width: 1.0),
        ),
        child: Text(
          status.nome,
          softWrap: true,
          style: typography.labelSmall.copyWith(
            color: resolvedFg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _lightMetaChip(
    BuildContext context,
    String label,
    IconData? icon, {
    bool isHierarchy = false,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
      decoration: BoxDecoration(
        color: isHierarchy ? TFPrimitiveColors.navy50 : colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(
          color: isHierarchy
              ? TFPrimitiveColors.navy800.withValues(alpha: 0.22)
              : colors.borderSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1.5),
              child: Icon(
                icon,
                size: 13,
                color: isHierarchy ? TFPrimitiveColors.navy800 : colors.textSecondary,
              ),
            ),
            SizedBox(width: spacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: typography.caption.copyWith(
                color: isHierarchy ? TFPrimitiveColors.navy800 : colors.textSecondary,
                fontWeight: isHierarchy ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(BuildContext context, String label, IconData? icon) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: spacing.xs, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: colors.textSecondary),
            SizedBox(width: spacing.xxs),
          ],
          Text(
            label,
            style: typography.caption.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  IconData _iconForMime(String mime, String? ext) {
    final e = (ext ?? '').toLowerCase();
    if (mime.contains('pdf') || e == 'pdf') return Icons.picture_as_pdf_rounded;
    if (mime.contains('sheet') || e == 'xlsx' || e == 'xls') return Icons.table_chart_rounded;
    if (mime.contains('presentation') || e == 'pptx' || e == 'ppt') return Icons.slideshow_rounded;
    if (mime.contains('word') || e == 'docx' || e == 'doc') return Icons.description_rounded;
    if (mime.contains('text') || e == 'txt') return Icons.notes_rounded;
    if (mime.contains('zip') || e == 'zip' || e == 'rar') return Icons.archive_rounded;
    if (mime.contains('image') || ['jpg', 'jpeg', 'png', 'webp'].contains(e)) return Icons.image_rounded;
    return Icons.insert_drive_file_rounded;
  }

  Color _colorForMime(BuildContext context, String mime, String? ext) {
    final colors = context.tfColors;
    final e = (ext ?? '').toLowerCase();
    if (mime.contains('pdf') || e == 'pdf') return colors.danger;
    if (mime.contains('sheet') || e == 'xlsx' || e == 'xls') return colors.success;
    if (mime.contains('presentation') || e == 'pptx' || e == 'ppt') return colors.warning;
    if (mime.contains('word') || e == 'docx' || e == 'doc') return colors.primary;
    if (mime.contains('image') || ['jpg', 'jpeg', 'png', 'webp'].contains(e)) return colors.primary;
    return colors.info;
  }
}
