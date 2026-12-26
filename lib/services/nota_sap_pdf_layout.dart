part of 'nota_sap_pdf_export_service.dart';

class _NotaSapPdfLayout {
  _NotaSapPdfLayout(
    this.nota,
    this.historico,
    this.arquivos,
    this.arquivosHistorico,
    this.geradoEm,
  );

  final NotaSAP nota;
  final ResultadoHistoricoSalaPdf historico;
  final List<_ArquivoRelatorio> arquivos;
  final Map<String, List<_ArquivoRelatorio>> arquivosHistorico;
  final DateTime geradoEm;

  static const _navy = PdfColor.fromInt(0xff183354);
  static const _blue = PdfColor.fromInt(0xff395586);
  static const _ink = PdfColor.fromInt(0xff172b47);
  static const _muted = PdfColor.fromInt(0xff4c617a);
  static const _line = PdfColor.fromInt(0xffcad7e7);
  static const _soft = PdfColor.fromInt(0xfff4f7fa);
  static const _summary = PdfColor.fromInt(0xffecf4fe);
  static const _amber = PdfColor.fromInt(0xff805014);
  static const _amberFill = PdfColor.fromInt(0xfffff1cc);
  static const _green = PdfColor.fromInt(0xff215c3d);
  static const _greenFill = PdfColor.fromInt(0xffdef5e8);
  static const _red = PdfColor.fromInt(0xff842b32);
  static const _redFill = PdfColor.fromInt(0xffffe8eb);

  String _data(DateTime? data) =>
      data == null ? 'Não informada' : DateFormat('dd/MM/yyyy').format(data);
  String _t(String? v) => NotaSapPdfExportService._texto(v);
  String _combinar(Iterable<String?> valores) =>
      valores.whereType<String>().where((v) => v.trim().isNotEmpty).join(' / ');

  pw.Text _text(
    String? v, {
    double size = 9,
    bool bold = false,
    PdfColor color = _ink,
    int? maxLines,
  }) => pw.Text(
    _t(v),
    maxLines: maxLines,
    style: pw.TextStyle(
      color: color,
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      lineSpacing: 2,
    ),
  );

  pw.Widget _box(
    pw.Widget child, {
    PdfColor fill = _soft,
    double padding = 9,
  }) => pw.Container(
    width: double.infinity,
    padding: pw.EdgeInsets.all(padding),
    decoration: pw.BoxDecoration(
      color: fill,
      border: pw.Border.all(color: _line, width: .6),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: child,
  );

  pw.Widget _section(String text) => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(top: 10, bottom: 5),
    padding: const pw.EdgeInsets.fromLTRB(8, 5, 6, 5),
    decoration: const pw.BoxDecoration(
      color: _soft,
      border: pw.Border(left: pw.BorderSide(color: _blue, width: 2)),
    ),
    child: _text(text, size: 10, bold: true, color: _navy),
  );

  pw.Widget _field(String label, String? value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 4, bottom: 2),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _text(label, size: 7.5, bold: true, color: _muted),
        _text(value, size: 8.5, maxLines: 3),
      ],
    ),
  );

  pw.Widget _columns(List<(String, String?)> a, List<(String, String?)> b) =>
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [for (final f in a) _field(f.$1, f.$2)],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [for (final f in b) _field(f.$1, f.$2)],
            ),
          ),
        ],
      );

  pw.Widget _badge(String label, PdfColor ink, PdfColor fill) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 6),
    decoration: pw.BoxDecoration(
      color: fill,
      border: pw.Border.all(color: ink, width: .5),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: _text(label, size: 7.5, bold: true, color: ink, maxLines: 2),
  );

  List<pw.Widget> _badges(NotaSAP n) {
    final prioridade = n.textPrioridade?.trim() ?? '';
    final alta = prioridade.toLowerCase().contains('alta');
    return [
      n.estaAberta
          ? _badge('Aberta', _amber, _amberFill)
          : _badge('Concluída', _green, _greenFill),
      if (prioridade.isNotEmpty)
        _badge(
          'Prioridade: $prioridade',
          alta ? _red : _amber,
          alta ? _redFill : _amberFill,
        ),
    ];
  }

  pw.Widget _header(pw.Context _) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    padding: const pw.EdgeInsets.only(bottom: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _blue, width: 1)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _text('TaskFlow', bold: true, size: 15, color: _navy),
            _text('Relatório Gerencial da Nota SAP', size: 8, color: _blue),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            _text('Nota SAP: ${nota.nota}', size: 8.5, bold: true),
            _text(
              'Gerado em ${DateFormat('dd/MM/yyyy HH:mm').format(geradoEm)}',
              size: 7.5,
              color: _muted,
            ),
          ],
        ),
      ],
    ),
  );

  pw.Widget _footer(pw.Context ctx) => pw.Container(
    padding: const pw.EdgeInsets.only(top: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _line, width: .6)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        _text(
          'TaskFlow - Uso gerencial, planejamento e campo',
          size: 7,
          color: _muted,
        ),
        _text(
          'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
          size: 7,
          color: _muted,
        ),
      ],
    ),
  );

  pw.Widget _resumo() => _box(
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _text('NOTA SAP', bold: true, size: 7, color: _muted),
                _text(nota.nota, bold: true, size: 21, color: _navy),
              ],
            ),
            pw.Wrap(spacing: 4, runSpacing: 3, children: _badges(nota)),
          ],
        ),
        pw.Divider(color: _line, thickness: .6),
        _columns(
          [
            ('Tipo da nota', nota.tipo),
            ('Chave da instalação', historico.chaveInstalacao),
            ('Local', nota.local),
            ('Equipamento', nota.equipamento),
            ('Notificador', nota.notificacao),
          ],
          [
            (
              'Situação / Status SAP',
              _combinar([nota.statusSistema, nota.statusUsuario]),
            ),
            (
              'Vencimento',
              _data(nota.dataVencimento ?? nota.conclusaoDesejada),
            ),
            ('Sala / Estrutura', nota.sala),
            ('Local de instalação SAP', nota.localInstalacao),
            ('Centro de trabalho responsável', nota.centroTrabalhoResponsavel),
          ],
        ),
      ],
    ),
    fill: _summary,
  );

  String _tamanhoBytes(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _situacaoNoPdf(_ArquivoRelatorio a) {
    if (a.bytes == null) return 'Conteúdo indisponível';
    if (a.ehVideo) {
      return a.foto != null
          ? 'Quadro visível e vídeo original embutido'
          : 'Vídeo original embutido no PDF';
    }
    if (a.foto != null) return 'Foto visível e arquivo original';
    if (a.tipoEfetivo == NotaAnexoTipo.pdf && kIsWeb) {
      return 'Original embutido; páginas quando legíveis';
    }
    return 'Arquivo original embutido';
  }

  String _nomeInventario(_ArquivoRelatorio a) {
    if (a.nomeRegistradoOriginal != null &&
        a.nomeRegistradoOriginal!.isNotEmpty) {
      return '${a.nome} (no SAP: ${a.nomeRegistradoOriginal})';
    }
    return a.nome;
  }

  pw.Widget _inventarioLista(List<_ArquivoRelatorio> lista) =>
      pw.TableHelper.fromTextArray(
        headers: const ['Arquivo', 'Tipo', 'Legenda', 'Situação no PDF'],
        data: [
          for (final a in lista)
            [
              _t(_nomeInventario(a)),
              _t(a.tipoEfetivo.label),
              _t(a.anexo.legenda),
              _t(_situacaoNoPdf(a)),
            ],
        ],
        columnWidths: const {
          0: pw.FlexColumnWidth(2.2),
          1: pw.FlexColumnWidth(.9),
          2: pw.FlexColumnWidth(2.4),
          3: pw.FlexColumnWidth(2.2),
        },
        headerStyle: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: _navy,
        ),
        headerDecoration: const pw.BoxDecoration(color: _summary),
        cellStyle: const pw.TextStyle(fontSize: 8, color: _ink),
        cellPadding: const pw.EdgeInsets.all(5),
        border: pw.TableBorder.all(color: _line, width: .5),
        cellAlignments: const {
          0: pw.Alignment.centerLeft,
          1: pw.Alignment.centerLeft,
          2: pw.Alignment.centerLeft,
          3: pw.Alignment.centerLeft,
        },
      );

  pw.Widget _inventario() => _inventarioLista(arquivos);

  pw.Widget _midiaCard(
    _ArquivoRelatorio arquivo,
    int indice, {
    required int total,
    String? secaoTitulo,
    String? prefixoRotulo,
  }) {
    final tamanho = _tamanhoBytes(arquivo.bytes?.length);
    final rotuloBase = arquivo.ehVideo
        ? (arquivo.foto != null ? 'Vídeo (quadro capturado)' : 'Vídeo anexado')
        : 'Foto';
    final prefixo = prefixoRotulo != null ? '$prefixoRotulo - ' : '';
    final nomeIncorporado = arquivo.nomeIncorporacao ?? arquivo.nome;
    return pw.Inseparable(
      child: pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (indice == 1 && secaoTitulo != null) _section(secaoTitulo),
            _box(
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _text(
                    '$prefixo$rotuloBase $indice/$total: ${arquivo.nome}${tamanho.isNotEmpty ? ' ($tamanho)' : ''}',
                    size: 9,
                    bold: true,
                    maxLines: 3,
                  ),
                  if (arquivo.nomeRegistradoOriginal != null)
                    _text(
                      'Nome registrado originalmente no SAP GOS: ${arquivo.nomeRegistradoOriginal} (convertido para extensão real de vídeo)',
                      size: 7.5,
                      color: _amber,
                      maxLines: 2,
                    ),
                  if (arquivo.anexo.legenda?.trim().isNotEmpty == true)
                    _text(
                      'Legenda: ${arquivo.anexo.legenda}',
                      size: 8.5,
                      maxLines: 4,
                    ),
                  pw.SizedBox(height: 6),
                  if (arquivo.foto != null)
                    _box(
                      pw.Center(
                        child: pw.Image(
                          arquivo.foto!,
                          fit: pw.BoxFit.contain,
                          width: 460,
                          height: 238,
                        ),
                      ),
                      padding: 3,
                    )
                  else
                    _box(
                      _text(
                        arquivo.bytes != null
                            ? 'Arquivo de mídia sem pré-visualização estática nesta plataforma. O arquivo original completo ($nomeIncorporado) está embutido neste PDF e disponível para download/envio direto.'
                            : 'Conteúdo binário indisponível no servidor de armazenamento.',
                        size: 8,
                        color: _navy,
                        maxLines: 3,
                      ),
                      fill: _summary,
                      padding: 6,
                    ),
                  pw.SizedBox(height: 4),
                  _text(
                    'Arquivo original embutido no PDF: $nomeIncorporado',
                    size: 7.5,
                    color: _muted,
                    maxLines: 2,
                  ),
                ],
              ),
              fill: PdfColors.white,
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _metric(String label, int total, PdfColor fill, PdfColor ink) =>
      pw.Expanded(
        child: _box(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _text(label, size: 7.5, color: ink),
              _text('$total', size: 14, bold: true, color: ink),
            ],
          ),
          fill: fill,
          padding: 6,
        ),
      );

  pw.Widget _historicoCabecalho() {
    final total = historico.notas.length;
    final abertas = historico.notas.where((n) => n.estaAberta).length;
    final semLocal =
        historico.status == StatusHistoricoSalaPdf.semSalaOuInstalacao;
    final notasComAnexos =
        arquivosHistorico.values.where((l) => l.isNotEmpty).length;
    final totalAnexosHist = arquivosHistorico.values.fold<int>(
      0,
      (acc, l) => acc + l.length,
    );
    return pw.Inseparable(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _section('5. Histórico da mesma instalação SAP e sala'),
          if (semLocal)
            _box(
              _text(
                'Instalação ou sala sem identificação suficiente para consulta.',
              ),
            )
          else ...[
            _box(
              _columns(
                [('Instalação canônica', historico.chaveInstalacao)],
                [('Sala / Estrutura', historico.salaNormalizada)],
              ),
              padding: 5,
            ),
            pw.SizedBox(height: 5),
            pw.Row(
              children: [
                _metric('Total de notas', total, _summary, _navy),
                pw.SizedBox(width: 5),
                _metric('Notas abertas', abertas, _amberFill, _amber),
                pw.SizedBox(width: 5),
                _metric(
                  'Notas concluídas',
                  total - abertas,
                  _greenFill,
                  _green,
                ),
                if (totalAnexosHist > 0) ...[
                  pw.SizedBox(width: 5),
                  _metric(
                    'Anexos do histórico',
                    totalAnexosHist,
                    _summary,
                    _blue,
                  ),
                ],
              ],
            ),
            if (totalAnexosHist > 0) ...[
              pw.SizedBox(height: 5),
              _box(
                _text(
                  '$totalAnexosHist anexo(s) encontrado(s) em $notasComAnexos nota(s) do histórico — fotos/quadros exibidos nas respectivas notas abaixo e arquivos originais incorporados ao PDF.',
                  size: 8,
                  color: _navy,
                ),
                fill: _summary,
                padding: 5,
              ),
            ],
            pw.SizedBox(height: 5),
            _text(
              'Escopo: notas da instalação e sala indicadas, sem limite por ano '
              'ou pela data de criação da nota atual. O Histórico do Ativo na tela '
              'pode mostrar um conjunto diferente por seus critérios de seleção.',
              size: 7.5,
              color: _muted,
            ),
            if (total == 0)
              _text('Nenhuma outra nota encontrada para este recorte.'),
          ],
        ],
      ),
    );
  }

  List<pw.Widget> _historicoItemWidgets(NotaSAP n, int indice) {
    final anexosHist = arquivosHistorico[n.id] ?? const <_ArquivoRelatorio>[];
    final midiasHist = anexosHist
        .where((a) => a.foto != null || a.ehVideo)
        .toList();
    return [
      pw.Inseparable(
        child: pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6),
          child: _box(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: _text(
                        '$indice. Nota SAP ${n.nota}',
                        bold: true,
                        size: 9,
                      ),
                    ),
                    pw.Wrap(
                      spacing: 4,
                      children: [
                        if (anexosHist.isNotEmpty)
                          _badge(
                            '${anexosHist.length} anexo(s)',
                            _blue,
                            _summary,
                          ),
                        ..._badges(n),
                      ],
                    ),
                  ],
                ),
                _columns(
                  [
                    (
                      'Criação / Encerramento',
                      '${_data(n.criadoEm)} / ${_data(n.encerramento)}',
                    ),
                    ('Equipamento', n.equipamento),
                  ],
                  [
                    (
                      'Status SAP',
                      _combinar([n.statusSistema, n.statusUsuario]),
                    ),
                    ('Ordem', n.ordem),
                  ],
                ),
                pw.SizedBox(height: 3),
                _box(_text(n.descricao, maxLines: 5), padding: 4),
                if (anexosHist.isNotEmpty) ...[
                  pw.SizedBox(height: 5),
                  _text(
                    'Evidências anexadas à Nota SAP ${n.nota} (${anexosHist.length}):',
                    size: 8,
                    bold: true,
                    color: _navy,
                  ),
                  pw.SizedBox(height: 3),
                  _inventarioLista(anexosHist),
                ],
              ],
            ),
            fill: PdfColors.white,
          ),
        ),
      ),
      for (var j = 0; j < midiasHist.length; j++)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 4),
          child: _midiaCard(
            midiasHist[j],
            j + 1,
            total: midiasHist.length,
            prefixoRotulo: 'Histórico Nota ${n.nota}',
          ),
        ),
    ];
  }

  pw.MultiPage pagina() {
    final midiasVisuais = arquivos
        .where((a) => a.foto != null || a.ehVideo)
        .toList();
    final disponiveis = arquivos.where((a) => a.bytes != null).length;
    return pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 26, 30, 26),
      header: _header,
      footer: _footer,
      maxPages: 500,
      build: (_) => [
        _section('1. Resumo executivo da nota atual'),
        _resumo(),
        if (_combinar([
          nota.ordem,
          nota.tarefaNome,
          nota.tarefaStatus,
        ]).isNotEmpty) ...[
          _section('Vínculos com ordem e tarefa'),
          _box(
            _columns(
              [('Ordem SAP', nota.ordem)],
              [
                (
                  'Tarefa vinculada / Status',
                  _combinar([nota.tarefaNome, nota.tarefaStatus]),
                ),
              ],
            ),
          ),
        ],
        _section('2. Descrição da nota atual'),
        _box(_text(nota.descricao)),
        if (nota.detalhes?.trim().isNotEmpty == true)
          pw.Paragraph(
            text: _t(nota.detalhes),
            style: const pw.TextStyle(fontSize: 8.5),
          ),
        _section('3. Datas de planejamento e acompanhamento'),
        _box(
          _columns(
            [
              ('Criação da nota', _data(nota.criadoEm)),
              ('Início desejado', _data(nota.inicioDesejado)),
              ('Início de avaria', _data(nota.inicioAvaria)),
              ('Encerramento', _data(nota.encerramento)),
            ],
            [
              ('Vencimento', _data(nota.dataVencimento)),
              ('Conclusão desejada', _data(nota.conclusaoDesejada)),
              ('Fim de avaria', _data(nota.fimAvaria)),
              ('Última modificação', _data(nota.modificadoEm)),
            ],
          ),
        ),
        _section(
          '4. Inventário de evidências da nota atual (${arquivos.length})',
        ),
        if (arquivos.isEmpty)
          _box(_text('Nenhum arquivo anexado.'))
        else ...[
          _inventario(),
          pw.SizedBox(height: 5),
          _box(
            _text(
              '$disponiveis de ${arquivos.length} arquivos disponíveis para incorporação.',
              size: 8,
              color: _navy,
            ),
            fill: _summary,
            padding: 5,
          ),
        ],
        for (var i = 0; i < midiasVisuais.length; i++)
          _midiaCard(
            midiasVisuais[i],
            i + 1,
            total: midiasVisuais.length,
            secaoTitulo:
                '4.1. Evidências visuais da nota (${midiasVisuais.length})',
          ),
        _historicoCabecalho(),
        for (var i = 0; i < historico.notas.length; i++)
          ..._historicoItemWidgets(historico.notas[i], i + 1),
      ],
    );
  }
}
