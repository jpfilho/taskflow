import 'package:flutter/material.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/task.dart';

/// Regras compartilhadas de "tarefa programada após a tolerância" para Notas SAP e Ordens.
/// Usadas tanto no círculo da tabela quanto nos cards dos formulários de vínculos,
/// para que os dois pontos de UI nunca divirjam.
class SapToleranciaRegras {
  SapToleranciaRegras._();

  /// Status do sistema SAP considerados encerrados (não entram na verificação).
  static bool statusEncerrado(String? statusSistema) {
    final s = (statusSistema ?? '').toUpperCase();
    return s.contains('MSEN') ||
        s.contains('ENCE') ||
        s.contains('ENTE') ||
        s.contains('CONC') ||
        s.contains('CANC');
  }

  static DateTime _soData(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Converte [DateTime] ou `String` ISO em [DateTime], ou `null`.
  static DateTime? parseData(dynamic valor) {
    if (valor == null) return null;
    if (valor is DateTime) return valor;
    if (valor is String) {
      final trimmed = valor.trim();
      if (trimmed.isEmpty) return null;
      return DateTime.tryParse(trimmed);
    }
    return null;
  }

  /// `true` quando [dataFimTarefa] (por dia) é posterior à [tolerancia].
  static bool dataFimAposTolerancia(
    DateTime? dataFimTarefa,
    DateTime? tolerancia,
  ) {
    if (dataFimTarefa == null || tolerancia == null) return false;
    return _soData(dataFimTarefa).isAfter(_soData(tolerancia));
  }

  /// Diferença inteira em dias civis entre [fimTarefa] e [tolerancia].
  static int diasAposTolerancia(DateTime fimTarefa, DateTime tolerancia) =>
      _soData(fimTarefa).difference(_soData(tolerancia)).inDays;

  /// `true` quando o fim da tarefa (por dia) é posterior à tolerância informada.
  static bool tarefaAposData(Task task, DateTime? tolerancia) =>
      dataFimAposTolerancia(task.dataFim, tolerancia);

  /// Tolerância efetiva da nota (vencimento calculado ou conclusão desejada).
  static DateTime? toleranciaNota(NotaSAP nota) =>
      nota.dataVencimento ?? nota.conclusaoDesejada;

  static bool notaForaTolerancia(Task task, NotaSAP nota) =>
      notaComFimForaTolerancia(nota, task.dataFim);

  static bool notaComFimForaTolerancia(NotaSAP nota, DateTime? dataFimTarefa) {
    if (statusEncerrado(nota.statusSistema)) return false;
    return dataFimAposTolerancia(dataFimTarefa, toleranciaNota(nota));
  }

  static bool ordemForaTolerancia(Task task, Ordem ordem) =>
      ordemComFimForaTolerancia(ordem, task.dataFim);

  static bool ordemComFimForaTolerancia(Ordem ordem, DateTime? dataFimTarefa) {
    if (statusEncerrado(ordem.statusSistema)) return false;
    return dataFimAposTolerancia(dataFimTarefa, ordem.tolerancia);
  }

  /// Retorna a maior `data_fim` entre as tarefas vinculadas em [vinculacoes]
  /// que ultrapassa [tolerancia], ou `null` caso nenhuma ultrapasse ou o item
  /// esteja encerrado.
  static DateTime? maiorFimAposTolerancia(
    List<Map<String, dynamic>>? vinculacoes,
    DateTime? tolerancia, {
    required String? statusSistema,
  }) {
    if (vinculacoes == null ||
        vinculacoes.isEmpty ||
        tolerancia == null ||
        statusEncerrado(statusSistema)) {
      return null;
    }
    DateTime? maior;
    for (final v in vinculacoes) {
      final tarefa = v['tarefa'] as Map<String, dynamic>?;
      final fim = parseData(tarefa?['data_fim']);
      if (dataFimAposTolerancia(fim, tolerancia)) {
        if (maior == null || fim!.isAfter(maior)) {
          maior = fim;
        }
      }
    }
    return maior;
  }

  static String formatarData(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }
}

/// Ícone com indicador circular vermelho usado nas telas de Notas SAP e Ordens
/// quando alguma tarefa vinculada está programada após a data de tolerância.
class SapToleranciaCirculoIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color color;
  final DateTime? tolerancia;
  final DateTime? fimTarefa;
  final bool isMobile;
  final Key? badgeKey;

  const SapToleranciaCirculoIcon({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
    required this.tolerancia,
    required this.fimTarefa,
    this.isMobile = false,
    this.badgeKey,
  });

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: size, color: color);
    if (tolerancia == null ||
        fimTarefa == null ||
        !SapToleranciaRegras.dataFimAposTolerancia(fimTarefa, tolerancia)) {
      return iconWidget;
    }

    final dias = SapToleranciaRegras.diasAposTolerancia(fimTarefa!, tolerancia!);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.red.shade400 : Colors.red.shade600;
    final bgColor = Colors.red.withValues(alpha: isDark ? 0.16 : 0.08);

    return Tooltip(
      message:
          'Tarefa programada após a tolerância (${SapToleranciaRegras.formatarData(tolerancia!)}) — fim em ${SapToleranciaRegras.formatarData(fimTarefa!)} (+$dias d)',
      child: Container(
        key: badgeKey,
        padding: EdgeInsets.all(isMobile ? 2 : 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: iconWidget,
      ),
    );
  }
}

/// Ícone de Nota SAP ou Ordem com indicador circular quando a tarefa
/// está programada após a menor data de tolerância vinculada (não encerrada).
class SapToleranciaIcon extends StatelessWidget {
  final Task task;
  final IconData icon;
  final double size;
  final Color color;
  final DateTime? menorTolerancia;
  final bool hasVinculos;
  final bool isMobile;

  const SapToleranciaIcon({
    super.key,
    required this.task,
    required this.icon,
    required this.size,
    required this.color,
    required this.menorTolerancia,
    required this.hasVinculos,
    this.isMobile = false,
  });

  static bool isTaskAposTolerancia(Task task, DateTime? menorTolerancia) =>
      SapToleranciaRegras.tarefaAposData(task, menorTolerancia);

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: size, color: color);
    if (!hasVinculos || !isTaskAposTolerancia(task, menorTolerancia)) {
      return iconWidget;
    }

    return Tooltip(
      message:
          'Tarefa programada após a tolerância (${SapToleranciaRegras.formatarData(menorTolerancia!)})',
      child: Container(
        padding: EdgeInsets.all(isMobile ? 2 : 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.red.withValues(alpha: 0.08),
          border: Border.all(
            color: Colors.red.shade600,
            width: 1.5,
          ),
        ),
        child: iconWidget,
      ),
    );
  }
}

/// Selo exibido nos cards de Notas/Ordens vinculadas quando a tarefa
/// está programada após a tolerância daquele item.
class ForaToleranciaBadge extends StatelessWidget {
  final DateTime tolerancia;
  final DateTime fimTarefa;

  const ForaToleranciaBadge({
    super.key,
    required this.tolerancia,
    required this.fimTarefa,
  });

  @override
  Widget build(BuildContext context) {
    final dias = SapToleranciaRegras.diasAposTolerancia(fimTarefa, tolerancia);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? Colors.red.shade300 : Colors.red.shade700;
    final borderColor = isDark ? Colors.red.shade400 : Colors.red.shade600;
    final bgColor = Colors.red.withValues(alpha: isDark ? 0.16 : 0.08);
    return Tooltip(
      message:
          'Fim da tarefa (${SapToleranciaRegras.formatarData(fimTarefa)}) é $dias dia(s) após a tolerância',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy, size: 13, color: fgColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'Após tolerância (${SapToleranciaRegras.formatarData(tolerancia)}) +$dias d',
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip de filtro rápido em 1 clique para destacar itens com tarefas programadas
/// após a data de tolerância, exibindo contador dinâmico.
class SapFiltroAposToleranciaChip extends StatelessWidget {
  final Key? chipKey;
  final bool selected;
  final int count;
  final bool compact;
  final VoidCallback onTap;

  const SapFiltroAposToleranciaChip({
    super.key,
    this.chipKey,
    required this.selected,
    required this.count,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasAlert = count > 0;
    final Color bg;
    final Color border;
    final Color fg;

    if (selected) {
      bg = isDark ? Colors.red.shade400 : Colors.red.shade700;
      border = bg;
      fg = isDark ? const Color(0xFF0F172A) : Colors.white;
    } else if (hasAlert) {
      bg = Colors.red.withValues(alpha: isDark ? 0.14 : 0.08);
      border = isDark ? Colors.red.shade400 : Colors.red.shade600;
      fg = isDark ? Colors.red.shade300 : Colors.red.shade700;
    } else {
      bg = Theme.of(context).colorScheme.surface;
      border = isDark ? Colors.white24 : Colors.black26;
      fg = isDark ? Colors.white70 : Colors.black54;
    }

    final labelText = compact
        ? (count > 0 ? '$count' : '')
        : (count > 0 ? 'Após tolerância ($count)' : 'Após tolerância');

    return Tooltip(
      message: 'Filtrar itens com tarefa programada após a data de tolerância',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: chipKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border, width: selected ? 1.5 : 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_busy, size: 14, color: fg),
                if (labelText.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text(
                    labelText,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
}
