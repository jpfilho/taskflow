import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart' hide Border;
import 'package:flutter/material.dart';
import '../services/pdf_share_service.dart';
import '../widgets/common/pdf_share_dialog.dart';
import 'clipboard_helper.dart';
import 'export_result.dart';
import 'file_export_stub.dart'
    if (dart.library.html) 'file_export_web.dart'
    if (dart.library.io) 'file_export_io.dart' as platform_impl;

export 'export_result.dart';

/// Helper multiplataforma para exportação de arquivos (Web, macOS, Windows, Linux, Android, iOS).
class FileExportHelper {
  /// Salva e exporta bytes (Excel, PDF, binários) para a plataforma atual.
  static Future<ExportResult> exportBytes({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    String? subject,
  }) async {
    return platform_impl.exportBytesPlatform(
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
      subject: subject,
    );
  }

  /// Salva e exporta strings (CSV, texto, JSON) para a plataforma atual.
  static Future<ExportResult> exportString({
    required String content,
    required String filename,
    required String mimeType,
    String? subject,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    return exportBytes(
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
      subject: subject,
    );
  }

  /// Abre o arquivo exportado localmente no sistema operacional.
  static Future<void> openFile(String filePath) async {
    await platform_impl.openExportedFile(filePath);
  }

  /// Exibe o resultado confirmado pela plataforma ou o pedido ao navegador.
  static Future<void> showExportSuccessDialog(
    BuildContext context,
    ExportResult result, {
    int? itemsCount,
    String? formatName,
    PdfSharePayload? pdfSharePayload,
    PdfShareService? pdfShareService,
  }) async {
    if (!context.mounted) return;

    final sharePayload = pdfSharePayload?.copyWith(
      alreadyDownloaded: true,
      localFilePath: result.localFilePath ?? pdfSharePayload.localFilePath,
    );

    if (result.browserDownloadRequested) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.download_outlined),
          title: const Text('Download solicitado'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'O navegador gerencia o salvamento. Confira o status nos downloads.',
              ),
              const SizedBox(height: 16),
              const Text('Nome sugerido'),
              SelectableText(result.filename),
            ],
          ),
          actions: [
            if (sharePayload != null)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  PdfShareDialog.show(
                    context,
                    payload: sharePayload,
                    service: pdfShareService ?? const PdfShareService(),
                  );
                },
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Compartilhar PDF'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline, color: Colors.green, size: 28),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Exportação Concluída',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (itemsCount != null) ...[
              Text(
                '$itemsCount atividade${itemsCount != 1 ? 's' : ''} exportada${itemsCount != 1 ? 's' : ''} com sucesso no formato ${formatName ?? ''}.',
                style: TextStyle(
                  color: isDark ? Colors.grey[300] : Colors.grey[800],
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[900] : Colors.grey[100],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? Colors.grey[800]! : Colors.grey[300]!,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.insert_drive_file_outlined, size: 16, color: Colors.blue),
                      const SizedBox(width: 6),
                      const Text(
                        'Nome do arquivo:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    result.filename,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.folder_open_outlined, size: 16, color: Colors.orange),
                      const SizedBox(width: 6),
                      const Text(
                        'Local de salvamento:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    result.pathOrLocation,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey[400] : Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (result.localFilePath != null)
            TextButton.icon(
              onPressed: () {
                ClipboardHelper.copyAndNotify(
                  dialogContext,
                  result.localFilePath!,
                  successMessage: 'Caminho do arquivo copiado!',
                );
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copiar Caminho'),
            ),
          if (sharePayload != null)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                PdfShareDialog.show(
                  context,
                  payload: sharePayload,
                  service: pdfShareService ?? const PdfShareService(),
                );
              },
              icon: const Icon(Icons.share_outlined, size: 18),
              label: const Text('Compartilhar PDF'),
            ),
          if (result.canOpenFile && result.localFilePath != null)
            ElevatedButton.icon(
              onPressed: () {
                openFile(result.localFilePath!);
              },
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Abrir Arquivo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[700],
                foregroundColor: Colors.white,
              ),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Gera bytes de uma planilha Excel (.xlsx) a partir de cabeçalhos e linhas.
  static Uint8List buildExcelBytes({
    required List<String> headers,
    required List<List<String>> rows,
    String headerBgHex = '#1E3A8A',
  }) {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: headerBgHex,
      fontColorHex: '#FFFFFF',
    );

    for (int col = 0; col < headers.length; col++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0),
      );
      cell.value = headers[col];
      cell.cellStyle = headerStyle;
    }

    for (int i = 0; i < rows.length; i++) {
      final rowValues = rows[i];
      for (int col = 0; col < rowValues.length; col++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: col, rowIndex: i + 1),
        );
        cell.value = rowValues[col];
      }
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw Exception('Falha ao codificar dados para Excel.');
    }
    return Uint8List.fromList(encoded);
  }

  /// Gera bytes CSV (UTF-8 com BOM e separador ';') compatível com Excel PT-BR.
  static Uint8List buildCsvBytes({
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    String escapeCsv(String v) => '"${v.replaceAll('"', '""')}"';
    final buffer = StringBuffer()..write('\uFEFF');
    buffer.writeln(headers.map(escapeCsv).join(';'));
    for (final row in rows) {
      buffer.writeln(row.map(escapeCsv).join(';'));
    }
    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }

  /// Abre diálogo para escolher Excel (.xlsx) ou CSV (.csv) e exporta a tabela.
  static Future<void> exportTabularDialog(
    BuildContext context, {
    required String title,
    required String filePrefix,
    required String itemLabel,
    required String emptyMessage,
    required String subject,
    required List<String> headers,
    required List<List<String>> rows,
  }) async {
    if (rows.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(emptyMessage),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    final formato = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.file_download_outlined, color: Colors.blue),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: Text(
          'Escolha o formato para exportar ${rows.length} $itemLabel:',
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, 'CSV'),
            icon: const Icon(Icons.table_chart, size: 20),
            label: const Text('CSV (.csv)'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, 'Excel'),
            icon: const Icon(Icons.table_view, size: 20),
            label: const Text('Excel (.xlsx)'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );

    if (formato == null || !context.mounted) return;

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gerando arquivo $formato...'),
          duration: const Duration(seconds: 2),
        ),
      );

      final now = DateTime.now();
      final ts =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';

      final isExcel = formato == 'Excel';
      final bytes = isExcel
          ? buildExcelBytes(headers: headers, rows: rows)
          : buildCsvBytes(headers: headers, rows: rows);
      final filename = isExcel ? '${filePrefix}_$ts.xlsx' : '${filePrefix}_$ts.csv';
      final mimeType = isExcel
          ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
          : 'text/csv;charset=utf-8';

      final result = await exportBytes(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
        subject: '$subject ($formato)',
      );

      if (!context.mounted) return;

      if (result.success) {
        await showExportSuccessDialog(
          context,
          result,
          itemsCount: rows.length,
          formatName: isExcel ? 'Excel (.xlsx)' : 'CSV (.csv)',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao exportar arquivo: ${result.errorMessage ?? 'Falha desconhecida'}',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao exportar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
