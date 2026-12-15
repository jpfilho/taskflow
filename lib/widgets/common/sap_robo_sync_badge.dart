import 'package:flutter/material.dart';

import '../../design_system/taskflow_design_system.dart';
import '../../services/sap_robo_sync_service.dart';
import 'sap_table_style.dart';

/// Exibe a data/hora da última atualização realizada pelo robô Python SAP
/// na tabela correspondente (`public.robo_logs`), com atualização ao tocar.
class SapRoboSyncBadge extends StatefulWidget {
  final SapRoboTabela tabela;
  final int refreshTrigger;
  final SapRoboSyncService? service;
  final bool compact;
  final EdgeInsetsGeometry? outerPadding;

  const SapRoboSyncBadge({
    super.key,
    required this.tabela,
    this.refreshTrigger = 0,
    this.service,
    this.compact = false,
    this.outerPadding,
  });

  @override
  State<SapRoboSyncBadge> createState() => _SapRoboSyncBadgeState();
}

class _SapRoboSyncBadgeState extends State<SapRoboSyncBadge> {
  SapRoboSyncService? _defaultService;
  SapRoboSyncService get _service =>
      widget.service ?? (_defaultService ??= SapRoboSyncService());

  int _loadSeq = 0;
  SapRoboUltimaAtualizacao? _info;

  @override
  void initState() {
    super.initState();
    _carregar(forceRefresh: false);
  }

  @override
  void didUpdateWidget(covariant SapRoboSyncBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabela != widget.tabela ||
        oldWidget.refreshTrigger != widget.refreshTrigger ||
        oldWidget.service != widget.service) {
      _carregar(forceRefresh: oldWidget.refreshTrigger != widget.refreshTrigger);
    }
  }

  Future<void> _carregar({required bool forceRefresh}) async {
    final seq = ++_loadSeq;
    final info = await _service.obterUltimaAtualizacao(
      widget.tabela,
      forceRefresh: forceRefresh,
    );
    if (!mounted || seq != _loadSeq) return;
    setState(() {
      _info = info;
    });
  }

  String _formatarCurto(DateTime dt) {
    final local = dt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm às $hh:$min';
  }

  String _formatarCompleto(DateTime dt) {
    final local = dt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy às $hh:$min';
  }

  String _montarTooltip(SapRoboUltimaAtualizacao info) {
    final linhas = <String>[
      'Origem: Robô Python SAP (robo_logs)',
      'Tabela: ${info.tabela.tabela} (${info.tabela.codigoRelatorio})',
    ];
    if (info.atualizadoEm != null) {
      final origemHora = info.confirmadoUpsertSupabase
          ? 'Última atualização da tabela'
          : 'Último ciclo concluído';
      linhas.add('$origemHora: ${_formatarCompleto(info.atualizadoEm!)}');
    } else {
      linhas.add('Nenhuma atualização concluída encontrada em robo_logs.');
    }

    if (info.ultimoStatusCiclo != null) {
      final quando = info.ultimoStatusEm != null
          ? ' (${_formatarCompleto(info.ultimoStatusEm!)})'
          : '';
      linhas.add('Último ciclo: ${info.ultimoStatusCiclo}$quando');
    }

    if (info.ultimoCicloComErro && info.ultimaMensagem != null) {
      final msg = info.ultimaMensagem!.length > 120
          ? '${info.ultimaMensagem!.substring(0, 120)}...'
          : info.ultimaMensagem!;
      linhas.add('Detalhe: $msg');
    }

    linhas.add('Clique para consultar novamente');
    return linhas.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    if (info == null || !info.consultaDisponivel) {
      return const SizedBox.shrink();
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isErroRecente = info.ultimoCicloComErro;

    final labelTexto = info.atualizadoEm != null
        ? 'Atualizado em ${_formatarCurto(info.atualizadoEm!)}'
        : 'Atualização SAP: sem registro';

    final bgColor = isErroRecente
        ? (isDark
            ? colors.warning.withValues(alpha: 0.20)
            : colors.warningBackground)
        : colors.surfaceSecondary;
    final borderColor = isErroRecente ? colors.warning : colors.borderDefault;
    final iconColor = isErroRecente
        ? colors.warning
        : (isDark
            ? TFPrimitiveColors.blue300
            : SapTableStyle.toolbarAccent(context));
    final tooltipText = _montarTooltip(info);

    final badge = Tooltip(
      message: tooltipText,
      child: Semantics(
        button: true,
        label: '$labelTexto. Tabela ${info.tabela.tabela}.',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey<String>('sap_robo_sync_badge_${widget.tabela.tabela}'),
            onTap: () => _carregar(forceRefresh: true),
            borderRadius: BorderRadius.circular(TFRadius.r8),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 6 : 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isErroRecente
                        ? Icons.warning_amber_rounded
                        : Icons.update,
                    size: 14,
                    color: iconColor,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      labelTexto,
                      softWrap: true,
                      style: typography.caption.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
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
    if (widget.outerPadding != null) {
      return Padding(padding: widget.outerPadding!, child: badge);
    }
    return badge;
  }
}
