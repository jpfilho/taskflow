part of 'nota_sap_pdf_export_service.dart';

/// Item resumido de apoio operacional inter-divisões para exibição no PDF da tarefa.
typedef TaskPdfApoioResumoItem = ({
  String tipo,
  String direcao,
  String unidade,
  String criticidade,
  String status,
  String periodo,
});

/// Snapshot dos vínculos já consultados no detalhamento da tarefa.
class TaskPdfVinculos {
  const TaskPdfVinculos({
    this.notas = const [],
    this.ordens = const [],
    this.ats = const [],
    this.sis = const [],
    this.subtarefas = const [],
    this.apoios = const [],
    this.fontesIndisponiveis = const [],
  });

  final List<NotaSAP> notas;
  final List<Ordem> ordens;
  final List<AT> ats;
  final List<SI> sis;
  final List<Task> subtarefas;
  final List<TaskPdfApoioResumoItem> apoios;
  final List<String> fontesIndisponiveis;
}

class TaskPdfExportService {
  const TaskPdfExportService({
    this.onProgresso,
    this.modoCompartilhamento = false,
  });

  final void Function(String etapa)? onProgresso;
  /// Quando `true` (fluxo "Compartilhar PDF"), evita embutir binários pesados (> 5 MB ou HEIC brutos)
  /// caso o volume total de anexos ultrapasse 18 MB, mantendo o PDF leve (< 15 MB) e compatível com
  /// Web Share API do navegador (limite 50 MB), Outlook/E-mail (.eml <= 25 MB) e WhatsApp.
  final bool modoCompartilhamento;

  static const int _limiteTotalCompartilhamentoCompletoBytes = 18 * 1024 * 1024;
  static const int _limiteIndividualAnexoCompartilhamentoBytes = 5 * 1024 * 1024;

  Future<Uint8List> exportar({
    required Task tarefa,
    required TaskPdfVinculos vinculos,
    required String nomePdf,
    required bool zip,
  }) async {
    final anexosService = AnexoService();
    final notasService = NotaSapAnaliseService();
    final arquivos = <_TaskPdfArquivo>[];
    final fontes = [...vinculos.fontesIndisponiveis];
    var mensagens = <Mensagem>[];
    var subtarefas = [...vinculos.subtarefas];

    final subtarefasFuture = () async {
      if (subtarefas.isNotEmpty || !tarefa.isMainTask) return;
      try {
        subtarefas = await TaskService()
            .getSubtasks(tarefa.id)
            .timeout(const Duration(seconds: 15));
      } catch (_) {}
    }();

    final mensagensFuture = () async {
      try {
        mensagens = await ChatService()
            .listarMensagensDaTarefaParaRelatorio(tarefa.id)
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        fontes.add('Chat da tarefa');
      }
    }();
    final anexosFuture = () async {
      try {
        final anexos = await anexosService
            .getAnexosByTaskId(tarefa.id, propagarFalha: true)
            .timeout(const Duration(seconds: 30));
        for (final anexo in anexos.where((a) => a.taskId == tarefa.id)) {
          arquivos.add(_TaskPdfArquivo(
            chave: ('anexos-tarefas', anexo.caminhoArquivo),
            nome: anexo.nomeArquivo,
            mime: anexo.mimeType,
            legenda: 'Anexo da tarefa',
            tamanhoEstimadoBytes: anexo.tamanhoBytes,
            ler: () => anexosService.downloadAnexo(anexo),
          ));
        }
      } catch (_) {
        fontes.add('Anexos da tarefa');
      }
    }();
    final notasFuture = () async {
      for (final nota in vinculos.notas) {
        try {
          final anexos = await notasService
              .listarAnexos(nota.id)
              .timeout(const Duration(seconds: 20));
          for (final anexo in anexos.where((a) => a.notaSapId == nota.id)) {
            arquivos.add(_TaskPdfArquivo(
              chave: (anexo.bucketNome, anexo.caminhoArquivo),
              nome: NotaSapAnaliseService.resolveDownloadFileName(anexo),
              mime: anexo.mimeType,
              legenda: [
                'Nota SAP ${nota.nota}',
                if ((anexo.legenda ?? '').trim().isNotEmpty) anexo.legenda!,
              ].join(' | '),
              tamanhoEstimadoBytes: anexo.tamanhoBytes,
              ler: () => notasService.lerBytesAnexo(anexo),
            ));
          }
        } catch (_) {
          fontes.add('Anexos da nota ${nota.nota}');
        }
      }
    }();
    await Future.wait([
      mensagensFuture,
      anexosFuture,
      notasFuture,
      subtarefasFuture,
    ]);

    final vinculosCompletos = TaskPdfVinculos(
      notas: vinculos.notas,
      ordens: vinculos.ordens,
      ats: vinculos.ats,
      sis: vinculos.sis,
      subtarefas: subtarefas,
      apoios: vinculos.apoios,
      fontesIndisponiveis: vinculos.fontesIndisponiveis,
    );

    final arquivosDaTarefa = {for (final a in arquivos) a.chave: a};
    final midiaPorMensagem = <int, _TaskPdfArquivo>{};
    for (final (indice, mensagem) in mensagens.indexed) {
      final url = mensagem.arquivoUrl;
      if (url == null || url.trim().isEmpty) continue;
      final caminho = anexosService.caminhoMidiaChat(tarefa.id, url);
      final chave = ('anexos-tarefas', caminho ?? 'chat-${mensagem.id ?? indice}');
      final arquivo = arquivosDaTarefa[chave] ??
          _TaskPdfArquivo(
            chave: chave,
            nome: caminho?.split('/').last.replaceFirst(RegExp(r'^\d+-'), '') ??
                'midia-chat-${indice + 1}',
            legenda: 'Chat | Mensagem ${indice + 1}',
            ler: caminho == null
                ? null
                : () => anexosService.downloadAnexo(
                      Anexo(
                        taskId: tarefa.id,
                        nomeArquivo: '',
                        tipoArquivo: mensagem.tipo ?? '',
                        caminhoArquivo: caminho,
                        tamanhoBytes: 0,
                      ),
                    ),
          );
      if (!arquivosDaTarefa.containsKey(chave)) {
        arquivos.add(arquivo);
        arquivosDaTarefa[chave] = arquivo;
      }
      midiaPorMensagem[indice] = arquivo;
    }
    return gerar(
      tarefa: tarefa,
      vinculos: vinculosCompletos,
      nomePdf: nomePdf,
      zip: zip,
      mensagens: mensagens,
      fontesIndisponiveis: fontes,
      arquivos: [
        for (final a in arquivos)
          (
            nome: a.nome,
            mime: a.mime,
            legenda: a.legenda,
            ler: a.ler,
          ),
      ],
      tamanhosEstimadosPorIndice: {
        for (final (idx, a) in arquivos.indexed)
          if (a.tamanhoEstimadoBytes != null) idx: a.tamanhoEstimadoBytes!,
      },
      arquivoPorMensagem: {
        for (final entrada in midiaPorMensagem.entries)
          entrada.key: arquivos.indexOf(entrada.value),
      },
    );
  }

  Future<Uint8List> gerar({
    required Task tarefa,
    required TaskPdfVinculos vinculos,
    required String nomePdf,
    required bool zip,
    List<Mensagem> mensagens = const [],
    List<String> fontesIndisponiveis = const [],
    List<
        ({
          String nome,
          String? mime,
          String legenda,
          Future<Uint8List> Function()? ler,
        })> arquivos = const [],
    Map<int, int> tamanhosEstimadosPorIndice = const {},
    Map<int, int> arquivoPorMensagem = const {},
    DateTime? geradoEm,
  }) async {
    final lidos = <_ArquivoRelatorio>[];
    final nomes = <String>{};
    var somaEstimadaBytes = 0;
    for (var i = 0; i < arquivos.length; i++) {
      somaEstimadaBytes += tamanhosEstimadosPorIndice[i] ?? 0;
    }
    final usarEdicaoLeveCompartilhamento = !zip &&
        modoCompartilhamento &&
        somaEstimadaBytes > _limiteTotalCompartilhamentoCompletoBytes;

    bool devePularDownloadNoCompartilhamentoLeve(int idx) {
      if (!usarEdicaoLeveCompartilhamento) return false;
      final arq = arquivos[idx];
      final nomeLower = arq.nome.toLowerCase();
      final mimeLower = (arq.mime ?? '').toLowerCase();
      final ehHeic = nomeLower.endsWith('.heic') ||
          nomeLower.endsWith('.heif') ||
          mimeLower.contains('heic') ||
          mimeLower.contains('heif');
      if (ehHeic) return true;
      final tam = tamanhosEstimadosPorIndice[idx] ?? 0;
      if (tam > _limiteIndividualAnexoCompartilhamentoBytes) return true;
      return false;
    }

    final omitidosLeve = List<bool>.generate(
      arquivos.length,
      devePularDownloadNoCompartilhamentoLeve,
    );
    final indicesParaBaixar = <int>[
      for (var i = 0; i < arquivos.length; i++)
        if (!omitidosLeve[i]) i,
    ];

    final bytesPorIndice = List<Uint8List?>.filled(arquivos.length, null);
    if (indicesParaBaixar.isNotEmpty) {
      var concluidos = 0;
      if (indicesParaBaixar.length > 1) {
        onProgresso?.call('0/${indicesParaBaixar.length}');
      }
      const concorrencia = 5;
      for (var inicio = 0;
          inicio < indicesParaBaixar.length;
          inicio += concorrencia) {
        final fim = (inicio + concorrencia < indicesParaBaixar.length)
            ? inicio + concorrencia
            : indicesParaBaixar.length;
        await Future.wait([
          for (var pos = inicio; pos < fim; pos++)
            () async {
              final idx = indicesParaBaixar[pos];
              try {
                final dados = await arquivos[idx]
                    .ler
                    ?.call()
                    .timeout(const Duration(seconds: 60));
                if (dados != null && dados.isNotEmpty) {
                  bytesPorIndice[idx] = dados;
                  if (usarEdicaoLeveCompartilhamento &&
                      dados.length >
                          _limiteIndividualAnexoCompartilhamentoBytes) {
                    bytesPorIndice[idx] = null;
                    omitidosLeve[idx] = true;
                  }
                }
              } catch (_) {
                // O inventário continua identificando o arquivo indisponível.
              } finally {
                concluidos++;
                if (indicesParaBaixar.length > 1) {
                  onProgresso?.call('$concluidos/${indicesParaBaixar.length}');
                }
              }
            }(),
        ]);
      }
    }

    for (final (indice, arquivo) in arquivos.indexed) {
      if (kIsWeb) {
        await Future<void>.delayed(Duration.zero);
      }
      final seguro = arquivo.nome
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
      final baseBruta = seguro.isEmpty ? 'anexo-${indice + 1}' : seguro;
      final bytes = bytesPorIndice[indice];
      final anexoStub = NotaSapAnexo(
        id: 'arquivo-${indice + 1}',
        notaSapId: tarefa.id,
        nomeArquivo: baseBruta,
        nomeOriginal: arquivo.nome,
        tipoArquivo: NotaAnexoTipo.deduzir(arquivo.mime, baseBruta),
        caminhoArquivo: '',
        tamanhoBytes: bytes?.length ?? 0,
        mimeType: arquivo.mime,
        legenda: arquivo.legenda,
      );
      final formato = NotaSapPdfExportService._detectarFormatoBinario(
        bytes,
        anexoStub,
        baseBruta,
      );
      final base = NotaSapPdfExportService._normalizarExtensaoPorContainer(
        baseBruta,
        formato,
      );
      final ext = base.lastIndexOf('.');
      var nome = base;
      for (var n = 2; !nomes.add(nome.toLowerCase()); n++) {
        nome = ext > 0
            ? '${base.substring(0, ext)}_$n${base.substring(ext)}'
            : '${base}_$n';
      }
      final pdf = formato.tipo == NotaAnexoTipo.pdf && formato.containerConfirmado;
      final ehHeic = formato.extensaoCanonica == 'heic' ||
          formato.mimeType.contains('heic') ||
          formato.mimeType.contains('heif');
      pw.MemoryImage? foto;
      if (bytes != null && !pdf) {
        if (formato.tipo == NotaAnexoTipo.imagem && !ehHeic) {
          try {
            foto = pw.MemoryImage(bytes);
          } catch (_) {
            // O arquivo completo continua no pacote, mesmo sem prévia.
          }
        } else if (formato.tipo == NotaAnexoTipo.video) {
          final frame = await NotaSapPdfExportService._extrairFrameVideoWeb(
            bytes,
            formato.mimeType,
          );
          if (frame != null && frame.isNotEmpty) {
            try {
              foto = pw.MemoryImage(frame);
            } catch (_) {}
          }
        }
      }
      lidos.add(_ArquivoRelatorio(
        NotaSapAnexo(
          id: 'arquivo-${indice + 1}',
          notaSapId: tarefa.id,
          nomeArquivo: nome,
          nomeOriginal: arquivo.nome,
          tipoArquivo: pdf ? NotaAnexoTipo.pdf : formato.tipo,
          caminhoArquivo: '',
          tamanhoBytes:
              bytes?.length ?? tamanhosEstimadosPorIndice[indice] ?? 0,
          mimeType: pdf ? 'application/pdf' : formato.mimeType,
          legenda: arquivo.legenda,
        ),
        nome,
        bytes,
        foto,
        pdfVerificado: pdf,
        tipoDetectado: formato.tipo,
        mimeDetectado: formato.mimeType,
        omitidoCompartilhamentoLeve: omitidosLeve[indice],
      ));
    }

    final doc = pw.Document(title: 'Relatório de atividade', author: 'TaskFlow');
    final layout = _TaskPdfLayout(
      tarefa,
      vinculos,
      mensagens,
      lidos,
      arquivoPorMensagem,
      fontesIndisponiveis,
      geradoEm ?? DateTime.now(),
      modoCompartilhamentoLeve: usarEdicaoLeveCompartilhamento,
    );
    if (!kIsWeb && !usarEdicaoLeveCompartilhamento) {
      NotaSapPdfExportService._incorporarOriginais(doc.document, lidos);
    }
    doc.addPage(layout.pagina());
    if (indicesParaBaixar.length > 1) {
      onProgresso?.call('compondo');
      if (kIsWeb) await Future<void>.delayed(Duration.zero);
    }
    final pdf = await NotaSapPdfExportService._comporWeb(
      await doc.save(),
      lidos,
      referenciaTarefa: tarefa.id,
      incorporarOriginais: !usarEdicaoLeveCompartilhamento,
    );
    if (!zip) return pdf;
    final pacote = Archive()..addFile(ArchiveFile(nomePdf, pdf.length, pdf));
    for (final arquivo in lidos) {
      final bytes = arquivo.bytes;
      if (bytes != null) {
        pacote.addFile(ArchiveFile('anexos_originais/${arquivo.nome}', bytes.length, bytes));
      }
    }
    final bytes = ZipEncoder().encode(pacote);
    if (bytes == null) throw StateError('Não foi possível gerar o ZIP.');
    return Uint8List.fromList(bytes);
  }
}

class _TaskPdfArquivo {
  const _TaskPdfArquivo({
    required this.chave,
    required this.nome,
    required this.legenda,
    this.mime,
    this.tamanhoEstimadoBytes,
    this.ler,
  });

  final (String, String) chave;
  final String nome;
  final String legenda;
  final String? mime;
  final int? tamanhoEstimadoBytes;
  final Future<Uint8List> Function()? ler;
}
