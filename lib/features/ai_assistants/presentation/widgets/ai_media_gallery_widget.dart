import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../design_system/taskflow_design_system.dart';

class AiMediaEvidenceItem {
  final String id;
  final String nota;
  final String status;
  final String? priority;
  final String? station;
  final String? sala;
  final String? equipment;
  final String title;
  final String fileName;
  final String type; // 'image' | 'video' | 'document' | 'other'
  final String mimeType;
  final bool disguisedVideo;
  final double? sizeKb;
  final String url;
  final String downloadUrl;

  const AiMediaEvidenceItem({
    required this.id,
    required this.nota,
    required this.status,
    required this.title,
    required this.fileName,
    required this.type,
    required this.mimeType,
    required this.url,
    required this.downloadUrl,
    this.priority,
    this.station,
    this.sala,
    this.equipment,
    this.disguisedVideo = false,
    this.sizeKb,
  });

  bool get isOpenNota => status.toLowerCase().contains('abert');
  bool get isVideo => type == 'video' || mimeType.startsWith('video/');
  bool get isImage => !isVideo && (type == 'image' || type == 'imagem' || mimeType.startsWith('image/'));

  String get locationSubtitle {
    final parts = <String>[];
    if (station != null && station!.trim().isNotEmpty && station != 'NAO_INFORMADO') {
      parts.add('SE ${station!.trim()}');
    }
    if (sala != null && sala!.trim().isNotEmpty) {
      parts.add('Sala ${sala!.trim()}');
    }
    if (equipment != null && equipment!.trim().isNotEmpty) {
      parts.add('Equip. ${equipment!.trim()}');
    }
    return parts.join(' · ');
  }

  factory AiMediaEvidenceItem.fromJson(
    Map<String, dynamic> json, {
    String? gatewayBaseUrl,
  }) {
    String normalizeUrl(String raw) {
      final clean = raw.trim();
      if (clean.isEmpty) return '';
      if (clean.startsWith('http://') || clean.startsWith('https://')) {
        return clean;
      }
      final base = (gatewayBaseUrl ?? '').trim().replaceAll(RegExp(r'/+$'), '');
      if (base.isEmpty) return clean;
      if (clean.startsWith('/api/ai/') && base.endsWith('/api/ai')) {
        return '$base${clean.substring('/api/ai'.length)}';
      }
      return '$base${clean.startsWith('/') ? '' : '/'}$clean';
    }

    final rawUrl = (json['url'] ?? json['url_midia'] ?? '').toString();
    final rawDl = (json['downloadUrl'] ?? json['url_download'] ?? rawUrl).toString();
    final resolvedUrl = normalizeUrl(rawUrl);
    final resolvedDl = normalizeUrl(rawDl.isNotEmpty ? rawDl : rawUrl);
    final rawType = (json['type'] ?? json['tipo_midia'] ?? 'image').toString().toLowerCase();
    final normalizedType = rawType == 'imagem'
        ? 'image'
        : rawType == 'documento' || rawType == 'pdf'
            ? 'document'
            : rawType;

    final rawSize = json['sizeKb'] ?? json['tamanho_kb'];
    final parsedSize = rawSize is num
        ? rawSize.toDouble()
        : double.tryParse(rawSize?.toString() ?? '');

    return AiMediaEvidenceItem(
      id: (json['id'] ?? json['id_anexo'] ?? resolvedUrl).toString(),
      nota: (json['nota'] ?? '').toString(),
      status: (json['status'] ?? json['situacao_sap'] ?? '').toString(),
      priority: json['priority']?.toString() ?? json['prioridade']?.toString(),
      station: json['station']?.toString() ?? json['subestacao_local']?.toString(),
      sala: json['sala']?.toString(),
      equipment: json['equipment']?.toString() ?? json['equipamento']?.toString(),
      title: (json['title'] ?? json['descricao_defeito'] ?? 'Evidência Técnica SAP').toString(),
      fileName: (json['fileName'] ?? json['nome_arquivo'] ?? json['subtitle'] ?? 'anexo').toString(),
      type: normalizedType,
      mimeType: (json['mimeType'] ?? json['mime_real'] ?? '').toString().toLowerCase(),
      disguisedVideo: (json['disguisedVideo'] ?? json['video_sap_salvo_como_jpg']) == true,
      sizeKb: parsedSize,
      url: resolvedUrl,
      downloadUrl: resolvedDl,
    );
  }
}

class AiMediaGalleryWidget extends StatelessWidget {
  final String jsonContent;
  final String? gatewayBaseUrl;
  final bool isStreaming;
  final ImageProvider Function(String url)? imageProviderBuilder;

  const AiMediaGalleryWidget({
    super.key,
    required this.jsonContent,
    this.gatewayBaseUrl,
    this.isStreaming = false,
    this.imageProviderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;

    final trimmed = jsonContent.trim();
    if (trimmed.isEmpty) {
      return isStreaming
          ? _buildStreamingPlaceholder(theme, colors, accent)
          : const SizedBox.shrink();
    }

    String galleryTitle = 'Evidências Visuais SAP';
    List<AiMediaEvidenceItem> items = const [];

    try {
      final decoded = jsonDecode(trimmed);
      List<dynamic> rawList = const [];
      if (decoded is Map<String, dynamic>) {
        if (decoded['title'] != null && decoded['title'].toString().trim().isNotEmpty) {
          galleryTitle = decoded['title'].toString().trim();
        }
        rawList = (decoded['items'] ?? decoded['evidencias'] ?? const []) as List<dynamic>;
      } else if (decoded is List<dynamic>) {
        rawList = decoded;
      }

      items = rawList
          .whereType<Map<String, dynamic>>()
          .map((m) => AiMediaEvidenceItem.fromJson(m, gatewayBaseUrl: gatewayBaseUrl))
          .where((item) => item.url.isNotEmpty)
          .toList();
    } catch (_) {
      if (isStreaming) {
        return _buildStreamingPlaceholder(theme, colors, accent);
      }
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.surfaceSecondary,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: colors.borderDefault),
        ),
        child: Text(
          'Não foi possível interpretar os metadados da galeria de evidências.',
          style: theme.textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
      );
    }

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.photo_library_outlined, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  galleryTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                'Clique para ampliar',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final maxW = constraints.maxWidth;
              final columns = maxW >= 960
                  ? 3
                  : maxW >= 560
                      ? 2
                      : 1;
              const spacing = 10.0;
              final cardWidth =
                  columns == 1 ? maxW : (maxW - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: List.generate(items.length, (idx) {
                  return SizedBox(
                    width: cardWidth,
                    child: _EvidenceCard(
                      item: items[idx],
                      onTap: () => _handleItemTap(context, items, idx),
                      onOpenExternal: () => _openExternalUrl(items[idx].downloadUrl),
                      imageProviderBuilder: imageProviderBuilder,
                    ),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStreamingPlaceholder(
    ThemeData theme,
    TFSemanticColors colors,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          ),
          const SizedBox(width: 8),
          Text(
            'Carregando galeria de evidências SAP...',
            style: theme.textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _handleItemTap(
    BuildContext context,
    List<AiMediaEvidenceItem> items,
    int initialIndex,
  ) async {
    final target = items[initialIndex];
    if (!target.isImage) {
      await _openExternalUrl(target.url);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _AiMediaLightboxDialog(
        items: items,
        initialIndex: initialIndex,
        imageProviderBuilder: imageProviderBuilder,
      ),
    );
  }

  static Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _EvidenceCard extends StatelessWidget {
  final AiMediaEvidenceItem item;
  final VoidCallback onTap;
  final VoidCallback onOpenExternal;
  final ImageProvider Function(String url)? imageProviderBuilder;

  const _EvidenceCard({
    required this.item,
    required this.onTap,
    required this.onOpenExternal,
    this.imageProviderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: colors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Faixa superior com Nota SAP + Situacao + Tipo
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                border: Border(bottom: BorderSide(color: colors.borderSubtle)),
              ),
              child: Row(
                children: [
                  Icon(
                    item.isVideo
                        ? Icons.videocam_outlined
                        : item.isImage
                            ? Icons.image_outlined
                            : Icons.picture_as_pdf_outlined,
                    size: 14,
                    color: accent,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      item.nota.isNotEmpty ? 'Nota ${item.nota}' : 'Evidência SAP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (item.status.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: item.isOpenNota
                            ? colors.warningBackground
                            : colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                        border: Border.all(
                          color: item.isOpenNota ? colors.warning : colors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        item.isOpenNota ? 'ABERTA' : 'CONCLUÍDA',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: item.isOpenNota ? colors.warning : colors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Area visual (156px)
            SizedBox(
              height: 156,
              child: item.isImage
                  ? _buildImagePreview(theme, colors, accent)
                  : _buildNonImagePreview(theme, colors, accent),
            ),

            // Rodape com descricao do defeito, sala/equipamento e arquivo
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      height: 1.25,
                    ),
                  ),
                  if (item.locationSubtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.locationSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.sizeKb != null
                              ? '${item.fileName} · ${item.sizeKb!.toStringAsFixed(0)} KB'
                              : item.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Baixar / Abrir arquivo original',
                        child: InkWell(
                          onTap: onOpenExternal,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              Icons.open_in_new,
                              size: 14,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview(
    ThemeData theme,
    TFSemanticColors colors,
    Color accent,
  ) {
    final provider = imageProviderBuilder != null
        ? imageProviderBuilder!(item.url)
        : NetworkImage(item.url);

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: colors.surfaceSecondary,
          child: Image(
            image: provider,
            fit: BoxFit.cover,
            loadingBuilder: (ctx, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
              );
            },
            errorBuilder: (ctx, err, stack) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image_outlined, size: 26, color: colors.textMuted),
                      const SizedBox(height: 6),
                      Text(
                        'Clique em abrir original para visualizar',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          right: 6,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(TFRadius.r4),
              border: Border.all(color: colors.borderDefault),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.zoom_in, size: 13, color: colors.textPrimary),
                const SizedBox(width: 3),
                Text(
                  'Ampliar',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNonImagePreview(
    ThemeData theme,
    TFSemanticColors colors,
    Color accent,
  ) {
    return ColoredBox(
      color: colors.surfaceSecondary,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.isVideo ? Icons.play_circle_outline : Icons.description_outlined,
                size: 38,
                color: accent,
              ),
              const SizedBox(height: 6),
              Text(
                item.isVideo
                    ? (item.disguisedVideo
                        ? 'Vídeo SAP GOS (.MOV salvo como .JPG)'
                        : 'Vídeo Técnico SAP')
                    : 'Documento / Laudo SAP',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.isVideo ? 'Clique para assistir o vídeo' : 'Clique para abrir o documento',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiMediaLightboxDialog extends StatefulWidget {
  final List<AiMediaEvidenceItem> items;
  final int initialIndex;
  final ImageProvider Function(String url)? imageProviderBuilder;

  const _AiMediaLightboxDialog({
    required this.items,
    required this.initialIndex,
    this.imageProviderBuilder,
  });

  @override
  State<_AiMediaLightboxDialog> createState() => _AiMediaLightboxDialogState();
}

class _AiMediaLightboxDialogState extends State<_AiMediaLightboxDialog> {
  late int _currentIndex;
  int _quarterTurns = 0;
  final TransformationController _transformController = TransformationController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.items.length - 1);
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _goTo(int nextIndex) {
    if (nextIndex < 0 || nextIndex >= widget.items.length) return;
    setState(() {
      _currentIndex = nextIndex;
      _quarterTurns = 0;
      _transformController.value = Matrix4.identity();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final size = MediaQuery.sizeOf(context);
    final item = widget.items[_currentIndex];
    final provider = widget.imageProviderBuilder != null
        ? widget.imageProviderBuilder!(item.url)
        : NetworkImage(item.url);

    return Dialog(
      backgroundColor: colors.surfaceElevated,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r12),
        side: BorderSide(color: colors.borderDefault),
      ),
      child: SizedBox(
        width: math.min(size.width - 40, 1080),
        height: math.min(size.height - 40, 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecalho com contexto completo da Nota SAP
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(TFRadius.r12),
                ),
                border: Border(bottom: BorderSide(color: colors.borderDefault)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.nota.isNotEmpty
                              ? 'Nota SAP ${item.nota} — ${item.title}'
                              : item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (item.locationSubtitle.isNotEmpty) item.locationSubtitle,
                            item.fileName,
                            'Evidência ${_currentIndex + 1} de ${widget.items.length}',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Girar 90°',
                    onPressed: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                    icon: Icon(Icons.rotate_right, size: 20, color: colors.textPrimary),
                  ),
                  IconButton(
                    tooltip: 'Restaurar zoom',
                    onPressed: () => _transformController.value = Matrix4.identity(),
                    icon: Icon(Icons.center_focus_strong_outlined,
                        size: 20, color: colors.textPrimary),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => AiMediaGalleryWidget._openExternalUrl(item.downloadUrl),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                      backgroundColor: colors.surfaceSecondary,
                      side: BorderSide(color: colors.borderStrong),
                    ),
                    icon: const Icon(Icons.download_outlined, size: 16),
                    label: const Text('Baixar'),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 20, color: colors.textPrimary),
                  ),
                ],
              ),
            ),

            // Area central com InteractiveViewer (zoom + pan)
            Expanded(
              child: ColoredBox(
                color: colors.background,
                child: item.isImage
                    ? InteractiveViewer(
                        transformationController: _transformController,
                        minScale: 0.5,
                        maxScale: 8.0,
                        child: Center(
                          child: RotatedBox(
                            quarterTurns: _quarterTurns,
                            child: Image(
                              image: provider,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: OutlinedButton.icon(
                          onPressed: () => AiMediaGalleryWidget._openExternalUrl(item.url),
                          icon: const Icon(Icons.open_in_new),
                          label: Text(
                            item.isVideo
                                ? 'Assistir vídeo em nova aba'
                                : 'Abrir documento em nova aba',
                          ),
                        ),
                      ),
              ),
            ),

            // Barra de navegacao entre evidencias
            if (widget.items.length > 1)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(TFRadius.r12),
                  ),
                  border: Border(top: BorderSide(color: colors.borderDefault)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _currentIndex > 0 ? () => _goTo(_currentIndex - 1) : null,
                      icon: const Icon(Icons.chevron_left, size: 18),
                      label: const Text('Anterior'),
                    ),
                    Text(
                      '${_currentIndex + 1} / ${widget.items.length}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _currentIndex < widget.items.length - 1
                          ? () => _goTo(_currentIndex + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right, size: 18),
                      label: const Text('Próxima'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
