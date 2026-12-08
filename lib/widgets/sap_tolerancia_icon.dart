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

  /// `true` quando o fim da tarefa (por dia) é posterior à tolerância informada.
  static bool tarefaAposData(Task task, DateTime? tolerancia) {
    if (tolerancia == null) return false;
    return _soData(task.dataFim).isAfter(_soData(tolerancia));
  }

  /// Tolerância efetiva da nota (vencimento calculado ou conclusão desejada).
  static DateTime? toleranciaNota(NotaSAP nota) =>
      nota.dataVencimento ?? nota.conclusaoDesejada;

  static bool notaForaTolerancia(Task task, NotaSAP nota) {
    if (statusEncerrado(nota.statusSistema)) return false;
    return tarefaAposData(task, toleranciaNota(nota));
  }

  static bool ordemForaTolerancia(Task task, Ordem ordem) {
    if (statusEncerrado(ordem.statusSistema)) return false;
    return tarefaAposData(task, ordem.tolerancia);
  }

  static String formatarData(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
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
    final dias = DateTime(fimTarefa.year, fimTarefa.month, fimTarefa.day)
        .difference(DateTime(tolerancia.year, tolerancia.month, tolerancia.day))
        .inDays;
    return Tooltip(
      message:
          'Fim da tarefa (${SapToleranciaRegras.formatarData(fimTarefa)}) é $dias dia(s) após a tolerância',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.red.shade600, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy, size: 13, color: Colors.red.shade700),
            const SizedBox(width: 4),
            Text(
              'Após tolerância (${SapToleranciaRegras.formatarData(tolerancia)}) +$dias d',
              style: TextStyle(
                color: Colors.red.shade700,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
