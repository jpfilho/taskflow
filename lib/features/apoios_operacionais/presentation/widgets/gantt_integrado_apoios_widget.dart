import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/task.dart';
import '../../../../widgets/gantt_chart.dart' show GanttChart, GanttScale;
import '../../domain/enums/task_apoio_enums.dart';
import '../../domain/models/task_apoio_periodo.dart';
import '../../domain/models/task_apoio_situacao.dart';
import '../../domain/models/task_apoio_solicitacao.dart';
import '../../domain/models/task_apoio_vinculo.dart';
import '../../domain/rules/task_apoio_state_machine.dart';
import '../task_apoio_status_mapper.dart';
import '../task_apoio_ui_controller.dart';
import 'task_apoio_mensagens_dialog.dart';
import 'task_apoio_negociacao_helper.dart';

bool _isTemaClaro(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final ext = theme.extension<TaskFlowThemeExtension>();
  if (ext == null) return true;
  return ext.colors.background != TFPrimitiveColors.axiaOffWhite &&
      ext.colors.primary != TFPrimitiveColors.axiaBlue;
}

/// Abre o Gantt Integrado focado em uma atividade ou conjunto de atividades.
class GanttIntegradoDialog {
  const GanttIntegradoDialog._();

  static Future<void> abrir(
    BuildContext context, {
    required TaskApoioUiController controller,
    required Task atividadePrincipal,
    required String usuarioAtualId,
    String? usuarioAtualNome,
    void Function(Task task)? onAbrirAtividade,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final isClaro = _isTemaClaro(ctx);
        final colors = ctx.tfColors;
        return Dialog(
          backgroundColor: isClaro ? colors.surface : null,
          surfaceTintColor: isClaro ? Colors.transparent : null,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 1180,
              maxHeight: MediaQuery.of(ctx).size.height * 0.9,
            ),
            child: LayoutBuilder(
              builder: (layoutCtx, constraints) {
                final larguraLocal = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.of(layoutCtx).size.width;
                final isNarrowClaro = isClaro && larguraLocal < 600;
                final titulo = 'Gantt Integrado — ${atividadePrincipal.tarefa}';
                return Column(
                  children: [
                    Padding(
                      padding: isNarrowClaro
                          ? const EdgeInsets.fromLTRB(12, 10, 8, 8)
                          : const EdgeInsets.fromLTRB(16, 12, 12, 8),
                      child: Row(
                        crossAxisAlignment: isNarrowClaro
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: isNarrowClaro ? 2 : 0),
                            child: Icon(
                              Icons.view_timeline_outlined,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Tooltip(
                              message: titulo,
                              child: Text(
                                titulo,
                                style: layoutCtx.tfTypography.cardTitle.copyWith(
                                  color: colors.textPrimary,
                                ),
                                maxLines: isClaro
                                    ? (isNarrowClaro ? 3 : 2)
                                    : 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: isClaro ? 'Fechar' : null,
                            color: isClaro ? colors.textPrimary : null,
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: GanttIntegradoApoiosWidget(
                        controller: controller,
                        atividadesPrincipais: [atividadePrincipal],
                        usuarioAtualId: usuarioAtualId,
                        usuarioAtualNome: usuarioAtualNome,
                        onAbrirAtividade: onAbrirAtividade,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Widget do Gantt Integrado de Apoios Operacionais (Fase 7).
/// Reutiliza [TaskApoioCompatibilityEngine] (via [TaskApoioSituacao]),
/// representa períodos descontínuos, lacunas explícitas, recursos pendentes
/// e apoios compartilhados sem duplicar `task_id` nem horas.
class GanttIntegradoApoiosWidget extends StatefulWidget {
  final TaskApoioUiController controller;
  final List<Task> atividadesPrincipais;
  final String usuarioAtualId;
  final String? usuarioAtualNome;
  final void Function(Task task)? onAbrirAtividade;
  final GanttScale escalaInicial;

  const GanttIntegradoApoiosWidget({
    super.key,
    required this.controller,
    required this.atividadesPrincipais,
    required this.usuarioAtualId,
    this.usuarioAtualNome,
    this.onAbrirAtividade,
    this.escalaInicial = GanttScale.daily,
  });

  @override
  State<GanttIntegradoApoiosWidget> createState() =>
      _GanttIntegradoApoiosWidgetState();
}

class _GanttIntegradoApoiosWidgetState
    extends State<GanttIntegradoApoiosWidget> {
  final _fmtDia = DateFormat('dd/MM');
  final _fmtHora = DateFormat('dd/MM HH:mm');

  late GanttScale _escala;
  final ScrollController _ganttScrollCtrl = ScrollController();
  final ScrollController _mobileScrollCtrl = ScrollController();
  final ScrollController _timelineVerticalCtrl = ScrollController();
  final ScrollController _timelineHorizontalCtrl = ScrollController();
  bool _usarCalendarioOficial = false;
  bool _carregando = true;
  int _loadSeq = 0;
  String? _erroCarregamento;
  bool _somenteEmRisco = false;
  bool _somenteEssenciais = false;
  bool _somenteCompartilhados = false;
  TaskApoioCriticidade? _filtroCrit;
  String? _filtroTipoId;

  List<TaskApoioSolicitacao> _solicitacoes = const [];
  Map<String, TaskApoioSituacao> _situacoes = const {};
  Map<String, List<TaskApoioVinculo>> _vinculosPorSolicitacao = const {};
  Map<String, int> _contagemCompartilhadaPorTaskApoio = const {};

  @override
  void initState() {
    super.initState();
    _escala = widget.escalaInicial;
    widget.controller.registrarTasksConhecidas(widget.atividadesPrincipais);
    _carregar();
  }

  @override
  void didUpdateWidget(covariant GanttIntegradoApoiosWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        !_mesmosIdsTasks(
          oldWidget.atividadesPrincipais,
          widget.atividadesPrincipais,
        )) {
      widget.controller.registrarTasksConhecidas(widget.atividadesPrincipais);
      _carregar();
    }
  }

  bool _mesmosIdsTasks(List<Task> a, List<Task> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _ganttScrollCtrl.dispose();
    _mobileScrollCtrl.dispose();
    _timelineVerticalCtrl.dispose();
    _timelineHorizontalCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final seq = ++_loadSeq;
    setState(() {
      _carregando = true;
      _erroCarregamento = null;
    });
    try {
      await widget.controller.carregarTiposAtivos();
      final ids = widget.atividadesPrincipais.map((t) => t.id).toList();
      final (sols, sits) =
          await widget.controller.carregarDadosGanttIntegrado(taskIds: ids);

      final vincMap = <String, List<TaskApoioVinculo>>{};
      final shareCount = <String, int>{};
      for (final s in sols) {
        final vincs = await widget.controller.service
            .consultarRelacionamentoBidirecional(s.taskSolicitanteId ?? '');
        final daSol = vincs.where((v) => v.solicitacaoId == s.id && v.ativo).toList();
        vincMap[s.id] = daSol;
        for (final v in daSol) {
          if (v.taskApoioId != null) {
            shareCount[v.taskApoioId!] = (shareCount[v.taskApoioId!] ?? 0) + 1;
          }
        }
      }

      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _solicitacoes = sols;
        _situacoes = sits;
        _vinculosPorSolicitacao = vincMap;
        _contagemCompartilhadaPorTaskApoio = shareCount;
      });
    } catch (_) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _erroCarregamento =
            'Não foi possível carregar o cronograma integrado de apoios. Verifique a conexão e tente novamente.';
      });
    } finally {
      if (mounted && seq == _loadSeq) {
        setState(() => _carregando = false);
      }
    }
  }

  List<TaskApoioSolicitacao> get _solsFiltradas {
    return _solicitacoes.where((s) {
      if (_filtroCrit != null && s.criticidade != _filtroCrit) return false;
      if (_somenteEssenciais &&
          s.criticidade != TaskApoioCriticidade.essencial) {
        return false;
      }
      if (_filtroTipoId != null && s.tipoApoioId != _filtroTipoId) return false;
      final sit = _situacoes[s.id];
      final vincs = _vinculosPorSolicitacao[s.id] ?? const [];
      if (_somenteEmRisco && sit != null) {
        final op = sit.situacaoOperacional;
        final risco = op ==
                TaskApoioSituacaoOperacional.programadaComIncompatibilidade ||
            op == TaskApoioSituacaoOperacional.parcialmenteProgramada ||
            op == TaskApoioSituacaoOperacional.aceitaSemProgramacao;
        if (!risco) return false;
      }
      if (_somenteCompartilhados) {
        final comp = vincs.any(
          (v) => (_contagemCompartilhadaPorTaskApoio[v.taskApoioId] ?? 0) > 1,
        );
        if (!comp) return false;
      }
      return true;
    }).toList();
  }

  (DateTime, DateTime) _calcularIntervaloTotal(List<TaskApoioSolicitacao> sols) {
    DateTime? minDt;
    DateTime? maxDt;

    void incluir(DateTime dt) {
      if (minDt == null || dt.isBefore(minDt!)) minDt = dt;
      if (maxDt == null || dt.isAfter(maxDt!)) maxDt = dt;
    }

    for (final t in widget.atividadesPrincipais) {
      incluir(t.dataInicio);
      incluir(t.dataFim);
    }
    for (final s in sols) {
      incluir(s.dataInicioSolicitada);
      incluir(s.dataFimSolicitada);
      if (s.contrapropostaInicio != null) incluir(s.contrapropostaInicio!);
      if (s.contrapropostaFim != null) incluir(s.contrapropostaFim!);
      for (final p in s.periodos) {
        incluir(p.dataInicio);
        incluir(p.dataFim);
      }
      for (final v in _vinculosPorSolicitacao[s.id] ?? const []) {
        final ta = widget.controller.tasksConhecidas[v.taskApoioId];
        if (ta != null) {
          incluir(ta.dataInicio);
          incluir(ta.dataFim);
        }
      }
    }

    final baseMin = minDt ?? DateTime.now();
    final baseMax = maxDt ?? baseMin.add(const Duration(days: 5));
    return (
      DateTime(baseMin.year, baseMin.month, baseMin.day),
      DateTime(baseMax.year, baseMax.month, baseMax.day, 23, 59),
    );
  }

  double _larguraPorDia() {
    switch (_escala) {
      case GanttScale.hourly:
        return 110;
      case GanttScale.daily:
        return 68;
      case GanttScale.weekly:
        return 38;
      case GanttScale.biweekly:
        return 26;
      case GanttScale.monthly:
      case GanttScale.quarterly:
      case GanttScale.semiAnnual:
        return 18;
    }
  }

  double _larguraSeguraBarra(
    double inicioX,
    double fimX,
    double larguraTotal,
    double larguraMinima,
  ) {
    final maxDisponivel = (larguraTotal - inicioX).clamp(0.0, larguraTotal);
    final minEfetiva =
        maxDisponivel < larguraMinima ? maxDisponivel : larguraMinima;
    return (fimX - inicioX).clamp(minEfetiva, maxDisponivel);
  }

  Color _corTextoBarraApoio(
    Color fundo,
    TFSemanticColors colors,
    bool isClaro,
  ) {
    if (fundo == colors.warning) return colors.warningForeground;
    if (fundo == colors.danger) return colors.dangerForeground;
    if (isClaro && fundo == colors.success) return colors.textPrimary;
    if (isClaro && fundo == colors.primary) return colors.primaryForeground;
    return fundo.computeLuminance() > 0.45
        ? TFPrimitiveColors.slate900
        : TFPrimitiveColors.slate50;
  }

  Widget _buildBarraFiltros(
    TFSemanticColors colors,
    TFTypography typo, {
    required bool isClaro,
  }) {
    Widget buildFilterChip({
      required String label,
      required bool selected,
      required ValueChanged<bool> onSelected,
      IconData? avatarIcon,
    }) {
      if (!isClaro) {
        return FilterChip(
          avatar: avatarIcon != null ? Icon(avatarIcon, size: 16) : null,
          label: Text(label),
          selected: selected,
          onSelected: onSelected,
        );
      }
      return FilterChip(
        avatar: avatarIcon != null
            ? Icon(
                avatarIcon,
                size: 16,
                color: selected ? colors.primary : colors.textSecondary,
              )
            : null,
        label: Text(label),
        labelStyle: typo.labelMedium.copyWith(
          color: colors.textPrimary,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
        selected: selected,
        selectedColor: colors.infoBackground,
        backgroundColor: colors.surface,
        checkmarkColor: colors.primary,
        side: BorderSide(
          color: selected ? colors.primary : colors.borderDefault,
        ),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
        onSelected: onSelected,
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: isClaro ? 6 : 0,
            children: [
              for (final entry in const [
                (GanttScale.daily, 'Diário'),
                (GanttScale.weekly, 'Semanal'),
                (GanttScale.monthly, 'Mensal'),
              ])
                ChoiceChip(
                  label: Text(
                    entry.$2,
                    style: (isClaro ? typo.labelMedium : const TextStyle())
                        .copyWith(
                      color: _escala == entry.$1
                          ? (isClaro
                              ? colors.primaryForeground
                              : (colors.primary.computeLuminance() > 0.45
                                  ? TFPrimitiveColors.slate900
                                  : TFPrimitiveColors.slate50))
                          : colors.textPrimary,
                      fontWeight: _escala == entry.$1
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                  selected: _escala == entry.$1,
                  selectedColor: colors.primary,
                  backgroundColor: colors.surface,
                  side: BorderSide(
                    color: _escala == entry.$1
                        ? colors.primary
                        : (isClaro
                            ? colors.borderDefault
                            : colors.borderSubtle),
                  ),
                  visualDensity: isClaro ? VisualDensity.compact : null,
                  padding: isClaro
                      ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
                      : null,
                  labelPadding: isClaro
                      ? const EdgeInsets.symmetric(horizontal: 6)
                      : null,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _escala = entry.$1),
                ),
            ],
          ),
          buildFilterChip(
            label: 'Essenciais',
            selected: _somenteEssenciais,
            onSelected: (v) => setState(() => _somenteEssenciais = v),
          ),
          buildFilterChip(
            label: 'Em risco / pendência',
            selected: _somenteEmRisco,
            onSelected: (v) => setState(() => _somenteEmRisco = v),
          ),
          buildFilterChip(
            label: 'Compartilhados',
            selected: _somenteCompartilhados,
            onSelected: (v) => setState(() => _somenteCompartilhados = v),
          ),
          buildFilterChip(
            avatarIcon: Icons.calendar_month_outlined,
            label: 'Calendário oficial',
            selected: _usarCalendarioOficial,
            onSelected: (v) => setState(() => _usarCalendarioOficial = v),
          ),
          IconButton(
            tooltip: 'Atualizar',
            color: isClaro ? colors.textPrimary : null,
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final isClaro = _isTemaClaro(context);
    final sols = _solsFiltradas;
    final (inicioJanela, fimJanela) = _calcularIntervaloTotal(sols);

    return LayoutBuilder(
      builder: (context, constraints) {
        final larguraLocal = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isMobile = isClaro
            ? larguraLocal < 600
            : MediaQuery.of(context).size.width < 600;

        if (isClaro &&
            isMobile &&
            !_carregando &&
            _erroCarregamento == null &&
            !widget.controller.isBackendProtegido &&
            !_usarCalendarioOficial) {
          return Scrollbar(
            controller: _mobileScrollCtrl,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _mobileScrollCtrl,
              primary: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBarraFiltros(colors, typo, isClaro: true),
                  _buildLegenda(colors, typo, isClaro: true),
                  const Divider(height: 1),
                  _buildListaMobileClaro(sols, colors, typo),
                ],
              ),
            ),
          );
        }

        final headerWidgets = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildBarraFiltros(colors, typo, isClaro: isClaro),
            _buildLegenda(colors, typo, isClaro: isClaro),
          ],
        );

        final limitarHeader = isClaro &&
            constraints.maxHeight.isFinite &&
            (isMobile || constraints.maxHeight < 460);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (limitarHeader)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      (constraints.maxHeight * 0.42).clamp(0.0, 260.0),
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: headerWidgets,
                ),
              )
            else
              headerWidgets,
            const Divider(height: 1),
            Expanded(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _erroCarregamento != null
                      ? _buildErroCarregamento(colors, typo)
                      : widget.controller.isBackendProtegido
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'Gantt Integrado protegido: autentique-se ou ative o Modo Demonstração (DEV) para visualizar os apoios.',
                                  style: typo.bodyMedium
                                      .copyWith(color: colors.textSecondary),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : _usarCalendarioOficial
                              ? _buildCalendarioOficialGantt(
                                  sols, inicioJanela, fimJanela)
                              : isMobile
                                  ? _buildListaMobile(sols, colors, typo)
                                  : _buildTimelineDesktop(
                                      sols,
                                      inicioJanela,
                                      fimJanela,
                                      colors,
                                      typo,
                                      isClaro: isClaro,
                                      larguraLocal: larguraLocal,
                                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildErroCarregamento(TFSemanticColors colors, TFTypography typo) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 40, color: colors.danger),
            const SizedBox(height: 12),
            Text(
              _erroCarregamento!,
              style: typo.bodyMedium.copyWith(color: colors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TFButton(
              key: const ValueKey('gantt_apoios_retry_btn'),
              label: 'Tentar novamente',
              size: TFButtonSize.small,
              variant: TFButtonVariant.secondary,
              leadingIcon: Icons.refresh,
              onPressed: _carregar,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarioOficialGantt(
    List<TaskApoioSolicitacao> sols,
    DateTime inicioJanela,
    DateTime fimJanela,
  ) {
    final mapaTasks = <String, Task>{
      for (final t in widget.atividadesPrincipais) t.id: t,
    };
    for (final s in sols) {
      if (s.taskSolicitanteId != null) {
        final princ = widget.controller.tasksConhecidas[s.taskSolicitanteId!];
        if (princ != null) mapaTasks[princ.id] = princ;
      }
      final vincs = _vinculosPorSolicitacao[s.id] ?? const [];
      for (final v in vincs.where((e) => e.ativo && e.taskApoioId != null)) {
        final apoioTask = widget.controller.tasksConhecidas[v.taskApoioId!];
        if (apoioTask != null) mapaTasks[apoioTask.id] = apoioTask;
      }
    }
    return GanttChart(
      tasks: mapaTasks.values.toList(),
      startDate: inicioJanela,
      endDate: fimJanela,
      scale: _escala,
      onScaleChanged: (s) => setState(() => _escala = s),
      scrollController: _ganttScrollCtrl,
      onEdit: widget.onAbrirAtividade,
    );
  }

  Widget _buildLegenda(
    TFSemanticColors colors,
    TFTypography typo, {
    required bool isClaro,
  }) {
    Widget item(Color cor, IconData icon, String label, {bool tracejado = false}) {
      final swatch = isClaro && tracejado
          ? SizedBox(
              width: 14,
              height: 10,
              child: CustomPaint(
                painter: _DashedRectPainter(color: cor),
              ),
            )
          : Container(
              width: 14,
              height: 10,
              decoration: BoxDecoration(
                color: tracejado ? Colors.transparent : cor,
                border: Border.all(color: cor, width: 1.6),
                borderRadius: BorderRadius.circular(3),
              ),
            );
      final textWidget = Text(
        label,
        style: typo.labelSmall.copyWith(color: colors.textSecondary),
        softWrap: true,
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          swatch,
          const SizedBox(width: 4),
          Icon(icon, size: 13, color: cor),
          const SizedBox(width: 3),
          if (isClaro) Flexible(child: textWidget) else textWidget,
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          item(colors.primary, Icons.assignment, 'Atividade principal'),
          item(colors.info, Icons.schedule, 'Necessidade solicitada',
              tracejado: true),
          item(colors.success, Icons.event_available, 'Apoio programado'),
          item(colors.warning, Icons.warning_amber_rounded,
              'Parcial / Recurso pendente'),
          item(colors.danger, Icons.error_outline, 'Lacuna / Incompatível'),
        ],
      ),
    );
  }

  Widget _buildTimelineDesktop(
    List<TaskApoioSolicitacao> sols,
    DateTime inicioJanela,
    DateTime fimJanela,
    TFSemanticColors colors,
    TFTypography typo, {
    required bool isClaro,
    required double larguraLocal,
  }) {
    final totalDias =
        fimJanela.difference(inicioJanela).inDays.clamp(1, 120) + 1;
    final dayWidth = _larguraPorDia();
    final timelineWidth = totalDias * dayWidth;
    final nomes = widget.controller.nomesUnidades;
    final tiposMap = {
      for (final t in widget.controller.tiposAtivos) t.id: t.nome,
    };
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final headerHeight = isClaro && textScale > 1.0
        ? (40.0 * textScale).clamp(40.0, 56.0)
        : 40.0;
    final principalRowHeight = isClaro && textScale > 1.0
        ? (54.0 * textScale).clamp(54.0, 78.0)
        : 54.0;
    final solicitacaoRowHeight = isClaro && textScale > 1.0
        ? (64.0 * textScale).clamp(64.0, 92.0)
        : 64.0;
    final leftColWidth =
        isClaro ? (larguraLocal * 0.34).clamp(240.0, 320.0) : 320.0;

    double posX(DateTime dt) {
      final mins = dt.difference(inicioJanela).inMinutes.toDouble();
      return ((mins / 1440.0) * dayWidth).clamp(0.0, timelineWidth);
    }

    final horizontalTimeline = SingleChildScrollView(
      controller: isClaro ? _timelineHorizontalCtrl : null,
      primary: isClaro ? false : null,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: timelineWidth,
        child: Column(
          children: [
            // Cabeçalho de dias
            SizedBox(
              height: headerHeight,
              child: Row(
                children: List.generate(totalDias, (i) {
                  final dia = inicioJanela.add(Duration(days: i));
                  final diaText = Text(
                    _fmtDia.format(dia),
                    maxLines: isClaro ? 1 : null,
                    softWrap: !isClaro,
                    style:
                        typo.labelSmall.copyWith(color: colors.textSecondary),
                  );
                  return Container(
                    width: dayWidth,
                    alignment: Alignment.center,
                    padding: isClaro
                        ? const EdgeInsets.symmetric(horizontal: 2)
                        : null,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(
                        bottom: BorderSide(color: colors.borderSubtle),
                        right: BorderSide(
                          color: colors.borderSubtle.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    child: isClaro
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: diaText,
                          )
                        : diaText,
                  );
                }),
              ),
            ),
            // Linhas sincronizadas
            for (final task in widget.atividadesPrincipais) ...[
              _buildRightRowPrincipal(
                task,
                posX,
                timelineWidth,
                colors,
                typo,
                height: principalRowHeight,
                isClaro: isClaro,
              ),
              for (final sol in sols.where(
                  (s) => s.taskSolicitanteId == task.id)) ...[
                _buildRightRowSolicitacao(
                  sol,
                  posX,
                  timelineWidth,
                  colors,
                  typo,
                  height: solicitacaoRowHeight,
                  isClaro: isClaro,
                ),
              ],
            ],
          ],
        ),
      ),
    );

    final verticalScroll = SingleChildScrollView(
      controller: isClaro ? _timelineVerticalCtrl : null,
      primary: isClaro ? false : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Coluna esquerda (atividades + necessidades/apoios)
          SizedBox(
            width: leftColWidth,
            child: Column(
              children: [
                Container(
                  height: headerHeight,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      bottom: BorderSide(color: colors.borderSubtle),
                      right: BorderSide(color: colors.borderSubtle),
                    ),
                  ),
                  child: Text(
                    'Atividade / Apoio vinculado',
                    style:
                        typo.labelMedium.copyWith(color: colors.textSecondary),
                    maxLines: isClaro ? 1 : null,
                    overflow: isClaro ? TextOverflow.ellipsis : null,
                  ),
                ),
                for (final task in widget.atividadesPrincipais) ...[
                  _buildLeftRowPrincipal(
                    task,
                    colors,
                    typo,
                    height: principalRowHeight,
                    isClaro: isClaro,
                  ),
                  for (final sol in sols.where(
                      (s) => s.taskSolicitanteId == task.id)) ...[
                    _buildLeftRowSolicitacao(
                      sol,
                      nomes,
                      tiposMap,
                      colors,
                      typo,
                      height: solicitacaoRowHeight,
                    ),
                  ],
                ],
              ],
            ),
          ),
          // Área temporal do Gantt
          Expanded(
            child: isClaro
                ? Scrollbar(
                    controller: _timelineHorizontalCtrl,
                    thumbVisibility: true,
                    child: horizontalTimeline,
                  )
                : horizontalTimeline,
          ),
        ],
      ),
    );

    if (!isClaro) return verticalScroll;
    return Scrollbar(
      controller: _timelineVerticalCtrl,
      thumbVisibility: true,
      child: verticalScroll,
    );
  }

  Widget _buildLeftRowPrincipal(
    Task task,
    TFSemanticColors colors,
    TFTypography typo, {
    double height = 54,
    bool isClaro = false,
  }) {
    final titleText = Text(
      task.tarefa,
      style: typo.labelMedium.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.05),
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle),
          right: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.assignment, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isClaro)
                  Tooltip(message: task.tarefa, child: titleText)
                else
                  titleText,
                Text(
                  '${task.divisao} • ${_fmtDia.format(task.dataInicio)} - ${_fmtDia.format(task.dataFim)}',
                  style: typo.labelSmall.copyWith(color: colors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftRowSolicitacao(
    TaskApoioSolicitacao sol,
    Map<String, String> nomes,
    Map<String, String> tiposMap,
    TFSemanticColors colors,
    TFTypography typo, {
    double height = 64,
  }) {
    final sit = _situacoes[sol.id];
    final destino = nomes[sol.divisaoDestinoId] ?? sol.divisaoDestinoId;
    final tipoNome = tiposMap[sol.tipoApoioId] ?? 'Apoio';
    final badge = sit != null
        ? TaskApoioStatusMapper.paraSituacaoOperacional(sit.situacaoOperacional)
        : null;
    final compartilhado = (_vinculosPorSolicitacao[sol.id] ?? const []).any(
      (v) => (_contagemCompartilhadaPorTaskApoio[v.taskApoioId] ?? 0) > 1,
    );

    return InkWell(
      onTap: () => _mostrarResumoBarra(sol, sit),
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(24, 6, 10, 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.borderSubtle),
            right: BorderSide(color: colors.borderSubtle),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$tipoNome: ${sol.descricao}',
                    style: typo.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (compartilhado)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Tooltip(
                      message: 'Apoio compartilhado com outras solicitações',
                      child: Icon(Icons.share_outlined,
                          size: 13, color: colors.info),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$destino • ${badge?.label ?? sol.status.label}',
              style: typo.labelSmall.copyWith(color: colors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightRowPrincipal(
    Task task,
    double Function(DateTime) posX,
    double width,
    TFSemanticColors colors,
    TFTypography typo, {
    double height = 54,
    bool isClaro = false,
  }) {
    final left = posX(task.dataInicio);
    final right = posX(task.dataFim);
    final barW = _larguraSeguraBarra(left, right, width, 18.0);
    final barHeight = isClaro && height > 54 ? 34.0 : 28.0;
    final barTop = (height - barHeight) / 2;

    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.03),
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: barTop,
            width: barW,
            height: barHeight,
            child: Tooltip(
              message:
                  '${task.tarefa}\n${_fmtHora.format(task.dataInicio)} - ${_fmtHora.format(task.dataFim)}',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.centerLeft,
                child: Text(
                  task.tarefa,
                  style: typo.labelSmall.copyWith(
                    color: isClaro
                        ? colors.primaryForeground
                        : (colors.primary.computeLuminance() > 0.45
                            ? TFPrimitiveColors.slate900
                            : TFPrimitiveColors.slate50),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightRowSolicitacao(
    TaskApoioSolicitacao sol,
    double Function(DateTime) posX,
    double width,
    TFSemanticColors colors,
    TFTypography typo, {
    double height = 64,
    bool isClaro = false,
  }) {
    final sit = _situacoes[sol.id];
    final periodosNec = sol.periodos.isNotEmpty
        ? sol.periodos
        : [
            TaskApoioPeriodo(
              dataInicio: sol.dataInicioSolicitada,
              dataFim: sol.dataFimSolicitada,
            ),
          ];
    final lacunas = sit?.compatibilidade.lacunas ?? const [];
    final vinculosAtivos = _vinculosPorSolicitacao[sol.id] ?? const [];
    final topNec = isClaro && height > 64 ? 10.0 : 8.0;
    final heightNec = isClaro && height > 64 ? 28.0 : 20.0;
    final topApoio = isClaro && height > 64 ? 46.0 : 34.0;
    final heightApoio = isClaro && height > 64 ? 32.0 : 22.0;

    Color corApoio() {
      final op = sit?.situacaoOperacional;
      if (op == TaskApoioSituacaoOperacional.programadaCompativel ||
          op == TaskApoioSituacaoOperacional.concluida) {
        return colors.success;
      }
      if (op == TaskApoioSituacaoOperacional.programadaComIncompatibilidade) {
        return colors.danger;
      }
      return colors.warning;
    }

    return InkWell(
      onTap: () => _mostrarResumoBarra(sol, sit),
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.borderSubtle)),
        ),
        child: Stack(
          children: [
            // 1. Períodos necessários (contorno tracejado)
            for (final p in periodosNec)
              Positioned(
                left: posX(p.dataInicio),
                top: topNec,
                width: _larguraSeguraBarra(
                  posX(p.dataInicio),
                  posX(p.dataFim),
                  width,
                  14.0,
                ),
                height: heightNec,
                child: CustomPaint(
                  painter: _DashedRectPainter(color: colors.info),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Necessário',
                        style: typo.labelSmall.copyWith(
                          fontSize: 9,
                          color: colors.info,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                      ),
                    ),
                  ),
                ),
              ),

            // 2. Contraproposta não aceita (neutra)
            if (sol.status == TaskApoioStatus.contraproposta &&
                sol.contrapropostaInicio != null &&
                sol.contrapropostaFim != null)
              Positioned(
                left: posX(sol.contrapropostaInicio!),
                top: topApoio,
                width: _larguraSeguraBarra(
                  posX(sol.contrapropostaInicio!),
                  posX(sol.contrapropostaFim!),
                  width,
                  16.0,
                ),
                height: heightApoio,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.textSecondary.withValues(alpha: 0.16),
                    border: Border.all(color: colors.textSecondary),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Contraproposta',
                    style: typo.labelSmall.copyWith(
                      fontSize: 9,
                      color: isClaro ? colors.textPrimary : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),

            // 3. Atividades de apoio efetivamente programadas (uma barra por vínculo/atividade, sem fundir lacunas!)
            for (final v in vinculosAtivos)
              if (widget.controller.tasksConhecidas[v.taskApoioId] != null)
                Builder(
                  builder: (_) {
                    final ta =
                        widget.controller.tasksConhecidas[v.taskApoioId]!;
                    final l = posX(ta.dataInicio);
                    final w = _larguraSeguraBarra(
                      l,
                      posX(ta.dataFim),
                      width,
                      16.0,
                    );
                    final corFundo = corApoio();
                    return Positioned(
                      left: l,
                      top: topApoio,
                      width: w,
                      height: heightApoio,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: corFundo,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${ta.tarefa} (${sit?.compatibilidade.percentualCobertura.toStringAsFixed(0) ?? 0}%)',
                          style: typo.labelSmall.copyWith(
                            fontSize: 10,
                            color: _corTextoBarraApoio(
                              corFundo,
                              colors,
                              isClaro,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                  },
                ),

            // 4. Lacunas explícitas de atendimento
            for (final lac in lacunas)
              Positioned(
                left: posX(lac.inicio),
                top: topApoio,
                width: _larguraSeguraBarra(
                  posX(lac.inicio),
                  posX(lac.fim),
                  width,
                  10.0,
                ),
                height: heightApoio,
                child: Tooltip(
                  message:
                      'Lacuna: ${_fmtHora.format(lac.inicio)} - ${_fmtHora.format(lac.fim)}',
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.danger.withValues(alpha: 0.25),
                      border: Border.all(color: colors.danger, width: 1.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.error_outline,
                        size: 13, color: colors.danger),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListaMobileClaro(
    List<TaskApoioSolicitacao> sols,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final nomes = widget.controller.nomesUnidades;
    final tiposMap = {
      for (final t in widget.controller.tiposAtivos) t.id: t.nome,
    };
    final idsPrincipais =
        widget.atividadesPrincipais.map((t) => t.id).toSet();
    final solsSemPrincipal = sols
        .where((s) => !idsPrincipais.contains(s.taskSolicitanteId))
        .toList();

    Widget buildApoioCard(TaskApoioSolicitacao sol) {
      final sit = _situacoes[sol.id];
      final info = sit != null
          ? TaskApoioStatusMapper.paraSituacaoOperacional(
              sit.situacaoOperacional)
          : null;
      final tipoNome = tiposMap[sol.tipoApoioId] ?? 'Apoio';
      final compartilhado = (_vinculosPorSolicitacao[sol.id] ?? const []).any(
        (v) => (_contagemCompartilhadaPorTaskApoio[v.taskApoioId] ?? 0) > 1,
      );
      final lacunas = sit?.compatibilidade.lacunas ?? const [];

      return InkWell(
        onTap: () => _mostrarResumoBarra(sol, sit),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.borderDefault),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      sol.descricao,
                      style: typo.cardTitle.copyWith(color: colors.textPrimary),
                    ),
                  ),
                  if (compartilhado)
                    Padding(
                      padding: const EdgeInsets.only(left: 6, top: 2),
                      child: Tooltip(
                        message:
                            'Apoio compartilhado com outras solicitações',
                        child: Icon(
                          Icons.share_outlined,
                          size: 16,
                          color: colors.info,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$tipoNome • Unidade: ${nomes[sol.divisaoDestinoId] ?? sol.divisaoDestinoId}',
                style: typo.bodySmall.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                'Necessário: ${_fmtHora.format(sol.dataInicioSolicitada)} - ${_fmtHora.format(sol.dataFimSolicitada)}',
                style: typo.labelSmall.copyWith(color: colors.info),
              ),
              if (sit != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Situação: ${info?.label ?? sol.status.label} • Cobertura: ${sit.compatibilidade.percentualCobertura.toStringAsFixed(0)}%',
                  style: typo.labelSmall.copyWith(color: colors.textPrimary),
                ),
              ],
              if (compartilhado) ...[
                const SizedBox(height: 4),
                Text(
                  'Apoio compartilhado',
                  style: typo.labelSmall.copyWith(
                    color: colors.info,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (lacunas.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Lacunas: ${lacunas.map((l) => "${_fmtHora.format(l.inicio)}-${_fmtHora.format(l.fim)}").join(", ")}',
                  style: typo.labelSmall.copyWith(color: colors.danger),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final task in widget.atividadesPrincipais) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.assignment,
                      size: 16,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.tarefa,
                          style: typo.cardTitle.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${task.divisao} • ${_fmtDia.format(task.dataInicio)} - ${_fmtDia.format(task.dataFim)}',
                          style: typo.labelSmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final sol
                in sols.where((s) => s.taskSolicitanteId == task.id)) ...[
              buildApoioCard(sol),
              const SizedBox(height: 8),
            ],
          ],
          for (final sol in solsSemPrincipal) ...[
            buildApoioCard(sol),
            const SizedBox(height: 8),
          ],
          if (sols.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Text(
                'Nenhum apoio encontrado para os filtros aplicados.',
                style: typo.bodySmall.copyWith(color: colors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildListaMobile(
    List<TaskApoioSolicitacao> sols,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final nomes = widget.controller.nomesUnidades;
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: sols.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final sol = sols[idx];
        final sit = _situacoes[sol.id];
        final info = sit != null
            ? TaskApoioStatusMapper.paraSituacaoOperacional(
                sit.situacaoOperacional)
            : null;
        return InkWell(
          onTap: () => _mostrarResumoBarra(sol, sit),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sol.descricao,
                  style: typo.cardTitle.copyWith(color: colors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unidade: ${nomes[sol.divisaoDestinoId] ?? sol.divisaoDestinoId}',
                  style: typo.bodySmall.copyWith(color: colors.textSecondary),
                ),
                Text(
                  'Necessário: ${_fmtHora.format(sol.dataInicioSolicitada)} - ${_fmtHora.format(sol.dataFimSolicitada)}',
                  style: typo.labelSmall.copyWith(color: colors.info),
                ),
                if (sit != null)
                  Text(
                    'Situação: ${info?.label ?? ''} • Cobertura: ${sit.compatibilidade.percentualCobertura.toStringAsFixed(0)}%',
                    style: typo.labelSmall.copyWith(color: colors.textPrimary),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _mostrarResumoBarra(
    TaskApoioSolicitacao sol,
    TaskApoioSituacao? sit,
  ) async {
    final nomes = widget.controller.nomesUnidades;
    final info = sit != null
        ? TaskApoioStatusMapper.paraSituacaoOperacional(sit.situacaoOperacional)
        : null;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final isClaro = _isTemaClaro(ctx);
        final resumoColuna = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                'Unidade prestadora: ${nomes[sol.divisaoDestinoId] ?? sol.divisaoDestinoId}'),
            Text(
                'Período necessário: ${_fmtHora.format(sol.dataInicioSolicitada)} até ${_fmtHora.format(sol.dataFimSolicitada)}'),
            if (sit != null) ...[
              const SizedBox(height: 6),
              Text('Situação: ${info?.label ?? sol.status.label}'),
              Text(
                  'Cobertura temporal: ${sit.compatibilidade.percentualCobertura.toStringAsFixed(0)}%'),
              Text('Resumo técnico: ${sit.compatibilidade.resumoExplicativo}'),
              if (sit.compatibilidade.lacunas.isNotEmpty)
                Text(
                  'Lacunas: ${sit.compatibilidade.lacunas.map((l) => "${_fmtHora.format(l.inicio)}-${_fmtHora.format(l.fim)}").join(", ")}',
                  style: TextStyle(color: ctx.tfColors.danger),
                ),
            ],
          ],
        );
        return AlertDialog(
          backgroundColor: isClaro ? ctx.tfColors.surface : null,
          surfaceTintColor: isClaro ? Colors.transparent : null,
          scrollable: isClaro,
          title: Text(sol.descricao),
          content: isClaro
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: resumoColuna,
                )
              : SizedBox(
                  width: 460,
                  child: resumoColuna,
                ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                showDialog(
                  context: context,
                  builder: (_) => TaskApoioMensagensDialog(
                    solicitacaoId: sol.id,
                    tituloSolicitacao: sol.descricao,
                    usuarioAtualId: widget.usuarioAtualId,
                    usuarioAtualNome:
                        widget.usuarioAtualNome ?? 'Usuário TaskFlow',
                    modoDemonstracao: widget.controller.isModoDemonstracao,
                  ),
                );
              },
              child: const Text('Esclarecimentos'),
            ),
            if ((_vinculosPorSolicitacao[sol.id] ?? const []).isNotEmpty &&
                widget.onAbrirAtividade != null)
              TextButton(
                onPressed: () {
                  final taskApoio = widget.controller.tasksConhecidas[
                      _vinculosPorSolicitacao[sol.id]!.first.taskApoioId];
                  Navigator.of(ctx).pop();
                  if (taskApoio != null) widget.onAbrirAtividade!(taskApoio);
                },
                child: const Text('Abrir atividade vinculada'),
              ),
            if (sol.status == TaskApoioStatus.aceita)
              TextButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await TaskApoioNegociacaoHelper.executarAcao(
                    context: context,
                    controller: widget.controller,
                    solicitacao: sol,
                    acao: TaskApoioAcao.solicitarReconfirmacao,
                    usuarioAtualId: widget.usuarioAtualId,
                    usuarioAtualNome: widget.usuarioAtualNome,
                  );
                  if (!mounted) return;
                  await _carregar();
                },
                child: const Text('Solicitar reconfirmação'),
              ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  _DashedRectPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    const dash = 4.0;
    const gap = 3.0;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    for (double x = rect.left; x < rect.right; x += dash + gap) {
      canvas.drawLine(
        Offset(x, rect.top),
        Offset((x + dash).clamp(rect.left, rect.right), rect.top),
        paint,
      );
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset((x + dash).clamp(rect.left, rect.right), rect.bottom),
        paint,
      );
    }
    for (double y = rect.top; y < rect.bottom; y += dash + gap) {
      canvas.drawLine(
        Offset(rect.left, y),
        Offset(rect.left, (y + dash).clamp(rect.top, rect.bottom)),
        paint,
      );
      canvas.drawLine(
        Offset(rect.right, y),
        Offset(rect.right, (y + dash).clamp(rect.top, rect.bottom)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color;
}
