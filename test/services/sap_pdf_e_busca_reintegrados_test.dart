import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/services/nota_historico_tecnico_service.dart';
import 'package:task2026/services/nota_sap_pdf_export_service.dart';
import 'package:task2026/utils/sap_text_search.dart';

void main() {
  test(
    'Histórico do PDF restringe as notas à mesma instalação e sala',
    () async {
      final consultas = <Uri>[];
      Map<String, Object?> registro(String id, String local, String sala) => {
        'id': id,
        'nota': id,
        'local_instalacao': local,
        'sala': sala,
        'criado_em': '2026-01-01',
      };
      final client = SupabaseClient(
        'http://localhost:9999',
        'fixture',
        httpClient: MockClient((request) async {
          consultas.add(request.url);
          final rows = consultas.length > 1
              ? []
              : [
                  registro('100', 'H-S-ABC-TR01', 'Sala A'),
                  registro('101', 'H-S-ABC-TR02', 'sala   A'),
                  registro('102', 'H-S-ABC-TR03', 'Sala B'),
                  registro('103', 'H-S-ABCX-TR01', 'Sala A'),
                ];
          return http.Response(
            jsonEncode(rows),
            200,
            request: request,
            headers: {'Content-Type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(client.dispose);
      final referencia = NotaSAP(
        id: '100',
        nota: '100',
        localInstalacao: 'H-S-ABC-TR01',
        sala: 'Sala A',
      );
      final historico = await NotaHistoricoTecnicoService(
        supabaseClient: client,
      ).buscarHistoricoDaSalaParaPdf(referencia);
      expect(historico.notas.map((nota) => nota.nota), ['101']);
      expect(
        consultas.first.queryParameters['local_instalacao'],
        'ilike.H-S-ABC%',
      );
      expect(consultas.first.queryParameters['sala'], 'ilike.%SALA%');
    },
  );

  test(
    'Busca de SAP atravessa o limite da página e descarta IDs repetidos',
    () async {
      final registros = List.generate(
        1060,
        (i) => (id: '$i', numero: 'N-$i', texto: 'Apoio'),
      );
      registros[1001] = (
        id: '1001',
        numero: 'N-1001',
        texto: 'Inspeção do disjuntor',
      );
      registros[1002] = registros[1001];
      final offsets = <int>[];
      final resultados = await collectSapSearch(
        term: 'DISJUNTOR',
        fetch: (offset, limit) async {
          offsets.add(offset);
          return registros.skip(offset).take(limit).toList();
        },
        id: (registro) => registro.id,
        number: (registro) => registro.numero,
        description: (registro) => registro.texto,
      );
      expect(resultados.single.id, '1001');
      expect(offsets, [0, 500, 1000, 1060]);
      expect(
        sapOrSearch('inspeção', 'solicitacao'),
        contains('texto_breve.ilike'),
      );
      expect(sapOrSearch('MN/2 (100%)', 'autorz_trab'), isNull);
    },
  );

  test(
    'PDF incorpora os originais e o ZIP preserva bytes e nomes seguros',
    () async {
      final nota = NotaSAP(id: 'simulada', nota: '123', sala: 'SALA 02');
      const historico = ResultadoHistoricoSalaPdf(
        status: StatusHistoricoSalaPdf.carregado,
        chaveInstalacao: 'H-S-TESTE',
        salaNormalizada: 'SALA 02',
      );
      final fonte = pw.Document()
        ..addPage(pw.Page(build: (_) => pw.Text('Anexo de teste')));
      final docBytes = await fonte.save();
      final binario = Uint8List.fromList([0, 1, 127, 200, 255]);
      final documentos = [
        const NotaSapAnexo(
          notaSapId: 'simulada',
          nomeArquivo: 'fonte.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          caminhoArquivo: 'a/fonte.pdf',
          tamanhoBytes: 1000,
          origem: 'SAP',
        ),
        const NotaSapAnexo(
          notaSapId: 'simulada',
          nomeArquivo: '../evidencia.bin',
          tipoArquivo: NotaAnexoTipo.outro,
          caminhoArquivo: 'a/evidencia.bin',
          tamanhoBytes: 5,
          origem: 'SAP',
        ),
        const NotaSapAnexo(
          notaSapId: 'outra',
          nomeArquivo: 'privado.bin',
          tipoArquivo: NotaAnexoTipo.outro,
          caminhoArquivo: 'b/privado.bin',
          tamanhoBytes: 5,
          origem: 'SAP',
        ),
      ];
      final servico = NotaSapPdfExportService(
        lerAnexo: (anexo) async {
          expect(anexo.notaSapId, nota.id);
          return anexo.tipoArquivo == NotaAnexoTipo.pdf ? docBytes : binario;
        },
      );
      final zip = await servico.gerarZipNotaComHistorico(
        notaAtual: nota,
        historicoSala: historico,
        anexosNotaAtual: documentos,
        nomePdf: 'nota.pdf',
      );
      final conteudo = ZipDecoder().decodeBytes(zip, verify: true);
      expect(conteudo.length, 3);
      final pdf = conteudo.findFile('nota.pdf')!.content as List<int>;
      final estrutura = latin1.decode(pdf);
      expect(estrutura, startsWith('%PDF-'));
      expect(estrutura, contains('/EmbeddedFiles'));
      expect(estrutura, contains('/EmbeddedFile'));
      expect(
        conteudo.findFile('anexos_originais/fonte.pdf')!.content,
        docBytes,
      );
      expect(
        conteudo.findFile('anexos_originais/_evidencia.bin')!.content,
        binario,
      );
      expect(conteudo.files.every((file) => !file.name.contains('..')), isTrue);
    },
  );

  test('A foto é desenhada no PDF e mantém o binário original no ZIP', () async {
    final foto = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEklEQVR4nGP4z8DAAMIM/4EAAB/uBfsL2WiLAAAAAElFTkSuQmCC',
    );
    final nota = NotaSAP(id: 'ficticia', nota: '200', sala: 'SALA A');
    const anexo = NotaSapAnexo(
      notaSapId: 'ficticia',
      nomeArquivo: 'foto.png',
      tipoArquivo: NotaAnexoTipo.imagem,
      caminhoArquivo: 'ficticia/foto.png',
      tamanhoBytes: 75,
      origem: 'SAP',
    );
    final exportador = NotaSapPdfExportService(lerAnexo: (_) async => foto);
    final zip = await exportador.gerarZipNotaComHistorico(
      notaAtual: nota,
      historicoSala: const ResultadoHistoricoSalaPdf(
        status: StatusHistoricoSalaPdf.carregado,
      ),
      anexosNotaAtual: [anexo],
      nomePdf: 'nota.pdf',
    );
    final arquivos = ZipDecoder().decodeBytes(zip, verify: true);
    final pdf = latin1.decode(
      arquivos.findFile('nota.pdf')!.content as List<int>,
    );
    expect(pdf, matches(RegExp(r'/Subtype\s*/Image')));
    expect(arquivos.findFile('anexos_originais/foto.png')!.content, foto);
  });

  test(
    'Caso real 11506705: detecta vídeo QuickTime (.mov) salvo como .jpg no SAP GOS, renderiza quadro capturado e inclui fotos das notas do histórico no PDF e ZIP',
    () async {
      final pngFrame = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEklEQVR4nGP4z8DAAMIM/4EAAB/uBfsL2WiLAAAAAElFTkSuQmCC',
      );
      // Cabeçalho real QuickTime (.mov) encontrado na nota 11506705: 00 00 00 14 ftypqt  ...
      final movDisfarcadoDeJpg = Uint8List.fromList([
        0x00, 0x00, 0x00, 0x14,
        0x66, 0x74, 0x79, 0x70, // ftyp
        0x71, 0x74, 0x20, 0x20, // qt__
        0x00, 0x00, 0x00, 0x00,
        0x71, 0x74, 0x20, 0x20,
        0x6D, 0x6F, 0x6F, 0x76, // moov
      ]);

      final notaAtual = NotaSAP(
        id: 'id-11506705',
        nota: '11506705',
        localInstalacao: 'H-S-STSD-RB5V09-5EL1-DJ01',
        sala: '15V9',
        equipamento: '11341883',
        descricao: 'TSD:15V9 - RELE FALTA DE FASE AC',
        detalhes: 'esta com mal funcionamento, vide video anexo.',
      );
      final notaHistA = NotaSAP(
        id: 'id-11445854',
        nota: '11445854',
        localInstalacao: 'H-S-STSD-RB5V09-5EL1-DJ01',
        sala: '15V9',
        equipamento: '11341883',
        descricao: 'TSD:15V9 - PINTURA INDICADOR DE POSICAO',
      );
      final notaHistB = NotaSAP(
        id: 'id-11481945',
        nota: '11481945',
        localInstalacao: 'H-S-STSD-RB5V09-5EL1-DJ01',
        sala: '15V9',
        equipamento: '11341883',
        descricao: 'TSD:15V9.B - GOTEJAMENTO OLEO',
      );

      const anexoVideoNotaAtual = NotaSapAnexo(
        id: 'anx-atual-mov',
        notaSapId: 'id-11506705',
        nomeArquivo: 'sap_1793458942_1_11506705_Imagem1.jpg',
        nomeOriginal: '11506705_Imagem1.jpg',
        tipoArquivo: NotaAnexoTipo.imagem,
        mimeType: 'image/jpeg',
        extensao: 'jpg',
        caminhoArquivo: 'id-11506705/sap_1793458942_1_11506705_Imagem1.jpg',
        tamanhoBytes: 24,
        origem: 'SAP',
      );

      final anexosHistA = List.generate(
        4,
        (i) => NotaSapAnexo(
          id: 'anx-hist-a-${i + 1}',
          notaSapId: 'id-11445854',
          nomeArquivo: '11445854_Imagem${i + 1}.png',
          nomeOriginal: '11445854_Imagem${i + 1}.png',
          tipoArquivo: NotaAnexoTipo.imagem,
          mimeType: 'image/png',
          caminhoArquivo: 'id-11445854/img_${i + 1}.png',
          tamanhoBytes: pngFrame.length,
          origem: 'SAP',
        ),
      );
      final anexoHistB = NotaSapAnexo(
        id: 'anx-hist-b-1',
        notaSapId: 'id-11481945',
        nomeArquivo: '11481945_Imagem2.png',
        nomeOriginal: '11481945_Imagem2.png',
        tipoArquivo: NotaAnexoTipo.imagem,
        mimeType: 'image/png',
        caminhoArquivo: 'id-11481945/img_2.png',
        tamanhoBytes: pngFrame.length,
        origem: 'SAP',
      );

      NotaSapPdfComposicaoResumo? resumoCapturado;
      String? mimeCapturadoNoFrame;

      final exportador = NotaSapPdfExportService(
        lerAnexo: (anexo) async {
          if (anexo.id == 'anx-atual-mov') return movDisfarcadoDeJpg;
          return pngFrame;
        },
        listarAnexosPorNotas: (ids) async {
          expect(ids, containsAll(['id-11445854', 'id-11481945']));
          return {
            'id-11445854': anexosHistA,
            'id-11481945': [anexoHistB],
          };
        },
        capturarFrameVideo: (videoBytes, mimeType) async {
          mimeCapturadoNoFrame = mimeType;
          expect(videoBytes, movDisfarcadoDeJpg);
          return pngFrame;
        },
        onResumoComposicao: (resumo) {
          resumoCapturado = resumo;
        },
      );

      final zipBytes = await exportador.gerarZipNotaComHistorico(
        notaAtual: notaAtual,
        historicoSala: ResultadoHistoricoSalaPdf(
          status: StatusHistoricoSalaPdf.carregado,
          chaveInstalacao: 'H-S-STSD',
          salaNormalizada: '15V9',
          notas: [notaHistA, notaHistB],
        ),
        anexosNotaAtual: const [anexoVideoNotaAtual],
        nomePdf: 'nota_11506705.pdf',
      );

      expect(mimeCapturadoNoFrame, 'video/quicktime');
      expect(resumoCapturado, isNotNull);
      expect(resumoCapturado!.anexosNotaAtualTotal, 1);
      expect(resumoCapturado!.anexosHistoricoTotal, 5);
      expect(resumoCapturado!.notasHistoricoComAnexos, 2);
      expect(resumoCapturado!.videosTotal, 1);
      expect(resumoCapturado!.midiasComplementares.length, 1);
      expect(
        resumoCapturado!.midiasComplementares.single.filename,
        '11506705_Imagem1.mov',
      );
      expect(
        resumoCapturado!.midiasComplementares.single.mimeType,
        'video/quicktime',
      );

      final pacote = ZipDecoder().decodeBytes(zipBytes, verify: true);
      // 1 PDF + 1 vídeo original renomeado .mov + 5 fotos das notas do histórico
      expect(
        pacote.findFile('anexos_originais/11506705_Imagem1.mov')!.content,
        movDisfarcadoDeJpg,
      );
      expect(
        pacote
            .findFile('anexos_historico/nota_11445854/11445854_Imagem1.png')!
            .content,
        pngFrame,
      );
      expect(
        pacote
            .findFile('anexos_historico/nota_11445854/11445854_Imagem4.png')!
            .content,
        pngFrame,
      );
      expect(
        pacote
            .findFile('anexos_historico/nota_11481945/11481945_Imagem2.png')!
            .content,
        pngFrame,
      );

      final pdfRaw = latin1.decode(
        pacote.findFile('nota_11506705.pdf')!.content as List<int>,
      );
      // Verifica imagens desenhadas (quadro do vídeo + fotos históricas) e arquivos originais embutidos
      expect(pdfRaw, matches(RegExp(r'/Subtype\s*/Image')));
      expect(pdfRaw, contains('11506705_Imagem1.mov'));
      expect(pdfRaw, contains('hist_11445854_11445854_Imagem1.png'));
      expect(pdfRaw, contains('hist_11481945_11481945_Imagem2.png'));
    },
  );
}
