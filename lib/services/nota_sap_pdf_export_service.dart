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

import '../models/nota_sap.dart';
import '../models/nota_sap_analise.dart';
import 'nota_historico_tecnico_service.dart';
import 'nota_sap_analise_service.dart';
import 'nota_sap_pdf_composer_stub.dart'
    if (dart.library.js_interop) 'nota_sap_pdf_composer_web.dart';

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
    final datas = DateFormat('dd/MM/yyyy');
    String data(DateTime? valor) => valor == null ? '-' : datas.format(valor);
    final incorporados = arquivos.where((arquivo) => arquivo.bytes != null);
    final abertas = historico.notas.where((item) => item.estaAberta).length;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        maxPages: 500,
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
          margin: const pw.EdgeInsets.only(bottom: 12),
          color: PdfColors.blueGrey900,
          child: pw.Text(
            'TaskFlow | Nota SAP ${_texto(nota.nota)}',
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Gerado em ${datas.format(geradoEm)}  |  Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (_) => [
          _titulo('1. Resumo da nota'),
          _paragrafo(nota.descricao),
          _campo('Instalação SAP', nota.localInstalacao),
          _campo(
            'Local e sala',
            [nota.local, nota.sala].whereType<String>().join(' / '),
          ),
          _campo(
            'Status sistema / usuário',
            [
              nota.statusSistema,
              nota.statusUsuario,
            ].whereType<String>().join(' / '),
          ),
          _campo(
            'Tipo / prioridade',
            [nota.tipo, nota.textPrioridade].whereType<String>().join(' / '),
          ),
          _campo('Notificador', nota.notificacao),
          _campo(
            'Equipamento / ordem',
            [nota.equipamento, nota.ordem].whereType<String>().join(' / '),
          ),
          _campo('Criação', data(nota.criadoEm)),
          _campo('Data desejada de conclusão', data(nota.conclusaoDesejada)),
          _titulo('2. Descrição detalhada'),
          ..._blocos(nota.detalhes),
          _titulo('3. Evidências e arquivos anexos desta nota'),
          if (arquivos.isEmpty) _paragrafo('Nenhum arquivo anexado.'),
          for (final arquivo in arquivos) ...[
            pw.SizedBox(height: 8),
            _campo('Arquivo', arquivo.nome),
            if (arquivo.anexo.legenda?.trim().isNotEmpty == true)
              _campo('Legenda', arquivo.anexo.legenda),
            if (arquivo.foto != null)
              pw.Center(
                child: pw.Image(
                  arquivo.foto!,
                  fit: pw.BoxFit.contain,
                  width: 400,
                  height: 250,
                ),
              )
            else if (arquivo.bytes == null)
              _paragrafo('Conteúdo indisponível no momento da geração.')
            else
              _paragrafo(
                'O arquivo original integra os anexos deste relatório.',
              ),
          ],
          if (arquivos.isNotEmpty)
            _paragrafo(
              '${incorporados.length} de ${arquivos.length} arquivos disponíveis para incorporação.',
            ),
          _titulo('4. Histórico da mesma instalação SAP e sala'),
          _campo(
            'Instalação e sala',
            [
              historico.chaveInstalacao,
              historico.salaNormalizada,
            ].whereType<String>().join(' / '),
          ),
          if (historico.status == StatusHistoricoSalaPdf.semSalaOuInstalacao)
            _paragrafo(
              'Instalação ou sala sem identificação suficiente para consulta.',
            )
          else if (historico.notas.isEmpty)
            _paragrafo(
              'Nenhuma outra nota encontrada para esta instalação e sala.',
            )
          else ...[
            _paragrafo(
              '${historico.notas.length} notas | $abertas abertas | ${historico.notas.length - abertas} concluídas',
            ),
            for (final anterior in historico.notas) ...[
              _campo(
                '${anterior.nota} · ${data(anterior.criadoEm)}',
                [
                  anterior.statusSistema,
                  anterior.statusUsuario,
                ].whereType<String>().join(' / '),
              ),
              ..._blocos(anterior.descricao),
            ],
          ],
        ],
      ),
    );
    final base = await doc.save();
    if (!kIsWeb || incorporados.isEmpty) return base;
    final resposta =
        jsonDecode(
              await composeNotaSapPdf(
                jsonEncode({
                  'basePdfBase64': base64Encode(base),
                  'numeroNota': nota.nota,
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
                        'ehPdf':
                            _tipo(arquivo.anexo, arquivo.nome) ==
                            NotaAnexoTipo.pdf,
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

  static pw.Widget _titulo(String texto) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 14, bottom: 5),
    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 7),
    color: PdfColors.blueGrey100,
    child: pw.Text(
      texto,
      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
    ),
  );

  static pw.Widget _campo(String rotulo, String? valor) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 4, bottom: 3),
    child: pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(
            text: '${_texto(rotulo)}: ',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.TextSpan(text: _texto(valor)),
        ],
      ),
    ),
  );

  static pw.Widget _paragrafo(String? texto) => pw.Paragraph(
    text: _texto(texto),
    margin: const pw.EdgeInsets.only(bottom: 4),
  );

  static Iterable<pw.Widget> _blocos(String? texto) sync* {
    final linhas = _texto(texto).split('\n');
    for (final linha in linhas) {
      for (var inicio = 0; inicio < linha.length; inicio += 1200) {
        yield _paragrafo(
          linha.substring(inicio, (inicio + 1200).clamp(0, linha.length)),
        );
      }
    }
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
  const _ArquivoRelatorio(this.anexo, this.nome, this.bytes, this.foto);

  final NotaSapAnexo anexo;
  final String nome;
  final Uint8List? bytes;
  final pw.MemoryImage? foto;
}
