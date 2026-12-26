import 'dart:typed_data';

/// Dados necessários para compartilhar ou baixar um relatório PDF.
class PdfSharePayload {
  const PdfSharePayload({
    required this.bytes,
    required this.filename,
    required this.title,
    required this.subject,
    required this.summary,
    this.alreadyDownloaded = false,
    this.localFilePath,
  });

  final Uint8List bytes;
  final String filename;
  final String title;
  final String subject;
  final String summary;
  final bool alreadyDownloaded;
  final String? localFilePath;

  PdfSharePayload copyWith({
    Uint8List? bytes,
    String? filename,
    String? title,
    String? subject,
    String? summary,
    bool? alreadyDownloaded,
    String? localFilePath,
  }) {
    return PdfSharePayload(
      bytes: bytes ?? this.bytes,
      filename: filename ?? this.filename,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      summary: summary ?? this.summary,
      alreadyDownloaded: alreadyDownloaded ?? this.alreadyDownloaded,
      localFilePath: localFilePath ?? this.localFilePath,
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
