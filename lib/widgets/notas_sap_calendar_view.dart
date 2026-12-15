import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/nota_sap.dart';
import '../utils/responsive.dart';
import 'common/sap_table_style.dart';

class NotasSAPCalendarView extends StatefulWidget {
  final DateTime? mesInicial;
  final List<NotaSAP> notas;
  final Function(NotaSAP)? onNotaTap;

  /// Dependência opcional para testes simularem carregamento de vínculos
  /// sem alterar a consulta de produção do Supabase.
  final Future<Map<String, Map<String, String>>> Function(List<String> notaIds)?
      taskLinksLoader;

  const NotasSAPCalendarView({
    super.key,
    required this.notas,
    this.mesInicial,
    this.onNotaTap,
    this.taskLinksLoader,
  });

  @override
  State<NotasSAPCalendarView> createState() => _NotasSAPCalendarViewState();
}

class _NotasSAPCalendarViewState extends State<NotasSAPCalendarView> {
  late DateTime _currentMonth = _mesDeReferencia;

  DateTime get _mesDeReferencia =>
      DateUtils.addMonthsToMonthDate(widget.mesInicial ?? DateTime.now(), 0);

  @override
  void didUpdateWidget(covariant NotasSAPCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameMonth(oldWidget.mesInicial, widget.mesInicial)) {
      _currentMonth = _mesDeReferencia;
    }
  }
  final ScrollController _gridScrollController = ScrollController();

  @override
  void dispose() {
    _gridScrollController.dispose();
    super.dispose();
  }

  SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  // Cache de tarefas vinculadas por ID de nota.
  // A fonte do calendário é SEMPRE derivada de `widget.notas` (nunca de uma
  // cópia congelada), garantindo que mudanças de filtro da tela pai reflitam
  // imediatamente na grade e na lista do dia mesmo após o prefetch.
  final Map<String, Map<String, String>> _notaTarefaCache = {};
  final Set<String> _loadedNotaIds = {};
  final Set<String> _failedNotaIds = {};
  final Map<String, Future<void>> _inFlightLoads = {};

  Color _getTaskStatusColor(String? status) {
    if (status == null) return Colors.grey;
    final up = status.toUpperCase();
    if (up.contains('ANDA')) return Colors.orange;
    if (up.contains('CONC')) return Colors.green;
    if (up.contains('PROG')) return Colors.blue;
    if (up.contains('CANC')) return Colors.red;
    return Colors.blueGrey;
  }

  List<NotaSAP> _composeNotasWithCache(List<NotaSAP> baseNotas) {
    return baseNotas.map((n) {
      final cache = _notaTarefaCache[n.id];
      if (cache == null) return n;
      return n.copyWith(
        tarefaId: cache['tarefa_id'],
        tarefaNome: cache['tarefa_nome'],
        tarefaStatus: cache['tarefa_status'],
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final colors = context.tfColors;
    final sourceNotas = _composeNotasWithCache(widget.notas);
    final notas = _getNotasForMonth(sourceNotas);
    // Prefetch tarefas vinculadas para as notas visíveis no mês
    _prefetchTarefasParaNotas(notas.values.expand((e) => e).toList());

    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          _buildMonthNavigator(isMobile),
          Expanded(
            child: _buildCalendar(notas, isMobile),
          ),
        ],
      ),
    );
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  bool _isCompactClaro(BuildContext context, bool isMobile) {
    return isMobile && _isClaroTheme(context);
  }

  bool _isTightCompactClaro(BuildContext context, bool isMobile) {
    if (!_isCompactClaro(context, isMobile)) return false;
    final scaledSubtitleSize = MediaQuery.textScalerOf(context).scale(11.0);
    final screenWidth = MediaQuery.sizeOf(context).width;
    return scaledSubtitleSize >= 20.0 || screenWidth < 360;
  }

  Size _measureText(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: text, style: effectiveStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  double _minCompactClaroCellHeight(BuildContext context) {
    final typography = context.tfTypography;
    final dayHeight = _measureText(
      context,
      '31',
      const TextStyle(
        fontSize: 11.5,
        height: 1.05,
        fontWeight: FontWeight.w700,
      ),
    ).height;
    final countHeight = _measureText(
      context,
      '8',
      typography.labelSmall.copyWith(
        fontSize: 11,
        height: 1.05,
        fontWeight: FontWeight.w700,
      ),
    ).height;
    // Borda (até 3.6 para hoje) + padding vertical (2.0) + pill hoje (1.0)
    // + número do dia + espaço (1.0) + contagem + padding pill (2.0) + folga (1.4)
    return (11.0 + dayHeight + countHeight).ceilToDouble();
  }

  int? _mostUrgentDiasRestantes(List<NotaSAP> notas) {
    int? mostUrgent;
    for (final nota in notas) {
      final dias = nota.diasRestantes;
      if (dias == null) continue;
      if (mostUrgent == null || dias < mostUrgent) {
        mostUrgent = dias;
      }
    }
    return mostUrgent;
  }

  String _compactDaySemanticsLabel(
    int day,
    List<NotaSAP> notas,
    int linkedTaskCount,
  ) {
    final countLabel =
        notas.length == 1 ? '1 nota' : '${notas.length} notas';
    final linkedLabel = linkedTaskCount == 0
        ? ''
        : linkedTaskCount == 1
            ? ', 1 com tarefa vinculada'
            : ', $linkedTaskCount com tarefa vinculada';
    return 'Dia $day, $countLabel$linkedLabel. Toque para abrir a lista completa.';
  }

  Widget _buildMonthNavigator(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isCompactClaro = _isCompactClaro(context, isMobile);
    final useTightCompactChrome = _isTightCompactClaro(context, isMobile);
    final scaledSubtitleSize = MediaQuery.textScalerOf(context).scale(11.0);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final useShortSubtitle =
        isCompactClaro && (scaledSubtitleSize > 12.5 || screenWidth < 380);
    final subtitleText = useShortSubtitle
        ? 'Por data de vencimento'
        : 'Notas posicionadas pela Data de Vencimento';
    const monthNames = [
      'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
      'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
    ];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: useTightCompactChrome ? 4 : (isMobile ? 10 : 14),
        vertical: useTightCompactChrome ? 4 : (isMobile ? 8 : 10),
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            icon: Icon(Icons.chevron_left, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month - 1);
              });
            },
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.sectionTitle.copyWith(
                    fontSize: isMobile ? 15 : 18,
                    height: useTightCompactChrome ? 1.1 : null,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: useShortSubtitle ? 2 : 1,
                  textAlign: useShortSubtitle ? TextAlign.center : null,
                  overflow: TextOverflow.ellipsis,
                  style: typography.micro.copyWith(
                    fontSize: 11,
                    height: useTightCompactChrome ? 1.1 : null,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: Icon(Icons.chevron_right, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month + 1);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Map<int, List<NotaSAP>> notas, bool isMobile) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;
    final isCompactClaro = _isCompactClaro(context, isMobile);
    final useTightCompact = _isTightCompactClaro(context, isMobile);
    final spacing = useTightCompact ? 3.0 : 6.0;

    return Padding(
      padding: useTightCompact
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
          : EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        children: [
          _buildWeekdayHeaders(isMobile, isTightCompact: useTightCompact),
          SizedBox(height: spacing),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final startWeekdayAdjusted = startWeekday % 7;
                final totalCells = daysInMonth + startWeekdayAdjusted;
                final weeksNeeded = (totalCells / 7).ceil();
                final cellSpacing =
                    useTightCompact ? 2.0 : (isMobile ? 3.0 : 4.0);
                final totalVSpacing = (weeksNeeded - 1) * cellSpacing;
                final totalHSpacing = 6 * cellSpacing;
                final availableCellHeight =
                    ((constraints.maxHeight - totalVSpacing) / weeksNeeded)
                        .clamp(1.0, double.infinity);
                final cellWidth =
                    ((constraints.maxWidth - totalHSpacing) / 7)
                        .clamp(1.0, double.infinity);

                var cellHeight = availableCellHeight;
                var allowScroll = false;
                if (isCompactClaro) {
                  final minCellHeight = _minCompactClaroCellHeight(context);
                  if (availableCellHeight < minCellHeight) {
                    cellHeight = minCellHeight;
                    allowScroll = true;
                  }
                }

                return _buildCalendarGrid(
                  notas,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  cellWidth: cellWidth,
                  cellHeight: cellHeight,
                  cellSpacing: cellSpacing,
                  allowScroll: allowScroll,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders(
    bool isMobile, {
    bool isTightCompact = false,
  }) {
    final colors = context.tfColors;
    final isCompactClaro = _isCompactClaro(context, isMobile);
    const fullWeekdayNames = [
      'Domingo',
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
    ];
    const standardWeekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    const compactWeekdays = ['Do', 'Sg', 'Te', 'Qa', 'Qi', 'Sx', 'Sá'];

    if (!isCompactClaro) {
      return Row(
        children: standardWeekdays.map((day) {
          return Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  day,
                  style: TextStyle(
                    fontSize: isMobile ? 11 : 12,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final labelStyle = TextStyle(
          fontSize: 11,
          height: isTightCompact ? 1.05 : null,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        );
        final columnWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth / 7
            : double.infinity;
        final maxLabelWidth =
            (columnWidth - 2.0).clamp(0.0, double.infinity);

        final fitsStandard = !columnWidth.isFinite ||
            standardWeekdays.every(
              (label) =>
                  _measureText(context, label, labelStyle).width <=
                  maxLabelWidth,
            );
        final labels = fitsStandard ? standardWeekdays : compactWeekdays;

        return Row(
          children: List.generate(labels.length, (index) {
            return Expanded(
              child: Semantics(
                label: fullWeekdayNames[index],
                excludeSemantics: true,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: isTightCompact ? 2 : 4,
                    ),
                    child: Text(
                      labels[index],
                      key: ValueKey('notas-cal-weekday-$index'),
                      maxLines: 1,
                      softWrap: false,
                      style: labelStyle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Future<void> _prefetchTarefasParaNotas(
    List<NotaSAP> notas, {
    bool retryFailed = false,
  }) async {
    final ids = notas.map((n) => n.id).where((id) => id.isNotEmpty).toSet();
    if (ids.isEmpty) return;

    // Aguarda eventuais consultas já em andamento para os mesmos IDs
    final pendingFutures = ids
        .map((id) => _inFlightLoads[id])
        .whereType<Future<void>>()
        .toSet()
        .toList();

    final missingIds = ids.where((id) {
      if (_loadedNotaIds.contains(id)) return false;
      if (_inFlightLoads.containsKey(id)) return false;
      if (_failedNotaIds.contains(id) && !retryFailed) return false;
      return true;
    }).toList();

    if (missingIds.isEmpty) {
      if (pendingFutures.isNotEmpty) {
        await Future.wait(pendingFutures);
      }
      return;
    }

    if (retryFailed) {
      _failedNotaIds.removeAll(missingIds);
    }

    final completer = Completer<void>();
    for (final id in missingIds) {
      _inFlightLoads[id] = completer.future;
    }
    pendingFutures.add(completer.future);
    _executePrefetch(missingIds, completer);
    await Future.wait(pendingFutures);
  }

  Future<void> _executePrefetch(
    List<String> missingIds,
    Completer<void> completer,
  ) async {
    try {
      if (widget.taskLinksLoader != null) {
        final loaded = await widget.taskLinksLoader!(missingIds);
        _notaTarefaCache.addAll(loaded);
        _loadedNotaIds.addAll(missingIds);
        _failedNotaIds.removeAll(missingIds);
        if (mounted) setState(() {});
        return;
      }

      final supabase = _supabaseOrNull;
      if (supabase == null) {
        // Cliente indisponível: marca como falha transitória para nova tentativa
        // previsível (ex.: ao reabrir o dia), sem entrar em loop no build.
        _failedNotaIds.addAll(missingIds);
        return;
      }

      dynamic query = supabase
          .from('tasks_notas_sap')
          .select('nota_sap_id, tasks(id, tarefa, status, coordenador, data_inicio, data_fim, tasks_executores(executores(nome)))')
          .inFilter('nota_sap_id', missingIds);

      final response = await query;
      for (var item in response as List) {
        final notaId = item['nota_sap_id'] as String?;
        final task = item['tasks'] as Map<String, dynamic>?;
        if (notaId == null || task == null) continue;

        final tarefaId = task['id'] as String?;
        final tarefaNome = task['tarefa'] as String?;
        final tarefaStatus = task['status'] as String?;
        final tarefaCoordenador = task['coordenador'] as String?;
        final tarefaInicio = task['data_inicio']?.toString();
        final tarefaFim = task['data_fim']?.toString();

        String executoresStr = '';
        final tasksExecutores = task['tasks_executores'] as List<dynamic>?;
        if (tasksExecutores != null && tasksExecutores.isNotEmpty) {
          final nomes = <String>[];
          for (var te in tasksExecutores) {
            final exec = te['executores'] as Map<String, dynamic>?;
            final nome = exec != null ? exec['nome'] as String? : null;
            if (nome != null && nome.trim().isNotEmpty) {
              nomes.add(nome.trim());
            }
          }
          executoresStr = nomes.join(', ');
        }

        if (tarefaId != null) {
          _notaTarefaCache[notaId] = {
            'tarefa_id': tarefaId,
            'tarefa_nome': tarefaNome ?? '',
            'tarefa_status': tarefaStatus ?? '',
            'tarefa_coordenador': tarefaCoordenador ?? '',
            'tarefa_data_inicio': tarefaInicio ?? '',
            'tarefa_data_fim': tarefaFim ?? '',
            'tarefa_executores': executoresStr,
          };
        }
      }

      _loadedNotaIds.addAll(missingIds);
      _failedNotaIds.removeAll(missingIds);
      if (mounted) setState(() {});
    } catch (e) {
      _failedNotaIds.addAll(missingIds);
      debugPrint('⚠️ Erro ao prefetch tarefas das notas: $e');
    } finally {
      for (final id in missingIds) {
        _inFlightLoads.remove(id);
      }
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  Widget _buildCalendarGrid(
    Map<int, List<NotaSAP>> notas,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
    required double cellSpacing,
    bool allowScroll = false,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();
    final itemCount = weeksNeeded * 7;
    final now = DateTime.now();

    final grid = GridView.builder(
      controller: allowScroll ? _gridScrollController : null,
      shrinkWrap: false,
      physics: allowScroll
          ? const ClampingScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: cellSpacing,
        crossAxisSpacing: cellSpacing,
        childAspectRatio: cellWidth / cellHeight,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index < startWeekdayAdjusted) {
          return const SizedBox.shrink();
        }
        final day = index - startWeekdayAdjusted + 1;
        if (day > daysInMonth) {
          return const SizedBox.shrink();
        }
        final dayNotas = notas[day] ?? [];
        final isToday = day == now.day &&
            _currentMonth.month == now.month &&
            _currentMonth.year == now.year;

        return _buildDayCell(day, dayNotas, isToday, isMobile);
      },
    );

    if (!allowScroll) return grid;

    return Scrollbar(
      controller: _gridScrollController,
      thumbVisibility: true,
      child: grid,
    );
  }

  Color _prazoBadgeColor(int? diasRestantes, bool isDark) {
    // Todas as cores garantem contraste >= 4.5:1 com texto Colors.white.
    if (diasRestantes == null) return const Color(0xFF475569); // slate600 (7.58:1)
    if (diasRestantes <= 0) {
      return isDark ? const Color(0xFF334155) : const Color(0xFF0F172A);
    }
    if (diasRestantes <= 30) return const Color(0xFFB91C1C); // red700 (6.47:1)
    if (diasRestantes <= 90) return const Color(0xFFB45309); // amber700 (5.02:1)
    return const Color(0xFF1D4ED8); // blue700 (6.70:1)
  }

  Widget _buildDayCell(
    int day,
    List<NotaSAP> notas,
    bool isToday,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompactClaro = _isCompactClaro(context, isMobile);
    if (isCompactClaro) {
      return _buildCompactClaroDayCell(day, notas, isToday);
    }

    final todayAccent = isDark ? colors.info : colors.primary;
    final cellBg = isToday
        ? todayAccent.withValues(alpha: isDark ? 0.14 : 0.08)
        : colors.surface;
    final borderColor =
        isToday ? todayAccent : SapTableStyle.enabledBorderColor(context);

    return Material(
      color: cellBg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: notas.isEmpty
            ? null
            : () async {
                await _showDayNotas(day, notas);
              },
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: borderColor,
              width: isToday ? 1.8 : 1.0,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isToday ? 6 : 0,
                  vertical: isToday ? 1 : 0,
                ),
                decoration: isToday
                    ? BoxDecoration(
                        color: isDark
                            ? TFPrimitiveColors.blue600
                            : colors.primary,
                        borderRadius: BorderRadius.circular(999),
                      )
                    : null,
                child: Text(
                  day.toString(),
                  style: TextStyle(
                    fontSize: isMobile ? 11.5 : 13,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                    color: isToday
                        ? colors.primaryForeground
                        : colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              if (notas.isNotEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: notas.take(3).map((nota) {
                        final badgeColor =
                            _prazoBadgeColor(nota.diasRestantes, isDark);
                        final taskColor =
                            _getTaskStatusColor(nota.tarefaStatus);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Wrap(
                            spacing: 2,
                            runSpacing: 2,
                            alignment: WrapAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: isMobile ? 60 : 88,
                                  ),
                                  child: Text(
                                    nota.sala != null && nota.sala!.isNotEmpty
                                        ? '${nota.nota} · ${nota.sala}'
                                        : nota.nota,
                                    style: TextStyle(
                                      fontSize: isMobile ? 7.5 : 8.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: false,
                                  ),
                                ),
                              ),
                              if (nota.tarefaStatus != null ||
                                  nota.tarefaNome != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: taskColor.withValues(
                                      alpha: isDark ? 0.22 : 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: taskColor,
                                      width: 0.7,
                                    ),
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: isMobile ? 50 : 68,
                                    ),
                                    child: Text(
                                      nota.tarefaStatus ??
                                          (nota.tarefaNome ?? ''),
                                      style: TextStyle(
                                        fontSize: isMobile ? 7 : 7.5,
                                        color: colors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      softWrap: false,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              if (notas.length > 3)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    '+${notas.length - 3}',
                    style: TextStyle(
                      fontSize: isMobile ? 8.5 : 9.5,
                      color: todayAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactClaroDayCell(
    int day,
    List<NotaSAP> notas,
    bool isToday,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final hasNotas = notas.isNotEmpty;
    final todayAccent = colors.primary;
    final cellBg = isToday
        ? todayAccent.withValues(alpha: 0.08)
        : colors.surface;
    final borderWidth = isToday ? 1.8 : 1.0;
    final borderColor = isToday
        ? todayAccent
        : (hasNotas
            ? colors.borderStrong
            : SapTableStyle.enabledBorderColor(context));
    final badgeColor = _prazoBadgeColor(
      _mostUrgentDiasRestantes(notas),
      false,
    );

    var linkedTaskCount = 0;
    final linkedTaskColors = <Color>[];
    for (final nota in notas) {
      if (nota.tarefaStatus != null || nota.tarefaNome != null) {
        linkedTaskCount++;
        if (linkedTaskColors.length < 3) {
          linkedTaskColors.add(_getTaskStatusColor(nota.tarefaStatus));
        }
      }
    }

    final semanticsLabel = hasNotas
        ? _compactDaySemanticsLabel(day, notas, linkedTaskCount)
        : null;

    return Semantics(
      container: hasNotas,
      button: hasNotas ? true : null,
      label: semanticsLabel,
      child: Material(
        color: cellBg,
        borderRadius: radius.borderSm,
        child: InkWell(
          key: ValueKey('notas-cal-day-$day'),
          borderRadius: radius.borderSm,
          focusColor: colors.focus,
          hoverColor: colors.hover,
          onTap: !hasNotas
              ? null
              : () async {
                  await _showDayNotas(day, notas);
                },
          child: ExcludeSemantics(
            excluding: hasNotas,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: borderColor,
                  width: borderWidth,
                ),
                borderRadius: radius.borderSm,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final maxHeight = constraints.maxHeight;

                  final dayStyle = TextStyle(
                    fontSize: 11.5,
                    height: 1.05,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                    color: isToday
                        ? colors.primaryForeground
                        : colors.textPrimary,
                  );
                  final daySize =
                      _measureText(context, day.toString(), dayStyle);

                  if (!hasNotas) {
                    final cellHPad =
                        maxWidth >= daySize.width + spacing.xxs * 2
                            ? spacing.xxs
                            : 1.0;
                    final cellVPad =
                        maxHeight >= daySize.height + 6.0 ? 3.0 : 1.0;
                    final todayHPad = isToday
                        ? ((maxWidth - cellHPad * 2 - daySize.width) / 2)
                            .clamp(0.0, spacing.xs)
                        : 0.0;
                    final todayVPad = isToday
                        ? (maxHeight >= daySize.height + cellVPad * 2 + 2.0
                            ? 1.0
                            : 0.5)
                        : 0.0;
                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: cellHPad,
                        vertical: cellVPad,
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: todayHPad,
                            vertical: todayVPad,
                          ),
                          decoration: isToday
                              ? BoxDecoration(
                                  color: colors.primary,
                                  borderRadius: radius.borderFull,
                                )
                              : null,
                          child: Text(
                            day.toString(),
                            maxLines: 1,
                            softWrap: false,
                            style: dayStyle,
                          ),
                        ),
                      ),
                    );
                  }

                  final countText = '${notas.length}';
                  final countStyle = typography.labelSmall.copyWith(
                    fontSize: 11,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    color: colors.textInverse,
                  );
                  final countSize = _measureText(context, countText, countStyle);

                  const dotSize = 6.0;
                  final dotGap = spacing.xxs;
                  final dotsRowWidth = linkedTaskColors.isEmpty
                      ? 0.0
                      : linkedTaskColors.length * dotSize +
                          (linkedTaskColors.length - 1) * dotGap;

                  final roomyTodayVPad = isToday ? 1.0 : 0.0;
                  final roomyDayHeight = daySize.height + roomyTodayVPad * 2;
                  final roomyPillHeight = countSize.height + spacing.xxs * 2;
                  final roomyDotsHeight = linkedTaskColors.isNotEmpty
                      ? spacing.xxs + dotSize
                      : 0.0;
                  final roomyTotalHeight = 6.0 +
                      roomyDayHeight +
                      spacing.xxs +
                      roomyPillHeight +
                      roomyDotsHeight;
                  final isRoomy = maxHeight >= roomyTotalHeight + 2.0;

                  final cellVPad = isRoomy ? 3.0 : 1.0;
                  final cellHPad = isRoomy ? spacing.xxs : 1.0;
                  final innerWidth =
                      (maxWidth - cellHPad * 2).clamp(0.0, double.infinity);
                  final innerHeight =
                      (maxHeight - cellVPad * 2).clamp(0.0, double.infinity);

                  final todayHPad = isToday
                      ? ((innerWidth - daySize.width) / 2)
                          .clamp(0.0, spacing.xs)
                      : 0.0;
                  final todayVPad = isToday ? (isRoomy ? 1.0 : 0.5) : 0.0;
                  final dayBoxHeight = daySize.height + todayVPad * 2;
                  final headerGap = isRoomy ? spacing.xxs : 1.0;
                  final remainingHeight =
                      (innerHeight - dayBoxHeight - headerGap)
                          .clamp(0.0, double.infinity);

                  final pillVPad = isRoomy
                      ? spacing.xxs
                      : ((remainingHeight - countSize.height) / 2)
                          .clamp(0.0, 2.0);
                  final pillHeight = countSize.height + pillVPad * 2;

                  final maxPillHPad = isRoomy
                      ? spacing.xs
                      : math.min(spacing.xs, 4.0);
                  final pillHPad = ((innerWidth - countSize.width) / 2)
                      .clamp(0.0, maxPillHPad);
                  final preferredMinPillWidth = isRoomy ? 24.0 : 20.0;
                  final effectiveMinPillWidth =
                      preferredMinPillWidth <= innerWidth
                          ? preferredMinPillWidth
                          : innerWidth;
                  final estimatedPillWidth = math.max(
                    effectiveMinPillWidth,
                    countSize.width + pillHPad * 2,
                  );

                  final showDotsBelow = linkedTaskColors.isNotEmpty &&
                      remainingHeight >=
                          pillHeight + spacing.xxs + dotSize + 1.0 &&
                      dotsRowWidth + 1.0 <= innerWidth;
                  const inlineDotGap = 3.0;
                  final showDotInline = !showDotsBelow &&
                      linkedTaskColors.isNotEmpty &&
                      remainingHeight >= pillHeight &&
                      estimatedPillWidth + inlineDotGap + dotSize + 1.0 <=
                          innerWidth;

                  final dayWidget = Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: todayHPad,
                      vertical: todayVPad,
                    ),
                    decoration: isToday
                        ? BoxDecoration(
                            color: colors.primary,
                            borderRadius: radius.borderFull,
                          )
                        : null,
                    child: Text(
                      day.toString(),
                      maxLines: 1,
                      softWrap: false,
                      style: dayStyle,
                    ),
                  );

                  final countPill = Container(
                    key: ValueKey('notas-cal-compact-count-$day'),
                    constraints: BoxConstraints(
                      minWidth: effectiveMinPillWidth,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: pillHPad,
                      vertical: pillVPad,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: radius.borderFull,
                    ),
                    child: Text(
                      countText,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      softWrap: false,
                      style: countStyle,
                    ),
                  );

                  Widget badgeContent;
                  if (showDotsBelow) {
                    badgeContent = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        countPill,
                        SizedBox(height: spacing.xxs),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0;
                                i < linkedTaskColors.length;
                                i++) ...[
                              if (i > 0) SizedBox(width: dotGap),
                              Container(
                                key: ValueKey(
                                  'notas-cal-compact-link-dot-$day-$i',
                                ),
                                width: dotSize,
                                height: dotSize,
                                decoration: BoxDecoration(
                                  color: linkedTaskColors[i],
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    );
                  } else if (showDotInline) {
                    badgeContent = Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        countPill,
                        const SizedBox(width: inlineDotGap),
                        Container(
                          key: ValueKey('notas-cal-compact-link-dot-$day-0'),
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            color: linkedTaskColors.first,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    );
                  } else {
                    badgeContent = countPill;
                  }

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: cellHPad,
                      vertical: cellVPad,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        dayWidget,
                        SizedBox(height: headerGap),
                        Expanded(
                          child: Center(
                            child: badgeContent,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDayNotas(int day, List<NotaSAP> notas) async {
    await _prefetchTarefasParaNotas(notas, retryFailed: true);
    if (!mounted) return;
    // Recompõe a lista do dia a partir do widget.notas atual + cache de vínculos
    final currentNotas =
        _getNotasForMonth(_composeNotasWithCache(widget.notas))[day] ?? [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.tfColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final colors = sheetContext.tfColors;
        final isCompactClaro = _isCompactClaro(
          sheetContext,
          Responsive.isMobile(sheetContext),
        );
        return Container(
          padding: const EdgeInsets.all(20),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Notas do dia $day/${_currentMonth.month.toString().padLeft(2, '0')}/${_currentMonth.year}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar lista do dia',
                    icon: Icon(Icons.close, color: colors.textPrimary),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: currentNotas.length,
                  itemBuilder: (context, index) => _buildNotaCard(
                    currentNotas[index],
                    isCompactClaro: isCompactClaro,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotaCard(
    NotaSAP nota, {
    bool isCompactClaro = false,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final diasRestantes = nota.diasRestantes;
    final badgeColor = _prazoBadgeColor(diasRestantes, isDark);
    String badgeText;

    if (diasRestantes == null) {
      badgeText = 'Sem prazo';
    } else if (diasRestantes <= 0) {
      badgeText = diasRestantes == 0 ? 'Vence hoje' : '$diasRestantes dias';
    } else {
      badgeText = '$diasRestantes dias';
    }

    return Card(
      color: colors.surfaceSecondary,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.of(context).pop();
          widget.onNotaTap?.call(nota);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isCompactClaro)
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Nota: ${nota.nota}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Nota: ${nota.nota}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              if (nota.tipo != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Tipo: ${nota.tipo}',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ],
              if (nota.local != null && nota.local!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  'Local: ${nota.local}',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ],
              if (nota.sala != null && nota.sala!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Sala: ${nota.sala}',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ],
              if (nota.textPrioridade != null &&
                  nota.textPrioridade!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  'Prioridade: ${nota.textPrioridade}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412),
                  ),
                ),
              ],
              if (nota.descricao != null) ...[
                const SizedBox(height: 6),
                Text(
                  nota.descricao!,
                  maxLines: isCompactClaro ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
                ),
              ],
              if (nota.dataVencimento != null) ...[
                const SizedBox(height: 8),
                _buildPrazoPill(
                  nota,
                  isDark,
                  isCompactClaro: isCompactClaro,
                ),
              ],
              if (nota.tarefaNome != null && nota.tarefaNome!.isNotEmpty) ...[
                const SizedBox(height: 8),
                if (isCompactClaro)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getTaskStatusColor(nota.tarefaStatus)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getTaskStatusColor(nota.tarefaStatus),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          nota.tarefaStatus ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        nota.tarefaNome ?? '-',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getTaskStatusColor(nota.tarefaStatus)
                              .withValues(alpha: isDark ? 0.22 : 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getTaskStatusColor(nota.tarefaStatus),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          nota.tarefaStatus ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nota.tarefaNome ?? '-',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                if (_notaTarefaCache[nota.id]?['tarefa_executores'] != null &&
                    _notaTarefaCache[nota.id]!['tarefa_executores']!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Executores: ${_notaTarefaCache[nota.id]!['tarefa_executores']}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                if (_notaTarefaCache[nota.id]?['tarefa_coordenador'] != null &&
                    _notaTarefaCache[nota.id]!['tarefa_coordenador']!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Coordenador: ${_notaTarefaCache[nota.id]!['tarefa_coordenador']}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                if ((_notaTarefaCache[nota.id]?['tarefa_data_inicio']
                            ?.isNotEmpty ??
                        false) ||
                    (_notaTarefaCache[nota.id]?['tarefa_data_fim']
                            ?.isNotEmpty ??
                        false))
                  Row(
                    crossAxisAlignment: isCompactClaro
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Icon(Icons.event, size: 14, color: colors.textSecondary),
                      const SizedBox(width: 4),
                      if (isCompactClaro)
                        Expanded(
                          child: Text(
                            [
                              _formatDateString(
                                _notaTarefaCache[nota.id]
                                    ?['tarefa_data_inicio'],
                              ),
                              _formatDateString(
                                _notaTarefaCache[nota.id]?['tarefa_data_fim'],
                              ),
                            ].where((e) => e.isNotEmpty).join(' - '),
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        )
                      else
                        Text(
                          [
                            _formatDateString(
                              _notaTarefaCache[nota.id]?['tarefa_data_inicio'],
                            ),
                            _formatDateString(
                              _notaTarefaCache[nota.id]?['tarefa_data_fim'],
                            ),
                          ].where((e) => e.isNotEmpty).join(' - '),
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatDateString(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final dt = DateTime.parse(dateStr);
      return _formatDate(dt);
    } catch (_) {
      return dateStr;
    }
  }

  Widget _buildPrazoPill(
    NotaSAP nota,
    bool isDark, {
    bool isCompactClaro = false,
  }) {
    if (nota.dataVencimento == null) return const SizedBox.shrink();
    final dias = nota.diasRestantes;
    final bg = _prazoBadgeColor(dias, isDark);
    final vencStr = _formatDate(nota.dataVencimento!);
    final diasStr = dias != null ? '${dias.abs()} dias' : '';
    final labelText = Text(
      diasStr.isNotEmpty ? '$vencStr  $diasStr' : vencStr,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.calendar_today, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          if (isCompactClaro) Flexible(child: labelText) else labelText,
        ],
      ),
    );
  }

  Map<int, List<NotaSAP>> _getNotasForMonth(List<NotaSAP> allNotas) {
    final notasByDay = <int, List<NotaSAP>>{};
    for (var nota in allNotas) {
      if (nota.dataVencimento != null) {
        final vencimento = nota.dataVencimento!;
        if (vencimento.year == _currentMonth.year &&
            vencimento.month == _currentMonth.month) {
          final day = vencimento.day;
          final dayNotas = notasByDay.putIfAbsent(day, () => <NotaSAP>[]);
          if (!dayNotas.any((n) => n.id == nota.id)) {
            dayNotas.add(nota);
          }
        }
      }
    }
    return notasByDay;
  }
}
