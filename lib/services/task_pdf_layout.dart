part of 'nota_sap_pdf_export_service.dart';

class _TaskPdfLayout {
  const _TaskPdfLayout(
    this.tarefa,
    this.vinculos,
    this.mensagens,
    this.arquivos,
    this.arquivoPorMensagem,
    this.fontes,
    this.geradoEm, {
    this.modoCompartilhamentoLeve = false,
  });

  final Task tarefa;
  final TaskPdfVinculos vinculos;
  final List<Mensagem> mensagens;
  final List<_ArquivoRelatorio> arquivos;
  final Map<int, int> arquivoPorMensagem;
  final List<String> fontes;
  final DateTime geradoEm;
  final bool modoCompartilhamentoLeve;

  static const _navy = PdfColor.fromInt(0xff183354);
  static const _blue = PdfColor.fromInt(0xff395586);
  static const _muted = PdfColor.fromInt(0xff4c617a);
  static const _light = PdfColor.fromInt(0xffecf4fe);
  static const _line = PdfColor.fromInt(0xffcad7e7);
  static const _amber = PdfColor.fromInt(0xff805014);

  String _data(DateTime? d) => d == null ? '-' : DateFormat('dd/MM/yyyy').format(d);
  String _hora(DateTime? d) =>
      d == null ? '-' : DateFormat('dd/MM/yyyy HH:mm').format(d.toLocal());
  String _juntar(Iterable<String?> dados) =>
      dados.whereType<String>().where((d) => d.trim().isNotEmpty).join(' / ');
  String _seguro(String? texto) => NotaSapPdfExportService._texto(
    texto?.replaceAll(
      RegExp(r'https?://[^\s]+[?&](?:token|sig|signature|x-amz-signature)=[^\s]+',
          caseSensitive: false),
      '[link temporário omitido]',
    ),
  );

  pw.Widget _texto(String? texto, {
    double tamanho = 9,
    bool destaque = false,
    PdfColor cor = _navy,
    int? linhas,
  }) => pw.Text(
    _seguro(texto),
    maxLines: linhas,
    style: pw.TextStyle(
      color: cor,
      fontSize: tamanho,
      lineSpacing: 2,
      fontWeight: destaque ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  pw.Widget _faixa(String titulo) => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(top: 11, bottom: 5),
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: const pw.BoxDecoration(
      color: _light,
      border: pw.Border(left: pw.BorderSide(color: _blue, width: 2)),
    ),
    child: _texto(titulo, tamanho: 10, destaque: true),
  );

  pw.Widget _tabela(List<String> colunas, List<List<String?>> linhas) =>
    pw.TableHelper.fromTextArray(
      headers: colunas,
      data: [for (final linha in linhas) [for (final valor in linha) _seguro(valor)]],
      headerStyle: pw.TextStyle(fontSize: 8, color: PdfColors.white, fontWeight: pw.FontWeight.bold),
      headerDecoration: const pw.BoxDecoration(color: _blue),
      cellStyle: const pw.TextStyle(fontSize: 8, color: _navy),
      oddRowDecoration: const pw.BoxDecoration(color: _light),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      border: pw.TableBorder.all(color: _line, width: .4),
    );

  List<pw.Widget> _listaVinculos(String fonte, List<List<String?>> linhas) => [
    _faixa('$fonte | ${linhas.length} vínculo(s) no relatório'),
    if (vinculos.fontesIndisponiveis.contains(fonte))
      _texto('Consulta indisponível nesta exportação.', cor: _amber)
    else if (linhas.isEmpty)
      _texto('Sem vínculos retornados.')
    else
      _tabela(['Número', 'Descrição', 'Status', 'Data de referência'], linhas),
  ];

  pw.Widget _foto(_ArquivoRelatorio arquivo, String titulo) => pw.Inseparable(
    child: pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 6, bottom: 5),
      padding: const pw.EdgeInsets.all(7),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _texto(titulo, destaque: true, linhas: 3),
          _texto(arquivo.nome, cor: _muted, linhas: 2),
          pw.SizedBox(height: 4),
          pw.Center(child: pw.Image(arquivo.foto!, fit: pw.BoxFit.contain, height: 180)),
        ],
      ),
    ),
  );

  List<pw.Widget> _mensagem(int indice, Mensagem msg) {
    final imagem = arquivoPorMensagem[indice];
    final arquivo = imagem == null ? null : arquivos[imagem];
    final titulo = '${indice + 1}. ${msg.usuarioNome ?? 'Autor não identificado'}'
        ' | ${_hora(msg.createdAt)}';
    return [
      pw.SizedBox(height: 5),
      _texto(titulo, destaque: true),
      if ((msg.refLabel ?? '').isNotEmpty)
        _texto('Referência: ${msg.refLabel}', cor: _muted),
      if (msg.conteudo.trim().isNotEmpty)
        for (final linha in msg.conteudo.trim().split('\n'))
          pw.Paragraph(
            text: _seguro(linha),
            style: const pw.TextStyle(fontSize: 9, color: _navy, lineSpacing: 2),
            margin: const pw.EdgeInsets.only(bottom: 2),
          ),
      if (msg.updatedAt != null && msg.updatedAt!.isAfter(msg.createdAt))
        _texto('Editada em ${_hora(msg.updatedAt)}', tamanho: 8, cor: _muted),
      if (msg.tipo == 'localizacao' && msg.localizacao != null)
        _texto(_juntar([
          msg.localizacao!['endereco']?.toString(),
          msg.localizacao!['lat']?.toString(),
          msg.localizacao!['lng']?.toString(),
        ])),
      if (arquivo?.foto != null)
        _foto(arquivo!, 'Foto da mensagem ${indice + 1} | ${_hora(msg.createdAt)}')
      else if (arquivo != null)
        _texto('Mídia: ${arquivo.nome} | ${_estado(arquivo)}', cor: _muted),
    ];
  }

  String _estado(_ArquivoRelatorio a) {
    if (a.omitidoCompartilhamentoLeve) {
      final mb = a.anexo.tamanhoBytes > 0
          ? ' (${(a.anexo.tamanhoBytes / (1024 * 1024)).toStringAsFixed(1)} MB)'
          : '';
      return 'Listado no inventário$mb; original completo em Exportar PDF / ZIP';
    }
    if (a.bytes == null) return 'Arquivo indisponível nesta exportação';
    if (a.foto != null) {
      return modoCompartilhamentoLeve
          ? 'Foto incluída no relatório'
          : 'Foto no relatório e original incorporado';
    }
    if (a.pdfVerificado == true && kIsWeb) {
      return modoCompartilhamentoLeve
          ? 'Páginas reproduzidas neste relatório'
          : 'Original incorporado; reprodução nas páginas complementares';
    }
    return 'Original incorporado';
  }

  List<String?> _periodo(String recurso, GanttSegment segmento) => [
    recurso,
    _juntar([segmento.tipoPeriodo, segmento.label]),
    _data(segmento.dataInicio),
    _data(segmento.dataFim),
  ];

  pw.MultiPage pagina() => pw.MultiPage(
    maxPages: 500,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(37, 28, 37, 25),
    header: (_) => pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 9),
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _blue)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _texto('TaskFlow | Relatório de atividade', tamanho: 12, destaque: true),
          _texto(_hora(geradoEm), tamanho: 8, cor: _muted),
        ],
      ),
    ),
    footer: (c) => pw.Container(
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _line)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _texto('Planejamento e execução', tamanho: 8, cor: _muted),
          _texto('Relatório base | ${c.pageNumber}/${c.pagesCount}', tamanho: 8, cor: _muted),
        ],
      ),
    ),
    build: (_) => [
      _texto(tarefa.tarefa, tamanho: 19, destaque: true),
      _texto('Identificador ${tarefa.id}', tamanho: 8, cor: _muted),
      if (fontes.isNotEmpty) ...[
        _faixa('Dados indisponíveis nesta exportação'),
        _texto((fontes.toSet().toList()..sort()).join(' | '), cor: _amber),
      ],
      _faixa('Resumo para planejamento e execução'),
      _tabela(
        ['Campo', 'Situação', 'Campo', 'Situação'],
        [
          ['Status', _juntar([tarefa.status, if (tarefa.statusNome != tarefa.status) tarefa.statusNome]), 'Tipo', tarefa.tipo],
          ['Prioridade', tarefa.prioridade, 'Coordenação', tarefa.coordenador],
          ['Instalações', tarefa.locais.join(', '), 'Regional / Divisão', _juntar([tarefa.regional, tarefa.divisao])],
          ['Segmento', tarefa.segmento, 'Tarefa principal', tarefa.parentId],
          ['Início geral', _data(tarefa.dataInicio), 'Fim geral', _data(tarefa.dataFim)],
          ['Horas previstas', tarefa.horasPrevistas?.toString(), 'Horas executadas', tarefa.horasExecutadas?.toString()],
          ['Executores', tarefa.executores.isEmpty ? tarefa.executor : tarefa.executores.join(', '), 'Equipes', tarefa.equipes.join(', ')],
          ['Frota', tarefa.frota, 'Conflito sinalizado', tarefa.hasConflict ? 'Sim' : 'Não'],
          ['Referência de ordem', tarefa.ordem, 'Referência de SI', tarefa.si],
          ['Precisa de SI', tarefa.precisaSi ? 'Sim' : 'Não', 'Tipo de registro', tarefa.isMainTask ? 'Tarefa principal' : 'Subtarefa'],
        ],
      ),
      if (tarefa.equipeExecutores?.isNotEmpty ?? false) ...[
        _faixa('Papéis na equipe'),
        _tabela(['Pessoa', 'Papel'], [
          for (final pessoa in tarefa.equipeExecutores!) [pessoa.executorNome, pessoa.papel],
        ]),
      ],
      _faixa('Períodos programados'),
      if (tarefa.ganttSegments.isEmpty && tarefa.executorPeriods.isEmpty && tarefa.frotaPeriods.isEmpty)
        _texto('Nenhum período específico cadastrado. Consulte as datas gerais acima.')
      else
        _tabela(['Recurso', 'Período', 'Início', 'Fim'], [
          for (final p in tarefa.ganttSegments) _periodo('Tarefa', p),
          for (final e in tarefa.executorPeriods)
            for (final p in e.periods) _periodo(e.executorNome, p),
          for (final f in tarefa.frotaPeriods)
            for (final p in f.periods) _periodo(f.frotaNome, p),
        ]),
      _faixa('Observações'),
      if ((tarefa.observacoes ?? '').trim().isEmpty)
        _texto('Sem observações.')
      else
        for (final linha in tarefa.observacoes!.trim().split('\n'))
          pw.Paragraph(text: _seguro(linha), style: const pw.TextStyle(fontSize: 9, color: _navy)),
      if (vinculos.subtarefas.isNotEmpty) ...[
        _faixa('Subtarefas vinculadas | ${vinculos.subtarefas.length} subtarefa(s)'),
        _tabela(
          ['Subtarefa', 'Status', 'Executores', 'Período'],
          [
            for (final sub in vinculos.subtarefas)
              [
                sub.tarefa,
                sub.status,
                sub.executores.isNotEmpty
                    ? sub.executores.join(', ')
                    : sub.executor,
                '${_data(sub.dataInicio)} a ${_data(sub.dataFim)}',
              ],
          ],
        ),
      ],
      if (vinculos.apoios.isNotEmpty) ...[
        _faixa('Apoios operacionais inter-divisões | ${vinculos.apoios.length} registro(s)'),
        _tabela(
          ['Tipo de apoio', 'Direção / Unidade', 'Criticidade', 'Status', 'Período'],
          [
            for (final ap in vinculos.apoios)
              [
                ap.tipo,
                _juntar([ap.direcao, ap.unidade]),
                ap.criticidade,
                ap.status,
                ap.periodo,
              ],
          ],
        ),
      ],
      ..._listaVinculos('Notas SAP', [
        for (final n in vinculos.notas)
          [n.nota, n.descricao, _juntar([n.statusSistema, n.statusUsuario]), _data(n.criadoEm)],
      ]),
      ..._listaVinculos('Ordens', [
        for (final o in vinculos.ordens)
          [o.ordem, o.textoBreve, _juntar([o.statusSistema, o.statusUsuario]), _data(o.tolerancia)],
      ]),
      ..._listaVinculos('SIs', [
        for (final s in vinculos.sis)
          [s.solicitacao, s.textoBreve, _juntar([s.statusSistema, s.statusUsuario]), _data(s.dataInicio)],
      ]),
      ..._listaVinculos('ATs', [
        for (final a in vinculos.ats)
          [a.autorzTrab, a.textoBreve, _juntar([a.statusSistema, a.statusUsuario]), _data(a.dataInicio)],
      ]),
      _faixa('Auditoria e registro da tarefa'),
      _tabela(['Criada em', 'Última atualização registrada'], [
        [_hora(tarefa.dataCriacao), _hora(tarefa.dataAtualizacao)],
      ]),
      _texto('O cadastro da atividade fornece as datas acima. O detalhamento de alterações por campo e por autor não está disponível nesta fonte.', cor: _muted),
      _faixa('Chat da tarefa | ${mensagens.length} mensagem(ns)'),
      if (fontes.contains('Chat da tarefa'))
        _texto('Consulta ao chat indisponível nesta exportação.', cor: _amber)
      else if (mensagens.isEmpty)
        _texto('Nenhuma mensagem disponível para exportar.')
      else
        for (final (indice, msg) in mensagens.indexed) ..._mensagem(indice, msg),
      _faixa('Inventário de anexos | ${arquivos.length} arquivo(s)'),
      if (arquivos.isEmpty)
        _texto('Nenhum arquivo disponível no inventário.')
      else
        _tabela(['Arquivo no pacote', 'Origem', 'Disponibilidade'], [
          for (final a in arquivos.indexed)
            [
              a.$2.nome,
              _juntar([
                a.$2.anexo.legenda,
                for (final referencia in arquivoPorMensagem.entries)
                  if (referencia.value == a.$1) 'Chat, mensagem ${referencia.key + 1}',
              ]),
              _estado(a.$2),
            ],
        ]),
      for (final (indice, arquivo) in arquivos.indexed)
        if (arquivo.foto != null && !arquivoPorMensagem.containsValue(indice))
          _foto(arquivo, arquivo.anexo.legenda ?? 'Anexo'),
    ],
  );
}
