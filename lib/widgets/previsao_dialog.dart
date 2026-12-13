import 'package:flutter/material.dart';
import '../design_system/foundations/tf_breakpoints.dart';
import '../design_system/foundations/tf_radius.dart';
import '../design_system/foundations/tf_spacing.dart';
import '../design_system/theme/taskflow_theme_extension.dart';
import '../models/carteira_manutencao_models.dart';
import '../services/carteira_service.dart';
import '../services/theme_service.dart';

/// Modal dialog para atribuição ou reprogramação de previsão de atendimento (Individual ou em Lote).
class PrevisaoDialog extends StatefulWidget {
  final String? notaSapId;
  final String? numeroNota;
  final DateTime? dataVencimento;
  final int? mesAtual;
  final int? anoAtual;
  final String? motivoAtual;

  // Parâmetros para modo em lote
  final bool isLote;
  final List<String> notaSapIds;
  final Map<String, String> numeroPorNotaId;
  final Map<String, DateTime?> vencimentoPorNotaId;

  const PrevisaoDialog({
    super.key,
    this.notaSapId,
    this.numeroNota,
    this.dataVencimento,
    this.mesAtual,
    this.anoAtual,
    this.motivoAtual,
    this.isLote = false,
    this.notaSapIds = const [],
    this.numeroPorNotaId = const {},
    this.vencimentoPorNotaId = const {},
  });

  /// Abre o modal para uma nota individual
  static Future<bool?> showIndividual(
    BuildContext context, {
    required String notaSapId,
    required String numeroNota,
    DateTime? dataVencimento,
    int? mesAtual,
    int? anoAtual,
    String? motivoAtual,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PrevisaoDialog(
        notaSapId: notaSapId,
        numeroNota: numeroNota,
        dataVencimento: dataVencimento,
        mesAtual: mesAtual,
        anoAtual: anoAtual,
        motivoAtual: motivoAtual,
        isLote: false,
      ),
    );
  }

  /// Abre o modal para seleção em lote
  static Future<String?> showLote(
    BuildContext context, {
    required List<String> notaSapIds,
    required Map<String, String> numeroPorNotaId,
    required Map<String, DateTime?> vencimentoPorNotaId,
  }) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PrevisaoDialog(
        isLote: true,
        notaSapIds: notaSapIds,
        numeroPorNotaId: numeroPorNotaId,
        vencimentoPorNotaId: vencimentoPorNotaId,
      ),
    );
  }

  @override
  State<PrevisaoDialog> createState() => _PrevisaoDialogState();
}

class _PrevisaoDialogState extends State<PrevisaoDialog> {
  late int _mesSelecionado;
  late int _anoSelecionado;
  late TextEditingController _motivoController;
  bool _salvando = false;
  List<HistoricoPrevisaoNota>? _historico;
  bool _carregandoHistorico = false;
  bool _mostrarHistorico = false;

  static const List<String> _nomesMeses = [
    'Janeiro (01)',
    'Fevereiro (02)',
    'Março (03)',
    'Abril (04)',
    'Maio (05)',
    'Junho (06)',
    'Julho (07)',
    'Agosto (08)',
    'Setembro (09)',
    'Outubro (10)',
    'Novembro (11)',
    'Dezembro (12)',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _mesSelecionado = widget.mesAtual ?? (now.month == 12 ? 1 : now.month + 1);
    _anoSelecionado = widget.anoAtual ?? (now.month == 12 ? now.year + 1 : now.year);
    _motivoController = TextEditingController(text: widget.motivoAtual ?? '');

    if (!widget.isLote && widget.notaSapId != null) {
      _carregarHistorico();
    }
  }

  @override
  void dispose() {
    _motivoController.dispose();
    super.dispose();
  }

  Future<void> _carregarHistorico() async {
    setState(() => _carregandoHistorico = true);
    final hist = await CarteiraService().obterHistoricoPrevisoes(notaSapId: widget.notaSapId!);
    if (mounted) {
      setState(() {
        _historico = hist;
        _carregandoHistorico = false;
      });
    }
  }

  /// Confronta o mês e ano selecionados com os vencimentos para alertar risco
  Map<String, dynamic> _analisarRisco() {
    if (widget.isLote) {
      int violacoes = 0;
      int coincidem = 0;

      for (final id in widget.notaSapIds) {
        final venc = widget.vencimentoPorNotaId[id];
        if (venc != null) {
          if (_anoSelecionado > venc.year || (_anoSelecionado == venc.year && _mesSelecionado > venc.month)) {
            violacoes++;
          } else if (_anoSelecionado == venc.year && _mesSelecionado == venc.month) {
            coincidem++;
          }
        }
      }

      return {
        'temRisco': violacoes > 0,
        'violacoes': violacoes,
        'coincidem': coincidem,
      };
    } else {
      final venc = widget.dataVencimento;
      if (venc == null) return {'temRisco': false, 'tipo': 'sem_prazo'};

      if (_anoSelecionado > venc.year || (_anoSelecionado == venc.year && _mesSelecionado > venc.month)) {
        return {
          'temRisco': true,
          'tipo': 'violacao',
          'mensagem': 'A previsão é posterior ao vencimento da nota (${venc.day.toString().padLeft(2, '0')}/${venc.month.toString().padLeft(2, '0')}/${venc.year}) — Risco Crítico de Violação (SIT-3).',
        };
      } else if (_anoSelecionado == venc.year && _mesSelecionado == venc.month) {
        return {
          'temRisco': true,
          'tipo': 'atencao',
          'mensagem': 'A previsão coincide com o mês de vencimento da nota (${venc.day.toString().padLeft(2, '0')}/${venc.month.toString().padLeft(2, '0')}/${venc.year}) — Risco de Incerteza Temporal (SIT-2).',
        };
      }

      return {'temRisco': false, 'tipo': 'compativel'};
    }
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final motivo = _motivoController.text.trim();

    if (widget.isLote) {
      final loteId = await CarteiraService().atribuirPrevisaoEmLote(
        notaSapIds: widget.notaSapIds,
        numeroPorNotaId: widget.numeroPorNotaId,
        mes: _mesSelecionado,
        ano: _anoSelecionado,
        motivo: motivo.isEmpty ? 'Atribuição em lote' : motivo,
      );

      if (mounted) {
        setState(() => _salvando = false);
        Navigator.of(context).pop(loteId);
      }
    } else {
      final ok = await CarteiraService().atribuirPrevisaoIndividual(
        notaSapId: widget.notaSapId!,
        numeroNota: widget.numeroNota ?? '',
        mes: _mesSelecionado,
        ano: _anoSelecionado,
        motivo: motivo.isEmpty ? null : motivo,
      );

      if (mounted) {
        setState(() => _salvando = false);
        Navigator.of(context).pop(ok);
      }
    }
  }

  bool _isClaroEstreito(BuildContext context) {
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        TFBreakpoints.isMobile(context);
  }

  Widget _buildDropdownMes({
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();

    return DropdownButtonFormField<int>(
      value: _mesSelecionado,
      isExpanded: isClaroEstreito,
      decoration: InputDecoration(
        labelText: 'Mês de Atendimento',
        border: const OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(
          horizontal: isClaroEstreito ? spacing.md : 12,
          vertical: 14,
        ),
      ),
      items: List.generate(12, (index) {
        final mes = index + 1;
        return DropdownMenuItem<int>(
          value: mes,
          child: Text(
            _nomesMeses[index],
            maxLines: isClaroEstreito ? 1 : null,
            overflow: isClaroEstreito ? TextOverflow.ellipsis : null,
            style: isClaroEstreito
                ? (tfTypography?.bodyMedium ?? const TextStyle(fontSize: 13)).copyWith(
                    color: tfColors?.textPrimary ?? colors.onSurface,
                  )
                : const TextStyle(fontSize: 13),
          ),
        );
      }),
      onChanged: (val) {
        if (val != null) setState(() => _mesSelecionado = val);
      },
    );
  }

  Widget _buildDropdownAno({
    required List<int> anos,
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();

    return DropdownButtonFormField<int>(
      value: _anoSelecionado,
      isExpanded: isClaroEstreito,
      decoration: InputDecoration(
        labelText: 'Ano',
        border: const OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(
          horizontal: isClaroEstreito ? spacing.md : 12,
          vertical: 14,
        ),
      ),
      items: anos.map((ano) {
        return DropdownMenuItem<int>(
          value: ano,
          child: Text(
            ano.toString(),
            maxLines: isClaroEstreito ? 1 : null,
            overflow: isClaroEstreito ? TextOverflow.ellipsis : null,
            style: isClaroEstreito
                ? (tfTypography?.bodyMedium ?? const TextStyle(fontSize: 13)).copyWith(
                    color: tfColors?.textPrimary ?? colors.onSurface,
                  )
                : const TextStyle(fontSize: 13),
          ),
        );
      }).toList(),
      onChanged: (val) {
        if (val != null) setState(() => _anoSelecionado = val);
      },
    );
  }

  Widget _buildHeader({
    required String titulo,
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();
    final radius = ext?.radius ?? const TFRadius();

    return Row(
      crossAxisAlignment: isClaroEstreito ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.all(isClaroEstreito ? spacing.sm : 8),
          decoration: BoxDecoration(
            color: (tfColors?.primary ?? colors.primary).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
          ),
          child: Icon(Icons.calendar_month, color: tfColors?.primary ?? colors.primary),
        ),
        SizedBox(width: isClaroEstreito ? spacing.sm : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                softWrap: true,
                style: isClaroEstreito
                    ? (tfTypography?.sectionTitle ?? const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)).copyWith(
                        fontWeight: FontWeight.bold,
                        color: tfColors?.textPrimary ?? colors.onSurface,
                      )
                    : const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                overflow: isClaroEstreito ? null : TextOverflow.ellipsis,
              ),
              if (isClaroEstreito) SizedBox(height: spacing.xxs),
              Text(
                widget.isLote
                    ? 'Atribui mês e ano de atendimento para as notas selecionadas'
                    : 'Gerenciamento da previsão individual de atendimento',
                softWrap: true,
                style: isClaroEstreito
                    ? (tfTypography?.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
                        color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
                      )
                    : TextStyle(fontSize: 12, color: tfColors?.textSecondary ?? Colors.grey.shade600),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Fechar',
          color: isClaroEstreito ? (tfColors?.textSecondary ?? colors.onSurfaceVariant) : null,
          onPressed: () => Navigator.of(context).pop(null),
        ),
      ],
    );
  }

  Widget _buildBody({
    required List<int> anos,
    required Map<String, dynamic> analiseRisco,
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();
    final radius = ext?.radius ?? const TFRadius();
    final isViolacao = analiseRisco['tipo'] == 'violacao' || (analiseRisco['violacoes'] ?? 0) > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Seleção de Mês e Ano
        if (isClaroEstreito)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDropdownMes(ext: ext, colors: colors, isClaroEstreito: true),
              SizedBox(height: spacing.lg),
              _buildDropdownAno(anos: anos, ext: ext, colors: colors, isClaroEstreito: true),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildDropdownMes(ext: ext, colors: colors, isClaroEstreito: false),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _buildDropdownAno(anos: anos, ext: ext, colors: colors, isClaroEstreito: false),
              ),
            ],
          ),
        SizedBox(height: isClaroEstreito ? spacing.lg : 16),

        // Alerta de Prazo e Risco
        if (analiseRisco['temRisco'] == true) ...[
          Container(
            padding: EdgeInsets.all(isClaroEstreito ? spacing.md : 12),
            decoration: BoxDecoration(
              color: isViolacao
                  ? (tfColors?.danger ?? Colors.red).withValues(alpha: 0.08)
                  : isClaroEstreito
                      ? (tfColors?.warningBackground ?? Colors.amber.withValues(alpha: 0.12))
                      : (tfColors?.warning ?? Colors.amber).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
              border: Border.all(
                color: isViolacao
                    ? (tfColors?.danger ?? Colors.red).withValues(alpha: 0.4)
                    : (tfColors?.warning ?? Colors.amber).withValues(alpha: isClaroEstreito ? 0.6 : 0.4),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: isViolacao
                      ? (tfColors?.danger ?? Colors.red)
                      : (tfColors?.warning ?? Colors.amber.shade800),
                ),
                SizedBox(width: isClaroEstreito ? spacing.sm : 10),
                Expanded(
                  child: Text(
                    widget.isLote
                        ? '${analiseRisco["violacoes"]} nota(s) possuem prazo SAP anterior à previsão escolhida!'
                        : analiseRisco['mensagem'].toString(),
                    style: (isClaroEstreito
                            ? (tfTypography?.bodySmall ?? const TextStyle(fontSize: 12))
                            : const TextStyle(fontSize: 12))
                        .copyWith(
                      fontWeight: FontWeight.bold,
                      color: isViolacao
                          ? (tfColors?.danger ?? Colors.red.shade900)
                          : isClaroEstreito
                              ? (tfColors?.warningForeground ?? Colors.amber.shade900)
                              : (tfColors?.warning ?? Colors.amber.shade900),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isClaroEstreito ? spacing.lg : 16),
        ],

        // Motivo ou Justificativa da Previsão
        if (isClaroEstreito) ...[
          Text(
            'Motivo / Justificativa da Previsão (Opcional)',
            softWrap: true,
            style: (tfTypography?.labelMedium ?? const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)).copyWith(
              color: tfColors?.textPrimary ?? colors.onSurface,
            ),
          ),
          SizedBox(height: spacing.xs),
          TextField(
            controller: _motivoController,
            minLines: 2,
            maxLines: 3,
            style: (tfTypography?.bodyLarge ?? const TextStyle(fontSize: 14)).copyWith(
              color: tfColors?.textPrimary ?? colors.onSurface,
            ),
            decoration: InputDecoration(
              hintText: 'Ex: Disponibilidade de equipe, janela de desligamento, etc.',
              hintMaxLines: 2,
              hintStyle: (tfTypography?.bodyMedium ?? const TextStyle(fontSize: 13)).copyWith(
                color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
              ),
              border: const OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.md,
              ),
            ),
          ),
        ] else
          TextField(
            controller: _motivoController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Motivo / Justificativa da Previsão (Opcional)',
              hintText: 'Ex: Disponibilidade de equipe, janela de desligamento, etc.',
              border: OutlineInputBorder(),
            ),
          ),
        SizedBox(height: isClaroEstreito ? spacing.sm : 8),

        // Sugestões de Motivo
        Wrap(
          spacing: isClaroEstreito ? spacing.sm : 6,
          runSpacing: isClaroEstreito ? spacing.sm : 4,
          children: [
            'Disponibilidade de equipe',
            'Janela de desligamento',
            'Aguardando sobressalente',
            'Alinhamento com cliente',
          ].map((sugestao) {
            if (isClaroEstreito) {
              return ActionChip(
                label: Text(
                  sugestao,
                  softWrap: true,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: (tfTypography?.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
                    color: tfColors?.textPrimary ?? colors.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                backgroundColor: tfColors?.surfaceSecondary,
                side: BorderSide(color: tfColors?.borderDefault ?? colors.outline),
                padding: EdgeInsets.symmetric(horizontal: spacing.xs, vertical: spacing.xs),
                labelPadding: EdgeInsets.symmetric(horizontal: spacing.sm),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onPressed: () {
                  setState(() {
                    _motivoController.text = sugestao;
                  });
                },
              );
            }

            return ActionChip(
              label: Text(sugestao, style: const TextStyle(fontSize: 10)),
              padding: EdgeInsets.zero,
              onPressed: () {
                setState(() {
                  _motivoController.text = sugestao;
                });
              },
            );
          }).toList(),
        ),
        SizedBox(height: isClaroEstreito ? spacing.lg : 16),

        // Histórico de Alterações (se modo individual)
        if (!widget.isLote) ...[
          InkWell(
            borderRadius: isClaroEstreito ? BorderRadius.circular(radius.sm) : null,
            onTap: () {
              setState(() => _mostrarHistorico = !_mostrarHistorico);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _mostrarHistorico ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                    size: 18,
                    color: tfColors?.primary ?? colors.primary,
                  ),
                  const SizedBox(width: 4),
                  if (isClaroEstreito)
                    Expanded(
                      child: Text(
                        'Histórico de Reprogramações (${_historico?.length ?? 0})',
                        softWrap: true,
                        style: (tfTypography?.labelMedium ?? const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)).copyWith(
                          fontWeight: FontWeight.bold,
                          color: tfColors?.primary ?? colors.primary,
                        ),
                      ),
                    )
                  else
                    Text(
                      'Histórico de Reprogramações (${_historico?.length ?? 0})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: tfColors?.primary ?? colors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_mostrarHistorico) ...[
            const SizedBox(height: 8),
            if (_carregandoHistorico)
              const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)))
            else if (_historico == null || _historico!.isEmpty)
              Text(
                'Nenhum histórico registrado para esta nota.',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: isClaroEstreito ? (tfColors?.textSecondary ?? Colors.grey.shade600) : Colors.grey.shade600,
                ),
              )
            else
              Container(
                padding: EdgeInsets.all(isClaroEstreito ? spacing.sm : 8),
                decoration: BoxDecoration(
                  color: isClaroEstreito ? (tfColors?.surfaceSecondary ?? Colors.grey.shade50) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
                  border: Border.all(
                    color: isClaroEstreito ? (tfColors?.borderSubtle ?? Colors.grey.shade300) : Colors.grey.shade300,
                  ),
                ),
                child: Column(
                  children: _historico!.map((h) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.history,
                            size: 14,
                            color: isClaroEstreito ? (tfColors?.textSecondary ?? Colors.grey.shade600) : Colors.grey.shade600,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  h.descricaoMudanca,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isClaroEstreito ? tfColors?.textPrimary : null,
                                  ),
                                ),
                                Text(
                                  'Por: ${h.alteradoPorNome ?? "Usuário"} em ${h.alteradoEm.day}/${h.alteradoEm.month}/${h.alteradoEm.year} ${h.alteradoEm.hour}:${h.alteradoEm.minute.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isClaroEstreito ? (tfColors?.textSecondary ?? Colors.grey.shade600) : Colors.grey.shade600,
                                  ),
                                ),
                                if (h.motivo != null && h.motivo!.isNotEmpty)
                                  Text(
                                    'Motivo: ${h.motivo}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontStyle: FontStyle.italic,
                                      color: isClaroEstreito ? (tfColors?.textSecondary ?? Colors.grey.shade700) : Colors.grey.shade700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _buildFooter({
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
  }) {
    final tfColors = ext?.colors;
    final spacing = ext?.spacing ?? const TFSpacing();

    if (isClaroEstreito) {
      return Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing.sm,
        runSpacing: spacing.sm,
        children: [
          TextButton(
            onPressed: _salvando ? null : () => Navigator.of(context).pop(null),
            style: TextButton.styleFrom(
              foregroundColor: tfColors?.textSecondary ?? colors.onSurfaceVariant,
              minimumSize: const Size(0, 44),
              padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
            ),
            child: const Text('Cancelar', softWrap: true),
          ),
          ElevatedButton.icon(
            onPressed: _salvando ? null : _salvar,
            icon: _salvando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check, size: 16),
            label: Text(
              _salvando ? 'Salvando...' : 'Salvar Previsão',
              softWrap: true,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: tfColors?.primary ?? colors.primary,
              foregroundColor: tfColors?.primaryForeground ?? Colors.white,
              minimumSize: const Size(0, 44),
              padding: EdgeInsets.symmetric(horizontal: spacing.lg, vertical: spacing.md),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancelar'),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: _salvando ? null : _salvar,
          icon: _salvando
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.check, size: 16),
          label: Text(_salvando ? 'Salvando...' : 'Salvar Previsão'),
          style: ElevatedButton.styleFrom(
            backgroundColor: tfColors?.primary ?? colors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    final colors = Theme.of(context).colorScheme;
    final mediaQuery = MediaQuery.of(context);
    final isClaroEstreito = _isClaroEstreito(context);
    final spacing = ext?.spacing ?? const TFSpacing();
    final radius = ext?.radius ?? const TFRadius();
    final now = DateTime.now();
    final anos = List.generate(6, (i) => now.year + i);
    final analiseRisco = _analisarRisco();

    final titulo = widget.isLote
        ? 'Definir Previsão em Lote (${widget.notaSapIds.length} notas)'
        : 'Previsão de Atendimento — Nota ${widget.numeroNota ?? ""}';

    final header = _buildHeader(
      titulo: titulo,
      ext: ext,
      colors: colors,
      isClaroEstreito: isClaroEstreito,
    );
    final body = _buildBody(
      anos: anos,
      analiseRisco: analiseRisco,
      ext: ext,
      colors: colors,
      isClaroEstreito: isClaroEstreito,
    );
    final footer = _buildFooter(
      ext: ext,
      colors: colors,
      isClaroEstreito: isClaroEstreito,
    );

    if (isClaroEstreito) {
      return Dialog(
        backgroundColor: ext?.colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.lg),
          side: BorderSide(color: ext?.colors.borderSubtle ?? colors.outlineVariant),
        ),
        insetPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.md),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: mediaQuery.size.height * 0.92,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    spacing.lg,
                    spacing.lg,
                    spacing.lg,
                    spacing.md,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      Divider(height: spacing.lg, color: ext?.colors.borderSubtle),
                      SizedBox(height: spacing.sm),
                      body,
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: ext?.colors.borderSubtle),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  spacing.lg,
                  spacing.md,
                  spacing.lg,
                  spacing.md,
                ),
                child: footer,
              ),
            ],
          ),
        ),
      );
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cabeçalho
              header,
              const Divider(height: 24),

              Expanded(
                child: SingleChildScrollView(
                  child: body,
                ),
              ),
              const Divider(height: 24),

              // Botões de Ação
              footer,
            ],
          ),
        ),
      ),
    );
  }
}
