import 'package:flutter/material.dart';

/// Seletor de período do header com três modos (abre por padrão em **Dias**):
/// - **Dias**: calendário embutido para escolher data inicial e final.
/// - **Meses**: escolhe um mês ou um intervalo de meses (pode cruzar anos).
/// - **Anos**: escolhe um ano ou um intervalo de anos.
///
/// Retorna um [DateTimeRange] com início no 1º dia e fim no último dia do
/// período escolhido (horário 00:00, mesmo padrão do calendário de dias).
Future<DateTimeRange?> showTFPeriodoPicker({
  required BuildContext context,
  required DateTimeRange initialDateRange,
  DateTime? firstDate,
  DateTime? lastDate,
  DateTime Function()? clock,
}) {
  return showDialog<DateTimeRange>(
    context: context,
    builder: (_) => _TFPeriodoPickerDialog(
      initialDateRange: initialDateRange,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2030),
      clock: clock,
    ),
  );
}

enum _ModoPeriodo { meses, anos, dias }

class _TFPeriodoPickerDialog extends StatefulWidget {
  final DateTimeRange initialDateRange;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime Function()? clock;

  const _TFPeriodoPickerDialog({
    required this.initialDateRange,
    required this.firstDate,
    required this.lastDate,
    this.clock,
  });

  @override
  State<_TFPeriodoPickerDialog> createState() => _TFPeriodoPickerDialogState();
}

class _TFPeriodoPickerDialogState extends State<_TFPeriodoPickerDialog> {
  static const _headerColor = Color(0xFF1E3A5F);
  static const _mesesCurtos = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
  ];
  static const _mesesCompletos = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  late _ModoPeriodo _modo;

  // Dias (calendário embutido)
  late DateTime _mesDiasExibido;
  DateTime? _diaInicio;
  DateTime? _diaFim;

  // Meses: representados como DateTime(ano, mes) (dia 1)
  late int _anoExibido;
  DateTime? _mesInicio;
  DateTime? _mesFim;

  // Anos
  int? _anoInicio;
  int? _anoFim;

  @override
  void initState() {
    super.initState();
    final ini = widget.initialDateRange.start;
    final fim = widget.initialDateRange.end;
    _anoExibido = ini.year;

    // Padrão: abrir sempre no modo Dias, com o período atual marcado.
    _modo = _ModoPeriodo.dias;
    _diaInicio = DateTime(ini.year, ini.month, ini.day);
    _diaFim = DateTime(fim.year, fim.month, fim.day);
    _mesDiasExibido = DateTime(ini.year, ini.month);

    // Pré-marca Meses/Anos caso o usuário troque de aba.
    final comecaNoDia1 = ini.day == 1;
    final terminaNoFimDoMes = fim.day == DateTime(fim.year, fim.month + 1, 0).day;
    final anoCheio = comecaNoDia1 &&
        ini.month == 1 &&
        fim.month == 12 &&
        fim.day == 31;

    if (anoCheio) {
      _anoInicio = ini.year;
      _anoFim = fim.year;
    }
    if (comecaNoDia1 && terminaNoFimDoMes) {
      _mesInicio = DateTime(ini.year, ini.month);
      _mesFim = DateTime(fim.year, fim.month);
    }
  }

  // ───────────────────────── Regras de seleção ─────────────────────────

  void _tocarDia(DateTime dia) {
    setState(() {
      if (_diaInicio == null || _diaFim != null) {
        _diaInicio = dia;
        _diaFim = null;
      } else if (dia.isBefore(_diaInicio!)) {
        _diaFim = _diaInicio;
        _diaInicio = dia;
      } else {
        _diaFim = dia;
      }
    });
  }

  void _tocarMes(DateTime mes) {
    setState(() {
      if (_mesInicio == null || _mesFim != null) {
        _mesInicio = mes;
        _mesFim = null;
      } else if (mes.isBefore(_mesInicio!)) {
        _mesFim = _mesInicio;
        _mesInicio = mes;
      } else {
        _mesFim = mes;
      }
    });
  }

  void _tocarAno(int ano) {
    setState(() {
      if (_anoInicio == null || _anoFim != null) {
        _anoInicio = ano;
        _anoFim = null;
      } else if (ano < _anoInicio!) {
        _anoFim = _anoInicio;
        _anoInicio = ano;
      } else {
        _anoFim = ano;
      }
    });
  }

  DateTimeRange? get _resultado {
    switch (_modo) {
      case _ModoPeriodo.meses:
        if (_mesInicio == null) return null;
        final fim = _mesFim ?? _mesInicio!;
        return DateTimeRange(
          start: DateTime(_mesInicio!.year, _mesInicio!.month, 1),
          end: DateTime(fim.year, fim.month + 1, 0),
        );
      case _ModoPeriodo.anos:
        if (_anoInicio == null) return null;
        final fim = _anoFim ?? _anoInicio!;
        return DateTimeRange(
          start: DateTime(_anoInicio!, 1, 1),
          end: DateTime(fim, 12, 31),
        );
      case _ModoPeriodo.dias:
        if (_diaInicio == null) return null;
        return DateTimeRange(start: _diaInicio!, end: _diaFim ?? _diaInicio!);
    }
  }

  String get _textoSelecao {
    switch (_modo) {
      case _ModoPeriodo.meses:
        if (_mesInicio == null) return 'Clique no mês inicial e final';
        final ini = _mesInicio!;
        final fim = _mesFim ?? ini;
        final iniTxt = '${_mesesCompletos[ini.month - 1]} de ${ini.year}';
        if (ini == fim) return _capitalizar(iniTxt);
        final fimTxt = '${_mesesCompletos[fim.month - 1]} de ${fim.year}';
        return '${_capitalizar(iniTxt)} – $fimTxt';
      case _ModoPeriodo.anos:
        if (_anoInicio == null) return 'Clique no ano inicial e final';
        final fim = _anoFim ?? _anoInicio!;
        return fim == _anoInicio ? '$_anoInicio' : '$_anoInicio – $fim';
      case _ModoPeriodo.dias:
        if (_diaInicio == null) return 'Clique na data inicial e final';
        final ini = _diaInicio!;
        final fim = _diaFim ?? ini;
        final iniTxt = '${ini.day} de ${_mesesCurtos[ini.month - 1].toLowerCase()}.';
        if (ini == fim) return '$iniTxt ${ini.year}';
        final fimTxt = '${fim.day} de ${_mesesCurtos[fim.month - 1].toLowerCase()}.';
        return ini.year == fim.year
            ? '$iniTxt – $fimTxt'
            : '$iniTxt ${ini.year} – $fimTxt ${fim.year}';
    }
  }

  String _capitalizar(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  bool _mesDesabilitado(DateTime mes) {
    final min = DateTime(widget.firstDate.year, widget.firstDate.month);
    final max = DateTime(widget.lastDate.year, widget.lastDate.month);
    return mes.isBefore(min) || mes.isAfter(max);
  }

  DateTime get _agora => widget.clock?.call() ?? DateTime.now();

  bool _intervaloDentroDosLimites(DateTimeRange range) {
    final minData = DateTime(
      widget.firstDate.year,
      widget.firstDate.month,
      widget.firstDate.day,
    );
    final maxData = DateTime(
      widget.lastDate.year,
      widget.lastDate.month,
      widget.lastDate.day,
    );
    return !range.start.isBefore(minData) && !range.end.isAfter(maxData);
  }

  void _aplicarAtalho(DateTimeRange range) => Navigator.of(context).pop(range);

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final podeSalvar = _resultado != null;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCabecalho(podeSalvar),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: SegmentedButton<_ModoPeriodo>(
                        segments: const [
                          ButtonSegment(
                            value: _ModoPeriodo.dias,
                            label: Text('Dias'),
                            icon: Icon(Icons.today, size: 18),
                          ),
                          ButtonSegment(
                            value: _ModoPeriodo.meses,
                            label: Text('Meses'),
                            icon: Icon(Icons.calendar_view_month, size: 18),
                          ),
                          ButtonSegment(
                            value: _ModoPeriodo.anos,
                            label: Text('Anos'),
                            icon: Icon(Icons.date_range, size: 18),
                          ),
                        ],
                        selected: {_modo},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) =>
                            setState(() => _modo = s.first),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: switch (_modo) {
                        _ModoPeriodo.meses => _buildGradeMeses(),
                        _ModoPeriodo.anos => _buildGradeAnos(),
                        _ModoPeriodo.dias => _buildModoDias(),
                      },
                    ),
                    _buildAtalhos(),
                  ],
                ),
              ),
            ),
            _buildRodape(podeSalvar),
          ],
        ),
      ),
    );
  }

  Widget _buildCabecalho(bool podeSalvar) {
    return Container(
      width: double.infinity,
      color: _headerColor,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                tooltip: 'Fechar',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              TextButton(
                onPressed:
                    podeSalvar ? () => Navigator.of(context).pop(_resultado) : null,
                child: Text(
                  'Salvar',
                  style: TextStyle(
                    color: podeSalvar ? Colors.white : Colors.white54,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Selecione o período',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              _textoSelecao,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradeMeses() {
    final primary = Theme.of(context).colorScheme.primary;
    final podeVoltar = _anoExibido > widget.firstDate.year;
    final podeAvancar = _anoExibido < widget.lastDate.year;
    final hoje = _agora;

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Ano anterior',
              onPressed: podeVoltar ? () => setState(() => _anoExibido--) : null,
            ),
            Expanded(
              child: Center(
                child: Text(
                  '$_anoExibido',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Próximo ano',
              onPressed: podeAvancar ? () => setState(() => _anoExibido++) : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 2.0,
          children: List.generate(12, (i) {
            final mes = DateTime(_anoExibido, i + 1);
            final desabilitado = _mesDesabilitado(mes);
            final ehInicio = _mesInicio == mes;
            final ehFim = _mesFim == mes;
            final noIntervalo = _mesInicio != null &&
                _mesFim != null &&
                !mes.isBefore(_mesInicio!) &&
                !mes.isAfter(_mesFim!);
            final ehMesAtual = hoje.year == mes.year && hoje.month == mes.month;
            return _buildCelula(
              texto: _mesesCurtos[i],
              extremo: ehInicio || ehFim,
              noIntervalo: noIntervalo,
              destaqueAtual: ehMesAtual,
              desabilitado: desabilitado,
              primary: primary,
              onTap: () => _tocarMes(mes),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildGradeAnos() {
    final primary = Theme.of(context).colorScheme.primary;
    final anos = [
      for (var a = widget.firstDate.year; a <= widget.lastDate.year; a++) a,
    ];
    final anoAtual = _agora.year;
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      childAspectRatio: 2.0,
      children: anos.map((ano) {
        final ehInicio = _anoInicio == ano;
        final ehFim = _anoFim == ano;
        final noIntervalo = _anoInicio != null &&
            _anoFim != null &&
            ano >= _anoInicio! &&
            ano <= _anoFim!;
        return _buildCelula(
          texto: '$ano',
          extremo: ehInicio || ehFim,
          noIntervalo: noIntervalo,
          destaqueAtual: ano == anoAtual,
          desabilitado: false,
          primary: primary,
          onTap: () => _tocarAno(ano),
        );
      }).toList(),
    );
  }

  Widget _buildModoDias() {
    final primary = Theme.of(context).colorScheme.primary;
    final hoje = _agora;
    final hojeData = DateTime(hoje.year, hoje.month, hoje.day);
    final minData = DateTime(
      widget.firstDate.year,
      widget.firstDate.month,
      widget.firstDate.day,
    );
    final maxData = DateTime(
      widget.lastDate.year,
      widget.lastDate.month,
      widget.lastDate.day,
    );
    final minMes = DateTime(minData.year, minData.month);
    final maxMes = DateTime(maxData.year, maxData.month);

    final primeiroDia = _mesDiasExibido;
    final diasNoMes =
        DateTime(primeiroDia.year, primeiroDia.month + 1, 0).day;
    final vaziosIniciais = primeiroDia.weekday % 7; // Domingo = 0
    final linhas = ((vaziosIniciais + diasNoMes) / 7).ceil();

    final mesAnterior = DateTime(primeiroDia.year, primeiroDia.month - 1);
    final proximoMes = DateTime(primeiroDia.year, primeiroDia.month + 1);

    const estiloSemana = TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 12,
      color: Colors.black54,
    );

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Mês anterior',
              onPressed: mesAnterior.isBefore(minMes)
                  ? null
                  : () => setState(() => _mesDiasExibido = mesAnterior),
            ),
            Expanded(
              child: Center(
                child: Text(
                  _capitalizar(
                    '${_mesesCompletos[primeiroDia.month - 1]} de ${primeiroDia.year}',
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Próximo mês',
              onPressed: proximoMes.isAfter(maxMes)
                  ? null
                  : () => setState(() => _mesDiasExibido = proximoMes),
            ),
          ],
        ),
        const Row(
          children: [
            Expanded(child: Center(child: Text('D', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
            Expanded(child: Center(child: Text('T', style: estiloSemana))),
            Expanded(child: Center(child: Text('Q', style: estiloSemana))),
            Expanded(child: Center(child: Text('Q', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
          ],
        ),
        const SizedBox(height: 4),
        ...List.generate(linhas, (linha) {
          return Row(
            children: List.generate(7, (col) {
              final numero = linha * 7 + col - vaziosIniciais + 1;
              if (numero < 1 || numero > diasNoMes) {
                return const Expanded(child: SizedBox(height: 38));
              }
              final dia = DateTime(primeiroDia.year, primeiroDia.month, numero);
              final desabilitado = dia.isBefore(minData) || dia.isAfter(maxData);
              final ehInicio = _diaInicio == dia;
              final ehFim = _diaFim == dia;
              final extremo = ehInicio || ehFim;
              final noIntervalo = _diaInicio != null &&
                  _diaFim != null &&
                  !dia.isBefore(_diaInicio!) &&
                  !dia.isAfter(_diaFim!);
              final ehHoje = dia == hojeData;

              return Expanded(
                child: InkWell(
                  onTap: desabilitado ? null : () => _tocarDia(dia),
                  borderRadius: BorderRadius.circular(19),
                  child: Container(
                    height: 38,
                    color: (noIntervalo && !extremo)
                        ? primary.withValues(alpha: 0.14)
                        : null,
                    alignment: Alignment.center,
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: extremo ? primary : null,
                        border: (ehHoje && !extremo)
                            ? Border.all(color: primary, width: 1.2)
                            : null,
                      ),
                      child: Text(
                        '$numero',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: (extremo || noIntervalo)
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: desabilitado
                              ? Colors.grey.shade400
                              : extremo
                                  ? Colors.white
                                  : Colors.black87,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        }),
      ],
    );
  }

  Widget _buildCelula({
    required String texto,
    required bool extremo,
    required bool noIntervalo,
    required bool destaqueAtual,
    required bool desabilitado,
    required Color primary,
    required VoidCallback onTap,
  }) {
    final Color? fundo = extremo
        ? primary
        : noIntervalo
            ? primary.withValues(alpha: 0.14)
            : null;
    return InkWell(
      onTap: desabilitado ? null : onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(20),
          border: (destaqueAtual && !extremo)
              ? Border.all(color: primary, width: 1.2)
              : null,
        ),
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 13,
            fontWeight: (extremo || noIntervalo) ? FontWeight.w600 : FontWeight.normal,
            color: desabilitado
                ? Colors.grey.shade400
                : extremo
                    ? Colors.white
                    : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildAtalhos() {
    final hoje = _agora;
    final trimestreInicio = ((hoje.month - 1) ~/ 3) * 3 + 1;
    final mesAnteriorRange = DateTimeRange(
      start: DateTime(hoje.year, hoje.month - 1, 1),
      end: DateTime(hoje.year, hoje.month, 0),
    );
    final mesAnteriorDisponivel = _intervaloDentroDosLimites(mesAnteriorRange);
    final atalhos = <({String label, DateTimeRange range, bool habilitado})>[
      (
        label: 'Mês anterior',
        range: mesAnteriorRange,
        habilitado: mesAnteriorDisponivel,
      ),
      (
        label: 'Este mês',
        range: DateTimeRange(
          start: DateTime(hoje.year, hoje.month, 1),
          end: DateTime(hoje.year, hoje.month + 1, 0),
        ),
        habilitado: true,
      ),
      (
        label: 'Próximo mês',
        range: DateTimeRange(
          start: DateTime(hoje.year, hoje.month + 1, 1),
          end: DateTime(hoje.year, hoje.month + 2, 0),
        ),
        habilitado: true,
      ),
      (
        label: 'Este trimestre',
        range: DateTimeRange(
          start: DateTime(hoje.year, trimestreInicio, 1),
          end: DateTime(hoje.year, trimestreInicio + 3, 0),
        ),
        habilitado: true,
      ),
      (
        label: 'Este ano',
        range: DateTimeRange(
          start: DateTime(hoje.year, 1, 1),
          end: DateTime(hoje.year, 12, 31),
        ),
        habilitado: true,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: atalhos
            .map(
              (a) => ActionChip(
                label: Text(a.label, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: a.habilitado ? () => _aplicarAtalho(a.range) : null,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildRodape(bool podeSalvar) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: podeSalvar
                  ? () => Navigator.of(context).pop(_resultado)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _headerColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
