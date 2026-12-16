import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:excel/excel.dart' hide Border;
import '../design_system/taskflow_design_system.dart';
import '../utils/file_export_helper.dart';
import '../utils/platform_utils.dart' as platform;
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/task.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Tipos auxiliares
// ─────────────────────────────────────────────────────────────────────────────

/// Dados mínimos de uma tarefa para o relatório.
/// Pode ser populado a partir de um Task completo (widget.tasks)
/// ou diretamente de um tarefaMap retornado pelo banco.
class _TaskData {
  final String id;
  final String tarefa;
  final String status;
  final String coordenador;
  final List<String> executores;
  final String executor;
  final DateTime? dataInicio;
  final DateTime? dataFim;

  _TaskData({
    required this.id,
    required this.tarefa,
    required this.status,
    required this.coordenador,
    required this.executores,
    required this.executor,
    this.dataInicio,
    this.dataFim,
  });
}

class _NotaRow {
  final NotaSAP nota;
  final _TaskData task;
  _NotaRow(this.nota, this.task);
}

class _OrdemRow {
  final Ordem ordem;
  final _TaskData task;
  _OrdemRow(this.ordem, this.task);
}


// ─────────────────────────────────────────────────────────────────────────────
// Widget principal
// ─────────────────────────────────────────────────────────────────────────────

class ActivityReportView extends StatefulWidget {
  final List<Task> tasks;
  final DateTime startDate;
  final DateTime endDate;
  final NotaSAPService notaSapService;
  final OrdemService ordemService;

  const ActivityReportView({
    super.key,
    required this.tasks,
    required this.startDate,
    required this.endDate,
    required this.notaSapService,
    required this.ordemService,
  });

  @override
  State<ActivityReportView> createState() => _ActivityReportViewState();
}

class _ActivityReportViewState extends State<ActivityReportView> {
  bool _isLoading = true;
  bool _isExportingExcel = false;
  int _loadSeq = 0;
  String? _error;
  List<_NotaRow> _notaRows = [];
  List<_OrdemRow> _ordemRows = [];
  String _debugInfo = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(ActivityReportView old) {
    super.didUpdateWidget(old);
    final tasksChanged = old.tasks.length != widget.tasks.length ||
        !_areListsEqual(old.tasks, widget.tasks);

    if (old.startDate != widget.startDate ||
        old.endDate != widget.endDate ||
        tasksChanged) {
      _loadData();
    }
  }

  bool _areListsEqual(List<Task> a, List<Task> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  // ── Carrega dados em paralelo ──────────────────────────────────────────────
  Future<void> _loadData() async {
    final seq = ++_loadSeq;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Map de taskId → Task para enriquecer com executor/coordenador (quando disponível)
      final taskMap = {for (final t in widget.tasks) t.id: t};

      // Busca notas e ordens em paralelo direto do banco
      final notasFuture = widget.notaSapService.getNotasProgramadas();
      final ordensFuture = widget.ordemService.getOrdensProgramadas();
      final notasProgramadas = await notasFuture;
      final ordensProgramadas = await ordensFuture;
      if (!mounted || seq != _loadSeq) return;

      // Helper: verifica se a tarefa se sobrepõe ao período selecionado
      bool overlapsPeriod(Map<String, dynamic> tarefaMap) {
        final inicioStr = tarefaMap['data_inicio']?.toString();
        final fimStr = tarefaMap['data_fim']?.toString();
        if (inicioStr == null || fimStr == null) return false;
        final inicio = DateTime.tryParse(inicioStr);
        final fim = DateTime.tryParse(fimStr);
        if (inicio == null || fim == null) return false;
        // Sobreposição: início da tarefa ≤ fim do período E fim da tarefa ≥ início do período
        return !inicio.isAfter(widget.endDate) && !fim.isBefore(widget.startDate);
      }

      // Helper: extrai dados da tarefa do tarefaMap (banco) e filtra baseando-se nas tarefas ativas
      _TaskData? buildTaskData(Map<String, dynamic> tarefaMap) {
        final taskId = tarefaMap['id']?.toString();
        if (taskId == null) return null;
        final task = taskMap[taskId];
        
        // Se a tarefa associada não faz parte das tarefas filtradas, ignoramos esta nota/ordem.
        if (task == null) return null;
        
        return _TaskData(
          id: taskId,
          tarefa: task.tarefa,
          status: task.status,
          coordenador: task.coordenador,
          executores: task.executores,
          executor: task.executor,
          dataInicio: task.dataInicio,
          dataFim: task.dataFim,
        );
      }

      // ── Notas ─────────────────────────────────────────────────────────────
      final notaRows = <_NotaRow>[];
      int notasRaw = 0, notasSemTarefa = 0, notasForaPeriodo = 0, notasSemNota = 0;
      for (final item in notasProgramadas) {
        notasRaw++;
        final tarefaMap = item['tarefa'] as Map<String, dynamic>?;
        if (tarefaMap == null) { notasSemTarefa++; continue; }
        if (!overlapsPeriod(tarefaMap)) { notasForaPeriodo++; continue; }
        final nota = item['nota'] as NotaSAP?;
        if (nota == null) { notasSemNota++; continue; }
        final taskData = buildTaskData(tarefaMap);
        if (taskData == null) continue;
        notaRows.add(_NotaRow(nota, taskData));
      }

      // ── Ordens ────────────────────────────────────────────────────────────
      final ordemRows = <_OrdemRow>[];
      int ordensRaw = 0, ordensSemTarefa = 0, ordensForaPeriodo = 0;
      final seenPairs = <String>{};
      for (final item in ordensProgramadas) {
        ordensRaw++;
        final tarefaMap = item['tarefa'] as Map<String, dynamic>?;
        if (tarefaMap == null) { ordensSemTarefa++; continue; }
        if (!overlapsPeriod(tarefaMap)) { ordensForaPeriodo++; continue; }
        final ordem = item['ordem'] as Ordem?;
        if (ordem == null) continue;
        final taskData = buildTaskData(tarefaMap);
        if (taskData == null) continue;
        final pairKey = '${ordem.id}_${taskData.id}';
        if (seenPairs.contains(pairKey)) continue;
        seenPairs.add(pairKey);
        ordemRows.add(_OrdemRow(ordem, taskData));
      }

      final debug = 'NOTAS: $notasRaw brutos | sem tarefa: $notasSemTarefa | fora período: $notasForaPeriodo | sem nota: $notasSemNota | resultado: ${notaRows.length}\n'
                   'ORDENS: $ordensRaw brutos | sem tarefa: $ordensSemTarefa | fora período: $ordensForaPeriodo | resultado: ${ordemRows.length}\n'
                   'Período: ${widget.startDate.toIso8601String()} → ${widget.endDate.toIso8601String()}';
      debugPrint('[REPORT DEBUG] $debug');

      // Ordenar por número de nota/ordem
      notaRows.sort((a, b) => a.nota.nota.compareTo(b.nota.nota));
      ordemRows.sort((a, b) => a.ordem.ordem.compareTo(b.ordem.ordem));

      if (mounted && seq == _loadSeq) {
        setState(() {
          _notaRows = notaRows;
          _ordemRows = ordemRows;
          _debugInfo = debug;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && seq == _loadSeq) {
        setState(() {
          _error = 'Erro ao carregar dados: $e';
          _isLoading = false;
        });
      }
    }
  }

  // ── Formatação de data ─────────────────────────────────────────────────────
  String _fmtDate(DateTime? d) {
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _fmtPeriod() =>
      '${_fmtDate(widget.startDate)} a ${_fmtDate(widget.endDate)}';

  String _fmtNow() {
    final n = DateTime.now();
    return '${_fmtDate(n)} às ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  String _executores(_TaskData t) {
    if (t.executores.isNotEmpty) return t.executores.join(', ');
    if (t.executor.isNotEmpty) return t.executor;
    return '—';
  }

  // ── Ação de impressão ─────────────────────────────────────────────────────
  void _print() {
    final notasHeaders = [
      '#', 'Nota', 'Tipo', 'Descrição', 'Local Instalação', 'Sala',
      'Prioridade', 'Status Nota', 'Atividade', 'Status Ativ.',
      'Executor(es)', 'Coordenador', 'Início', 'Fim', 'Observação'
    ];
    final notasData = _notaRows.asMap().entries.map((e) {
      final idx = e.key + 1;
      final row = e.value;
      final n = row.nota;
      final t = row.task;
      return [
        '$idx',
        n.nota,
        n.tipo ?? '-',
        n.descricao ?? '-',
        n.localInstalacao ?? '-',
        n.sala ?? '-',
        n.textPrioridade ?? '-',
        n.statusSistema ?? '-',
        t.tarefa,
        t.status.isNotEmpty ? t.status : '-',
        _executores(t),
        t.coordenador.isNotEmpty ? t.coordenador : '-',
        _fmtDate(t.dataInicio),
        _fmtDate(t.dataFim),
        '', // Coluna Observação vazia para anotações manuais
      ];
    }).toList();

    final ordensHeaders = [
      '#', 'Ordem', 'Tipo', 'Texto Breve', 'Local Instalação', 'Sala',
      'Status Sistema', 'GPM', 'Atividade', 'Executor(es)',
      'Coordenador', 'Início', 'Fim', 'Observação'
    ];
    final ordensData = _ordemRows.asMap().entries.map((e) {
      final idx = e.key + 1;
      final row = e.value;
      final o = row.ordem;
      final t = row.task;
      return [
        '$idx',
        o.ordem,
        o.tipo ?? '-',
        o.textoBreve ?? '-',
        o.localInstalacao ?? '-',
        o.sala ?? '-',
        o.statusSistema ?? '-',
        o.gpm ?? '-',
        t.tarefa,
        _executores(t),
        t.coordenador.isNotEmpty ? t.coordenador : '-',
        _fmtDate(t.dataInicio),
        _fmtDate(t.dataFim),
        '', // Coluna Observação vazia para anotações manuais
      ];
    }).toList();

    try {
      platform.printReport(
        title: 'Relatório de Atividades - ${_fmtPeriod()}',
        period: _fmtPeriod(),
        emission: _fmtNow(),
        notasHeaders: notasHeaders,
        notasData: notasData,
        ordensHeaders: ordensHeaders,
        ordensData: ordensData,
      );
    } catch (e) {
      debugPrint('[ActivityReportView] Falha ao imprimir relatório: $e');
      if (!mounted) return;
      final colors = context.tfColors;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Não foi possível iniciar a impressão do relatório.',
          ),
          backgroundColor: colors.danger,
        ),
      );
    }
  }

  // ── Ação de exportar Excel ────────────────────────────────────────────────
  Future<void> _exportExcel() async {
    if (_isExportingExcel) return;

    setState(() => _isExportingExcel = true);

    try {
      final excel = Excel.createExcel();
      excel.delete('Sheet1');

      final headerStyleNotas = CellStyle(
        bold: true,
        backgroundColorHex: '#1E3A5F',
        fontColorHex: '#FFFFFF',
      );

      final headerStyleOrdens = CellStyle(
        bold: true,
        backgroundColorHex: '#0D5C75',
        fontColorHex: '#FFFFFF',
      );

      // ── Aba 1: Notas SAP ──
      final sheetNotas = excel['Notas SAP'];
      final notasHeaders = [
        '#', 'Nota', 'Tipo', 'Descrição', 'Local Instalação', 'Sala',
        'Prioridade', 'Status Nota', 'Atividade', 'Status Ativ.',
        'Executor(es)', 'Coordenador', 'Início', 'Fim', 'Observação'
      ];

      for (int i = 0; i < notasHeaders.length; i++) {
        final cell = sheetNotas.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = notasHeaders[i];
        cell.cellStyle = headerStyleNotas;
      }

      for (int row = 0; row < _notaRows.length; row++) {
        final r = _notaRows[row];
        final n = r.nota;
        final t = r.task;
        final data = [
          '${row + 1}',
          n.nota,
          n.tipo ?? '',
          n.descricao ?? '',
          n.localInstalacao ?? '',
          n.sala ?? '',
          n.textPrioridade ?? '',
          n.statusSistema ?? '',
          t.tarefa,
          t.status,
          _executores(t),
          t.coordenador,
          _fmtDate(t.dataInicio),
          _fmtDate(t.dataFim),
          '',
        ];

        for (int col = 0; col < data.length; col++) {
          final cell = sheetNotas.cell(
            CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row + 1),
          );
          cell.value = data[col];
        }
      }

      // ── Aba 2: Ordens SAP ──
      final sheetOrdens = excel['Ordens SAP'];
      final ordensHeaders = [
        '#', 'Ordem', 'Tipo', 'Texto Breve', 'Local Instalação', 'Sala',
        'Status Sistema', 'GPM', 'Atividade', 'Executor(es)',
        'Coordenador', 'Início', 'Fim', 'Observação'
      ];

      for (int i = 0; i < ordensHeaders.length; i++) {
        final cell = sheetOrdens.cell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
        );
        cell.value = ordensHeaders[i];
        cell.cellStyle = headerStyleOrdens;
      }

      for (int row = 0; row < _ordemRows.length; row++) {
        final r = _ordemRows[row];
        final o = r.ordem;
        final t = r.task;
        final data = [
          '${row + 1}',
          o.ordem,
          o.tipo ?? '',
          o.textoBreve ?? '',
          o.localInstalacao ?? '',
          o.sala ?? '',
          o.statusSistema ?? '',
          o.gpm ?? '',
          t.tarefa,
          _executores(t),
          t.coordenador,
          _fmtDate(t.dataInicio),
          _fmtDate(t.dataFim),
          '',
        ];

        for (int col = 0; col < data.length; col++) {
          final cell = sheetOrdens.cell(
            CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row + 1),
          );
          cell.value = data[col];
        }
      }

      final bytes = excel.encode();
      if (bytes == null) {
        throw Exception('Falha ao codificar dados para a planilha Excel.');
      }

      final now = DateTime.now();
      final nowStr =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final filename = 'relatorio_atividades_$nowStr.xlsx';

      final result = await FileExportHelper.exportBytes(
        bytes: Uint8List.fromList(bytes),
        filename: filename,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        subject: 'Relatório de Atividades Programadas (Excel)',
      );

      if (!mounted) return;

      if (result.success) {
        await FileExportHelper.showExportSuccessDialog(
          context,
          result,
          itemsCount: _notaRows.length + _ordemRows.length,
          formatName: 'Excel (.xlsx)',
        );
      } else {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Erro ao exportar Excel: ${result.errorMessage ?? 'Falha desconhecida'}'),
            backgroundColor: colors.danger,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('[ActivityReportView] Falha ao exportar Excel: $e');
      if (mounted) {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível exportar para Excel.'),
            backgroundColor: colors.danger,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingExcel = false);
      }
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Constantes da folha de impressão A4 paisagem (tinta sobre papel branco)
  // ─────────────────────────────────────────────────────────────────────────
  static const double _narrowToolbarBreakpoint = 920.0;
  static const double _narrowSheetBreakpoint = 600.0;
  static const Color _printInkPrimary = Color(0xFF0F172A);
  static const Color _printInkSecondary = Color(0xFF334155);
  static const Color _printInkMuted = Color(0xFF475569);
  static const Color _printDividerColor = Color(0xFFCBD5E1);
  static const Color _printNotasAccent = Color(0xFF1E3A5F);
  static const Color _printOrdensAccent = Color(0xFF0D5C75);

  // ─────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // ── Toolbar (não imprime) ────────────────────────────────────────
          _buildToolbar(context),
          // ── Conteúdo do relatório ────────────────────────────────────────
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _error != null
                    ? _buildErrorState(context)
                    : _buildReportBody(context),
          ),
        ],
      ),
    );
  }

  TFButtonSize _resolveButtonSize(BuildContext context) {
    return context.tfDensity.mode == TFDensityMode.dense
        ? TFButtonSize.small
        : TFButtonSize.medium;
  }

  /// Envolve o [TFButton] para garantir ativação por teclado (Enter / Espaço)
  /// sem alterar o componente compartilhado do TFDS.
  Widget _buildKeyboardActionButton({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    required TFButtonVariant variant,
    required TFButtonSize size,
    IconData? leadingIcon,
    bool loading = false,
    String? semanticLabel,
  }) {
    final isEnabled = onPressed != null && !loading;

    return Actions(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            if (isEnabled) {
              onPressed();
            }
            return null;
          },
        ),
      },
      child: TFButton(
        key: key,
        label: label,
        onPressed: onPressed,
        variant: variant,
        size: size,
        leadingIcon: leadingIcon,
        loading: loading,
        semanticLabel: semanticLabel,
      ),
    );
  }

  Widget _buildLoadingState() {
    return Semantics(
      liveRegion: true,
      label: 'Carregando relatório de atividades',
      child: const TFLoading(
        key: ValueKey('activity-report-loading'),
        mode: TFLoadingMode.page,
        message: 'Carregando relatório de atividades...',
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    final spacing = context.tfSpacing;

    return Semantics(
      liveRegion: true,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(spacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TFCard(
              key: const ValueKey('activity-report-error-state'),
              child: TFEmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Não foi possível carregar o relatório',
                description: _error!,
                action: _buildKeyboardActionButton(
                  key: const ValueKey('activity-report-retry-button'),
                  label: 'Tentar novamente',
                  leadingIcon: Icons.refresh_rounded,
                  variant: TFButtonVariant.primary,
                  size: _resolveButtonSize(context),
                  onPressed: _loadData,
                  semanticLabel: 'Tentar carregar o relatório novamente',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final density = context.tfDensity;
    final isDark = theme.brightness == Brightness.dark;

    final navySurface = theme.appBarTheme.backgroundColor ?? TFPrimitiveColors.navy800;
    final navyForeground = theme.appBarTheme.foregroundColor ?? Colors.white;
    final badgeDimension = density.mode == TFDensityMode.dense ? 32.0 : 36.0;
    final titleStyle = (density.mode == TFDensityMode.dense
            ? typography.cardTitle
            : typography.sectionTitle)
        .copyWith(color: colors.textPrimary);

    return Material(
      key: const ValueKey('activity-report-toolbar'),
      color: colors.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: borders.sideSubtle(colors.borderSubtle),
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: density.horizontalPadding,
          vertical: density.verticalPadding,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < _narrowToolbarBreakpoint;

            final titleHeader = Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: badgeDimension,
                  height: badgeDimension,
                  decoration: BoxDecoration(
                    color: navySurface,
                    borderRadius: TFRadius.borderRadiusSm,
                    border: isDark ? borders.allSubtle(colors.borderDefault) : null,
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    color: navyForeground,
                    size: 18,
                  ),
                ),
                SizedBox(width: spacing.md),
                Flexible(
                  child: Text(
                    'Relatório do Período — ${_fmtPeriod()}',
                    style: titleStyle,
                    maxLines: isNarrow ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            );

            final countersWidget = _buildToolbarCounters(context);
            final commandsWidget = _buildToolbarCommands(
              context,
              isNarrow: isNarrow,
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isNarrow)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: titleHeader),
                      SizedBox(width: spacing.md),
                      countersWidget,
                      SizedBox(width: spacing.md),
                      commandsWidget,
                    ],
                  )
                else ...[
                  titleHeader,
                  SizedBox(height: spacing.sm),
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      countersWidget,
                      commandsWidget,
                    ],
                  ),
                ],
                // ── Debug info (apenas em modo debug / diagnóstico) ────────
                if (kDebugMode && _debugInfo.isNotEmpty && !_isLoading)
                  Padding(
                    padding: EdgeInsets.only(top: spacing.sm),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: TFRadius.borderRadiusXs,
                        border: borders.allSubtle(colors.borderSubtle),
                      ),
                      child: Text(
                        _debugInfo,
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildToolbarCounters(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isCompactBadge = context.tfDensity.mode == TFDensityMode.dense;

    if (_isLoading) {
      return Semantics(
        liveRegion: true,
        child: Row(
          key: const ValueKey('activity-report-counters'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const TFLoading(mode: TFLoadingMode.inline),
            SizedBox(width: spacing.sm),
            Flexible(
              child: Text(
                'Carregando registros...',
                overflow: TextOverflow.ellipsis,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Wrap(
        key: const ValueKey('activity-report-counters'),
        spacing: spacing.xs,
        runSpacing: spacing.xs,
        children: [
          TFStatusBadge(
            label: 'Falha ao carregar',
            severity: TFStatusSeverity.danger,
            icon: Icons.error_outline_rounded,
            compact: isCompactBadge,
          ),
        ],
      );
    }

    return Wrap(
      key: const ValueKey('activity-report-counters'),
      spacing: spacing.sm,
      runSpacing: spacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TFStatusBadge(
          label: '${_notaRows.length} nota${_notaRows.length != 1 ? 's' : ''}',
          severity: TFStatusSeverity.neutral,
          icon: Icons.description_outlined,
          compact: isCompactBadge,
          tooltip: 'Notas SAP programadas no período',
        ),
        TFStatusBadge(
          label: '${_ordemRows.length} ${_ordemRows.length == 1 ? 'ordem' : 'ordens'}',
          severity: TFStatusSeverity.neutral,
          icon: Icons.assignment_outlined,
          compact: isCompactBadge,
          tooltip: 'Ordens SAP programadas no período',
        ),
      ],
    );
  }

  Widget _buildToolbarCommands(
    BuildContext context, {
    required bool isNarrow,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final buttonSize = _resolveButtonSize(context);
    final canExecute = !_isLoading && _error == null;

    final commands = Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildKeyboardActionButton(
          key: const ValueKey('activity-report-export-excel-button'),
          label: _isExportingExcel ? 'Exportando...' : 'Exportar Excel',
          leadingIcon: Icons.table_chart_outlined,
          loading: _isExportingExcel,
          variant: TFButtonVariant.secondary,
          size: buttonSize,
          onPressed: (canExecute && !_isExportingExcel) ? _exportExcel : null,
          semanticLabel: _isExportingExcel
              ? 'Exportando relatório para Excel'
              : 'Exportar Excel',
        ),
        _buildKeyboardActionButton(
          key: const ValueKey('activity-report-print-pdf-button'),
          label: 'Imprimir / Salvar PDF',
          leadingIcon: Icons.print_outlined,
          variant: TFButtonVariant.primary,
          size: buttonSize,
          onPressed: canExecute ? _print : null,
          semanticLabel: 'Imprimir / Salvar PDF',
        ),
      ],
    );

    if (!isNarrow) {
      return KeyedSubtree(
        key: const ValueKey('activity-report-command-group'),
        child: commands,
      );
    }

    return Container(
      key: const ValueKey('activity-report-command-group'),
      padding: EdgeInsets.all(spacing.xs),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
        border: borders.allSubtle(colors.borderSubtle),
      ),
      child: commands,
    );
  }

  Widget _buildReportBody(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final elevation = context.tfElevation;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrowSurface = constraints.maxWidth < _narrowSheetBreakpoint;
        final outerPadding = isNarrowSurface ? spacing.md : spacing.xxl;
        final sheetPadding = isNarrowSurface ? spacing.lg : spacing.xxl;

        return SingleChildScrollView(
          key: const ValueKey('activity-report-external-surface'),
          padding: EdgeInsets.all(outerPadding),
          child: Center(
            child: ConstrainedBox(
              // ~1123px ≈ A4 landscape @ 96dpi
              constraints: const BoxConstraints(maxWidth: 1123),
              child: Container(
                key: const ValueKey('taskflow-report-root'),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: TFRadius.borderRadiusSm,
                  border: borders.allSubtle(colors.borderSubtle),
                  boxShadow: elevation.raised,
                ),
                padding: EdgeInsets.all(sheetPadding),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: _printInkPrimary),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 20),
                      _buildNotasTable(),
                      const SizedBox(height: 28),
                      _buildOrdensTable(),
                      const SizedBox(height: 16),
                      _buildFooter(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Cabeçalho do relatório ─────────────────────────────────────────────────
  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackMetadata = constraints.maxWidth < _narrowSheetBreakpoint;
        final titleColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'RELATÓRIO DE ATIVIDADES PROGRAMADAS',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: _printInkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Período: ${_fmtPeriod()}',
              style: const TextStyle(
                fontSize: 12,
                color: _printInkSecondary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        );

        final emissionText = Text(
          'Emissão: ${_fmtNow()}',
          style: const TextStyle(
            fontSize: 11,
            color: _printInkMuted,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (stackMetadata) ...[
              titleColumn,
              const SizedBox(height: 6),
              emissionText,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: titleColumn),
                  const SizedBox(width: 12),
                  emissionText,
                ],
              ),
            const SizedBox(height: 8),
            const Divider(thickness: 1.5, color: _printDividerColor),
          ],
        );
      },
    );
  }

  // ── Tabela de Notas ────────────────────────────────────────────────────────
  Widget _buildNotasTable() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'NOTAS SAP PROGRAMADAS NO PERÍODO',
          _notaRows.length,
          _printNotasAccent,
        ),
        const SizedBox(height: 8),
        if (_notaRows.isEmpty)
          _emptyMsg('Nenhuma nota SAP vinculada às atividades do período.')
        else
          _PrintTable(
            columns: const [
              '#', 'Nota', 'Tipo', 'Descrição', 'Local Instalação', 'Sala',
              'Prioridade', 'Status Nota', 'Atividade', 'Status Ativ.',
              'Executor(es)', 'Coordenador', 'Início', 'Fim', 'Observação'
            ],
            columnWidths: const {
              0: FixedColumnWidth(30), // #
              1: FixedColumnWidth(72), // Nota
              2: FixedColumnWidth(40), // Tipo
              3: FlexColumnWidth(2.2), // Descrição
              4: FlexColumnWidth(1.6), // Local Instalação
              5: FixedColumnWidth(60), // Sala
              6: FixedColumnWidth(80), // Prioridade
              7: FlexColumnWidth(1.3), // Status Nota
              8: FlexColumnWidth(2.0), // Atividade
              9: FixedColumnWidth(70), // Status Ativ.
              10: FlexColumnWidth(1.6), // Executor(es)
              11: FlexColumnWidth(1.4), // Coordenador
              12: FixedColumnWidth(64), // Início
              13: FixedColumnWidth(64), // Fim
              14: FixedColumnWidth(100), // Observação
            },
            rows: _notaRows.asMap().entries.map((e) {
              final idx = e.key + 1;
              final row = e.value;
              final n = row.nota;
              final t = row.task;
              return [
                '$idx',
                n.nota,
                n.tipo ?? '—',
                n.descricao ?? '—',
                n.localInstalacao ?? '—',
                n.sala ?? '—',
                n.textPrioridade ?? '—',
                n.statusSistema ?? '—',
                t.tarefa,
                t.status.isNotEmpty ? t.status : '—',
                _executores(t),
                t.coordenador.isNotEmpty ? t.coordenador : '—',
                _fmtDate(t.dataInicio),
                _fmtDate(t.dataFim),
                '', // Coluna Observação vazia
              ];
            }).toList(),
          ),
      ],
    );
  }

  // ── Tabela de Ordens ───────────────────────────────────────────────────────
  Widget _buildOrdensTable() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'ORDENS SAP PROGRAMADAS NO PERÍODO',
          _ordemRows.length,
          _printOrdensAccent,
        ),
        const SizedBox(height: 8),
        if (_ordemRows.isEmpty)
          _emptyMsg('Nenhuma ordem SAP vinculada às atividades do período.')
        else
          _PrintTable(
            columns: const [
              '#', 'Ordem', 'Tipo', 'Texto Breve', 'Local Instalação', 'Sala',
              'Status Sistema', 'GPM', 'Atividade', 'Executor(es)',
              'Coordenador', 'Início', 'Fim', 'Observação'
            ],
            columnWidths: const {
              0: FixedColumnWidth(30), // #
              1: FixedColumnWidth(80), // Ordem
              2: FixedColumnWidth(45), // Tipo
              3: FlexColumnWidth(2.0), // Texto Breve
              4: FlexColumnWidth(1.4), // Local Instalação
              5: FixedColumnWidth(60), // Sala
              6: FlexColumnWidth(1.4), // Status Sistema
              7: FixedColumnWidth(45), // GPM
              8: FlexColumnWidth(2.0), // Atividade
              9: FlexColumnWidth(1.6), // Executor(es)
              10: FlexColumnWidth(1.4), // Coordenador
              11: FixedColumnWidth(64), // Início
              12: FixedColumnWidth(64), // Fim
              13: FixedColumnWidth(100), // Observação
            },
            rows: _ordemRows.asMap().entries.map((e) {
              final idx = e.key + 1;
              final row = e.value;
              final o = row.ordem;
              final t = row.task;
              return [
                '$idx',
                o.ordem,
                o.tipo ?? '—',
                o.textoBreve ?? '—',
                o.localInstalacao ?? '—',
                o.sala ?? '—',
                o.statusSistema ?? '—',
                o.gpm ?? '—',
                t.tarefa,
                _executores(t),
                t.coordenador.isNotEmpty ? t.coordenador : '—',
                _fmtDate(t.dataInicio),
                _fmtDate(t.dataFim),
                '', // Coluna Observação vazia
              ];
            }).toList(),
          ),
      ],
    );
  }

  // ── Rodapé ─────────────────────────────────────────────────────────────────
  Widget _buildFooter() {
    return Text(
      'Gerado pelo sistema TaskFlow · ${_fmtNow()}',
      style: const TextStyle(
        fontSize: 10,
        color: _printInkMuted,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _sectionTitle(String title, int count, Color color) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 4, height: 18, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count registro${count != 1 ? 's' : ''}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyMsg(String msg) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          msg,
          style: const TextStyle(color: _printInkMuted, fontSize: 12),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Tabela reutilizável — usa Table nativo para melhor controle de largura
// ─────────────────────────────────────────────────────────────────────────────

class _PrintTable extends StatefulWidget {
  final List<String> columns;
  final Map<int, TableColumnWidth> columnWidths;
  final List<List<String>> rows;

  const _PrintTable({
    required this.columns,
    required this.columnWidths,
    required this.rows,
  });

  @override
  State<_PrintTable> createState() => _PrintTableState();
}

class _PrintTableState extends State<_PrintTable> {
  static const double _minTableWidth = 920.0;
  int? _sortCol;
  bool _sortAsc = true;

  // ── Ordenação inteligente ───────────────────────────────────────────────────
  List<List<String>> get _sorted {
    if (_sortCol == null) return widget.rows;
    final col = _sortCol!;
    final sorted = [...widget.rows];
    sorted.sort((a, b) {
      final va = col < a.length ? a[col] : '';
      final vb = col < b.length ? b[col] : '';
      int cmp;
      // Tenta ordenar como inteiro (ex: coluna #)
      final ia = int.tryParse(va);
      final ib = int.tryParse(vb);
      if (ia != null && ib != null) {
        cmp = ia.compareTo(ib);
      } else {
        // Tenta ordenar como data dd/mm/yyyy
        final da = _parseDate(va);
        final db = _parseDate(vb);
        if (da != null && db != null) {
          cmp = da.compareTo(db);
        } else {
          cmp = va.toLowerCase().compareTo(vb.toLowerCase());
        }
      }
      return _sortAsc ? cmp : -cmp;
    });
    return sorted;
  }

  DateTime? _parseDate(String s) {
    // Formato: dd/mm/yyyy
    final parts = s.split('/');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  void _onHeaderTap(int index) {
    setState(() {
      if (_sortCol == index) {
        _sortAsc = !_sortAsc;
      } else {
        _sortCol = index;
        _sortAsc = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const headerColor = Color(0xFFF1F5F9);
    const activeHeaderColor = Color(0xFFE2E8F0);
    const borderSide = BorderSide(color: Color(0xFFCCCCCC), width: 0.5);
    const border = TableBorder(
      top: borderSide,
      bottom: borderSide,
      left: borderSide,
      right: borderSide,
      horizontalInside: borderSide,
      verticalInside: borderSide,
    );
    final data = _sorted;

    final table = Table(
      columnWidths: widget.columnWidths,
      border: border,
      children: [
        // ── Cabeçalho com sorting acessível por teclado ────────────────────
        TableRow(
          decoration: const BoxDecoration(color: headerColor),
          children: widget.columns.asMap().entries.map((e) {
            final idx = e.key;
            final label = e.value;
            final isActive = _sortCol == idx;
            final sortStateLabel = isActive
                ? (_sortAsc ? 'crescente' : 'decrescente')
                : 'sem ordenação';

            return Semantics(
              button: true,
              label: 'Ordenar por $label ($sortStateLabel)',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => _onHeaderTap(idx),
                  focusColor: const Color(0x331E3A5F),
                  hoverColor: const Color(0x141E3A5F),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    color: isActive ? activeHeaderColor : Colors.transparent,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isActive
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF1E293B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        if (isActive)
                          Icon(
                            _sortAsc
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            size: 11,
                            color: const Color(0xFF1E3A5F),
                          )
                        else
                          const Icon(
                            Icons.unfold_more_rounded,
                            size: 11,
                            color: Color(0xFF64748B),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        // ── Dados ──────────────────────────────────────────────────────────
        ...data.asMap().entries.map((e) {
          final isEven = e.key.isEven;
          return TableRow(
            decoration: BoxDecoration(
              color: isEven ? Colors.white : const Color(0xFFF8FAFC),
            ),
            children: e.value.map((cell) => _dataCell(cell)).toList(),
          );
        }),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _minTableWidth) {
          return table;
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: _minTableWidth,
            child: table,
          ),
        );
      },
    );
  }

  Widget _dataCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF0F172A),
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 2,
      ),
    );
  }
}
