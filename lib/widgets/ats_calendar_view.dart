import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/at.dart';
import '../utils/responsive.dart';
import 'common/sap_table_style.dart';

class AtsCalendarView extends StatefulWidget {
  final List<AT> ats;
  final Function(AT)? onATTap;

  const AtsCalendarView({super.key, required this.ats, this.onATTap});

  @override
  State<AtsCalendarView> createState() => _AtsCalendarViewState();
}

class _AtsCalendarViewState extends State<AtsCalendarView> {
  DateTime _currentMonth = DateTime.now();
  SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
  // Cache de tarefas vinculadas por at
  final Map<String, Map<String, String>> _atTarefaCache = {};
  // Lista enriquecida com dados de tarefa
  final List<AT> _atsEnriquecidas = [];

  Color _getTaskStatusColor(String? status) {
    if (status == null) return Colors.grey;
    final up = status.toUpperCase();
    if (up.contains('ANDA')) return Colors.orange;
    if (up.contains('CONC')) return Colors.green;
    if (up.contains('PROG')) return Colors.blue;
    if (up.contains('CANC')) return Colors.red;
    return Colors.blueGrey;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final sourceATs = _atsEnriquecidas.isNotEmpty
        ? _atsEnriquecidas
        : widget.ats;
    final ats = _getATsForMonth(sourceATs);
    // Prefetch tarefas vinculadas para as ats do mês
    _prefetchTarefasParaATs(ats.values.expand((e) => e).toList());

    return Column(
      children: [
        _buildMonthNavigator(isMobile),
        Expanded(child: _buildCalendar(ats, isMobile)),
      ],
    );
  }

  Widget _buildMonthNavigator(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final monthNames = [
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

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 8 : 10,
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
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month - 1,
                );
              });
            },
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                style: typography.sectionTitle.copyWith(
                  fontSize: isMobile ? 15 : 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'ATs posicionadas pela Data Fim',
                style: typography.micro.copyWith(
                  fontSize: 11,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: Icon(Icons.chevron_right, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month + 1,
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Map<int, List<AT>> ats, bool isMobile) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;

    return LayoutBuilder(
      builder: (context, constraints) {
        final headerHeight = isMobile ? 40.0 : 50.0;
        final padding = isMobile ? 16.0 : 24.0;
        final spacing = 8.0;
        final availableHeight =
            constraints.maxHeight - headerHeight - padding - spacing;

        final startWeekdayAdjusted = startWeekday % 7;
        final totalCells = daysInMonth + startWeekdayAdjusted;
        final weeksNeeded = (totalCells / 7).ceil();

        final cellSpacing = 4.0;
        final totalSpacing = (weeksNeeded - 1) * cellSpacing;
        final cellHeight = (availableHeight - totalSpacing) / weeksNeeded;

        final availableWidth = constraints.maxWidth - padding;
        final totalCellSpacing = 6 * cellSpacing;
        final cellWidth = (availableWidth - totalCellSpacing) / 7;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 8 : 12),
          child: Column(
            children: [
              _buildWeekdayHeaders(isMobile),
              SizedBox(height: spacing),
              Expanded(
                child: _buildCalendarGrid(
                  ats,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  cellWidth: cellWidth,
                  cellHeight: cellHeight,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWeekdayHeaders(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return Row(
      children: weekdays.asMap().entries.map((entry) {
        final isWeekend = entry.key == 0 || entry.key == 6;
        return Expanded(
          child: Center(
            child: Text(
              entry.value,
              style: typography.labelMedium.copyWith(
                fontSize: isMobile ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: isWeekend ? colors.warning : colors.textSecondary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _prefetchTarefasParaATs(List<AT> atsList) async {
    final supabase = _supabaseOrNull;
    if (supabase == null) return;
    // Pegar IDs que ainda não temos em cache
    final missingIds = atsList
        .where((a) => !_atTarefaCache.containsKey(a.id))
        .map((a) => a.id)
        .where((id) => id.isNotEmpty)
        .toList();

    if (missingIds.isEmpty) return;

    try {
      dynamic query = supabase
          .from('tasks_ats')
          .select(
            'at_id, tasks(id, tarefa, status, coordenador, data_inicio, data_fim, tasks_executores(executores(nome)))',
          )
          .inFilter('at_id', missingIds);

      final response = await query;
      for (var item in response as List) {
        final atId = item['at_id'] as String?;
        final task = item['tasks'] as Map<String, dynamic>?;
        if (atId == null || task == null) continue;

        final tarefaId = task['id'] as String?;
        final tarefaNome = task['tarefa'] as String?;
        final tarefaStatus = task['status'] as String?;
        final tarefaCoordenador = task['coordenador'] as String?;
        final tarefaInicio = task['data_inicio']?.toString();
        final tarefaFim = task['data_fim']?.toString();

        // Montar executores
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
          _atTarefaCache[atId] = {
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

      // Evitamos sobrescrever o objeto local AT (pois At.copyWith depende da sua assinatura)
      // Como na tela de Notas ele tinha tarefas dinâmicas, faremos apenas leitura do cache visual
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('⚠️ Erro ao prefetch tarefas das ATs: $e');
    }
  }

  Widget _buildCalendarGrid(
    Map<int, List<AT>> atsDict,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();
    final itemCount = weeksNeeded * 7;

    return GridView.builder(
      shrinkWrap: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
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

        final dayATs = atsDict[day] ?? [];
        final isToday =
            day == DateTime.now().day &&
            _currentMonth.month == DateTime.now().month &&
            _currentMonth.year == DateTime.now().year;
        final colIndex = index % 7;
        final isWeekend = colIndex == 0 || colIndex == 6;

        return _buildDayCell(day, dayATs, isToday, isWeekend, isMobile);
      },
    );
  }

  Widget _buildDayCell(
    int day,
    List<AT> atsList,
    bool isToday,
    bool isWeekend,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);

    final Color bgColor = isToday
        ? accent.withValues(alpha: isDark ? 0.22 : 0.10)
        : isWeekend
            ? colors.surfaceSecondary.withValues(alpha: isDark ? 0.65 : 0.75)
            : colors.surface;

    return InkWell(
      onTap: () async {
        if (atsList.isNotEmpty) {
          await _showDayATs(day, atsList);
        }
      },
      borderRadius: BorderRadius.circular(TFRadius.r8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(
            color: isToday
                ? accent
                : SapTableStyle.enabledBorderColor(context),
            width: isToday ? 1.6 : 1,
          ),
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isToday ? 6 : 2,
                    vertical: isToday ? 1 : 0,
                  ),
                  decoration: isToday
                      ? BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(10),
                        )
                      : null,
                  child: Text(
                    day.toString(),
                    style: TextStyle(
                      fontSize: isMobile ? 11.5 : 12.5,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                      color: isToday
                          ? Colors.white
                          : (isWeekend ? colors.textSecondary : colors.textPrimary),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (atsList.isNotEmpty)
                  Text(
                    '${atsList.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            if (atsList.isNotEmpty)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: atsList.take(3).map((at) {
                      final cacheTarefa = _atTarefaCache[at.id];
                      final String? statusTarefa = cacheTarefa?['tarefa_status'];
                      final String? nomeTarefa = cacheTarefa?['tarefa_nome'];
                      final taskColor = _getTaskStatusColor(statusTarefa);

                      final sysStatus = at.statusSistema ?? '';
                      Color bgSystColor = colors.textSecondary;
                      if (sysStatus.contains('ABER')) bgSystColor = colors.warning;
                      if (sysStatus.contains('CAPC')) bgSystColor = colors.info;
                      if (sysStatus.contains('DMNV') || sysStatus.contains('ERRD')) {
                        bgSystColor = colors.danger;
                      }
                      if (sysStatus.contains('SCDM')) bgSystColor = colors.success;

                      final localCurto = at.local ?? at.edificacao ?? '';
                      final labelSegmento = localCurto.isNotEmpty
                          ? '${at.autorzTrab} · $localCurto'
                          : at.autorzTrab;
                      final tooltipMsg = [
                        'AT ${at.autorzTrab}',
                        if (localCurto.isNotEmpty) 'Local: $localCurto',
                        if (at.statusSistema != null) 'Sistema: ${at.statusSistema}',
                        if (at.statusUsuario != null) 'Usuário: ${at.statusUsuario}',
                        if (at.textoBreve != null && at.textoBreve!.isNotEmpty)
                          at.textoBreve!,
                        if (nomeTarefa != null && nomeTarefa.isNotEmpty)
                          'Tarefa: $nomeTarefa (${statusTarefa ?? '-'})',
                      ].join('\n');

                      return Tooltip(
                        message: tooltipMsg,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: bgSystColor.withValues(
                              alpha: isDark ? 0.24 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(3),
                            border: Border(
                              left: BorderSide(color: bgSystColor, width: 2.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  labelSegmento,
                                  style: TextStyle(
                                    fontSize: isMobile ? 9.5 : 10.5,
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              ),
                              if (statusTarefa != null &&
                                  statusTarefa.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: taskColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            if (atsList.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  '+${atsList.length - 3} mais',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 10,
                    color: SapTableStyle.linkColor(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDayATs(int day, List<AT> atsList) async {
    await _prefetchTarefasParaATs(atsList);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ATs do dia $day',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: atsList.length,
                itemBuilder: (context, index) {
                  final at = atsList[index];
                  return _buildATCard(at);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildATCard(AT at) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    Color badgeColor = colors.info;

    final sysStatus = at.statusSistema ?? '';
    if (sysStatus.contains('ABER')) badgeColor = colors.warning;
    if (sysStatus.contains('DMNV') || sysStatus.contains('ERRD')) {
      badgeColor = colors.danger;
    }
    if (sysStatus.contains('SCDM')) badgeColor = colors.success;

    final cacheTarefa = _atTarefaCache[at.id];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(context).pop();
          widget.onATTap?.call(at);
        },
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'AT: ${at.autorzTrab}',
                      style: typography.labelMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      at.statusSistema ?? 'S/S',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (at.localInstalacao != null &&
                  at.localInstalacao!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Local: ${at.localInstalacao}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (at.textoBreve != null) ...[
                const SizedBox(height: 6),
                Text(
                  at.textoBreve!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
              if (cacheTarefa != null) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _getTaskStatusColor(
                          cacheTarefa['tarefa_status'],
                        ).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        cacheTarefa['tarefa_status'] ?? '-',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cacheTarefa['tarefa_nome'] ?? '-',
                        style: typography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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

  Map<int, List<AT>> _getATsForMonth(List<AT> allAts) {
    final atsByDay = <int, List<AT>>{};

    for (var at in allAts) {
      if (at.dataFim != null) {
        final vencimento = at.dataFim!;

        if (vencimento.year == _currentMonth.year &&
            vencimento.month == _currentMonth.month) {
          final day = vencimento.day;
          final dayATs = atsByDay.putIfAbsent(day, () => <AT>[]);
          if (!dayATs.any((a) => a.id == at.id)) {
            dayATs.add(at);
          }
        }
      }
    }

    return atsByDay;
  }
}
