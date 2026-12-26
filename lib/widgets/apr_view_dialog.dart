import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/task.dart';
import '../models/apr.dart';
import '../services/pdf_service.dart';
import '../services/pdf_share_service.dart';
import '../utils/file_export_helper.dart';
import 'common/pdf_share_dialog.dart';

class APRViewDialog extends StatefulWidget {
  final APR apr;
  final Task task;
  final PDFService? pdfService;
  final PdfShareService? pdfShareService;
  final PdfExportBytesFn? exportBytesFn;

  const APRViewDialog({
    super.key,
    required this.apr,
    required this.task,
    this.pdfService,
    this.pdfShareService,
    this.exportBytesFn,
  });

  @override
  State<APRViewDialog> createState() => _APRViewDialogState();
}

class _APRViewDialogState extends State<APRViewDialog> {
  late final PDFService _pdfService = widget.pdfService ?? PDFService();
  bool _isGeneratingPDF = false;
  bool _isSharingPDF = false;

  Future<void> _exportToPDF({bool share = false}) async {
    if (_isGeneratingPDF) return;
    setState(() {
      _isGeneratingPDF = true;
      _isSharingPDF = share;
    });
    try {
      final pdfBytes = await _pdfService.generateAPRPDF(widget.apr, widget.task);
      final identifier = (widget.apr.numeroApr ?? '').trim();
      final slug = (identifier.isNotEmpty ? identifier : widget.task.id)
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final ts = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final fileName = 'APR_${slug}_$ts.pdf';

      if (!mounted) return;

      final sharePayload = PdfSharePayload(
        bytes: pdfBytes,
        filename: fileName,
        title: identifier.isNotEmpty
            ? 'APR $identifier — ${widget.task.tarefa}'
            : 'APR — ${widget.task.tarefa}',
        subject: 'Relatório PDF (APR) - ${widget.task.tarefa}',
        summary: PdfShareService.buildDocumentSummary(
          documentType: 'APR',
          identifier: identifier,
          taskTitle: widget.task.tarefa,
          filename: fileName,
        ),
      );
      final shareService = widget.pdfShareService ??
          PdfShareService(exportBytesFn: widget.exportBytesFn);

      if (share) {
        setState(() => _isGeneratingPDF = false);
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
        subject: 'APR - Análise Preliminar de Risco (${widget.task.tarefa})',
      );

      if (!mounted) return;
      setState(() => _isGeneratingPDF = false);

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
      if (mounted && _isGeneratingPDF) {
        setState(() => _isGeneratingPDF = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    
    return Dialog(
      child: SizedBox(
        width: isMobile ? double.infinity : 900,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFF1E3A5F),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(8),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning, color: Colors.white),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'APR - Análise Preliminar de Risco',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoCard('Informações Gerais', [
                      _buildInfoRow('Número APR', widget.apr.numeroApr ?? '-'),
                      _buildInfoRow(
                        'Data de Elaboração',
                        widget.apr.dataElaboracao != null
                            ? DateFormat('dd/MM/yyyy').format(widget.apr.dataElaboracao!)
                            : '-',
                      ),
                      _buildInfoRow('Responsável', widget.apr.responsavelElaboracao ?? '-'),
                      _buildInfoRow('Aprovador', widget.apr.aprovador ?? '-'),
                      _buildInfoRow(
                        'Data de Aprovação',
                        widget.apr.dataAprovacao != null
                            ? DateFormat('dd/MM/yyyy').format(widget.apr.dataAprovacao!)
                            : '-',
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('Dados da Atividade', [
                      _buildInfoRow('Atividade', widget.apr.atividade ?? '-'),
                      _buildInfoRow('Local de Execução', widget.apr.localExecucao ?? '-'),
                      _buildInfoRow(
                        'Data de Execução',
                        widget.apr.dataExecucao != null
                            ? DateFormat('dd/MM/yyyy').format(widget.apr.dataExecucao!)
                            : '-',
                      ),
                      _buildInfoRow('Equipe Executora', widget.apr.equipeExecutora ?? '-'),
                      _buildInfoRow('Coordenador', widget.apr.coordenadorAtividade ?? '-'),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('Análise de Riscos', [
                      _buildInfoRow('Riscos Identificados', widget.apr.riscosIdentificados ?? '-', isMultiline: true),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('Medidas de Controle', [
                      _buildInfoRow('Medidas de Controle', widget.apr.medidasControle ?? '-', isMultiline: true),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('EPIs e Permissões', [
                      _buildInfoRow('EPIs Necessários', widget.apr.episNecessarios ?? '-', isMultiline: true),
                      _buildInfoRow('Permissões Necessárias', widget.apr.permissoesNecessarias ?? '-', isMultiline: true),
                      _buildInfoRow('Autorizações Necessárias', widget.apr.autorizacoesNecessarias ?? '-', isMultiline: true),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('Procedimentos de Emergência', [
                      _buildInfoRow('Procedimentos', widget.apr.procedimentosEmergencia ?? '-', isMultiline: true),
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoCard('Observações', [
                      _buildInfoRow('Observações', widget.apr.observacoes ?? '-', isMultiline: true),
                    ]),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(8),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _isGeneratingPDF
                        ? null
                        : () => _exportToPDF(share: true),
                    icon: _isGeneratingPDF && _isSharingPDF
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.share_outlined),
                    label: Text(
                      _isGeneratingPDF && _isSharingPDF
                          ? 'Preparando PDF...'
                          : 'Compartilhar PDF',
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _isGeneratingPDF
                        ? null
                        : () => _exportToPDF(share: false),
                    icon: _isGeneratingPDF && !_isSharingPDF
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(
                      _isGeneratingPDF && !_isSharingPDF
                          ? 'Gerando...'
                          : 'Exportar PDF',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(String title, List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isMultiline = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: isMultiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 200,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: isMultiline
                ? Text(value, textAlign: TextAlign.justify)
                : Text(value),
          ),
        ],
      ),
    );
  }
}
