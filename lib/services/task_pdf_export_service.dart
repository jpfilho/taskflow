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
  const TaskPdfExportService();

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
    List<({String nome, String? mime, String legenda,
        Future<Uint8List> Function()? ler})> arquivos = const [],
    Map<int, int> arquivoPorMensagem = const {},
    DateTime? geradoEm,
  }) async {
    final lidos = <_ArquivoRelatorio>[];
    final nomes = <String>{};
    for (final (indice, arquivo) in arquivos.indexed) {
      final seguro = arquivo.nome
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
      final baseBruta = seguro.isEmpty ? 'anexo-${indice + 1}' : seguro;
      Uint8List? bytes;
      try {
        final dados = await arquivo.ler?.call().timeout(const Duration(seconds: 25));
        if (dados != null && dados.isNotEmpty) bytes = dados;
      } catch (_) {
        // O inventário continua identificando o arquivo indisponível.
      }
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
      pw.MemoryImage? foto;
      if (bytes != null && !pdf) {
        if (formato.tipo == NotaAnexoTipo.imagem) {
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
          tamanhoBytes: bytes?.length ?? 0,
          mimeType: pdf ? 'application/pdf' : formato.mimeType,
          legenda: arquivo.legenda,
        ),
        nome,
        bytes,
        foto,
        pdfVerificado: pdf,
        tipoDetectado: formato.tipo,
        mimeDetectado: formato.mimeType,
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
    );
    if (!kIsWeb) NotaSapPdfExportService._incorporarOriginais(doc.document, lidos);
    doc.addPage(layout.pagina());
    final pdf = await NotaSapPdfExportService._comporWeb(
      await doc.save(), lidos, referenciaTarefa: tarefa.id,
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
    this.ler,
  });

  final (String, String) chave;
  final String nome;
  final String legenda;
  final String? mime;
  final Future<Uint8List> Function()? ler;
}
