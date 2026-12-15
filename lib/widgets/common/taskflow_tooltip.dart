import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../../design_system/taskflow_design_system.dart';

enum TooltipSeverity { danger, warning, info, success }
enum TooltipThemeStyle { corporateLight, darkGlass, compact }

class TooltipContent {
  final String title;
  final TooltipSeverity severity;
  final String? executor;
  final String? reason;
  final List<String>? tasks;
  final String? status;
  final String? period;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  const TooltipContent({
    required this.title,
    this.severity = TooltipSeverity.info,
    this.executor,
    this.reason,
    this.tasks,
    this.status,
    this.period,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });
}

class TaskFlowTooltip extends StatefulWidget {
  final Widget child;
  final TooltipContent content;
  final TooltipThemeStyle themeStyle;
  final double maxWidth;
  final double minWidth;
  final bool adaptiveClaroLayout;

  const TaskFlowTooltip({
    super.key,
    required this.child,
    required this.content,
    this.themeStyle = TooltipThemeStyle.corporateLight,
    this.maxWidth = 520.0,
    this.minWidth = 320.0,
    this.adaptiveClaroLayout = false,
  });

  @override
  State<TaskFlowTooltip> createState() => _TaskFlowTooltipState();
}

class _TaskFlowTooltipState extends State<TaskFlowTooltip> {
  OverlayEntry? _overlayEntry;
  bool _isHovering = false;
  bool _isHoveringTooltip = false;
  Timer? _hideTimer;
  
  final LayerLink _layerLink = LayerLink();

  TFSemanticColors _resolveColors(BuildContext ctx) {
    final ext = Theme.of(ctx).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(ctx).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  bool _isClaroTheme(BuildContext ctx) {
    final theme = Theme.of(ctx);
    if (theme.brightness != Brightness.light) return false;
    final ext = theme.extension<TaskFlowThemeExtension>();
    final colors = ext?.colors;
    if (colors != null) {
      return colors.primary == TFPrimitiveColors.blue600 &&
          colors.background == TFPrimitiveColors.slate50 &&
          colors.textPrimary == TFPrimitiveColors.slate900;
    }
    final isAxia = theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  bool _useAdaptiveClaro(BuildContext ctx) {
    return widget.adaptiveClaroLayout &&
        widget.themeStyle != TooltipThemeStyle.darkGlass &&
        _isClaroTheme(ctx);
  }

  @override
  void didUpdateWidget(covariant TaskFlowTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_overlayEntry != null &&
        (oldWidget.content != widget.content ||
            oldWidget.themeStyle != widget.themeStyle ||
            oldWidget.adaptiveClaroLayout != widget.adaptiveClaroLayout ||
            oldWidget.maxWidth != widget.maxWidth ||
            oldWidget.minWidth != widget.minWidth)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _overlayEntry?.markNeedsBuild();
        }
      });
    }
  }

  Color _getSeverityColor(TooltipSeverity severity, TFSemanticColors colors) {
    switch (severity) {
      case TooltipSeverity.danger:
        return colors.danger;
      case TooltipSeverity.warning:
        return colors.warning;
      case TooltipSeverity.info:
        return colors.info;
      case TooltipSeverity.success:
        return colors.success;
    }
  }

  void _onEnter() {
    _hideTimer?.cancel();
    if (!_isHovering) {
      setState(() => _isHovering = true);
      _showOverlay();
    }
  }

  void _onExit() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 220), () {
      if (mounted && !_isHoveringTooltip) {
        setState(() => _isHovering = false);
        _hideOverlay();
      }
    });
  }

  void _onTooltipEnter() {
    _hideTimer?.cancel();
    _isHoveringTooltip = true;
  }

  void _onTooltipExit() {
    _isHoveringTooltip = false;
    _onExit();
  }

  void _showOverlay() {
    if (_overlayEntry != null) return;
    
    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hideOverlay() {
    _isHoveringTooltip = false;
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  OverlayEntry _createOverlayEntry() {
    RenderBox renderBox = context.findRenderObject() as RenderBox;
    var size = renderBox.size;
    var offset = renderBox.localToGlobal(Offset.zero);
    
    // Configurações de posicionamento
    final screenSize = MediaQuery.of(context).size;
    final useAdaptiveClaro = _useAdaptiveClaro(context);
    
    // Calcular melhor posição
    bool showAbove = offset.dy > screenSize.height / 2;
    bool alignLeft = offset.dx > screenSize.width / 2;

    const double viewportMargin = 8.0;
    final double effectiveMaxWidth = useAdaptiveClaro
        ? widget.maxWidth.clamp(
            0.0,
            (screenSize.width - viewportMargin * 2).clamp(160.0, double.infinity),
          )
        : widget.maxWidth;
    final double effectiveMinWidth = useAdaptiveClaro
        ? (widget.minWidth > effectiveMaxWidth ? effectiveMaxWidth : widget.minWidth)
        : widget.minWidth;

    double followerDx = alignLeft ? -widget.maxWidth + size.width + 10 : -10;
    double? maxTooltipHeight;
    double? arrowXOverride;

    if (useAdaptiveClaro) {
      final double spaceAbove = offset.dy - 10.0 - viewportMargin;
      final double spaceBelow =
          screenSize.height - viewportMargin - (offset.dy + size.height + 10.0);
      if (spaceAbove > spaceBelow && spaceBelow < 320.0) {
        showAbove = true;
      } else if (spaceBelow >= spaceAbove && spaceAbove < 320.0) {
        showAbove = false;
      }
      final double availableVerticalSpace = showAbove ? spaceAbove : spaceBelow;
      final double maxAllowedScreenHeight =
          (screenSize.height - viewportMargin * 2).clamp(180.0, double.infinity);
      maxTooltipHeight = availableVerticalSpace.clamp(180.0, maxAllowedScreenHeight);

      final double desiredGlobalLeft = alignLeft
          ? offset.dx - effectiveMaxWidth + size.width + 10.0
          : offset.dx - 10.0;
      final double maxGlobalLeft =
          (screenSize.width - viewportMargin - effectiveMaxWidth)
              .clamp(viewportMargin, double.infinity);
      final double clampedGlobalLeft =
          desiredGlobalLeft.clamp(viewportMargin, maxGlobalLeft);
      followerDx = clampedGlobalLeft - offset.dx;
      arrowXOverride = (offset.dx + (size.width / 2.0) - clampedGlobalLeft)
          .clamp(24.0, (effectiveMaxWidth - 24.0).clamp(24.0, double.infinity));
    }
    
    return OverlayEntry(
      builder: (context) {
        final adaptiveActive = _useAdaptiveClaro(context);
        return Stack(
          children: [
            // Catcher para fechar no tap outside (mobile) ou clique (desktop)
            Positioned.fill(
              child: Listener(
                onPointerDown: (e) {
                  if (_isHoveringTooltip) return;
                  // Se houver qualquer clique fora do card, esconda o tooltip
                  if (mounted) {
                    setState(() {
                      _isHovering = false;
                    });
                  }
                  _hideOverlay();
                },
                behavior: HitTestBehavior.translucent, // Importante: não bloqueia hover!
                child: const SizedBox.expand(),
              ),
            ),
            
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: Offset(
                followerDx,
                showAbove ? -10 : size.height + 10,
              ),
              child: FractionalTranslation(
                translation: Offset(0, showAbove ? -1.0 : 0.0),
                child: MouseRegion(
                  onEnter: (_) => _onTooltipEnter(),
                  onExit: (_) => _onTooltipExit(),
                  child: Material(
                    color: Colors.transparent,
                    child: _buildTooltipContent(
                      context,
                      showAbove,
                      alignLeft,
                      useAdaptiveClaro: adaptiveActive,
                      effectiveMinWidth: adaptiveActive ? effectiveMinWidth : widget.minWidth,
                      effectiveMaxWidth: adaptiveActive ? effectiveMaxWidth : widget.maxWidth,
                      maxTooltipHeight: adaptiveActive ? maxTooltipHeight : null,
                      arrowXOverride: adaptiveActive ? arrowXOverride : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTooltipContent(
    BuildContext ctx,
    bool showAbove,
    bool alignLeft, {
    bool useAdaptiveClaro = false,
    double? effectiveMinWidth,
    double? effectiveMaxWidth,
    double? maxTooltipHeight,
    double? arrowXOverride,
  }) {
    final colors = _resolveColors(ctx);
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final useDarkGlass = widget.themeStyle == TooltipThemeStyle.darkGlass;
    final severityColor = _getSeverityColor(widget.content.severity, colors);

    final Color bgColor = useDarkGlass
        ? TFPrimitiveColors.slate800.withValues(alpha: 0.95)
        : colors.surfaceElevated;
    final Color textColor = useDarkGlass
        ? TFPrimitiveColors.slate50
        : colors.textPrimary;
    final Color subTextColor = useDarkGlass
        ? TFPrimitiveColors.slate400
        : colors.textSecondary;
    final Color borderColor = useDarkGlass
        ? TFPrimitiveColors.slate700
        : colors.borderDefault;
    final Color taskBoxBg = useDarkGlass
        ? Colors.black.withValues(alpha: 0.25)
        : colors.surfaceSecondary;
    final Color taskBoxBorder = useDarkGlass
        ? Colors.white.withValues(alpha: 0.08)
        : colors.borderSubtle;
    final Color shadowColor = isDark || useDarkGlass
        ? Colors.black.withValues(alpha: 0.35)
        : Colors.black.withValues(alpha: 0.08);

    double arrowSize = 8.0;
    final double resolvedMaxWidth = effectiveMaxWidth ?? widget.maxWidth;
    final double resolvedMinWidth = effectiveMinWidth ?? widget.minWidth;
    final double? maxCardHeight = (useAdaptiveClaro && maxTooltipHeight != null)
        ? (maxTooltipHeight - arrowSize).clamp(160.0, double.infinity)
        : null;
    final double taskBoxMaxHeight =
        (useAdaptiveClaro && resolvedMaxWidth < 400.0) ? 92.0 : 200.0;

    final Widget innerContent = Padding(
      padding: EdgeInsets.all(widget.themeStyle == TooltipThemeStyle.compact ? 12.0 : 18.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cabeçalho (Título + Severidade label)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment:
                useAdaptiveClaro ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  widget.content.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              if (useAdaptiveClaro) const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: severityColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.content.severity.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: severityColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          
          if (widget.content.executor != null || widget.content.period != null || widget.content.status != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                if (widget.content.executor != null)
                  _buildInfoChip(
                    Icons.person_outline,
                    'EXECUTOR',
                    widget.content.executor!,
                    subTextColor,
                    textColor,
                    wrapText: useAdaptiveClaro,
                  ),
                if (widget.content.status != null)
                  _buildInfoChip(
                    Icons.info_outline,
                    'STATUS',
                    widget.content.status!,
                    subTextColor,
                    textColor,
                    wrapText: useAdaptiveClaro,
                  ),
                if (widget.content.period != null)
                  _buildInfoChip(
                    Icons.calendar_today_outlined,
                    'PERÍODO',
                    widget.content.period!,
                    subTextColor,
                    textColor,
                    wrapText: useAdaptiveClaro,
                  ),
              ],
            ),
          ],
          
          if (widget.content.reason != null) ...[
            const SizedBox(height: 14),
            Text(
              widget.content.reason!,
              style: TextStyle(
                fontSize: 14,
                color: subTextColor,
                height: 1.4,
              ),
            ),
          ],
          
          if (widget.content.tasks != null && widget.content.tasks!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'TAREFAS:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: subTextColor,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: taskBoxMaxHeight, // Limite para evitar que o tooltip fique gigante
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: taskBoxBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: taskBoxBorder),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: widget.content.tasks!.asMap().entries.map((entry) {
                      int idx = entry.key;
                      String task = entry.value;
                      return Padding(
                        padding: EdgeInsets.only(bottom: idx == widget.content.tasks!.length - 1 ? 0 : 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${idx + 1}. ', style: TextStyle(fontWeight: FontWeight.bold, color: severityColor)),
                            Expanded(
                              child: Text(
                                task,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: textColor,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
          
          if ((widget.content.actionLabel != null && widget.content.onAction != null) ||
              (widget.content.secondaryActionLabel != null && widget.content.onSecondaryAction != null)) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (widget.content.secondaryActionLabel != null && widget.content.onSecondaryAction != null)
                    TextButton.icon(
                      icon: Icon(Icons.check_circle_outline, size: 16, color: colors.success),
                      label: Text(
                        widget.content.secondaryActionLabel!,
                        softWrap: useAdaptiveClaro ? true : null,
                        style: TextStyle(color: colors.success, fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: colors.successBackground,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        if (mounted) {
                          setState(() => _isHovering = false);
                        }
                        _hideOverlay();
                        widget.content.onSecondaryAction!();
                      },
                    ),
                  if (widget.content.actionLabel != null && widget.content.onAction != null)
                    TextButton.icon(
                      icon: Icon(Icons.filter_list, size: 16, color: severityColor),
                      label: Text(
                        widget.content.actionLabel!,
                        softWrap: useAdaptiveClaro ? true : null,
                        style: TextStyle(color: severityColor, fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: severityColor.withValues(alpha: 0.1),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        if (mounted) {
                          setState(() => _isHovering = false);
                        }
                        _hideOverlay();
                        widget.content.onAction!();
                      },
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    Widget cardContent = Container(
      constraints: BoxConstraints(
        minWidth: resolvedMinWidth,
        maxWidth: resolvedMaxWidth,
        maxHeight: maxCardHeight ?? double.infinity,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: shadowColor.withValues(alpha: shadowColor.a * 0.5),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: Stack(
          children: [
            // Barra lateral de severidade
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: Container(color: severityColor),
            ),
            
            Padding(
              padding: const EdgeInsets.only(
                left: 6, // Espaço para a barra de severidade
              ),
              child: useAdaptiveClaro
                  ? SingleChildScrollView(child: innerContent)
                  : innerContent,
            ),
          ],
        ),
      ),
    );

    // Adiciona a seta (arrow) apontando pro target
    return CustomPaint(
      painter: TooltipArrowPainter(
        color: bgColor,
        borderColor: borderColor,
        isTop: showAbove,
        alignLeft: alignLeft,
        arrowSize: arrowSize,
        arrowXOverride: arrowXOverride,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          top: showAbove ? 0 : arrowSize,
          bottom: showAbove ? arrowSize : 0,
        ),
        child: cardContent,
      ),
    );
  }

  Widget _buildInfoChip(
    IconData icon,
    String label,
    String value,
    Color labelColor,
    Color valueColor, {
    bool wrapText = false,
  }) {
    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          softWrap: wrapText ? true : null,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: labelColor,
            letterSpacing: 0.5,
          ),
        ),
        Text(
          value,
          softWrap: wrapText ? true : null,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: valueColor,
          ),
        ),
      ],
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          wrapText ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        if (wrapText)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 14, color: labelColor),
          )
        else
          Icon(icon, size: 14, color: labelColor),
        const SizedBox(width: 4),
        if (wrapText) Flexible(child: textColumn) else textColumn,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        onEnter: (event) {
          if (event.kind == PointerDeviceKind.mouse) {
            _onEnter();
          }
        },
        onExit: (event) {
          if (event.kind == PointerDeviceKind.mouse) {
            _onExit();
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_isHovering) {
              setState(() => _isHovering = false);
              _hideOverlay();
            } else {
              _onEnter();
            }
          },
          child: widget.child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _hideOverlay();
    super.dispose();
  }
}

class TooltipArrowPainter extends CustomPainter {
  final Color color;
  final Color borderColor;
  final bool isTop;
  final bool alignLeft;
  final double arrowSize;
  final double? arrowXOverride;

  TooltipArrowPainter({
    required this.color,
    required this.borderColor,
    required this.isTop,
    required this.alignLeft,
    this.arrowSize = 8.0,
    this.arrowXOverride,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
      
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final path = Path();
    
    double arrowX;
    if (arrowXOverride != null) {
      final maxArrowX = (size.width - 24.0).clamp(24.0, double.infinity);
      arrowX = arrowXOverride!.clamp(24.0, maxArrowX);
    } else if (alignLeft) {
      arrowX = size.width - 30; // Posiciona a seta próximo ao canto direito se o tooltip for alinhado a esquerda
    } else {
      arrowX = 30; // Posiciona a seta próximo ao canto esquerdo se o tooltip for alinhado a direita
    }

    if (isTop) {
      // Seta na parte de baixo apontando pra baixo
      path.moveTo(arrowX - arrowSize, size.height - arrowSize);
      path.lineTo(arrowX, size.height);
      path.lineTo(arrowX + arrowSize, size.height - arrowSize);
    } else {
      // Seta na parte de cima apontando pra cima
      path.moveTo(arrowX - arrowSize, arrowSize);
      path.lineTo(arrowX, 0);
      path.lineTo(arrowX + arrowSize, arrowSize);
    }
    
    path.close();
    
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.05), 4.0, false);
    canvas.drawPath(path, paint);
    
    // Desenha as duas linhas laterais do triângulo (para a borda)
    final borderPath = Path();
    if (isTop) {
      borderPath.moveTo(arrowX - arrowSize, size.height - arrowSize);
      borderPath.lineTo(arrowX, size.height);
      borderPath.lineTo(arrowX + arrowSize, size.height - arrowSize);
    } else {
      borderPath.moveTo(arrowX - arrowSize, arrowSize);
      borderPath.lineTo(arrowX, 0);
      borderPath.lineTo(arrowX + arrowSize, arrowSize);
    }
    canvas.drawPath(borderPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant TooltipArrowPainter oldDelegate) {
    return color != oldDelegate.color ||
        borderColor != oldDelegate.borderColor ||
        isTop != oldDelegate.isTop ||
        alignLeft != oldDelegate.alignLeft ||
        arrowXOverride != oldDelegate.arrowXOverride;
  }
}
