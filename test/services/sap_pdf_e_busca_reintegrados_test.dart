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
}
