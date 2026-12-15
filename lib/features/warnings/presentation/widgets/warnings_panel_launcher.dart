import 'package:flutter/material.dart';
import '../../data/models/task_warning.dart';
import 'warnings_detail_panel.dart';
import '../../../../models/task.dart';

/// Abre o painel de alertas: drawer lateral no desktop, bottom sheet no mobile.
/// Usa addPostFrameCallback para evitar assertion no MouseTracker ao abrir durante evento de pointer.
/// [onUpdateStatus] / [onAdjustDates]: ao tocar, o caller deve fechar o painel (pop) e abrir edição.
/// [debugTaskId], [debugTaskStatus], [debugTaskStatusId]: opcionais para exibir bloco Debug no painel.
void showWarningsPanel({
  required BuildContext context,
  required String taskTarefaLabel,
  required List<TaskWarning> warnings,
  // Para enriquecer conflitos (W3) com os mesmos dados do Gantt
  // passamos a tarefa atual e a lista completa de tarefas
  Task? task,
  List<Task>? allTasks,
  VoidCallback? onUpdateStatus,
  VoidCallback? onAdjustDates,
  VoidCallback? onSnooze,
  String? debugTaskId,
  String? debugTaskStatus,
  String? debugTaskStatusId,
}) {
  if (warnings.isEmpty) return;
  if (!context.mounted) return;

  final isNarrow = MediaQuery.sizeOf(context).width < 600;

  void open() {
    if (!context.mounted) return;
    if (isNarrow) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (sheetContext) {
          final viewportHeight = MediaQuery.sizeOf(sheetContext).height;
          final textScale = MediaQuery.textScalerOf(sheetContext).scale(14) / 14;
          final hasActions =
              onUpdateStatus != null ||
              onAdjustDates != null ||
              onSnooze != null;

          final double initialChildSize;
          if (viewportHeight <= 680 || textScale >= 1.8) {
            initialChildSize = 0.88;
          } else if (textScale >= 1.4 || viewportHeight <= 760) {
            initialChildSize = 0.82;
          } else if (textScale >= 1.15 || hasActions) {
            initialChildSize = 0.72;
          } else {
            initialChildSize = 0.65;
          }

          final double minChildSize = viewportHeight <= 680 ? 0.35 : 0.3;
          const double maxChildSize = 0.96;

          return DraggableScrollableSheet(
            initialChildSize: initialChildSize,
            minChildSize: minChildSize,
            maxChildSize: maxChildSize,
            expand: false,
            builder: (ctx, scrollController) => WarningsDetailPanel(
              taskTarefaLabel: taskTarefaLabel,
              warnings: warnings,
              task: task,
              allTasks: allTasks,
              scrollController: scrollController,
              onClose: () {
                final nav = Navigator.of(ctx);
                if (nav.canPop()) nav.pop();
              },
              onUpdateStatus: onUpdateStatus,
              onAdjustDates: onAdjustDates,
              onSnooze: onSnooze,
              debugTaskId: debugTaskId,
              debugTaskStatus: debugTaskStatus,
              debugTaskStatusId: debugTaskStatusId,
            ),
          );
        },
      );
    } else {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Fechar alertas',
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (dialogContext, _, _) {
          final viewport = MediaQuery.sizeOf(dialogContext);
          return Align(
            alignment: Alignment.centerRight,
            child: Material(
              elevation: 8,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(12),
              ),
              child: Container(
                width: viewport.width < 448 ? viewport.width : 448,
                constraints: BoxConstraints(
                  maxHeight: viewport.height * 0.85,
                ),
                child: WarningsDetailPanel(
                  taskTarefaLabel: taskTarefaLabel,
                  warnings: warnings,
                  task: task,
                  allTasks: allTasks,
                  onClose: () {
                    final nav = Navigator.of(dialogContext);
                    if (nav.canPop()) nav.pop();
                  },
                  onUpdateStatus: onUpdateStatus,
                  onAdjustDates: onAdjustDates,
                  onSnooze: onSnooze,
                  debugTaskId: debugTaskId,
                  debugTaskStatus: debugTaskStatus,
                  debugTaskStatusId: debugTaskStatusId,
                ),
              ),
            ),
          );
        },
        transitionBuilder: (_, animation, _, child) {
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOut),
                ),
            child: child,
          );
        },
      );
    }
  }

  WidgetsBinding.instance.addPostFrameCallback((_) => open());
}
