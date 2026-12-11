import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';

class ColorPickerDialog extends StatefulWidget {
  final Color initialColor;
  final String title;

  const ColorPickerDialog({
    super.key,
    required this.initialColor,
    required this.title,
  });

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late Color _selectedColor;
  late HSVColor _hsvColor;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
    _hsvColor = HSVColor.fromColor(_selectedColor);
  }

  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(context);
    final hexCode =
        '#${_selectedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    return AlertDialog(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderDefault),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Preview da cor selecionada
              Container(
                width: double.infinity,
                height: 92,
                decoration: BoxDecoration(
                  color: _selectedColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.borderDefault, width: 1),
                ),
                child: Center(
                  child: Text(
                    hexCode,
                    style: TextStyle(
                      color: _getContrastColor(_selectedColor),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Slider de Matiz (Hue)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Matiz (H): ${_hsvColor.hue.round()}°',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  Slider(
                    value: _hsvColor.hue,
                    min: 0,
                    max: 360,
                    divisions: 360,
                    label: '${_hsvColor.hue.round()}°',
                    onChanged: (value) {
                      setState(() {
                        _hsvColor = _hsvColor.withHue(value);
                        _selectedColor = _hsvColor.toColor();
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Slider de Saturação (Saturation)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saturação (S): ${(_hsvColor.saturation * 100).round()}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  Slider(
                    value: _hsvColor.saturation,
                    min: 0,
                    max: 1,
                    divisions: 100,
                    label: '${(_hsvColor.saturation * 100).round()}%',
                    onChanged: (value) {
                      setState(() {
                        _hsvColor = _hsvColor.withSaturation(value);
                        _selectedColor = _hsvColor.toColor();
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Slider de Brilho (Value/Brightness)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Brilho (V): ${(_hsvColor.value * 100).round()}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  Slider(
                    value: _hsvColor.value,
                    min: 0,
                    max: 1,
                    divisions: 100,
                    label: '${(_hsvColor.value * 100).round()}%',
                    onChanged: (value) {
                      setState(() {
                        _hsvColor = _hsvColor.withValue(value);
                        _selectedColor = _hsvColor.toColor();
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Paleta de cores rápidas
              Text(
                'Cores Rápidas',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildQuickColorButton(Colors.blue, colors),
                  _buildQuickColorButton(Colors.red, colors),
                  _buildQuickColorButton(Colors.green, colors),
                  _buildQuickColorButton(Colors.orange, colors),
                  _buildQuickColorButton(Colors.purple, colors),
                  _buildQuickColorButton(Colors.teal, colors),
                  _buildQuickColorButton(Colors.pink, colors),
                  _buildQuickColorButton(Colors.indigo, colors),
                  _buildQuickColorButton(Colors.amber, colors),
                  _buildQuickColorButton(Colors.cyan, colors),
                  _buildQuickColorButton(Colors.brown, colors),
                  _buildQuickColorButton(Colors.grey, colors),
                  _buildQuickColorButton(Colors.black, colors),
                  _buildQuickColorButton(Colors.white, colors),
                  _buildQuickColorButton(const Color(0xFF1E3A5F), colors), // Azul escuro padrão
                  _buildQuickColorButton(const Color(0xFF0D1B2A), colors), // Azul muito escuro
                  _buildQuickColorButton(const Color(0xFF0A003C), colors), // Axia Navy
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.primaryForeground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(_selectedColor),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }

  Widget _buildQuickColorButton(Color color, TFSemanticColors colors) {
    final isSelected = _selectedColor.toARGB32() == color.toARGB32();
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedColor = color;
          _hsvColor = HSVColor.fromColor(color);
        });
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? colors.primary : colors.borderDefault,
            width: isSelected ? 3 : 1,
          ),
        ),
        child: isSelected
            ? Icon(Icons.check, color: _getContrastColor(color), size: 18)
            : null,
      ),
    );
  }

  Color _getContrastColor(Color color) {
    return color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  }
}
