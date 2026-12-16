import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/auth_service_simples.dart';
import '../../../apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import '../../../apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import '../../domain/models/notificacao_interna.dart';
import '../notificacoes_controller.dart';
import 'notificacao_card.dart';
import 'notificacoes_preferencias_dialog.dart';

bool _isClaroNotificacoesPanelTheme(BuildContext context) {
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

class NotificacoesPanelDialog extends StatefulWidget {
  final NotificacoesController controller;
  final TaskApoioUiController? apoioController;
  final Future<void> Function(NotificacaoInterna notificacao)? onSelecionar;

  const NotificacoesPanelDialog({
    super.key,
    required this.controller,
    this.apoioController,
    this.onSelecionar,
  });

  @override
  State<NotificacoesPanelDialog> createState() =>
      _NotificacoesPanelDialogState();
}

class _NotificacoesPanelDialogState extends State<NotificacoesPanelDialog> {
  static const _categorias = <String, String>{
    '': 'Todas as categorias',
    'SOLICITACAO': 'Solicitações',
    'DECISAO': 'Decisões',
    'NEGOCIACAO': 'Negociação',
    'PROGRAMACAO': 'Programação',
    'ALTERACAO': 'Alterações / Risco',
    'EXECUCAO': 'Execução',
    'PRAZO': 'Prazos',
    'CANCELAMENTO': 'Cancelamentos',
  };

  final Map<String, TaskApoioSolicitacao> _solicitacoesCache = {};
  final Set<String> _solicitacoesConsultadas = {};
  bool _abrindoNotificacao = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sincronizarSolicitacoesRelacionadas);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.controller.carregarNotificacoes(reset: true);
        _sincronizarSolicitacoesRelacionadas();
      }
    });
  }

  @override
  void didUpdateWidget(covariant NotificacoesPanelDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sincronizarSolicitacoesRelacionadas);
      widget.controller.addListener(_sincronizarSolicitacoesRelacionadas);
      _sincronizarSolicitacoesRelacionadas();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sincronizarSolicitacoesRelacionadas);
    super.dispose();
  }

  Future<void> _sincronizarSolicitacoesRelacionadas() async {
    final apoioCtrl = widget.apoioController;
    if (apoioCtrl == null || !mounted) return;

    final pendentes = widget.controller.notificacoes
        .map((n) => n.solicitacaoId)
        .whereType<String>()
        .where((id) => id.isNotEmpty && !_solicitacoesConsultadas.contains(id))
        .toSet();

    if (pendentes.isEmpty) return;
    _solicitacoesConsultadas.addAll(pendentes);

    if (apoioCtrl.nomesUnidades.isEmpty) {
      try {
        await apoioCtrl.carregarCatalogoUnidades();
      } catch (_) {}
    }

    final failedIds = <String>{};
    final resultados = await Future.wait(
      pendentes.map((id) async {
        try {
          return await apoioCtrl.service.buscarSolicitacaoPorId(id);
        } catch (_) {
          failedIds.add(id);
          return null;
        }
      }),
    );

    if (failedIds.isNotEmpty) {
      _solicitacoesConsultadas.removeAll(failedIds);
    }
    if (!mounted) return;
    bool atualizou = false;
    for (final sol in resultados) {
      if (sol != null) {
        _solicitacoesCache[sol.id] = sol;
        atualizou = true;
      }
    }
    if (atualizou) {
      setState(() {});
    }
  }

  bool _exigeFeedback(NotificacaoInterna n) {
    return n.solicitacaoId != null &&
        (n.eventoTipo == 'SOLICITACAO_CRIADA' ||
            n.eventoTipo == 'CONTRAPROPOSTA_ENVIADA' ||
            n.eventoTipo == 'RECONFIRMACAO_SOLICITADA');
  }

  Future<void> _abrirNotificacao(NotificacaoInterna n) async {
    if (_abrindoNotificacao) return;
    _abrindoNotificacao = true;
    try {
      if (!_exigeFeedback(n) && !n.lida) {
        await widget.controller.marcarComoLida(n.id);
      }
      if (widget.onSelecionar != null) {
        if (mounted) {
          Navigator.of(context).pop();
        }
        await widget.onSelecionar!(n);
      }
    } finally {
      _abrindoNotificacao = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isClaroNotificacoesPanelTheme(context)) {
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
    final isMobile = screenSize.width < 600;
    final isTightViewport =
        isNarrow || availableHeight < 680 || (isMobile && textScale >= 1.5);
    final useUnifiedScroll = isMobile ||
        availableHeight < 680 ||
        (screenSize.width < 720 && textScale >= 1.4);

    final insetH = isNarrow ? spacing.sm : (isMobile ? spacing.md : spacing.xxl);
    final insetV =
        isTightViewport ? spacing.sm : (isMobile ? spacing.md : spacing.xxl);
    final dialogMaxWidth = isMobile
        ? math.max(280.0, screenSize.width - (insetH * 2))
        : 680.0;
    final dialogMaxHeight = math.max(
      280.0,
      math.min(
        availableHeight - (insetV * 2),
        screenSize.height * (isTightViewport ? 0.96 : 0.86),
      ),
    );

    return Dialog(
      key: const Key('claro_notificacoes_panel_dialog'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: insetH, vertical: insetV),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogMaxWidth,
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
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final itens = widget.controller.notificacoesFiltradas;
                final temFiltroAtivo = widget.controller.apenasNaoLidas ||
                    (widget.controller.categoriaFiltro?.isNotEmpty ?? false);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final innerWidth = constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : dialogMaxWidth;
                    final useStackedHeader = innerWidth < 440 ||
                        (innerWidth < 560 && textScale >= 1.5);
                    final useStackedToolbar = innerWidth < 520 ||
                        (innerWidth < 600 && textScale >= 1.5);

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 3,
                          color: TFPrimitiveColors.navy800,
                        ),
                        _buildClaroHeader(
                          context: context,
                          colors: colors,
                          typo: typo,
                          spacing: spacing,
                          radius: radius,
                          useStackedHeader: useStackedHeader,
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                        if (useUnifiedScroll)
                          Flexible(
                            child: CustomScrollView(
                              key: const Key('claro_notificacoes_scroll_view'),
                              shrinkWrap: true,
                              slivers: [
                                SliverToBoxAdapter(
                                  child: _buildClaroToolbar(
                                    colors: colors,
                                    typo: typo,
                                    spacing: spacing,
                                    radius: radius,
                                    textScale: textScale,
                                    useStackedToolbar: useStackedToolbar,
                                  ),
                                ),
                                if (widget.controller.erro != null)
                                  SliverToBoxAdapter(
                                    child: _buildClaroErrorBanner(
                                      colors: colors,
                                      typo: typo,
                                      spacing: spacing,
                                      radius: radius,
                                      isCompact: useStackedToolbar,
                                    ),
                                  ),
                                ..._buildClaroBodySlivers(
                                  colors: colors,
                                  typo: typo,
                                  spacing: spacing,
                                  radius: radius,
                                  itens: itens,
                                  temFiltroAtivo: temFiltroAtivo,
                                  isCompact: isNarrow || isTightViewport,
                                ),
                              ],
                            ),
                          )
                        else ...[
                          _buildClaroToolbar(
                            colors: colors,
                            typo: typo,
                            spacing: spacing,
                            radius: radius,
                            textScale: textScale,
                            useStackedToolbar: useStackedToolbar,
                          ),
                          if (widget.controller.erro != null)
                            _buildClaroErrorBanner(
                              colors: colors,
                              typo: typo,
                              spacing: spacing,
                              radius: radius,
                              isCompact: useStackedToolbar,
                            ),
                          Flexible(
                            child: _buildClaroDesktopBody(
                              colors: colors,
                              typo: typo,
                              spacing: spacing,
                              radius: radius,
                              itens: itens,
                              temFiltroAtivo: temFiltroAtivo,
                              isCompact: false,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroHeader({
    required BuildContext context,
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool useStackedHeader,
  }) {
    final naoLidas = widget.controller.naoLidas;

    final iconBadge = Container(
      padding: EdgeInsets.all(useStackedHeader ? 6 : spacing.sm),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy50,
        borderRadius: BorderRadius.circular(radius.sm),
        border: Border.all(color: TFPrimitiveColors.navy100),
      ),
      child: Icon(
        Icons.notifications_outlined,
        size: useStackedHeader ? 18 : 20,
        color: TFPrimitiveColors.navy800,
      ),
    );

    final statusPill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm + spacing.xxs,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: naoLidas > 0 ? TFPrimitiveColors.navy800 : colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(radius.full),
        border: naoLidas > 0 ? null : Border.all(color: colors.borderSubtle),
      ),
      child: Text(
        naoLidas > 0
            ? '$naoLidas não lida${naoLidas > 1 ? 's' : ''}'
            : 'Em dia',
        softWrap: true,
        style: typo.labelSmall.copyWith(
          color: naoLidas > 0 ? Colors.white : colors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final prefsButton = IconButton(
      tooltip: 'Preferências de notificação',
      icon: Icon(Icons.tune, size: 20, color: colors.textSecondary),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      padding: EdgeInsets.zero,
      onPressed: () {
        showDialog(
          context: context,
          builder: (_) => NotificacoesPreferenciasDialog(
            controller: widget.controller,
          ),
        );
      },
    );

    final closeButton = IconButton(
      tooltip: 'Fechar',
      icon: Icon(Icons.close, size: 20, color: colors.textSecondary),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      padding: EdgeInsets.zero,
      onPressed: () => Navigator.of(context).pop(),
    );

    if (useStackedHeader) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          spacing.md,
          spacing.sm + spacing.xxs,
          spacing.xs + spacing.xxs,
          spacing.sm + spacing.xxs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconBadge,
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: statusPill,
                  ),
                ),
                SizedBox(width: spacing.xs),
                prefsButton,
                closeButton,
              ],
            ),
            SizedBox(height: spacing.xs + spacing.xxs),
            Padding(
              padding: EdgeInsets.only(right: spacing.xs + spacing.xxs),
              child: Text(
                'Notificações Operacionais',
                softWrap: true,
                style: typo.cardTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        spacing.xl,
        spacing.md + spacing.xxs,
        spacing.sm + spacing.xxs,
        spacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          iconBadge,
          SizedBox(width: spacing.md),
          Expanded(
            child: Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Notificações Operacionais',
                  softWrap: true,
                  style: typo.sectionTitle.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                statusPill,
              ],
            ),
          ),
          SizedBox(width: spacing.xs),
          prefsButton,
          closeButton,
        ],
      ),
    );
  }

  Widget _buildClaroToolbar({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required double textScale,
    required bool useStackedToolbar,
  }) {
    final apenasNaoLidas = widget.controller.apenasNaoLidas;
    final naoLidas = widget.controller.naoLidas;
    final categoriaAtual = widget.controller.categoriaFiltro ?? '';

    final todasChip = ChoiceChip(
      label: const Text('Todas', softWrap: true),
      selected: !apenasNaoLidas,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.xs + spacing.xxs,
        vertical: spacing.xs,
      ),
      labelPadding: EdgeInsets.symmetric(horizontal: spacing.xs),
      selectedColor: TFPrimitiveColors.navy800,
      backgroundColor: colors.surface,
      side: BorderSide(
        color: !apenasNaoLidas
            ? TFPrimitiveColors.navy800
            : colors.borderDefault,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius.sm),
      ),
      labelStyle: typo.labelMedium.copyWith(
        color: !apenasNaoLidas ? Colors.white : colors.textPrimary,
        fontWeight: !apenasNaoLidas ? FontWeight.w700 : FontWeight.w600,
      ),
      onSelected: (selected) {
        if (selected) {
          widget.controller.definirFiltros(apenasNaoLidas: false);
        }
      },
    );

    final naoLidasChip = ChoiceChip(
      label: Text('Não lidas ($naoLidas)', softWrap: true),
      selected: apenasNaoLidas,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.xs + spacing.xxs,
        vertical: spacing.xs,
      ),
      labelPadding: EdgeInsets.symmetric(horizontal: spacing.xs),
      selectedColor: TFPrimitiveColors.navy800,
      backgroundColor: colors.surface,
      side: BorderSide(
        color: apenasNaoLidas
            ? TFPrimitiveColors.navy800
            : colors.borderDefault,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius.sm),
      ),
      labelStyle: typo.labelMedium.copyWith(
        color: apenasNaoLidas ? Colors.white : colors.textPrimary,
        fontWeight: apenasNaoLidas ? FontWeight.w700 : FontWeight.w600,
      ),
      onSelected: (selected) {
        widget.controller.definirFiltros(apenasNaoLidas: selected);
      },
    );

    final categoriaDropdown = DropdownButtonFormField<String>(
      key: ValueKey('claro_notif_categoria_$categoriaAtual'),
      initialValue: categoriaAtual,
      isExpanded: true,
      isDense: true,
      itemHeight: null,
      decoration: InputDecoration(
        labelText: 'Categoria',
        labelStyle: typo.labelMedium.copyWith(color: colors.textSecondary),
        filled: true,
        fillColor: colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius.sm),
          borderSide: BorderSide(color: colors.borderDefault),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius.sm),
          borderSide: BorderSide(color: colors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius.sm),
          borderSide: const BorderSide(
            color: TFPrimitiveColors.navy800,
            width: 1.5,
          ),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm + spacing.xxs,
        ),
      ),
      items: _categorias.entries
          .map(
            (e) => DropdownMenuItem<String>(
              value: e.key,
              child: Text(
                e.value,
                overflow: TextOverflow.ellipsis,
                style: typo.bodyMedium.copyWith(color: colors.textPrimary),
              ),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v == null || v.isEmpty) {
          widget.controller.definirFiltros(limparCategoria: true);
        } else {
          widget.controller.definirFiltros(categoria: v);
        }
      },
    );

    final marcarTodasBtn = TextButton.icon(
      onPressed: widget.controller.marcarTodasComoLidas,
      style: TextButton.styleFrom(
        foregroundColor: TFPrimitiveColors.navy800,
        backgroundColor: TFPrimitiveColors.navy50,
        minimumSize: Size(0, useStackedToolbar ? 44 : 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xs + spacing.xxs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
          side: const BorderSide(color: TFPrimitiveColors.navy100),
        ),
      ),
      icon: const Icon(Icons.done_all, size: 17),
      label: Text(
        'Marcar todas como lidas',
        softWrap: true,
        textAlign: TextAlign.center,
        style: typo.labelMedium.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Container(
      padding: useStackedToolbar
          ? EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm + spacing.xxs,
              spacing.md,
              spacing.sm + spacing.xxs,
            )
          : EdgeInsets.fromLTRB(
              spacing.xl,
              spacing.md,
              spacing.xl,
              spacing.md,
            ),
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: useStackedToolbar
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: spacing.xs + spacing.xxs,
                  runSpacing: spacing.xs + spacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [todasChip, naoLidasChip],
                ),
                SizedBox(height: spacing.sm),
                categoriaDropdown,
                if (naoLidas > 0) ...[
                  SizedBox(height: spacing.sm),
                  marcarTodasBtn,
                ],
              ],
            )
          : Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: spacing.xs + spacing.xxs,
                  runSpacing: spacing.xs + spacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    todasChip,
                    naoLidasChip,
                    SizedBox(
                      width: textScale >= 1.4 ? 236 : 216,
                      child: categoriaDropdown,
                    ),
                  ],
                ),
                if (naoLidas > 0) marcarTodasBtn,
              ],
            ),
    );
  }

  Widget _buildClaroErrorBanner({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool isCompact,
  }) {
    final retryBtn = TextButton(
      onPressed: () => widget.controller.carregarNotificacoes(reset: true),
      style: TextButton.styleFrom(
        foregroundColor: TFPrimitiveColors.navy800,
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.xs + spacing.xxs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
        ),
      ),
      child: Text(
        'Tentar novamente',
        softWrap: true,
        style: typo.labelMedium.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final messageRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: TFPrimitiveColors.amber700,
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: Text(
            widget.controller.erro!,
            softWrap: true,
            style: typo.bodySmall.copyWith(
              color: colors.textPrimary,
              height: 1.35,
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.warningBackground,
        border: Border(
          bottom: BorderSide(color: colors.warning.withValues(alpha: 0.3)),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? spacing.md : spacing.xl,
        vertical: spacing.sm + spacing.xxs,
      ),
      child: isCompact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                messageRow,
                SizedBox(height: spacing.xs),
                Align(
                  alignment: Alignment.centerRight,
                  child: retryBtn,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: messageRow),
                SizedBox(width: spacing.sm),
                retryBtn,
              ],
            ),
    );
  }

  Widget _buildClaroLoadingState({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required bool isCompact,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isCompact ? spacing.xxl : spacing.xxxl,
        horizontal: isCompact ? spacing.lg : spacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: TFPrimitiveColors.navy800),
          SizedBox(height: spacing.md),
          Text(
            'Carregando notificações...',
            textAlign: TextAlign.center,
            softWrap: true,
            style: typo.bodyMedium.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroEmptyState({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool temFiltroAtivo,
    required bool isCompact,
  }) {
    final clearBtn = FilledButton.icon(
      key: const Key('claro_notificacoes_limpar_filtros_btn'),
      onPressed: () => widget.controller.definirFiltros(
        apenasNaoLidas: false,
        limparCategoria: true,
      ),
      style: FilledButton.styleFrom(
        backgroundColor: TFPrimitiveColors.navy800,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.lg,
          vertical: spacing.sm + spacing.xxs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.sm),
        ),
      ),
      icon: const Icon(Icons.filter_list_off_rounded, size: 18),
      label: Text(
        'Limpar filtros',
        softWrap: true,
        textAlign: TextAlign.center,
        style: typo.labelMedium.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isCompact ? spacing.lg : spacing.xxxl,
        horizontal: isCompact ? spacing.lg : spacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: isCompact ? 42 : 52,
            height: isCompact ? 42 : 52,
            decoration: BoxDecoration(
              color: temFiltroAtivo
                  ? TFPrimitiveColors.navy50
                  : colors.surfaceSecondary,
              shape: BoxShape.circle,
              border: Border.all(
                color: temFiltroAtivo
                    ? TFPrimitiveColors.navy100
                    : colors.borderSubtle,
              ),
            ),
            child: Icon(
              temFiltroAtivo
                  ? Icons.filter_list_off_rounded
                  : Icons.notifications_none_rounded,
              size: isCompact ? 22 : 26,
              color: temFiltroAtivo
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
          ),
          SizedBox(height: isCompact ? spacing.sm : spacing.md),
          Text(
            temFiltroAtivo
                ? 'Nenhuma notificação encontrada para os filtros selecionados.'
                : 'Nenhuma notificação operacional no momento.',
            textAlign: TextAlign.center,
            softWrap: true,
            style: typo.bodyMedium.copyWith(
              color: colors.textSecondary,
              height: 1.35,
            ),
          ),
          if (temFiltroAtivo) ...[
            SizedBox(height: spacing.md),
            if (isCompact)
              SizedBox(width: double.infinity, child: clearBtn)
            else
              clearBtn,
          ],
        ],
      ),
    );
  }

  Widget _buildClaroListItem({
    required TFSpacing spacing,
    required TFRadius radius,
    required TFTypography typo,
    required List<NotificacaoInterna> itens,
    required int idx,
  }) {
    if (idx >= itens.length) {
      return Center(
        child: TextButton.icon(
          onPressed: widget.controller.carregando
              ? null
              : () => widget.controller.carregarNotificacoes(reset: false),
          style: TextButton.styleFrom(
            foregroundColor: TFPrimitiveColors.navy800,
            minimumSize: const Size(0, 44),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.lg,
              vertical: spacing.sm,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius.sm),
            ),
          ),
          icon: const Icon(Icons.expand_more_rounded, size: 18),
          label: Text(
            'Carregar anteriores',
            softWrap: true,
            style: typo.labelMedium.copyWith(
              color: TFPrimitiveColors.navy800,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    final n = itens[idx];
    final sol =
        n.solicitacaoId != null ? _solicitacoesCache[n.solicitacaoId!] : null;
    final (isSol, isDest) = _resolverPapelUsuario(sol);

    return NotificacaoCard(
      key: ValueKey('claro_notificacao_item_$idx'),
      notificacao: n,
      solicitacao: sol,
      nomesUnidades: widget.apoioController?.nomesUnidades ?? const {},
      isSolicitante: isSol,
      isPrestadora: isDest,
      onAbrir: widget.onSelecionar != null ? () => _abrirNotificacao(n) : null,
      onMarcarLida: !n.lida
          ? () => widget.controller.marcarComoLida(n.id)
          : null,
    );
  }

  List<Widget> _buildClaroBodySlivers({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required List<NotificacaoInterna> itens,
    required bool temFiltroAtivo,
    required bool isCompact,
  }) {
    if (widget.controller.carregando && itens.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _buildClaroLoadingState(
            colors: colors,
            typo: typo,
            spacing: spacing,
            isCompact: isCompact,
          ),
        ),
      ];
    }

    if (itens.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _buildClaroEmptyState(
            colors: colors,
            typo: typo,
            spacing: spacing,
            radius: radius,
            temFiltroAtivo: temFiltroAtivo,
            isCompact: isCompact,
          ),
        ),
      ];
    }

    final totalCount = itens.length + (widget.controller.temMais ? 1 : 0);
    final pad = isCompact ? spacing.sm : spacing.md;

    return [
      SliverPadding(
        padding: EdgeInsets.all(pad),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (ctx, idx) {
              return Padding(
                padding: EdgeInsets.only(
                  bottom: idx < totalCount - 1 ? spacing.sm : 0,
                ),
                child: _buildClaroListItem(
                  spacing: spacing,
                  radius: radius,
                  typo: typo,
                  itens: itens,
                  idx: idx,
                ),
              );
            },
            childCount: totalCount,
          ),
        ),
      ),
    ];
  }

  Widget _buildClaroDesktopBody({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required List<NotificacaoInterna> itens,
    required bool temFiltroAtivo,
    required bool isCompact,
  }) {
    if (widget.controller.carregando && itens.isEmpty) {
      return SingleChildScrollView(
        key: const Key('claro_notificacoes_scroll_view'),
        child: _buildClaroLoadingState(
          colors: colors,
          typo: typo,
          spacing: spacing,
          isCompact: isCompact,
        ),
      );
    }

    if (itens.isEmpty) {
      return SingleChildScrollView(
        key: const Key('claro_notificacoes_scroll_view'),
        child: _buildClaroEmptyState(
          colors: colors,
          typo: typo,
          spacing: spacing,
          radius: radius,
          temFiltroAtivo: temFiltroAtivo,
          isCompact: isCompact,
        ),
      );
    }

    final totalCount = itens.length + (widget.controller.temMais ? 1 : 0);
    return ListView.separated(
      key: const Key('claro_notificacoes_scroll_view'),
      shrinkWrap: true,
      padding: EdgeInsets.all(spacing.lg),
      itemCount: totalCount,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm + spacing.xxs),
      itemBuilder: (ctx, idx) => _buildClaroListItem(
        spacing: spacing,
        radius: radius,
        typo: typo,
        itens: itens,
        idx: idx,
      ),
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 600;

    return Dialog(
      insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 680,
          maxHeight: size.height * 0.85,
        ),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final itens = widget.controller.notificacoesFiltradas;
            final temFiltroAtivo = widget.controller.apenasNaoLidas ||
                (widget.controller.categoriaFiltro?.isNotEmpty ?? false);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, colors, typo),
                _buildToolbar(context, colors, typo, isMobile),
                const Divider(height: 1),
                if (widget.controller.erro != null)
                  _buildErrorBanner(colors, typo),
                Flexible(
                  child: _buildBody(
                    context,
                    colors,
                    typo,
                    itens,
                    temFiltroAtivo,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final naoLidas = widget.controller.naoLidas;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.notifications_outlined,
              size: 20,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Notificações Operacionais',
                  style: typo.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: naoLidas > 0
                        ? colors.primary.withValues(alpha: 0.12)
                        : colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    naoLidas > 0
                        ? '$naoLidas não lida${naoLidas > 1 ? 's' : ''}'
                        : 'Em dia',
                    style: typo.labelSmall.copyWith(
                      color:
                          naoLidas > 0 ? colors.primary : colors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Preferências de notificação',
            icon: const Icon(Icons.tune, size: 20),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => NotificacoesPreferenciasDialog(
                  controller: widget.controller,
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Fechar',
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
    bool isMobile,
  ) {
    final apenasNaoLidas = widget.controller.apenasNaoLidas;
    final naoLidas = widget.controller.naoLidas;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Todas'),
                selected: !apenasNaoLidas,
                visualDensity: VisualDensity.compact,
                onSelected: (selected) {
                  if (selected) {
                    widget.controller.definirFiltros(apenasNaoLidas: false);
                  }
                },
              ),
              ChoiceChip(
                label: Text('Não lidas ($naoLidas)'),
                selected: apenasNaoLidas,
                visualDensity: VisualDensity.compact,
                onSelected: (selected) {
                  widget.controller.definirFiltros(apenasNaoLidas: selected);
                },
              ),
              SizedBox(
                width: isMobile ? 190 : 210,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(
                    'legacy_notif_categoria_${widget.controller.categoriaFiltro ?? ''}',
                  ),
                  initialValue: widget.controller.categoriaFiltro ?? '',
                  isExpanded: true,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: _categorias.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(
                            e.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v == null || v.isEmpty) {
                      widget.controller.definirFiltros(limparCategoria: true);
                    } else {
                      widget.controller.definirFiltros(categoria: v);
                    }
                  },
                ),
              ),
            ],
          ),
          if (naoLidas > 0)
            TextButton.icon(
              onPressed: widget.controller.marcarTodasComoLidas,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.done_all, size: 17),
              label: const Text('Marcar todas como lidas'),
            ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(TFSemanticColors colors, TFTypography typo) {
    return Container(
      color: colors.warning.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: colors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.controller.erro!,
              style: typo.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
          TextButton(
            onPressed: () => widget.controller.carregarNotificacoes(reset: true),
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
    List<NotificacaoInterna> itens,
    bool temFiltroAtivo,
  ) {
    if (widget.controller.carregando && itens.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Carregando notificações...'),
          ],
        ),
      );
    }

    if (itens.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              temFiltroAtivo
                  ? Icons.filter_list_off_rounded
                  : Icons.notifications_none_rounded,
              size: 36,
              color: colors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              temFiltroAtivo
                  ? 'Nenhuma notificação encontrada para os filtros selecionados.'
                  : 'Nenhuma notificação operacional no momento.',
              textAlign: TextAlign.center,
              style: typo.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            if (temFiltroAtivo) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => widget.controller.definirFiltros(
                  apenasNaoLidas: false,
                  limparCategoria: true,
                ),
                child: const Text('Limpar filtros'),
              ),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.all(12),
      itemCount: itens.length + (widget.controller.temMais ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, idx) {
        if (idx >= itens.length) {
          return Center(
            child: TextButton.icon(
              onPressed: widget.controller.carregando
                  ? null
                  : () => widget.controller.carregarNotificacoes(reset: false),
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: const Text('Carregar anteriores'),
            ),
          );
        }

        final n = itens[idx];
        final sol =
            n.solicitacaoId != null ? _solicitacoesCache[n.solicitacaoId!] : null;
        final (isSol, isDest) = _resolverPapelUsuario(sol);

        return NotificacaoCard(
          notificacao: n,
          solicitacao: sol,
          nomesUnidades: widget.apoioController?.nomesUnidades ?? const {},
          isSolicitante: isSol,
          isPrestadora: isDest,
          onAbrir: widget.onSelecionar != null ? () => _abrirNotificacao(n) : null,
          onMarcarLida: !n.lida
              ? () => widget.controller.marcarComoLida(n.id)
              : null,
        );
      },
    );
  }

  (bool?, bool?) _resolverPapelUsuario(TaskApoioSolicitacao? sol) {
    if (sol == null) return (null, null);
    final user = (() {
      try {
        return AuthServiceSimples().currentUser;
      } catch (_) {
        return null;
      }
    })();
    if (user == null) return (null, null);

    bool pertenceUnidade(String regId, String divId, String? segId) {
      if (user.regionalIds.isNotEmpty && !user.regionalIds.contains(regId)) {
        return false;
      }
      if (!user.divisaoIds.contains(divId)) return false;
      if (segId != null && segId.isNotEmpty && !user.segmentoIds.contains(segId)) {
        return false;
      }
      return true;
    }

    final ehSol = ((user.id?.isNotEmpty ?? false) &&
            sol.solicitanteUsuarioId == user.id) ||
        pertenceUnidade(
          sol.regionalSolicitanteId,
          sol.divisaoSolicitanteId,
          sol.segmentoSolicitanteId,
        );
    final ehDest = pertenceUnidade(
      sol.regionalDestinoId,
      sol.divisaoDestinoId,
      sol.segmentoDestinoId,
    );
    return (ehSol, ehDest);
  }
}
