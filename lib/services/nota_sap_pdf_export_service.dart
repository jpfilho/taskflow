import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/src/pdf/format/array.dart';
import 'package:pdf/src/pdf/format/dict.dart';
import 'package:pdf/src/pdf/format/dict_stream.dart';
import 'package:pdf/src/pdf/format/num.dart';
import 'package:pdf/src/pdf/format/string.dart';
import 'package:pdf/src/pdf/obj/names.dart';
import 'package:pdf/src/pdf/obj/object.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/anexo.dart';
import '../models/at.dart';
import '../models/mensagem.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/si.dart';
import '../models/task.dart';
import '../models/nota_sap_analise.dart';
import 'anexo_service.dart';
import 'chat_service.dart';
import 'nota_historico_tecnico_service.dart';
import 'nota_sap_analise_service.dart';
import 'task_service.dart';
import 'nota_sap_pdf_composer_stub.dart'
    if (dart.library.js_interop) 'nota_sap_pdf_composer_web.dart';

part 'nota_sap_pdf_layout.dart';
part 'task_pdf_export_service.dart';
part 'task_pdf_layout.dart';

class NotaSapPdfExportService {
  const NotaSapPdfExportService({this.lerAnexo});

  final Future<Uint8List> Function(NotaSapAnexo)? lerAnexo;

  Future<Uint8List> gerarPdfNotaComHistorico({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    List<NotaSapAnexo> anexosNotaAtual = const [],
    DateTime? geradoEm,
    pw.Font? fonteRegular,
    pw.Font? fonteBold,
  }) async {
    final arquivos = await _lerArquivos(notaAtual, anexosNotaAtual);
    return _gerar(
      notaAtual,
      historicoSala,
      arquivos,
      geradoEm ?? DateTime.now(),
      fonteRegular: fonteRegular,
      fonteBold: fonteBold,
    );
  }

  Future<Uint8List> gerarZipNotaComHistorico({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    required List<NotaSapAnexo> anexosNotaAtual,
    required String nomePdf,
    DateTime? geradoEm,
  }) async {
    final arquivos = await _lerArquivos(notaAtual, anexosNotaAtual);
    final pdf = await _gerar(
      notaAtual,
      historicoSala,
      arquivos,
      geradoEm ?? DateTime.now(),
    );
    final pacote = Archive()..addFile(ArchiveFile(nomePdf, pdf.length, pdf));
    for (final anexo in arquivos) {
      final bytes = anexo.bytes;
      if (bytes != null) {
        pacote.addFile(
          ArchiveFile('anexos_originais/${anexo.nome}', bytes.length, bytes),
        );
      }
    }
    final zip = ZipEncoder().encode(pacote);
    if (zip == null) throw StateError('Não foi possível gerar o ZIP.');
    return Uint8List.fromList(zip);
  }

  Future<List<_ArquivoRelatorio>> _lerArquivos(
    NotaSAP nota,
    List<NotaSapAnexo> anexos,
  ) async {
    final arquivos = <_ArquivoRelatorio>[];
    final usados = <String>{};
    final origens = <(String, String)>{};
    for (final anexo in anexos) {
      if (anexo.notaSapId != nota.id ||
          !origens.add((anexo.bucketNome, anexo.caminhoArquivo)))
        continue;
      final original = NotaSapAnaliseService.resolveDownloadFileName(anexo);
      final seguro = original
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
      final base = seguro.isEmpty ? 'anexo' : seguro;
      final ext = base.lastIndexOf('.');
      var nome = base;
      for (var indice = 2; !usados.add(nome.toLowerCase()); indice++) {
        nome = ext > 0
            ? '${base.substring(0, ext)}_${indice}${base.substring(ext)}'
            : '${base}_$indice';
      }

      Uint8List? bytes;
      if (lerAnexo != null) {
        try {
          final conteudo = await lerAnexo!(anexo);
          if (conteudo.isNotEmpty) bytes = conteudo;
        } catch (_) {
          // O relatório relaciona o arquivo indisponível e preserva os demais.
        }
      }
      pw.MemoryImage? foto;
      if (bytes != null && _tipo(anexo, nome) == NotaAnexoTipo.imagem) {
        try {
          foto = pw.MemoryImage(bytes);
        } catch (_) {
          // Um formato sem visualização permanece disponível como original.
        }
      }
      arquivos.add(_ArquivoRelatorio(anexo, nome, bytes, foto));
    }
    return arquivos;
  }

  Future<Uint8List> _gerar(
    NotaSAP nota,
    ResultadoHistoricoSalaPdf historico,
    List<_ArquivoRelatorio> arquivos,
    DateTime geradoEm, {
    pw.Font? fonteRegular,
    pw.Font? fonteBold,
  }) async {
    final doc = pw.Document(
      title: 'Nota SAP ${nota.nota}',
      author: 'TaskFlow',
      theme: pw.ThemeData.withFont(
        base: fonteRegular ?? pw.Font.helvetica(),
        bold: fonteBold ?? pw.Font.helveticaBold(),
      ),
    );
    if (!kIsWeb) _incorporarOriginais(doc.document, arquivos);
    doc.addPage(
      _NotaSapPdfLayout(nota, historico, arquivos, geradoEm).pagina(),
    );
    return _comporWeb(await doc.save(), arquivos, numeroNota: nota.nota);
  }

  static Future<Uint8List> _comporWeb(
    Uint8List base,
    List<_ArquivoRelatorio> arquivos, {
    String? numeroNota,
    String? referenciaTarefa,
  }) async {
    final incorporados = arquivos.where((arquivo) => arquivo.bytes != null);
    if (!kIsWeb || incorporados.isEmpty) return base;
    final resposta =
        jsonDecode(
              await composeNotaSapPdf(
                jsonEncode({
                  'basePdfBase64': base64Encode(base),
                  if (numeroNota != null) 'numeroNota': numeroNota,
                  if (referenciaTarefa != null) 'referenciaTarefa': referenciaTarefa,
                  'attachments': [
                    for (final arquivo in incorporados)
                      {
                        'chaveCorrelacao': arquivo.anexo.id,
                        'nomeArquivo': arquivo.nome,
                        'nomeExibicao': arquivo.anexo.nomeExibicao,
                        'mimeType':
                            arquivo.anexo.mimeType ??
                            'application/octet-stream',
                        'legenda': arquivo.anexo.legenda,
                        'ehPdf': arquivo.pdfVerificado ??
                            (_tipo(arquivo.anexo, arquivo.nome) ==
                                NotaAnexoTipo.pdf),
                        'ehImagem': arquivo.foto != null,
                        'bytesBase64': base64Encode(arquivo.bytes!),
                      },
                  ],
                }),
              ),
            )
            as Map<String, dynamic>;
    final resultados = resposta['results'] as List<dynamic>?;
    if (resposta['ok'] != true ||
        resultados?.length != incorporados.length ||
        resultados!.any((item) => item['originalIncorporado'] != true)) {
      throw StateError(
        'Não foi possível incorporar todos os arquivos acessíveis ao PDF.',
      );
    }
    return base64Decode(resposta['pdfBase64'] as String);
  }

  static NotaAnexoTipo _tipo(NotaSapAnexo anexo, String nome) {
    if (anexo.tipoArquivo == NotaAnexoTipo.imagem ||
        anexo.tipoArquivo == NotaAnexoTipo.pdf)
      return anexo.tipoArquivo;
    return NotaAnexoTipo.deduzir(anexo.mimeType, nome);
  }

  static String _texto(String? texto) {
    final original = texto?.trim();
    if (original == null || original.isEmpty) return '-';
    const substituicoes = {
      0x2013: '-',
      0x2014: '-',
      0x2018: "'",
      0x2019: "'",
      0x201c: '"',
      0x201d: '"',
      0x2022: '-',
      0x2026: '...',
      0x20ac: 'EUR',
    };
    return original.runes
        .map(
          (rune) => rune < 256
              ? String.fromCharCode(rune)
              : substituicoes[rune] ?? '?',
        )
        .join();
  }

  // O helper PDF/A da biblioteca só aceita Strings. Os streams binários
  // preservam os originais byte a byte também nas plataformas nativas.
  static void _incorporarOriginais(
    PdfDocument pdf,
    List<_ArquivoRelatorio> arquivos,
  ) {
    final dados = arquivos.where((a) => a.bytes != null).toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
    if (dados.isEmpty) return;
    final entradas = PdfArray();
    final associados = PdfArray();
    for (final arquivo in dados) {
      final bytes = arquivo.bytes!;
      final stream = PdfDictStream(data: bytes, isBinary: true)
        ..['/Type'] = const PdfName('/EmbeddedFile')
        ..['/Params'] = PdfDict({'/Size': PdfNum(bytes.length)});
      final file = PdfObject(pdf, params: stream);
      final nome = PdfString.fromString(arquivo.nome);
      final spec = PdfObject(
        pdf,
        params: PdfDict({
          '/Type': const PdfName('/Filespec'),
          '/F': nome,
          '/UF': nome,
          '/EF': PdfDict({'/F': file.ref()}),
          '/AFRelationship': const PdfName('/Supplement'),
        }),
      ).ref();
      entradas.add(nome);
      entradas.add(spec);
      associados.add(spec);
    }
    pdf.catalog.names ??= PdfNames(pdf);
    pdf.catalog.names!.params['/EmbeddedFiles'] = PdfDict({'/Names': entradas});
    pdf.catalog.params['/AF'] = associados;
  }
}

class _ArquivoRelatorio {
  const _ArquivoRelatorio(this.anexo, this.nome, this.bytes, this.foto, {
    this.pdfVerificado,
  });

  final NotaSapAnexo anexo;
  final String nome;
  final Uint8List? bytes;
  final pw.MemoryImage? foto;
  final bool? pdfVerificado;
}
