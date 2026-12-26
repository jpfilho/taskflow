import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/task.dart';
import '../../../../services/theme_service.dart';
import '../../../../utils/file_export_helper.dart';
import '../../domain/models/task_apoio_gerencial.dart';
import '../../domain/models/task_apoio_historico.dart';
import '../../domain/models/task_apoio_situacao.dart';
import '../../domain/models/task_apoio_solicitacao.dart';
import '../../services/task_apoio_export_service.dart';
import '../../services/task_apoio_gerencial_calculator.dart';
import '../task_apoio_ui_controller.dart';
import '../widgets/gantt_integrado_apoios_widget.dart';

/// Painel Gerencial Consolidado, Indicadores de Desempenho entre Unidades,
/// Distribuição de Demandas e Visão de Reunião Semanal de Programação (Fase 7).
class ApoiosGerencialDashboardView extends StatefulWidget {
  final TaskApoioUiController controller;
  final List<TaskApoioSolicitacao> solicitacoes;
  final Map<String, TaskApoioSituacao> situacoes;
  final String usuarioAtualId;
  final String? usuarioAtualNome;
  final String? divisaoAtualId;
  final void Function(String filtroChave)? onSelecionarIndicador;
  final void Function(Task task)? onAbrirAtividade;
  final Future<ExportResult> Function({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  })? onExportBytes;

  const ApoiosGerencialDashboardView({
    super.key,
    required this.controller,
    required this.solicitacoes,
    required this.situacoes,
    required this.usuarioAtualId,
    this.usuarioAtualNome,
    this.divisaoAtualId,
    this.onSelecionarIndicador,
    this.onAbrirAtividade,
    this.onExportBytes,
  });

  @override
  State<ApoiosGerencialDashboardView> createState() =>
      _ApoiosGerencialDashboardViewState();
}

class _ApoiosGerencialDashboardViewState
    extends State<ApoiosGerencialDashboardView> {
  final _fmtData = DateFormat('dd/MM HH:mm');
  TaskApoioGerencialPerspectiva _perspectiva =
      TaskApoioGerencialPerspectiva.consolidada;
  final Map<String, List<TaskApoioHistorico>> _historicos = {};
  final Set<String> _historicosCarregadosIds = {};
  int _historicoLoadSeq = 0;
  bool _exportandoExcel = false;

  @override
  void initState() {
    super.initState();
    _carregarHistoricosSla();
  }

  @override
  void didUpdateWidget(covariant ApoiosGerencialDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.solicitacoes, widget.solicitacoes) ||
        oldWidget.controller != widget.controller) {
      if (oldWidget.controller != widget.controller) {
        _historicos.clear();
        _historicosCarregadosIds.clear();
      }
      _carregarHistoricosSla();
    }
  }

  Future<void> _carregarHistoricosSla() async {
    if (widget.controller.isBackendProtegido) return;
    final pendentes = widget.solicitacoes
        .map((s) => s.id)
        .where((id) => id.isNotEmpty && !_historicosCarregadosIds.contains(id))
        .toSet()
        .toList();
    if (pendentes.isEmpty) return;

    final seq = ++_historicoLoadSeq;
    const chunkSize = 6;
    var houveAtualizacao = false;

    for (var i = 0; i < pendentes.length; i += chunkSize) {
      if (!mounted || seq != _historicoLoadSeq) return;
      final end = (i + chunkSize < pendentes.length)
          ? i + chunkSize
          : pendentes.length;
      final lote = pendentes.sublist(i, end);
      final resultados = await Future.wait(
        lote.map((solId) async {
          try {
            final lista = await widget.controller
                .buscarHistoricoSolicitacao(solId)
                .timeout(const Duration(seconds: 10));
            return MapEntry<String, List<TaskApoioHistorico>?>(solId, lista);
          } catch (_) {
            return MapEntry<String, List<TaskApoioHistorico>?>(solId, null);
          }
        }),
      );
      if (!mounted || seq != _historicoLoadSeq) return;
      for (final entry in resultados) {
        _historicosCarregadosIds.add(entry.key);
        if (entry.value != null) {
          _historicos[entry.key] = entry.value!;
          houveAtualizacao = true;
        }
      }
    }

    if (houveAtualizacao && mounted && seq == _historicoLoadSeq) {
      setState(() {});
    }
  }

  Future<void> _exportarExcel(TaskApoioGerencialIndicadores ind) async {
    if (_exportandoExcel) return;
    setState(() => _exportandoExcel = true);

    try {
      final tiposMap = {
        for (final t in widget.controller.tiposAtivos) t.id: t.nome,
      };
      final bytes = TaskApoioExportService.gerarRelatorioExcelBytes(
        solicitacoesAutorizadas: widget.solicitacoes,
        situacoesPorSolicitacao: widget.situacoes,
        indicadores: ind,
        nomesUnidades: widget.controller.nomesUnidades,
        nomesTipos: tiposMap,
        filtrosAplicados: _perspectiva.label,
      );
      final filename = 'relatorio_apoios_gerencial_${_perspectiva.name}.xlsx';
      const mimeType =
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      final exporter = widget.onExportBytes;
      final result = exporter != null
          ? await exporter(
              bytes: Uint8List.fromList(bytes),
              filename: filename,
              mimeType: mimeType,
            )
          : await FileExportHelper.exportBytes(
              bytes: Uint8List.fromList(bytes),
              filename: filename,
              mimeType: mimeType,
            );
      if (!mounted) return;

      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Não foi possível exportar o relatório Excel (.xlsx). Tente novamente.',
            ),
            backgroundColor: context.tfColors.danger,
          ),
        );
        return;
      }

      final sufixo = result.browserDownloadRequested
          ? ' Download iniciado no navegador.'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Relatório Excel (.xlsx) gerado com sucesso (${(bytes.length / 1024).toStringAsFixed(1)} KB, 3 planilhas).$sufixo',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Não foi possível exportar o relatório Excel (.xlsx). Tente novamente.',
          ),
          backgroundColor: context.tfColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _exportandoExcel = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final isClaro = ThemeService.getCurrentTheme() == AppTheme.light;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final tiposMap = {
      for (final t in widget.controller.tiposAtivos) t.id: t.nome,
    };

    final ind = TaskApoioGerencialCalculator.calcular(
      solicitacoes: widget.solicitacoes,
      situacoesPorSolicitacao: widget.situacoes,
      tasksPorId: widget.controller.tasksConhecidas,
      historicoPorSolicitacao: _historicos,
      nomesUnidades: widget.controller.nomesUnidades,
      nomesTipos: tiposMap,
      divisaoAtualId: widget.divisaoAtualId,
      perspectiva: _perspectiva,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isClaroCompact = isClaro &&
            constraints.hasBoundedWidth &&
            constraints.maxWidth < TFBreakpoints.sm;
        final listPadding = isClaroCompact ? spacing.md : 16.0;
        final innerWidth = isClaroCompact
            ? (constraints.maxWidth - listPadding * 2)
                .clamp(0.0, double.infinity)
            : 0.0;

        final minKpiWidth = 156.0 * textScale.clamp(1.0, 1.6);
        final kpiCols = isClaroCompact
            ? ((innerWidth + spacing.sm) / (minKpiWidth + spacing.sm))
                .floor()
                .clamp(1, 3)
            : 1;
        final kpiWidth = isClaroCompact
            ? (kpiCols == 1
                ? innerWidth
                : ((innerWidth - spacing.sm * (kpiCols - 1)) / kpiCols)
                    .floorToDouble())
            : 170.0;

        final minMetricWidth = 190.0 * textScale.clamp(1.0, 1.6);
        final metricCols = isClaroCompact
            ? ((innerWidth + spacing.sm) / (minMetricWidth + spacing.sm))
                .floor()
                .clamp(1, 3)
            : 1;
        final metricWidth = isClaroCompact
            ? (metricCols == 1
                ? innerWidth
                : ((innerWidth - spacing.sm * (metricCols - 1)) / metricCols)
                    .floorToDouble())
            : 210.0;

        return ListView(
          padding: EdgeInsets.all(listPadding),
          children: [
            // Cabeçalho com perspectiva + exportar Excel
            if (isClaroCompact)
              _buildCabecalhoClaroCompact(colors, typo, spacing, radius, ind)
            else
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<TaskApoioGerencialPerspectiva>(
                    segments: TaskApoioGerencialPerspectiva.values
                        .map((p) => ButtonSegment(value: p, label: Text(p.label)))
                        .toList(),
                    selected: {_perspectiva},
                    onSelectionChanged: (v) =>
                        setState(() => _perspectiva = v.first),
                  ),
                  TFButton(
                    label: 'Exportar Excel (.xlsx)',
                    size: TFButtonSize.small,
                    variant: TFButtonVariant.secondary,
                    leadingIcon: Icons.download_outlined,
                    onPressed: _exportandoExcel ? null : () => _exportarExcel(ind),
                  ),
                ],
              ),
            SizedBox(height: isClaroCompact ? spacing.lg : 16),

            // Indicadores gerenciais obrigatórios (clicáveis)
            Text(
              'Indicadores Operacionais (clique para detalhar)',
              style: typo.cardTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: isClaroCompact ? spacing.sm : 8),
            Wrap(
              spacing: isClaroCompact ? spacing.sm : 10,
              runSpacing: isClaroCompact ? spacing.sm : 10,
              children: [
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Total solicitações',
                  '${ind.totalSolicitacoes}',
                  'solicitações',
                  colors.primary,
                  'todos',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Aguardando resposta',
                  '${ind.aguardandoResposta}',
                  'solicitações',
                  colors.warning,
                  'pendentes',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Em negociação',
                  '${ind.emNegociacao}',
                  'contrapropostas',
                  colors.info,
                  'contrapropostas',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Aceitas s/ prog.',
                  '${ind.aceitasSemProgramacao}',
                  'solicitações',
                  colors.warning,
                  'aceitosSemProg',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Parciais',
                  '${ind.parcialmenteProgramados}',
                  'solicitações',
                  colors.warning,
                  'parciais',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Programados compatíveis',
                  '${ind.programadosCompativeis}',
                  'solicitações',
                  colors.success,
                  'todos',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Essenciais em risco',
                  '${ind.essenciaisEmRisco}',
                  'solicitações',
                  colors.danger,
                  'emRisco',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Recursos pendentes',
                  '${ind.recursosPendentes}',
                  'solicitações',
                  colors.warning,
                  'recPendentes',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Reconfirmação pendente',
                  '${ind.reconfirmacaoPendente}',
                  'solicitações',
                  colors.warning,
                  'emRisco',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Prazo ultrapassado',
                  '${ind.prazoUltrapassado}',
                  'solicitações',
                  colors.danger,
                  'pendentes',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Atividades afetadas',
                  '${ind.atividadesPrincipaisAfetadas}',
                  'atividades',
                  colors.danger,
                  'emRisco',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
                _kpiTile(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Concluídos',
                  '${ind.concluidos}',
                  'solicitações',
                  colors.success,
                  'todos',
                  isClaroCompact: isClaroCompact,
                  width: kpiWidth,
                  compactRow: kpiCols == 1,
                ),
              ],
            ),
            SizedBox(height: isClaroCompact ? spacing.xl : 20),

            // Indicadores de desempenho entre unidades
            Text(
              'Desempenho entre Unidades',
              style: typo.cardTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: isClaroCompact ? spacing.sm : 8),
            Wrap(
              spacing: isClaroCompact ? spacing.sm : 10,
              runSpacing: isClaroCompact ? spacing.sm : 10,
              children: [
                _metricCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Cobertura temporal média',
                  ind.coberturaTemporalMediaPercent != null
                      ? '${ind.coberturaTemporalMediaPercent!.toStringAsFixed(1)}%'
                      : 'Sem dados suficientes',
                  isClaroCompact: isClaroCompact,
                  width: metricWidth,
                ),
                _metricCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Tempo médio 1ª resposta',
                  ind.tempoMedioPrimeiraRespostaHoras != null
                      ? '${ind.tempoMedioPrimeiraRespostaHoras!.toStringAsFixed(1)} h'
                      : 'Sem dados suficientes',
                  isClaroCompact: isClaroCompact,
                  width: metricWidth,
                ),
                _metricCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Taxa de resposta no prazo',
                  ind.taxaRespostaNoPrazoPercent != null
                      ? '${ind.taxaRespostaNoPrazoPercent!.toStringAsFixed(1)}%'
                      : 'Sem dados suficientes',
                  isClaroCompact: isClaroCompact,
                  width: metricWidth,
                ),
                _metricCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Taxa de atendimento no prazo',
                  ind.taxaAtendimentoNoPrazoPercent != null
                      ? '${ind.taxaAtendimentoNoPrazoPercent!.toStringAsFixed(1)}%'
                      : 'Sem dados suficientes',
                  isClaroCompact: isClaroCompact,
                  width: metricWidth,
                ),
                _metricCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Reprogramações registradas',
                  '${ind.totalReprogramacoes}',
                  isClaroCompact: isClaroCompact,
                  width: metricWidth,
                ),
              ],
            ),
            SizedBox(height: isClaroCompact ? spacing.xl : 20),

            // Distribuição da demanda por Unidade e Tipo
            LayoutBuilder(
              builder: (_, distConstraints) {
                final col2 = distConstraints.maxWidth > 760;
                final cardUnidades = _buildDistribuicaoCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Distribuição por Unidade',
                  ind.distribuicaoPorUnidade,
                  isClaroCompact: isClaroCompact,
                );
                final cardTipos = _buildDistribuicaoCard(
                  colors,
                  typo,
                  spacing,
                  radius,
                  'Demanda por Tipo de Apoio',
                  ind.distribuicaoPorTipo,
                  isClaroCompact: isClaroCompact,
                );
                if (col2) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cardUnidades),
                      const SizedBox(width: 12),
                      Expanded(child: cardTipos),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: isClaroCompact
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    cardUnidades,
                    SizedBox(height: isClaroCompact ? spacing.md : 12),
                    cardTipos,
                  ],
                );
              },
            ),
            SizedBox(height: isClaroCompact ? spacing.xl : 20),

            // Visão de Reunião Semanal de Programação
            Text(
              'Reunião Semanal de Programação — Pendências e Providências (${ind.itensReuniaoSemanal.length})',
              style: typo.cardTitle.copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: isClaroCompact ? spacing.sm : 8),
            if (ind.itensReuniaoSemanal.isEmpty)
              TFCard(
                padding: EdgeInsets.all(isClaroCompact ? spacing.md : 16),
                child: Text(
                  'Nenhuma pendência operacional aberta para a perspectiva selecionada.',
                  style: typo.bodySmall.copyWith(color: colors.textSecondary),
                ),
              )
            else
              ...ind.itensReuniaoSemanal.map(
                (item) => _buildReuniaoItemCard(
                  context,
                  colors,
                  typo,
                  spacing,
                  radius,
                  item,
                  isClaroCompact: isClaroCompact,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCabecalhoClaroCompact(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    TaskApoioGerencialIndicadores ind,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TFCard(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Perspectiva',
                style: typo.labelMedium.copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: TaskApoioGerencialPerspectiva.values
                    .map(
                      (p) => _buildPerspectivaChipClaro(
                        colors,
                        typo,
                        spacing,
                        radius,
                        p,
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.sm),
        TFButton(
          label: 'Exportar Excel (.xlsx)',
          size: TFButtonSize.medium,
          variant: TFButtonVariant.secondary,
          leadingIcon: Icons.download_outlined,
          fullWidth: true,
          onPressed: _exportandoExcel ? null : () => _exportarExcel(ind),
        ),
      ],
    );
  }

  Widget _buildPerspectivaChipClaro(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    TaskApoioGerencialPerspectiva perspectiva,
  ) {
    final selected = _perspectiva == perspectiva;
    return Semantics(
      button: true,
      selected: selected,
      label: perspectiva.label,
      child: Material(
        color: selected ? colors.primary : colors.surfaceSecondary,
        borderRadius: radius.borderSm,
        child: InkWell(
          borderRadius: radius.borderSm,
          onTap: () => setState(() => _perspectiva = perspectiva),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              decoration: BoxDecoration(
                borderRadius: radius.borderSm,
                border: Border.all(
                  color: selected ? colors.primary : colors.borderDefault,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(
                      Icons.check,
                      size: 16,
                      color: colors.primaryForeground,
                    ),
                    SizedBox(width: spacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      perspectiva.label,
                      style: typo.labelMedium.copyWith(
                        color: selected
                            ? colors.primaryForeground
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  (Color, Color, Color) _kpiBadgePaletteClaro(
    TFSemanticColors colors,
    Color cor,
  ) {
    if (cor == colors.danger) {
      return (colors.dangerBackground, colors.textPrimary, colors.danger);
    }
    if (cor == colors.warning) {
      return (
        colors.warningBackground,
        colors.warningForeground,
        colors.warning,
      );
    }
    if (cor == colors.success) {
      return (colors.successBackground, colors.textPrimary, colors.success);
    }
    return (colors.infoBackground, colors.textPrimary, colors.primary);
  }

  Widget _buildReuniaoItemCard(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    TaskApoioItemReuniaoSemanal item, {
    required bool isClaroCompact,
  }) {
    final s = item.solicitacao;
    final taskPrincipal = s.taskSolicitanteId != null
        ? widget.controller.tasksConhecidas[s.taskSolicitanteId!]
        : null;

    if (!isClaroCompact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TFCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s.taskSolicitanteTituloSnapshot} → ${s.descricao}',
                      style: typo.labelMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (taskPrincipal != null)
                    TextButton.icon(
                      onPressed: () => GanttIntegradoDialog.abrir(
                        context,
                        controller: widget.controller,
                        atividadePrincipal: taskPrincipal,
                        usuarioAtualId: widget.usuarioAtualId,
                        usuarioAtualNome: widget.usuarioAtualNome,
                        onAbrirAtividade: widget.onAbrirAtividade,
                      ),
                      icon: const Icon(Icons.view_timeline_outlined, size: 16),
                      label: const Text('Gantt Integrado'),
                    ),
                ],
              ),
              Text(
                'Responsável: ${item.unidadeResponsavelNome} • Necessário: ${_fmtData.format(s.dataInicioSolicitada)}',
                style: typo.labelSmall.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                'Providência: ${item.providenciaSugerida}',
                style: typo.bodySmall.copyWith(color: colors.warning),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${s.taskSolicitanteTituloSnapshot} → ${s.descricao}',
              style: typo.labelMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            Text(
              'Responsável: ${item.unidadeResponsavelNome} • Necessário: ${_fmtData.format(s.dataInicioSolicitada)}',
              style: typo.caption.copyWith(color: colors.textSecondary),
            ),
            SizedBox(height: spacing.sm),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.warningBackground,
                borderRadius: radius.borderSm,
                border: Border.all(
                  color: colors.warning.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                'Providência: ${item.providenciaSugerida}',
                style: typo.bodySmall.copyWith(
                  color: colors.warningForeground,
                ),
              ),
            ),
            if (taskPrincipal != null) ...[
              SizedBox(height: spacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    textStyle: typo.labelMedium,
                    side: BorderSide(color: colors.borderDefault),
                    shape: RoundedRectangleBorder(
                      borderRadius: radius.borderSm,
                    ),
                    minimumSize: const Size(0, 44),
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.md,
                      vertical: spacing.sm,
                    ),
                  ),
                  onPressed: () => GanttIntegradoDialog.abrir(
                    context,
                    controller: widget.controller,
                    atividadePrincipal: taskPrincipal,
                    usuarioAtualId: widget.usuarioAtualId,
                    usuarioAtualNome: widget.usuarioAtualNome,
                    onAbrirAtividade: widget.onAbrirAtividade,
                  ),
                  icon: const Icon(Icons.view_timeline_outlined, size: 16),
                  label: const Text('Gantt Integrado'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _kpiTile(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    String titulo,
    String valor,
    String unidade,
    Color cor,
    String filtroChave, {
    required bool isClaroCompact,
    required double width,
    required bool compactRow,
  }) {
    if (!isClaroCompact) {
      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: widget.onSelecionarIndicador == null
            ? null
            : () => widget.onSelecionarIndicador!(filtroChave),
        child: Container(
          width: 170,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cor.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                valor,
                style: typo.sectionTitle.copyWith(color: cor),
              ),
              const SizedBox(height: 2),
              Text(
                titulo,
                style: typo.labelSmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                unidade,
                style: typo.labelSmall.copyWith(
                  color: colors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final (badgeBg, badgeFg, accent) = _kpiBadgePaletteClaro(colors, cor);
    return Material(
      color: colors.surface,
      borderRadius: radius.borderMd,
      child: InkWell(
        borderRadius: radius.borderMd,
        onTap: widget.onSelecionarIndicador == null
            ? null
            : () => widget.onSelecionarIndicador!(filtroChave),
        child: Container(
          width: width,
          constraints: const BoxConstraints(minHeight: 56),
          padding: EdgeInsets.all(spacing.md),
          decoration: BoxDecoration(
            borderRadius: radius.borderMd,
            border: Border.all(color: accent.withValues(alpha: 0.4)),
          ),
          child: compactRow
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 4,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: radius.borderFull,
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            titulo,
                            style: typo.labelMedium.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            unidade,
                            style: typo.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Container(
                      constraints: const BoxConstraints(minWidth: 44),
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.md,
                        vertical: spacing.xs,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: radius.borderSm,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        valor,
                        style: typo.sectionTitle.copyWith(color: badgeFg),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: radius.borderXs,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        valor,
                        style: typo.sectionTitle.copyWith(color: badgeFg),
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      titulo,
                      style: typo.labelMedium.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      unidade,
                      style: typo.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _metricCard(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    String label,
    String valor, {
    required bool isClaroCompact,
    required double width,
  }) {
    if (!isClaroCompact) {
      return Container(
        width: 210,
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
              label,
              style: typo.labelSmall.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              valor,
              style: typo.cardTitle.copyWith(color: colors.textPrimary),
            ),
          ],
        ),
      );
    }

    return Container(
      width: width,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius.borderMd,
        border: Border.all(color: colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: typo.labelMedium.copyWith(color: colors.textSecondary),
          ),
          SizedBox(height: spacing.xs),
          Text(
            valor,
            style: typo.cardTitle.copyWith(color: colors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildDistribuicaoCard(
    TFSemanticColors colors,
    TFTypography typo,
    TFSpacing spacing,
    TFRadius radius,
    String titulo,
    List<TaskApoioDistribuicaoItem> itens, {
    required bool isClaroCompact,
  }) {
    if (!isClaroCompact) {
      return TFCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: typo.labelMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (itens.isEmpty)
              Text(
                'Sem dados para distribuição.',
                style: typo.bodySmall.copyWith(color: colors.textSecondary),
              )
            else
              ...itens.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.nome,
                          style: typo.bodySmall.copyWith(color: colors.textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${item.totalSolicitacoes} sol. (${item.pendentesOuRisco} risco/pend.)',
                        style: typo.labelSmall
                            .copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: typo.labelMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.sm),
          if (itens.isEmpty)
            Text(
              'Sem dados para distribuição.',
              style: typo.bodySmall.copyWith(color: colors.textSecondary),
            )
          else
            for (var i = 0; i < itens.length; i++) ...[
              if (i > 0) Divider(height: spacing.md, color: colors.borderSubtle),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itens[i].nome,
                    style: typo.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: itens[i].pendentesOuRisco > 0
                          ? colors.warningBackground
                          : colors.surfaceSecondary,
                      borderRadius: radius.borderXs,
                    ),
                    child: Text(
                      '${itens[i].totalSolicitacoes} sol. (${itens[i].pendentesOuRisco} risco/pend.)',
                      style: typo.labelSmall.copyWith(
                        color: itens[i].pendentesOuRisco > 0
                            ? colors.warningForeground
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}
