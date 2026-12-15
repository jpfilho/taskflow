import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/components/cards/tf_card.dart';
import '../../../../design_system/foundations/tf_icons.dart';
import '../../../../design_system/foundations/tf_radius.dart';
import '../../../../design_system/theme/taskflow_theme_extension.dart';
import '../../data/models/media_image.dart';
import 'status_badge.dart';

class MediaCard extends StatefulWidget {
  final MediaImage image;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final String? scrollStorageScope;

  const MediaCard({
    super.key,
    required this.image,
    required this.onTap,
    this.onDelete,
    this.scrollStorageScope,
  });

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  bool _isHovered = false;

  String get _infoScrollStorageKey {
    final encodedId = Uri.encodeComponent(widget.image.id);
    final scope = widget.scrollStorageScope?.trim();
    if (scope != null && scope.isNotEmpty) {
      return 'media_card_scroll|$scope|$encodedId';
    }
    return 'media_card_scroll|$encodedId';
  }

  String _formatDate(DateTime date) {
    try {
      return DateFormat('dd/MM/yyyy', 'pt_BR').format(date);
    } catch (_) {
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final dateText = _formatDate(widget.image.createdAt);
    final authorText = 'Por: ${widget.image.creatorName ?? '—'}';
    final trimmedCreator = (widget.image.creatorName ?? '').trim();
    final creatorInitial = trimmedCreator.isNotEmpty
        ? trimmedCreator.substring(0, 1).toUpperCase()
        : 'U';

    final imageSection = Stack(
      fit: StackFit.expand,
      children: [
        // Imagem
        Hero(
          tag: widget.image.id,
          child: _buildMiniatura(context),
        ),
        // Overlay no hover
        AnimatedOpacity(
          opacity: _isHovered ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 180),
          child: Container(
            color: Colors.black.withValues(alpha: 0.35),
            child: Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                children: [
                  _buildOverlayButton(
                    context,
                    Icons.visibility_rounded,
                    () => widget.onTap(),
                  ),
                  if (widget.onDelete != null)
                    _buildOverlayButton(
                      context,
                      TFIcons.delete,
                      () => widget.onDelete!(),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Badge de status (topo esquerdo)
        Positioned(
          top: spacing.xs,
          left: spacing.xs,
          child: StatusBadge(
            status: widget.image.status,
            statusAlbum: widget.image.statusAlbum,
          ),
        ),
      ],
    );

    final avatar = Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.primary,
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            creatorInitial,
            style: typography.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 10,
              height: 1.0,
            ),
          ),
        ),
      ),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: TFCard(
        padding: EdgeInsets.zero,
        onTap: widget.onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompactLayout =
                textScale > 1.25 || constraints.maxWidth < 220.0;

            final infoSection = Padding(
              padding: EdgeInsets.all(spacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.image.title,
                    style:
                        typography.cardTitle.copyWith(color: colors.textPrimary),
                    maxLines: isCompactLayout ? null : 1,
                    overflow: isCompactLayout ? null : TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                  SizedBox(height: spacing.xxs),
                  if (widget.image.hierarchyPath.isNotEmpty)
                    Row(
                      crossAxisAlignment: isCompactLayout
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: isCompactLayout ? 2 : 0),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                        SizedBox(width: spacing.xxs),
                        Expanded(
                          child: Text(
                            widget.image.hierarchyPath,
                            style: typography.caption
                                .copyWith(color: colors.textSecondary),
                            maxLines: isCompactLayout ? null : 1,
                            overflow:
                                isCompactLayout ? null : TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  // Tags
                  if (widget.image.tags.isNotEmpty) ...[
                    SizedBox(height: spacing.xs),
                    Wrap(
                      spacing: spacing.xxs,
                      runSpacing: spacing.xxs,
                      children: widget.image.tags.take(4).map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: TFRadius.borderRadiusSm,
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: Text(
                            tag.startsWith('#') ? tag : '#$tag',
                            style: typography.caption.copyWith(
                              fontSize: 10,
                              color: colors.textSecondary,
                            ),
                            maxLines: isCompactLayout ? null : 1,
                            overflow:
                                isCompactLayout ? null : TextOverflow.ellipsis,
                            softWrap: isCompactLayout,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  SizedBox(height: spacing.xs),
                  Divider(color: colors.borderSubtle, height: 1),
                  SizedBox(height: spacing.xs),
                  // Rodapé: Data, autor e avatar
                  if (isCompactLayout)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Icon(
                                Icons.calendar_today_outlined,
                                size: 11,
                                color: colors.textSecondary,
                              ),
                            ),
                            SizedBox(width: spacing.xxs),
                            Expanded(
                              child: Text(
                                dateText,
                                style: typography.caption.copyWith(
                                  fontSize: 11,
                                  color: colors.textSecondary,
                                ),
                                softWrap: true,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: spacing.xxs),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                authorText,
                                style: typography.caption.copyWith(
                                  fontSize: 11,
                                  color: colors.textSecondary,
                                ),
                                softWrap: true,
                              ),
                            ),
                            SizedBox(width: spacing.xs),
                            avatar,
                          ],
                        ),
                      ],
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 11,
                                    color: colors.textSecondary,
                                  ),
                                  SizedBox(width: spacing.xxs),
                                  Expanded(
                                    child: Text(
                                      dateText,
                                      style: typography.caption.copyWith(
                                        fontSize: 11,
                                        color: colors.textSecondary,
                                      ),
                                      softWrap: true,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                authorText,
                                style: typography.caption.copyWith(
                                  fontSize: 11,
                                  color: colors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        avatar,
                      ],
                    ),
                ],
              ),
            );

            if (isCompactLayout) {
              if (!constraints.hasBoundedHeight) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(aspectRatio: 16 / 9, child: imageSection),
                    infoSection,
                  ],
                );
              }

              final imageHeight = math.min(
                math.max(constraints.maxHeight * 0.28, 64.0),
                math.min(140.0, constraints.maxHeight * 0.4),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: imageHeight,
                    child: imageSection,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: PageStorageKey<String>(_infoScrollStorageKey),
                      primary: false,
                      physics: const ClampingScrollPhysics(),
                      child: infoSection,
                    ),
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (constraints.hasBoundedHeight)
                  Expanded(child: imageSection)
                else
                  AspectRatio(aspectRatio: 16 / 9, child: imageSection),
                infoSection,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMiniatura(BuildContext context) {
    final preferida = widget.image.displayUrl;
    if (preferida == null || preferida.isEmpty) {
      return _estadoMiniatura(
        context,
        'Sem imagem para prévia',
        icon: Icons.image_rounded,
      );
    }
    final original = widget.image.fileUrl?.trim() ?? '';
    final usaAnotada = preferida == widget.image.annotatedFileUrl?.trim();
    final temAnotacoes = widget.image.annotatedFilePath?.trim().isNotEmpty ?? false;
    return _imagemDaMiniatura(
      context,
      preferida,
      originalAlternativo: !usaAnotada && temAnotacoes,
      aoFalhar: usaAnotada && original.isNotEmpty && original != preferida
          ? (context) => _imagemDaMiniatura(context, original, originalAlternativo: true)
          : null,
    );
  }

  Widget _imagemDaMiniatura(
    BuildContext context,
    String url, {
    bool originalAlternativo = false,
    WidgetBuilder? aoFalhar,
  }) {
    final ImageProvider<Object> provider = kIsWeb
        ? NetworkImage(url)
        : CachedNetworkImageProvider(url);
    return Image(
      key: ValueKey(url),
      image: ResizeImage.resizeIfNeeded(400, 225, provider),
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, synchronous) {
        if (!synchronous && frame == null) {
          return _estadoMiniatura(context, 'Carregando miniatura...');
        }
        if (!originalAlternativo) return child;
        final colors = context.tfColors;
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(
                      'Original sem anotações',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tfTypography.caption.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      errorBuilder: (context, error, stackTrace) => aoFalhar?.call(context) ??
          _estadoMiniatura(
            context,
            'Miniatura indisponível',
            icon: Icons.broken_image_rounded,
          ),
    );
  }

  Widget _estadoMiniatura(BuildContext context, String label, {IconData? icon}) {
    final colors = context.tfColors;
    return ColoredBox(
      color: colors.surfaceSecondary,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon == null)
                SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                )
              else
                Icon(icon, color: colors.textSecondary, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tfTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverlayButton(
    BuildContext context,
    IconData icon,
    VoidCallback onTap,
  ) {
    final colors = context.tfColors;

    return Material(
      color: colors.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            color: colors.textPrimary,
            size: 18,
          ),
        ),
      ),
    );
  }
}
