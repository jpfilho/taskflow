import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../domain/models/notificacao_interna.dart';
import '../notificacoes_controller.dart';

bool _isClaroNotificacoesPreferenciasTheme(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final ext = theme.extension<TaskFlowThemeExtension>();
  final colors = ext?.colors ?? TFSemanticColors.light();
  if (colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
      theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
      theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy ||
      theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite) {
    return false;
  }
  return true;
}

class NotificacoesPreferenciasDialog extends StatefulWidget {
  final NotificacoesController controller;

  const NotificacoesPreferenciasDialog({
    super.key,
    required this.controller,
  });

  @override
  State<NotificacoesPreferenciasDialog> createState() =>
      _NotificacoesPreferenciasDialogState();
}

class _NotificacoesPreferenciasDialogState
    extends State<NotificacoesPreferenciasDialog> {
  late bool _receberInterna;
  late bool _receberTelegram;
  late Set<int> _antecedencias;
  final ScrollController _scrollController = ScrollController();
  bool _salvando = false;
  bool _rascunhoInteragido = false;
  String? _erroSalvar;

  @override
  void initState() {
    super.initState();
    final p = widget.controller.preferencias;
    _receberInterna = p.receberInterna;
    _receberTelegram = p.receberTelegram;
    _antecedencias = p.antecedenciasDias.toSet();
    widget.controller.carregarPreferencias().then((_) {
      if (!mounted || _rascunhoInteragido || _salvando || _erroSalvar != null) {
        return;
      }
      final atual = widget.controller.preferencias;
      setState(() {
        _receberInterna = atual.receberInterna;
        _receberTelegram = atual.receberTelegram;
        _antecedencias = atual.antecedenciasDias.toSet();
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    _rascunhoInteragido = true;
    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });
    try {
      final list = _antecedencias.toList()..sort((a, b) => b.compareTo(a));
      await widget.controller.salvarPreferencias(
        NotificacaoPreferencia(
          receberInterna: _receberInterna,
          receberTelegram: _receberTelegram,
          antecedenciasDias: list,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final mensagemErro = 'Erro ao salvar preferências: $e';
      if (_isClaroNotificacoesPreferenciasTheme(context)) {
        setState(() => _erroSalvar = mensagemErro);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mensagemErro)),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isClaroNotificacoesPreferenciasTheme(context)) {
      return _buildClaroDialog(context);
    }
    return _buildLegacyDialog(context);
  }

  Widget _buildClaroDialog(BuildContext context) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typo = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final elevation = tfTheme.elevation;

    final screenSize = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final availableHeight =
        math.max(240.0, screenSize.height - viewInsets.bottom);
    final isNarrow = screenSize.width < 480;
    final isTight = isNarrow || availableHeight < 680 || textScale >= 1.5;

    final insetH = isNarrow ? spacing.sm : spacing.xxl;
    final insetV = isTight ? spacing.sm : spacing.xxl;
    final dialogMaxHeight = math.max(
      240.0,
      math.min(availableHeight - (insetV * 2), screenSize.height * 0.94),
    );
    final contentPadH = isNarrow ? spacing.md : spacing.xl;
    final contentPadV = isNarrow ? spacing.md : spacing.lg;

    final switchThumbColor = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.selected)
          ? Colors.white
          : colors.surface,
    );
    final switchTrackOutline = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.selected)
          ? TFPrimitiveColors.navy800
          : colors.borderDefault,
    );

    return Dialog(
      key: const Key('claro_notificacoes_preferencias_dialog'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: insetH, vertical: insetV),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isNarrow ? 440.0 : 480.0,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(radius.lg),
            border: Border.all(color: colors.borderDefault),
            boxShadow: elevation.overlay,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius.lg),
            child: Material(
              color: colors.surface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Container(
                  height: 3,
                  color: TFPrimitiveColors.navy800,
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    contentPadH,
                    isNarrow ? spacing.sm + spacing.xxs : spacing.md + spacing.xxs,
                    spacing.xs + spacing.xxs,
                    isNarrow ? spacing.sm + spacing.xxs : spacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(isNarrow ? 6 : spacing.sm),
                        decoration: BoxDecoration(
                          color: TFPrimitiveColors.navy50,
                          borderRadius: BorderRadius.circular(radius.sm),
                          border: Border.all(color: TFPrimitiveColors.navy100),
                        ),
                        child: Icon(
                          Icons.tune,
                          size: isNarrow ? 18 : 20,
                          color: TFPrimitiveColors.navy800,
                        ),
                      ),
                      SizedBox(width: isNarrow ? spacing.sm + spacing.xxs : spacing.md),
                      Expanded(
                        child: Text(
                          'Preferências de Notificações',
                          softWrap: true,
                          style: (isNarrow ? typo.cardTitle : typo.sectionTitle)
                              .copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Fechar',
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          color: colors.textSecondary,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: _salvando
                            ? null
                            : () => Navigator.of(context).pop(false),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                Flexible(
                  child: SingleChildScrollView(
                    key: const Key('claro_notificacoes_preferencias_scroll_view'),
                    controller: _scrollController,
                    padding: EdgeInsets.symmetric(
                      horizontal: contentPadH,
                      vertical: contentPadV,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_erroSalvar != null) ...[
                          _buildClaroSaveErrorAlert(
                            colors: colors,
                            typo: typo,
                            spacing: spacing,
                            radius: radius,
                            isNarrow: isNarrow,
                          ),
                          SizedBox(height: spacing.md),
                        ],
                        Material(
                          key: const Key(
                            'claro_notificacoes_preferencias_switches_group',
                          ),
                          color: colors.background,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(radius.md),
                            side: BorderSide(color: colors.borderSubtle),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: spacing.xs,
                                ),
                                activeTrackColor: TFPrimitiveColors.navy800,
                                inactiveTrackColor: colors.surfaceSecondary,
                                thumbColor: switchThumbColor,
                                trackOutlineColor: switchTrackOutline,
                                title: Text(
                                  'Notificações internas no TaskFlow',
                                  style: typo.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: EdgeInsets.only(top: spacing.xxs),
                                  child: Text(
                                    'Alertas críticos de compatibilidade permanecem visíveis na Central.',
                                    style: typo.bodySmall.copyWith(
                                      color: colors.textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                value: _receberInterna,
                                onChanged: (v) => setState(() {
                                  _rascunhoInteragido = true;
                                  _receberInterna = v;
                                }),
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.borderSubtle,
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: spacing.xs,
                                ),
                                activeTrackColor: TFPrimitiveColors.navy800,
                                inactiveTrackColor: colors.surfaceSecondary,
                                thumbColor: switchThumbColor,
                                trackOutlineColor: switchTrackOutline,
                                title: Text(
                                  'Receber avisos via Telegram',
                                  style: typo.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: EdgeInsets.only(top: spacing.xxs),
                                  child: Text(
                                    'Respeita a habilitação configurada pela sua unidade organizacional.',
                                    style: typo.bodySmall.copyWith(
                                      color: colors.textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                value: _receberTelegram,
                                onChanged: (v) => setState(() {
                                  _rascunhoInteragido = true;
                                  _receberTelegram = v;
                                }),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: spacing.md + spacing.xxs),
                        Text(
                          'Antecedência dos lembretes automáticos',
                          style: typo.labelMedium.copyWith(
                            color: TFPrimitiveColors.navy800,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: spacing.sm),
                        Wrap(
                          spacing: spacing.sm,
                          runSpacing: spacing.sm,
                          children: [7, 3, 1, 0].map((dias) {
                            final sel = _antecedencias.contains(dias);
                            final label =
                                dias == 0 ? 'No dia' : '$dias dia(s) antes';
                            return FilterChip(
                              label: Text(label, softWrap: true),
                              selected: sel,
                              padding: EdgeInsets.symmetric(
                                horizontal: spacing.xs + spacing.xxs,
                                vertical: spacing.xs,
                              ),
                              labelPadding: EdgeInsets.symmetric(
                                horizontal: spacing.xs,
                              ),
                              selectedColor: TFPrimitiveColors.navy800,
                              checkmarkColor: Colors.white,
                              backgroundColor: colors.surface,
                              side: BorderSide(
                                color: sel
                                    ? TFPrimitiveColors.navy800
                                    : colors.borderDefault,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(radius.sm),
                              ),
                              labelStyle: typo.labelMedium.copyWith(
                                color: sel ? Colors.white : colors.textPrimary,
                                fontWeight:
                                    sel ? FontWeight.w700 : FontWeight.w500,
                              ),
                              onSelected: (v) {
                                setState(() {
                                  _rascunhoInteragido = true;
                                  if (v) {
                                    _antecedencias.add(dias);
                                  } else {
                                    _antecedencias.remove(dias);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: contentPadH,
                    vertical: spacing.sm + spacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.background,
                    border: Border(
                      top: BorderSide(color: colors.borderSubtle),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: spacing.sm,
                      runSpacing: spacing.sm,
                      children: [
                        TextButton(
                          onPressed: _salvando
                              ? null
                              : () => Navigator.of(context).pop(false),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.textSecondary,
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.md + spacing.xxs,
                              vertical: spacing.sm,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(radius.sm),
                            ),
                          ),
                          child: Text(
                            'Cancelar',
                            style: typo.labelMedium.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: _salvando ? null : _salvar,
                          style: FilledButton.styleFrom(
                            backgroundColor: TFPrimitiveColors.navy800,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.symmetric(
                              horizontal: spacing.lg,
                              vertical: spacing.sm,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(radius.sm),
                            ),
                          ),
                          child: _salvando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Salvar',
                                  style: typo.labelMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroSaveErrorAlert({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool isNarrow,
  }) {
    final retryBtn = TextButton.icon(
      key: const Key('claro_notificacoes_preferencias_tentar_novamente_btn'),
      onPressed: _salvando ? null : _salvar,
      style: TextButton.styleFrom(
        foregroundColor: TFPrimitiveColors.navy800,
        backgroundColor: colors.surface,
        minimumSize: Size(0, isNarrow ? 44 : 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xs + spacing.xxs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
          side: BorderSide(
            color: colors.danger.withValues(alpha: 0.35),
          ),
        ),
      ),
      icon: const Icon(Icons.refresh_rounded, size: 16),
      label: Text(
        'Tentar novamente',
        softWrap: true,
        textAlign: TextAlign.center,
        style: typo.labelMedium.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Semantics(
      key: const Key('claro_notificacoes_preferencias_erro_semantics'),
      container: true,
      liveRegion: true,
      child: Container(
        key: const Key('claro_notificacoes_preferencias_erro_banner'),
        width: double.infinity,
        padding: EdgeInsets.all(isNarrow ? spacing.sm + spacing.xxs : spacing.md),
        decoration: BoxDecoration(
          color: TFPrimitiveColors.red50,
          borderRadius: BorderRadius.circular(radius.md),
          border: Border.all(
            color: colors.danger.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: 'Alerta',
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: TFPrimitiveColors.red700,
                      ),
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      _erroSalvar!,
                      softWrap: true,
                      style: typo.bodySmall.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.xs + spacing.xxs),
            if (isNarrow)
              SizedBox(width: double.infinity, child: retryBtn)
            else
              Align(alignment: Alignment.centerRight, child: retryBtn),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    return AlertDialog(
      title: const Text('Preferências de Notificações'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notificações internas no TaskFlow'),
                subtitle: const Text(
                  'Alertas críticos de compatibilidade permanecem visíveis na Central.',
                ),
                value: _receberInterna,
                onChanged: (v) => setState(() {
                  _rascunhoInteragido = true;
                  _receberInterna = v;
                }),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Receber avisos via Telegram'),
                subtitle: const Text(
                  'Respeita a habilitação configurada pela sua unidade organizacional.',
                ),
                value: _receberTelegram,
                onChanged: (v) => setState(() {
                  _rascunhoInteragido = true;
                  _receberTelegram = v;
                }),
              ),
              const SizedBox(height: 12),
              Text(
                'Antecedência dos lembretes automáticos',
                style: typo.labelMedium.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [7, 3, 1, 0].map((dias) {
                  final sel = _antecedencias.contains(dias);
                  final label = dias == 0 ? 'No dia' : '$dias dia(s) antes';
                  return FilterChip(
                    label: Text(label),
                    selected: sel,
                    onSelected: (v) {
                      setState(() {
                        _rascunhoInteragido = true;
                        if (v) {
                          _antecedencias.add(dias);
                        } else {
                          _antecedencias.remove(dias);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: _salvando
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }
}
