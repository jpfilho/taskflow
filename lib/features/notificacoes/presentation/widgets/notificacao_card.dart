import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../apoios_operacionais/domain/enums/task_apoio_enums.dart';
import '../../../apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import '../../../apoios_operacionais/presentation/utils/task_apoio_formatters.dart';
import '../../domain/models/notificacao_interna.dart';

bool _isClaroNotificacaoCardTheme(BuildContext context) {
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

/// Cartão padronizado de Notificação Operacional.
/// Reaproveita dados estruturados de [TaskApoioSolicitacao] quando disponível
/// e limpa textos técnicos/redundantes da mensagem bruta.
class NotificacaoCard extends StatelessWidget {
  final NotificacaoInterna notificacao;
  final TaskApoioSolicitacao? solicitacao;
  final Map<String, String> nomesUnidades;
  final bool? isSolicitante;
  final bool? isPrestadora;
  final VoidCallback? onAbrir;
  final VoidCallback? onMarcarLida;

  const NotificacaoCard({
    super.key,
    required this.notificacao,
    this.solicitacao,
    this.nomesUnidades = const {},
    this.isSolicitante,
    this.isPrestadora,
    this.onAbrir,
    this.onMarcarLida,
  });

  static final DateFormat _fmt = DateFormat('dd/MM HH:mm');
  static final RegExp _uuidRegex = RegExp(
    r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
  );

  @override
  Widget build(BuildContext context) {
    if (_isClaroNotificacaoCardTheme(context)) {
      return _buildClaroCard(context);
    }
    return _buildLegacyCard(context);
  }

  Widget _buildClaroCard(BuildContext context) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typo = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final elevation = tfTheme.elevation;

    final sevColor = _corSeveridade(colors, notificacao.severidade);
    final parsed = _extrairDados(notificacao, solicitacao, nomesUnidades);
    final situacaoInfo = _resolverSituacao(colors, notificacao, solicitacao);
    final papelInfo = _resolverPapel(colors, isSolicitante, isPrestadora);

    final podeAbrir = onAbrir != null &&
        (notificacao.solicitacaoId != null || notificacao.taskId != null);
    final podeMarcarLida = !notificacao.lida && onMarcarLida != null;
    final cardBackground = notificacao.lida
        ? colors.surface
        : Color.alphaBlend(
            TFPrimitiveColors.navy50.withValues(alpha: 0.72),
            colors.surface,
          );
    final borderRadius = BorderRadius.circular(radius.md);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompactCard = maxWidth < 460 || textScale >= 1.4;
        final isNarrowCard =
            maxWidth < 360 || (maxWidth < 460 && textScale >= 1.5);
        final stackActions = maxWidth < 400 || textScale >= 1.5;

        final cardPadding = isNarrowCard
            ? EdgeInsets.fromLTRB(
                spacing.sm + spacing.xxs,
                spacing.sm + spacing.xxs,
                spacing.sm + spacing.xxs,
                spacing.sm + spacing.xxs,
              )
            : EdgeInsets.fromLTRB(
                spacing.md + spacing.xxs,
                spacing.md,
                spacing.md + spacing.xxs,
                spacing.md,
              );

        return Container(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: notificacao.lida ? null : elevation.raised,
          ),
          child: Material(
            color: cardBackground,
            borderRadius: borderRadius,
            child: InkWell(
              borderRadius: borderRadius,
              onTap: podeAbrir ? onAbrir : null,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  border: Border.all(
                    color: notificacao.lida
                        ? colors.borderSubtle
                        : sevColor.withValues(alpha: 0.42),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius.md - 1),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          width: 4,
                          color:
                              notificacao.lida ? colors.borderDefault : sevColor,
                        ),
                      ),
                    ),
                    padding: cardPadding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildClaroHeader(
                          colors: colors,
                          typo: typo,
                          spacing: spacing,
                          radius: radius,
                          sevColor: sevColor,
                          isCompactCard: isCompactCard,
                          isNarrowCard: isNarrowCard,
                        ),
                        SizedBox(height: spacing.xs + spacing.xxs),
                        Text(
                          parsed.tituloObjeto,
                          maxLines: isCompactCard ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: typo.bodyMedium.copyWith(
                            color: colors.textPrimary,
                            fontWeight: notificacao.lida
                                ? FontWeight.w500
                                : FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        if (parsed.descricaoCurta.isNotEmpty) ...[
                          SizedBox(height: spacing.xs),
                          Text(
                            parsed.descricaoCurta,
                            maxLines: isCompactCard ? 3 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: typo.bodySmall.copyWith(
                              color: colors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ],
                        if (parsed.periodo != null ||
                            parsed.criticidade != null ||
                            situacaoInfo != null ||
                            papelInfo != null ||
                            parsed.fluxoUnidades != null) ...[
                          SizedBox(height: spacing.sm),
                          Wrap(
                            spacing: spacing.xs + spacing.xxs,
                            runSpacing: spacing.xs + spacing.xxs,
                            children: [
                              if (papelInfo != null)
                                _MetaBadge(
                                  icon: papelInfo.icon,
                                  label: papelInfo.label,
                                  color: papelInfo.color,
                                  isClaro: true,
                                  allowTwoLines: isCompactCard,
                                ),
                              if (situacaoInfo != null)
                                _MetaBadge(
                                  icon: situacaoInfo.icon,
                                  label: situacaoInfo.label,
                                  color: situacaoInfo.color,
                                  isClaro: true,
                                  allowTwoLines: isCompactCard,
                                ),
                              if (parsed.periodo != null)
                                _MetaBadge(
                                  icon: Icons.date_range_outlined,
                                  label: parsed.periodo!,
                                  color: colors.textSecondary,
                                  isClaro: true,
                                  allowTwoLines: isCompactCard,
                                ),
                              if (parsed.criticidade != null)
                                _MetaBadge(
                                  icon: Icons.priority_high_rounded,
                                  label: 'Criticidade: ${parsed.criticidade}',
                                  color: _corCriticidade(
                                    colors,
                                    parsed.criticidade!,
                                  ),
                                  isClaro: true,
                                  allowTwoLines: isCompactCard,
                                ),
                              if (parsed.fluxoUnidades != null)
                                _MetaBadge(
                                  icon: Icons.swap_horiz_rounded,
                                  label: parsed.fluxoUnidades!,
                                  color: colors.textSecondary,
                                  isClaro: true,
                                  allowTwoLines: isCompactCard,
                                ),
                            ],
                          ),
                        ],
                        if (podeAbrir || podeMarcarLida) ...[
                          SizedBox(height: spacing.sm + spacing.xxs),
                          _buildClaroActions(
                            colors: colors,
                            typo: typo,
                            spacing: spacing,
                            radius: radius,
                            podeAbrir: podeAbrir,
                            podeMarcarLida: podeMarcarLida,
                            stackActions: stackActions,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaroHeader({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required Color sevColor,
    required bool isCompactCard,
    required bool isNarrowCard,
  }) {
    final tipoIcon = _iconeEvento(notificacao.eventoTipo);
    final tituloTexto = notificacao.titulo.isNotEmpty
        ? notificacao.titulo
        : 'NOTIFICAÇÃO OPERACIONAL';
    final dataFormatada = _fmt.format(notificacao.createdAt.toLocal());

    final statusPill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs + 1,
      ),
      decoration: BoxDecoration(
        color: notificacao.lida
            ? colors.surfaceSecondary
            : TFPrimitiveColors.navy800,
        borderRadius: BorderRadius.circular(radius.full),
        border: notificacao.lida
            ? Border.all(color: colors.borderSubtle)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            notificacao.lida
                ? Icons.mark_email_read_outlined
                : Icons.mark_email_unread_outlined,
            size: 12,
            color: notificacao.lida ? colors.textSecondary : Colors.white,
          ),
          SizedBox(width: spacing.xs),
          Text(
            notificacao.lida ? 'Lida' : 'Não lida',
            maxLines: 1,
            softWrap: false,
            style: typo.labelSmall.copyWith(
              color: notificacao.lida ? colors.textSecondary : Colors.white,
              fontWeight: notificacao.lida ? FontWeight.w600 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    final dateDisplay = Row(
      key: ValueKey('notif_card_date_${notificacao.id}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isNarrowCard) ...[
          Icon(
            Icons.access_time_rounded,
            size: 13,
            color: colors.textSecondary,
          ),
          SizedBox(width: spacing.xs),
        ],
        Text(
          dataFormatada,
          maxLines: 1,
          softWrap: false,
          style: typo.labelSmall.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    if (isCompactCard) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(tipoIcon, size: 16, color: sevColor),
              ),
              SizedBox(width: spacing.xs + spacing.xxs),
              Expanded(
                child: Text(
                  tituloTexto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: typo.labelSmall.copyWith(
                    color: sevColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs + spacing.xxs),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              statusPill,
              dateDisplay,
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(tipoIcon, size: 15, color: sevColor),
        SizedBox(width: spacing.xs + spacing.xxs),
        Expanded(
          child: Text(
            tituloTexto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typo.labelSmall.copyWith(
              color: sevColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ),
        SizedBox(width: spacing.sm),
        statusPill,
        SizedBox(width: spacing.sm),
        dateDisplay,
      ],
    );
  }

  Widget _buildClaroActions({
    required TFSemanticColors colors,
    required TFTypography typo,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool podeAbrir,
    required bool podeMarcarLida,
    required bool stackActions,
  }) {
    final minButtonHeight = stackActions ? 44.0 : 38.0;

    final marcarBtn = podeMarcarLida
        ? TextButton.icon(
            onPressed: onMarcarLida,
            style: TextButton.styleFrom(
              foregroundColor: TFPrimitiveColors.navy800,
              minimumSize: Size(0, minButtonHeight),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.xs + spacing.xxs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius.sm),
                side: BorderSide(color: colors.borderDefault),
              ),
              backgroundColor: colors.surface,
            ),
            icon: const Icon(Icons.done_rounded, size: 16),
            label: Text(
              'Marcar como lida',
              softWrap: true,
              textAlign: TextAlign.center,
              style: typo.labelMedium.copyWith(
                color: TFPrimitiveColors.navy800,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : null;

    final abrirBtn = podeAbrir
        ? FilledButton.tonalIcon(
            onPressed: onAbrir,
            style: FilledButton.styleFrom(
              backgroundColor: TFPrimitiveColors.navy50,
              foregroundColor: TFPrimitiveColors.navy800,
              minimumSize: Size(0, minButtonHeight),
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
            icon: Icon(
              notificacao.solicitacaoId != null
                  ? Icons.open_in_new_rounded
                  : Icons.assignment_outlined,
              size: 16,
            ),
            label: Text(
              notificacao.solicitacaoId != null
                  ? 'Abrir solicitação'
                  : 'Abrir atividade',
              softWrap: true,
              textAlign: TextAlign.center,
              style: typo.labelMedium.copyWith(
                color: TFPrimitiveColors.navy800,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        : null;

    if (stackActions) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (marcarBtn != null) marcarBtn,
          if (marcarBtn != null && abrirBtn != null)
            SizedBox(height: spacing.xs + spacing.xxs),
          if (abrirBtn != null) abrirBtn,
        ],
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing.sm,
        runSpacing: spacing.xs + spacing.xxs,
        children: [
          if (marcarBtn != null) marcarBtn,
          if (abrirBtn != null) abrirBtn,
        ],
      ),
    );
  }

  Widget _buildLegacyCard(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final sevColor = _corSeveridade(colors, notificacao.severidade);
    final parsed = _extrairDados(notificacao, solicitacao, nomesUnidades);
    final situacaoInfo = _resolverSituacao(colors, notificacao, solicitacao);
    final papelInfo = _resolverPapel(colors, isSolicitante, isPrestadora);

    final podeAbrir = onAbrir != null &&
        (notificacao.solicitacaoId != null || notificacao.taskId != null);

    return Material(
      color: notificacao.lida
          ? colors.surface
          : colors.primary.withValues(alpha: 0.045),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: podeAbrir ? onAbrir : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: notificacao.lida
                  ? colors.borderSubtle
                  : sevColor.withValues(alpha: 0.45),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    width: 4,
                    color: notificacao.lida ? colors.borderSubtle : sevColor,
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                          _buildHeader(colors, typo, sevColor),
                          const SizedBox(height: 6),
                          Text(
                            parsed.tituloObjeto,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: typo.bodyMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: notificacao.lida
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                          if (parsed.descricaoCurta.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              parsed.descricaoCurta,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: typo.bodySmall.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                          if (parsed.periodo != null ||
                              parsed.criticidade != null ||
                              situacaoInfo != null ||
                              papelInfo != null ||
                              parsed.fluxoUnidades != null) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (papelInfo != null)
                                  _MetaBadge(
                                    icon: papelInfo.icon,
                                    label: papelInfo.label,
                                    color: papelInfo.color,
                                  ),
                                if (situacaoInfo != null)
                                  _MetaBadge(
                                    icon: situacaoInfo.icon,
                                    label: situacaoInfo.label,
                                    color: situacaoInfo.color,
                                  ),
                                if (parsed.periodo != null)
                                  _MetaBadge(
                                    icon: Icons.date_range_outlined,
                                    label: parsed.periodo!,
                                    color: colors.textSecondary,
                                  ),
                                if (parsed.criticidade != null)
                                  _MetaBadge(
                                    icon: Icons.priority_high_rounded,
                                    label: 'Criticidade: ${parsed.criticidade}',
                                    color: _corCriticidade(
                                      colors,
                                      parsed.criticidade!,
                                    ),
                                  ),
                                if (parsed.fluxoUnidades != null)
                                  _MetaBadge(
                                    icon: Icons.swap_horiz_rounded,
                                    label: parsed.fluxoUnidades!,
                                    color: colors.textSecondary,
                                  ),
                              ],
                            ),
                          ],
                          if (podeAbrir || (!notificacao.lida && onMarcarLida != null)) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (!notificacao.lida && onMarcarLida != null)
                                    TextButton.icon(
                                      onPressed: onMarcarLida,
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.done_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Marcar como lida'),
                                    ),
                                  if (podeAbrir)
                                    FilledButton.tonalIcon(
                                      onPressed: onAbrir,
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                      ),
                                      icon: Icon(
                                        notificacao.solicitacaoId != null
                                            ? Icons.open_in_new_rounded
                                            : Icons.assignment_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        notificacao.solicitacaoId != null
                                            ? 'Abrir solicitação'
                                            : 'Abrir atividade',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    TFSemanticColors colors,
    TFTypography typo,
    Color sevColor,
  ) {
    final tipoIcon = _iconeEvento(notificacao.eventoTipo);
    return Row(
      children: [
        Icon(tipoIcon, size: 15, color: sevColor),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            notificacao.titulo.isNotEmpty
                ? notificacao.titulo
                : 'NOTIFICAÇÃO OPERACIONAL',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typo.labelSmall.copyWith(
              color: sevColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: notificacao.lida
                ? colors.surfaceSecondary
                : colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                notificacao.lida
                    ? Icons.mark_email_read_outlined
                    : Icons.mark_email_unread_outlined,
                size: 12,
                color: notificacao.lida ? colors.textSecondary : colors.primary,
              ),
              const SizedBox(width: 4),
              Text(
                notificacao.lida ? 'Lida' : 'Não lida',
                style: typo.labelSmall.copyWith(
                  fontSize: 11,
                  color:
                      notificacao.lida ? colors.textSecondary : colors.primary,
                  fontWeight:
                      notificacao.lida ? FontWeight.w500 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _fmt.format(notificacao.createdAt.toLocal()),
          style: typo.labelSmall.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }

  static Color _corSeveridade(TFSemanticColors c, String sev) {
    switch (sev) {
      case 'CRITICO':
      case 'RISCO':
        return c.danger;
      case 'ATENCAO':
        return c.warning;
      default:
        return c.info;
    }
  }

  static Color _corCriticidade(TFSemanticColors c, String criticidade) {
    final up = criticidade.toUpperCase();
    if (up.contains('BLOQ') || up.contains('CRIT')) return c.danger;
    if (up.contains('ESSEN') || up.contains('ALTA')) return c.warning;
    return c.textSecondary;
  }

  static IconData _iconeEvento(String eventoTipo) {
    switch (eventoTipo) {
      case 'SOLICITACAO_CRIADA':
      case 'SOLICITACAO_REABERTA':
        return Icons.handshake_outlined;
      case 'SOLICITACAO_EM_ANALISE':
        return Icons.manage_search_rounded;
      case 'SOLICITACAO_ACEITA':
      case 'CONTRAPROPOSTA_ACEITA':
        return Icons.check_circle_outline_rounded;
      case 'SOLICITACAO_RECUSADA':
        return Icons.cancel_outlined;
      case 'CONTRAPROPOSTA_ENVIADA':
        return Icons.edit_calendar_outlined;
      case 'ATIVIDADE_APOIO_CRIADA':
      case 'VINCULO_CRIADO':
        return Icons.link_rounded;
      case 'ATIVIDADE_REPROGRAMADA':
      case 'RECURSO_ATIVIDADE_ALTERADO':
        return Icons.warning_amber_rounded;
      case 'ATIVIDADE_CANCELADA':
      case 'ATIVIDADE_EXCLUIDA':
      case 'SOLICITACAO_CANCELADA':
        return Icons.event_busy_outlined;
      case 'ALERTA_PRAZO_APOIO':
        return Icons.schedule_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  static _SituacaoVisual? _resolverSituacao(
    TFSemanticColors c,
    NotificacaoInterna n,
    TaskApoioSolicitacao? sol,
  ) {
    if (sol != null) {
      switch (sol.status) {
        case TaskApoioStatus.pendente:
          return _SituacaoVisual(
            label: 'Aguardando resposta',
            icon: Icons.hourglass_top_rounded,
            color: c.warning,
          );
        case TaskApoioStatus.emAnalise:
          return _SituacaoVisual(
            label: 'Em análise',
            icon: Icons.manage_search_rounded,
            color: c.info,
          );
        case TaskApoioStatus.contraproposta:
          return _SituacaoVisual(
            label: 'Contraproposta',
            icon: Icons.edit_calendar_outlined,
            color: c.warning,
          );
        case TaskApoioStatus.aceita:
          return _SituacaoVisual(
            label: 'Aceita',
            icon: Icons.check_circle_outline_rounded,
            color: c.success,
          );
        case TaskApoioStatus.recusada:
          return _SituacaoVisual(
            label: 'Recusada',
            icon: Icons.cancel_outlined,
            color: c.danger,
          );
        case TaskApoioStatus.cancelada:
          return _SituacaoVisual(
            label: 'Cancelada',
            icon: Icons.block_outlined,
            color: c.textSecondary,
          );
        case TaskApoioStatus.desconhecido:
          return null;
      }
    }

    switch (n.eventoTipo) {
      case 'SOLICITACAO_CRIADA':
        return _SituacaoVisual(
          label: 'Aguardando resposta',
          icon: Icons.hourglass_top_rounded,
          color: c.warning,
        );
      case 'SOLICITACAO_EM_ANALISE':
        return _SituacaoVisual(
          label: 'Em análise',
          icon: Icons.manage_search_rounded,
          color: c.info,
        );
      case 'SOLICITACAO_ACEITA':
      case 'CONTRAPROPOSTA_ACEITA':
        return _SituacaoVisual(
          label: 'Aceita',
          icon: Icons.check_circle_outline_rounded,
          color: c.success,
        );
      case 'SOLICITACAO_RECUSADA':
        return _SituacaoVisual(
          label: 'Recusada',
          icon: Icons.cancel_outlined,
          color: c.danger,
        );
      case 'CONTRAPROPOSTA_ENVIADA':
        return _SituacaoVisual(
          label: 'Contraproposta',
          icon: Icons.edit_calendar_outlined,
          color: c.warning,
        );
      case 'ATIVIDADE_APOIO_CRIADA':
      case 'VINCULO_CRIADO':
        return _SituacaoVisual(
          label: 'Programado',
          icon: Icons.event_available_rounded,
          color: c.success,
        );
      default:
        return null;
    }
  }

  static _SituacaoVisual? _resolverPapel(
    TFSemanticColors c,
    bool? isSolicitante,
    bool? isPrestadora,
  ) {
    if (isPrestadora == true && isSolicitante != true) {
      return _SituacaoVisual(
        label: 'Pedido recebido',
        icon: Icons.south_west_rounded,
        color: c.primary,
      );
    }
    if (isSolicitante == true && isPrestadora != true) {
      return _SituacaoVisual(
        label: 'Solicitado por nós',
        icon: Icons.north_east_rounded,
        color: c.info,
      );
    }
    return null;
  }

  static _NotificacaoDadosExtraidos _extrairDados(
    NotificacaoInterna n,
    TaskApoioSolicitacao? sol,
    Map<String, String> nomesUnidades,
  ) {
    final linhas = n.mensagem
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    String? atividadeMsg;
    String? necessidadeMsg;
    String? periodoMsg;
    String? criticidadeMsg;
    final restantes = <String>[];

    for (final linha in linhas) {
      final lower = linha.toLowerCase();
      if (lower.startsWith('atividade:')) {
        atividadeMsg = linha.substring('atividade:'.length).trim();
      } else if (lower.startsWith('atividade principal:')) {
        atividadeMsg ??= linha.substring('atividade principal:'.length).trim();
      } else if (lower.startsWith('necessidade:')) {
        necessidadeMsg = linha.substring('necessidade:'.length).trim();
      } else if (lower.startsWith('período necessário:') ||
          lower.startsWith('periodo necessario:')) {
        periodoMsg = linha.split(':').skip(1).join(':').trim();
      } else if (lower.startsWith('período acordado:') ||
          lower.startsWith('período proposto:')) {
        periodoMsg ??= linha.split(':').skip(1).join(':').trim();
      } else if (lower.startsWith('criticidade:')) {
        criticidadeMsg = linha.substring('criticidade:'.length).trim();
      } else if (lower.startsWith('situação:') ||
          lower.startsWith('situacao:')) {
        // Situação já é exibida no badge estruturado; evita texto repetitivo.
        continue;
      } else {
        restantes.add(linha.replaceAll(_uuidRegex, '').trim());
      }
    }

    final atividadeFinal = _limparTexto(
      sol?.taskSolicitanteTituloSnapshot ??
          atividadeMsg ??
          n.metadata['tarefa']?.toString() ??
          '',
    );
    final necessidadeFinal = _limparTexto(
      sol?.descricao ??
          necessidadeMsg ??
          n.metadata['necessidade']?.toString() ??
          '',
    );

    final String tituloObjeto;
    final String descricaoCurta;
    if (atividadeFinal.isNotEmpty && necessidadeFinal.isNotEmpty) {
      tituloObjeto = atividadeFinal;
      descricaoCurta = 'Apoio solicitado: $necessidadeFinal';
    } else if (atividadeFinal.isNotEmpty) {
      tituloObjeto = atividadeFinal;
      descricaoCurta = restantes.join(' • ');
    } else if (necessidadeFinal.isNotEmpty) {
      tituloObjeto = necessidadeFinal;
      descricaoCurta = restantes.join(' • ');
    } else {
      tituloObjeto = restantes.isNotEmpty
          ? restantes.first
          : _limparTexto(n.titulo);
      descricaoCurta =
          restantes.length > 1 ? restantes.skip(1).join(' • ') : '';
    }

    String? periodoFinal = periodoMsg;
    if (sol != null) {
      final ini = sol.dataInicioAcordada ?? sol.dataInicioSolicitada;
      final fim = sol.dataFimAcordada ?? sol.dataFimSolicitada;
      periodoFinal = TaskApoioFormatters.formatarPeriodoHumano(ini, fim);
    }

    final criticidadeFinal = sol?.criticidade.label ??
        (criticidadeMsg != null && criticidadeMsg.isNotEmpty
            ? criticidadeMsg
            : null);

    String? fluxo;
    if (sol != null && nomesUnidades.isNotEmpty) {
      final orig = TaskApoioFormatters.formatarUnidade(
        regionalId: sol.regionalSolicitanteId,
        divisaoId: sol.divisaoSolicitanteId,
        segmentoId: sol.segmentoSolicitanteId,
        nomesUnidades: nomesUnidades,
        omitirRegional: sol.regionalSolicitanteId == sol.regionalDestinoId,
      );
      final dest = TaskApoioFormatters.formatarUnidade(
        regionalId: sol.regionalDestinoId,
        divisaoId: sol.divisaoDestinoId,
        segmentoId: sol.segmentoDestinoId,
        nomesUnidades: nomesUnidades,
        omitirRegional: sol.regionalSolicitanteId == sol.regionalDestinoId,
      );
      fluxo = 'De: $orig → Para: $dest';
    } else if (n.unidadeOrigemNome != null || n.unidadeDestinoNome != null) {
      fluxo = [
        if (n.unidadeOrigemNome != null && n.unidadeOrigemNome!.isNotEmpty)
          n.unidadeOrigemNome!,
        if (n.unidadeDestinoNome != null && n.unidadeDestinoNome!.isNotEmpty)
          n.unidadeDestinoNome!,
      ].join(' → ');
    }

    return _NotificacaoDadosExtraidos(
      tituloObjeto: tituloObjeto,
      descricaoCurta: _limparTexto(descricaoCurta),
      periodo: periodoFinal,
      criticidade: criticidadeFinal,
      fluxoUnidades: fluxo,
    );
  }

  static String _limparTexto(String texto) {
    return texto
        .replaceAll(_uuidRegex, '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }
}

class _NotificacaoDadosExtraidos {
  final String tituloObjeto;
  final String descricaoCurta;
  final String? periodo;
  final String? criticidade;
  final String? fluxoUnidades;

  const _NotificacaoDadosExtraidos({
    required this.tituloObjeto,
    required this.descricaoCurta,
    this.periodo,
    this.criticidade,
    this.fluxoUnidades,
  });
}

class _SituacaoVisual {
  final String label;
  final IconData icon;
  final Color color;

  const _SituacaoVisual({
    required this.label,
    required this.icon,
    required this.color,
  });
}

class _MetaBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isClaro;
  final bool allowTwoLines;

  const _MetaBadge({
    required this.icon,
    required this.label,
    required this.color,
    this.isClaro = false,
    this.allowTwoLines = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    if (isClaro) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(radius.xs + spacing.xxs),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: allowTwoLines
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Padding(
              padding: EdgeInsets.only(top: allowTwoLines ? 1.5 : 0),
              child: Icon(icon, size: 13, color: color),
            ),
            SizedBox(width: spacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: allowTwoLines ? 2 : 1,
                softWrap: allowTwoLines,
                overflow: TextOverflow.ellipsis,
                style: typo.labelSmall.copyWith(
                  color: color == colors.textSecondary
                      ? colors.textPrimary
                      : color,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typo.labelSmall.copyWith(
                color: color == colors.textSecondary
                    ? colors.textPrimary
                    : color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
