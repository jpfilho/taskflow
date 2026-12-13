import 'package:flutter/material.dart';

import '../design_system/taskflow_design_system.dart';
import '../models/ordem.dart';
import '../utils/clipboard_helper.dart';
import '../utils/responsive.dart';
import 'common/sap_table_style.dart';

class OrdemCalendarView extends StatefulWidget {
  final List<Ordem> ordens;
  final void Function(Ordem)? onOrdemTap;

  const OrdemCalendarView({
    super.key,
    required this.ordens,
    this.onOrdemTap,
  });

  @override
  State<OrdemCalendarView> createState() => _OrdemCalendarViewState();
}

class _OrdemCalendarViewState extends State<OrdemCalendarView> {
  DateTime _currentMonth = DateTime.now();

  bool _isLightOnlyTheme(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) return false;
    final colors = context.tfColors;
    return colors.primary != TFPrimitiveColors.axiaBlue &&
        colors.background != TFPrimitiveColors.axiaOffWhite;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isLightNarrow = isMobile && _isLightOnlyTheme(context);
    final colors = context.tfColors;
    final ordensDoMes = _getOrdensForMonth(widget.ordens);

    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          _buildMonthNavigator(isMobile, isLightNarrow: isLightNarrow),
          Expanded(
            child: _buildCalendar(
              ordensDoMes,
              isMobile,
              isLightNarrow: isLightNarrow,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthNavigator(bool isMobile, {required bool isLightNarrow}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isLightNarrow ? 6 : (isMobile ? 10 : 14),
        vertical: isLightNarrow ? 6 : (isMobile ? 8 : 10),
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
            padding: isLightNarrow ? EdgeInsets.zero : null,
            constraints: isLightNarrow
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            icon: Icon(Icons.chevron_left, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
              });
            },
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatMonthYear(_currentMonth),
                  textAlign: isLightNarrow ? TextAlign.center : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.sectionTitle.copyWith(
                    fontSize: isMobile ? 15 : 18,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ordens posicionadas pela Data de Tolerância',
                  textAlign: isLightNarrow ? TextAlign.center : null,
                  maxLines: isLightNarrow ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: (isLightNarrow ? typography.caption : typography.micro)
                      .copyWith(
                    fontSize: 11,
                    fontWeight: isLightNarrow ? FontWeight.w500 : null,
                    height: isLightNarrow ? 1.2 : null,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Próximo mês',
            padding: isLightNarrow ? EdgeInsets.zero : null,
            constraints: isLightNarrow
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            icon: Icon(Icons.chevron_right, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(
    Map<int, List<Ordem>> ordens,
    bool isMobile, {
    required bool isLightNarrow,
  }) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday % 7; // 0 = domingo
    final cellSpacing = isMobile ? 3.0 : 4.0;
    final weeksNeeded = ((daysInMonth + startWeekday) / 7).ceil();
    final now = DateTime.now();

    return Padding(
      padding: EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        children: [
          _buildWeekdayHeaders(isMobile),
          const SizedBox(height: 6),
          // LayoutBuilder DENTRO do Expanded mede apenas a área efetivamente
          // disponível após padding e cabeçalho dos dias — garante que meses
          // de 6 semanas exibam a última linha inteira sem corte.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalVSpacing = (weeksNeeded - 1) * cellSpacing;
                final totalHSpacing = 6 * cellSpacing;
                final cellHeight =
                    ((constraints.maxHeight - totalVSpacing) / weeksNeeded)
                        .clamp(1.0, double.infinity);
                final cellWidth =
                    ((constraints.maxWidth - totalHSpacing) / 7)
                        .clamp(1.0, double.infinity);

                return GridView.builder(
                  padding: isLightNarrow ? EdgeInsets.zero : null,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: cellSpacing,
                    crossAxisSpacing: cellSpacing,
                    childAspectRatio: cellWidth / cellHeight,
                  ),
                  itemCount: weeksNeeded * 7,
                  itemBuilder: (context, index) {
                    if (index < startWeekday) return const SizedBox.shrink();
                    final day = index - startWeekday + 1;
                    if (day > daysInMonth) return const SizedBox.shrink();
                    final dayOrdens = ordens[day] ?? [];
                    final isToday = day == now.day &&
                        _currentMonth.month == now.month &&
                        _currentMonth.year == now.year;
                    return isLightNarrow
                        ? _buildLightNarrowDayCell(day, dayOrdens, isToday)
                        : _buildDayCell(day, dayOrdens, isToday, isMobile);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders(bool isMobile) {
    final colors = context.tfColors;
    final headers = isMobile
        ? const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']
        : const ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: headers
          .map(
            (h) => Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    h,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                      fontSize: isMobile ? 11 : 12,
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildLightNarrowDayCell(
    int day,
    List<Ordem> ordens,
    bool isToday,
  ) {
    final colors = context.tfColors;
    final todayAccent = colors.primary;
    final cellBg =
        isToday ? todayAccent.withValues(alpha: 0.08) : colors.surface;
    final borderColor =
        isToday ? todayAccent : SapTableStyle.enabledBorderColor(context);

    final statusColors = <Color>[];
    for (final o in ordens) {
      final col = _statusColor(o.statusSistema);
      if (!statusColors.contains(col)) {
        statusColors.add(col);
      }
      if (statusColors.length == 3) break;
    }
    final primaryStatusColor =
        ordens.isNotEmpty ? _statusColor(ordens.first.statusSistema) : todayAccent;

    return Semantics(
      button: ordens.isNotEmpty,
      label: ordens.isEmpty
          ? 'Dia $day'
          : 'Dia $day, ${ordens.length} ${ordens.length == 1 ? 'ordem' : 'ordens'}',
      child: Material(
        color: cellBg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: ordens.isEmpty ? null : () => _showDayOrdens(day, ordens),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: borderColor,
                width: isToday ? 1.6 : 1.0,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isToday ? 5 : 1,
                      vertical: isToday ? 1 : 0,
                    ),
                    decoration: isToday
                        ? BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(999),
                          )
                        : null,
                    child: Text(
                      '$day',
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: isToday
                            ? colors.primaryForeground
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (ordens.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    primaryStatusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: primaryStatusColor.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                              child: Text(
                                '${ordens.length}',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < statusColors.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 2),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: statusColors[i],
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(
    int day,
    List<Ordem> ordens,
    bool isToday,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayAccent = isDark ? colors.info : colors.primary;
    final cellBg = isToday
        ? todayAccent.withValues(alpha: isDark ? 0.14 : 0.08)
        : colors.surface;
    final borderColor =
        isToday ? todayAccent : SapTableStyle.enabledBorderColor(context);

    return Material(
      color: cellBg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: ordens.isEmpty ? null : () => _showDayOrdens(day, ordens),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: isToday ? 1.6 : 1.0,
            ),
          ),
          padding: EdgeInsets.all(isMobile ? 4 : 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                      '$day',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: isMobile ? 12 : 13,
                        color: isToday
                            ? colors.primaryForeground
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (ordens.isNotEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: ordens
                          .take(3)
                          .map((o) => _buildPill(o, isMobile))
                          .toList(),
                    ),
                  ),
                ),
              if (ordens.length > 3)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '+${ordens.length - 3} ordens',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: todayAccent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPill(Ordem ordem, bool isMobile) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusCol = _statusColor(ordem.statusSistema);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 3),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 5 : 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: statusCol.withValues(alpha: isDark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: statusCol.withValues(alpha: isDark ? 0.55 : 0.38),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ordem.ordem,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: isMobile ? 10.5 : 11.5,
              color: colors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if ((ordem.textoBreve ?? '').isNotEmpty)
            Text(
              ordem.textoBreve!,
              style: TextStyle(
                fontSize: isMobile ? 9.5 : 10.5,
                color: colors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  Future<void> _showDayOrdens(int day, List<Ordem> ordens) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.tfColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final colors = sheetContext.tfColors;
        final isLightNarrow = Responsive.isMobile(sheetContext) &&
            _isLightOnlyTheme(sheetContext);
        return SafeArea(
          top: false,
          bottom: isLightNarrow,
          child: Container(
            padding: isLightNarrow
                ? const EdgeInsets.fromLTRB(12, 14, 12, 12)
                : const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: isLightNarrow
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ordens em ${_formatDay(day)}',
                            style: TextStyle(
                              fontSize: isLightNarrow ? 16.5 : 18,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          if (isLightNarrow) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${ordens.length} ${ordens.length == 1 ? 'ordem' : 'ordens'}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar lista do dia',
                      icon: Icon(Icons.close, color: colors.textPrimary),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                SizedBox(height: isLightNarrow ? 8 : 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: ordens.length,
                    itemBuilder: (context, index) => isLightNarrow
                        ? _buildLightNarrowOrdemCard(ordens[index])
                        : _buildOrdemCard(ordens[index]),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLightNarrowOrdemCard(Ordem ordem) {
    final colors = context.tfColors;
    final statusCol = _statusColor(ordem.statusSistema);
    final rawTipo = ordem.tipo?.trim() ?? '';
    final tipoLabel = rawTipo.isEmpty ? '-' : rawTipo.toUpperCase();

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
        onTap:
            widget.onOrdemTap != null ? () => widget.onOrdemTap!(ordem) : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    constraints: const BoxConstraints(maxWidth: 115),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusCol.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statusCol.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      tipoLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ordem.ordem,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copiar número da ordem',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    icon: Icon(
                      Icons.copy,
                      size: 20,
                      color: colors.primary,
                    ),
                    onPressed: () => _copiar(ordem.ordem),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ordem.textoBreve ?? 'Sem descrição',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if ((ordem.local ?? '').isNotEmpty)
                      Text(
                        'Local: ${ordem.local}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    if ((ordem.localInstalacao ?? '').isNotEmpty)
                      Text(
                        'Instalação: ${ordem.localInstalacao}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    if (ordem.tolerancia != null)
                      Text(
                        'Tolerância: ${_formatDate(ordem.tolerancia!)}',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    if ((ordem.statusSistema ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: statusCol,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Status: ${ordem.statusSistema}',
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrdemCard(Ordem ordem) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusCol = _statusColor(ordem.statusSistema);

    return Card(
      color: colors.surfaceSecondary,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusCol.withValues(alpha: isDark ? 0.25 : 0.15),
          child: Text(
            (ordem.tipo ?? '-').toUpperCase().padRight(2).substring(0, 2),
            style: TextStyle(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        title: Text(
          '${ordem.ordem} • ${ordem.textoBreve ?? 'Sem descrição'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((ordem.local ?? '').isNotEmpty)
              Text(
                'Local: ${ordem.local}',
                style: TextStyle(color: colors.textSecondary),
              ),
            if ((ordem.localInstalacao ?? '').isNotEmpty)
              Text(
                'Instalação: ${ordem.localInstalacao}',
                style: TextStyle(color: colors.textSecondary),
              ),
            if (ordem.tolerancia != null)
              Text(
                'Tolerância: ${_formatDate(ordem.tolerancia!)}',
                style: TextStyle(color: colors.textSecondary),
              ),
            if ((ordem.statusSistema ?? '').isNotEmpty)
              Text(
                'Status: ${ordem.statusSistema}',
                style: TextStyle(color: colors.textSecondary),
              ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Copiar número da ordem',
          icon: Icon(
            Icons.copy,
            color: isDark ? colors.info : colors.primary,
          ),
          onPressed: () => _copiar(ordem.ordem),
        ),
        onTap:
            widget.onOrdemTap != null ? () => widget.onOrdemTap!(ordem) : null,
      ),
    );
  }

  Future<void> _copiar(String texto) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: 'Ordem copiada!',
      errorMessage: 'Não foi possível copiar a ordem.',
      duration: const Duration(seconds: 1),
    );
  }

  Map<int, List<Ordem>> _getOrdensForMonth(List<Ordem> ordens) {
    final Map<int, List<Ordem>> mapa = {};
    for (final o in ordens) {
      if (o.tolerancia == null) continue;
      if (o.tolerancia!.year == _currentMonth.year &&
          o.tolerancia!.month == _currentMonth.month) {
        mapa.putIfAbsent(o.tolerancia!.day, () => []);
        mapa[o.tolerancia!.day]!.add(o);
      }
    }
    return mapa;
  }

  String _formatMonthYear(DateTime date) {
    const months = [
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
    return '${months[date.month - 1]} ${date.year}';
  }

  String _formatDay(int day) {
    return '$day/${_currentMonth.month.toString().padLeft(2, '0')}/${_currentMonth.year}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Color _statusColor(String? status) {
    if (status == null) return Colors.grey;
    final up = status.toUpperCase();
    if (up.contains('ABER')) return Colors.orange;
    if (up.contains('CAPC')) return Colors.blue;
    if (up.contains('DMNV')) return Colors.red;
    if (up.contains('ERRD')) return Colors.red;
    if (up.contains('SCDM')) return Colors.green;
    return Colors.blueGrey;
  }
}
