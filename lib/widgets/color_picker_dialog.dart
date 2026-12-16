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
  static const double _claroMaxContentWidth = 420;
  static const double _claroDesktopHorizontalPadding = 24;

  static const List<Color> _quickColors = [
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
    Colors.pink,
    Colors.indigo,
    Colors.amber,
    Colors.cyan,
    Colors.brown,
    Colors.grey,
    Colors.black,
    Colors.white,
    Color(0xFF1E3A5F), // Azul escuro padrão
    Color(0xFF0D1B2A), // Azul muito escuro
    Color(0xFF0A003C), // Axia Navy
  ];

  late Color _selectedColor;
  late HSVColor _hsvColor;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
    _hsvColor = HSVColor.fromColor(_selectedColor);
    _scrollController = ScrollController();
  }

  @override
  void didUpdateWidget(covariant ColorPickerDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialColor != widget.initialColor) {
      _selectedColor = widget.initialColor;
      _hsvColor = HSVColor.fromColor(_selectedColor);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  bool _isClaroTheme(BuildContext context, TFSemanticColors colors) {
    return Theme.of(context).brightness == Brightness.light &&
        colors.surfaceElevated.computeLuminance() > 0.5;
  }

  String _formatHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(context);
    final isClaro = _isClaroTheme(context, colors);
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final hexCode = _formatHex(_selectedColor);

    final slidersColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
      ],
    );

    final contentColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Preview da cor selecionada
        _buildColorPreview(hexCode, colors, isClaro: isClaro),
        const SizedBox(height: 20),
        if (isClaro)
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colors.primary,
              inactiveTrackColor: colors.borderDefault,
              thumbColor: colors.primary,
              overlayColor: colors.primary.withValues(alpha: 0.14),
              valueIndicatorColor: colors.primary,
              valueIndicatorTextStyle: TextStyle(
                color: colors.primaryForeground,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: slidersColumn,
          )
        else
          slidersColumn,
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
          spacing: isClaro ? 4 : 8,
          runSpacing: isClaro ? 4 : 8,
          children: [
            for (final presetColor in _quickColors)
              _buildQuickColorButton(presetColor, colors, isClaro: isClaro),
          ],
        ),
      ],
    );

    final scrollableContent = isClaro
        ? Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.only(right: 10),
              child: contentColumn,
            ),
          )
        : SingleChildScrollView(child: contentColumn);

    final titleText = Text(
      widget.title,
      style: TextStyle(
        color: colors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 18,
      ),
    );

    return AlertDialog(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      insetPadding: isClaro
          ? EdgeInsets.symmetric(
              horizontal: isCompact ? 16 : 40,
              vertical: isCompact ? 16 : 24,
            )
          : EdgeInsets.symmetric(
              horizontal: isCompact ? 16 : 40.0,
              vertical: isCompact ? 16 : 24.0,
            ),
      titlePadding: isClaro
          ? EdgeInsets.fromLTRB(
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              isCompact ? 20 : 24,
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              isCompact ? 12 : 16,
            )
          : null,
      contentPadding: isClaro
          ? EdgeInsets.fromLTRB(
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              0,
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              isCompact ? 12 : 16,
            )
          : null,
      actionsPadding: isClaro
          ? EdgeInsets.fromLTRB(
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              8,
              isCompact ? 20 : _claroDesktopHorizontalPadding,
              isCompact ? 16 : 20,
            )
          : null,
      actionsAlignment: isClaro ? MainAxisAlignment.end : null,
      actionsOverflowAlignment: isClaro ? OverflowBarAlignment.end : null,
      actionsOverflowButtonSpacing: isClaro ? 8 : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderDefault),
      ),
      title: isClaro
          ? ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _claroMaxContentWidth,
              ),
              child: titleText,
            )
          : titleText,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _claroMaxContentWidth),
        child: scrollableContent,
      ),
      actions: [
        TextButton(
          style: isClaro
              ? TextButton.styleFrom(
                  foregroundColor: colors.textPrimary,
                  side: BorderSide(color: colors.borderDefault),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  minimumSize: const Size(48, 44),
                )
              : TextButton.styleFrom(foregroundColor: colors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          style: isClaro
              ? ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.primaryForeground,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  minimumSize: const Size(48, 44),
                )
              : ElevatedButton.styleFrom(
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

  Widget _buildColorPreview(
    String hexCode,
    TFSemanticColors colors, {
    required bool isClaro,
  }) {
    if (!isClaro) {
      return Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: _selectedColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.borderDefault, width: 1),
        ),
        child: Center(
          child: Text(
            hexCode,
            style: TextStyle(
              color: _getContrastColor(
                _selectedColor,
                useWcagThreshold: true,
                blendBackground: colors.surfaceElevated,
              ),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }

    return Container(
      key: const Key('color_picker_preview'),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _selectedColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderDefault, width: 1.5),
      ),
      child: Center(
        child: Container(
          key: const Key('color_picker_hex_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.borderDefault, width: 1),
          ),
          child: Text(
            hexCode,
            key: const Key('color_picker_hex_text'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickColorButton(
    Color color,
    TFSemanticColors colors, {
    required bool isClaro,
  }) {
    final isSelected = _selectedColor.toARGB32() == color.toARGB32();
    void onSelect() {
      setState(() {
        _selectedColor = color;
        _hsvColor = HSVColor.fromColor(color);
      });
    }

    if (!isClaro) {
      final presetHex = _formatHex(color);
      final checkColor = _getContrastColor(
        color,
        useWcagThreshold: true,
        blendBackground: colors.surfaceElevated,
      );
      return Semantics(
        button: true,
        selected: isSelected,
        label: 'Cor rápida $presetHex',
        child: InkWell(
          onTap: onSelect,
          customBorder: const CircleBorder(),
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
                ? Icon(Icons.check, color: checkColor, size: 18)
                : null,
          ),
        ),
      );
    }

    final presetHex = _formatHex(color);
    final checkColor = _getContrastColor(
      color,
      useWcagThreshold: true,
      blendBackground: colors.surfaceElevated,
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Cor rápida $presetHex',
      child: Tooltip(
        message: presetHex,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            key: Key('color_picker_preset_$presetHex'),
            onTap: onSelect,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? colors.primary : colors.borderDefault,
                      width: isSelected ? 3 : 1.5,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.24),
                              blurRadius: 0,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? Icon(Icons.check, color: checkColor, size: 18)
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _getContrastColor(
    Color color, {
    bool useWcagThreshold = false,
    Color? blendBackground,
  }) {
    final effectiveColor = blendBackground != null
        ? Color.alphaBlend(color, blendBackground)
        : color;
    if (!useWcagThreshold) {
      return effectiveColor.computeLuminance() > 0.5
          ? Colors.black
          : Colors.white;
    }
    final luminance = effectiveColor.computeLuminance();
    final contrastWithBlack = (luminance + 0.05) / 0.05;
    final contrastWithWhite = 1.05 / (luminance + 0.05);
    return contrastWithBlack >= contrastWithWhite
        ? Colors.black
        : Colors.white;
  }
}
