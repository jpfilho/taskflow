import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../domain/models/llm_model_config.dart';

class ModelSelector extends StatelessWidget {
  final String selectedModelName;
  final ValueChanged<String> onModelChanged;
  final List<LlmModelConfig>? availableModels;
  final String? providerLabel;

  const ModelSelector({
    super.key,
    required this.selectedModelName,
    required this.onModelChanged,
    this.availableModels,
    this.providerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final baseList = (availableModels != null && availableModels!.isNotEmpty)
        ? availableModels!
        : defaultGatewayModels;

    final seen = <String>{};
    final effectiveModels = <LlmModelConfig>[];
    for (final m in baseList) {
      if (seen.add(m.name)) {
        effectiveModels.add(m);
      }
    }
    if (!seen.contains(selectedModelName) && selectedModelName.trim().isNotEmpty) {
      effectiveModels.insert(
        0,
        LlmModelConfig(
          provider: 'gateway',
          name: selectedModelName,
          label: 'Modelo configurado ($selectedModelName)',
          description: 'Roteado automaticamente para o provedor ativo no Gateway IA.',
        ),
      );
    }

    final activeValue = effectiveModels.any((m) => m.name == selectedModelName)
        ? selectedModelName
        : effectiveModels.first.name;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          providerLabel != null && providerLabel!.trim().isNotEmpty
              ? 'Modelo de IA ($providerLabel)'
              : 'Modelo de IA (Gateway Multi-Provedor)',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(TFRadius.r8),
            border: Border.all(
              color: colors.borderDefault,
              width: 1,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: activeValue,
              isExpanded: true,
              dropdownColor: colors.surfaceElevated,
              icon: Icon(
                Icons.arrow_drop_down,
                color: colors.textSecondary,
              ),
              items: effectiveModels.map((model) {
                return DropdownMenuItem<String>(
                  value: model.name,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        model.label,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (model.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          model.description,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: colors.textSecondary,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  onModelChanged(val);
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
