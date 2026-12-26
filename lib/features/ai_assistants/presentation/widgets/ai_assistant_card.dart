import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../domain/models/ai_assistant_config.dart';

class AiAssistantCard extends StatelessWidget {
  final AiAssistantConfig assistant;
  final VoidCallback onEdit;
  final VoidCallback onTest;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const AiAssistantCard({
    super.key,
    required this.assistant,
    required this.onEdit,
    required this.onTest,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;
    final DateFormat formatter = DateFormat('dd/MM/yyyy HH:mm');
    final modelBadge = assistant.modelName.split('/').last.toUpperCase();

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderDefault, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Icon(
                  Icons.smart_toy_outlined,
                  size: 18,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assistant.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Text(
                        modelBadge,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Text(
              assistant.description.isNotEmpty
                  ? assistant.description
                  : 'Sem descrição fornecida.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: colors.textSecondary,
                    height: 1.35,
                  ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Atualizado: ${formatter.format(assistant.updatedAt)}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      color: colors.textMuted,
                    ),
              ),
              Text(
                'v${assistant.versions.length}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
              ),
            ],
          ),
          Divider(height: 18, color: colors.borderSubtle),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onTest,
                  icon: const Icon(Icons.chat_outlined, size: 16),
                  label: const Text('Conversar / Testar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.infoBackground,
                    foregroundColor: isDark ? colors.info : colors.infoForeground,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18),
                tooltip: 'Editar Assistente',
                color: colors.textSecondary,
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
              ),
              IconButton(
                icon: const Icon(Icons.copy_outlined, size: 18),
                tooltip: 'Duplicar',
                color: colors.textSecondary,
                visualDensity: VisualDensity.compact,
                onPressed: onDuplicate,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                tooltip: 'Excluir',
                color: colors.danger,
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
