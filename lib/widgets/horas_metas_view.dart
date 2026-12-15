import 'dart:math' as math;
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/horas_empregado_mes.dart';
import '../models/ordem_programada_empregado_mes.dart';
import '../models/horas_apontadas_ordem_mes.dart';
import '../services/hora_sap_service.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';
import 'multi_select_filter_dialog.dart';
import 'task_view_dialog.dart';
import 'confirmacao_form_dialog.dart';
import '../models/confirmacao.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/sap_table_style.dart';

TFSemanticColors _horasResolveColors(BuildContext context) {
  final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
  if (ext != null) return ext.colors;
  return Theme.of(context).brightness == Brightness.dark
      ? TFSemanticColors.dark()
      : TFSemanticColors.light();
}

bool _isHorasClaroTheme(BuildContext context) {
  if (Theme.of(context).brightness != Brightness.light) {
    return false;
  }
  final colors = _horasResolveColors(context);
  final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      colors.textPrimary == TFPrimitiveColors.axiaNavy;
  return !isAxia;
}

double _horasTextScale(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
}

const List<String> _kHorasMesesCompletos = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

const List<String> _kHorasMesesAbrev = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];

String _horasNomeMes(int mes) {
  final idx = (mes - 1).clamp(0, 11);
  return _kHorasMesesCompletos[idx];
}

String _horasFmtMilhar(num value, [int decimals = 0]) {
  final str = value.toStringAsFixed(decimals);
  if (decimals > 0) {
    final parts = str.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return '$intPart,${parts[1]}';
  }
  return str.replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]}.',
  );
}

int _horasDiasUteisNoMes(int ano, int mes) {
  final lastDay = DateTime(ano, mes + 1, 0).day;
  int count = 0;
  for (int d = 1; d <= lastDay; d++) {
    final dt = DateTime(ano, mes, d);
    if (dt.weekday >= DateTime.monday && dt.weekday <= DateTime.friday) {
      count++;
    }
  }
  return count;
}

Color _horasCorStatus(
  double horasApontadas,
  double metaMensal,
  bool semApontamento, {
  required bool isClaro,
}) {
  if (isClaro) {
    if (semApontamento) return TFPrimitiveColors.red700;
    if (horasApontadas >= metaMensal) return TFPrimitiveColors.green700;
    if (horasApontadas >= metaMensal * 0.75) return TFPrimitiveColors.amber700;
    return TFPrimitiveColors.red700;
  }
  if (semApontamento) return DSColors.error;
  if (horasApontadas >= metaMensal) return DSColors.success;
  if (horasApontadas >= metaMensal * 0.75) return DSColors.warning;
  return DSColors.error;
}

// Axia Design System tokens (cores principais)
class DSColors {
  static const Color blue = Color(0xFF0000FF); // Primary Blue
  static const Color blue1 = Color(0xFF1726C8); // Blue 1
  static const Color sky = Color(0xFFA0B4D2);
  static const Color purple = Color(0xFF0A003C);
  static const Color grey1 = Color(0xFF1A1F25);
  static const Color neutral = Color(0xFFE8E5E3);
  static const Color offwhite = Color(0xFFFAF5F0);
  static const Color success = Color(0xFF43B75D);
  static const Color warning = Color(0xFFFFAA00);
  static const Color error = Color(0xFFEE443F);
}

class HorasMetasView extends StatefulWidget {
  final VoidCallback? onRefresh;
  final HoraSAPService? service;
  final DateTime? initialReferenceDate;
  const HorasMetasView({
    super.key,
    this.onRefresh,
    this.service,
    this.initialReferenceDate,
  });

  @override
  State<HorasMetasView> createState() => _HorasMetasViewState();
}

class _HorasMetasViewState extends State<HorasMetasView>
    with SingleTickerProviderStateMixin {
  late final HoraSAPService _service;
  late final TabController _graficoTabController;
  int _graficoTabIndex = 0;

  DateTime get _now => widget.initialReferenceDate ?? DateTime.now();

  String _horaAgoraStr() {
    final now = _now;
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Normaliza a matrícula para comparações/agrupamentos consistentes
  /// Atualmente apenas `trim`, mantendo o formato vindo do backend.
  /// Ajuste aqui se for necessário remover zeros à esquerda ou caracteres.
  String _normMat(String value) {
    return value.trim();
  }

  /// Formata número com separador de milhar (ponto), ex.: 3120 -> "3.120"
  static String _fmtMilhar(num value, [int decimals = 0]) {
    return _horasFmtMilhar(value, decimals);
  }

  List<HorasEmpregadoMes> _dados = [];
  List<HorasEmpregadoMes> _dadosFiltrados = [];
  bool _isLoading = false;
  bool _falhaAno = false;
  int _consultaAno = 0;
  int _consultaGrafico = 0;
  bool _carregandoGrafico = false;
  bool _falhaGrafico = false;
  bool _ocultarGraficos = false;
  static const String _prefHideChartsKey = 'horas_metas_hide_charts';
  late int _anoSelecionado;
  late Set<int> _mesesSelecionados;

  String _mesesFilterLabel() {
    if (_mesesSelecionados.isEmpty) return 'Nenhum';
    if (_mesesSelecionados.length == 12) return 'Todos';
    if (_mesesSelecionados.length > 2) {
      return '${_mesesSelecionados.length} meses';
    }
    final meses = _mesesSelecionados.toList()..sort();
    return meses.map((m) => _kHorasMesesAbrev[m - 1]).join(', ');
  }

  Widget _buildMesesFilter() {
    final colors = _horasResolveColors(context);
    final isClaro = _isHorasClaroTheme(context);
    final hasSelection = _mesesSelecionados.isNotEmpty;
    final accent = SapTableStyle.toolbarAccent(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(
        color: hasSelection ? accent : SapTableStyle.enabledBorderColor(context),
      ),
    );
    return Material(
      color: isClaro && hasSelection
          ? Color.alphaBlend(accent.withValues(alpha: 0.08), colors.surface)
          : colors.surface,
      shape: shape,
      child: InkWell(
        onTap: _abrirFiltroMeses,
        customBorder: shape,
        focusColor: accent.withValues(alpha: 0.22),
        child: Semantics(
          label: 'Meses',
          child: Container(
            constraints: BoxConstraints(minHeight: isClaro ? 42 : 40),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _mesesFilterLabel(),
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.textPrimary,
                      fontWeight: isClaro && hasSelection
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: colors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _abrirFiltroMeses() async {
    final options = List.generate(
      12,
      (i) => '${i + 1} - ${_kHorasMesesCompletos[i]}',
    );
    final selectedValues = _mesesSelecionados
        .map((m) => '$m - ${_horasNomeMes(m)}')
        .toSet();
    final isClaro = _isHorasClaroTheme(context);

    await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => MultiSelectFilterDialog(
        title: 'Selecionar Meses',
        searchHint: 'Pesquisar mês...',
        options: options,
        selectedValues: selectedValues,
        responsiveActions: isClaro,
        onSelectionChanged: (values) {
          final meses = values.map((v) => int.parse(v.split(' - ')[0])).toSet();
          if (setEquals(meses, _mesesSelecionados)) return;
          setState(() => _mesesSelecionados = meses);
          _carregarGraficoMetas();
        },
      ),
    );
  }

  Future<void> _abrirFiltroEmpregados() async {
    final isClaro = _isHorasClaroTheme(context);
    final selecionados = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => MultiSelectFilterDialog(
        title: 'Selecionar Empregados',
        options: _empregadosDisponiveis,
        selectedValues: _filtroEmpregados,
        responsiveActions: isClaro,
        onSelectionChanged: (values) {
          setState(() {
            _filtroEmpregados = values;
            _aplicarFiltros();
          });
        },
        searchHint: 'Pesquisar empregado...',
      ),
    );
    if (selecionados != null) {
      setState(() {
        _filtroEmpregados = selecionados;
        _aplicarFiltros();
      });
      _carregarGraficoMetas();
    }
  }

  Future<void> _abrirFiltroStatus() async {
    final isClaro = _isHorasClaroTheme(context);
    final selecionados = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => MultiSelectFilterDialog(
        title: 'Selecionar Status',
        options: _statusDisponiveis,
        selectedValues: _filtroStatus,
        responsiveActions: isClaro,
        onSelectionChanged: (values) {
          setState(() {
            _filtroStatus = values;
          });
        },
      ),
    );
    if (selecionados != null) {
      setState(() {
        _filtroStatus = selecionados;
      });
      _carregarGraficoMetas();
    }
  }

  Set<String> _filtroEmpregados = {}; // Multi-seleção para empregados
  List<String> _empregadosDisponiveis = []; // Lista de empregados disponíveis
  Set<String> _filtroStatus = {}; // Multi-seleção para status
  final List<String> _statusDisponiveis = [
    'Meta Atingida',
    'Em Risco',
    'Abaixo da Meta',
    'Sem Apontamento',
  ];
  Map<String, double>?
  _horasPorDiaChart; // Horas alocadas por dia (data_lancamento) para o gráfico

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? HoraSAPService();
    final refDate = _now;
    _anoSelecionado = refDate.year;
    _mesesSelecionados = {refDate.month};
    _graficoTabController = TabController(length: 2, vsync: this);
    _graficoTabController.addListener(_onGraficoTabChanged);
    _carregarPreferenciaGraficos();
    _carregarDados();
  }

  void _onGraficoTabChanged() {
    if (!mounted) return;
    if (_graficoTabIndex != _graficoTabController.index) {
      setState(() => _graficoTabIndex = _graficoTabController.index);
    }
  }

  @override
  void dispose() {
    _graficoTabController.removeListener(_onGraficoTabChanged);
    _graficoTabController.dispose();
    super.dispose();
  }

  Future<void> _carregarPreferenciaGraficos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hidden = prefs.getBool(_prefHideChartsKey) ?? false;
      if (mounted && hidden != _ocultarGraficos) {
        setState(() => _ocultarGraficos = hidden);
      }
    } catch (_) {}
  }

  Future<void> _toggleOcultarGraficos() async {
    final next = !_ocultarGraficos;
    setState(() => _ocultarGraficos = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefHideChartsKey, next);
    } catch (_) {}
  }

  Future<void> _carregarDados() async {
    if (!mounted) return;
    final consulta = ++_consultaAno;
    final ano = _anoSelecionado;
    _consultaGrafico++;
    setState(() {
      _isLoading = true;
      _falhaAno = false;
      _dados = [];
      _dadosFiltrados = [];
      _empregadosDisponiveis = [];
      _horasPorDiaChart = null;
      _carregandoGrafico = false;
      _falhaGrafico = false;
    });

    try {
      // Carregar ano inteiro para o gráfico acumulado mês a mês; filtro por mês é aplicado na exibição
      final dados = await _service.getHorasPorEmpregadoMes(
        ano: ano,
        mes: null,
      );

      if (!mounted || consulta != _consultaAno) return;
      setState(() {
        _dados = dados;
        _atualizarEmpregadosDisponiveis();
        if (_filtroEmpregados.isEmpty && _empregadosDisponiveis.length == 1) {
          _filtroEmpregados = {_empregadosDisponiveis.first};
        }
        _aplicarFiltros();
        _isLoading = false;
      });
      _carregarGraficoMetas();
    } catch (_) {
      if (!mounted || consulta != _consultaAno) return;
      setState(() {
        _isLoading = false;
        _falhaAno = true;
      });
    }
  }

  void _atualizarEmpregadosDisponiveis() {
    final empregadosSet = <String>{};
    for (var dado in _dados) {
      empregadosSet.add('${dado.nomeEmpregado} (${dado.matricula})');
    }
    _empregadosDisponiveis = empregadosSet.toList()..sort();
  }

  void _aplicarFiltros() {
    if (_filtroEmpregados.isEmpty) {
      _dadosFiltrados = _dados;
    } else {
      _dadosFiltrados = _dados.where((dado) {
        final nomeCompleto = '${dado.nomeEmpregado} (${dado.matricula})';
        return _filtroEmpregados.contains(nomeCompleto);
      }).toList();
    }
  }

  /// Métodos auxiliares para filtro de status
  Set<String> _obterMatriculasFiltradasPorStatus(List<HorasEmpregadoMes> registros) {
    if (_filtroStatus.isEmpty) {
      return registros.map((r) => r.matricula).toSet();
    }
    
    final Map<String, List<HorasEmpregadoMes>> porColaborador = {};
    for (var r in registros) {
      porColaborador.putIfAbsent(r.matricula, () => []);
      porColaborador[r.matricula]!.add(r);
    }
    
    final matriculasPermitidas = <String>{};
    for (var entry in porColaborador.entries) {
      final matricula = entry.key;
      final lista = entry.value;
      
      double somaApontadas = 0;
      double somaMeta = 0;
      bool todosSemApontamento = true;
      for (var r in lista) {
        somaApontadas += r.horasApontadas;
        somaMeta += r.metaMensal;
        if (!r.semApontamento) {
          todosSemApontamento = false;
        }
      }
      
      final statusText = todosSemApontamento
          ? 'Sem Apontamento'
          : somaApontadas >= somaMeta
          ? 'Meta Atingida'
          : somaApontadas >= somaMeta * 0.75
          ? 'Em Risco'
          : 'Abaixo da Meta';
          
      if (_filtroStatus.contains(statusText)) {
        matriculasPermitidas.add(matricula);
      }
    }
    return matriculasPermitidas;
  }

  /// Dados dos meses selecionados (para cards, tabela e gráfico diário).
  List<HorasEmpregadoMes> get _dadosDoMesSelecionado {
    if (_mesesSelecionados.isEmpty) return [];
    final list = _dadosFiltrados
        .where(
          (d) => d.ano == _anoSelecionado && _mesesSelecionados.contains(d.mes),
        )
        .toList();
        
    if (_filtroStatus.isNotEmpty) {
      final permitidas = _dadosTabelaMetas.map((d) => d.matricula).toSet();
      list.removeWhere((r) => !permitidas.contains(r.matricula));
    }
    return list;
  }

  /// Dias úteis no mês (segunda a sexta).
  static int _diasUteisNoMes(int ano, int mes) {
    final lastDay = DateTime(ano, mes + 1, 0).day;
    int count = 0;
    for (int d = 1; d <= lastDay; d++) {
      final dt = DateTime(ano, mes, d);
      if (dt.weekday >= DateTime.monday && dt.weekday <= DateTime.friday) {
        count++;
      }
    }
    return count;
  }

  /// Dias úteis do dia 1 até [dia] (inclusive) no mês.
  static int _diasUteisAteDia(int ano, int mes, int dia) {
    int count = 0;
    for (int d = 1; d <= dia; d++) {
      final dt = DateTime(ano, mes, d);
      if (dt.weekday >= DateTime.monday && dt.weekday <= DateTime.friday) {
        count++;
      }
    }
    return count;
  }

  /// Dados para a tabela de metas: meses selecionados + linhas para quem não alocou nada ainda.
  List<HorasEmpregadoMes> get _dadosTabelaMetas {
    return _dadosParaMeses(_mesesSelecionados);
  }

  String _formatMesesLabel(Set<int> meses) {
    if (meses.isEmpty) return '—';
    final ordered = meses.toList()..sort();
    final abbr = ordered.map((m) => _getNomeMes(m).substring(0, 3)).toList();
    if (abbr.length <= 3) return abbr.join(', ');
    return '${abbr.first}–${abbr.last}';
  }

  /// Gera dados para um conjunto arbitrário de meses do ano selecionado, incluindo linhas
  /// sintéticas para colaboradores que não possuem apontamentos nesses meses.
  List<HorasEmpregadoMes> _dadosParaMeses(Set<int> meses) {
    if (meses.isEmpty) return [];
    final doMes = _dadosFiltrados
        .where((d) => d.ano == _anoSelecionado && meses.contains(d.mes))
        .toList();

    // Mapa de matrículas presentes por mês
    final matriculasPorMes = <int, Set<String>>{
      for (var m in meses) m: <String>{},
    };
    for (var d in doMes) {
      matriculasPorMes[d.mes]!.add(_normMat(d.matricula));
    }

    // Todos os colaboradores visíveis pelo filtro atual
    final mapaEmpregado = <String, String>{};
    for (var d in _dadosFiltrados) {
      mapaEmpregado[_normMat(d.matricula)] = d.nomeEmpregado;
    }

    final resultado = List<HorasEmpregadoMes>.from(doMes);
    for (var mes in meses) {
      final metaMensal = (_diasUteisNoMes(_anoSelecionado, mes) * 8.0).clamp(
        8.0,
        250.0,
      );
      for (var entry in mapaEmpregado.entries) {
        if (matriculasPorMes[mes]!.contains(entry.key)) continue;
        resultado.add(
          HorasEmpregadoMes(
            numeroPessoa: entry.key,
            nomeEmpregado: entry.value,
            matricula: entry.key,
            ano: _anoSelecionado,
            mes: mes,
            horasApontadas: 0,
            horasFaltantes: metaMensal,
            semApontamento: true,
            metaMensal: metaMensal,
          ),
        );
      }
    }

    // Filtrar por status se houver filtro selecionado
    if (_filtroStatus.isNotEmpty) {
      final permitidas = _obterMatriculasFiltradasPorStatus(resultado);
      resultado.removeWhere((r) => !permitidas.contains(r.matricula));
    }

    resultado.sort((a, b) {
      final nome = a.nomeEmpregado.compareTo(b.nomeEmpregado);
      if (nome != 0) return nome;
      return a.mes.compareTo(b.mes);
    });
    return resultado;
  }

  /// Calcula estatísticas agregadas para um conjunto arbitrário de meses.
  Map<String, dynamic> _calcularEstatisticasParaMeses(Set<int> meses) {
    final dadosMes = _dadosParaMeses(meses);
    if (dadosMes.isEmpty) {
      return {
        'totalColaboradores': 0,
        'horasTotais': 0.0,
        'metaTotalMes': 0.0,
        'percentualAlocado': 0.0,
        'metasAtingidas': 0,
        'metasPendentes': 0,
        'percentualAtingido': 0.0,
        'horasInvestimento': 0.0,
        'horasCusteio': 0.0,
        'progInvestimento': 0.0,
        'progCusteio': 0.0,
        'percentualInvestimento': 0.0,
        'horasAteHoje': 0.0,
        'metaAteHoje': 0.0,
        'percentualFeitoAteHoje': 0.0,
        'percentualDeveriaAteHoje': 0.0,
      };
    }

    final colaboradoresUnicos = <String>{};
    double horasTotais = 0;
    double metaTotalMes = 0;
    double horasInvestimento = 0;
    double horasCusteio = 0;
    double progInvestimento = 0;
    double progCusteio = 0;
    int metasAtingidas = 0;
    int total = 0;

    for (var dado in dadosMes) {
      colaboradoresUnicos.add(dado.matricula);
      horasTotais += dado.horasApontadas;
      metaTotalMes += dado.metaMensal;
      horasInvestimento += dado.horasInvestimento;
      horasCusteio += dado.horasCusteio;
      progInvestimento += dado.horasProgramadasInvestimento;
      progCusteio += dado.horasProgramadasCusteio;
      total++;
      if (dado.horasApontadas >= dado.metaMensal) metasAtingidas++;
    }

    final totalCustInvest = horasInvestimento + horasCusteio;
    final percentualInvestimento = totalCustInvest > 0
        ? (horasInvestimento / totalCustInvest * 100)
        : 0.0;
    final percentualAlocado = metaTotalMes > 0
        ? (horasTotais / metaTotalMes * 100)
        : 0.0;

    // Até hoje (para os meses informados)
    double horasAteHoje = 0.0;
    double metaAteHoje = 0.0;
    double percentualFeitoAteHoje = 0.0;
    double percentualDeveriaAteHoje = 0.0;
    if (meses.isNotEmpty) {
      final ano = _anoSelecionado;
      final agora = _now;
      for (var mes in meses) {
        final diasUteisMes = _diasUteisNoMes(ano, mes);
        double metaDesteMesTodosColaboradores = 0.0;
        double horasRealizadasDesteMesTodos = 0.0;
        for (var d in dadosMes.where((d) => d.mes == mes)) {
          metaDesteMesTodosColaboradores += d.metaMensal;
          horasRealizadasDesteMesTodos += d.horasApontadas;
        }
        final isPassado =
            ano < agora.year || (ano == agora.year && mes < agora.month);
        final isFuturo =
            ano > agora.year || (ano == agora.year && mes > agora.month);
        final isAtual = (ano == agora.year && mes == agora.month);
        if (isPassado) {
          horasAteHoje += horasRealizadasDesteMesTodos;
          metaAteHoje += metaDesteMesTodosColaboradores;
        } else if (isAtual) {
          final diaHoje = agora.day;
          horasAteHoje += horasRealizadasDesteMesTodos;
          final diasUteisAteHoje = _diasUteisAteDia(ano, mes, diaHoje);
          if (diasUteisMes > 0) {
            metaAteHoje +=
                (diasUteisAteHoje / diasUteisMes) *
                metaDesteMesTodosColaboradores;
          }
        } else if (isFuturo) {
          // nada
        }
      }
      if (metaAteHoje > 0) {
        percentualFeitoAteHoje = (horasAteHoje / metaAteHoje) * 100;
        percentualDeveriaAteHoje = (metaAteHoje / metaTotalMes) * 100;
      }
    }

    return {
      'totalColaboradores': colaboradoresUnicos.length,
      'horasTotais': horasTotais,
      'metaTotalMes': metaTotalMes,
      'percentualAlocado': percentualAlocado,
      'metasAtingidas': metasAtingidas,
      'metasPendentes': total - metasAtingidas,
      'percentualAtingido': total > 0 ? (metasAtingidas / total * 100) : 0.0,
      'horasInvestimento': horasInvestimento,
      'horasCusteio': horasCusteio,
      'progInvestimento': progInvestimento,
      'progCusteio': progCusteio,
      'percentualInvestimento': percentualInvestimento,
      'horasAteHoje': horasAteHoje,
      'metaAteHoje': metaAteHoje,
      'percentualFeitoAteHoje': percentualFeitoAteHoje,
      'percentualDeveriaAteHoje': percentualDeveriaAteHoje,
    };
  }

  Future<void> _carregarGraficoMetas() async {
    if (!mounted || _isLoading || _falhaAno) return;
    final consulta = ++_consultaGrafico;
    final ano = _anoSelecionado;
    final meses = _mesesSelecionados.toList()..sort();
    final matriculas = _dadosDoMesSelecionado
        .map((d) => d.matricula)
        .toSet()
        .toList();
    setState(() {
      _horasPorDiaChart = null;
      _carregandoGrafico = matriculas.isNotEmpty;
      _falhaGrafico = false;
    });
    if (matriculas.isEmpty) return;

    final porDiaAgregado = <String, double>{};
    try {
      for (final mes in meses) {
        final porDiaMes = await _service.getHorasAlocadasPorDiaNoMes(ano, mes, matriculas);
        if (!mounted || consulta != _consultaGrafico) return;
        for (final entry in porDiaMes.entries) {
          porDiaAgregado.update(
            entry.key,
            (horas) => horas + entry.value,
            ifAbsent: () => entry.value,
          );
        }
      }
      setState(() {
        _horasPorDiaChart = porDiaAgregado;
        _carregandoGrafico = false;
      });
    } catch (_) {
      if (!mounted || consulta != _consultaGrafico) return;
      setState(() {
        _carregandoGrafico = false;
        _falhaGrafico = true;
      });
    }
  }

  /// Abre o dialog com ordens programadas e horas apontadas por ordem (e ordens não programadas).
  Future<void> _mostrarOrdensEmpregadoMes(HorasEmpregadoMes dado) async {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );
    List<OrdemProgramadaEmpregadoMes> ordensProgramadas = [];
    List<HorasApontadasOrdemMes> horasPorOrdem = [];
    try {
      final mesConsulta = dado.mes > 0 ? dado.mes : null;
      ordensProgramadas = await _service.getOrdensProgramadasPorEmpregadoMes(
        ano: dado.ano,
        mes: mesConsulta,
        matriculas: [dado.matricula],
      );
      horasPorOrdem = await _service.getHorasApontadasPorEmpregadoOrdemMes(
        ano: dado.ano,
        mes: mesConsulta,
        matriculas: [dado.matricula],
      );
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
    if (!mounted) return;

    final setOrdensProgramadas = ordensProgramadas.map((o) => o.ordem).toSet();
    final mapHorasPorOrdem = <String, double>{};
    for (var h in horasPorOrdem) {
      mapHorasPorOrdem[h.ordem] =
          (mapHorasPorOrdem[h.ordem] ?? 0) + h.horasApontadas;
    }
    final ordensNaoProgramadas =
        mapHorasPorOrdem.keys
            .where((ordem) => !setOrdensProgramadas.contains(ordem))
            .toList()
          ..sort();
    Map<String, Map<String, String?>> mapDetalhesNaoProgramadas = {};
    if (ordensNaoProgramadas.isNotEmpty) {
      mapDetalhesNaoProgramadas = await _service.getDetalhesOrdensByNumeros(
        ordensNaoProgramadas,
      );
    }

    showDialog(
      context: context,
      builder: (dialogContext) => HorasMetasOrdensDialogContent(
        dado: dado,
        ordensProgramadas: ordensProgramadas,
        mapHorasPorOrdem: mapHorasPorOrdem,
        ordensNaoProgramadas: ordensNaoProgramadas,
        mapDetalhesNaoProgramadas: mapDetalhesNaoProgramadas,
        onTapTarefa: (taskId) => _navegarParaTarefa(dialogContext, taskId),
        onAdicionarConfirmacao: (selecionadas) async {
          if (selecionadas.isEmpty) {
            ScaffoldMessenger.of(dialogContext).showSnackBar(
              const SnackBar(
                content: Text(
                  'Selecione uma ordem programada para confirmar',
                ),
                backgroundColor: Colors.orange,
              ),
            );
            return;
          }
          final ordem = selecionadas.first;
          final conf = Confirmacao(
            id: 'new-${_now.millisecondsSinceEpoch}',
            ordem: ordem,
            nPessoal: dado.matricula,
            nomes: dado.nomeEmpregado,
            dataLancamento: _now,
            unid: 'H',
          );
          await showDialog(
            context: dialogContext,
            builder: (_) => ConfirmacaoFormDialog(confirmacao: conf),
          );
        },
        onAbrirDesignSystem: () async {
          final uri = Uri.base.resolve('assets/ds/design-system.html');
          await launchUrl(uri, webOnlyWindowName: '_blank');
        },
        onFechar: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  Future<void> _navegarParaTarefa(BuildContext context, String taskId) async {
    try {
      final taskService = TaskService();
      final task = await taskService.getTaskById(taskId);
      if (task != null && context.mounted) {
        Navigator.of(context).pop(); // fecha o diálogo de Ordens
        if (!context.mounted) return;
        showDialog(
          context: context,
          builder: (context) => TaskViewDialog(task: task),
        );
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tarefa não encontrada'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar tarefa: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getNomeMes(int mes) {
    return _horasNomeMes(mes);
  }

  Color _getCorStatus(
    double horasApontadas,
    double metaMensal,
    bool semApontamento,
  ) {
    if (semApontamento) return DSColors.error;
    if (horasApontadas >= metaMensal) return DSColors.success;
    if (horasApontadas >= metaMensal * 0.75) return DSColors.warning;
    return DSColors.error;
  }

  Color _getCorBackgroundStatus(
    double horasApontadas,
    double metaMensal,
    bool semApontamento,
  ) {
    if (semApontamento) return DSColors.error.withValues(alpha: 0.08);
    if (horasApontadas >= metaMensal) {
      return DSColors.success.withValues(alpha: 0.08);
    }
    if (horasApontadas >= metaMensal * 0.75) {
      return DSColors.warning.withValues(alpha: 0.08);
    }
    return DSColors.error.withValues(alpha: 0.08);
  }

  // Calcular estatísticas gerais (mês selecionado + quem não alocou horas)
  Map<String, dynamic> _calcularEstatisticas() {
    final dadosMes = _dadosTabelaMetas;
    if (dadosMes.isEmpty) {
      return {
        'totalColaboradores': 0,
        'horasTotais': 0.0,
        'metaTotalMes': 0.0,
        'percentualAlocado': 0.0,
        'metasAtingidas': 0,
        'metasPendentes': 0,
        'percentualAtingido': 0.0,
        'horasInvestimento': 0.0,
        'horasCusteio': 0.0,
        'progInvestimento': 0.0,
        'progCusteio': 0.0,
        'percentualInvestimento': 0.0,
        'horasAteHoje': 0.0,
        'metaAteHoje': 0.0,
        'percentualFeitoAteHoje': 0.0,
        'percentualDeveriaAteHoje': 0.0,
      };
    }

    final colaboradoresUnicos = <String>{};
    double horasTotais = 0;
    double metaTotalMes = 0;
    double horasInvestimento = 0;
    double horasCusteio = 0;
    double progInvestimento = 0;
    double progCusteio = 0;
    int metasAtingidas = 0;
    int total = 0;

    for (var dado in dadosMes) {
      colaboradoresUnicos.add(dado.matricula);
      horasTotais += dado.horasApontadas;
      metaTotalMes += dado.metaMensal;
      horasInvestimento += dado.horasInvestimento;
      horasCusteio += dado.horasCusteio;
      progInvestimento += dado.horasProgramadasInvestimento;
      progCusteio += dado.horasProgramadasCusteio;
      total++;
      if (dado.horasApontadas >= dado.metaMensal) {
        metasAtingidas++;
      }
    }

    final totalCustInvest = horasInvestimento + horasCusteio;
    final percentualInvestimento = totalCustInvest > 0
        ? (horasInvestimento / totalCustInvest * 100)
        : 0.0;
    final percentualAlocado = metaTotalMes > 0
        ? (horasTotais / metaTotalMes * 100)
        : 0.0;

    // Até hoje (considerando todos os meses selecionados):
    // Se hoje estiver dentro de um dos meses selecionados, consideramos até hoje.
    // Se um mês selecionado já passou, consideramos ele inteiro.
    // Se um mês selecionado é futuro, consideramos 0.
    double horasAteHoje = 0.0;
    double metaAteHoje = 0.0;
    double percentualFeitoAteHoje = 0.0;
    double percentualDeveriaAteHoje = 0.0;

    if (_mesesSelecionados.isNotEmpty) {
      final ano = _anoSelecionado;
      final agora = _now;

      // Para o cálculo "Até Hoje", precisamos somar o realizado e a meta proporcional de cada mês selecionado
      for (var mes in _mesesSelecionados) {
        final lastDay = DateTime(ano, mes + 1, 0).day;
        final diasUteisMes = _diasUteisNoMes(ano, mes);
        final metaMesTotal = (diasUteisMes * 8.0).clamp(
          8.0,
          250.0,
        ); // estimativa, ou pegar da soma dos colaboradores?
        // A _dadosTabelaMetas já tem a meta individual. Podemos somar a meta de todos colaboradores neste mês?
        // Mas "metaAteHoje" é geralmente comparativo global.
        // Vamos usar a soma das metas dos colaboradores neste mês como base.
        double metaDesteMesTodosColaboradores = 0.0;
        double horasRealizadasDesteMesTodos = 0.0;

        final doMes = dadosMes.where((d) => d.mes == mes);
        for (var d in doMes) {
          metaDesteMesTodosColaboradores += d.metaMensal;
          horasRealizadasDesteMesTodos += d.horasApontadas;
        }

        // Se ano/mes for passado
        bool isPassado =
            ano < agora.year || (ano == agora.year && mes < agora.month);
        bool isFuturo =
            ano > agora.year || (ano == agora.year && mes > agora.month);
        bool isAtual = (ano == agora.year && mes == agora.month);

        if (isPassado) {
          // Considera tudo
          horasAteHoje += horasRealizadasDesteMesTodos;
          metaAteHoje += metaDesteMesTodosColaboradores;
        } else if (isFuturo) {
          // Considera nada para "até hoje" (meta acumulada não inclui futuro)
          // Mas horas realizadas futuras contam? Geralmente não tem.
          // Manter 0.
        } else if (isAtual) {
          // Mês atual: proporcional
          final diaHoje = agora.day;
          // Horas realizadas até hoje no mês atual:
          // Precisamos do _horasPorDiaChart. Mas ele só é carregado se tiver 1 mês selecionado.
          // Se tiver múltiplos meses e um deles é o atual, o _horasPorDiaChart pode estar null.
          // Fallback: usar horas totais do mês se não tiver chart? Não, "até hoje" implica parcial.
          // Se não temos detalhe dia-a-dia, assumimos que tudo apontado no mês é "até hoje"? Pode ser, já que não se aponta futuro.
          horasAteHoje += horasRealizadasDesteMesTodos;

          // Meta proporcional
          final diasUteisAteHoje = _diasUteisAteDia(ano, mes, diaHoje);
          if (diasUteisMes > 0) {
            metaAteHoje +=
                (diasUteisAteHoje / diasUteisMes) *
                metaDesteMesTodosColaboradores;
          }
        }
      }

      if (metaAteHoje > 0) {
        percentualFeitoAteHoje = (horasAteHoje / metaAteHoje) * 100;
        // Percentual deveria: se selecionou meses passados + atual, quanto do total "deveria" ter feito?
        // É complexo com múltiplos meses. simplificação:
        // Comparar metaAteHoje com metaTotalMes (que é a soma de todos os meses selecionados)
        percentualDeveriaAteHoje = (metaAteHoje / metaTotalMes) * 100;
      }
    }

    return {
      'totalColaboradores': colaboradoresUnicos.length,
      'horasTotais': horasTotais,
      'metaTotalMes': metaTotalMes,
      'percentualAlocado': percentualAlocado,
      'metasAtingidas': metasAtingidas,
      'metasPendentes': total - metasAtingidas,
      'percentualAtingido': total > 0 ? (metasAtingidas / total * 100) : 0.0,
      'horasInvestimento': horasInvestimento,
      'horasCusteio': horasCusteio,
      'progInvestimento': progInvestimento,
      'progCusteio': progCusteio,
      'percentualInvestimento': percentualInvestimento,
      'horasAteHoje': horasAteHoje,
      'metaAteHoje': metaAteHoje,
      'percentualFeitoAteHoje': percentualFeitoAteHoje,
      'percentualDeveriaAteHoje': percentualDeveriaAteHoje,
    };
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);
    final now = _now;
    final temDados = _dados.isNotEmpty;
    final Set<int> monthsAno = _anoSelecionado == now.year
        ? {for (var m = 1; m <= now.month; m++) m}
        : {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12};
    final statsMes = _calcularEstatisticasParaMeses(_mesesSelecionados);
    final statsAno = _calcularEstatisticasParaMeses(monthsAno);
    final String scopeLabelAno = _anoSelecionado.toString();
    final String scopeLabelMeses = _formatMesesLabel(_mesesSelecionados);

    final colors = context.tfColors;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          primary: true,
          child: Column(
            children: [
              // Barra: Ano, Mês, Empregados | Cards (mesma largura/altura)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context))),
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isClaro && (screenWidth < 360 || textScale >= 1.75)) ...[
                            _buildFilterDropdown(
                              label: 'ANO',
                              width: double.infinity,
                              child: _buildAnoDropdown(),
                            ),
                            const SizedBox(height: 10),
                            _buildFilterDropdown(
                              label: 'MÊS',
                              width: double.infinity,
                              child: _buildMesesFilter(),
                            ),
                          ] else if (isClaro)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: _buildFilterDropdown(
                                    label: 'ANO',
                                    width: double.infinity,
                                    child: _buildAnoDropdown(),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 6,
                                  child: _buildFilterDropdown(
                                    label: 'MÊS',
                                    width: double.infinity,
                                    child: _buildMesesFilter(),
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                _buildFilterDropdown(
                                  label: 'ANO',
                                  width: 82,
                                  child: _buildAnoDropdown(),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildFilterDropdown(
                                    label: 'MÊS',
                                    width: double.infinity,
                                    child: _buildMesesFilter(),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),
                          _buildFilterDropdown(
                            label: 'EMPREGADOS',
                            width: double.infinity,
                            child: _buildEmpregadosDropdown(),
                          ),
                          const SizedBox(height: 12),
                          _buildFilterDropdown(
                            label: 'STATUS',
                            width: double.infinity,
                            child: _buildStatusDropdown(),
                          ),
                        ],
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final maxW = constraints.maxWidth;
                          final stackClaroCards =
                              isClaro &&
                              (maxW < 880 || (maxW < 1080 && textScale > 1.25));
                          final claroTwoRowFilters =
                              isClaro && (maxW < 920 && textScale > 1.25);

                          final Widget cardAno;
                          final Widget cardMes;
                          if (!temDados) {
                            cardAno = const SizedBox.shrink();
                            cardMes = const SizedBox.shrink();
                          } else {
                            cardAno = _buildResumoInvestCombinadoCard(
                              metaTotal: (statsAno['metaTotalMes'] as num? ?? 0).toDouble(),
                              horasAlocadas: (statsAno['horasTotais'] as num? ?? 0).toDouble(),
                              horasInvestimento: (statsAno['horasInvestimento'] as num? ?? 0).toDouble(),
                              horasCusteio: (statsAno['horasCusteio'] as num? ?? 0).toDouble(),
                              scopeLabel: scopeLabelAno,
                              compact: true,
                              wrapInIntrinsicHeight: stackClaroCards,
                            );
                            cardMes = _buildResumoInvestCombinadoCard(
                              metaTotal: (statsMes['metaTotalMes'] as num? ?? 0).toDouble(),
                              horasAlocadas: (statsMes['horasTotais'] as num? ?? 0).toDouble(),
                              horasInvestimento: (statsMes['horasInvestimento'] as num? ?? 0).toDouble(),
                              horasCusteio: (statsMes['horasCusteio'] as num? ?? 0).toDouble(),
                              scopeLabel: scopeLabelMeses,
                              compact: true,
                              wrapInIntrinsicHeight: stackClaroCards,
                            );
                          }

                          // Em monitores amplos (>= 1560px): Ano | Filtros | Mês em 100% da largura
                          if (maxW >= 1560 && (!isClaro || textScale <= 1.25)) {
                            final wideRow = Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(flex: 5, child: cardAno),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 392,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          _buildFilterDropdown(label: 'ANO', width: 104, child: _buildAnoDropdown()),
                                          const SizedBox(width: 10),
                                          Expanded(child: _buildFilterDropdown(label: 'MÊS', width: double.infinity, child: _buildMesesFilter())),
                                          const SizedBox(width: 10),
                                          Expanded(child: _buildFilterDropdown(label: 'STATUS', width: double.infinity, child: _buildStatusDropdown())),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      _buildFilterDropdown(label: 'EMPREGADOS', width: double.infinity, child: _buildEmpregadosDropdown()),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(flex: 5, child: cardMes),
                              ],
                            );
                            return isClaro
                                ? ConstrainedBox(
                                    constraints: const BoxConstraints(minHeight: 152),
                                    child: IntrinsicHeight(child: wideRow),
                                  )
                                : SizedBox(height: 152, child: wideRow);
                          }

                          // Em 1440x900, 1366x768, 768x900 e Zoom 125%-160%
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (claroTwoRowFilters) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: _buildFilterDropdown(
                                        label: 'ANO',
                                        width: double.infinity,
                                        child: _buildAnoDropdown(),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 3,
                                      child: _buildFilterDropdown(
                                        label: 'MÊS',
                                        width: double.infinity,
                                        child: _buildMesesFilter(),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 3,
                                      child: _buildFilterDropdown(
                                        label: 'STATUS',
                                        width: double.infinity,
                                        child: _buildStatusDropdown(),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _buildFilterDropdown(
                                  label: 'EMPREGADOS',
                                  width: double.infinity,
                                  child: _buildEmpregadosDropdown(),
                                ),
                              ] else
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _buildFilterDropdown(label: 'ANO', width: 104, child: _buildAnoDropdown()),
                                    const SizedBox(width: 10),
                                    _buildFilterDropdown(label: 'MÊS', width: 144, child: _buildMesesFilter()),
                                    const SizedBox(width: 10),
                                    _buildFilterDropdown(label: 'STATUS', width: 150, child: _buildStatusDropdown()),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _buildFilterDropdown(
                                        label: 'EMPREGADOS',
                                        width: double.infinity,
                                        child: _buildEmpregadosDropdown(),
                                      ),
                                    ),
                                  ],
                                ),
                              if (temDados) const SizedBox(height: 10),
                              if (temDados && isClaro) ...[
                                if (!stackClaroCards)
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(child: cardAno),
                                        const SizedBox(width: 12),
                                        Expanded(child: cardMes),
                                      ],
                                    ),
                                  )
                                else
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      cardAno,
                                      const SizedBox(height: 10),
                                      cardMes,
                                    ],
                                  ),
                              ] else if (temDados && maxW >= 880)
                                SizedBox(
                                  height: 150,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: cardAno),
                                      const SizedBox(width: 12),
                                      Expanded(child: cardMes),
                                    ],
                                  ),
                                )
                              else if (temDados)
                                Column(
                                  children: [
                                    SizedBox(height: 150, child: cardAno),
                                    const SizedBox(height: 10),
                                    SizedBox(height: 150, child: cardMes),
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
              ),
              if (!temDados)
                _buildEstadoConsulta(
                  _isLoading
                      ? 'Carregando dados de $_anoSelecionado...'
                      : _falhaAno
                      ? 'Não foi possível carregar os dados de $_anoSelecionado.'
                      : 'Nenhum dado encontrado para $_anoSelecionado.',
                  tentarNovamente: _falhaAno ? _carregarDados : null,
                )
              else Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: colors.background,
                child: Column(
                  children: [
                    // No mobile: cards em coluna acima do gráfico
                    if (isMobile)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildResumoInvestCombinadoCard(
                            metaTotal: (statsMes['metaTotalMes'] as num? ?? 0)
                                .toDouble(),
                            horasAlocadas:
                                (statsMes['horasTotais'] as num? ?? 0)
                                    .toDouble(),
                            horasInvestimento:
                                (statsMes['horasInvestimento'] as num? ?? 0)
                                    .toDouble(),
                            horasCusteio:
                                (statsMes['horasCusteio'] as num? ?? 0)
                                    .toDouble(),
                            scopeLabel: scopeLabelMeses,
                            compact: false,
                            stacked: true,
                          ),
                          const SizedBox(height: 12),
                          _buildStatCard(
                            title: 'Colaboradores',
                            value: statsMes['totalColaboradores'].toString(),
                            subtitle: null,
                            icon: Icons.people,
                            iconColor: Colors.blue[600]!,
                            backgroundColor: Colors.blue[50]!,
                          ),
                          const SizedBox(height: 12),
                          _buildVelocimetroAteHojeCard(
                            horasAteHoje: (statsMes['horasAteHoje'] as num)
                                .toDouble(),
                            metaAteHoje: (statsMes['metaAteHoje'] as num)
                                .toDouble(),
                            percentualFeitoAteHoje:
                                (statsMes['percentualFeitoAteHoje'] as num)
                                    .toDouble(),
                            percentualDeveriaAteHoje:
                                (statsMes['percentualDeveriaAteHoje'] as num)
                                    .toDouble(),
                          ),
                          const SizedBox(height: 12),
                          _buildStatCard(
                            title: 'Horas Alocadas',
                            value: (statsMes['horasTotais'] as num)
                                .toStringAsFixed(0)
                                .replaceAllMapped(
                                  RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                                  (m) => '${m[1]}.',
                                ),
                            subtitle: null,
                            icon: Icons.access_time,
                            iconColor: Colors.green[700]!,
                            backgroundColor: Colors.green[50]!,
                          ),
                          // Cards antigos (Meta Mensal, Status Metas, Custeio/Invest.) removidos
                        ],
                      ),
                    if (_mesesSelecionados.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      if (_ocultarGraficos)
                        isClaro
                            ? LayoutBuilder(
                                builder: (context, constraints) {
                                  final isNarrowBanner =
                                      constraints.maxWidth < 520 ||
                                      textScale > 1.3;
                                  final summaryText = Text(
                                    'Gráficos gerenciais recolhidos (${_dadosTabelaMetas.length} colaboradores exibidos abaixo)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    softWrap: true,
                                  );
                                  final expandBtn = TextButton.icon(
                                    onPressed: _toggleOcultarGraficos,
                                    icon: Icon(
                                      Icons.unfold_more,
                                      size: 16,
                                      color: SapTableStyle.linkColor(context),
                                    ),
                                    label: Text(
                                      'Expandir gráficos',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: SapTableStyle.linkColor(context),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  );
                                  return Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: SapTableStyle.enabledBorderColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                    child: isNarrowBanner
                                        ? Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          top: 2,
                                                        ),
                                                    child: Icon(
                                                      Icons
                                                          .insert_chart_outlined,
                                                      size: 16,
                                                      color:
                                                          colors.textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(child: summaryText),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child: expandBtn,
                                              ),
                                            ],
                                          )
                                        : Row(
                                            children: [
                                              Icon(
                                                Icons.insert_chart_outlined,
                                                size: 16,
                                                color: colors.textSecondary,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(child: summaryText),
                                              const SizedBox(width: 8),
                                              expandBtn,
                                            ],
                                          ),
                                  );
                                },
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.insert_chart_outlined, size: 16, color: colors.textSecondary),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Gráficos gerenciais recolhidos (${_dadosTabelaMetas.length} colaboradores exibidos abaixo)',
                                      style: TextStyle(fontSize: 12, color: colors.textSecondary, fontWeight: FontWeight.w500),
                                    ),
                                    const Spacer(),
                                    TextButton.icon(
                                      onPressed: _toggleOcultarGraficos,
                                      icon: Icon(Icons.unfold_more, size: 16, color: SapTableStyle.linkColor(context)),
                                      label: Text(
                                        'Expandir gráficos',
                                        style: TextStyle(fontSize: 12, color: SapTableStyle.linkColor(context), fontWeight: FontWeight.w600),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                      else if (isClaro)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final availableW = constraints.maxWidth;
                            final stackDualCharts =
                                availableW < 1024 || textScale >= 1.5;
                            final stackTabHeader =
                                availableW < 920 || textScale > 1.25;
                            final useScrollableTabs =
                                availableW < 680 || textScale >= 1.35;

                            final tabBar = TabBar(
                              controller: _graficoTabController,
                              isScrollable: useScrollableTabs,
                              tabAlignment: useScrollableTabs
                                  ? TabAlignment.start
                                  : null,
                              labelColor: SapTableStyle.toolbarAccent(context),
                              unselectedLabelColor: colors.textSecondary,
                              indicatorColor:
                                  SapTableStyle.toolbarAccent(context),
                              dividerColor: colors.borderSubtle,
                              onTap: (index) {
                                if (_graficoTabIndex != index) {
                                  setState(() => _graficoTabIndex = index);
                                }
                              },
                              tabs: const [
                                Tab(text: 'Horas acumuladas no mês'),
                                Tab(text: 'Horas Extras'),
                              ],
                            );

                            final collapseButton = Tooltip(
                              message:
                                  'Recolher gráficos para ampliar a área da tabela de colaboradores',
                              child: TextButton.icon(
                                onPressed: _toggleOcultarGraficos,
                                icon: Icon(
                                  Icons.unfold_less,
                                  size: 16,
                                  color: colors.textSecondary,
                                ),
                                label: Text(
                                  'Recolher gráficos',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            );

                            final Widget activeTabContent;
                            if (_graficoTabIndex == 0) {
                              if (!stackDualCharts) {
                                activeTabContent = SizedBox(
                                  height: 372.0,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        flex: 6,
                                        child: _buildGraficoAcumuladoMes(
                                          isMobile,
                                          expandPlot: true,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        flex: 4,
                                        child: _buildGraficoAnoCombinado(
                                          isMobile,
                                          expandPlot: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              } else {
                                final chartPlotH = isMobile ? 224.0 : 256.0;
                                activeTabContent = Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildGraficoAcumuladoMes(
                                      isMobile,
                                      expandPlot: false,
                                      plotHeight: chartPlotH,
                                    ),
                                    const SizedBox(height: 12),
                                    _buildGraficoAnoCombinado(
                                      isMobile,
                                      expandPlot: false,
                                      plotHeight: chartPlotH,
                                    ),
                                  ],
                                );
                              }
                            } else {
                              activeTabContent = _buildGraficoHoraExtra(
                                isMobile,
                                expandPlot: false,
                                plotHeight: isMobile ? 236.0 : 280.0,
                              );
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (stackTabHeader) ...[
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: collapseButton,
                                  ),
                                  const SizedBox(height: 4),
                                  tabBar,
                                ] else
                                  Row(
                                    children: [
                                      Expanded(child: tabBar),
                                      const SizedBox(width: 8),
                                      collapseButton,
                                    ],
                                  ),
                                const SizedBox(height: 8),
                                activeTabContent,
                              ],
                            );
                          },
                        )
                      else
                        SizedBox(
                          height: isMobile ? 320.0 : 372.0,
                          child: DefaultTabController(
                            length: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TabBar(
                                        labelColor: SapTableStyle.linkColor(context),
                                        unselectedLabelColor: colors.textSecondary,
                                        indicatorColor: SapTableStyle.toolbarAccent(context),
                                        tabs: const [
                                          Tab(text: 'Horas acumuladas no mês'),
                                          Tab(text: 'Horas Extras'),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Tooltip(
                                      message: 'Recolher gráficos para ampliar a área da tabela de colaboradores',
                                      child: TextButton.icon(
                                        onPressed: _toggleOcultarGraficos,
                                        icon: Icon(Icons.unfold_less, size: 16, color: colors.textSecondary),
                                        label: Text(
                                          'Recolher gráficos',
                                          style: TextStyle(fontSize: 11.5, color: colors.textSecondary, fontWeight: FontWeight.w600),
                                        ),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: TabBarView(
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            flex: 7,
                                            child: _buildGraficoAcumuladoMes(
                                              isMobile,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            flex: 3,
                                            child: _buildGraficoAnoCombinado(
                                              isMobile,
                                            ),
                                          ),
                                        ],
                                      ),
                                      _buildGraficoHoraExtra(isMobile),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (temDados) Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _dadosTabelaMetas.isEmpty
                    ? Center(
                        child: Text(
                          'Nenhum dado encontrado',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      )
                    : _buildTabelaCompacta(isMobile),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEstadoConsulta(String mensagem, {VoidCallback? tentarNovamente}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                mensagem,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.tfColors.textSecondary),
              ),
            ),
            if (tentarNovamente != null)
              TextButton(onPressed: tentarNovamente, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }

  Widget _buildTabelaCompacta(bool isMobile) {
    // Dados do mês + quem não alocou nada ainda
    final dadosTabela = _dadosTabelaMetas;
    final Map<String, List<HorasEmpregadoMes>> dadosPorEmpregado = {};
    for (var dado in dadosTabela) {
      final key = '${dado.nomeEmpregado}_${dado.matricula}';
      dadosPorEmpregado.putIfAbsent(key, () => []);
      dadosPorEmpregado[key]!.add(dado);
    }

    // Se houver mais de um mês selecionado, agregamos por colaborador
    final bool agregado = _mesesSelecionados.length > 1;
    List<HorasEmpregadoMes> fonteLinhas;
    if (agregado) {
      fonteLinhas = dadosPorEmpregado.values.map((lista) {
        lista.sort((a, b) {
          final anoCompare = a.ano.compareTo(b.ano);
          if (anoCompare != 0) return anoCompare;
          return a.mes.compareTo(b.mes);
        });
        final first = lista.first;
        double somaApontadas = 0;
        double somaMeta = 0;
        double somaExtras = 0;
        double somaProg = 0;
        double somaProgInv = 0;
        double somaProgCus = 0;
        double somaInv = 0;
        double somaCus = 0;
        double somaHexInv = 0;
        double somaHexCus = 0;
        double somaHex50Inv = 0;
        double somaHex50Cus = 0;
        double somaHex100Inv = 0;
        double somaHex100Cus = 0;
        for (var d in lista) {
          somaApontadas += d.horasApontadas;
          somaMeta += d.metaMensal;
          somaExtras += d.horasExtras;
          somaProg += d.horasProgramadas;
          somaProgInv += d.horasProgramadasInvestimento;
          somaProgCus += d.horasProgramadasCusteio;
          somaInv += d.horasInvestimento;
          somaCus += d.horasCusteio;
          somaHexInv += d.horasExtrasInvestimento;
          somaHexCus += d.horasExtrasCusteio;
          somaHex50Inv += d.horasExtras50Investimento;
          somaHex50Cus += d.horasExtras50Custeio;
          somaHex100Inv += d.horasExtras100Investimento;
          somaHex100Cus += d.horasExtras100Custeio;
        }
        return HorasEmpregadoMes(
          numeroPessoa: first.numeroPessoa,
          nomeEmpregado: first.nomeEmpregado,
          matricula: first.matricula,
          ano: _anoSelecionado,
          mes: 0, // indica "selecionados"
          horasApontadas: somaApontadas,
          horasFaltantes: (somaMeta - somaApontadas).clamp(
            0.0,
            double.infinity,
          ),
          semApontamento: somaApontadas == 0,
          horasExtras: somaExtras,
          metaMensal: somaMeta,
          horasProgramadas: somaProg,
          horasProgramadasInvestimento: somaProgInv,
          horasProgramadasCusteio: somaProgCus,
          horasInvestimento: somaInv,
          horasCusteio: somaCus,
          horasExtrasInvestimento: somaHexInv,
          horasExtrasCusteio: somaHexCus,
          horasExtras50Investimento: somaHex50Inv,
          horasExtras50Custeio: somaHex50Cus,
          horasExtras100Investimento: somaHex100Inv,
          horasExtras100Custeio: somaHex100Cus,
        );
      }).toList()..sort((a, b) => a.nomeEmpregado.compareTo(b.nomeEmpregado));
    } else {
      fonteLinhas = dadosPorEmpregado.values.expand((lista) {
        // Ordenar por mês
        lista.sort((a, b) {
          final anoCompare = a.ano.compareTo(b.ano);
          if (anoCompare != 0) return anoCompare;
          return a.mes.compareTo(b.mes);
        });
        return lista;
      }).toList();
    }

    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);
    final headerStyle = SapTableStyle.headerTextStyle(context);
    final double barTrackWidth = isClaro
        ? ((isMobile ? 148.0 : 192.0) * textScale.clamp(1.0, 2.0)).roundToDouble()
        : (isMobile ? 148.0 : 192.0);
    final double ciMinWidth = isClaro
        ? ((isMobile ? 78.0 : 92.0) * textScale.clamp(1.0, 1.6)).roundToDouble()
        : (isMobile ? 70.0 : 88.0);
    final double numColWidth = isClaro
        ? ((isMobile ? 62.0 : 78.0) * textScale.clamp(1.0, 1.5)).roundToDouble()
        : (isMobile ? 60.0 : 76.0);
    final double effectiveHeadingRowHeight = isClaro
        ? (SapTableStyle.headingRowHeight * math.max(1.0, textScale * 0.85))
            .clamp(38.0, 64.0)
        : SapTableStyle.headingRowHeight;
    final double effectiveDataRowMinHeight = isClaro
        ? (46.0 * textScale).clamp(46.0, 112.0)
        : 46.0;
    final double effectiveDataRowMaxHeight = isClaro ? double.infinity : 58.0;

    final dataTableWidget = SapTableStyle.wrapDataTable(
      context,
      child: DataTable(
        border: SapTableStyle.tableBorder(context),
        headingRowHeight: effectiveHeadingRowHeight,
        dataRowMinHeight: effectiveDataRowMinHeight,
        dataRowMaxHeight: effectiveDataRowMaxHeight,
        columnSpacing: SapTableStyle.columnSpacing,
        horizontalMargin: SapTableStyle.horizontalMargin,
        dividerThickness: SapTableStyle.dividerThickness,
        headingRowColor: WidgetStateProperty.all(SapTableStyle.headerNavy(context)),
        columns: [
          DataColumn(label: Text('Empregado', style: headerStyle)),
          DataColumn(label: Text('Matrícula', style: headerStyle)),
          DataColumn(label: Text('Mês', style: headerStyle)),
          DataColumn(label: Text('Gráficos', style: headerStyle)),
          DataColumn(label: Text('C/I', style: headerStyle)),
          DataColumn(label: Text('Programado', style: headerStyle), numeric: true),
          DataColumn(label: Text('Alocado', style: headerStyle), numeric: true),
          DataColumn(label: Text('HCOOM', style: headerStyle), numeric: true),
          DataColumn(label: Text('HHE050', style: headerStyle), numeric: true),
          DataColumn(label: Text('HHE100', style: headerStyle), numeric: true),
          DataColumn(label: Text('Horas Faltantes', style: headerStyle), numeric: true),
          DataColumn(label: Text('Status', style: headerStyle)),
          DataColumn(label: Text('Ordens', style: headerStyle)),
        ],
        rows: fonteLinhas.map((dado) {
          final corStatus = isClaro
              ? _horasCorStatus(
                  dado.horasApontadas,
                  dado.metaMensal,
                  dado.semApontamento,
                  isClaro: true,
                )
              : _getCorStatus(
                  dado.horasApontadas,
                  dado.metaMensal,
                  dado.semApontamento,
                );
          final statusText = dado.semApontamento
              ? (dado.horasApontadas == 0
                    ? 'Não alocou nada ainda'
                    : 'Sem Apontamento')
              : dado.horasApontadas >= dado.metaMensal
              ? 'Meta Atingida'
              : dado.horasApontadas >= dado.metaMensal * 0.75
              ? 'Em Risco'
              : 'Abaixo da Meta';

          final custeioColor = isDark ? const Color(0xFFFB923C) : Colors.orange[800]!;
          final investColor = isDark ? const Color(0xFFC084FC) : Colors.purple[600]!;
          final linkBlue = SapTableStyle.linkColor(context);
          final accentColor = SapTableStyle.toolbarAccent(context);
          final missingHoursColor = dado.horasFaltantes > 0
              ? (isClaro ? TFPrimitiveColors.amber700 : DSColors.warning)
              : (isClaro ? TFPrimitiveColors.green700 : DSColors.success);

          TextStyle numStyle(double v, Color semantic) {
            final isZero = v.abs() < 0.005;
            return TextStyle(
              fontWeight: isZero ? FontWeight.w500 : FontWeight.w700,
              color: isZero
                  ? colors.textSecondary.withValues(alpha: isClaro ? 0.72 : 0.55)
                  : semantic,
              fontSize: isMobile ? 11 : 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            );
          }

          Widget wrapColWidth(double minW, Widget child) {
            return isClaro
                ? ConstrainedBox(
                    constraints: BoxConstraints(minWidth: minW),
                    child: child,
                  )
                : SizedBox(width: minW, child: child);
          }

          return DataRow(
            // ADD-08C: fundo semântico suave + indicador lateral discreto (evita cansaço visual do fundo rosa forte)
            color: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.hovered)) {
                return SapTableStyle.toolbarAccent(context).withValues(alpha: isDark ? 0.18 : 0.06);
              }
              if (dado.semApontamento) {
                return colors.danger.withValues(alpha: isDark ? 0.07 : 0.035);
              }
              if (dado.horasApontadas >= dado.metaMensal && dado.metaMensal > 0) {
                return colors.success.withValues(alpha: isDark ? 0.06 : 0.03);
              }
              return null;
            }),
            cells: [
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Indicador lateral semântico ADD-08C (3px)
                    Container(
                      width: 3,
                      height: 32,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: corStatus,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Icon(
                      Icons.person_outline,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        dado.nomeEmpregado,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          fontSize: isMobile ? 12 : 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              DataCell(
                Text(
                  dado.matricula,
                  style: TextStyle(
                    fontSize: isMobile ? 12 : 13,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isClaro ? accentColor : DSColors.blue)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    dado.mes == 0
                        ? 'Selecionados/$_anoSelecionado'
                        : '${_getNomeMes(dado.mes)}/${dado.ano}',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.w600,
                      color: isClaro ? accentColor : DSColors.blue1,
                    ),
                  ),
                ),
              ),
              DataCell(
                Tooltip(
                  message:
                      'Meta individual: ${dado.metaMensal.toStringAsFixed(0)} h\n'
                      'Programado: ${dado.horasProgramadas.toStringAsFixed(1)} h\n'
                      'Alocado: ${dado.horasApontadas.toStringAsFixed(2)} h'
                      '${dado.horasExtras > 0 ? '\nHoras Extras: ${dado.horasExtras.toStringAsFixed(1)} h' : ''}',
                  child: Padding(
                    padding: isClaro
                        ? const EdgeInsets.symmetric(vertical: 4)
                        : EdgeInsets.zero,
                    child: SizedBox(
                      width: barTrackWidth,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Topo: horas programadas / meta do mês
                          if (isClaro)
                            Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  dado.horasProgramadas.toStringAsFixed(0),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: linkBlue,
                                    fontSize: isMobile ? 12 : 13,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  '/ ${dado.metaMensal.toStringAsFixed(0)}h',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10.5 : 11.5,
                                    color: colors.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Prog.',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10 : 11,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  dado.horasProgramadas.toStringAsFixed(0),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: linkBlue,
                                    fontSize: isMobile ? 12 : 13,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '/ ${dado.metaMensal.toStringAsFixed(0)}h',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10.5 : 11.5,
                                    color: colors.textSecondary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Prog.',
                                    style: TextStyle(
                                      fontSize: isMobile ? 10 : 11,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 2),
                          // Barra de horas programadas (azul)
                          SizedBox(
                            height: 5,
                            width: double.infinity,
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: Container(
                                    width: double.infinity,
                                    height: 5,
                                    color: colors.surfaceSecondary,
                                  ),
                                ),
                                if (dado.horasProgramadas > 0 && dado.metaMensal > 0)
                                  Positioned(
                                    left: 0,
                                    child: SizedBox(
                                      width:
                                          ((dado.horasProgramadas /
                                                  dado.metaMensal)
                                              .clamp(0.0, 1.0) *
                                          barTrackWidth),
                                      height: 5,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: Container(color: linkBlue),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          // Barra de horas alocadas (apontadas)
                          SizedBox(
                            height: 5,
                            width: double.infinity,
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: Container(
                                    width: double.infinity,
                                    height: 5,
                                    color: colors.surfaceSecondary,
                                  ),
                                ),
                                if (dado.horasApontadas > 0 && dado.metaMensal > 0)
                                  Positioned(
                                    left: 0,
                                    child: SizedBox(
                                      width:
                                          (dado.horasApontadas / dado.metaMensal)
                                              .clamp(0.0, 1.0) *
                                          barTrackWidth,
                                      height: 5,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: Container(color: corStatus),
                                      ),
                                    ),
                                  ),
                                if (dado.horasExtras > 0 && dado.metaMensal > 0)
                                  Positioned(
                                    left:
                                        (dado.horasApontadas / dado.metaMensal)
                                            .clamp(0.0, 1.0) *
                                        barTrackWidth,
                                    child: SizedBox(
                                      width:
                                          (dado.horasExtras / dado.metaMensal)
                                              .clamp(0.0, 1.0) *
                                          barTrackWidth,
                                      height: 5,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: Container(
                                          color: isClaro
                                              ? TFPrimitiveColors.amber600
                                              : DSColors.warning,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          // Base: horas alocadas (apontadas) do mês
                          if (isClaro)
                            Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  dado.horasApontadas.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: corStatus,
                                    fontSize: isMobile ? 11.5 : 12.5,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  '/ ${dado.metaMensal.toStringAsFixed(0)}h',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10.5 : 11.5,
                                    color: colors.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Aloc.',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10 : 11,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  dado.horasApontadas.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: corStatus,
                                    fontSize: isMobile ? 11.5 : 12.5,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '/ ${dado.metaMensal.toStringAsFixed(0)}h',
                                  style: TextStyle(
                                    fontSize: isMobile ? 10.5 : 11.5,
                                    color: colors.textSecondary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Aloc.',
                                    style: TextStyle(
                                      fontSize: isMobile ? 10 : 11,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Coluna C/I (Custeio / Investimento)
              DataCell(
                wrapColWidth(
                  ciMinWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Custeio',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: custeioColor,
                          fontSize: isMobile ? 10 : 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Investimento',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: investColor,
                          fontSize: isMobile ? 10 : 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Coluna Programado (duas linhas: Custeio e Investimento)
              DataCell(
                wrapColWidth(
                  numColWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dado.horasProgramadasCusteio.toStringAsFixed(0),
                        style: numStyle(dado.horasProgramadasCusteio, custeioColor),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        dado.horasProgramadasInvestimento.toStringAsFixed(0),
                        style: numStyle(dado.horasProgramadasInvestimento, investColor),
                      ),
                    ],
                  ),
                ),
              ),
              // Coluna Alocado (duas linhas: Custeio e Investimento)
              DataCell(
                wrapColWidth(
                  numColWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dado.horasCusteio.toStringAsFixed(0),
                        style: numStyle(dado.horasCusteio, custeioColor),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        dado.horasInvestimento.toStringAsFixed(0),
                        style: numStyle(dado.horasInvestimento, investColor),
                      ),
                    ],
                  ),
                ),
              ),
              // Coluna HCOOM (horas comuns = sem HHE)
              DataCell(
                wrapColWidth(
                  numColWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ((dado.horasCusteio - dado.horasExtrasCusteio).clamp(0.0, double.infinity)).toStringAsFixed(0),
                        style: numStyle((dado.horasCusteio - dado.horasExtrasCusteio).clamp(0.0, double.infinity), custeioColor),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        ((dado.horasInvestimento - dado.horasExtrasInvestimento).clamp(0.0, double.infinity)).toStringAsFixed(0),
                        style: numStyle((dado.horasInvestimento - dado.horasExtrasInvestimento).clamp(0.0, double.infinity), investColor),
                      ),
                    ],
                  ),
                ),
              ),
              // Coluna HHE050
              DataCell(
                wrapColWidth(
                  numColWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dado.horasExtras50Custeio.toStringAsFixed(0),
                        style: numStyle(dado.horasExtras50Custeio, custeioColor),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        dado.horasExtras50Investimento.toStringAsFixed(0),
                        style: numStyle(dado.horasExtras50Investimento, investColor),
                      ),
                    ],
                  ),
                ),
              ),
              // Coluna HHE100
              DataCell(
                wrapColWidth(
                  numColWidth,
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dado.horasExtras100Custeio.toStringAsFixed(0),
                        style: numStyle(dado.horasExtras100Custeio, custeioColor),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        dado.horasExtras100Investimento.toStringAsFixed(0),
                        style: numStyle(dado.horasExtras100Investimento, investColor),
                      ),
                    ],
                  ),
                ),
              ),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      dado.horasFaltantes > 0
                          ? Icons.trending_down
                          : Icons.check_circle,
                      size: 16,
                      color: missingHoursColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dado.horasFaltantes.toStringAsFixed(2),
                      style: TextStyle(
                        color: missingHoursColor,
                        fontWeight: FontWeight.w600,
                        fontSize: isMobile ? 12 : 14,
                      ),
                    ),
                  ],
                ),
              ),
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: corStatus.withValues(alpha: isClaro ? 0.12 : 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: corStatus, width: 1.5),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: corStatus,
                      fontSize: isMobile ? 10 : 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              DataCell(
                TextButton.icon(
                  onPressed: () => _mostrarOrdensEmpregadoMes(dado),
                  icon: Icon(
                    Icons.assignment,
                    size: 16,
                    color: isClaro ? linkBlue : DSColors.blue1,
                  ),
                  label: Text(
                    'Ver',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: isClaro ? FontWeight.w600 : FontWeight.normal,
                      color: isClaro ? linkBlue : DSColors.blue1,
                    ),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );

    return Container(
      color: colors.surface,
      child: SingleChildScrollView(
        primary: false,
        scrollDirection: Axis.horizontal,
        child: isClaro
            ? dataTableWidget
            : SingleChildScrollView(
                primary: false,
                child: dataTableWidget,
              ),
      ),
    );
  }

  Widget _buildGraficoAcumuladoMes(
    bool isMobile, {
    bool expandPlot = true,
    double plotHeight = 230.0,
  }) {
    final ano = _anoSelecionado;
    if (_mesesSelecionados.isEmpty) return const SizedBox.shrink();
    if (_carregandoGrafico || _falhaGrafico) {
      final estado = _buildEstadoConsulta(
        _carregandoGrafico
            ? 'Carregando horas por dia...'
            : 'Não foi possível carregar as horas por dia.',
        tentarNovamente: _falhaGrafico ? _carregarGraficoMetas : null,
      );
      return expandPlot ? estado : SizedBox(height: plotHeight, child: estado);
    }

    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);

    // Para múltiplos meses, vamos concatenar os dias de cada mês no eixo X
    final numEmpregados = _dadosTabelaMetas
        .map((d) => d.matricula)
        .toSet()
        .length;
    final porDia = _horasPorDiaChart ?? {};

    final doMes = _dadosDoMesSelecionado;
    final totalAlocadoMes = doMes.fold<double>(
      0,
      (s, d) => s + d.horasApontadas,
    );
    final totalCusteioMes = doMes.fold<double>(0, (s, d) => s + d.horasCusteio);
    final totalInvestimentoMes = doMes.fold<double>(
      0,
      (s, d) => s + d.horasInvestimento,
    );

    final hoje = _now;

    double acumPossivel = 0;
    double acumAlocado = 0;
    final spotsPossivel = <FlSpot>[];
    final spotsAlocado = <FlSpot>[];
    final spotsCusteio = <FlSpot>[];
    final spotsInvestimento = <FlSpot>[];

    // Labels para o eixo X (dia/mês)
    final Map<int, String> xLabels = {};
    final Map<int, String> xLabelsCompact = {};
    int xPosition = 0;

    // Ordenar meses para exibição sequencial
    final mesesOrdenados = _mesesSelecionados.toList()..sort();

    for (var mes in mesesOrdenados) {
      final lastDay = DateTime(ano, mes + 1, 0).day;
      final mesmoMesAno = hoje.year == ano && hoje.month == mes;
      final diaHoje = hoje.day;
      final mesAbbr = _getNomeMes(mes).substring(0, 3);

      for (int d = 1; d <= lastDay; d++) {
        final dt = DateTime(ano, mes, d);
        final isDiaUtil =
            dt.weekday >= DateTime.monday && dt.weekday <= DateTime.friday;
        if (isDiaUtil) acumPossivel += 8.0 * numEmpregados;

        final chave =
            '${ano.toString()}-${mes.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

        // Só acumular até hoje se for o mês atual
        if (!mesmoMesAno || d <= diaHoje) {
          acumAlocado += porDia[chave] ?? 0;
        }

        spotsPossivel.add(FlSpot(xPosition.toDouble(), acumPossivel));

        // Horas alocadas, custeio e investimento: linha só até hoje
        if (!mesmoMesAno || d <= diaHoje) {
          spotsAlocado.add(FlSpot(xPosition.toDouble(), acumAlocado));
          final ratio = totalAlocadoMes > 0
              ? (acumAlocado / totalAlocadoMes).clamp(0.0, 1.0)
              : 0.0;
          spotsCusteio.add(
            FlSpot(xPosition.toDouble(), totalCusteioMes * ratio),
          );
          spotsInvestimento.add(
            FlSpot(xPosition.toDouble(), totalInvestimentoMes * ratio),
          );
        }

        // Adicionar label a cada 5 dias ou no primeiro/último dia do mês
        if (d == 1 || d == lastDay || d % 5 == 0) {
          xLabels[xPosition] = '$d/$mesAbbr';
        }
        if (mesesOrdenados.length == 1) {
          if (d == 1 || d == 15 || d == lastDay) {
            xLabelsCompact[xPosition] = '$d/$mesAbbr';
          }
        } else if (d == 1) {
          xLabelsCompact[xPosition] = mesAbbr;
        }

        xPosition++;
      }
    }
    if (mesesOrdenados.length > 1 && xPosition > 0) {
      final lastMes = mesesOrdenados.last;
      xLabelsCompact[xPosition - 1] =
          '${DateTime(ano, lastMes + 1, 0).day}/${_getNomeMes(lastMes).substring(0, 3)}';
    }

    final maxY = [
      ...spotsPossivel.map((e) => e.y),
      ...spotsAlocado.map((e) => e.y),
      ...spotsCusteio.map((e) => e.y),
      ...spotsInvestimento.map((e) => e.y),
    ].fold<double>(0, (p, c) => c > p ? c : p);

    // Evitar clamp(lower, upper) com lower > upper (ex.: maxY == 0)
    final maxYScale = maxY <= 0 ? 1.0 : (maxY + 1);
    final intervalY = maxY <= 0 ? 1.0 : (maxY / 4).clamp(1.0, maxY);

    final lineBars = <LineChartBarData>[
      LineChartBarData(
        spots: spotsPossivel,
        isCurved: false,
        color: Colors.indigo,
        barWidth: 3,
        dotData: FlDotData(show: !isClaro || xPosition <= 40),
      ),
      LineChartBarData(
        spots: spotsAlocado,
        isCurved: false,
        color: Colors.teal,
        barWidth: 3,
        dotData: FlDotData(show: !isClaro || xPosition <= 40),
      ),
      LineChartBarData(
        spots: spotsCusteio,
        isCurved: false,
        color: Colors.orange[800],
        barWidth: 2,
        dotData: FlDotData(show: !isClaro),
      ),
      LineChartBarData(
        spots: spotsInvestimento,
        isCurved: false,
        color: Colors.purple.shade600,
        barWidth: 2,
        dotData: FlDotData(show: !isClaro),
      ),
    ];
    const indiceBarraHoje =
        4; // 0=possível, 1=alocado, 2=custeio, 3=investimento, 4=hoje

    final colors = context.tfColors;

    Widget buildClaroChartPlot() {
      return LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final leftReserved = (42.0 * textScale).clamp(42.0, 74.0);
          final bottomReserved = (22.0 * textScale).clamp(22.0, 44.0);
          final plotW = math.max(1.0, w - leftReserved);
          final plotH = math.max(1.0, h - bottomReserved);
          final useCompactTicks = plotW < 360 || textScale >= 1.45;
          final activeXLabels = useCompactTicks ? xLabelsCompact : xLabels;
          final maxXVal = math.max(1, xPosition - 1).toDouble();

          final showOnlyPrimaryPills = w < 440 || textScale >= 1.5;
          final pillH = (16.0 * textScale).clamp(16.0, 32.0);
          final estPillW = (54.0 * textScale).clamp(52.0, 112.0);

          final spotP = spotsPossivel.isNotEmpty ? spotsPossivel.last : null;
          final spotA = spotsAlocado.isNotEmpty ? spotsAlocado.last : null;
          final spotC = spotsCusteio.isNotEmpty ? spotsCusteio.last : null;
          final spotI = spotsInvestimento.isNotEmpty
              ? spotsInvestimento.last
              : null;

          double topFor(double y) => plotH - (y / maxYScale) * plotH;
          double clampLeft(double x) =>
              x.clamp(leftReserved + 4.0, math.max(leftReserved + 4.0, w - estPillW - 4.0));
          double clampTop(double y) =>
              y.clamp(2.0, math.max(2.0, plotH - pillH - 2.0));

          final xUltimo = spotA == null
              ? leftReserved
              : leftReserved + (maxXVal > 0 ? (spotA.x / maxXVal) * plotW : 0);

          Widget buildPill(String text, Color bg) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: bg.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(4),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              softWrap: false,
            ),
          );

          final topP = spotP != null ? clampTop(topFor(spotP.y) - 8) : 2.0;
          double topA = spotA != null ? clampTop(topFor(spotA.y) - 8) : 2.0;
          if ((topA - topP).abs() < pillH + 3) {
            topA = clampTop(
              topP + pillH + 4 <= plotH - pillH - 2
                  ? topP + pillH + 4
                  : topP - pillH - 4,
            );
          }

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              LineChart(
                LineChartData(
                  minX: 0,
                  maxX: maxXVal,
                  minY: 0,
                  maxY: maxYScale,
                  lineBarsData: lineBars,
                  showingTooltipIndicators: const [],
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: leftReserved,
                        interval: intervalY,
                        getTitlesWidget: (value, meta) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                _fmtMilhar(value),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: colors.textSecondary,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: bottomReserved,
                        getTitlesWidget: (value, meta) {
                          final xPos = value.toInt();
                          if (activeXLabels.containsKey(xPos)) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  activeXLabels[xPos]!,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: colors.textSecondary,
                                  ),
                                  maxLines: 1,
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: intervalY,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: colors.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (touchedSpots) =>
                          touchedSpots.map((s) {
                            if (s.barIndex == indiceBarraHoje) {
                              return const LineTooltipItem(
                                'Hoje',
                                TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              );
                            }
                            final color = s.barIndex == 0
                                ? Colors.indigo
                                : s.barIndex == 1
                                ? Colors.teal
                                : s.barIndex == 2
                                ? Colors.orange[800]
                                : Colors.purple.shade600;
                            final label = s.barIndex == 0
                                ? 'Possível'
                                : s.barIndex == 1
                                ? 'Alocado'
                                : s.barIndex == 2
                                ? 'Custeio'
                                : 'Invest.';
                            return LineTooltipItem(
                              '$label: ${_fmtMilhar(s.y)} h',
                              TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                ),
              ),
              if (spotP != null &&
                  spotA != null &&
                  maxYScale > 0 &&
                  w >= 140 &&
                  plotH >= pillH * 2 + 8) ...[
                Positioned(
                  left: clampLeft(xUltimo - estPillW - 4),
                  top: topP,
                  child: buildPill('${_fmtMilhar(spotP.y)} h', Colors.indigo),
                ),
                Positioned(
                  left: clampLeft(xUltimo + 4),
                  top: topA,
                  child: buildPill('${_fmtMilhar(spotA.y)} h', Colors.teal),
                ),
                if (!showOnlyPrimaryPills && spotC != null)
                  Positioned(
                    left: clampLeft(xUltimo - estPillW - 4),
                    top: clampTop(topFor(spotC.y) + 10),
                    child: buildPill(
                      '${_fmtMilhar(spotC.y)} h',
                      Colors.orange[800]!,
                    ),
                  ),
                if (!showOnlyPrimaryPills && spotI != null)
                  Positioned(
                    left: clampLeft(xUltimo + 4),
                    top: clampTop(topFor(spotI.y) + 10),
                    child: buildPill(
                      '${_fmtMilhar(spotI.y)} h',
                      Colors.purple.shade600,
                    ),
                  ),
              ],
            ],
          );
        },
      );
    }

    final Widget plotWidget = isClaro
        ? buildClaroChartPlot()
        : Stack(
            clipBehavior: Clip.none,
            children: [
              LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (xPosition - 1).toDouble(),
                  minY: 0,
                  maxY: maxYScale,
                  lineBarsData: lineBars,
                  showingTooltipIndicators: () {
                    final list = <ShowingTooltipIndicators>[];
                    if (spotsPossivel.isNotEmpty && spotsAlocado.isNotEmpty) {
                      list.add(
                        ShowingTooltipIndicators([
                          LineBarSpot(lineBars[0], 0, spotsPossivel.last),
                          LineBarSpot(lineBars[1], 1, spotsAlocado.last),
                          LineBarSpot(lineBars[2], 2, spotsCusteio.last),
                          LineBarSpot(lineBars[3], 3, spotsInvestimento.last),
                        ]),
                      );
                    }
                    return list;
                  }(),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        interval: intervalY,
                        getTitlesWidget: (value, meta) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            _fmtMilhar(value),
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        reservedSize: 20,
                        getTitlesWidget: (value, meta) {
                          final xPos = value.toInt();
                          if (xLabels.containsKey(xPos)) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                xLabels[xPos]!,
                                style: const TextStyle(fontSize: 8),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: true,
                    verticalInterval: 1,
                    horizontalInterval: intervalY,
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (touchedSpots) =>
                          touchedSpots.map((s) {
                            if (s.barIndex == indiceBarraHoje) {
                              return LineTooltipItem(
                                'Hoje',
                                TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              );
                            }
                            final color = s.barIndex == 0
                                ? Colors.indigo
                                : s.barIndex == 1
                                ? Colors.teal
                                : s.barIndex == 2
                                ? Colors.orange[800]
                                : Colors.purple.shade600;
                            final label = s.barIndex == 0
                                ? 'Possível'
                                : s.barIndex == 1
                                ? 'Alocado'
                                : s.barIndex == 2
                                ? 'Custeio'
                                : 'Invest.';
                            return LineTooltipItem(
                              '$label: ${_fmtMilhar(s.y)} h',
                              TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                ),
              ),
              // Rótulos nos últimos pontos (sempre visíveis)
              if (spotsPossivel.isNotEmpty &&
                  spotsAlocado.isNotEmpty &&
                  maxYScale > 0)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;
                    if (w < 50 || h < 50) return const SizedBox.shrink();
                    const plotLeft = 40.0;
                    const plotBottom = 20.0;
                    final plotW = w - plotLeft;
                    final plotH = h - plotBottom;
                    if (plotW <= 0 || plotH <= 0) {
                      return const SizedBox.shrink();
                    }

                    final maxX = (xPosition - 1).toDouble();
                    final spotP = spotsPossivel.last;
                    final spotA = spotsAlocado.last;
                    final spotC = spotsCusteio.isNotEmpty
                        ? spotsCusteio.last
                        : null;
                    final spotI = spotsInvestimento.isNotEmpty
                        ? spotsInvestimento.last
                        : null;

                    final xUltimo =
                        plotLeft + (maxX > 0 ? (spotA.x / maxX) * plotW : 0);
                    double topFor(double y) =>
                        plotH - (y / maxYScale) * plotH;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Label Possível
                        Positioned(
                          left: xUltimo - 30,
                          top: topFor(spotP.y) - 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.indigo.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Text(
                              '${_fmtMilhar(spotP.y)} h',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        // Label Alocado
                        Positioned(
                          left: xUltimo + 4,
                          top: topFor(spotA.y) - 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.teal.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Text(
                              '${_fmtMilhar(spotA.y)} h',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        // Label Custeio
                        if (spotC != null)
                          Positioned(
                            left: xUltimo - 30,
                            top: topFor(spotC.y) + 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange[800]!.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${_fmtMilhar(spotC.y)} h',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        // Label Investimento
                        if (spotI != null)
                          Positioned(
                            left: xUltimo + 4,
                            top: topFor(spotI.y) + 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.purple.shade600.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${_fmtMilhar(spotI.y)} h',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          );

    Widget buildLegendChip(Color swatch, String label) {
      final labelWidget = Text(
        label,
        style: TextStyle(
          fontSize: isClaro ? 10.5 : 9,
          fontWeight: isClaro ? FontWeight.w600 : FontWeight.normal,
          color: isClaro ? colors.textPrimary : null,
        ),
        softWrap: isClaro ? true : false,
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: swatch,
              borderRadius: BorderRadius.circular(isClaro ? 2 : 0),
            ),
            margin: EdgeInsets.only(right: isClaro ? 4 : 2),
          ),
          if (isClaro) Flexible(child: labelWidget) else labelWidget,
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      padding: EdgeInsets.all(isMobile ? (isClaro ? 10 : 8) : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: expandPlot ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            'Horas acumuladas no mês',
            style: TextStyle(
              fontSize: isMobile ? 13 : 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),
          if (expandPlot)
            Expanded(child: plotWidget)
          else
            SizedBox(height: plotHeight, child: plotWidget),
          const SizedBox(height: 6),
          if (isClaro)
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  buildLegendChip(Colors.indigo, 'Possível'),
                  buildLegendChip(Colors.teal, 'Alocado'),
                  buildLegendChip(Colors.orange[800]!, 'Custeio'),
                  buildLegendChip(Colors.purple.shade600, 'Investimento'),
                ],
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                buildLegendChip(Colors.indigo, 'Possível'),
                const SizedBox(width: 8),
                buildLegendChip(Colors.teal, 'Alocado'),
                const SizedBox(width: 8),
                buildLegendChip(Colors.orange[800]!, 'Custeio'),
                const SizedBox(width: 8),
                buildLegendChip(Colors.purple.shade600, 'Investimento'),
              ],
            ),
        ],
      ),
    );
  }

  /// Gráfico acumulado mês a mês (mantido como referência; uso atual: _buildGraficoAnoCombinado).
  // ignore: unused_element
  Widget _buildGraficoAcumuladoAno(bool isMobile) {
    final ano = _anoSelecionado;
    final agora = DateTime.now();
    final int maxMes = (agora.year == ano) ? agora.month : 12;
    if (maxMes < 1) {
      return const SizedBox.shrink();
    }

    final horasPossivelPorMes = <int, double>{};
    final horasAlocadoPorMes = <int, double>{};
    for (int m = 1; m <= maxMes; m++) {
      horasPossivelPorMes[m] = 0.0;
      horasAlocadoPorMes[m] = 0.0;
    }
    for (var d in _dadosFiltrados) {
      if (d.ano != ano || d.mes < 1 || d.mes > maxMes) continue;
      horasPossivelPorMes[d.mes] =
          (horasPossivelPorMes[d.mes] ?? 0) + d.metaMensal;
      horasAlocadoPorMes[d.mes] =
          (horasAlocadoPorMes[d.mes] ?? 0) + d.horasApontadas;
    }
    // Incluir na meta quem não alocou nada no mês: para cada mês, somar meta dos que não têm linha
    final todasMatriculas = _dadosFiltrados
        .map((d) => d.matricula)
        .toSet()
        .toList();
    for (int m = 1; m <= maxMes; m++) {
      final matriculasNoMes = _dadosFiltrados
          .where((d) => d.ano == ano && d.mes == m)
          .map((d) => d.matricula)
          .toSet();
      final metaMes = (_diasUteisNoMes(ano, m) * 8.0).clamp(8.0, 250.0);
      for (var mat in todasMatriculas) {
        if (!matriculasNoMes.contains(mat)) {
          horasPossivelPorMes[m] = (horasPossivelPorMes[m] ?? 0) + metaMes;
        }
      }
    }

    double acumP = 0;
    double acumA = 0;
    final spotsPossivel = <FlSpot>[];
    final spotsAlocado = <FlSpot>[];
    for (int m = 1; m <= maxMes; m++) {
      acumP += horasPossivelPorMes[m] ?? 0;
      acumA += horasAlocadoPorMes[m] ?? 0;
      spotsPossivel.add(FlSpot(m.toDouble(), acumP));
      spotsAlocado.add(FlSpot(m.toDouble(), acumA));
    }

    final maxY = [
      ...spotsPossivel.map((e) => e.y),
      ...spotsAlocado.map((e) => e.y),
    ].fold<double>(0, (p, c) => c > p ? c : p);
    final maxYScale = maxY <= 0 ? 1.0 : (maxY * 1.05);
    final intervalY = maxY <= 0 ? 1.0 : (maxY / 4).clamp(1.0, maxY);

    const mesLabels = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.max,
        children: [
          Text(
            'Acumulado no ano',
            style: TextStyle(
              fontSize: isMobile ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                const plotLeft = 32.0;
                const plotBottom = 14.0;
                final plotW = w - plotLeft;
                final plotH = h - plotBottom;
                if (plotW <= 0 || plotH <= 0) {
                  return LineChart(
                    LineChartData(
                      minX: 1,
                      maxX: maxMes.toDouble(),
                      minY: 0,
                      maxY: maxYScale,
                      lineBarsData: [
                        LineChartBarData(
                          spots: spotsPossivel,
                          isCurved: false,
                          color: Colors.indigo,
                          barWidth: 2,
                          dotData: FlDotData(show: true),
                        ),
                        LineChartBarData(
                          spots: spotsAlocado,
                          isCurved: false,
                          color: Colors.teal,
                          barWidth: 2,
                          dotData: FlDotData(show: true),
                        ),
                      ],
                      titlesData: const FlTitlesData(show: false),
                      gridData: FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                    ),
                  );
                }
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    LineChart(
                      LineChartData(
                        minX: 1,
                        maxX: maxMes.toDouble(),
                        minY: 0,
                        maxY: maxYScale,
                        lineBarsData: [
                          LineChartBarData(
                            spots: spotsPossivel,
                            isCurved: false,
                            color: Colors.indigo,
                            barWidth: 2,
                            dotData: FlDotData(show: true),
                          ),
                          LineChartBarData(
                            spots: spotsAlocado,
                            isCurved: false,
                            color: Colors.teal,
                            barWidth: 2,
                            dotData: FlDotData(show: true),
                          ),
                        ],
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              interval: intervalY,
                              getTitlesWidget: (value, meta) => Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: Text(
                                  value.toInt().toString(),
                                  style: const TextStyle(fontSize: 9),
                                ),
                              ),
                            ),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 1,
                              reservedSize: 14,
                              getTitlesWidget: (value, meta) {
                                final m = value.toInt();
                                if (m < 1 || m > maxMes) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    mesLabels[m - 1],
                                    style: const TextStyle(fontSize: 8),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: true,
                          verticalInterval: 1,
                          horizontalInterval: intervalY,
                        ),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipItems: (touchedSpots) => touchedSpots.map((
                              s,
                            ) {
                              final isPossivel = s.barIndex == 0;
                              final idx = (s.x.toInt() - 1).clamp(0, 11);
                              return LineTooltipItem(
                                '${mesLabels[idx]}: ${s.y.toStringAsFixed(0)} h',
                                TextStyle(
                                  color: isPossivel
                                      ? Colors.indigo
                                      : Colors.teal,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                    // Rótulos de valor para cada mês (Possíveis acima do ponto, Alocadas abaixo)
                    ...List.generate(maxMes, (i) {
                      final m = i + 1;
                      if (spotsPossivel.length < m || spotsAlocado.length < m) {
                        return const SizedBox.shrink();
                      }
                      final spotP = spotsPossivel[i];
                      final spotA = spotsAlocado[i];
                      final xNorm = maxMes > 1 ? (m - 1) / (maxMes - 1) : 0.5;
                      final xPixel = plotLeft + xNorm * plotW;
                      final yP = plotH - (spotP.y / maxYScale) * plotH;
                      final yA = plotH - (spotA.y / maxYScale) * plotH;
                      return Stack(
                        clipBehavior: Clip.none,
                        key: ValueKey('ano_$m'),
                        children: [
                          Positioned(
                            left: xPixel - 18,
                            top: yP - 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.indigo.withOpacity(0.95),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 1,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${spotP.y.toStringAsFixed(0)} h',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: xPixel - 18,
                            top: yA + 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.teal.withOpacity(0.95),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 1,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${spotA.y.toStringAsFixed(0)} h',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    color: Colors.indigo,
                    margin: const EdgeInsets.only(right: 2),
                  ),
                  Text(
                    'Possíveis',
                    style: TextStyle(fontSize: isMobile ? 10 : 11),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    color: Colors.teal,
                    margin: const EdgeInsets.only(right: 2),
                  ),
                  Text(
                    'Alocadas',
                    style: TextStyle(fontSize: isMobile ? 10 : 11),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Um único gráfico: linhas = acumulado no ano (Possíveis e Alocadas), barras = mês a mês (Possíveis e Alocadas). Eixo esq. = acumulado, eixo dir. = mês a mês.
  Widget _buildGraficoAnoCombinado(
    bool isMobile, {
    bool expandPlot = true,
    double plotHeight = 230.0,
  }) {
    final ano = _anoSelecionado;
    final agora = _now;
    final int maxMes = (agora.year == ano) ? agora.month : 12;
    if (maxMes < 1) return const SizedBox.shrink();

    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);

    final horasPossivelPorMes = <int, double>{};
    final horasAlocadoPorMes = <int, double>{};
    for (int m = 1; m <= maxMes; m++) {
      horasPossivelPorMes[m] = 0.0;
      horasAlocadoPorMes[m] = 0.0;
    }
    for (var d in _dadosFiltrados) {
      if (d.ano != ano || d.mes < 1 || d.mes > maxMes) continue;
      horasPossivelPorMes[d.mes] =
          (horasPossivelPorMes[d.mes] ?? 0) + d.metaMensal;
      horasAlocadoPorMes[d.mes] =
          (horasAlocadoPorMes[d.mes] ?? 0) + d.horasApontadas;
    }
    final todasMatriculas = _dadosFiltrados
        .map((d) => d.matricula)
        .toSet()
        .toList();
    for (int m = 1; m <= maxMes; m++) {
      final matriculasNoMes = _dadosFiltrados
          .where((d) => d.ano == ano && d.mes == m)
          .map((d) => d.matricula)
          .toSet();
      final metaMes = (_diasUteisNoMes(ano, m) * 8.0).clamp(8.0, 250.0);
      for (var mat in todasMatriculas) {
        if (!matriculasNoMes.contains(mat)) {
          horasPossivelPorMes[m] = (horasPossivelPorMes[m] ?? 0) + metaMes;
        }
      }
    }

    double acumP = 0;
    double acumA = 0;
    final spotsPossivel = <FlSpot>[];
    final spotsAlocado = <FlSpot>[];
    for (int i = 0; i < maxMes; i++) {
      final m = i + 1;
      acumP += horasPossivelPorMes[m] ?? 0;
      acumA += horasAlocadoPorMes[m] ?? 0;
      spotsPossivel.add(FlSpot(i.toDouble(), acumP));
      spotsAlocado.add(FlSpot(i.toDouble(), acumA));
    }

    final maxAccum = [
      ...spotsPossivel.map((e) => e.y),
      ...spotsAlocado.map((e) => e.y),
    ].fold<double>(0, (a, b) => b > a ? b : a);
    final maxMonth = [
      for (int m = 1; m <= maxMes; m++) ...[
        horasPossivelPorMes[m] ?? 0,
        horasAlocadoPorMes[m] ?? 0,
      ],
    ].fold<double>(0, (a, b) => b > a ? b : a);
    final scaleAccum = maxAccum <= 0 ? 1.0 : maxAccum;
    final scaleMonth = maxMonth <= 0 ? 1.0 : maxMonth;

    const mesLabels = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];

    // Eixo X 0-based (0, 1, ... maxMes-1) para alinhar linhas e barras na mesma posição
    final spotsPossivelNorm = spotsPossivel
        .map(
          (s) => FlSpot(
            s.x,
            scaleAccum <= 0 ? 0 : (s.y / scaleAccum).clamp(0.0, 1.0),
          ),
        )
        .toList();
    final spotsAlocadoNorm = spotsAlocado
        .map(
          (s) => FlSpot(
            s.x,
            scaleAccum <= 0 ? 0 : (s.y / scaleAccum).clamp(0.0, 1.0),
          ),
        )
        .toList();
    final lineMaxX = maxMes > 1 ? (maxMes - 1).toDouble() : 1.0;

    final colors = context.tfColors;
    final plotArea = LayoutBuilder(
      builder: (context, constraints) {
        final double axisReserved = isClaro
            ? (38.0 * textScale).clamp(36.0, 62.0)
            : (isMobile ? 32.0 : 40.0);
        final double plotBottom = isClaro
            ? (20.0 * textScale).clamp(20.0, 42.0)
            : 18.0;
        final plotW = constraints.maxWidth - (axisReserved * 2);
        final plotH = constraints.maxHeight - plotBottom;
        final double rodW = isClaro
            ? (((math.max(40.0, plotW) / math.max(1, maxMes)) - 6.0) / 2.6)
                .clamp(4.0, 12.0)
            : (isMobile ? 8.0 : 10.0);
        final bool thinBottomTicks =
            isClaro && maxMes > 6 && (plotW < 280 || textScale >= 1.5);
        final double pillH = isClaro
            ? (18.0 * textScale).clamp(18.0, 34.0)
            : 20.0;

        return Stack(
          clipBehavior: isClaro ? Clip.hardEdge : Clip.none,
          children: [
            BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 1.0,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => Colors.grey[800]!,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final m = group.x.toInt() + 1;
                      final valor = rodIndex == 0
                          ? (horasPossivelPorMes[m] ?? 0)
                          : (horasAlocadoPorMes[m] ?? 0);
                      final label = rodIndex == 0
                          ? 'Possíveis (mês)'
                          : 'Alocadas (mês)';
                      return BarTooltipItem(
                        '$label: ${valor.toStringAsFixed(0)} h',
                        TextStyle(
                          color: Colors.white,
                          fontSize: isMobile ? 9 : 10,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: axisReserved,
                      interval: 0.25,
                      getTitlesWidget: (value, meta) {
                        final real = (value * scaleAccum).round();
                        final label = isClaro && real >= 1000
                            ? '${(real / 1000).toStringAsFixed(1)}k'
                            : real.toString();
                        final textWidget = Text(
                          label,
                          style: TextStyle(
                            fontSize: isMobile ? 8 : 9,
                            color: Colors.indigo[700],
                          ),
                          maxLines: 1,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: isClaro
                              ? Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: textWidget,
                                  ),
                                )
                              : textWidget,
                        );
                      },
                    ),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: axisReserved,
                      interval: 0.25,
                      getTitlesWidget: (value, meta) {
                        final real = (value * scaleMonth).round();
                        final label = isClaro && real >= 1000
                            ? '${(real / 1000).toStringAsFixed(1)}k'
                            : real.toString();
                        final textWidget = Text(
                          label,
                          style: TextStyle(
                            fontSize: isMobile ? 8 : 9,
                            color: Colors.teal[700],
                          ),
                          maxLines: 1,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: isClaro
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: textWidget,
                                  ),
                                )
                              : textWidget,
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: plotBottom,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= maxMes) {
                          return const SizedBox.shrink();
                        }
                        if (thinBottomTicks &&
                            idx % 2 != 0 &&
                            idx != maxMes - 1) {
                          return const SizedBox.shrink();
                        }
                        final tick = Text(
                          mesLabels[idx],
                          style: TextStyle(
                            fontSize: isClaro ? 9 : 8,
                            color: isClaro ? colors.textSecondary : null,
                          ),
                          maxLines: 1,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: isClaro
                              ? FittedBox(fit: BoxFit.scaleDown, child: tick)
                              : tick,
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 0.25,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: isClaro ? colors.borderSubtle : Colors.grey[200]!,
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(maxMes, (i) {
                  final m = i + 1;
                  final yPossivel = scaleMonth <= 0
                      ? 0.0
                      : ((horasPossivelPorMes[m] ?? 0) / scaleMonth)
                            .clamp(0.0, 1.0);
                  final yAlocado = scaleMonth <= 0
                      ? 0.0
                      : ((horasAlocadoPorMes[m] ?? 0) / scaleMonth)
                            .clamp(0.0, 1.0);
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: yPossivel,
                        color: Colors.indigo.withValues(alpha: 0.7),
                        width: rodW,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                      BarChartRodData(
                        toY: yAlocado,
                        color: Colors.teal.withValues(alpha: 0.7),
                        width: rodW,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
            LineChart(
              LineChartData(
                minX: 0,
                maxX: lineMaxX,
                minY: 0,
                maxY: 1.0,
                lineBarsData: [
                  LineChartBarData(
                    spots: spotsPossivelNorm,
                    isCurved: false,
                    color: Colors.indigo,
                    barWidth: 2,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(show: false),
                  ),
                  LineChartBarData(
                    spots: spotsAlocadoNorm,
                    isCurved: false,
                    color: Colors.teal,
                    barWidth: 2,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(show: false),
                  ),
                ],
                titlesData: const FlTitlesData(show: false),
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) => touchedSpots.map((s) {
                      final isPossivel = s.barIndex == 0;
                      final idx = s.x
                          .toInt()
                          .clamp(0, spotsPossivel.length - 1)
                          .clamp(0, 11);
                      final valor = isPossivel
                          ? spotsPossivel[idx].y
                          : spotsAlocado[idx].y;
                      return LineTooltipItem(
                        '${mesLabels[idx]} (acum.): ${valor.toStringAsFixed(0)} h',
                        TextStyle(
                          color: isPossivel ? Colors.indigo : Colors.teal,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            // Rótulos limpos apenas nos pontos finais das linhas acumuladas
            if (plotW > (isClaro ? 90 : 0) &&
                plotH > (isClaro ? pillH * 2 + 10 : 0) &&
                maxMes > 0)
              Builder(
                builder: (context) {
                  final lastIdx = maxMes - 1;
                  final spotP = spotsPossivel[lastIdx];
                  final spotA = spotsAlocado[lastIdx];
                  final maxTop = math.max(4.0, plotH - pillH - 4.0);
                  final yP = (plotH - (spotsPossivelNorm[lastIdx].y * plotH))
                      .clamp(4.0, maxTop);
                  double yA = (plotH - (spotsAlocadoNorm[lastIdx].y * plotH))
                      .clamp(4.0, maxTop);
                  if ((yA - yP).abs() < pillH + 4) {
                    yA = (yP + pillH + 4 <= maxTop)
                        ? yP + pillH + 4
                        : math.max(4.0, yP - pillH - 4);
                  }
                  final rightOffset = isClaro ? axisReserved + 6 : 44.0;
                  return Stack(
                    clipBehavior: isClaro ? Clip.hardEdge : Clip.none,
                    children: [
                      Positioned(
                        right: rightOffset,
                        top: yP,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.indigo.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Meta: ${spotP.y.toStringAsFixed(0)} h',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: rightOffset,
                        top: isClaro
                            ? yA
                            : ((yA - yP).abs() < 20 ? yP + 20 : yA - 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Aloc.: ${spotA.y.toStringAsFixed(0)} h',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      padding: EdgeInsets.all(isMobile ? (isClaro ? 10 : 8) : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: expandPlot ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            'Acumulado no ano + Mês a mês',
            style: TextStyle(
              fontSize: isMobile ? 13 : 14,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 8),
          if (expandPlot)
            Expanded(child: plotArea)
          else
            SizedBox(height: plotHeight, child: plotArea),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Colors.indigo,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      margin: const EdgeInsets.only(right: 4),
                    ),
                    Flexible(
                      child: Text(
                        'Meta (Possível)',
                        style: TextStyle(
                          fontSize: isMobile ? 9.5 : 10.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Colors.teal,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      margin: const EdgeInsets.only(right: 4),
                    ),
                    Flexible(
                      child: Text(
                        'Alocadas',
                        style: TextStyle(
                          fontSize: isMobile ? 9.5 : 10.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Linha = acumulado (esq., h) · Barra = mês (dir., h)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 10,
                    color: colors.textSecondary,
                  ),
                  softWrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Gráfico Hora Extra: horas extras (HHE) divididas em Custeio e Investimento.
  Widget _buildGraficoHoraExtra(
    bool isMobile, {
    bool expandPlot = true,
    double plotHeight = 250.0,
  }) {
    final ano = _anoSelecionado;
    final agora = _now;
    final int maxMes = (agora.year == ano) ? agora.month : 12;
    if (maxMes < 1) return const SizedBox.shrink();

    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);

    final horasExtrasCusteioPorMes = <int, double>{};
    final horasExtrasInvestimentoPorMes = <int, double>{};

    for (int m = 1; m <= maxMes; m++) {
      horasExtrasCusteioPorMes[m] = 0.0;
      horasExtrasInvestimentoPorMes[m] = 0.0;
    }
    for (var d in _dadosFiltrados) {
      if (d.ano != ano || d.mes < 1 || d.mes > maxMes) continue;
      horasExtrasCusteioPorMes[d.mes] =
          (horasExtrasCusteioPorMes[d.mes] ?? 0) + d.horasExtrasCusteio;
      horasExtrasInvestimentoPorMes[d.mes] =
          (horasExtrasInvestimentoPorMes[d.mes] ?? 0) +
          d.horasExtrasInvestimento;
    }

    // Calcular max Y considerando o empilhamento (Custeio + Investimento)
    final maxY = [
      for (int m = 1; m <= maxMes; m++)
        (horasExtrasCusteioPorMes[m] ?? 0) +
            (horasExtrasInvestimentoPorMes[m] ?? 0),
    ].fold<double>(0, (a, b) => b > a ? b : a);
    final maxYScale = maxY <= 0 ? 1.0 : (maxY * 1.1);

    const mesLabels = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];

    final colors = context.tfColors;
    final heCusteioColor = Colors.orange[800]!;
    final heInvestColor = isClaro ? Colors.purple[600]! : Colors.purple[300]!;
    final axisLabelColor = isClaro ? colors.textSecondary : Colors.grey[600]!;

    final chartWidget = LayoutBuilder(
      builder: (context, constraints) {
        final double leftReserved = isClaro
            ? (42.0 * textScale).clamp(42.0, 68.0)
            : 40.0;
        final double bottomReserved = isClaro
            ? (28.0 * textScale).clamp(28.0, 52.0)
            : 30.0;
        final double plotW = math.max(40.0, constraints.maxWidth - leftReserved);
        final double rodW = isClaro
            ? ((plotW / math.max(1, maxMes)) * 0.50).clamp(
                8.0,
                isMobile ? 18.0 : 28.0,
              )
            : (isMobile ? 16.0 : 24.0);
        final bool thinBottomTicks =
            isClaro && maxMes > 6 && (plotW < 340 || textScale >= 1.5);

        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxYScale,
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => Colors.grey[800]!,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final m = group.x.toInt() + 1;
                  final hCust = horasExtrasCusteioPorMes[m] ?? 0;
                  final hInv = horasExtrasInvestimentoPorMes[m] ?? 0;
                  return BarTooltipItem(
                    '${mesLabels[m - 1]}\n',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    children: [
                      TextSpan(
                        text: 'Custeio: ${_fmtMilhar(hCust)} h\n',
                        style: TextStyle(
                          color: heCusteioColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      TextSpan(
                        text: 'Invest.: ${_fmtMilhar(hInv)} h\n',
                        style: TextStyle(
                          color: Colors.purple[300],
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      TextSpan(
                        text: 'Total: ${_fmtMilhar(hCust + hInv)} h',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              show: true,
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index >= 0 && index < maxMes) {
                      if (thinBottomTicks &&
                          index % 2 != 0 &&
                          index != maxMes - 1) {
                        return const SizedBox.shrink();
                      }
                      final tick = Text(
                        mesLabels[index],
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 12,
                          fontWeight: FontWeight.bold,
                          color: axisLabelColor,
                        ),
                        maxLines: 1,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(top: 6.0),
                        child: isClaro
                            ? FittedBox(fit: BoxFit.scaleDown, child: tick)
                            : tick,
                      );
                    }
                    return const SizedBox.shrink();
                  },
                  reservedSize: bottomReserved,
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: leftReserved,
                  getTitlesWidget: (value, meta) {
                    if (value == 0) return const SizedBox.shrink();
                    final labelText = Text(
                      value >= 1000
                          ? '${(value / 1000).toStringAsFixed(1)}k'
                          : value.toStringAsFixed(0),
                      style: TextStyle(
                        color: axisLabelColor,
                        fontSize: 10,
                      ),
                      maxLines: 1,
                    );
                    if (!isClaro) return labelText;
                    return Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: labelText,
                        ),
                      ),
                    );
                  },
                ),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxYScale / 5,
              getDrawingHorizontalLine: (value) => FlLine(
                color: isClaro ? colors.borderSubtle : Colors.grey[300],
                strokeWidth: 1,
                dashArray: [5, 5],
              ),
            ),
            borderData: FlBorderData(show: false),
            barGroups: List.generate(maxMes, (index) {
              final m = index + 1;
              final hCust = horasExtrasCusteioPorMes[m] ?? 0;
              final hInv = horasExtrasInvestimentoPorMes[m] ?? 0;
              return BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: hCust + hInv,
                    rodStackItems: [
                      BarChartRodStackItem(0, hCust, heCusteioColor),
                      BarChartRodStackItem(
                        hCust,
                        hCust + hInv,
                        heInvestColor,
                      ),
                    ],
                    width: rodW,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              );
            }),
          ),
        );
      },
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      padding: EdgeInsets.all(isMobile ? (isClaro ? 10 : 8) : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: expandPlot ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            'Horas Extras (Custeio vs Investimento)',
            style: TextStyle(
              fontSize: isMobile ? 12 : 14,
              fontWeight: isClaro ? FontWeight.w700 : FontWeight.w600,
              color: colors.textPrimary,
            ),
            softWrap: true,
          ),
          const SizedBox(height: 12),
          if (expandPlot)
            Expanded(child: chartWidget)
          else
            SizedBox(height: plotHeight, child: chartWidget),
          const SizedBox(height: 8),
          if (isClaro)
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 6,
                children: [
                  _buildLegendItem(heCusteioColor, 'HE Custeio'),
                  _buildLegendItem(heInvestColor, 'HE Investimento'),
                ],
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem(heCusteioColor, 'HE Custeio'),
                const SizedBox(width: 16),
                _buildLegendItem(heInvestColor, 'HE Investimento'),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    final isClaro = _isHorasClaroTheme(context);
    final colors = _horasResolveColors(context);
    final labelWidget = Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: isClaro ? FontWeight.w600 : FontWeight.normal,
        color: isClaro ? colors.textPrimary : null,
      ),
      softWrap: isClaro ? true : false,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(isClaro ? 2 : 0),
          ),
          margin: EdgeInsets.only(right: isClaro ? 6 : 4),
        ),
        if (isClaro) Flexible(child: labelWidget) else labelWidget,
      ],
    );
  }

  /// Gráfico de barras mês a mês (mantido como referência; uso atual: _buildGraficoAnoCombinado).
  // ignore: unused_element
  Widget _buildGraficoBarrasMesAMes(bool isMobile) {
    final ano = _anoSelecionado;
    final agora = DateTime.now();
    final int maxMes = (agora.year == ano) ? agora.month : 12;
    if (maxMes < 1) return const SizedBox.shrink();

    final horasPossivelPorMes = <int, double>{};
    final horasAlocadoPorMes = <int, double>{};
    for (int m = 1; m <= maxMes; m++) {
      horasPossivelPorMes[m] = 0.0;
      horasAlocadoPorMes[m] = 0.0;
    }
    for (var d in _dadosFiltrados) {
      if (d.ano != ano || d.mes < 1 || d.mes > maxMes) continue;
      horasPossivelPorMes[d.mes] =
          (horasPossivelPorMes[d.mes] ?? 0) + d.metaMensal;
      horasAlocadoPorMes[d.mes] =
          (horasAlocadoPorMes[d.mes] ?? 0) + d.horasApontadas;
    }
    final todasMatriculas = _dadosFiltrados
        .map((d) => d.matricula)
        .toSet()
        .toList();
    for (int m = 1; m <= maxMes; m++) {
      final matriculasNoMes = _dadosFiltrados
          .where((d) => d.ano == ano && d.mes == m)
          .map((d) => d.matricula)
          .toSet();
      final metaMes = (_diasUteisNoMes(ano, m) * 8.0).clamp(8.0, 250.0);
      for (var mat in todasMatriculas) {
        if (!matriculasNoMes.contains(mat)) {
          horasPossivelPorMes[m] = (horasPossivelPorMes[m] ?? 0) + metaMes;
        }
      }
    }

    final maxPossivel = [
      for (int m = 1; m <= maxMes; m++) horasPossivelPorMes[m] ?? 0,
    ].fold<double>(0, (a, b) => b > a ? b : a);
    final maxAlocado = [
      for (int m = 1; m <= maxMes; m++) horasAlocadoPorMes[m] ?? 0,
    ].fold<double>(0, (a, b) => b > a ? b : a);
    final scalePossivel = maxPossivel <= 0 ? 1.0 : maxPossivel;
    final scaleAlocado = maxAlocado <= 0 ? 1.0 : maxAlocado;

    const mesLabels = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Mês a mês (não acumulado)',
            style: TextStyle(
              fontSize: isMobile ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 1.0,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => Colors.grey[800]!,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final m = group.x.toInt() + 1;
                      final valor = rodIndex == 0
                          ? (horasPossivelPorMes[m] ?? 0)
                          : (horasAlocadoPorMes[m] ?? 0);
                      final label = rodIndex == 0 ? 'Possíveis' : 'Alocadas';
                      return BarTooltipItem(
                        '$label: ${valor.toStringAsFixed(0)} h',
                        TextStyle(
                          color: Colors.white,
                          fontSize: isMobile ? 10 : 12,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: isMobile ? 36 : 44,
                      interval: 0.25,
                      getTitlesWidget: (value, meta) {
                        final real = (value * scalePossivel).round();
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            real.toString(),
                            style: TextStyle(
                              fontSize: isMobile ? 9 : 10,
                              color: Colors.indigo[700],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: isMobile ? 36 : 44,
                      interval: 0.25,
                      getTitlesWidget: (value, meta) {
                        final real = (value * scaleAlocado).round();
                        return Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            real.toString(),
                            style: TextStyle(
                              fontSize: isMobile ? 9 : 10,
                              color: Colors.teal[700],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final m = value.toInt();
                        if (m < 0 || m >= maxMes) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            mesLabels[m],
                            style: const TextStyle(fontSize: 9),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 0.25,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: Colors.grey[200]!, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(maxMes, (i) {
                  final m = i + 1;
                  final yPossivel = scalePossivel <= 0
                      ? 0.0
                      : ((horasPossivelPorMes[m] ?? 0) / scalePossivel).clamp(
                          0.0,
                          1.0,
                        );
                  final yAlocado = scaleAlocado <= 0
                      ? 0.0
                      : ((horasAlocadoPorMes[m] ?? 0) / scaleAlocado).clamp(
                          0.0,
                          1.0,
                        );
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: yPossivel,
                        color: Colors.indigo,
                        width: isMobile ? 10 : 14,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                      BarChartRodData(
                        toY: yAlocado,
                        color: Colors.teal,
                        width: isMobile ? 10 : 14,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                    showingTooltipIndicators: [0, 1],
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    color: Colors.indigo,
                    margin: const EdgeInsets.only(right: 2),
                  ),
                  Text(
                    'Possíveis (eixo esq.)',
                    style: TextStyle(fontSize: isMobile ? 9 : 10),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    color: Colors.teal,
                    margin: const EdgeInsets.only(right: 2),
                  ),
                  Text(
                    'Alocadas (eixo dir.)',
                    style: TextStyle(fontSize: isMobile ? 9 : 10),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String label,
    required double width,
    required Widget child,
  }) {
    final isClaro = _isHorasClaroTheme(context);
    final colors = _horasResolveColors(context);
    final column = Column(
      crossAxisAlignment: width == double.infinity
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isClaro ? FontWeight.w600 : FontWeight.w500,
            color: isClaro ? colors.textSecondary : Colors.grey[600],
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
    if (width == double.infinity) return column;
    return SizedBox(width: width, child: column);
  }

  Widget _buildAnoDropdown() {
    final colors = context.tfColors;
    final refYear = _now.year;
    final years = List.generate(5, (i) => refYear - 2 + i);
    if (!years.contains(_anoSelecionado)) {
      years.add(_anoSelecionado);
      years.sort();
    }
    return DropdownButtonFormField<int>(
      initialValue: _anoSelecionado,
      isExpanded: true,
      dropdownColor: colors.surface,
      style: TextStyle(fontSize: 13, color: colors.textPrimary, fontWeight: FontWeight.w500),
      iconEnabledColor: colors.textPrimary,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
        filled: true,
        fillColor: colors.surface,
        isDense: true,
      ),
      items: years.map((ano) {
        return DropdownMenuItem(
          value: ano,
          child: Text(
            ano.toString(),
            style: TextStyle(fontSize: 13, color: colors.textPrimary),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        );
      }).toList(),
      onChanged: (v) {
        if (v != null) {
          setState(() => _anoSelecionado = v);
          _carregarDados();
        }
      },
    );
  }

  Widget _buildEmpregadosDropdown() {
    final colors = context.tfColors;
    final isClaro = _isHorasClaroTheme(context);
    final hasSelection = _filtroEmpregados.isNotEmpty;
    return GestureDetector(
      onTap: _abrirFiltroEmpregados,
      child: Container(
        constraints: BoxConstraints(minHeight: isClaro ? 42 : 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: hasSelection
              ? SapTableStyle.toolbarAccent(context).withValues(alpha: 0.10)
              : colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasSelection
                ? SapTableStyle.toolbarAccent(context)
                : SapTableStyle.enabledBorderColor(context),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.people_outline, size: 17, color: colors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _filtroEmpregados.isEmpty
                    ? 'Todos os Colaboradores'
                    : '${_filtroEmpregados.length} selecionado(s)',
                style: TextStyle(fontSize: 13, color: colors.textPrimary, fontWeight: hasSelection ? FontWeight.w600 : FontWeight.w500),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: colors.textPrimary),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusDropdown() {
    final colors = context.tfColors;
    final isClaro = _isHorasClaroTheme(context);
    final hasSelection = _filtroStatus.isNotEmpty;
    return GestureDetector(
      onTap: _abrirFiltroStatus,
      child: Container(
        constraints: BoxConstraints(minHeight: isClaro ? 42 : 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: hasSelection
              ? SapTableStyle.toolbarAccent(context).withValues(alpha: 0.10)
              : colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasSelection
                ? SapTableStyle.toolbarAccent(context)
                : SapTableStyle.enabledBorderColor(context),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, size: 17, color: colors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _filtroStatus.isEmpty
                    ? 'Todos'
                    : '${_filtroStatus.length} sel.',
                style: TextStyle(fontSize: 13, color: colors.textPrimary, fontWeight: hasSelection ? FontWeight.w600 : FontWeight.w500),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: colors.textPrimary),
          ],
        ),
      ),
    );
  }

  // Widget para Card de Estatística (referência: título uppercase cinza, valor em destaque, ícone em quadrado)
  Widget _buildStatCard({
    required String title,
    required String value,
    String? subtitle,
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    bool compact = false,
  }) {
    final colors = context.tfColors;
    final isClaro = _isHorasClaroTheme(context);
    final padding = compact ? 8.0 : 16.0;
    final valueSize = compact ? 18.0 : 26.0;
    final iconSize = compact ? 16.0 : 22.0;
    final iconPadding = compact ? 6.0 : 10.0;
    final valueText = Text(
      value,
      style: TextStyle(
        fontSize: valueSize,
        fontWeight: FontWeight.bold,
        color: colors.textPrimary,
        fontFeatures: isClaro ? const [FontFeature.tabularFigures()] : null,
      ),
      overflow: TextOverflow.ellipsis,
    );
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: (compact || isClaro) ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            softWrap: isClaro ? true : null,
          ),
          SizedBox(height: compact ? 6 : 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isClaro)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: valueText,
                      )
                    else
                      valueText,
                    if (subtitle != null &&
                        subtitle.trim().isNotEmpty &&
                        !compact) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11, color: colors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (subtitle != null &&
                        subtitle.trim().isNotEmpty &&
                        compact) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 9, color: colors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (isClaro) const SizedBox(width: 8),
              Container(
                padding: EdgeInsets.all(iconPadding),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(compact ? 6 : 10),
                ),
                child: Icon(icon, color: iconColor, size: iconSize),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Card Resumo de Alocação (como a referência nas imagens)
  Widget _buildResumoAlocacaoCard({
    required double metaTotal,
    required double horasAlocadas,
    required double horasInvestimento,
    required double horasCusteio,
    String? scopeLabel,
    bool compact = false,
  }) {
    final padding = compact ? 6.0 : 16.0;
    final headerSize = compact ? 10.0 : 12.0;
    final subSize = compact ? 9.0 : 11.0;
    final valueSize = compact ? 16.0 : 26.0;
    final labelSize = compact ? 9.0 : 12.0;
    final barHeight = compact ? 6.0 : 10.0;

    final total = metaTotal.clamp(0.0, double.infinity);
    final aloc = horasAlocadas.clamp(0.0, double.infinity);
    final gap = (total - aloc).clamp(0.0, double.infinity);
    final pct = total > 0 ? (aloc / total * 100) : 0.0;

    String fmt(num v) => v
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );

    String horaAgora() {
      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }

    String fmt1(num v) => v
        .toStringAsFixed(1)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );

    Widget metric(String title, String value, {Color? color}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: labelSize, color: Colors.grey[600]),
          ),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: valueSize,
                  fontWeight: FontWeight.w700,
                  color: color ?? Colors.black87,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 2),
                child: Text(
                  'h',
                  style: TextStyle(
                    fontSize: labelSize,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'RESUMO DE ALOCAÇÃO',
                        style: TextStyle(
                          fontSize: headerSize,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: Colors.grey[600],
                        ),
                      ),
                      if ((scopeLabel ?? '').isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          scopeLabel!,
                          style: TextStyle(
                            fontSize: headerSize - 1,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Dados atualizados hoje às ${_horaAgoraStr()}',
                    style: TextStyle(
                      fontSize: subSize,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green[100]!),
                ),
                padding: EdgeInsets.all(compact ? 4 : 6),
                child: Icon(
                  Icons.access_time,
                  size: compact ? 16 : 18,
                  color: Colors.green[700],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              metric('Horas Meta', fmt(total)),
              metric('Horas Alocadas', fmt(aloc)),
              metric('Horas Pendentes', fmt(gap), color: Colors.red[700]),
            ],
          ),
          SizedBox(height: compact ? 6 : 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progresso da Meta',
                style: TextStyle(
                  fontSize: labelSize,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${pct.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: labelSize,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 4 : 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: barHeight,
              child: Stack(
                children: [
                  Container(color: Colors.grey[200]),
                  FractionallySizedBox(
                    widthFactor: (total <= 0)
                        ? 0
                        : (aloc / total).clamp(0.0, 1.0),
                    child: Container(color: Colors.green[600]!),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: compact ? 2 : 6),
          // Donut movido para card próprio (sem legendas aqui)
        ],
      ),
    );
  }

  // Card Meta Mensal com donut de horas programadas Custeio x Investimento
  Widget _buildMetaMensalDonutCard({
    required double metaTotal,
    required double progCusteio,
    required double progInvestimento,
    bool compact = false,
  }) {
    final padding = compact ? 8.0 : 16.0;
    final valueSize = compact ? 18.0 : 26.0;
    final donutSize = compact ? 52.0 : 76.0;
    final strokeWidth = compact ? 5.0 : 8.0;
    final legendSize = compact ? 9.0 : 11.0;
    final totalProg = (progCusteio + progInvestimento).clamp(
      0.0,
      double.infinity,
    );
    final percentualInvestProg = totalProg > 0
        ? (progInvestimento / totalProg * 100)
        : 0.0;

    String fmt(num v) => v
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            'META MENSAL',
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: compact ? 6 : 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: donutSize,
                height: donutSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: donutSize,
                      height: donutSize,
                      child: CircularProgressIndicator(
                        value: (percentualInvestProg / 100).clamp(0.0, 1.0),
                        strokeWidth: strokeWidth,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.purple[600]!,
                        ),
                      ),
                    ),
                    Text(
                      '${percentualInvestProg.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: compact ? 11.0 : 16.0,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: compact ? 8 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fmt(metaTotal),
                      style: TextStyle(
                        fontSize: valueSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: compact ? 2 : 4),
                    Text(
                      'Prog.: ${fmt(totalProg)} h',
                      style: TextStyle(
                        fontSize: legendSize,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 10),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.purple[600],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Inv. (${fmt(progInvestimento)} h)',
                style: TextStyle(fontSize: legendSize, color: Colors.grey[800]),
              ),
              const SizedBox(width: 12),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.orange[800],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Cust. (${fmt(progCusteio)} h)',
                  style: TextStyle(
                    fontSize: legendSize,
                    color: Colors.grey[800],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Card INVESTIMENTO: mini donut + legendas (Inv./Cust.)
  Widget _buildInvestimentoDonutCard({
    required double horasInvestimento,
    required double horasCusteio,
    bool compact = false,
  }) {
    final padding = compact ? 8.0 : 14.0;
    final titleSize = compact ? 11.0 : 12.0;
    final labelSize = compact ? 10.0 : 11.0;
    final donutSize = compact ? 36.0 : 44.0;
    final stroke = compact ? 6.0 : 7.0;

    final total = (horasInvestimento + horasCusteio).clamp(
      0.0,
      double.infinity,
    );
    final pctInv = total > 0 ? (horasInvestimento / total) : 0.0;

    String fmt1(num v) => v
        .toStringAsFixed(1)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            'INVESTIMENTO',
            style: TextStyle(
              fontSize: titleSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(
                width: donutSize,
                height: donutSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: pctInv.clamp(0.0, 1.0),
                      strokeWidth: stroke,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Colors.purple.shade700,
                      ),
                      backgroundColor: Colors.grey[200],
                    ),
                    Text(
                      '${(pctInv * 100).round()}%',
                      style: TextStyle(
                        fontSize: compact ? 10 : 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.purple.shade700,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Investimento (${fmt1(horasInvestimento)} h)',
                        style: TextStyle(
                          fontSize: labelSize,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.orange[800],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Custeio (${fmt1(horasCusteio)} h)',
                        style: TextStyle(
                          fontSize: labelSize,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Card combinado: Resumo de Alocação (esq.) + Investimento (dir.)
  Widget _buildResumoInvestCombinadoCard({
    required double metaTotal,
    required double horasAlocadas,
    required double horasInvestimento,
    required double horasCusteio,
    String? scopeLabel,
    bool compact = true,
    bool stacked = false,
    bool wrapInIntrinsicHeight = false,
  }) {
    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);
    final padding = compact ? 10.0 : (isClaro ? 12.0 : 16.0);
    final headerSize = compact ? 10.5 : 12.0;
    final subSize = compact ? 9.5 : 11.0;
    final valueSize = compact ? 19.5 : (isClaro && textScale >= 1.5 ? 20.0 : 26.0);
    final labelSize = compact ? 10.0 : 12.0;
    final barHeight = compact ? 7.0 : 10.0;

    final total = metaTotal.clamp(0.0, double.infinity);
    final aloc = horasAlocadas.clamp(0.0, double.infinity);
    final gap = (total - aloc).clamp(0.0, double.infinity);
    final pct = total > 0 ? (aloc / total * 100) : 0.0;
    final totalIC = (horasInvestimento + horasCusteio).clamp(
      0.0,
      double.infinity,
    );
    final pctInv = totalIC > 0 ? (horasInvestimento / totalIC) : 0.0;

    String fmt0(num v) => v
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    String fmt1(num v) => v
        .toStringAsFixed(1)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );

    final colors = context.tfColors;
    final bool stackClaroMetrics = isClaro && stacked && textScale >= 1.45;
    final Color gapColor = isClaro ? TFPrimitiveColors.red700 : colors.danger;

    Widget metric(String title, String value, {Color? color}) {
      if (stackClaroMetrics) {
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: labelSize,
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              softWrap: true,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: valueSize,
                    fontWeight: FontWeight.w700,
                    color: color ?? colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 3, bottom: 2),
                  child: Text(
                    'h',
                    style: TextStyle(
                      fontSize: labelSize,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      }
      final valueRow = Row(
        mainAxisSize: isClaro ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isClaro)
            Text(
              value,
              style: TextStyle(
                fontSize: valueSize,
                fontWeight: FontWeight.w700,
                color: color ?? colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
            )
          else
            Flexible(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: valueSize,
                  fontWeight: FontWeight.w700,
                  color: color ?? colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 3, bottom: 2),
            child: Text(
              'h',
              style: TextStyle(fontSize: labelSize, color: colors.textSecondary),
            ),
          ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: labelSize, color: colors.textSecondary),
            softWrap: isClaro ? true : false,
            maxLines: isClaro ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          if (isClaro)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: valueRow,
            )
          else
            valueRow,
        ],
      );
    }

    final Widget scopeBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: SapTableStyle.toolbarAccent(context).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: SapTableStyle.toolbarAccent(context).withValues(alpha: 0.30),
        ),
      ),
      child: Text(
        scopeLabel ?? '',
        style: TextStyle(
          fontSize: headerSize,
          color: isClaro
              ? SapTableStyle.toolbarAccent(context)
              : SapTableStyle.linkColor(context),
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final resumoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: (stacked || isClaro) ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (isClaro)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'RESUMO DE ALOCAÇÃO',
                style: TextStyle(
                  fontSize: headerSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: colors.textSecondary,
                ),
                softWrap: true,
              ),
              if ((scopeLabel ?? '').isNotEmpty) scopeBadge,
            ],
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'RESUMO DE ALOCAÇÃO',
                style: TextStyle(
                  fontSize: headerSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: colors.textSecondary,
                ),
              ),
              if ((scopeLabel ?? '').isNotEmpty) ...[
                const SizedBox(width: 8),
                scopeBadge,
              ],
            ],
          ),
        const SizedBox(height: 2),
        Text(
          'Dados atualizados hoje às ${_horaAgoraStr()}',
          style: TextStyle(fontSize: subSize, color: colors.textSecondary),
          softWrap: isClaro ? true : null,
        ),
        SizedBox(height: compact ? 6 : 12),
        if (stackClaroMetrics)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              metric('Horas Meta', fmt0(total)),
              Divider(height: 12, color: colors.borderSubtle),
              metric('Horas Alocadas', fmt0(aloc)),
              Divider(height: 12, color: colors.borderSubtle),
              metric('Pendentes (Gap)', fmt0(gap), color: gapColor),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: metric('Horas Meta', fmt0(total))),
              const SizedBox(width: 6),
              Expanded(child: metric('Horas Alocadas', fmt0(aloc))),
              const SizedBox(width: 6),
              Expanded(
                child: metric(
                  'Pendentes (Gap)',
                  fmt0(gap),
                  color: gapColor,
                ),
              ),
            ],
          ),
        SizedBox(height: compact ? 6 : 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (isClaro)
              Expanded(
                child: Text(
                  'PROGRESSO DA META',
                  style: TextStyle(
                    fontSize: labelSize,
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  softWrap: true,
                ),
              )
            else
              Text(
                'PROGRESSO DA META',
                style: TextStyle(
                  fontSize: labelSize,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (isClaro) const SizedBox(width: 8),
            Text(
              '${pct.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: labelSize,
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 4 : 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: barHeight,
            child: Stack(
              children: [
                Container(color: colors.surfaceSecondary),
                FractionallySizedBox(
                  widthFactor: (total <= 0)
                      ? 0
                      : (aloc / total).clamp(0.0, 1.0),
                  child: Container(color: colors.success),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final bool isDesktopCompact = compact && !stacked;
    final hasBaseIC = totalIC > 0;
    final pctInvInt = hasBaseIC ? (pctInv * 100).round() : 0;
    final pctCusInt = hasBaseIC ? (100 - pctInvInt) : 0;

    final Widget investTopLegend = Row(
      mainAxisSize: isClaro ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: isClaro
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Padding(
          padding: EdgeInsets.only(top: isClaro ? 4 : 0),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.purple.shade600,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            hasBaseIC
                ? 'Investimento: $pctInvInt% (${fmt1(horasInvestimento)} h)'
                : 'Investimento (${fmt1(horasInvestimento)} h)',
            style: TextStyle(
              fontSize: labelSize,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
            softWrap: isClaro ? true : false,
            overflow: isClaro ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final Widget investBottomLegend = Row(
      mainAxisSize: isClaro ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: isClaro
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Padding(
          padding: EdgeInsets.only(top: isClaro ? 4 : 0),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.orange.shade600,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            hasBaseIC
                ? 'Custeio: $pctCusInt% (${fmt1(horasCusteio)} h)'
                : 'Custeio (${fmt1(horasCusteio)} h)',
            style: TextStyle(
              fontSize: labelSize,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
            softWrap: isClaro ? true : false,
            overflow: isClaro ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final Widget desktopDonutRow = Row(
      children: [
        SizedBox(
          width: 62,
          height: 62,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 62,
                height: 62,
                child: CircularProgressIndicator(
                  value: hasBaseIC ? pctInv.clamp(0.0, 1.0) : 0,
                  strokeWidth: 8,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.purple.shade600),
                  backgroundColor: hasBaseIC
                      ? Colors.orange.shade600.withValues(alpha: 0.35)
                      : colors.surfaceSecondary,
                ),
              ),
              if (isClaro)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      hasBaseIC ? '$pctInvInt%' : '—',
                      style: TextStyle(
                        fontSize: hasBaseIC ? 16 : 15,
                        fontWeight: FontWeight.w800,
                        color: hasBaseIC ? colors.textPrimary : colors.textSecondary,
                        height: 1.0,
                      ),
                    ),
                  ),
                )
              else
                Text(
                  hasBaseIC ? '$pctInvInt%' : '—',
                  style: TextStyle(
                    fontSize: hasBaseIC ? 16 : 15,
                    fontWeight: FontWeight.w800,
                    color: hasBaseIC ? colors.textPrimary : colors.textSecondary,
                    height: 1.0,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hasBaseIC ? 'Mix Alocado' : 'Sem base alocada',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
                softWrap: isClaro ? true : null,
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: hasBaseIC
                      ? Row(
                          children: [
                            if (pctInv > 0)
                              Expanded(
                                flex: (pctInv * 1000).round().clamp(1, 1000),
                                child: Container(color: Colors.purple.shade600),
                              ),
                            if (pctInv < 1)
                              Expanded(
                                flex: ((1 - pctInv) * 1000).round().clamp(1, 1000),
                                child: Container(color: Colors.orange.shade600),
                              ),
                          ],
                        )
                      : Container(color: colors.surfaceSecondary),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hasBaseIC ? 'Total: ${fmt1(totalIC)} h' : 'Aguardando apontamentos',
                style: TextStyle(fontSize: 9.5, color: colors.textSecondary),
                softWrap: isClaro ? true : false,
                overflow: isClaro ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    final Widget stackedDonut = SizedBox(
      height: 140,
      child: Center(
        child: SizedBox(
          width: 112,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: CircularProgressIndicator(
                  value: hasBaseIC ? pctInv.clamp(0.0, 1.0) : 0,
                  strokeWidth: 12,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.purple.shade600),
                  backgroundColor: hasBaseIC
                      ? Colors.orange.shade600.withValues(alpha: 0.35)
                      : colors.surfaceSecondary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hasBaseIC ? '$pctInvInt%' : '—',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: hasBaseIC ? colors.textPrimary : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final investColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      mainAxisSize: (stacked || isClaro) ? MainAxisSize.min : MainAxisSize.max,
      children: [
        investTopLegend,
        const SizedBox(height: 6),
        if (!stacked)
          (isClaro ? desktopDonutRow : Expanded(child: desktopDonutRow))
        else
          stackedDonut,
        const SizedBox(height: 6),
        investBottomLegend,
      ],
    );

    final Widget investRight = stacked
        ? SizedBox(width: double.infinity, child: investColumn)
        : (isClaro
              ? Expanded(flex: 4, child: investColumn)
              : SizedBox(
                  width: isDesktopCompact ? 214 : (compact ? 210 : 250),
                  child: investColumn,
                ));

    final Widget desktopRow = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: isClaro ? 6 : 1, child: resumoColumn),
        Padding(
          padding: EdgeInsets.symmetric(
            vertical: compact ? 4 : 6,
            horizontal: 12,
          ),
          child: Container(width: 1, color: colors.borderSubtle),
        ),
        investRight,
      ],
    );

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                resumoColumn,
                const SizedBox(height: 12),
                if (isClaro) Divider(height: 1, color: colors.borderSubtle),
                if (isClaro) const SizedBox(height: 10),
                investRight,
              ],
            )
          : (isClaro && wrapInIntrinsicHeight
                ? IntrinsicHeight(child: desktopRow)
                : desktopRow),
    );
  }

  /// Card velocímetro: % feito até hoje vs % que deveria ter feito (mês selecionado).
  Widget _buildVelocimetroAteHojeCard({
    required double horasAteHoje,
    required double metaAteHoje,
    required double percentualFeitoAteHoje,
    required double percentualDeveriaAteHoje,
    bool compact = false,
  }) {
    final isClaro = _isHorasClaroTheme(context);
    final size = compact ? 52.0 : 80.0;
    final strokeWidth = compact ? 5.0 : 8.0;
    final fontSize = compact ? 11.0 : 16.0;
    final padding = compact ? 8.0 : 16.0;
    final textSize = compact ? 9.0 : 11.0;
    final colors = context.tfColors;
    final gaugeValue = (percentualFeitoAteHoje / 100).clamp(0.0, 1.0);
    final color = percentualFeitoAteHoje >= 100
        ? (isClaro ? TFPrimitiveColors.green700 : Colors.green[600]!)
        : percentualFeitoAteHoje >= 80
        ? (isClaro ? TFPrimitiveColors.amber700 : Colors.orange[600]!)
        : (isClaro ? TFPrimitiveColors.red700 : Colors.red[600]!);
    final gaugeCenter = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${percentualFeitoAteHoje.toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        if (!compact)
          Text(
            'feito',
            style: TextStyle(
              fontSize: 9,
              color: colors.textSecondary,
            ),
          ),
      ],
    );
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: (compact || isClaro) ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            'ATÉ HOJE',
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: compact ? 8 : 16),
          Row(
            mainAxisSize: isClaro ? MainAxisSize.max : MainAxisSize.min,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: size,
                      height: size,
                      child: CircularProgressIndicator(
                        value: gaugeValue,
                        strokeWidth: strokeWidth,
                        backgroundColor: colors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    if (isClaro)
                      Padding(
                        padding: EdgeInsets.all(strokeWidth + 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: gaugeCenter,
                        ),
                      )
                    else
                      gaugeCenter,
                  ],
                ),
              ),
              SizedBox(width: compact ? 8 : 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: isClaro
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: isClaro ? 3 : 0),
                          child: Container(
                            width: compact ? 8 : 12,
                            height: compact ? 8 : 12,
                            decoration: const BoxDecoration(
                              color: Colors.orange,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Feito: ${horasAteHoje.toStringAsFixed(0)} h',
                            style: TextStyle(
                              fontSize: textSize,
                              color: isClaro ? colors.textPrimary : null,
                            ),
                            softWrap: isClaro ? true : false,
                            overflow: isClaro
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 4 : 8),
                    Row(
                      crossAxisAlignment: isClaro
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: isClaro ? 3 : 0),
                          child: Container(
                            width: compact ? 8 : 12,
                            height: compact ? 8 : 12,
                            decoration: BoxDecoration(
                              color: Colors.orange[300],
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Deveria: ${metaAteHoje.toStringAsFixed(0)} h',
                            style: TextStyle(
                              fontSize: textSize,
                              color: isClaro ? colors.textPrimary : null,
                            ),
                            softWrap: isClaro ? true : false,
                            overflow: isClaro
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget para Card de Metas com gráfico circular
  Widget _buildMetasCard({
    required int metasAtingidas,
    required int metasPendentes,
    required double percentual,
    bool compact = false,
  }) {
    final size = compact ? 52.0 : 80.0;
    final strokeWidth = compact ? 5.0 : 8.0;
    final fontSize = compact ? 12.0 : 18.0;
    final padding = compact ? 8.0 : 16.0;
    final textSize = compact ? 9.0 : 11.0;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            'STATUS METAS',
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: compact ? 8 : 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: size,
                      height: size,
                      child: CircularProgressIndicator(
                        value: percentual / 100,
                        strokeWidth: strokeWidth,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          percentual >= 80
                              ? Colors.green[600]!
                              : percentual >= 50
                              ? Colors.orange[600]!
                              : Colors.red[600]!,
                        ),
                      ),
                    ),
                    Text(
                      '${percentual.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: compact ? 8 : 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: compact ? 8 : 12,
                          height: compact ? 8 : 12,
                          decoration: BoxDecoration(
                            color: Colors.green[600],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Atingido ($metasAtingidas)',
                            style: TextStyle(fontSize: textSize),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 4 : 8),
                    Row(
                      children: [
                        Container(
                          width: compact ? 8 : 12,
                          height: compact ? 8 : 12,
                          decoration: BoxDecoration(
                            color: Colors.red[600],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Pendente ($metasPendentes)',
                            style: TextStyle(fontSize: textSize),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Card Custeio x Investimento: quantidade de horas e percentual de Investimento no círculo
  Widget _buildCusteioInvestimentoCard({
    required double horasInvestimento,
    required double horasCusteio,
    required double percentualInvestimento,
    bool compact = false,
  }) {
    final size = compact ? 52.0 : 80.0;
    final strokeWidth = compact ? 5.0 : 8.0;
    final fontSize = compact ? 12.0 : 18.0;
    final padding = compact ? 8.0 : 16.0;
    final textSize = compact ? 9.0 : 11.0;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            'INVESTIMENTO',
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: compact ? 8 : 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: size,
                      height: size,
                      child: CircularProgressIndicator(
                        value: (percentualInvestimento / 100).clamp(0.0, 1.0),
                        strokeWidth: strokeWidth,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.purple[600]!,
                        ),
                      ),
                    ),
                    Text(
                      '${percentualInvestimento.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: compact ? 8 : 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: compact ? 8 : 12,
                          height: compact ? 8 : 12,
                          decoration: BoxDecoration(
                            color: Colors.purple[600],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Inv. (${horasInvestimento.toStringAsFixed(1)} h)',
                            style: TextStyle(fontSize: textSize),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 4 : 8),
                    Row(
                      children: [
                        Container(
                          width: compact ? 8 : 12,
                          height: compact ? 8 : 12,
                          decoration: BoxDecoration(
                            color: Colors.teal[600],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Cust. (${horasCusteio.toStringAsFixed(1)} h)',
                            style: TextStyle(fontSize: textSize),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Diálogo de detalhamento de Ordens (programadas e não programadas) por empregado/mês.
/// Restaura integralmente o fluxo da base 9d5af11 com layout responsivo exclusivo no tema Claro.
class HorasMetasOrdensDialogContent extends StatefulWidget {
  final HorasEmpregadoMes dado;
  final List<OrdemProgramadaEmpregadoMes> ordensProgramadas;
  final Map<String, double> mapHorasPorOrdem;
  final List<String> ordensNaoProgramadas;
  final Map<String, Map<String, String?>> mapDetalhesNaoProgramadas;
  final ValueChanged<String> onTapTarefa;
  final Future<void> Function(Set<String> selecionadas) onAdicionarConfirmacao;
  final Future<void> Function() onAbrirDesignSystem;
  final VoidCallback onFechar;

  const HorasMetasOrdensDialogContent({
    super.key,
    required this.dado,
    required this.ordensProgramadas,
    required this.mapHorasPorOrdem,
    required this.ordensNaoProgramadas,
    required this.mapDetalhesNaoProgramadas,
    required this.onTapTarefa,
    required this.onAdicionarConfirmacao,
    required this.onAbrirDesignSystem,
    required this.onFechar,
  });

  @override
  State<HorasMetasOrdensDialogContent> createState() =>
      _HorasMetasOrdensDialogContentState();
}

class _HorasMetasOrdensDialogContentState
    extends State<HorasMetasOrdensDialogContent> {
  final Set<String> _selecionadas = <String>{};

  Color? _corFundoStatusPorStatus(
    String status,
    double horas, {
    required bool isClaro,
  }) {
    if (status.contains('CONC')) {
      return horas > 0
          ? (isClaro ? TFPrimitiveColors.green50 : Colors.green.shade50)
          : null;
    }
    if (status.contains('PROG')) {
      return isClaro ? TFPrimitiveColors.blue50 : Colors.blue.shade50;
    }
    if (status.contains('ANDA')) {
      return isClaro ? TFPrimitiveColors.amber50 : Colors.orange.shade50;
    }
    return null;
  }

  Widget _tableCell(
    String text, {
    required bool isClaro,
    required TFSemanticColors colors,
    bool isHeader = false,
    bool isHeaderOnNavy = false,
    bool isGreen = false,
    bool isOrange = false,
    Color? backgroundColor,
  }) {
    Color? textColor;
    if (isHeaderOnNavy) {
      textColor = Colors.white;
    } else if (isHeader) {
      textColor = isClaro
          ? (isOrange ? TFPrimitiveColors.amber700 : colors.textPrimary)
          : Colors.grey[800];
    } else if (isGreen) {
      textColor = isClaro ? TFPrimitiveColors.green700 : Colors.green[700];
    } else if (isOrange) {
      textColor = isClaro ? TFPrimitiveColors.amber700 : Colors.orange[800];
    } else if (isClaro) {
      textColor = colors.textPrimary;
    }

    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isClaro ? 8 : 6,
        vertical: isClaro ? 8 : 6,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isHeader
              ? (isClaro ? FontWeight.w700 : FontWeight.w600)
              : FontWeight.normal,
          color: textColor,
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: isHeader ? 1 : 2,
      ),
    );
    if (backgroundColor != null) {
      return Container(color: backgroundColor, child: content);
    }
    return content;
  }

  Widget _tableCellTarefaLink({
    required BuildContext context,
    required String tarefa,
    required String? taskId,
    required bool isClaro,
    required TFSemanticColors colors,
    VoidCallback? onTap,
  }) {
    final isLink = onTap != null && (taskId ?? '').isNotEmpty;
    final linkColor = isClaro
        ? SapTableStyle.linkColor(context)
        : Colors.blue[700]!;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isClaro ? 8 : 6,
        vertical: isClaro ? 8 : 6,
      ),
      child: isLink
          ? InkWell(
              onTap: onTap,
              child: Text(
                tarefa,
                style: TextStyle(
                  fontSize: 12,
                  color: linkColor,
                  fontWeight: isClaro ? FontWeight.w600 : FontWeight.normal,
                  decoration: TextDecoration.underline,
                  decorationColor: linkColor,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            )
          : Text(
              tarefa,
              style: TextStyle(
                fontSize: 12,
                color: isClaro ? colors.textPrimary : null,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
    );
  }

  Widget _buildSectionTables({
    required BuildContext context,
    required bool isClaro,
    required TFSemanticColors colors,
    required bool isMobile,
    required bool isTablet,
    required double dialogWidth,
    required double textScale,
  }) {
    final scale = isClaro ? textScale.clamp(1.0, 2.0) : 1.0;
    final colSel = isClaro
        ? math.max(52.0, (isMobile ? 42.0 : 46.0) * scale)
        : (isMobile ? 36.0 : 40.0);
    final colTipo = isClaro
        ? (isMobile ? 56.0 : 62.0) * scale
        : (isMobile ? 44.0 : 52.0);
    final colOrdem = isClaro
        ? (isMobile ? 96.0 : 112.0) * scale
        : (isMobile ? 82.0 : 100.0);
    final colSala = isClaro
        ? (isMobile ? 56.0 : 62.0) * scale
        : (isMobile ? 44.0 : 52.0);
    final colLocal = isClaro
        ? (isMobile ? 88.0 : 108.0) * scale
        : (isMobile ? 60.0 : 90.0);
    final colTarefa = isClaro
        ? (isMobile ? 124.0 : 156.0) * scale
        : (isMobile ? 100.0 : 140.0);
    final colStatus = isClaro
        ? (isMobile ? 70.0 : 78.0) * scale
        : (isMobile ? 44.0 : 52.0);
    final colHoras = isClaro ? 64.0 * scale : 48.0;
    final colTextoBreve = isClaro
        ? (isMobile ? 180.0 : (isTablet ? 220.0 : 280.0)) * scale
        : (isMobile
            ? (dialogWidth -
                      colTipo -
                      colOrdem -
                      colSala -
                      colLocal -
                      colTarefa -
                      colStatus -
                      colHoras -
                      48)
                  .clamp(100.0, 280.0)
            : (isTablet ? 200.0 : 280.0));

    final periodoLabel = widget.dado.mes > 0
        ? '${_horasNomeMes(widget.dado.mes)}/${widget.dado.ano}'
        : 'Selecionados/${widget.dado.ano}';

    final tableBorderColor = isClaro
        ? SapTableStyle.enabledBorderColor(context)
        : Colors.grey.shade300;
    final scheduledHeaderBg = isClaro
        ? SapTableStyle.headerNavy(context)
        : Colors.grey.shade200;
    final unscheduledHeaderBg = isClaro
        ? TFPrimitiveColors.amber100
        : Colors.orange.shade100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          periodoLabel,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isClaro ? colors.textSecondary : Colors.grey[700],
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Ordens programadas (atribuídas nas tarefas)',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isClaro ? colors.textPrimary : null,
          ),
        ),
        const SizedBox(height: 6),
        if (widget.ordensProgramadas.isEmpty)
          Text(
            'Nenhuma ordem programada.',
            style: TextStyle(
              color: isClaro ? colors.textSecondary : Colors.grey[600],
              fontSize: 12,
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultVerticalAlignment: isClaro
                  ? TableCellVerticalAlignment.middle
                  : TableCellVerticalAlignment.top,
              columnWidths: {
                0: FixedColumnWidth(colSel),
                1: FixedColumnWidth(colTipo),
                2: FixedColumnWidth(colOrdem),
                3: FixedColumnWidth(colSala),
                4: FixedColumnWidth(colTextoBreve > 0 ? colTextoBreve : 180),
                5: FixedColumnWidth(colLocal),
                6: FixedColumnWidth(colTarefa),
                7: FixedColumnWidth(colStatus),
                8: FixedColumnWidth(colHoras),
              },
              border: TableBorder.all(
                color: tableBorderColor,
                width: isClaro ? 0.8 : 0.5,
              ),
              children: [
                TableRow(
                  decoration: BoxDecoration(color: scheduledHeaderBg),
                  children: [
                    _tableCell(
                      'Sel.',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Tipo',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Ordem',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Sala',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Texto breve',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Local',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Tarefa',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Status',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                    _tableCell(
                      'Horas',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isHeaderOnNavy: isClaro,
                    ),
                  ],
                ),
                ...widget.ordensProgramadas.map((dados) {
                  final horas = widget.mapHorasPorOrdem[dados.ordem] ?? 0.0;
                  final status = (dados.taskStatus ?? '').toUpperCase().trim();
                  final statusBg = _corFundoStatusPorStatus(
                    status,
                    horas,
                    isClaro: isClaro,
                  );
                  final concSemAlocacao =
                      status.contains('CONC') && horas == 0;
                  return TableRow(
                    decoration: concSemAlocacao
                        ? BoxDecoration(
                            color: isClaro
                                ? TFPrimitiveColors.red50
                                : Colors.red.shade50,
                          )
                        : null,
                    children: [
                      if (isClaro)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Checkbox(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              value: _selecionadas.contains(dados.ordem),
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    _selecionadas.add(dados.ordem);
                                  } else {
                                    _selecionadas.remove(dados.ordem);
                                  }
                                });
                              },
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          child: Checkbox(
                            value: _selecionadas.contains(dados.ordem),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selecionadas.add(dados.ordem);
                                } else {
                                  _selecionadas.remove(dados.ordem);
                                }
                              });
                            },
                          ),
                        ),
                      _tableCell(
                        dados.tipo ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                      ),
                      _tableCell(
                        dados.ordem,
                        isClaro: isClaro,
                        colors: colors,
                      ),
                      _tableCell(
                        dados.sala ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                      ),
                      _tableCell(
                        dados.textoBreve ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                      ),
                      _tableCell(
                        dados.localDetalhe ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                      ),
                      _tableCellTarefaLink(
                        context: context,
                        tarefa: dados.taskTarefa ?? '-',
                        taskId: dados.taskId,
                        isClaro: isClaro,
                        colors: colors,
                        onTap:
                            dados.taskId != null && dados.taskId!.isNotEmpty
                            ? () => widget.onTapTarefa(dados.taskId!)
                            : null,
                      ),
                      _tableCell(
                        dados.taskStatus ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                        backgroundColor: statusBg,
                      ),
                      _tableCell(
                        horas.toStringAsFixed(1),
                        isClaro: isClaro,
                        colors: colors,
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'Ordens não programadas (apontou mas não estava na tarefa)',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isClaro ? colors.textPrimary : null,
          ),
        ),
        const SizedBox(height: 6),
        if (widget.ordensNaoProgramadas.isEmpty)
          Text(
            'Nenhuma.',
            style: TextStyle(
              color: isClaro ? colors.textSecondary : Colors.grey[600],
              fontSize: 12,
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultVerticalAlignment: isClaro
                  ? TableCellVerticalAlignment.middle
                  : TableCellVerticalAlignment.top,
              columnWidths: {
                0: FixedColumnWidth(colTipo),
                1: FixedColumnWidth(colOrdem),
                2: FixedColumnWidth(colSala),
                3: FixedColumnWidth(colLocal),
                4: FixedColumnWidth(colTextoBreve > 0 ? colTextoBreve : 200),
                5: FixedColumnWidth(colHoras),
              },
              border: TableBorder.all(
                color: tableBorderColor,
                width: isClaro ? 0.8 : 0.5,
              ),
              children: [
                TableRow(
                  decoration: BoxDecoration(color: unscheduledHeaderBg),
                  children: [
                    _tableCell(
                      'Tipo',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                    _tableCell(
                      'Ordem',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                    _tableCell(
                      'Sala',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                    _tableCell(
                      'Local',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                    _tableCell(
                      'Texto breve',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                    _tableCell(
                      'Horas',
                      isClaro: isClaro,
                      colors: colors,
                      isHeader: true,
                      isOrange: isClaro,
                    ),
                  ],
                ),
                ...widget.ordensNaoProgramadas.map((ordem) {
                  final horas = widget.mapHorasPorOrdem[ordem] ?? 0.0;
                  final det = widget.mapDetalhesNaoProgramadas[ordem];
                  return TableRow(
                    children: [
                      _tableCell(
                        det?['tipo'] ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                      _tableCell(
                        ordem,
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                      _tableCell(
                        det?['sala'] ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                      _tableCell(
                        det?['local'] ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                      _tableCell(
                        det?['texto_breve'] ?? '-',
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                      _tableCell(
                        horas.toStringAsFixed(1),
                        isClaro: isClaro,
                        colors: colors,
                        isOrange: true,
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required bool isClaro,
    required TFSemanticColors colors,
    required bool isMobile,
    required bool tightClaro,
  }) {
    return Padding(
      padding: isClaro
          ? EdgeInsets.fromLTRB(
              tightClaro ? 12 : 20,
              tightClaro ? 10 : 16,
              8,
              tightClaro ? 6 : 10,
            )
          : const EdgeInsets.fromLTRB(24, 20, 8, 12),
      child: Row(
        crossAxisAlignment: isClaro
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (isClaro)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.assignment,
                color: SapTableStyle.toolbarAccent(context),
              ),
            )
          else
            const Icon(Icons.assignment, color: Colors.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Ordens — ${widget.dado.nomeEmpregado}',
              style: TextStyle(
                fontSize: isMobile ? 16 : 18,
                fontWeight: isClaro ? FontWeight.w700 : null,
                color: isClaro ? colors.textPrimary : null,
              ),
              softWrap: isClaro ? true : null,
              maxLines: isClaro ? 2 : null,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: isClaro ? 'Fechar' : null,
            icon: Icon(
              Icons.close,
              size: 20,
              color: isClaro ? colors.textSecondary : null,
            ),
            onPressed: widget.onFechar,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter({
    required BuildContext context,
    required bool isClaro,
    required TFSemanticColors colors,
    required bool tightClaro,
  }) {
    if (!isClaro) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ElevatedButton.icon(
              onPressed: () => widget.onAdicionarConfirmacao(_selecionadas),
              icon: const Icon(Icons.playlist_add),
              label: const Text('Adicionar Confirmação'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: widget.onAbrirDesignSystem,
              icon: const Icon(Icons.style, size: 18),
              label: const Text('Design System'),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: widget.onFechar,
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
    }

    final accent = SapTableStyle.toolbarAccent(context);
    final confirmarBtn = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(
          horizontal: tightClaro ? 10 : 14,
          vertical: tightClaro ? 8 : 10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onPressed: () => widget.onAdicionarConfirmacao(_selecionadas),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.playlist_add, size: 18),
          SizedBox(width: 6),
          Flexible(
            child: Text(
              'Adicionar Confirmação',
              softWrap: true,
            ),
          ),
        ],
      ),
    );

    final dsBtn = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: SapTableStyle.linkColor(context),
        padding: EdgeInsets.symmetric(
          horizontal: tightClaro ? 8 : 12,
          vertical: tightClaro ? 6 : 8,
        ),
      ),
      onPressed: widget.onAbrirDesignSystem,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.style, size: 18),
          SizedBox(width: 6),
          Flexible(
            child: Text(
              'Design System',
              softWrap: true,
            ),
          ),
        ],
      ),
    );

    final fecharBtn = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: colors.textSecondary,
        padding: EdgeInsets.symmetric(
          horizontal: tightClaro ? 10 : 14,
          vertical: tightClaro ? 6 : 8,
        ),
      ),
      onPressed: widget.onFechar,
      child: const Text('Fechar'),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tightClaro ? 12 : 20,
        8,
        tightClaro ? 12 : 20,
        tightClaro ? 10 : 14,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [confirmarBtn, dsBtn, fecharBtn],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _horasResolveColors(context);
    final isClaro = _isHorasClaroTheme(context);
    final textScale = _horasTextScale(context);
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final tightClaro =
        isClaro && (screenWidth < 400 || screenHeight < 680 || textScale >= 1.6);

    final insetPadding = isClaro
        ? EdgeInsets.symmetric(
            horizontal: tightClaro ? 8 : (isMobile ? 12 : 24),
            vertical: tightClaro ? 8 : (isMobile ? 16 : 32),
          )
        : EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 24,
            vertical: isMobile ? 24 : 48,
          );

    final availableWidth = math.max(
      240.0,
      screenWidth - insetPadding.horizontal,
    );
    final availableHeight = math.max(
      240.0,
      screenHeight - insetPadding.vertical,
    );

    final dialogWidth = isClaro
        ? (isMobile
            ? availableWidth
            : isTablet
            ? math.min(availableWidth, screenWidth * 0.92)
            : math.min(availableWidth, (screenWidth * 0.85).clamp(800.0, 1400.0)))
        : (isMobile
            ? (screenWidth * 0.96).clamp(320.0, screenWidth)
            : isTablet
            ? (screenWidth * 0.92).clamp(500.0, screenWidth)
            : (screenWidth * 0.85).clamp(800.0, 1400.0));

    final maxContentHeight = isClaro
        ? math.min(
            availableHeight,
            tightClaro
                ? availableHeight
                : (screenHeight * 0.82).clamp(360.0, 820.0),
          )
        : (screenHeight * 0.75).clamp(400.0, 800.0);

    final useUnifiedScroll =
        isClaro && (maxContentHeight < 460 || (screenWidth < 360 && textScale >= 1.8));

    final tablesContent = _buildSectionTables(
      context: context,
      isClaro: isClaro,
      colors: colors,
      isMobile: isMobile,
      isTablet: isTablet,
      dialogWidth: dialogWidth,
      textScale: textScale,
    );

    return Dialog(
      backgroundColor: isClaro
          ? colors.surfaceElevated
          : Theme.of(context).colorScheme.surface,
      surfaceTintColor: isClaro ? Colors.transparent : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isClaro
            ? BorderSide(color: colors.borderDefault)
            : BorderSide.none,
      ),
      insetPadding: insetPadding,
      child: SizedBox(
        width: dialogWidth,
        height: maxContentHeight,
        child: useUnifiedScroll
            ? SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(
                      context: context,
                      isClaro: isClaro,
                      colors: colors,
                      isMobile: isMobile,
                      tightClaro: tightClaro,
                    ),
                    Divider(height: 1, color: colors.borderSubtle),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        tightClaro ? 12 : 20,
                        12,
                        tightClaro ? 12 : 20,
                        12,
                      ),
                      child: tablesContent,
                    ),
                    Divider(height: 1, color: colors.borderSubtle),
                    _buildFooter(
                      context: context,
                      isClaro: isClaro,
                      colors: colors,
                      tightClaro: tightClaro,
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(
                    context: context,
                    isClaro: isClaro,
                    colors: colors,
                    isMobile: isMobile,
                    tightClaro: tightClaro,
                  ),
                  if (isClaro) Divider(height: 1, color: colors.borderSubtle),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isClaro ? (tightClaro ? 12 : 20) : 24,
                        isClaro ? 12 : 0,
                        isClaro ? (tightClaro ? 12 : 20) : 24,
                        16,
                      ),
                      child: tablesContent,
                    ),
                  ),
                  if (isClaro) Divider(height: 1, color: colors.borderSubtle),
                  _buildFooter(
                    context: context,
                    isClaro: isClaro,
                    colors: colors,
                    tightClaro: tightClaro,
                  ),
                ],
              ),
      ),
    );
  }
}
