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

typedef NotaSapMidiaComplementar = ({
  Uint8List bytes,
  String filename,
  String mimeType,
  String label,
});

typedef NotaSapPdfComposicaoResumo = ({
  int anexosNotaAtualTotal,
  int anexosNotaAtualDisponiveis,
  int anexosHistoricoTotal,
  int notasHistoricoComAnexos,
  int videosTotal,
  List<NotaSapMidiaComplementar> midiasComplementares,
});

typedef _FormatoBinarioDetectado = ({
  NotaAnexoTipo tipo,
  String mimeType,
  String? extensaoCanonica,
  bool containerConfirmado,
});

class NotaSapPdfExportService {
  const NotaSapPdfExportService({
    this.lerAnexo,
    this.listarAnexosPorNotas,
    this.capturarFrameVideo,
    this.onResumoComposicao,
  });

  final Future<Uint8List> Function(NotaSapAnexo)? lerAnexo;
  final Future<Map<String, List<NotaSapAnexo>>> Function(
    List<String> notaSapIds,
  )? listarAnexosPorNotas;
  final Future<Uint8List?> Function(Uint8List videoBytes, String mimeType)?
      capturarFrameVideo;
  final void Function(NotaSapPdfComposicaoResumo resumo)? onResumoComposicao;

  Future<Uint8List> gerarPdfNotaComHistorico({
    required NotaSAP notaAtual,
    required ResultadoHistoricoSalaPdf historicoSala,
    List<NotaSapAnexo> anexosNotaAtual = const [],
    DateTime? geradoEm,
    pw.Font? fonteRegular,
    pw.Font? fonteBold,
  }) async {
    final origens = <(String, String)>{};
    final usadosGlobal = <String>{};
    final arquivos = await _lerArquivos(
      notaAtual,
      anexosNotaAtual,
      origensCompartilhadas: origens,
      nomesIncorporacaoUsados: usadosGlobal,
    );
    final arquivosHistorico = await _lerArquivosHistorico(
      notaAtual,
      historicoSala,
      origensCompartilhadas: origens,
      nomesIncorporacaoUsados: usadosGlobal,
    );
    _emitirResumo(notaAtual, historicoSala, arquivos, arquivosHistorico);
    return _gerar(
      notaAtual,
      historicoSala,
      arquivos,
      arquivosHistorico,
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
    final origens = <(String, String)>{};
    final usadosGlobal = <String>{};
    final arquivos = await _lerArquivos(
      notaAtual,
      anexosNotaAtual,
      origensCompartilhadas: origens,
      nomesIncorporacaoUsados: usadosGlobal,
    );
    final arquivosHistorico = await _lerArquivosHistorico(
      notaAtual,
      historicoSala,
      origensCompartilhadas: origens,
      nomesIncorporacaoUsados: usadosGlobal,
    );
    _emitirResumo(notaAtual, historicoSala, arquivos, arquivosHistorico);
    final pdf = await _gerar(
      notaAtual,
      historicoSala,
      arquivos,
      arquivosHistorico,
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
    for (final notaHist in historicoSala.notas) {
      final listaHist = arquivosHistorico[notaHist.id];
      if (listaHist == null || listaHist.isEmpty) continue;
      final pastaNota = _limparSegmentoArquivo(
        notaHist.nota.isNotEmpty ? notaHist.nota : notaHist.id,
      );
      for (final anexo in listaHist) {
        final bytes = anexo.bytes;
        if (bytes != null) {
          pacote.addFile(
            ArchiveFile(
              'anexos_historico/nota_$pastaNota/${anexo.nome}',
              bytes.length,
              bytes,
            ),
          );
        }
      }
    }
    final zip = ZipEncoder().encode(pacote);
    if (zip == null) throw StateError('Não foi possível gerar o ZIP.');
    return Uint8List.fromList(zip);
  }

  void _emitirResumo(
    NotaSAP notaAtual,
    ResultadoHistoricoSalaPdf historicoSala,
    List<_ArquivoRelatorio> arquivosAtuais,
    Map<String, List<_ArquivoRelatorio>> arquivosHistorico,
  ) {
    if (onResumoComposicao == null) return;
    final todosHist = arquivosHistorico.values.expand((l) => l).toList();
    final midias = <NotaSapMidiaComplementar>[];
    var videosTotal = 0;

    void coletarMidias(Iterable<_ArquivoRelatorio> lista, String origemPrefix) {
      for (final arq in lista) {
        if (arq.ehVideo) videosTotal++;
        if (arq.bytes == null) continue;
        final precisaArquivoSeparado =
            arq.ehVideo ||
            arq.tipoEfetivo == NotaAnexoTipo.audio ||
            (arq.tipoEfetivo == NotaAnexoTipo.imagem && arq.foto == null);
        if (precisaArquivoSeparado) {
          midias.add((
            bytes: arq.bytes!,
            filename: arq.nomeIncorporacao ?? arq.nome,
            mimeType: arq.mimeEfetivo,
            label: '$origemPrefix — ${arq.nome}',
          ));
        }
      }
    }

    coletarMidias(arquivosAtuais, 'Nota SAP ${notaAtual.nota}');
    for (final n in historicoSala.notas) {
      final lista = arquivosHistorico[n.id];
      if (lista != null && lista.isNotEmpty) {
        coletarMidias(lista, 'Histórico Nota ${n.nota}');
      }
    }

    onResumoComposicao!((
      anexosNotaAtualTotal: arquivosAtuais.length,
      anexosNotaAtualDisponiveis:
          arquivosAtuais.where((a) => a.bytes != null).length,
      anexosHistoricoTotal: todosHist.length,
      notasHistoricoComAnexos:
          arquivosHistorico.values.where((l) => l.isNotEmpty).length,
      videosTotal: videosTotal,
      midiasComplementares: midias,
    ));
  }

  static String _limparSegmentoArquivo(String valor) {
    final limpo = valor
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f\s]+'), '_')
        .replaceAll(RegExp(r'^[._]+|[._]+$'), '');
    return limpo.isEmpty ? 'nota' : limpo;
  }

  Future<Map<String, List<_ArquivoRelatorio>>> _lerArquivosHistorico(
    NotaSAP notaAtual,
    ResultadoHistoricoSalaPdf historicoSala, {
    required Set<(String, String)> origensCompartilhadas,
    required Set<String> nomesIncorporacaoUsados,
  }) async {
    if (listarAnexosPorNotas == null || historicoSala.notas.isEmpty) {
      return const {};
    }
    final idsHistorico = historicoSala.notas
        .map((n) => n.id)
        .where((id) => id.isNotEmpty && id != notaAtual.id)
        .toSet()
        .toList();
    if (idsHistorico.isEmpty) return const {};

    final anexosPorNota = <String, List<NotaSapAnexo>>{};
    const tamanhoLoteIds = 100;
    for (var i = 0; i < idsHistorico.length; i += tamanhoLoteIds) {
      final fim = (i + tamanhoLoteIds < idsHistorico.length)
          ? i + tamanhoLoteIds
          : idsHistorico.length;
      final lote = idsHistorico.sublist(i, fim);
      try {
        final parcial = await listarAnexosPorNotas!(lote);
        for (final entry in parcial.entries) {
          anexosPorNota
              .putIfAbsent(entry.key, () => <NotaSapAnexo>[])
              .addAll(entry.value);
        }
      } catch (_) {
        // Caso a consulta em lote falhe parcialmente, preserva o relatório principal.
      }
    }
    if (anexosPorNota.isEmpty) return const {};

    final resultado = <String, List<_ArquivoRelatorio>>{};
    for (final notaHist in historicoSala.notas) {
      final brutos = anexosPorNota[notaHist.id];
      if (brutos == null || brutos.isEmpty) continue;
      final prefixoNota =
          'hist_${_limparSegmentoArquivo(notaHist.nota.isNotEmpty ? notaHist.nota : notaHist.id)}_';
      final lidos = await _lerArquivos(
        notaHist,
        brutos,
        origensCompartilhadas: origensCompartilhadas,
        nomesIncorporacaoUsados: nomesIncorporacaoUsados,
        prefixoIncorporacao: prefixoNota,
        numeroNotaContexto:
            '${notaHist.nota} (Historico da Nota ${notaAtual.nota})',
      );
      if (lidos.isNotEmpty) {
        resultado[notaHist.id] = lidos;
      }
    }
    return resultado;
  }

  Future<List<_ArquivoRelatorio>> _lerArquivos(
    NotaSAP nota,
    List<NotaSapAnexo> anexos, {
    Set<(String, String)>? origensCompartilhadas,
    Set<String>? nomesIncorporacaoUsados,
    String prefixoIncorporacao = '',
    String? numeroNotaContexto,
  }) async {
    final usadosLocal = <String>{};
    final usadosGlobal = nomesIncorporacaoUsados ?? <String>{};
    final origens = origensCompartilhadas ?? <(String, String)>{};
    final candidatos = <NotaSapAnexo>[];
    for (final anexo in anexos) {
      if (anexo.notaSapId != nota.id ||
          !origens.add((anexo.bucketNome, anexo.caminhoArquivo))) {
        continue;
      }
      candidatos.add(anexo);
    }
    if (candidatos.isEmpty) return const [];

    // Baixa os binários em lotes concorrentes de até 4 arquivos para agilizar notas com histórico.
    final bytesPorIndice = List<Uint8List?>.filled(candidatos.length, null);
    if (lerAnexo != null) {
      const concorrencia = 4;
      for (var i = 0; i < candidatos.length; i += concorrencia) {
        final fim = (i + concorrencia < candidatos.length)
            ? i + concorrencia
            : candidatos.length;
        await Future.wait([
          for (var idx = i; idx < fim; idx++)
            () async {
              try {
                final conteudo = await lerAnexo!(candidatos[idx]);
                if (conteudo.isNotEmpty) bytesPorIndice[idx] = conteudo;
              } catch (_) {
                // O relatório relaciona o arquivo indisponível e preserva os demais.
              }
            }(),
        ]);
      }
    }

    final arquivos = <_ArquivoRelatorio>[];
    for (var idx = 0; idx < candidatos.length; idx++) {
      final anexo = candidatos[idx];
      final bytes = bytesPorIndice[idx];
      final original = NotaSapAnaliseService.resolveDownloadFileName(anexo);
      final seguro = original
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
      final baseRegistrada = seguro.isEmpty ? 'anexo' : seguro;

      final formato = _detectarFormatoBinario(bytes, anexo, baseRegistrada);
      final baseNormalizada = _normalizarExtensaoPorContainer(
        baseRegistrada,
        formato,
      );
      final foiRenomeadoPorContainer =
          baseNormalizada.toLowerCase() != baseRegistrada.toLowerCase();

      final nome = _alocarNomeUnico(baseNormalizada, usadosLocal);
      final nomeIncorporado = _alocarNomeUnico(
        '$prefixoIncorporacao$nome',
        usadosGlobal,
      );

      pw.MemoryImage? foto;
      var quadroVideo = false;
      final ehHeic = formato.extensaoCanonica == 'heic' ||
          formato.mimeType.contains('heic') ||
          formato.mimeType.contains('heif');
      if (bytes != null && formato.tipo == NotaAnexoTipo.imagem && !ehHeic) {
        try {
          foto = pw.MemoryImage(bytes);
        } catch (_) {
          // Um formato sem visualização permanece disponível como original.
        }
      } else if (bytes != null && formato.tipo == NotaAnexoTipo.video) {
        final frameBytes = await _obterQuadroVideo(bytes, formato.mimeType);
        if (frameBytes != null && frameBytes.isNotEmpty) {
          try {
            foto = pw.MemoryImage(frameBytes);
            quadroVideo = true;
          } catch (_) {}
        }
      }

      arquivos.add(
        _ArquivoRelatorio(
          anexo,
          nome,
          bytes,
          foto,
          pdfVerificado: formato.tipo == NotaAnexoTipo.pdf &&
              formato.containerConfirmado,
          tipoDetectado: formato.tipo,
          mimeDetectado: formato.mimeType,
          nomeRegistradoOriginal:
              foiRenomeadoPorContainer ? baseRegistrada : null,
          nomeIncorporacao: nomeIncorporado,
          numeroNotaContexto: numeroNotaContexto,
          quadroVideoCapturado: quadroVideo,
        ),
      );
    }
    return arquivos;
  }

  static String _alocarNomeUnico(String base, Set<String> usados) {
    final ext = base.lastIndexOf('.');
    var nome = base;
    for (var indice = 2; !usados.add(nome.toLowerCase()); indice++) {
      nome = ext > 0
          ? '${base.substring(0, ext)}_$indice${base.substring(ext)}'
          : '${base}_$indice';
    }
    return nome;
  }

  Future<Uint8List?> _obterQuadroVideo(
    Uint8List videoBytes,
    String mimeType,
  ) async {
    if (capturarFrameVideo != null) {
      try {
        return await capturarFrameVideo!(videoBytes, mimeType);
      } catch (_) {
        return null;
      }
    }
    return _extrairFrameVideoWeb(videoBytes, mimeType);
  }

  static Future<Uint8List?> _extrairFrameVideoWeb(
    Uint8List videoBytes,
    String mimeType,
  ) async {
    if (!kIsWeb) return null;
    try {
      final raw = await extractNotaSapVideoFrame(
        jsonEncode({
          'bytesBase64': base64Encode(videoBytes),
          'mimeType': mimeType,
        }),
      );
      final resp = jsonDecode(raw) as Map<String, dynamic>;
      if (resp['ok'] == true && resp['jpegBase64'] is String) {
        final b64 = resp['jpegBase64'] as String;
        if (b64.isNotEmpty) return base64Decode(b64);
      }
    } catch (_) {}
    return null;
  }

  static _FormatoBinarioDetectado _detectarFormatoBinario(
    Uint8List? bytes,
    NotaSapAnexo anexo,
    String nomeBase,
  ) {
    if (bytes != null && bytes.length >= 4) {
      // JPEG: FF D8 FF
      if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return (
          tipo: NotaAnexoTipo.imagem,
          mimeType: 'image/jpeg',
          extensaoCanonica: 'jpg',
          containerConfirmado: true,
        );
      }
      // PNG: 89 50 4E 47 0D 0A 1A 0A
      if (bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return (
          tipo: NotaAnexoTipo.imagem,
          mimeType: 'image/png',
          extensaoCanonica: 'png',
          containerConfirmado: true,
        );
      }
      // GIF: GIF87a / GIF89a
      if (bytes.length >= 6 &&
          bytes[0] == 0x47 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x38) {
        return (
          tipo: NotaAnexoTipo.imagem,
          mimeType: 'image/gif',
          extensaoCanonica: 'gif',
          containerConfirmado: true,
        );
      }
      // RIFF (WebP ou AVI)
      if (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46) {
        final fourcc = ascii.decode(bytes.sublist(8, 12), allowInvalid: true);
        if (fourcc == 'WEBP') {
          return (
            tipo: NotaAnexoTipo.imagem,
            mimeType: 'image/webp',
            extensaoCanonica: 'webp',
            containerConfirmado: true,
          );
        }
        if (fourcc == 'AVI ') {
          return (
            tipo: NotaAnexoTipo.video,
            mimeType: 'video/x-msvideo',
            extensaoCanonica: 'avi',
            containerConfirmado: true,
          );
        }
      }
      // ISO BMFF (ftyp): QuickTime (.mov), MP4 (.mp4), HEIC (.heic), M4A (.m4a)
      if (bytes.length >= 12 &&
          bytes[4] == 0x66 &&
          bytes[5] == 0x74 &&
          bytes[6] == 0x79 &&
          bytes[7] == 0x70) {
        final brand = ascii.decode(bytes.sublist(8, 12), allowInvalid: true);
        final brandTrim = brand.trim().toLowerCase();
        if (brand == 'qt  ') {
          return (
            tipo: NotaAnexoTipo.video,
            mimeType: 'video/quicktime',
            extensaoCanonica: 'mov',
            containerConfirmado: true,
          );
        }
        if (const {'heic', 'heix', 'hevc', 'mif1', 'msf1'}
            .contains(brandTrim)) {
          return (
            tipo: NotaAnexoTipo.imagem,
            mimeType: 'image/heic',
            extensaoCanonica: 'heic',
            containerConfirmado: true,
          );
        }
        if (brandTrim == 'm4a' || brandTrim == 'm4b') {
          return (
            tipo: NotaAnexoTipo.audio,
            mimeType: 'audio/mp4',
            extensaoCanonica: 'm4a',
            containerConfirmado: true,
          );
        }
        return (
          tipo: NotaAnexoTipo.video,
          mimeType: 'video/mp4',
          extensaoCanonica: 'mp4',
          containerConfirmado: true,
        );
      }
      // WebM / Matroska (EBML: 1A 45 DF A3)
      if (bytes[0] == 0x1A &&
          bytes[1] == 0x45 &&
          bytes[2] == 0xDF &&
          bytes[3] == 0xA3) {
        return (
          tipo: NotaAnexoTipo.video,
          mimeType: 'video/webm',
          extensaoCanonica: 'webm',
          containerConfirmado: true,
        );
      }
      // PDF (%PDF- nos primeiros 1024 bytes)
      final cabecalho = ascii.decode(
        bytes.take(1024).toList(),
        allowInvalid: true,
      );
      if (cabecalho.contains('%PDF-')) {
        return (
          tipo: NotaAnexoTipo.pdf,
          mimeType: 'application/pdf',
          extensaoCanonica: 'pdf',
          containerConfirmado: true,
        );
      }
    }

    final tipoFallback = _tipo(anexo, nomeBase);
    final mimeFallback = (anexo.mimeType != null &&
            anexo.mimeType!.trim().isNotEmpty)
        ? anexo.mimeType!.trim()
        : NotaSapAnaliseService.mimeTypeForFileName(nomeBase);
    return (
      tipo: tipoFallback,
      mimeType: mimeFallback,
      extensaoCanonica: null,
      containerConfirmado: false,
    );
  }

  /// Corrige extensões divergentes apenas quando o cabeçalho binário comprova um
  /// contêiner diferente (ex.: vídeo `.mov`/`.mp4` salvo como `.jpg` no SAP GOS).
  static String _normalizarExtensaoPorContainer(
    String nomeBase,
    _FormatoBinarioDetectado formato,
  ) {
    final extCanonica = formato.extensaoCanonica;
    if (!formato.containerConfirmado || extCanonica == null) return nomeBase;

    // Só renomeia se for mídia/PDF cujo cabeçalho diverge da extensão atual
    final exigeExtensaoCorreta =
        formato.tipo == NotaAnexoTipo.video ||
        formato.tipo == NotaAnexoTipo.audio ||
        formato.tipo == NotaAnexoTipo.pdf;
    if (!exigeExtensaoCorreta) return nomeBase;

    final ponto = nomeBase.lastIndexOf('.');
    final extAtual =
        ponto > 0 ? nomeBase.substring(ponto + 1).toLowerCase() : '';
    final equivalentes = switch (extCanonica) {
      'mov' => const {'mov', 'qt'},
      'mp4' => const {'mp4', 'm4v', '3gp'},
      'webm' => const {'webm', 'mkv'},
      'avi' => const {'avi'},
      'm4a' => const {'m4a', 'm4b', 'aac'},
      'pdf' => const {'pdf'},
      _ => {extCanonica},
    };
    if (equivalentes.contains(extAtual)) return nomeBase;
    final prefixo = ponto > 0 ? nomeBase.substring(0, ponto) : nomeBase;
    return '$prefixo.$extCanonica';
  }

  Future<Uint8List> _gerar(
    NotaSAP nota,
    ResultadoHistoricoSalaPdf historico,
    List<_ArquivoRelatorio> arquivos,
    Map<String, List<_ArquivoRelatorio>> arquivosHistorico,
    DateTime geradoEm, {
    pw.Font? fonteRegular,
    pw.Font? fonteBold,
  }) async {
    final todosArquivos = <_ArquivoRelatorio>[
      ...arquivos,
      for (final n in historico.notas) ...?arquivosHistorico[n.id],
    ];
    final doc = pw.Document(
      title: 'Nota SAP ${nota.nota}',
      author: 'TaskFlow',
      theme: pw.ThemeData.withFont(
        base: fonteRegular ?? pw.Font.helvetica(),
        bold: fonteBold ?? pw.Font.helveticaBold(),
      ),
    );
    if (!kIsWeb) _incorporarOriginais(doc.document, todosArquivos);
    doc.addPage(
      _NotaSapPdfLayout(
        nota,
        historico,
        arquivos,
        arquivosHistorico,
        geradoEm,
      ).pagina(),
    );
    return _comporWeb(await doc.save(), todosArquivos, numeroNota: nota.nota);
  }

  static Future<Uint8List> _comporWeb(
    Uint8List base,
    List<_ArquivoRelatorio> arquivos, {
    String? numeroNota,
    String? referenciaTarefa,
    bool incorporarOriginais = true,
  }) async {
    final incorporados = arquivos
        .where(
          (arquivo) =>
              arquivo.bytes != null &&
              (incorporarOriginais ||
                  (arquivo.pdfVerificado ??
                      (arquivo.tipoEfetivo == NotaAnexoTipo.pdf))),
        )
        .toList();
    if (!kIsWeb || incorporados.isEmpty) return base;

    final metadataJson = jsonEncode({
      if (numeroNota != null) 'numeroNota': numeroNota,
      if (referenciaTarefa != null) 'referenciaTarefa': referenciaTarefa,
      'attachments': [
        for (final arquivo in incorporados)
          {
            'chaveCorrelacao': arquivo.anexo.id,
            'nomeArquivo': arquivo.nomeIncorporacao ?? arquivo.nome,
            'nomeExibicao': arquivo.nome,
            'mimeType': arquivo.mimeEfetivo,
            'legenda': arquivo.anexo.legenda,
            if (arquivo.numeroNotaContexto != null)
              'numeroNota': arquivo.numeroNotaContexto,
            'ehPdf': arquivo.pdfVerificado ??
                (arquivo.tipoEfetivo == NotaAnexoTipo.pdf),
            'ehImagem': arquivo.foto != null,
            'incorporarOriginal': incorporarOriginais,
          },
      ],
    });

    final binaryRes = await composeNotaSapPdfBinary(
      basePdf: base,
      metadataJson: metadataJson,
      attachmentBytes: [for (final a in incorporados) a.bytes!],
    );

    final resultados = binaryRes.resultsJson != null
        ? (jsonDecode(binaryRes.resultsJson!) as List<dynamic>?)
        : null;
    if (!binaryRes.ok ||
        binaryRes.pdfBytes == null ||
        resultados?.length != incorporados.length ||
        (incorporarOriginais &&
            resultados!.any((item) => item['originalIncorporado'] != true))) {
      throw StateError(
        binaryRes.error ??
            'Não foi possível incorporar todos os arquivos acessíveis ao PDF.',
      );
    }
    return binaryRes.pdfBytes!;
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
      ..sort(
        (a, b) => (a.nomeIncorporacao ?? a.nome).compareTo(
          b.nomeIncorporacao ?? b.nome,
        ),
      );
    if (dados.isEmpty) return;
    final entradas = PdfArray();
    final associados = PdfArray();
    for (final arquivo in dados) {
      final bytes = arquivo.bytes!;
      final stream = PdfDictStream(data: bytes, isBinary: true)
        ..['/Type'] = const PdfName('/EmbeddedFile')
        ..['/Params'] = PdfDict({'/Size': PdfNum(bytes.length)});
      final file = PdfObject(pdf, params: stream);
      final nome = PdfString.fromString(arquivo.nomeIncorporacao ?? arquivo.nome);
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
  const _ArquivoRelatorio(
    this.anexo,
    this.nome,
    this.bytes,
    this.foto, {
    this.pdfVerificado,
    this.tipoDetectado,
    this.mimeDetectado,
    this.nomeRegistradoOriginal,
    this.nomeIncorporacao,
    this.numeroNotaContexto,
    this.quadroVideoCapturado = false,
    this.omitidoCompartilhamentoLeve = false,
  });

  final NotaSapAnexo anexo;
  final String nome;
  final Uint8List? bytes;
  final pw.MemoryImage? foto;
  final bool? pdfVerificado;
  final NotaAnexoTipo? tipoDetectado;
  final String? mimeDetectado;
  final String? nomeRegistradoOriginal;
  final String? nomeIncorporacao;
  final String? numeroNotaContexto;
  final bool quadroVideoCapturado;
  final bool omitidoCompartilhamentoLeve;

  NotaAnexoTipo get tipoEfetivo =>
      tipoDetectado ?? NotaSapPdfExportService._tipo(anexo, nome);

  String get mimeEfetivo =>
      mimeDetectado ?? anexo.mimeType ?? 'application/octet-stream';

  bool get ehVideo => tipoEfetivo == NotaAnexoTipo.video;
}
