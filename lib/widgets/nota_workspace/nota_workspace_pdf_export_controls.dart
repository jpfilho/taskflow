import 'package:flutter/material.dart';

import '../../design_system/taskflow_design_system.dart';

class NotaWorkspacePdfExportButton extends StatelessWidget {
  const NotaWorkspacePdfExportButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    required this.gerando,
    this.rotuloGerando,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final bool gerando;
  final String? rotuloGerando;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      onPressed: onPressed,
      icon: gerando
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.picture_as_pdf_outlined),
      label: Text(gerando ? (rotuloGerando ?? 'Gerando PDF...') : 'Exportar PDF'),
    ),
  );
}

class NotaWorkspacePdfShareButton extends StatelessWidget {
  const NotaWorkspacePdfShareButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    required this.gerando,
    this.rotuloGerando,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final bool gerando;
  final String? rotuloGerando;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      onPressed: onPressed,
      icon: gerando
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.share_outlined),
      label: Text(gerando ? (rotuloGerando ?? 'Preparando PDF...') : 'Compartilhar PDF'),
    ),
  );
}

class NotaWorkspacePdfExportErrorBanner extends StatelessWidget {
  const NotaWorkspacePdfExportErrorBanner({
    super.key,
    required this.mensagem,
    required this.onClose,
    required this.onRetry,
  });

  final String mensagem;
  final VoidCallback onClose;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    return Semantics(
      liveRegion: true,
      child: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: colors.dangerBackground,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: colors.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mensagem,
                    style: TextStyle(color: colors.textPrimary),
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar aviso',
                  onPressed: onClose,
                  icon: Icon(Icons.close, color: colors.textPrimary),
                ),
              ],
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}
