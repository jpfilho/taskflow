import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../design_system/taskflow_design_system.dart';
import '../models/ordem.dart';
import '../services/theme_service.dart';
import '../utils/responsive.dart';

/// Visão global das programações de Ordens mês a mês (`Jan`–`Dez`),
/// utilizando exclusivamente datas de início e fim (da tarefa vinculada
/// quando programada, ou `inicioBase`/`fimBase` da ordem), sem usar tolerância.
class OrdemVisaoMensalView extends StatefulWidget {
  final List<Ordem> ordens;
  final Map<String, List<Map<String, dynamic>>> ordensProgramadasInfo;
  final void Function(Ordem ordem)? onOrdemTap;
  final void Function(Ordem ordem)? onCriarTarefa;
  final void Function(Ordem ordem)? onVincularTarefa;
  final void Function(String taskId)? onVisualizarTarefa;
  final void Function(String taskId)? onEditarTarefa;
  final bool canEdit;
  final Set<String> selectedOrdemIds;
  final void Function(String ordemId, bool selected)? onToggleOrdemSelection;
  final void Function(List<String> ordemIds, bool selected)? onToggleAllSelection;

  const OrdemVisaoMensalView({
    super.key,
    required this.ordens,
    this.ordensProgramadasInfo = const {},
    this.onOrdemTap,
    this.onCriarTarefa,
    this.onVincularTarefa,
    this.onVisualizarTarefa,
    this.onEditarTarefa,
    this.canEdit = true,
    this.selectedOrdemIds = const {},
    this.onToggleOrdemSelection,
    this.onToggleAllSelection,
  });

  @override
  State<OrdemVisaoMensalView> createState() => _OrdemVisaoMensalViewState();
}

class _OrdemVisaoMensalViewState extends State<OrdemVisaoMensalView> {
  static const List<String> _mesesCurtos = [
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

  static final DateFormat _fmtDiaMes = DateFormat('dd/MM');
  static final DateFormat _fmtDiaMesAno = DateFormat('dd/MM/yy');

  late int _anoSelecionado;
  int? _mesFiltrado; // 1..12 ou null para todo o ano
  bool _apenasExcedeTolerancia = false;
  _ColunaOrdenacaoMensal _sortColumn = _ColunaOrdenacaoMensal.periodo;
  bool _sortAscending = true;
  final ScrollController _horizontalCtrl = ScrollController();
  final ScrollController _verticalCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _anoSelecionado = _resolverAnoInicial();
  }

  @override
  void dispose() {
    _horizontalCtrl.dispose();
    _verticalCtrl.dispose();
    super.dispose();
  }

  void _alterarAno(int delta) {
    setState(() {
      _anoSelecionado += delta;
      _mesFiltrado = null;
    });
    if (_verticalCtrl.hasClients && _verticalCtrl.offset > 0) {
      _verticalCtrl.jumpTo(0);
    }
  }

  bool _precisaScrollVerticalUnificado({
    required double availableWidth,
    required double availableHeight,
    required double textScale,
    required bool isMobile,
  }) {
    if (isMobile) {
      final larguraFactor = availableWidth < 360 ? 1.18 : 1.0;
      final alturaMinimaFixa = 440.0 * textScale * larguraFactor;
      return availableHeight < alturaMinimaFixa;
    }
    final alturaMinimaDesktop = 460.0 * textScale;
    return availableHeight < alturaMinimaDesktop;
  }

  int _resolverAnoInicial() {
    final nowYear = DateTime.now().year;
    final anos = <int, int>{};
    for (final o in widget.ordens) {
      final p = _resolverPeriodo(o);
      if (p != null) {
        anos[p.inicio.year] = (anos[p.inicio.year] ?? 0) + 1;
      }
    }
    if (anos.containsKey(nowYear)) return nowYear;
    if (anos.isEmpty) return nowYear;
    return anos.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  _OrdemPeriodo? _resolverPeriodo(Ordem ordem) {
    final vinculos = widget.ordensProgramadasInfo[ordem.id];
    DateTime? minIni;
    DateTime? maxFim;
    bool temTarefa = false;
    final tarefasVinculadas = <String>[];
    final tarefaIds = <String>[];

    if (vinculos != null && vinculos.isNotEmpty) {
      for (final v in vinculos) {
        final tarefa = v['tarefa'] as Map<String, dynamic>?;
        if (tarefa == null) continue;
        final tid = tarefa['id']?.toString() ?? '';
        if (tid.isNotEmpty && !tarefaIds.contains(tid)) {
          tarefaIds.add(tid);
        }
        final titulo = tarefa['tarefa']?.toString().trim() ?? '';
        if (titulo.isNotEmpty) {
          tarefasVinculadas.add(titulo);
        }
        final ini = _parseDate(tarefa['data_inicio']);
        final fim = _parseDate(tarefa['data_fim']) ?? ini;
        if (ini != null) {
          temTarefa = true;
          if (minIni == null || ini.isBefore(minIni)) minIni = ini;
          if (fim != null && (maxFim == null || fim.isAfter(maxFim))) {
            maxFim = fim;
          }
        }
      }
    }

    if (minIni != null) {
      return _OrdemPeriodo(
        inicio: minIni,
        fim: maxFim ?? minIni,
        programadaEmTarefa: temTarefa,
        tarefasVinculadas: tarefasVinculadas,
        tarefaIds: tarefaIds,
      );
    }

    if (ordem.inicioBase != null) {
      final ini = ordem.inicioBase!.toLocal();
      final fim = (ordem.fimBase ?? ordem.inicioBase!).toLocal();
      return _OrdemPeriodo(
        inicio: ini,
        fim: fim.isBefore(ini) ? ini : fim,
        programadaEmTarefa: tarefasVinculadas.isNotEmpty,
        tarefasVinculadas: tarefasVinculadas,
        tarefaIds: tarefaIds,
      );
    }

    return null;
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toLocal();
    }
    return null;
  }

  bool _interceptaMes(_OrdemPeriodo p, int ano, int mes) {
    final inicioMes = DateTime(ano, mes, 1);
    final fimMes = DateTime(ano, mes + 1, 0, 23, 59, 59);
    return !p.fim.isBefore(inicioMes) && !p.inicio.isAfter(fimMes);
  }

  void _alternarOrdenacao(_ColunaOrdenacaoMensal col) {
    setState(() {
      if (_sortColumn == col) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = col;
        _sortAscending = true;
      }
    });
  }

  void _ordenarItens(List<_OrdemComPeriodo> itens) {
    itens.sort((a, b) {
      int cmp = 0;
      switch (_sortColumn) {
        case _ColunaOrdenacaoMensal.ordem:
          cmp = a.ordem.ordem
              .toLowerCase()
              .compareTo(b.ordem.ordem.toLowerCase());
          break;
        case _ColunaOrdenacaoMensal.local:
          final la = (a.ordem.local ?? a.ordem.localInstalacao ?? '').trim();
          final lb = (b.ordem.local ?? b.ordem.localInstalacao ?? '').trim();
          if (la.isEmpty && lb.isEmpty) {
            cmp = 0;
          } else if (la.isEmpty) {
            return 1; // vazios sempre no fim
          } else if (lb.isEmpty) {
            return -1;
          } else {
            cmp = la.toLowerCase().compareTo(lb.toLowerCase());
          }
          break;
        case _ColunaOrdenacaoMensal.sala:
          final sa = (a.ordem.sala ?? '').trim();
          final sb = (b.ordem.sala ?? '').trim();
          if (sa.isEmpty && sb.isEmpty) {
            cmp = 0;
          } else if (sa.isEmpty) {
            return 1; // vazios sempre no fim
          } else if (sb.isEmpty) {
            return -1;
          } else {
            cmp = sa.toLowerCase().compareTo(sb.toLowerCase());
          }
          break;
        case _ColunaOrdenacaoMensal.status:
          final sa = a.periodo.programadaEmTarefa ? 0 : 1;
          final sb = b.periodo.programadaEmTarefa ? 0 : 1;
          cmp = sa.compareTo(sb);
          break;
        case _ColunaOrdenacaoMensal.periodo:
          cmp = a.periodo.inicio.compareTo(b.periodo.inicio);
          if (cmp == 0) {
            cmp = a.periodo.fim.compareTo(b.periodo.fim);
          }
          break;
        case _ColunaOrdenacaoMensal.tolerancia:
          final ta = a.ordem.tolerancia;
          final tb = b.ordem.tolerancia;
          if (ta == null && tb == null) {
            cmp = 0;
          } else if (ta == null) {
            return 1; // sem tolerância sempre no fim
          } else if (tb == null) {
            return -1;
          } else {
            cmp = ta.compareTo(tb);
          }
          break;
      }
      if (cmp == 0) {
        cmp = a.periodo.inicio.compareTo(b.periodo.inicio);
      }
      return _sortAscending ? cmp : -cmp;
    });
  }

  /// Retorna quantos dias o período (tarefa programada ou início/fim base)
  /// ultrapassa a data de tolerância da ordem, ou 0 se não ultrapassar / concluída.
  int _diasExcedendoTolerancia(Ordem o, _OrdemPeriodo p) {
    if (_isConcluida(o) || o.tolerancia == null) return 0;
    final tol =
        DateTime(o.tolerancia!.year, o.tolerancia!.month, o.tolerancia!.day);
    final fim = DateTime(p.fim.year, p.fim.month, p.fim.day);
    if (!fim.isAfter(tol)) return 0;
    return fim.difference(tol).inDays;
  }

  bool _isConcluida(Ordem o) {
    final st = (o.statusSistema ?? '').toUpperCase();
    return st.contains('ENCE') || st.contains('ENTE');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final isMobile = Responsive.isMobile(context);
    final isClaro = ThemeService.getCurrentTheme() == AppTheme.light;

    final itensComPeriodo = <_OrdemComPeriodo>[];
    int semData = 0;

    for (final o in widget.ordens) {
      final p = _resolverPeriodo(o);
      if (p == null) {
        semData++;
        continue;
      }
      final noAno = !p.fim.isBefore(DateTime(_anoSelecionado, 1, 1)) &&
          !p.inicio.isAfter(DateTime(_anoSelecionado, 12, 31, 23, 59, 59));
      if (!noAno) continue;
      itensComPeriodo.add(_OrdemComPeriodo(ordem: o, periodo: p));
    }

    _ordenarItens(itensComPeriodo);

    // Contadores mensais (Jan..Dez)
    final totalPorMes = List<int>.filled(12, 0);
    final progPorMes = List<int>.filled(12, 0);
    int totalExcedeTolerancia = 0;
    for (final item in itensComPeriodo) {
      if (_diasExcedendoTolerancia(item.ordem, item.periodo) > 0) {
        totalExcedeTolerancia++;
      }
      for (int m = 1; m <= 12; m++) {
        if (_interceptaMes(item.periodo, _anoSelecionado, m)) {
          totalPorMes[m - 1]++;
          if (item.periodo.programadaEmTarefa) {
            progPorMes[m - 1]++;
          }
        }
      }
    }

    final itensNoPeriodo = _mesFiltrado == null
        ? itensComPeriodo
        : itensComPeriodo
            .where((i) => _interceptaMes(i.periodo, _anoSelecionado, _mesFiltrado!))
            .toList();
    final itensVisiveis = _apenasExcedeTolerancia
        ? itensNoPeriodo
            .where((i) => _diasExcedendoTolerancia(i.ordem, i.periodo) > 0)
            .toList()
        : itensNoPeriodo;
    final vazioPorTolerancia =
        _apenasExcedeTolerancia && itensNoPeriodo.isNotEmpty && itensVisiveis.isEmpty;
    final mes = _mesFiltrado;
    final periodo = mes == null ? '$_anoSelecionado' : '${_mesesCurtos[mes - 1]}/$_anoSelecionado';
    final acoesVazio = <Widget>[
      if (vazioPorTolerancia)
        OutlinedButton(
          onPressed: () => setState(() => _apenasExcedeTolerancia = false),
          child: const Text('Limpar filtro de tolerância'),
        ),
      if (mes != null)
        OutlinedButton(
          onPressed: () => setState(() => _mesFiltrado = null),
          child: const Text('Mostrar ano inteiro'),
        ),
    ];

    final emptyState = TFEmptyState(
      icon: Icons.calendar_view_month_outlined,
      title: vazioPorTolerancia
          ? 'Nenhuma ordem acima da tolerância em $periodo'
          : mes != null
              ? 'Nenhuma ordem em $periodo'
              : 'Nenhuma ordem com início/fim em $periodo',
      description: vazioPorTolerancia
          ? '${itensNoPeriodo.length} ${itensNoPeriodo.length == 1 ? 'ordem' : 'ordens'} no período.'
          : semData > 0
              ? '$semData ordem(ns) sem data de início e fim definida não aparecem na linha do tempo.'
              : 'Altere o ano ou os filtros acima para visualizar outras programações.',
      action: acoesVazio.isEmpty
          ? null
          : Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: acoesVazio),
    );

    if (!isClaro) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(
            colors,
            typo,
            totalAno: itensComPeriodo.length,
            semData: semData,
            totalExcedeTolerancia: totalExcedeTolerancia,
            itensVisiveis: itensVisiveis,
            isClaro: false,
          ),
          _buildResumoMensal(
            colors,
            typo,
            totalPorMes,
            progPorMes,
            isClaro: false,
          ),
          const Divider(height: 1),
          Expanded(
            child: itensVisiveis.isEmpty
                ? Center(child: emptyState)
                : isMobile
                    ? _buildMobileList(
                        colors,
                        typo,
                        itensVisiveis,
                        isClaro: false,
                      )
                    : _buildDesktopMatrix(
                        colors,
                        typo,
                        itensVisiveis,
                        isClaro: false,
                      ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = (MediaQuery.textScalerOf(context).scale(14.0) / 14.0)
            .clamp(1.0, 3.0)
            .toDouble();
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final availableHeight = constraints.maxHeight;
        final horizontalPadding = availableWidth < 360 ? 10.0 : 16.0;
        final usarScrollUnificado = availableHeight.isFinite &&
            _precisaScrollVerticalUnificado(
              availableWidth: availableWidth,
              availableHeight: availableHeight,
              textScale: textScale,
              isMobile: isMobile,
            );

        if (!usarScrollUnificado) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopBar(
                colors,
                typo,
                totalAno: itensComPeriodo.length,
                semData: semData,
                totalExcedeTolerancia: totalExcedeTolerancia,
                itensVisiveis: itensVisiveis,
                isClaro: true,
                horizontalPadding: horizontalPadding,
              ),
              _buildResumoMensal(
                colors,
                typo,
                totalPorMes,
                progPorMes,
                isClaro: true,
                horizontalPadding: horizontalPadding,
              ),
              const Divider(height: 1),
              Expanded(
                child: itensVisiveis.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: emptyState,
                        ),
                      )
                    : isMobile
                        ? _buildMobileList(
                            colors,
                            typo,
                            itensVisiveis,
                            isClaro: true,
                          )
                        : _buildDesktopMatrix(
                            colors,
                            typo,
                            itensVisiveis,
                            isClaro: true,
                          ),
              ),
            ],
          );
        }

        final fixarCabecalhoAno = availableHeight >= 260;
        final yearHeader = _buildCompactYearHeader(
          colors,
          typo,
          horizontalPadding: horizontalPadding,
        );
        final scrollArea = CustomScrollView(
          key: const ValueKey('ordem_mensal_compact_scroll'),
          controller: _verticalCtrl,
          cacheExtent: 800,
          slivers: [
            if (!fixarCabecalhoAno) SliverToBoxAdapter(child: yearHeader),
            SliverToBoxAdapter(
              child: _buildCompactTopBarDetails(
                colors,
                typo,
                totalAno: itensComPeriodo.length,
                semData: semData,
                totalExcedeTolerancia: totalExcedeTolerancia,
                itensVisiveis: itensVisiveis,
                horizontalPadding: horizontalPadding,
              ),
            ),
            SliverToBoxAdapter(
              child: _buildResumoMensal(
                colors,
                typo,
                totalPorMes,
                progPorMes,
                isClaro: true,
                horizontalPadding: horizontalPadding,
              ),
            ),
            const SliverToBoxAdapter(child: Divider(height: 1)),
            if (itensVisiveis.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(child: emptyState),
                ),
              )
            else if (isMobile)
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverList.separated(
                  itemCount: itensVisiveis.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) => _buildMobileOrdemCard(
                    colors,
                    typo,
                    itensVisiveis[idx],
                    isClaro: true,
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: SizedBox(
                  height: (availableHeight * 0.72).clamp(280.0, 560.0),
                  child: _buildDesktopMatrix(
                    colors,
                    typo,
                    itensVisiveis,
                    isClaro: true,
                  ),
                ),
              ),
          ],
        );

        if (fixarCabecalhoAno) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              yearHeader,
              const Divider(height: 1),
              Expanded(child: scrollArea),
            ],
          );
        }
        return scrollArea;
      },
    );
  }

  Ordem? _resolverPrimeiraSelecionada(List<_OrdemComPeriodo> itensVisiveis) {
    if (widget.selectedOrdemIds.isEmpty) return null;
    if (itensVisiveis.isNotEmpty) {
      return itensVisiveis
          .firstWhere(
            (e) => widget.selectedOrdemIds.contains(e.ordem.id),
            orElse: () => itensVisiveis.first,
          )
          .ordem;
    }
    if (widget.ordens.isNotEmpty) {
      return widget.ordens.firstWhere(
        (o) => widget.selectedOrdemIds.contains(o.id),
        orElse: () => widget.ordens.first,
      );
    }
    return null;
  }

  Widget _buildYearNavButton({required bool next}) {
    return IconButton(
      tooltip: next ? 'Próximo ano' : 'Ano anterior',
      icon: Icon(next ? Icons.chevron_right : Icons.chevron_left),
      onPressed: () => _alterarAno(next ? 1 : -1),
    );
  }

  Widget? _buildMonthChip({required bool isClaro}) {
    if (_mesFiltrado == null) return null;
    return InputChip(
      label: Text(
        'Mês: ${_mesesCurtos[_mesFiltrado! - 1]}',
        softWrap: isClaro ? true : null,
        maxLines: isClaro ? 2 : null,
      ),
      deleteButtonTooltipMessage: isClaro ? 'Remover' : null,
      onDeleted: () => setState(() => _mesFiltrado = null),
    );
  }

  Widget _buildIndicatorsWrap(
    TFSemanticColors colors,
    TFTypography typo, {
    required int totalAno,
    required int semData,
    required int totalExcedeTolerancia,
    required bool isClaro,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _LegendaCor(
          color: colors.primary,
          label: 'Programada (tarefa)',
          flexibleLabel: isClaro,
        ),
        _LegendaCor(
          color: colors.warning,
          label: 'Planejada (início/fim base)',
          flexibleLabel: isClaro,
        ),
        _LegendaCor(
          color: colors.success,
          label: 'Concluída',
          flexibleLabel: isClaro,
        ),
        if (isClaro)
          _WrapSafeBadge(
            label: '$totalAno em $_anoSelecionado',
            severity: TFStatusSeverity.info,
            compact: true,
          )
        else
          TFStatusBadge(
            label: '$totalAno em $_anoSelecionado',
            severity: TFStatusSeverity.info,
            compact: true,
          ),
        if (semData > 0)
          isClaro
              ? _WrapSafeBadge(
                  label: '$semData sem início/fim',
                  severity: TFStatusSeverity.neutral,
                  compact: true,
                )
              : TFStatusBadge(
                  label: '$semData sem início/fim',
                  severity: TFStatusSeverity.neutral,
                  compact: true,
                ),
        if (totalExcedeTolerancia > 0 || _apenasExcedeTolerancia)
          Tooltip(
            message:
                'Filtrar ordens com tarefa programada ou período maior que a tolerância',
            child: FilterChip(
              selected: _apenasExcedeTolerancia,
              avatar: Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: _apenasExcedeTolerancia ? Colors.white : colors.danger,
              ),
              label: Text(
                '$totalExcedeTolerancia acima da tolerância',
                softWrap: isClaro ? true : null,
                maxLines: isClaro ? 2 : null,
                style: typo.labelSmall.copyWith(
                  color: _apenasExcedeTolerancia ? Colors.white : colors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
              backgroundColor: colors.danger.withValues(alpha: 0.1),
              selectedColor: colors.danger,
              checkmarkColor: Colors.white,
              showCheckmark: false,
              side: BorderSide(
                color: colors.danger.withValues(alpha: 0.4),
              ),
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(
                () => _apenasExcedeTolerancia = v,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSelectionActionBanner(
    TFSemanticColors colors,
    TFTypography typo,
    Ordem primeiraSelecionada,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.check_circle, size: 16, color: colors.primary),
          Text(
            '${widget.selectedOrdemIds.length} ordem${widget.selectedOrdemIds.length > 1 ? 's' : ''} selecionada${widget.selectedOrdemIds.length > 1 ? 's' : ''}',
            style: typo.labelMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.primary,
            ),
          ),
          if (widget.onCriarTarefa != null)
            FilledButton.icon(
              onPressed: () => widget.onCriarTarefa!(primeiraSelecionada),
              icon: const Icon(Icons.add_task_outlined, size: 16),
              label: const Text('Criar Tarefa'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (widget.onVincularTarefa != null)
            OutlinedButton.icon(
              onPressed: () => widget.onVincularTarefa!(primeiraSelecionada),
              icon: const Icon(Icons.link, size: 16),
              label: const Text('Vincular a Tarefa'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (widget.onToggleAllSelection != null)
            TextButton.icon(
              onPressed: () => widget.onToggleAllSelection!(
                widget.selectedOrdemIds.toList(),
                false,
              ),
              icon: const Icon(Icons.close, size: 16),
              label: const Text('Limpar'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompactYearHeader(
    TFSemanticColors colors,
    TFTypography typo, {
    required double horizontalPadding,
  }) {
    return Container(
      color: colors.surface,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6),
      child: Row(
        children: [
          _buildYearNavButton(next: false),
          Expanded(
            child: Text(
              'Programação Global — $_anoSelecionado',
              textAlign: TextAlign.center,
              style: typo.cardTitle.copyWith(color: colors.textPrimary),
            ),
          ),
          _buildYearNavButton(next: true),
        ],
      ),
    );
  }

  Widget _buildCompactTopBarDetails(
    TFSemanticColors colors,
    TFTypography typo, {
    required int totalAno,
    required int semData,
    required int totalExcedeTolerancia,
    required List<_OrdemComPeriodo> itensVisiveis,
    required double horizontalPadding,
  }) {
    final primeiraSelecionada = _resolverPrimeiraSelecionada(itensVisiveis);
    final monthChip = _buildMonthChip(isClaro: true);

    return Container(
      color: colors.surface,
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        8,
        horizontalPadding,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (monthChip != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [monthChip],
            ),
            const SizedBox(height: 8),
          ],
          _buildIndicatorsWrap(
            colors,
            typo,
            totalAno: totalAno,
            semData: semData,
            totalExcedeTolerancia: totalExcedeTolerancia,
            isClaro: true,
          ),
          if (widget.selectedOrdemIds.isNotEmpty &&
              widget.canEdit &&
              primeiraSelecionada != null) ...[
            const SizedBox(height: 8),
            _buildSelectionActionBanner(colors, typo, primeiraSelecionada),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar(
    TFSemanticColors colors,
    TFTypography typo, {
    required int totalAno,
    required int semData,
    required int totalExcedeTolerancia,
    required List<_OrdemComPeriodo> itensVisiveis,
    required bool isClaro,
    double horizontalPadding = 16.0,
  }) {
    final primeiraSelecionada = _resolverPrimeiraSelecionada(itensVisiveis);
    final prevYearBtn = _buildYearNavButton(next: false);
    final nextYearBtn = _buildYearNavButton(next: true);
    final titleText = Text(
      'Programação Global — $_anoSelecionado',
      textAlign: isClaro ? TextAlign.center : null,
      style: typo.cardTitle.copyWith(color: colors.textPrimary),
    );
    final monthChip = _buildMonthChip(isClaro: isClaro);

    return Container(
      color: colors.surface,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (isClaro)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        prevYearBtn,
                        Flexible(child: titleText),
                        nextYearBtn,
                      ],
                    ),
                    if (monthChip != null) monthChip,
                  ],
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    prevYearBtn,
                    titleText,
                    nextYearBtn,
                    if (monthChip != null) ...[
                      const SizedBox(width: 8),
                      monthChip,
                    ],
                  ],
                ),
              _buildIndicatorsWrap(
                colors,
                typo,
                totalAno: totalAno,
                semData: semData,
                totalExcedeTolerancia: totalExcedeTolerancia,
                isClaro: isClaro,
              ),
            ],
          ),
          if (widget.selectedOrdemIds.isNotEmpty &&
              widget.canEdit &&
              primeiraSelecionada != null) ...[
            const SizedBox(height: 8),
            _buildSelectionActionBanner(colors, typo, primeiraSelecionada),
          ],
        ],
      ),
    );
  }

  Color _corMapaCalor(TFSemanticColors colors, double ratio, int total) {
    if (total <= 0) return colors.surface;
    if (ratio <= 0.35) {
      return colors.info;
    } else if (ratio <= 0.70) {
      return colors.warning;
    } else {
      return colors.danger;
    }
  }

  Widget _buildResumoMensal(
    TFSemanticColors colors,
    TFTypography typo,
    List<int> totalPorMes,
    List<int> progPorMes, {
    required bool isClaro,
    double horizontalPadding = 16.0,
  }) {
    final maxTotal = totalPorMes.fold<int>(0, (m, v) => v > m ? v : m);
    final somaMensal = totalPorMes.fold<int>(0, (s, v) => s + v);
    final mesesAtivos = totalPorMes.where((v) => v > 0).length;
    final picoIdx = maxTotal > 0 ? totalPorMes.indexOf(maxTotal) : -1;

    Widget buildMesCard(int idx, {double? fixedWidth}) {
      final mes = idx + 1;
      final total = totalPorMes[idx];
      final prog = progPorMes[idx];
      final selecionado = _mesFiltrado == mes;
      final ratio = maxTotal > 0 ? (total / maxTotal).clamp(0.0, 1.0) : 0.0;
      final heatColor = _corMapaCalor(colors, ratio, total);
      final bgColor = selecionado
          ? colors.primary.withValues(alpha: 0.14)
          : (total > 0
              ? heatColor.withValues(alpha: 0.08 + ratio * 0.16)
              : colors.surface);
      final borderColor = selecionado
          ? colors.primary
          : (total > 0
              ? heatColor.withValues(alpha: 0.35 + ratio * 0.35)
              : colors.borderSubtle);

      final esmaecido = _mesFiltrado != null && !selecionado;
      final card = AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: esmaecido ? 0.38 : 1.0,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() {
            _mesFiltrado = selecionado ? null : mes;
          }),
          child: Tooltip(
            message:
                '${_mesesCurtos[idx]}: $total ordem(ns) ($prog programada(s))'
                '${somaMensal > 0 ? '\nParticipação: ${(total * 100 / somaMensal).toStringAsFixed(0)}% dos lançamentos mensais' : ''}',
            child: Container(
              width: fixedWidth,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: borderColor,
                  width: selecionado ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (isClaro)
                        Flexible(
                          child: Text(
                            _mesesCurtos[idx],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: typo.labelMedium.copyWith(
                              color: selecionado
                                  ? colors.primary
                                  : (total > 0
                                      ? heatColor
                                      : colors.textSecondary),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        Text(
                          _mesesCurtos[idx],
                          style: typo.labelMedium.copyWith(
                            color: selecionado
                                ? colors.primary
                                : (total > 0
                                    ? heatColor
                                    : colors.textSecondary),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (total > 0) ...[
                        if (isClaro) const SizedBox(width: 4),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: heatColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$total',
                    style: typo.cardTitle.copyWith(
                      color: total > 0 ? colors.textPrimary : colors.textSecondary,
                    ),
                  ),
                  Text(
                    '$prog prog.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typo.labelSmall.copyWith(
                      color: prog > 0 ? colors.primary : colors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Container(
                      height: 4,
                      width: double.infinity,
                      color: colors.borderSubtle.withValues(alpha: 0.45),
                      child: total > 0
                          ? FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: ratio.clamp(0.08, 1.0),
                              child: Container(color: heatColor),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (fixedWidth != null) return card;
      return Expanded(child: card);
    }

    final heatIcon = Icon(
      Icons.local_fire_department_outlined,
      size: 15,
      color: colors.textSecondary,
    );
    final heatTitle = Text(
      'Mapa de Calor Mensal',
      style: typo.labelSmall.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.textSecondary,
      ),
    );
    final heatSummary = Text(
      '• $mesesAtivos/12 meses ativos'
      '${picoIdx >= 0 ? ' • Pico: ${_mesesCurtos[picoIdx]} ($maxTotal)' : ''}',
      style: typo.labelSmall.copyWith(
        color: colors.textSecondary,
      ),
    );
    final legendaBaixa = _LegendaCor(
      color: colors.info,
      label: 'Baixa',
      flexibleLabel: isClaro,
    );
    final legendaMedia = _LegendaCor(
      color: colors.warning,
      label: 'Média',
      flexibleLabel: isClaro,
    );
    final legendaAlta = _LegendaCor(
      color: colors.danger,
      label: 'Alta concentração',
      flexibleLabel: isClaro,
    );

    return Container(
      color: colors.surfaceSecondary.withValues(alpha: 0.45),
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (isClaro)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          heatIcon,
                          const SizedBox(width: 4),
                          Flexible(child: heatTitle),
                        ],
                      ),
                      heatSummary,
                    ],
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      heatIcon,
                      const SizedBox(width: 4),
                      heatTitle,
                      const SizedBox(width: 8),
                      heatSummary,
                    ],
                  ),
                if (isClaro)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      legendaBaixa,
                      legendaMedia,
                      legendaAlta,
                    ],
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      legendaBaixa,
                      const SizedBox(width: 8),
                      legendaMedia,
                      const SizedBox(width: 8),
                      legendaAlta,
                    ],
                  ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Row(
                  children: [
                    for (int idx = 0; idx < 12; idx++) ...[
                      buildMesCard(idx),
                      if (idx < 11) const SizedBox(width: 8),
                    ],
                  ],
                );
              }
              double mobileCardWidth = 92.0;
              if (isClaro) {
                final textScale =
                    (MediaQuery.textScalerOf(context).scale(14) / 14)
                        .clamp(1.0, 2.0)
                        .toDouble();
                mobileCardWidth =
                    textScale > 1.0 ? (96.0 * textScale).ceilToDouble() : 92.0;
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int idx = 0; idx < 12; idx++) ...[
                      buildMesCard(idx, fixedWidth: mobileCardWidth),
                      if (idx < 11) const SizedBox(width: 8),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopMatrix(
    TFSemanticColors colors,
    TFTypography typo,
    List<_OrdemComPeriodo> itens, {
    required bool isClaro,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasSelection = widget.onToggleOrdemSelection != null;
        const colCheckWidth = 44.0;
        const colOrdemWidth = 230.0;
        const colLocalWidth = 105.0;
        const colSalaWidth = 90.0;
        const colStatusWidth = 120.0;
        const colPeriodoWidth = 120.0;
        const colToleranciaWidth = 95.0;
        const colAcoesWidth = 105.0;
        final leftWidth = (hasSelection ? colCheckWidth : 0.0) +
            colOrdemWidth +
            colLocalWidth +
            colSalaWidth +
            colStatusWidth +
            colPeriodoWidth +
            colToleranciaWidth +
            colAcoesWidth;
        final allVisibleSelected = itens.isNotEmpty &&
            itens.every((e) => widget.selectedOrdemIds.contains(e.ordem.id));
        final mesesAreaWidth =
            (constraints.maxWidth - leftWidth).clamp(540.0, 2400.0);
        final colWidth = mesesAreaWidth / 12;
        final textScale = (MediaQuery.textScalerOf(context).scale(14.0) / 14.0)
            .clamp(1.0, 2.0)
            .toDouble();
        final headerHeight = isClaro && textScale > 1.1
            ? (38.0 * textScale).ceilToDouble()
            : 38.0;
        final rowHeight = isClaro && textScale > 1.1
            ? (68.0 * textScale).ceilToDouble()
            : 68.0;
        final now = DateTime.now();
        final hoje = DateTime(now.year, now.month, now.day);

        Widget buildHeaderCell(
          String title,
          double width, {
          Alignment alignment = Alignment.centerLeft,
          bool borderLeft = true,
          _ColunaOrdenacaoMensal? sortKey,
        }) {
          final isSorted = sortKey != null && _sortColumn == sortKey;
          final content = Container(
            width: width,
            height: headerHeight,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: alignment,
            decoration: BoxDecoration(
              color: isSorted ? colors.primary.withValues(alpha: 0.08) : null,
              border: borderLeft
                  ? Border(
                      left: BorderSide(color: colors.borderSubtle),
                    )
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typo.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isSorted ? colors.primary : colors.textPrimary,
                    ),
                  ),
                ),
                if (sortKey != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    isSorted
                        ? (_sortAscending
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded)
                        : Icons.unfold_more_rounded,
                    size: 14,
                    color: isSorted
                        ? colors.primary
                        : colors.textSecondary.withValues(alpha: 0.5),
                  ),
                ],
              ],
            ),
          );
          if (sortKey == null) return content;
          return Tooltip(
            message: 'Ordenar por $title',
            child: InkWell(
              onTap: () => _alternarOrdenacao(sortKey),
              child: content,
            ),
          );
        }

        return Scrollbar(
          controller: _horizontalCtrl,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _horizontalCtrl,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: leftWidth + colWidth * 12,
              child: Column(
                children: [
                  // Cabeçalho da matriz
                  Container(
                    height: headerHeight,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      border: Border(
                        bottom: BorderSide(color: colors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (hasSelection)
                          Container(
                            width: colCheckWidth,
                            alignment: Alignment.center,
                            child: Checkbox(
                              value: allVisibleSelected,
                              onChanged: (value) {
                                widget.onToggleAllSelection?.call(
                                  itens.map((e) => e.ordem.id).toList(),
                                  value == true,
                                );
                              },
                            ),
                          ),
                        buildHeaderCell(
                          'Ordem / Descrição',
                          colOrdemWidth,
                          borderLeft: hasSelection,
                          sortKey: _ColunaOrdenacaoMensal.ordem,
                        ),
                        buildHeaderCell(
                          'Local',
                          colLocalWidth,
                          alignment: Alignment.center,
                          sortKey: _ColunaOrdenacaoMensal.local,
                        ),
                        buildHeaderCell(
                          'Sala',
                          colSalaWidth,
                          alignment: Alignment.center,
                          sortKey: _ColunaOrdenacaoMensal.sala,
                        ),
                        buildHeaderCell(
                          'Status',
                          colStatusWidth,
                          alignment: Alignment.center,
                          sortKey: _ColunaOrdenacaoMensal.status,
                        ),
                        buildHeaderCell(
                          'Período',
                          colPeriodoWidth,
                          alignment: Alignment.center,
                          sortKey: _ColunaOrdenacaoMensal.periodo,
                        ),
                        buildHeaderCell(
                          'Tolerância',
                          colToleranciaWidth,
                          alignment: Alignment.center,
                          sortKey: _ColunaOrdenacaoMensal.tolerancia,
                        ),
                        buildHeaderCell('Ações', colAcoesWidth,
                            alignment: Alignment.center),
                        for (int idx = 0; idx < 12; idx++)
                          Container(
                            width: colWidth,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _mesFiltrado == idx + 1
                                  ? colors.primary.withValues(alpha: 0.1)
                                  : null,
                              border: Border(
                                left: BorderSide(color: colors.borderSubtle),
                              ),
                            ),
                            child: Text(
                              _mesesCurtos[idx],
                              style: typo.labelMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: _mesFiltrado == idx + 1
                                    ? colors.primary
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Linhas virtualizadas
                  Expanded(
                    child: ListView.builder(
                      itemCount: itens.length,
                      itemBuilder: (ctx, index) {
                        final item = itens[index];
                        final o = item.ordem;
                        final p = item.periodo;
                        final concluida = _isConcluida(o);
                        final barColor = concluida
                            ? colors.success
                            : (p.programadaEmTarefa
                                ? colors.primary
                                : colors.warning);
                        final periodoLabel = p.inicio.year == p.fim.year
                            ? '${_fmtDiaMes.format(p.inicio)} a ${_fmtDiaMes.format(p.fim)}'
                            : '${_fmtDiaMesAno.format(p.inicio)} a ${_fmtDiaMesAno.format(p.fim)}';
                        final localLabel = (o.local != null && o.local!.isNotEmpty)
                            ? o.local!
                            : (o.localInstalacao != null &&
                                    o.localInstalacao!.isNotEmpty
                                ? o.localInstalacao!
                                : '-');
                        final tolerancia = o.tolerancia;
                        final toleranciaDate = tolerancia != null
                            ? DateTime(tolerancia.year, tolerancia.month,
                                tolerancia.day)
                            : null;
                        final toleranciaVencida = !concluida &&
                            toleranciaDate != null &&
                            toleranciaDate.isBefore(hoje);
                        final toleranciaProxima = !concluida &&
                            toleranciaDate != null &&
                            !toleranciaVencida &&
                            toleranciaDate.difference(hoje).inDays <= 7;
                        final diasExcedidos = _diasExcedendoTolerancia(o, p);
                        final excedeTolerancia = diasExcedidos > 0;
                        final alertaToleranciaMsg = excedeTolerancia
                            ? '${p.programadaEmTarefa ? 'Tarefa programada' : 'Período base'} ultrapassa a tolerância em +$diasExcedidos dia${diasExcedidos > 1 ? 's' : ''}'
                            : null;

                        final isSelected =
                            widget.selectedOrdemIds.contains(o.id);

                        return InkWell(
                          onTap: widget.onOrdemTap != null
                              ? () => widget.onOrdemTap!(o)
                              : null,
                          child: Container(
                            height: rowHeight,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colors.primary.withValues(alpha: 0.08)
                                  : (index.isEven
                                      ? colors.surface
                                      : colors.surfaceSecondary
                                          .withValues(alpha: 0.25)),
                              border: Border(
                                bottom: BorderSide(
                                  color: colors.borderSubtle.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (hasSelection)
                                  Container(
                                    width: colCheckWidth,
                                    height: rowHeight,
                                    alignment: Alignment.center,
                                    child: Checkbox(
                                      value: isSelected,
                                      onChanged: (value) {
                                        widget.onToggleOrdemSelection?.call(
                                          o.id,
                                          value == true,
                                        );
                                      },
                                    ),
                                  ),
                                // Coluna: Ordem / Descrição / Atividade
                                Container(
                                  width: colOrdemWidth,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: hasSelection
                                      ? BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: colors.borderSubtle
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                        )
                                      : null,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        o.ordem,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: typo.labelMedium.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        o.textoBreve ?? '-',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: typo.bodySmall.copyWith(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      if (p.tarefasVinculadas.isNotEmpty)
                                        Text(
                                          'Atividade: ${p.tarefasVinculadas.join(', ')}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: typo.labelSmall.copyWith(
                                            color: colors.primary,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                // Coluna: Local
                                Container(
                                  width: colLocalWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: Tooltip(
                                    message: [
                                      if (o.local != null &&
                                          o.local!.isNotEmpty)
                                        'Local: ${o.local}',
                                      if (o.localInstalacao != null &&
                                          o.localInstalacao!.isNotEmpty)
                                        'Instalação: ${o.localInstalacao}',
                                      if (o.sala != null && o.sala!.isNotEmpty)
                                        'Sala: ${o.sala}',
                                    ].join('\n'),
                                    child: (o.local != null &&
                                            o.local!.isNotEmpty)
                                        ? (isClaro
                                            ? _WrapSafeBadge(
                                                label: o.local!,
                                                severity:
                                                    TFStatusSeverity.neutral,
                                                compact: true,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            : TFStatusBadge(
                                                label: o.local!,
                                                severity:
                                                    TFStatusSeverity.neutral,
                                                compact: true,
                                              ))
                                        : Text(
                                            localLabel,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: typo.labelSmall.copyWith(
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                  ),
                                ),
                                // Coluna: Sala
                                Container(
                                  width: colSalaWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    (o.sala != null && o.sala!.isNotEmpty)
                                        ? o.sala!
                                        : '-',
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: typo.labelSmall.copyWith(
                                      color: (o.sala != null &&
                                              o.sala!.isNotEmpty)
                                          ? colors.textPrimary
                                          : colors.textSecondary,
                                    ),
                                  ),
                                ),
                                // Coluna: Status
                                Container(
                                  width: colStatusWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: isClaro
                                      ? _WrapSafeBadge(
                                          label: p.programadaEmTarefa
                                              ? 'Programada'
                                              : 'Não programada',
                                          severity: p.programadaEmTarefa
                                              ? TFStatusSeverity.success
                                              : TFStatusSeverity.warning,
                                          icon: p.programadaEmTarefa
                                              ? Icons.event_available_outlined
                                              : Icons.schedule_outlined,
                                          compact: true,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        )
                                      : TFStatusBadge(
                                          label: p.programadaEmTarefa
                                              ? 'Programada'
                                              : 'Não programada',
                                          severity: p.programadaEmTarefa
                                              ? TFStatusSeverity.success
                                              : TFStatusSeverity.warning,
                                          icon: p.programadaEmTarefa
                                              ? Icons.event_available_outlined
                                              : Icons.schedule_outlined,
                                          compact: true,
                                        ),
                                ),
                                // Coluna: Período
                                Container(
                                  width: colPeriodoWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    periodoLabel,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: typo.labelSmall.copyWith(
                                      color: excedeTolerancia
                                          ? colors.danger
                                          : colors.textSecondary,
                                      fontWeight: excedeTolerancia
                                          ? FontWeight.w700
                                          : FontWeight.normal,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                // Coluna: Tolerância
                                Container(
                                  width: colToleranciaWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: tolerancia != null
                                      ? Tooltip(
                                          message: alertaToleranciaMsg ??
                                              'Tolerância: ${_fmtDiaMesAno.format(tolerancia)}',
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 3,
                                            ),
                                            decoration: (excedeTolerancia ||
                                                    toleranciaVencida ||
                                                    toleranciaProxima)
                                                ? BoxDecoration(
                                                    color: ((excedeTolerancia ||
                                                                toleranciaVencida)
                                                            ? colors.danger
                                                            : colors.warning)
                                                        .withValues(alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(4),
                                                    border: excedeTolerancia
                                                        ? Border.all(
                                                            color: colors.danger
                                                                .withValues(
                                                                    alpha: 0.4),
                                                          )
                                                        : null,
                                                  )
                                                : null,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (excedeTolerancia) ...[
                                                  Icon(
                                                    Icons.warning_amber_rounded,
                                                    size: 13,
                                                    color: colors.danger,
                                                  ),
                                                  const SizedBox(width: 3),
                                                ],
                                                Flexible(
                                                  child: Text(
                                                    _fmtDiaMesAno
                                                        .format(tolerancia),
                                                    textAlign: TextAlign.center,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: typo.labelSmall
                                                        .copyWith(
                                                      color: (excedeTolerancia ||
                                                              toleranciaVencida)
                                                          ? colors.danger
                                                          : (toleranciaProxima
                                                              ? colors.warning
                                                              : colors
                                                                  .textPrimary),
                                                      fontWeight:
                                                          (excedeTolerancia ||
                                                                  toleranciaVencida ||
                                                                  toleranciaProxima)
                                                              ? FontWeight.w700
                                                              : FontWeight.w500,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : Text(
                                          '-',
                                          style: typo.labelSmall.copyWith(
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                ),
                                // Coluna: Ações
                                Container(
                                  width: colAcoesWidth,
                                  height: rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: colors.borderSubtle
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (p.tarefaIds.isNotEmpty &&
                                          widget.onVisualizarTarefa != null)
                                        IconButton(
                                          tooltip: 'Visualizar tarefa',
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          iconSize: 18,
                                          color: colors.success,
                                          icon: const Icon(
                                              Icons.visibility_outlined),
                                          onPressed: () =>
                                              widget.onVisualizarTarefa!(
                                                  p.tarefaIds.first),
                                        ),
                                      if (p.tarefaIds.isNotEmpty &&
                                          widget.canEdit &&
                                          widget.onEditarTarefa != null)
                                        IconButton(
                                          tooltip: 'Editar tarefa',
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          iconSize: 18,
                                          color: colors.primary,
                                          icon: const Icon(Icons.edit_outlined),
                                          onPressed: () =>
                                              widget.onEditarTarefa!(
                                                  p.tarefaIds.first),
                                        ),
                                      if (widget.canEdit &&
                                          widget.onCriarTarefa != null)
                                        IconButton(
                                          tooltip: 'Criar tarefa',
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          iconSize: 18,
                                          color: colors.primary,
                                          icon: const Icon(
                                              Icons.add_task_outlined),
                                          onPressed: () =>
                                              widget.onCriarTarefa!(o),
                                        ),
                                      if (widget.canEdit &&
                                          widget.onVincularTarefa != null)
                                        IconButton(
                                          tooltip:
                                              'Vincular a tarefa existente',
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          iconSize: 18,
                                          color: colors.info,
                                          icon: const Icon(Icons.link),
                                          onPressed: () =>
                                              widget.onVincularTarefa!(o),
                                        ),
                                    ],
                                  ),
                                ),
                                for (int m = 1; m <= 12; m++)
                                  Container(
                                    width: colWidth,
                                    height: rowHeight,
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: colors.borderSubtle
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                    ),
                                    child: _interceptaMes(p, _anoSelecionado, m)
                                        ? Center(
                                            child: Tooltip(
                                              message:
                                                  '${o.ordem} • $periodoLabel${tolerancia != null ? '\nTolerância: ${_fmtDiaMesAno.format(tolerancia)}' : ''}${alertaToleranciaMsg != null ? '\n⚠️ $alertaToleranciaMsg' : ''}\n${p.programadaEmTarefa ? 'Programada em tarefa' : 'Planejada (Início/Fim base)'}',
                                              child: Container(
                                                height: 20,
                                                margin: const EdgeInsets.symmetric(
                                                  horizontal: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: barColor.withValues(
                                                    alpha: 0.85,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileList(
    TFSemanticColors colors,
    TFTypography typo,
    List<_OrdemComPeriodo> itens, {
    required bool isClaro,
  }) {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: itens.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, idx) => _buildMobileOrdemCard(
        colors,
        typo,
        itens[idx],
        isClaro: isClaro,
      ),
    );
  }

  Widget _buildMobileOrdemCard(
    TFSemanticColors colors,
    TFTypography typo,
    _OrdemComPeriodo item, {
    required bool isClaro,
  }) {
        final o = item.ordem;
        final p = item.periodo;
        final concluida = _isConcluida(o);
        final mesesAtivos = <String>[
          for (int m = 1; m <= 12; m++)
            if (_interceptaMes(p, _anoSelecionado, m)) _mesesCurtos[m - 1],
        ];
        final periodoLabel =
            '${_fmtDiaMesAno.format(p.inicio)} a ${_fmtDiaMesAno.format(p.fim)}';

        final isSelected = widget.selectedOrdemIds.contains(o.id);
        final diasExcedidos = _diasExcedendoTolerancia(o, p);
        final hasLocal = o.local != null && o.local!.isNotEmpty;
        final selectionCheckbox = widget.onToggleOrdemSelection != null
            ? SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: isSelected,
                  visualDensity: VisualDensity.compact,
                  onChanged: (value) => widget.onToggleOrdemSelection!(
                    o.id,
                    value == true,
                  ),
                ),
              )
            : null;
        final ordemText = Text(
          o.ordem,
          style: typo.labelMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.primary,
          ),
        );
        final statusBadge = TFStatusBadge(
          label: concluida
              ? 'Concluída'
              : (p.programadaEmTarefa ? 'Programada' : 'Base'),
          severity: concluida
              ? TFStatusSeverity.success
              : (p.programadaEmTarefa
                  ? TFStatusSeverity.info
                  : TFStatusSeverity.warning),
          compact: true,
        );
        final toleranciaAlertLabel =
            '${p.programadaEmTarefa ? 'Tarefa' : 'Período'} +${diasExcedidos}d após tolerância';

        return TFCard(
          onTap: widget.onOrdemTap != null ? () => widget.onOrdemTap!(o) : null,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isClaro) ...[
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selectionCheckbox != null) ...[
                            selectionCheckbox,
                            const SizedBox(width: 8),
                          ],
                          Flexible(child: ordemText),
                        ],
                      ),
                      statusBadge,
                    ],
                  ),
                ),
                if (hasLocal) ...[
                  const SizedBox(height: 6),
                  _WrapSafeBadge(
                    label: o.local!,
                    severity: TFStatusSeverity.neutral,
                    icon: Icons.location_on_outlined,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  o.textoBreve ?? '-',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: typo.bodySmall.copyWith(color: colors.textPrimary),
                ),
              ] else ...[
                Row(
                  children: [
                    if (selectionCheckbox != null) ...[
                      selectionCheckbox,
                      const SizedBox(width: 8),
                    ],
                    ordemText,
                    const SizedBox(width: 8),
                    if (hasLocal)
                      TFStatusBadge(
                        label: o.local!,
                        severity: TFStatusSeverity.neutral,
                        compact: true,
                      ),
                    const Spacer(),
                    statusBadge,
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  o.textoBreve ?? '-',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: typo.bodySmall,
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Período: $periodoLabel',
                    style: typo.labelSmall.copyWith(color: colors.textSecondary),
                  ),
                  Text(
                    'Tolerância: ${o.tolerancia != null ? _fmtDiaMesAno.format(o.tolerancia!) : '-'}',
                    style: typo.labelSmall.copyWith(
                      color: (!concluida &&
                              o.tolerancia != null &&
                              DateTime(o.tolerancia!.year, o.tolerancia!.month,
                                      o.tolerancia!.day)
                                  .isBefore(DateTime(DateTime.now().year,
                                      DateTime.now().month, DateTime.now().day)))
                          ? colors.danger
                          : colors.textSecondary,
                      fontWeight: o.tolerancia != null
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
              if (diasExcedidos > 0) ...[
                const SizedBox(height: 6),
                if (isClaro)
                  _WrapSafeBadge(
                    label: toleranciaAlertLabel,
                    severity: TFStatusSeverity.danger,
                    icon: Icons.warning_amber_rounded,
                  )
                else
                  TFStatusBadge(
                    label: toleranciaAlertLabel,
                    severity: TFStatusSeverity.danger,
                    icon: Icons.warning_amber_rounded,
                    compact: true,
                  ),
              ],
              if (p.tarefasVinculadas.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Atividade: ${p.tarefasVinculadas.join(', ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typo.labelSmall.copyWith(color: colors.primary),
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: mesesAtivos
                    .map(
                      (m) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          m,
                          style: typo.labelSmall.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              if ((p.tarefaIds.isNotEmpty &&
                      widget.onVisualizarTarefa != null) ||
                  (widget.canEdit &&
                      (widget.onCriarTarefa != null ||
                          widget.onVincularTarefa != null))) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (p.tarefaIds.isNotEmpty &&
                        widget.onVisualizarTarefa != null)
                      OutlinedButton.icon(
                        onPressed: () =>
                            widget.onVisualizarTarefa!(p.tarefaIds.first),
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        label: const Text('Ver tarefa'),
                      ),
                    if (p.tarefaIds.isNotEmpty &&
                        widget.canEdit &&
                        widget.onEditarTarefa != null)
                      OutlinedButton.icon(
                        onPressed: () =>
                            widget.onEditarTarefa!(p.tarefaIds.first),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Editar tarefa'),
                      ),
                    if (widget.canEdit && widget.onCriarTarefa != null)
                      OutlinedButton.icon(
                        onPressed: () => widget.onCriarTarefa!(o),
                        icon: const Icon(Icons.add_task_outlined, size: 16),
                        label: const Text('Criar tarefa'),
                      ),
                    if (widget.canEdit && widget.onVincularTarefa != null)
                      OutlinedButton.icon(
                        onPressed: () => widget.onVincularTarefa!(o),
                        icon: const Icon(Icons.link, size: 16),
                        label: const Text('Vincular tarefa'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
  }
}

class _OrdemPeriodo {
  final DateTime inicio;
  final DateTime fim;
  final bool programadaEmTarefa;
  final List<String> tarefasVinculadas;
  final List<String> tarefaIds;

  const _OrdemPeriodo({
    required this.inicio,
    required this.fim,
    required this.programadaEmTarefa,
    this.tarefasVinculadas = const [],
    this.tarefaIds = const [],
  });
}

class _OrdemComPeriodo {
  final Ordem ordem;
  final _OrdemPeriodo periodo;

  const _OrdemComPeriodo({
    required this.ordem,
    required this.periodo,
  });
}

class _LegendaCor extends StatelessWidget {
  final Color color;
  final String label;
  final bool flexibleLabel;

  const _LegendaCor({
    required this.color,
    required this.label,
    this.flexibleLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final labelWidget = Text(label, style: context.tfTypography.labelSmall);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        if (flexibleLabel) Flexible(child: labelWidget) else labelWidget,
      ],
    );
  }
}

/// Badge local com quebra de linha segura para rótulos longos (ex.: local com
/// espaços ou alerta de tolerância) em larguras estreitas e texto ampliado,
/// preservando os tokens visuais do [TFStatusBadge] sem alterar o componente
/// compartilhado do Design System.
class _WrapSafeBadge extends StatelessWidget {
  final String label;
  final TFStatusSeverity severity;
  final IconData? icon;
  final bool compact;
  final int? maxLines;
  final TextOverflow? overflow;

  const _WrapSafeBadge({
    required this.label,
    this.severity = TFStatusSeverity.neutral,
    this.icon,
    this.compact = false,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final (Color bg, Color fg, Color border) = switch (severity) {
      TFStatusSeverity.neutral => (
          colors.surfaceSecondary,
          colors.textSecondary,
          colors.borderDefault,
        ),
      TFStatusSeverity.info => (
          colors.infoBackground,
          colors.info,
          colors.info,
        ),
      TFStatusSeverity.success => (
          colors.successBackground,
          colors.success,
          colors.success,
        ),
      TFStatusSeverity.warning => (
          colors.warningBackground,
          colors.warning,
          colors.warning,
        ),
      TFStatusSeverity.danger => (
          colors.dangerBackground,
          colors.danger,
          colors.danger,
        ),
    };

    final textStyle = compact ? typography.micro : typography.labelSmall;
    final double iconSize = compact ? 12.0 : 13.0;
    final double hPadding = compact ? spacing.xs : 6.0;
    final double vPadding = compact ? spacing.xxs : 3.0;

    return Semantics(
      label: label,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: vPadding),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(
            color: border.withValues(alpha: 0.45),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Padding(
                padding: EdgeInsets.only(top: compact ? 1.0 : 1.5),
                child: Icon(icon, size: iconSize, color: fg),
              ),
              SizedBox(width: spacing.xs),
            ],
            Flexible(
              child: Text(
                label,
                softWrap: true,
                maxLines: maxLines,
                overflow: overflow,
                style: textStyle.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ColunaOrdenacaoMensal {
  ordem,
  local,
  sala,
  status,
  periodo,
  tolerancia,
}

