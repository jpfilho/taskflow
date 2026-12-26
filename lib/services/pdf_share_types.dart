import 'dart:typed_data';

/// Arquivo complementar (ex.: vídeo `.mov`/`.mp4` ou áudio original da nota)
/// que acompanha o relatório PDF para reprodução direta fora de leitores de PDF.
class PdfShareCompanionFile {
  const PdfShareCompanionFile({
    required this.bytes,
    required this.filename,
    required this.mimeType,
    this.label,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
  final String? label;
}

/// Dados necessários para compartilhar ou baixar um relatório PDF.
class PdfSharePayload {
  const PdfSharePayload({
    required this.bytes,
    required this.filename,
    required this.title,
    required this.subject,
    required this.summary,
    this.alreadyDownloaded = false,
    this.companionFilesDownloaded = false,
    this.localFilePath,
    this.companionFiles = const [],
  });

  final Uint8List bytes;
  final String filename;
  final String title;
  final String subject;
  final String summary;
  final bool alreadyDownloaded;
  final bool companionFilesDownloaded;
  final String? localFilePath;
  final List<PdfShareCompanionFile> companionFiles;

  PdfSharePayload copyWith({
    Uint8List? bytes,
    String? filename,
    String? title,
    String? subject,
    String? summary,
    bool? alreadyDownloaded,
    bool? companionFilesDownloaded,
    String? localFilePath,
    List<PdfShareCompanionFile>? companionFiles,
  }) {
    return PdfSharePayload(
      bytes: bytes ?? this.bytes,
      filename: filename ?? this.filename,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      summary: summary ?? this.summary,
      alreadyDownloaded: alreadyDownloaded ?? this.alreadyDownloaded,
      companionFilesDownloaded:
          companionFilesDownloaded ?? this.companionFilesDownloaded,
      localFilePath: localFilePath ?? this.localFilePath,
      companionFiles: companionFiles ?? this.companionFiles,
    );
  }
}

/// Estado final de uma tentativa de compartilhamento de PDF.
enum PdfShareStatus {
  /// Ação concluída com sucesso (ex.: app externo aberto ou share nativo concluído).
  success,

  /// Usuário cancelou a folha de compartilhamento do sistema.
  cancelled,

  /// Canal não suportado no navegador/dispositivo atual.
  unsupported,

  /// Erro operacional ao tentar compartilhar ou baixar.
  error,
}

/// Resultado estruturado de uma ação de compartilhamento de PDF.
class PdfShareResult {
  const PdfShareResult({
    required this.status,
    required this.message,
    this.downloadedPdf = false,
    this.localFilePath,
  });

  final PdfShareStatus status;
  final String message;
  final bool downloadedPdf;
  final String? localFilePath;

  bool get isSuccess => status == PdfShareStatus.success;
}
