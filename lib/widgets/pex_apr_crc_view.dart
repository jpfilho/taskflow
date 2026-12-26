import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:typed_data';
import '../models/task.dart';
import '../models/pex.dart';
import '../models/apr.dart';
import '../models/crc.dart';
import '../services/pex_service.dart';
import '../services/apr_service.dart';
import '../services/crc_service.dart';
import '../services/pdf_service.dart';
import '../services/pdf_share_service.dart';
import '../utils/file_export_helper.dart';
import 'common/pdf_share_dialog.dart';
import 'pex_form_dialog.dart';
import 'apr_form_dialog.dart';
import 'crc_form_dialog.dart';
import 'pex_view_dialog.dart';
import 'apr_view_dialog.dart';
import 'crc_view_dialog.dart';

class PEXAPRCRCView extends StatefulWidget {
  final Task task;
  final PDFService? pdfService;
  final PdfShareService? pdfShareService;
  final PdfExportBytesFn? exportBytesFn;

  const PEXAPRCRCView({
    super.key,
    required this.task,
    this.pdfService,
    this.pdfShareService,
    this.exportBytesFn,
  });

  @override
  State<PEXAPRCRCView> createState() => _PEXAPRCRCViewState();
}

class _PEXAPRCRCViewState extends State<PEXAPRCRCView> {
  final PEXService _pexService = PEXService();
  final APRService _aprService = APRService();
  final CRCService _crcService = CRCService();
  late final PDFService _pdfService = widget.pdfService ?? PDFService();

  PEX? _pex;
  APR? _apr;
  CRC? _crc;
  bool _isLoading = true;
  bool _isDownloadingPEX = false;
  bool _isDownloadingAPR = false;
  bool _isDownloadingCRC = false;

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  Future<void> _loadDocuments() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _pexService.getPEXByTaskId(widget.task.id),
        _aprService.getAPRByTaskId(widget.task.id),
        _crcService.getCRCByTaskId(widget.task.id),
      ]);

      if (mounted) {
        setState(() {
          _pex = results[0] as PEX?;
          _apr = results[1] as APR?;
          _crc = results[2] as CRC?;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Erro ao carregar documentos: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openPEXForm() async {
    final result = await showDialog<PEX>(
      context: context,
      builder: (context) => PEXFormDialog(
        task: widget.task,
        pex: _pex,
      ),
    );

    if (result != null) {
      await _loadDocuments();
    }
  }

  Future<void> _openAPRForm() async {
    final result = await showDialog<APR>(
      context: context,
      builder: (context) => APRFormDialog(
        task: widget.task,
        apr: _apr,
      ),
    );

    if (result != null) {
      await _loadDocuments();
    }
  }

  Future<void> _openCRCForm() async {
    final result = await showDialog<CRC>(
      context: context,
      builder: (context) => CRCFormDialog(
        task: widget.task,
        crc: _crc,
      ),
    );

    if (result != null) {
      await _loadDocuments();
    }
  }

  Future<void> _viewPEX() async {
    if (_pex == null) return;
    await showDialog(
      context: context,
      builder: (context) => PEXViewDialog(pex: _pex!, task: widget.task),
    );
  }

  Future<void> _viewAPR() async {
    if (_apr == null) return;
    await showDialog(
      context: context,
      builder: (context) => APRViewDialog(apr: _apr!, task: widget.task),
    );
  }

  Future<void> _viewCRC() async {
    if (_crc == null) return;
    await showDialog(
      context: context,
      builder: (context) => CRCViewDialog(crc: _crc!, task: widget.task),
    );
  }

  Future<void> _downloadPEX({bool share = false}) async {
    if (_pex == null || _isDownloadingPEX) return;
    setState(() => _isDownloadingPEX = true);
    try {
      final pdfBytes = await _pdfService.generatePEXPDF(_pex!, widget.task);
      final identifier = (_pex!.numeroPex ?? '').trim();
      await _exportOrShareDocumentPdf(
        pdfBytes: pdfBytes,
        documentType: 'PEX',
        identifier: identifier,
        share: share,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingPEX = false);
      }
    }
  }

  Future<void> _downloadAPR({bool share = false}) async {
    if (_apr == null || _isDownloadingAPR) return;
    setState(() => _isDownloadingAPR = true);
    try {
      final pdfBytes = await _pdfService.generateAPRPDF(_apr!, widget.task);
      final identifier = (_apr!.numeroApr ?? '').trim();
      await _exportOrShareDocumentPdf(
        pdfBytes: pdfBytes,
        documentType: 'APR',
        identifier: identifier,
        share: share,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingAPR = false);
      }
    }
  }

  Future<void> _downloadCRC({bool share = false}) async {
    if (_crc == null || _isDownloadingCRC) return;
    setState(() => _isDownloadingCRC = true);
    try {
      final pdfBytes = await _pdfService.generateCRCPDF(_crc!, widget.task);
      final identifier = (_crc!.numeroCrc ?? '').trim();
      await _exportOrShareDocumentPdf(
        pdfBytes: pdfBytes,
        documentType: 'CRC',
        identifier: identifier,
        share: share,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingCRC = false);
      }
    }
  }

  Future<void> _exportOrShareDocumentPdf({
    required Uint8List pdfBytes,
    required String documentType,
    required String identifier,
    required bool share,
  }) async {
    if (!mounted) return;
    final slug = (identifier.isNotEmpty ? identifier : widget.task.id)
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final ts = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = '${documentType}_${slug}_$ts.pdf';

    final sharePayload = PdfSharePayload(
      bytes: pdfBytes,
      filename: fileName,
      title: identifier.isNotEmpty
          ? '$documentType $identifier — ${widget.task.tarefa}'
          : '$documentType — ${widget.task.tarefa}',
      subject: 'Relatório PDF ($documentType) - ${widget.task.tarefa}',
      summary: PdfShareService.buildDocumentSummary(
        documentType: documentType,
        identifier: identifier,
        taskTitle: widget.task.tarefa,
        filename: fileName,
      ),
    );
    final shareService = widget.pdfShareService ??
        PdfShareService(exportBytesFn: widget.exportBytesFn);

    if (share) {
      await PdfShareDialog.show(
        context,
        payload: sharePayload,
        service: shareService,
      );
      return;
    }

    final exportFn = widget.exportBytesFn ?? FileExportHelper.exportBytes;
    final result = await exportFn(
      bytes: pdfBytes,
      filename: fileName,
      mimeType: 'application/pdf',
      subject: 'Relatório PDF ($documentType) - ${widget.task.tarefa}',
    );
    if (!mounted) return;

    if (result.success) {
      await FileExportHelper.showExportSuccessDialog(
        context,
        result,
        formatName: 'PDF',
        pdfSharePayload: sharePayload,
        pdfShareService: shareService,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erro ao exportar PDF: ${result.errorMessage ?? 'Falha desconhecida'}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDocumentCard(
          title: 'PEX - Planejamento Executivo',
          icon: Icons.description,
          hasDocument: _pex != null,
          status: _pex?.status,
          onCreate: _openPEXForm,
          onView: _viewPEX,
          onDownload: () => _downloadPEX(share: false),
          onShare: () => _downloadPEX(share: true),
          isDownloading: _isDownloadingPEX,
        ),
        const SizedBox(height: 8),
        _buildDocumentCard(
          title: 'APR - Análise Preliminar de Risco',
          icon: Icons.warning,
          hasDocument: _apr != null,
          status: _apr?.status,
          onCreate: _openAPRForm,
          onView: _viewAPR,
          onDownload: () => _downloadAPR(share: false),
          onShare: () => _downloadAPR(share: true),
          isDownloading: _isDownloadingAPR,
        ),
        const SizedBox(height: 8),
        _buildDocumentCard(
          title: 'CRC - Controle de Pontos Críticos',
          icon: Icons.check_circle,
          hasDocument: _crc != null,
          status: _crc?.status,
          onCreate: _openCRCForm,
          onView: _viewCRC,
          onDownload: () => _downloadCRC(share: false),
          onShare: () => _downloadCRC(share: true),
          isDownloading: _isDownloadingCRC,
        ),
      ],
    );
  }

  Widget _buildDocumentCard({
    required String title,
    required IconData icon,
    required bool hasDocument,
    String? status,
    required VoidCallback onCreate,
    required VoidCallback onView,
    required VoidCallback? onDownload,
    required VoidCallback? onShare,
    bool isDownloading = false,
  }) {
    Color statusColor = Colors.grey;
    String statusText = 'Não criado';
    
    if (hasDocument && status != null) {
      switch (status) {
        case 'rascunho':
          statusColor = Colors.orange;
          statusText = 'Rascunho';
          break;
        case 'aprovado':
          statusColor = Colors.blue;
          statusText = 'Aprovado';
          break;
        case 'em_execucao':
          statusColor = Colors.purple;
          statusText = 'Em Execução';
          break;
        case 'concluido':
          statusColor = Colors.green;
          statusText = 'Concluído';
          break;
      }
    }

    return Card(
      child: ListTile(
        leading: Icon(icon, color: statusColor),
        title: Text(title),
        subtitle: Text(statusText),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasDocument) ...[
              IconButton(
                icon: const Icon(Icons.visibility),
                tooltip: 'Visualizar',
                onPressed: onView,
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Compartilhar PDF',
                onPressed: isDownloading ? null : onShare,
              ),
              IconButton(
                icon: isDownloading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download),
                tooltip: 'Download PDF',
                onPressed: isDownloading ? null : onDownload,
              ),
            ],
            IconButton(
              icon: Icon(hasDocument ? Icons.edit : Icons.add),
              tooltip: hasDocument ? 'Editar' : 'Criar',
              onPressed: onCreate,
            ),
          ],
        ),
      ),
    );
  }
}
