import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/nota_sap.dart';
import '../models/task.dart';
import '../utils/file_export_helper.dart';
import 'pdf_share_platform_stub.dart'
    if (dart.library.js_interop) 'pdf_share_platform_web.dart'
    if (dart.library.io) 'pdf_share_platform_io.dart' as platform_share;
import 'pdf_share_types.dart';

export 'pdf_share_types.dart';

typedef PdfExportBytesFn = Future<ExportResult> Function({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  String? subject,
});

typedef PdfLaunchUriFn = Future<bool> Function(Uri uri);
typedef PdfCanShareNativeFn = Future<bool> Function(PdfSharePayload payload);
typedef PdfShareNativeFn = Future<PdfShareResult> Function(
  PdfSharePayload payload, {
  Rect? sharePositionOrigin,
});

/// Serviço multiplataforma para compartilhar relatórios PDF por apps nativos
/// (folha do sistema / Web Share API com arquivo anexado), WhatsApp, E-mail
/// e download local — 100% offline/local, sem links externos.
class PdfShareService {
  const PdfShareService({
    PdfExportBytesFn? exportBytesFn,
    PdfLaunchUriFn? launchUriFn,
    PdfCanShareNativeFn? canShareNativeFn,
    PdfShareNativeFn? shareNativeFn,
  })  : _exportBytesFn = exportBytesFn,
        _launchUriFn = launchUriFn,
        _canShareNativeFn = canShareNativeFn,
        _shareNativeFn = shareNativeFn;

  final PdfExportBytesFn? _exportBytesFn;
  final PdfLaunchUriFn? _launchUriFn;
  final PdfCanShareNativeFn? _canShareNativeFn;
  final PdfShareNativeFn? _shareNativeFn;

  static const int _maxUriTextLength = 1500;

  /// Garante nome de arquivo seguro com extensão `.pdf`.
  static String sanitizePdfFilename(String raw) {
    var clean = raw
        .trim()
        .replaceAll(RegExp(r'[/\\:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    if (clean.isEmpty) {
      clean = 'relatorio_taskflow';
    }
    if (!clean.toLowerCase().endsWith('.pdf')) {
      clean = '$clean.pdf';
    }
    return clean;
  }

  /// Formata o tamanho do PDF de forma legível para exibição na UI.
  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Monta URI do WhatsApp (`https://wa.me/`) com texto pré-preenchido e limite seguro.
  static Uri buildWhatsAppUri({
    required String text,
    String? phone,
  }) {
    final normalizedText = _truncateForUrl(text.trim());
    final digits = phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
    final path = digits.isNotEmpty ? '/$digits' : '/';
    return Uri.https('wa.me', path, {'text': normalizedText});
  }

  /// Monta URI `mailto:` usando codificação `%20` (evita `+` literal no Mail/Outlook).
  static Uri buildEmailUri({
    required String subject,
    required String body,
    String? to,
  }) {
    final cleanSubject = subject.trim();
    final cleanBody = _truncateForUrl(body.trim());
    final params = <String>[
      if (cleanSubject.isNotEmpty)
        'subject=${Uri.encodeComponent(cleanSubject)}',
      if (cleanBody.isNotEmpty) 'body=${Uri.encodeComponent(cleanBody)}',
    ];
    return Uri(
      scheme: 'mailto',
      path: to?.trim() ?? '',
      query: params.isEmpty ? null : params.join('&'),
    );
  }

  static String _truncateForUrl(String text) {
    if (text.length <= _maxUriTextLength) return text;
    return '${text.substring(0, _maxUriTextLength - 3)}...';
  }

  /// Monta resumo estruturado para compartilhamento do relatório PDF de uma tarefa.
  static String buildTaskSummary({
    required Task task,
    required String filename,
    int notasCount = 0,
    int ordensCount = 0,
    int atsCount = 0,
    int sisCount = 0,
  }) {
    final df = DateFormat('dd/MM/yyyy');
    final lines = <String>[
      'Relatório PDF da Tarefa - TaskFlow',
      'Tarefa: ${task.tarefa}',
      if (task.status.trim().isNotEmpty) 'Status: ${task.status.trim()}',
      'Período: ${df.format(task.dataInicio)} a ${df.format(task.dataFim)}',
      if (task.locais.isNotEmpty) 'Local: ${task.locais.join(', ')}',
      if (task.coordenador.trim().isNotEmpty)
        'Coordenador: ${task.coordenador.trim()}',
      if (task.executores.isNotEmpty)
        'Executores: ${task.executores.join(', ')}'
      else if (task.executor.trim().isNotEmpty)
        'Executor: ${task.executor.trim()}',
      if (notasCount > 0 || ordensCount > 0 || atsCount > 0 || sisCount > 0)
        'Vínculos SAP/SI: $notasCount nota(s), $ordensCount ordem(ns), $atsCount AT(s), $sisCount SI(s)',
      'Arquivo: ${sanitizePdfFilename(filename)}',
    ];
    return lines.join('\n');
  }

  /// Monta resumo estruturado para compartilhamento do relatório PDF de uma Nota SAP.
  static String buildNotaSapSummary({
    required NotaSAP nota,
    required String filename,
    int anexosCount = 0,
    int historicoCount = 0,
    int anexosHistoricoCount = 0,
    int videosCount = 0,
  }) {
    final partesConteudo = <String>[
      if (anexosCount > 0 || historicoCount > 0)
        '$anexosCount anexo(s)${videosCount > 0 ? ' (inclui $videosCount vídeo(s))' : ''}',
      if (anexosCount > 0 || historicoCount > 0)
        '$historicoCount nota(s) no histórico da sala${anexosHistoricoCount > 0 ? ' ($anexosHistoricoCount anexo(s) histórico(s) incluído(s))' : ''}',
    ];
    final lines = <String>[
      'Relatório PDF da Nota SAP - TaskFlow',
      'Nota SAP: ${nota.nota}${nota.tipo != null && nota.tipo!.trim().isNotEmpty ? ' (${nota.tipo!.trim()})' : ''}',
      if (nota.descricao != null && nota.descricao!.trim().isNotEmpty)
        'Descrição: ${nota.descricao!.trim()}',
      if (nota.localInstalacao != null &&
          nota.localInstalacao!.trim().isNotEmpty)
        'Local de Instalação: ${nota.localInstalacao!.trim()}',
      if (nota.sala != null && nota.sala!.trim().isNotEmpty)
        'Sala: ${nota.sala!.trim()}',
      if (nota.statusSistema != null && nota.statusSistema!.trim().isNotEmpty)
        'Status: ${nota.statusSistema!.trim()}',
      if (nota.textPrioridade != null && nota.textPrioridade!.trim().isNotEmpty)
        'Prioridade: ${nota.textPrioridade!.trim()}',
      if (partesConteudo.isNotEmpty) 'Conteúdo: ${partesConteudo.join(', ')}',
      'Arquivo: ${sanitizePdfFilename(filename)}',
    ];
    return lines.join('\n');
  }

  /// Monta resumo estruturado para o Relatório de Atividades do Período.
  static String buildActivityReportSummary({
    required String period,
    required int notasCount,
    required int ordensCount,
    required String filename,
  }) {
    final lines = <String>[
      'Relatório de Atividades Programadas - TaskFlow',
      'Período: $period',
      'Registros: $notasCount nota(s) SAP e $ordensCount ordem(ns) SAP',
      'Arquivo: ${sanitizePdfFilename(filename)}',
    ];
    return lines.join('\n');
  }

  /// Monta resumo estruturado para o PDF da Programação de Atividades.
  static String buildProgramacaoSummary({
    required int atividadesCount,
    required String filename,
    String? period,
  }) {
    final lines = <String>[
      'Programação de Atividades - TaskFlow',
      if (period != null && period.trim().isNotEmpty) 'Período: ${period.trim()}',
      'Total de atividades: $atividadesCount',
      'Arquivo: ${sanitizePdfFilename(filename)}',
    ];
    return lines.join('\n');
  }

  /// Monta resumo estruturado para documentos operacionais (PEX, APR, CRC).
  static String buildDocumentSummary({
    required String documentType,
    required String identifier,
    required String taskTitle,
    required String filename,
  }) {
    final lines = <String>[
      'Relatório PDF ($documentType) - TaskFlow',
      if (identifier.trim().isNotEmpty) 'Documento: $documentType $identifier',
      if (taskTitle.trim().isNotEmpty) 'Atividade: $taskTitle',
      'Arquivo: ${sanitizePdfFilename(filename)}',
    ];
    return lines.join('\n');
  }

  /// Informa se a plataforma/navegador atual suporta compartilhamento nativo com o PDF anexado.
  Future<bool> canShareNativeFile(PdfSharePayload payload) async {
    final sanitized = _sanitizePayload(payload);
    if (_canShareNativeFn != null) {
      return _canShareNativeFn(sanitized);
    }
    return platform_share.canShareNativePdfPlatform(sanitized);
  }

  /// Envia o arquivo PDF diretamente para a folha de compartilhamento do sistema / navegador.
  Future<PdfShareResult> shareNativeFile(
    PdfSharePayload payload, {
    Rect? sharePositionOrigin,
  }) async {
    final sanitized = _sanitizePayload(payload);
    if (_shareNativeFn != null) {
      return _shareNativeFn(sanitized, sharePositionOrigin: sharePositionOrigin);
    }
    return platform_share.shareNativePdfPlatform(
      sanitized,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// Monta os bytes de um arquivo de rascunho `.eml` (RFC 822 / MIME) com
  /// cabeçalho `X-Unsent: 1` e o PDF já anexado em Base64.
  /// Ao abrir no Outlook ou Apple Mail, o e-mail abre pronto para envio com o PDF anexado.
  static Uint8List buildEmailDraftEmlBytes(PdfSharePayload payload) {
    final pdfFilename = sanitizePdfFilename(payload.filename);
    final subjectEncoded = _encodeRfc2047Utf8(
      payload.subject.trim().isEmpty ? payload.title : payload.subject.trim(),
    );
    final boundary = '----=_TaskFlowPdfBoundary_${payload.bytes.length}';
    final bodyBase64 = _wrapBase64(base64Encode(utf8.encode(payload.summary)));
    final pdfBase64 = _wrapBase64(base64Encode(payload.bytes));
    final safeHeaderFilename = pdfFilename.replaceAll('"', '_');

    final eml = StringBuffer()
      ..write('X-Unsent: 1\r\n')
      ..write('MIME-Version: 1.0\r\n')
      ..write('Subject: $subjectEncoded\r\n')
      ..write('Content-Type: multipart/mixed; boundary="$boundary"\r\n')
      ..write('\r\n')
      ..write('--$boundary\r\n')
      ..write('Content-Type: text/plain; charset="utf-8"\r\n')
      ..write('Content-Transfer-Encoding: base64\r\n')
      ..write('\r\n')
      ..write(bodyBase64)
      ..write('\r\n')
      ..write('--$boundary\r\n')
      ..write('Content-Type: application/pdf; name="$safeHeaderFilename"\r\n')
      ..write('Content-Transfer-Encoding: base64\r\n')
      ..write('Content-Disposition: attachment; filename="$safeHeaderFilename"\r\n')
      ..write('\r\n')
      ..write(pdfBase64)
      ..write('\r\n');

    for (final extra in payload.companionFiles) {
      if (extra.bytes.isEmpty) continue;
      final extraName = extra.filename
          .trim()
          .replaceAll(RegExp(r'[/\\:*?"<>|]+'), '_');
      final safeExtra = extraName.isEmpty ? 'midia_anexa.bin' : extraName;
      final safeMime = extra.mimeType.trim().isEmpty
          ? 'application/octet-stream'
          : extra.mimeType.trim();
      final extraBase64 = _wrapBase64(base64Encode(extra.bytes));
      eml
        ..write('--$boundary\r\n')
        ..write('Content-Type: $safeMime; name="$safeExtra"\r\n')
        ..write('Content-Transfer-Encoding: base64\r\n')
        ..write('Content-Disposition: attachment; filename="$safeExtra"\r\n')
        ..write('\r\n')
        ..write(extraBase64)
        ..write('\r\n');
    }

    eml.write('--$boundary--\r\n');

    return Uint8List.fromList(utf8.encode(eml.toString()));
  }

  static String _encodeRfc2047Utf8(String value) {
    final encoded = base64Encode(utf8.encode(value));
    return '=?UTF-8?B?$encoded?=';
  }

  static String _wrapBase64(String b64) {
    final buffer = StringBuffer();
    for (var i = 0; i < b64.length; i += 76) {
      final end = (i + 76 < b64.length) ? i + 76 : b64.length;
      buffer.write(b64.substring(i, end));
      buffer.write('\r\n');
    }
    return buffer.toString();
  }

  static const int _maxEmlAttachmentBytes = 35 * 1024 * 1024;

  /// Gera e salva um rascunho `.eml` (`X-Unsent: 1`) com assunto, resumo e PDF anexado
  /// pronto para abrir no Outlook ou Apple Mail — 100% local, sem webhook e sem link.
  Future<PdfShareResult> downloadEmailDraftWithAttachment(
    PdfSharePayload payload,
  ) async {
    final sanitized = _sanitizePayload(payload);
    if (sanitized.bytes.length > _maxEmlAttachmentBytes) {
      final sizeMb = (sanitized.bytes.length / (1024 * 1024)).toStringAsFixed(1);
      return PdfShareResult(
        status: PdfShareStatus.error,
        message:
            'Este PDF ($sizeMb MB) excede o limite de 35 MB para anexo de e-mail (.eml). Use o botão "Compartilhar PDF" da tarefa (que gera a edição compacta para envio) ou "Baixar PDF".',
      );
    }
    final emlBytes = buildEmailDraftEmlBytes(sanitized);
    final emlFilename = sanitized.filename.replaceAll(
      RegExp(r'\.pdf$', caseSensitive: false),
      '.eml',
    );
    final fn = _exportBytesFn ?? FileExportHelper.exportBytes;
    final res = await fn(
      bytes: emlBytes,
      filename: emlFilename,
      mimeType: 'message/rfc822',
      subject: sanitized.subject,
    );
    if (!res.success) {
      return PdfShareResult(
        status: PdfShareStatus.error,
        message: res.errorMessage ??
            'Não foi possível gerar o rascunho de e-mail (.eml).',
      );
    }

    final temMidias = sanitized.companionFiles.isNotEmpty;
    final sufixoMidia = temMidias
        ? ' (incluindo ${sanitized.companionFiles.length} mídia(s) original(is) anexada(s))'
        : '';
    return PdfShareResult(
      status: PdfShareStatus.success,
      message: res.browserDownloadRequested
          ? 'Rascunho "$emlFilename" baixado com o PDF$sufixoMidia já anexado. Clique no arquivo baixado para abrir pronto no Outlook ou Mail.'
          : 'Rascunho "$emlFilename" salvo com o PDF$sufixoMidia já anexado em ${res.pathOrLocation}. Abra-o no Outlook ou Mail para enviar.',
      localFilePath: res.localFilePath,
    );
  }

  /// Baixa os arquivos de mídia complementares (ex.: vídeo `.mov`/`.mp4` original)
  /// separadamente para reprodução direta ou envio em conversas.
  Future<int> downloadCompanionFiles(PdfSharePayload payload) async {
    if (payload.companionFiles.isEmpty) return 0;
    final fn = _exportBytesFn ?? FileExportHelper.exportBytes;
    var okCount = 0;
    for (final item in payload.companionFiles) {
      if (item.bytes.isEmpty) continue;
      final cleanName = item.filename
          .trim()
          .replaceAll(RegExp(r'[/\\:*?"<>|]+'), '_');
      final res = await fn(
        bytes: item.bytes,
        filename: cleanName.isEmpty ? 'midia_nota_sap.bin' : cleanName,
        mimeType: item.mimeType.trim().isEmpty
            ? 'application/octet-stream'
            : item.mimeType.trim(),
        subject: payload.subject,
      );
      if (res.success) okCount++;
    }
    return okCount;
  }

  /// Baixa/salva o arquivo PDF localmente (ou solicita download ao navegador na Web).
  Future<ExportResult> downloadPdf(PdfSharePayload payload) async {
    final sanitized = _sanitizePayload(payload);
    final fn = _exportBytesFn ?? FileExportHelper.exportBytes;
    return fn(
      bytes: sanitized.bytes,
      filename: sanitized.filename,
      mimeType: 'application/pdf',
      subject: sanitized.subject,
    );
  }

  /// Compartilha via WhatsApp com resumo estruturado; baixa o PDF localmente
  /// antes de abrir o WhatsApp para anexar o arquivo na conversa (sem link externo).
  Future<PdfShareResult> shareViaWhatsApp(
    PdfSharePayload payload, {
    bool ensurePdfSaved = true,
  }) async {
    final sanitized = _sanitizePayload(payload);
    var downloadedNow = false;
    String? savedPath = sanitized.localFilePath;

    if (ensurePdfSaved && !sanitized.alreadyDownloaded) {
      final exportRes = await downloadPdf(sanitized);
      if (exportRes.success) {
        downloadedNow = true;
        savedPath = exportRes.localFilePath ?? savedPath;
      }
    }
    var midiasBaixadas = 0;
    if (ensurePdfSaved &&
        !sanitized.companionFilesDownloaded &&
        sanitized.companionFiles.isNotEmpty) {
      midiasBaixadas = await downloadCompanionFiles(sanitized);
    }

    final uri = buildWhatsAppUri(text: sanitized.summary);
    final opened = await _launchExternal(uri);
    if (!opened) {
      return PdfShareResult(
        status: PdfShareStatus.error,
        message:
            'Não foi possível abrir o WhatsApp. Use "Copiar resumo" ou "Baixar PDF" para enviar manualmente.',
        downloadedPdf: downloadedNow,
        localFilePath: savedPath,
      );
    }

    final extraMidiaTxt = midiasBaixadas > 0
        ? ' + $midiasBaixadas vídeo(s)/mídia(s) original(is)'
        : '';
    final attachHint = downloadedNow
        ? 'PDF baixado (${sanitized.filename}$extraMidiaTxt) e WhatsApp aberto. Anexe na conversa.'
        : 'WhatsApp aberto com o resumo. Anexe o PDF (${sanitized.filename}$extraMidiaTxt) na conversa.';

    return PdfShareResult(
      status: PdfShareStatus.success,
      message: attachHint,
      downloadedPdf: downloadedNow,
      localFilePath: savedPath,
    );
  }

  /// Compartilha via E-mail (`mailto:`) com assunto e corpo preenchidos; baixa o
  /// PDF localmente antes de abrir o cliente de e-mail para anexar (sem link externo).
  Future<PdfShareResult> shareViaEmail(
    PdfSharePayload payload, {
    bool ensurePdfSaved = true,
  }) async {
    final sanitized = _sanitizePayload(payload);
    var downloadedNow = false;
    String? savedPath = sanitized.localFilePath;

    if (ensurePdfSaved && !sanitized.alreadyDownloaded) {
      final exportRes = await downloadPdf(sanitized);
      if (exportRes.success) {
        downloadedNow = true;
        savedPath = exportRes.localFilePath ?? savedPath;
      }
    }
    var midiasBaixadas = 0;
    if (ensurePdfSaved &&
        !sanitized.companionFilesDownloaded &&
        sanitized.companionFiles.isNotEmpty) {
      midiasBaixadas = await downloadCompanionFiles(sanitized);
    }

    final uri = buildEmailUri(
      subject: sanitized.subject,
      body: sanitized.summary,
    );
    final opened = await _launchExternal(uri);
    if (!opened) {
      return PdfShareResult(
        status: PdfShareStatus.error,
        message:
            'Não foi possível abrir o aplicativo de e-mail. Copie o resumo e anexe o PDF no seu e-mail.',
        downloadedPdf: downloadedNow,
        localFilePath: savedPath,
      );
    }

    final extraMidiaTxt = midiasBaixadas > 0
        ? ' + $midiasBaixadas vídeo(s)/mídia(s) original(is)'
        : '';
    final attachHint = downloadedNow
        ? 'PDF baixado (${sanitized.filename}$extraMidiaTxt) e e-mail aberto. Anexe os arquivos baixados antes de enviar.'
        : 'E-mail aberto com assunto e resumo preenchidos. Anexe o PDF (${sanitized.filename}$extraMidiaTxt).';

    return PdfShareResult(
      status: PdfShareStatus.success,
      message: attachHint,
      downloadedPdf: downloadedNow,
      localFilePath: savedPath,
    );
  }

  PdfSharePayload _sanitizePayload(PdfSharePayload payload) {
    return payload.copyWith(filename: sanitizePdfFilename(payload.filename));
  }

  Future<bool> _launchExternal(Uri uri) async {
    if (_launchUriFn != null) {
      return _launchUriFn(uri);
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[PdfShareService] Falha ao abrir URI externa: $e');
      return false;
    }
  }
}
