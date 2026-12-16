import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';

class ChatFeedbackForm extends StatefulWidget {
  final Map<String, dynamic> itemInfo;
  final String refType;
  final Function(Map<String, dynamic>) onChanged;
  final Map<String, dynamic>? initialData;

  const ChatFeedbackForm({
    super.key,
    required this.itemInfo,
    required this.refType,
    required this.onChanged,
    this.initialData,
  });

  @override
  State<ChatFeedbackForm> createState() => _ChatFeedbackFormState();
}

class _ChatFeedbackFormState extends State<ChatFeedbackForm> {
  static const List<String> _statusOptions = [
    'NÃO INFORMADO',
    'SIM',
    'NÃO',
    'PARCIAL',
  ];

  static const List<String> _motivoOptions = [
    'Falta de material',
    'Falta de tempo',
    'Impedimento operacional',
    'Outro',
  ];

  String _statusExecucao = 'NÃO INFORMADO';
  double _percentual = 0.0;
  String? _motivoNaoExecucao;
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _statusFocusNode = FocusNode();
  final FocusNode _sliderFocusNode = FocusNode();
  final FocusNode _motivoFocusNode = FocusNode();
  final FocusNode _commentFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _syncFromWidget(resetComment: true);
  }

  @override
  void didUpdateWidget(covariant ChatFeedbackForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemInfo['id'] != widget.itemInfo['id'] ||
        oldWidget.initialData != widget.initialData) {
      _syncFromWidget(resetComment: true);
    }
  }

  void _syncFromWidget({bool resetComment = false}) {
    final data = widget.initialData;
    if (data == null) {
      _statusExecucao = 'NÃO INFORMADO';
      _percentual = 0.0;
      _motivoNaoExecucao = null;
      if (resetComment) _commentController.text = '';
      return;
    }
    final rawStatus = data['status']?.toString();
    _statusExecucao = _statusOptions.contains(rawStatus)
        ? rawStatus!
        : 'NÃO INFORMADO';
    final rawPct = data['percentual'];
    final parsedPct = rawPct is num
        ? rawPct.toDouble()
        : double.tryParse(rawPct?.toString() ?? '') ?? 0.0;
    _percentual = parsedPct.clamp(0.0, 100.0).toDouble();
    final rawMotivo = data['motivoNaoExecucao']?.toString();
    _motivoNaoExecucao = _motivoOptions.contains(rawMotivo)
        ? rawMotivo
        : null;
    if (resetComment) {
      _commentController.text = data['comentario']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _statusFocusNode.dispose();
    _sliderFocusNode.dispose();
    _motivoFocusNode.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  void _notifyChanges() {
    widget.onChanged({
      'status': _statusExecucao,
      'percentual': _percentual,
      'motivoNaoExecucao': _motivoNaoExecucao,
      'comentario': _commentController.text,
    });
  }

  InputDecoration _buildInputDecoration({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
    String? hintText,
    EdgeInsetsGeometry? contentPadding,
  }) {
    final defaultBorder = OutlineInputBorder(
      borderRadius: radius.borderSm,
      borderSide: BorderSide(
        color: colors.borderDefault,
        width: borders.widthSubtle,
      ),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: radius.borderSm,
      borderSide: BorderSide(
        color: colors.borderFocus,
        width: borders.widthFocus,
      ),
    );

    return InputDecoration(
      hintText: hintText,
      hintMaxLines: 2,
      hintStyle: typography.bodyLarge.copyWith(color: colors.textSecondary),
      filled: true,
      fillColor: colors.surface,
      constraints: const BoxConstraints(minHeight: 48),
      contentPadding:
          contentPadding ??
          EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.md),
      border: defaultBorder,
      enabledBorder: defaultBorder,
      focusedBorder: focusedBorder,
    );
  }

  Widget _buildStatusDropdown({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
  }) {
    return ListenableBuilder(
      listenable: _statusFocusNode,
      builder: (context, _) {
        return InputDecorator(
          isFocused: _statusFocusNode.hasFocus,
          decoration: _buildInputDecoration(
            colors: colors,
            typography: typography,
            spacing: spacing,
            radius: radius,
            borders: borders,
            contentPadding: EdgeInsets.zero,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: const ValueKey('chat_feedback_status_dropdown'),
              value: _statusExecucao,
              focusNode: _statusFocusNode,
              focusColor: colors.focus,
              isExpanded: true,
              itemHeight: null,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.xs,
              ),
              dropdownColor: colors.surfaceElevated,
              borderRadius: radius.borderSm,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: colors.textSecondary,
              ),
              style: typography.bodyLarge.copyWith(color: colors.textPrimary),
              items: _statusOptions
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option,
                      child: Text(option, softWrap: true),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _statusExecucao = val;
                    if (val == 'SIM') {
                      _percentual = 100;
                      _motivoNaoExecucao = null;
                    } else if (val == 'NÃO') {
                      _percentual = 0;
                    } else if (val == 'PARCIAL') {
                      if (_percentual >= 100) {
                        _percentual = 99;
                      }
                    } else if (val == 'NÃO INFORMADO') {
                      _motivoNaoExecucao = null;
                    }
                  });
                  _notifyChanges();
                }
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildPercentageSlider({
    required double sliderValue,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFRadius radius,
    required TFBorders borders,
  }) {
    return ListenableBuilder(
      listenable: _sliderFocusNode,
      builder: (context, _) {
        final hasFocus = _sliderFocusNode.hasFocus;
        return Container(
          key: const ValueKey('chat_feedback_percent_slider_container'),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            borderRadius: radius.borderSm,
            border: Border.all(
              color: hasFocus ? colors.borderFocus : Colors.transparent,
              width: borders.widthFocus,
            ),
          ),
          alignment: Alignment.center,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colors.primary,
              inactiveTrackColor: colors.borderDefault,
              thumbColor: colors.primary,
              overlayColor: colors.focus,
              valueIndicatorColor: colors.primary,
              valueIndicatorTextStyle: typography.labelMedium.copyWith(
                color: colors.primaryForeground,
              ),
              trackHeight: 4,
            ),
            child: Slider(
              key: const ValueKey('chat_feedback_percent_slider'),
              focusNode: _sliderFocusNode,
              value: sliderValue,
              min: 0,
              max: 99,
              divisions: 99,
              label: '${sliderValue.round()}%',
              onChanged: (val) {
                setState(() => _percentual = val);
                _notifyChanges();
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildMotivoDropdown({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFBorders borders,
  }) {
    return DropdownButtonFormField<String>(
      key: const ValueKey('chat_feedback_motivo_dropdown'),
      focusNode: _motivoFocusNode,
      focusColor: colors.focus,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      dropdownColor: colors.surfaceElevated,
      borderRadius: radius.borderSm,
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: colors.textSecondary,
      ),
      style: typography.bodyLarge.copyWith(color: colors.textPrimary),
      hint: Text(
        'Selecione um motivo',
        style: typography.bodyLarge.copyWith(color: colors.textSecondary),
        softWrap: true,
      ),
      decoration: _buildInputDecoration(
        colors: colors,
        typography: typography,
        spacing: spacing,
        radius: radius,
        borders: borders,
        contentPadding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xs,
        ),
      ),
      initialValue: _motivoNaoExecucao,
      items: _motivoOptions
          .map(
            (option) => DropdownMenuItem<String>(
              value: option,
              child: Text(option, softWrap: true),
            ),
          )
          .toList(),
      onChanged: (val) {
        setState(() => _motivoNaoExecucao = val);
        _notifyChanges();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tfTheme =
        theme.extension<TaskFlowThemeExtension>() ??
        (theme.brightness == Brightness.dark
            ? TaskFlowThemeExtension.dark()
            : TaskFlowThemeExtension.light());
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final isClaro =
        theme.brightness == Brightness.light &&
        colors.primary != TFPrimitiveColors.axiaBlue;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompactLayout = availableWidth < 420 || textScale > 1.15;

        final labelStyle = typography.labelLarge.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        );

        final statusLabel = Text('Executado?', style: labelStyle);
        final statusDropdown = _buildStatusDropdown(
          colors: colors,
          typography: typography,
          spacing: spacing,
          radius: radius,
          borders: borders,
        );

        final sliderValue = _percentual.clamp(0.0, 99.0).toDouble();
        final sliderLabel = Text('% Execução:', style: labelStyle);
        final percentageBadge = Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            color: isClaro ? colors.surfaceSecondary : colors.surfaceElevated,
            borderRadius: radius.borderSm,
            border: Border.all(
              color: colors.borderSubtle,
              width: borders.widthSubtle,
            ),
          ),
          child: Text(
            '${_percentual.round()}%',
            style: typography.labelLarge.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
        final sliderControl = _buildPercentageSlider(
          sliderValue: sliderValue,
          colors: colors,
          typography: typography,
          radius: radius,
          borders: borders,
        );

        return Card(
          color: colors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: isClaro ? 0 : 2,
          margin: EdgeInsets.symmetric(vertical: spacing.sm),
          shape: RoundedRectangleBorder(
            borderRadius: radius.borderMd,
            side: BorderSide(
              color: isClaro ? colors.borderDefault : colors.borderSubtle,
              width: borders.widthSubtle,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(isCompactLayout ? spacing.md : spacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.refType == 'NOTA'
                      ? 'Nota ${widget.itemInfo['nota'] ?? '-'}'
                      : 'Ordem ${widget.itemInfo['ordem'] ?? '-'}',
                  style: typography.sectionTitle.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.itemInfo['descricao'] != null &&
                    widget.itemInfo['descricao'].toString().trim().isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    widget.itemInfo['descricao'].toString().trim(),
                    style: typography.bodyLarge.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: isCompactLayout ? spacing.md : spacing.lg),
                if (isCompactLayout) ...[
                  statusLabel,
                  SizedBox(height: spacing.xs),
                  statusDropdown,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      statusLabel,
                      SizedBox(width: spacing.lg),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: statusDropdown,
                        ),
                      ),
                    ],
                  ),
                if (_statusExecucao == 'PARCIAL') ...[
                  SizedBox(height: spacing.md),
                  if (isCompactLayout) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: sliderLabel),
                        SizedBox(width: spacing.sm),
                        percentageBadge,
                      ],
                    ),
                    SizedBox(height: spacing.xs),
                    sliderControl,
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        sliderLabel,
                        SizedBox(width: spacing.sm),
                        Expanded(child: sliderControl),
                        SizedBox(width: spacing.sm),
                        percentageBadge,
                      ],
                    ),
                ],
                if (_statusExecucao == 'NÃO' ||
                    _statusExecucao == 'PARCIAL') ...[
                  SizedBox(height: spacing.md),
                  Text('Motivo', style: labelStyle),
                  SizedBox(height: spacing.xs),
                  _buildMotivoDropdown(
                    colors: colors,
                    typography: typography,
                    spacing: spacing,
                    radius: radius,
                    borders: borders,
                  ),
                ],
                SizedBox(height: spacing.md),
                Text(
                  'Comentário / Observação (opcional)',
                  style: labelStyle,
                ),
                SizedBox(height: spacing.xs),
                TextField(
                  key: const ValueKey('chat_feedback_comment_field'),
                  controller: _commentController,
                  focusNode: _commentFocusNode,
                  style: typography.bodyLarge.copyWith(
                    color: colors.textPrimary,
                  ),
                  decoration: _buildInputDecoration(
                    colors: colors,
                    typography: typography,
                    spacing: spacing,
                    radius: radius,
                    borders: borders,
                    hintText: 'Escreva uma observação...',
                  ),
                  maxLines: 2,
                  onChanged: (_) => _notifyChanges(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
