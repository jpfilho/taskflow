import 'package:flutter/material.dart';

import '../../design_system/foundations/tf_radius.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../services/pdf_share_service.dart';
import '../../utils/clipboard_helper.dart';

/// Modal reutilizável para compartilhar um relatório PDF por aplicativos nativos,
/// WhatsApp, E-mail, cópia do resumo ou download do arquivo.
class PdfShareDialog extends StatefulWidget {
  const PdfShareDialog({
    super.key,
    required this.payload,
    this.service = const PdfShareService(),
    this.copyTextFn,
  });

  final PdfSharePayload payload;
  final PdfShareService service;
  final Future<bool> Function(String text)? copyTextFn;

  /// Abre o modal de compartilhamento de relatório PDF.
  static Future<void> show(
    BuildContext context, {
    required PdfSharePayload payload,
    PdfShareService service = const PdfShareService(),
    Future<bool> Function(String text)? copyTextFn,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PdfShareDialog(
        payload: payload,
        service: service,
        copyTextFn: copyTextFn,
      ),
    );
  }

  @override
  State<PdfShareDialog> createState() => _PdfShareDialogState();
}

enum _FeedbackTone { info, success, danger }

class _PdfShareDialogState extends State<PdfShareDialog> {
  late PdfSharePayload _payload;
  bool _checkingNative = true;
  bool _canShareNative = false;
  String? _busyAction;
  String? _feedbackMessage;
  _FeedbackTone _feedbackTone = _FeedbackTone.info;
  bool _showSummaryPreview = false;

  @override
  void initState() {
    super.initState();
    _payload = widget.payload.copyWith(
      filename: PdfShareService.sanitizePdfFilename(widget.payload.filename),
    );
    _detectNativeCapability();
  }

  Future<void> _detectNativeCapability() async {
    try {
      final supported = await widget.service.canShareNativeFile(_payload);
      if (!mounted) return;
      setState(() {
        _canShareNative = supported;
        _checkingNative = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _canShareNative = false;
        _checkingNative = false;
      });
    }
  }

  TaskFlowThemeExtension _resolveThemeExt(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark
        ? TaskFlowThemeExtension.dark()
        : TaskFlowThemeExtension.light();
  }

  Rect? _shareOriginFromContext() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return null;
    final offset = renderBox.localToGlobal(Offset.zero);
    return offset & renderBox.size;
  }

  Future<void> _handleNativeShare() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'native';
      _feedbackMessage = null;
    });
    final res = await widget.service.shareNativeFile(
      _payload,
      sharePositionOrigin: _shareOriginFromContext(),
    );
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      if (res.localFilePath != null) {
        _payload = _payload.copyWith(localFilePath: res.localFilePath);
      }
      if (res.status == PdfShareStatus.cancelled) {
        _feedbackMessage = res.message;
        _feedbackTone = _FeedbackTone.info;
      } else if (res.isSuccess) {
        _feedbackMessage = res.message;
        _feedbackTone = _FeedbackTone.success;
      } else {
        _feedbackMessage = res.message;
        _feedbackTone = _FeedbackTone.danger;
      }
    });
  }

  Future<void> _handleWhatsApp() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'whatsapp';
      _feedbackMessage = null;
    });
    final res = await widget.service.shareViaWhatsApp(_payload);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      if (res.downloadedPdf || res.localFilePath != null) {
        _payload = _payload.copyWith(
          alreadyDownloaded: _payload.alreadyDownloaded || res.downloadedPdf,
          localFilePath: res.localFilePath ?? _payload.localFilePath,
        );
      }
      _feedbackMessage = res.message;
      _feedbackTone =
          res.isSuccess ? _FeedbackTone.success : _FeedbackTone.danger;
    });
  }

  Future<void> _handleEmailDraftEml() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'eml';
      _feedbackMessage = null;
    });
    final res = await widget.service.downloadEmailDraftWithAttachment(_payload);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      _feedbackMessage = res.message;
      _feedbackTone =
          res.isSuccess ? _FeedbackTone.success : _FeedbackTone.danger;
    });
  }

  Future<void> _handleEmail() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'email';
      _feedbackMessage = null;
    });
    final res = await widget.service.shareViaEmail(_payload);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      if (res.downloadedPdf || res.localFilePath != null) {
        _payload = _payload.copyWith(
          alreadyDownloaded: _payload.alreadyDownloaded || res.downloadedPdf,
          localFilePath: res.localFilePath ?? _payload.localFilePath,
        );
      }
      _feedbackMessage = res.message;
      _feedbackTone =
          res.isSuccess ? _FeedbackTone.success : _FeedbackTone.danger;
    });
  }

  Future<void> _handleCopySummary() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'copy';
      _feedbackMessage = null;
    });
    final copyFn = widget.copyTextFn ?? ClipboardHelper.copy;
    final ok = await copyFn(_payload.summary);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      _feedbackMessage = ok
          ? 'Resumo copiado! Cole no WhatsApp, E-mail, Teams ou Telegram e anexe o PDF.'
          : 'Não foi possível copiar o resumo para a área de transferência.';
      _feedbackTone = ok ? _FeedbackTone.success : _FeedbackTone.danger;
    });
  }

  Future<void> _handleDownloadCompanionFiles() async {
    if (_busyAction != null || _payload.companionFiles.isEmpty) return;
    setState(() {
      _busyAction = 'companion';
      _feedbackMessage = null;
    });
    final count = await widget.service.downloadCompanionFiles(_payload);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      if (count > 0) {
        _payload = _payload.copyWith(companionFilesDownloaded: true);
        _feedbackMessage =
            '$count arquivo(s) de mídia original baixado(s) para reprodução ou envio direto.';
        _feedbackTone = _FeedbackTone.success;
      } else {
        _feedbackMessage =
            'Não foi possível baixar os arquivos de mídia complementares.';
        _feedbackTone = _FeedbackTone.danger;
      }
    });
  }

  Future<void> _handleDownloadPdf() async {
    if (_busyAction != null) return;
    setState(() {
      _busyAction = 'download';
      _feedbackMessage = null;
    });
    final res = await widget.service.downloadPdf(_payload);
    if (!mounted) return;
    setState(() {
      _busyAction = null;
      if (res.success) {
        _payload = _payload.copyWith(
          alreadyDownloaded: true,
          localFilePath: res.localFilePath ?? _payload.localFilePath,
        );
        _feedbackMessage = res.browserDownloadRequested
            ? 'Download solicitado para ${_payload.filename}. Confira na pasta Downloads do navegador.'
            : 'PDF salvo em ${res.pathOrLocation}.';
        _feedbackTone = _FeedbackTone.success;
      } else {
        _feedbackMessage = res.errorMessage ??
            'Não foi possível baixar o arquivo PDF. Tente novamente.';
        _feedbackTone = _FeedbackTone.danger;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ext = _resolveThemeExt(context);
    final colors = ext.colors;
    final typography = ext.typography;
    final spacing = ext.spacing;
    final borders = ext.borders;
    final sizeLabel = PdfShareService.formatFileSize(_payload.bytes.length);

    return Dialog(
      key: const ValueKey('pdf-share-dialog'),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: TFRadius.borderRadiusLg,
        side: borders.sideSubtle(colors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.infoBackground,
                      borderRadius: TFRadius.borderRadiusMd,
                      border: borders.allSubtle(colors.borderSubtle),
                    ),
                    child: Icon(
                      Icons.share_outlined,
                      color: colors.primary,
                      size: 20,
                    ),
                  ),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Compartilhar Relatório PDF',
                          style: typography.sectionTitle.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: spacing.xs),
                        Text(
                          _payload.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: typography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: colors.textSecondary),
                  ),
                ],
              ),
              SizedBox(height: spacing.md),

              // Identificação do arquivo PDF
              Container(
                padding: EdgeInsets.all(spacing.md),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: TFRadius.borderRadiusMd,
                  border: borders.allSubtle(colors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      color: colors.danger,
                      size: 22,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _payload.filename,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: typography.labelMedium.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'PDF • $sizeLabel${_payload.alreadyDownloaded ? ' • Download já solicitado' : ''}',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_payload.companionFiles.isNotEmpty) ...[
                SizedBox(height: spacing.sm),
                Container(
                  key: const ValueKey('pdf-share-companion-card'),
                  padding: EdgeInsets.all(spacing.md),
                  decoration: BoxDecoration(
                    color: colors.infoBackground,
                    borderRadius: TFRadius.borderRadiusMd,
                    border: Border.all(color: colors.info),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.videocam_outlined,
                            color: colors.primary,
                            size: 20,
                          ),
                          SizedBox(width: spacing.xs),
                          Expanded(
                            child: Text(
                              'Mídia original anexada (${_payload.companionFiles.length})',
                              style: typography.labelMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _payload.companionFiles
                            .map(
                              (f) =>
                                  '${f.filename} (${PdfShareService.formatFileSize(f.bytes.length)})',
                            )
                            .join(', '),
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'O quadro visual já consta no PDF, e o vídeo/mídia original será anexado automaticamente no E-mail (.eml), compartilhamento nativo ou baixado junto no WhatsApp/E-mail.',
                        style: typography.caption.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      SizedBox(height: spacing.sm),
                      OutlinedButton.icon(
                        key: const ValueKey('pdf-share-download-companion-btn'),
                        onPressed: _busyAction == null
                            ? _handleDownloadCompanionFiles
                            : null,
                        icon: _busyAction == 'companion'
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primary,
                                ),
                              )
                            : const Icon(Icons.movie_outlined, size: 18),
                        label: Text(
                          _payload.companionFiles.length == 1
                              ? 'Baixar mídia original (${_payload.companionFiles.first.filename})'
                              : 'Baixar mídias originais (${_payload.companionFiles.length})',
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(44, 40),
                          foregroundColor: colors.textPrimary,
                          side: BorderSide(color: colors.borderDefault),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: spacing.md),

              // Canais de compartilhamento
              if (_canShareNative && !_checkingNative) ...[
                _ShareActionTile(
                  key: const ValueKey('pdf-share-native-button'),
                  icon: Icons.ios_share_rounded,
                  title: 'Compartilhar arquivo PDF (Anexado)',
                  subtitle:
                      'Abre o menu do sistema (Edge/Windows, Safari, Android, iOS) com o PDF já anexado para WhatsApp, Outlook, Teams e outros',
                  isPrimary: true,
                  loading: _busyAction == 'native',
                  enabled: _busyAction == null,
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  borders: borders,
                  onTap: _handleNativeShare,
                ),
                SizedBox(height: spacing.sm),
              ],

              _ShareActionTile(
                key: const ValueKey('pdf-share-eml-button'),
                icon: Icons.attach_email_outlined,
                title: 'Abrir E-mail com PDF anexado (.eml)',
                subtitle:
                    'Gera rascunho de e-mail para Outlook / Mail com assunto, resumo e PDF já anexado (sem link e sem servidor)',
                isPrimary: !_canShareNative,
                loading: _busyAction == 'eml',
                enabled: _busyAction == null,
                colors: colors,
                typography: typography,
                spacing: spacing,
                borders: borders,
                onTap: _handleEmailDraftEml,
              ),
              SizedBox(height: spacing.sm),

              _ShareActionTile(
                key: const ValueKey('pdf-share-whatsapp-button'),
                icon: Icons.chat_outlined,
                title: 'Enviar por WhatsApp',
                subtitle: _canShareNative
                    ? 'Abre o WhatsApp com o resumo pronto (para enviar o PDF anexado direto, use o botão acima)'
                    : 'Baixa o PDF no dispositivo e abre o WhatsApp com o resumo pronto para anexar',
                loading: _busyAction == 'whatsapp',
                enabled: _busyAction == null,
                colors: colors,
                typography: typography,
                spacing: spacing,
                borders: borders,
                onTap: _handleWhatsApp,
              ),
              SizedBox(height: spacing.sm),

              _ShareActionTile(
                key: const ValueKey('pdf-share-email-button'),
                icon: Icons.mail_outline_rounded,
                title: 'Enviar por E-mail',
                subtitle: _canShareNative
                    ? 'Abre seu app de e-mail com assunto e resumo preenchidos'
                    : 'Baixa o PDF no dispositivo e abre seu app de e-mail com assunto e resumo prontos para anexar',
                loading: _busyAction == 'email',
                enabled: _busyAction == null,
                colors: colors,
                typography: typography,
                spacing: spacing,
                borders: borders,
                onTap: _handleEmail,
              ),
              SizedBox(height: spacing.sm),

              // Ações rápidas secundárias (Copiar resumo + Baixar PDF)
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('pdf-share-copy-button'),
                    onPressed: _busyAction == null ? _handleCopySummary : null,
                    icon: _busyAction == 'copy'
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primary,
                            ),
                          )
                        : const Icon(Icons.copy_outlined, size: 18),
                    label: const Text('Copiar resumo'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: colors.textPrimary,
                      side: BorderSide(color: colors.borderDefault),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('pdf-share-download-button'),
                    onPressed: _busyAction == null ? _handleDownloadPdf : null,
                    icon: _busyAction == 'download'
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primary,
                            ),
                          )
                        : const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Baixar PDF'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: colors.textPrimary,
                      side: BorderSide(color: colors.borderDefault),
                    ),
                  ),
                ],
              ),

              // Feedback inline acessível
              if (_feedbackMessage != null) ...[
                SizedBox(height: spacing.md),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: const ValueKey('pdf-share-feedback-banner'),
                    padding: EdgeInsets.all(spacing.md),
                    decoration: BoxDecoration(
                      color: switch (_feedbackTone) {
                        _FeedbackTone.success => colors.successBackground,
                        _FeedbackTone.danger => colors.dangerBackground,
                        _FeedbackTone.info => colors.infoBackground,
                      },
                      borderRadius: TFRadius.borderRadiusMd,
                      border: Border.all(
                        color: switch (_feedbackTone) {
                          _FeedbackTone.success => colors.success,
                          _FeedbackTone.danger => colors.danger,
                          _FeedbackTone.info => colors.info,
                        },
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          switch (_feedbackTone) {
                            _FeedbackTone.success =>
                              Icons.check_circle_outline_rounded,
                            _FeedbackTone.danger => Icons.error_outline_rounded,
                            _FeedbackTone.info => Icons.info_outline_rounded,
                          },
                          size: 18,
                          color: switch (_feedbackTone) {
                            _FeedbackTone.success => colors.success,
                            _FeedbackTone.danger => colors.danger,
                            _FeedbackTone.info => colors.info,
                          },
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Text(
                            _feedbackMessage!,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // Pré-visualização opcional do texto que será enviado
              SizedBox(height: spacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('pdf-share-toggle-preview-button'),
                  onPressed: () {
                    setState(() => _showSummaryPreview = !_showSummaryPreview);
                  },
                  icon: Icon(
                    _showSummaryPreview
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _showSummaryPreview
                        ? 'Ocultar texto do resumo'
                        : 'Ver texto que será enviado',
                  ),
                ),
              ),
              if (_showSummaryPreview) ...[
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(spacing.md),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: TFRadius.borderRadiusSm,
                    border: borders.allSubtle(colors.borderSubtle),
                  ),
                  child: SelectableText(
                    _payload.summary,
                    style: typography.caption.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],

              SizedBox(height: spacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                  ),
                  child: const Text('Fechar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShareActionTile extends StatelessWidget {
  const _ShareActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.loading,
    required this.enabled,
    required this.colors,
    required this.typography,
    required this.spacing,
    required this.borders,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;
  final bool enabled;
  final bool isPrimary;
  final dynamic colors;
  final dynamic typography;
  final dynamic spacing;
  final dynamic borders;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isPrimary ? colors.primary : colors.surfaceSecondary;
    final fgColor = isPrimary ? colors.primaryForeground : colors.textPrimary;
    final subColor = isPrimary
        ? (colors.primaryForeground as Color).withValues(alpha: 0.88)
        : colors.textSecondary;
    final iconBg = isPrimary
        ? (colors.primaryForeground as Color).withValues(alpha: 0.16)
        : colors.surface;

    return Semantics(
      button: true,
      enabled: enabled,
      label: title,
      child: Material(
        color: bgColor,
        borderRadius: TFRadius.borderRadiusMd,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: TFRadius.borderRadiusMd,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: TFRadius.borderRadiusMd,
              border: isPrimary
                  ? null
                  : borders.allSubtle(colors.borderDefault),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: TFRadius.borderRadiusSm,
                  ),
                  child: loading
                      ? Padding(
                          padding: const EdgeInsets.all(8),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: fgColor,
                          ),
                        )
                      : Icon(icon, color: fgColor, size: 20),
                ),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: typography.labelMedium.copyWith(
                          color: fgColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: typography.caption.copyWith(
                          color: subColor,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: spacing.xs),
                Icon(
                  Icons.chevron_right_rounded,
                  color: subColor,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
