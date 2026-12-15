import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import '../models/anexo.dart';
import '../services/anexo_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:photo_view/photo_view.dart';
import '../design_system/taskflow_design_system.dart';
import '../services/theme_service.dart';
import 'common/activity_table_style.dart';

class AnexosSection extends StatefulWidget {
  final String taskId;
  final bool isEditing;
  final AnexoService? anexoService;

  const AnexosSection({
    super.key,
    required this.taskId,
    this.isEditing = false,
    this.anexoService,
  });

  @override
  State<AnexosSection> createState() => _AnexosSectionState();
}

class _AnexosSectionState extends State<AnexosSection> {
  late final AnexoService _anexoService;
  List<Anexo> _anexos = [];
  bool _isLoading = false;
  bool _isUploading = false;
  bool _isDeleting = false;
  int _loadSeq = 0;
  final PageController _carouselController = PageController();
  final ScrollController _listScrollController = ScrollController();
  int _currentCarouselIndex = 0;

  @override
  void initState() {
    super.initState();
    _anexoService = widget.anexoService ?? AnexoService();
    if (widget.isEditing) {
      _loadAnexos();
    }
  }

  @override
  void didUpdateWidget(covariant AnexosSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId ||
        (widget.isEditing && !oldWidget.isEditing)) {
      _loadSeq++;
      setState(() {
        _anexos = [];
        _currentCarouselIndex = 0;
        _isLoading = false;
      });
      if (widget.isEditing) {
        _loadAnexos();
      }
    }
  }

  @override
  void dispose() {
    _carouselController.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadAnexos() async {
    if (!mounted) return;
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);
    try {
      final anexos = await _anexoService.getAnexosByTaskId(widget.taskId);
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _anexos = anexos;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar anexos da tarefa ${widget.taskId}: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Erro ao carregar anexos: não foi possível consultar os arquivos. Tente novamente.',
            ),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  Future<void> _uploadArquivo() async {
    if (_isUploading) return;
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );

      if (!mounted) return;
      if (result != null && result.files.isNotEmpty) {
        setState(() => _isUploading = true);
        int enviados = 0;
        int falhas = 0;

        for (var file in result.files) {
          try {
            if (kIsWeb) {
              // Web: usar bytes
              if (file.bytes != null) {
                await _anexoService.uploadAnexoFromBytes(
                  taskId: widget.taskId,
                  bytes: file.bytes!,
                  nomeArquivo: file.name,
                  mimeType: file.extension != null
                      ? _getMimeTypeFromExtension(file.extension!)
                      : null,
                );
                enviados++;
              }
            } else {
              // Mobile/Desktop: usar File
              if (file.path != null) {
                await _anexoService.uploadAnexo(
                  taskId: widget.taskId,
                  file: File(file.path!),
                );
                enviados++;
              }
            }
          } catch (e) {
            falhas++;
            debugPrint('Erro ao fazer upload de ${file.name}: $e');
            if (mounted) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      'Não foi possível enviar "${file.name}". Tente novamente.',
                    ),
                    backgroundColor: Colors.orange,
                  ),
                );
            }
          }
        }

        if (!mounted) return;
        setState(() => _isUploading = false);

        if (enviados > 0 && widget.isEditing) {
          await _loadAnexos();
        }

        if (!mounted) return;
        if (enviados > 0 && falhas == 0) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Arquivo(s) enviado(s) com sucesso!'),
                backgroundColor: Colors.green,
              ),
            );
        } else if (enviados > 0 && falhas > 0) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '$enviados arquivo(s) enviado(s); $falhas não puderam ser enviados.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
        }
      }
    } catch (e) {
      debugPrint('Erro ao selecionar arquivo para upload: $e');
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Não foi possível selecionar o arquivo. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  Future<void> _deleteAnexo(Anexo anexo) async {
    if (_isDeleting) return;
    _isDeleting = true;
    try {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirmar exclusão'),
          content: Text('Deseja realmente excluir o arquivo "${anexo.nomeArquivo}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Excluir', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (!mounted || confirmar != true) return;

      await _anexoService.deleteAnexo(anexo);
      if (!mounted) return;
      if (widget.isEditing) {
        await _loadAnexos();
      } else {
        setState(() {
          _anexos.remove(anexo);
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Arquivo excluído com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
      }
    } catch (e) {
      debugPrint('Erro ao excluir arquivo ${anexo.nomeArquivo}: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Erro ao excluir arquivo. Tente novamente.'),
              backgroundColor: Colors.red,
            ),
          );
      }
    } finally {
      _isDeleting = false;
    }
  }

  Future<void> _visualizarAnexo(Anexo anexo) async {
    try {
      final url = await _anexoService.getSignedUrl(anexo);
      final uri = Uri.parse(url);

      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication, // Abre em navegador/app externo
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Não foi possível abrir o arquivo "${anexo.nomeArquivo}".'),
                backgroundColor: Colors.orange,
              ),
            );
        }
      }
    } catch (e) {
      debugPrint('Erro ao visualizar arquivo ${anexo.nomeArquivo}: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Erro ao visualizar arquivo. Tente novamente.'),
              backgroundColor: Colors.red,
            ),
          );
      }
    }
  }

  Future<void> _downloadAnexo(Anexo anexo) async {
    try {
      final url = await _anexoService.getSignedUrl(anexo);
      final uri = Uri.parse(url);

      // Em web, abrir URL diretamente para download
      if (kIsWeb) {
        if (await canLaunchUrl(uri)) {
          await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
        } else if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Não foi possível baixar o arquivo "${anexo.nomeArquivo}".'),
                backgroundColor: Colors.orange,
              ),
            );
        }
      } else {
        // Em mobile/desktop, fazer download
        await _anexoService.downloadAnexo(anexo);
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Download iniciado'),
                backgroundColor: Colors.green,
              ),
            );
        }
      }
    } catch (e) {
      debugPrint('Erro ao fazer download de ${anexo.nomeArquivo}: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Erro ao fazer download. Tente novamente.'),
              backgroundColor: Colors.red,
            ),
          );
      }
    }
  }

  String _getMimeTypeFromExtension(String extension) {
    final mimeTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'mp4': 'video/mp4',
      'avi': 'video/x-msvideo',
    };
    return mimeTypes[extension.toLowerCase()] ?? 'application/octet-stream';
  }

  IconData _getIconePorTipo(String tipo) {
    switch (tipo) {
      case 'imagem':
        return Icons.image;
      case 'video':
        return Icons.videocam;
      case 'documento':
        return Icons.description;
      default:
        return Icons.attach_file;
    }
  }

  Color _getCorPorTipo(String tipo) {
    switch (tipo) {
      case 'imagem':
        return Colors.blue;
      case 'video':
        return Colors.purple;
      case 'documento':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  List<Anexo> get _anexosVisuais {
    return _anexos.where((a) => 
      a.tipoArquivo == 'imagem' || a.tipoArquivo == 'video'
    ).toList();
  }

  Widget _buildCarrosselPreview() {
    final anexosVisuais = _anexosVisuais;
    
    if (anexosVisuais.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = context.tfColors;

    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border.all(color: colors.borderDefault),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          // Carrossel
          Expanded(
            child: PageView.builder(
              controller: _carouselController,
              onPageChanged: (index) {
                setState(() {
                  _currentCarouselIndex = index;
                });
              },
              itemCount: anexosVisuais.length,
              itemBuilder: (context, index) {
                final anexo = anexosVisuais[index];
                final url = _anexoService.getPublicUrl(anexo);
                
                if (anexo.tipoArquivo == 'imagem') {
                  return GestureDetector(
                    onTap: () => _mostrarImagemFullScreen(url, anexo.nomeArquivo),
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.black12,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(
                          imageUrl: url,
                          fit: BoxFit.contain,
                          placeholder: (context, url) => const Center(
                            child: CircularProgressIndicator(),
                          ),
                          errorWidget: (context, url, error) => Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.error_outline, 
                                  color: colors.textMuted, size: 48),
                                const SizedBox(height: 8),
                                Text(
                                  'Erro ao carregar imagem',
                                  style: TextStyle(color: colors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                } else if (anexo.tipoArquivo == 'video') {
                  // vídeo usa url abaixo
                } else if (anexo.tipoArquivo == 'audio') {
                  return const SizedBox.shrink();
                } else {
                  return const SizedBox.shrink();
                }

                // Fallback para vídeo (usa url)
                return Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.black87,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.videocam,
                          size: 64,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Text(
                          anexo.nomeArquivo,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _visualizarAnexo(anexo),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarImagemFullScreen(String imageUrl, String nomeArquivo) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: PhotoView(
                imageProvider: CachedNetworkImageProvider(imageUrl),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 2,
                backgroundDecoration: const BoxDecoration(
                  color: Colors.transparent,
                ),
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.black,
                  child: const Center(
                    child: Icon(
                      Icons.error_outline,
                      color: Colors.white,
                      size: 48,
                    ),
                  ),
                ),
                loadingBuilder: (context, event) => Container(
                  color: Colors.black,
                  child: Center(
                    child: CircularProgressIndicator(
                      value: event == null
                          ? 0
                          : event.cumulativeBytesLoaded /
                              event.expectedTotalBytes!,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 32),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    nomeArquivo,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    final colors = context.tfColors;
    final isAxiaTheme =
        colors.primary == ThemeService.axiaBlue ||
        colors.background == ThemeService.axiaOffWhite ||
        colors.textPrimary == ThemeService.axiaNavy;
    if (isAxiaTheme) {
      return false;
    }
    final hasTfExtension = theme.extension<TaskFlowThemeExtension>() != null;
    if (!hasTfExtension) {
      return ThemeService.getCurrentTheme() == AppTheme.light;
    }
    return true;
  }

  List<Widget> _buildAnexoActions(Anexo anexo, TFSemanticColors colors) {
    return [
      IconButton(
        icon: Icon(Icons.visibility, size: 20, color: colors.info),
        onPressed: () => _visualizarAnexo(anexo),
        tooltip: 'Visualizar',
      ),
      IconButton(
        icon: Icon(Icons.download, size: 20, color: colors.textSecondary),
        onPressed: () => _downloadAnexo(anexo),
        tooltip: 'Download',
      ),
      IconButton(
        icon: Icon(Icons.delete, size: 20, color: colors.danger),
        onPressed: () => _deleteAnexo(anexo),
        tooltip: 'Excluir',
      ),
    ];
  }

  Widget _buildLegacyAnexoTile(Anexo anexo, TFSemanticColors colors) {
    return ListTile(
      dense: true,
      leading: Icon(
        _getIconePorTipo(anexo.tipoArquivo),
        color: _getCorPorTipo(anexo.tipoArquivo),
        size: 24,
      ),
      title: Text(
        anexo.nomeArquivo,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(fontSize: 13, color: colors.textPrimary),
      ),
      subtitle: Text(
        AnexoService.formatarTamanho(anexo.tamanhoBytes),
        style: TextStyle(fontSize: 11, color: colors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: _buildAnexoActions(anexo, colors),
      ),
    );
  }

  Widget _buildCompactAnexoItem(
    BuildContext context,
    Anexo anexo,
    TFSemanticColors colors,
    TFSpacing spacing,
  ) {
    final typography = context.tfTypography;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.sm,
        spacing.sm,
        spacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: spacing.xxs),
                child: Icon(
                  _getIconePorTipo(anexo.tipoArquivo),
                  color: _getCorPorTipo(anexo.tipoArquivo),
                  size: 24,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: anexo.nomeArquivo,
                      triggerMode: TooltipTriggerMode.tap,
                      child: Text(
                        anexo.nomeArquivo,
                        softWrap: true,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: typography.bodyMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      AnexoService.formatarTamanho(anexo.tamanhoBytes),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: _buildAnexoActions(anexo, colors),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final typography = context.tfTypography;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: isClaro ? spacing.sm : 8,
            runSpacing: isClaro ? spacing.sm : 8,
            children: [
              Text(
                'Anexos',
                style: isClaro
                    ? typography.cardTitle.copyWith(color: colors.textPrimary)
                    : TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
              ),
              ElevatedButton.icon(
                onPressed: _isUploading ? null : _uploadArquivo,
                icon: _isUploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file, size: 18),
                label: Text(_isUploading ? 'Enviando...' : 'Adicionar arquivo'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1D4ED8)
                      : colors.primary,
                  foregroundColor: Colors.white,
                  padding: isClaro
                      ? EdgeInsets.symmetric(
                          horizontal: spacing.md,
                          vertical: spacing.sm,
                        )
                      : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: isClaro ? spacing.sm : 8),
        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else if (_anexos.isEmpty)
          Container(
            padding: EdgeInsets.all(isClaro ? spacing.lg : 16),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              borderRadius: isClaro ? radius.borderSm : BorderRadius.circular(8),
              border: Border.all(color: colors.borderDefault),
            ),
            child: Center(
              child: Text(
                'Nenhum arquivo anexado',
                textAlign: isClaro ? TextAlign.center : null,
                style: isClaro
                    ? typography.bodySmall.copyWith(
                        color: colors.textSecondary,
                      )
                    : TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
            ),
          )
        else ...[
          // Carrossel de preview para imagens e vídeos
          _buildCarrosselPreview(),
          SizedBox(height: isClaro ? spacing.sm : 8),
          // Lista de todos os anexos
          if (!isClaro)
            Container(
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.borderDefault),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _anexos.length,
                separatorBuilder: (ctx, _) {
                  final side = ActivityTableStyle.taskRowHorizontalBorder(ctx);
                  return Divider(
                    height: 1,
                    thickness: side.width,
                    color: side.color,
                  );
                },
                itemBuilder: (context, index) =>
                    _buildLegacyAnexoTile(_anexos[index], colors),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < TFBreakpoints.xs;
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final listMaxHeight =
                    isCompact && textScale > 1.2 ? 260.0 : 200.0;

                final listView = ListView.separated(
                  controller: isCompact ? _listScrollController : null,
                  shrinkWrap: true,
                  itemCount: _anexos.length,
                  separatorBuilder: (ctx, _) {
                    final side = ActivityTableStyle.taskRowHorizontalBorder(ctx);
                    return Divider(
                      height: 1,
                      thickness: side.width,
                      color: side.color,
                    );
                  },
                  itemBuilder: (context, index) {
                    final anexo = _anexos[index];
                    if (isCompact) {
                      return _buildCompactAnexoItem(
                        context,
                        anexo,
                        colors,
                        spacing,
                      );
                    }
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        _getIconePorTipo(anexo.tipoArquivo),
                        color: _getCorPorTipo(anexo.tipoArquivo),
                        size: 24,
                      ),
                      title: Tooltip(
                        message: anexo.nomeArquivo,
                        child: Text(
                          anexo.nomeArquivo,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      subtitle: Text(
                        AnexoService.formatarTamanho(anexo.tamanhoBytes),
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: _buildAnexoActions(anexo, colors),
                      ),
                    );
                  },
                );

                return Container(
                  constraints: BoxConstraints(maxHeight: listMaxHeight),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.borderDefault),
                    borderRadius: radius.borderSm,
                  ),
                  child: isCompact
                      ? Scrollbar(
                          controller: _listScrollController,
                          thumbVisibility: _anexos.length > 1,
                          child: listView,
                        )
                      : listView,
                );
              },
            ),
        ],
      ],
    );
  }
}

