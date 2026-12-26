import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';

class PromptEditorField extends StatelessWidget {
  final String label;
  final String hintText;
  final TextEditingController controller;
  final int maxLines;
  final IconData? icon;

  const PromptEditorField({
    super.key,
    required this.label,
    required this.hintText,
    required this.controller,
    this.maxLines = 4,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: colors.textPrimary,
              ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: colors.textMuted,
                ),
            filled: true,
            fillColor: colors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TFRadius.r8),
              borderSide: BorderSide(color: colors.borderDefault, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TFRadius.r8),
              borderSide: BorderSide(color: colors.borderDefault, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TFRadius.r8),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
