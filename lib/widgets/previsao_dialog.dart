import 'package:flutter/material.dart';
import '../design_system/foundations/tf_breakpoints.dart';
import '../design_system/foundations/tf_colors.dart';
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
  final CarteiraService? carteiraService;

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
    this.carteiraService,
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
    CarteiraService? carteiraService,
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
        carteiraService: carteiraService,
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
    CarteiraService? carteiraService,
  }) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PrevisaoDialog(
        isLote: true,
        notaSapIds: notaSapIds,
        numeroPorNotaId: numeroPorNotaId,
        vencimentoPorNotaId: vencimentoPorNotaId,
        carteiraService: carteiraService,
      ),
    );
  }

  @override
  State<PrevisaoDialog> createState() => _PrevisaoDialogState();
}

class _PrevisaoDialogState extends State<PrevisaoDialog> {
  CarteiraService? _carteiraServiceInstance;
  CarteiraService get _carteiraService =>
      widget.carteiraService ?? (_carteiraServiceInstance ??= CarteiraService());

  late int _mesSelecionado;
  late int _anoSelecionado;
  late TextEditingController _motivoController;
  bool _salvando = false;
  String? _erroSalvar;
  List<HistoricoPrevisaoNota>? _historico;
  bool _carregandoHistorico = false;
  String? _erroHistorico;
  bool _mostrarHistorico = false;
  int _histLoadSeq = 0;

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
    _histLoadSeq++;
    _motivoController.dispose();
    super.dispose();
  }

  Future<void> _carregarHistorico() async {
    final notaId = widget.notaSapId;
    if (!mounted || notaId == null || notaId.isEmpty) return;
    final seq = ++_histLoadSeq;
    setState(() {
      _carregandoHistorico = true;
      _erroHistorico = null;
    });

    try {
      final hist =
          await _carteiraService.obterHistoricoPrevisoes(notaSapId: notaId);
      if (!mounted || seq != _histLoadSeq) return;
      setState(() {
        _historico = hist;
        _carregandoHistorico = false;
      });
    } catch (e) {
      debugPrint('[PrevisaoDialog] Erro ao carregar histórico: $e');
      if (!mounted || seq != _histLoadSeq) return;
      setState(() {
        _erroHistorico =
            'Não foi possível carregar o histórico de reprogramações.';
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
        'temRisco': violacoes > 0 || coincidem > 0,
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
    if (_salvando) return;
    if (widget.isLote && widget.notaSapIds.isEmpty) {
      setState(() {
        _erroSalvar = 'Selecione ao menos uma nota para definir a previsão em lote.';
      });
      return;
    }
    if (!widget.isLote &&
        (widget.notaSapId == null || widget.notaSapId!.isEmpty)) {
      setState(() {
        _erroSalvar = 'Nota SAP inválida para registrar a previsão.';
      });
      return;
    }

    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });
    final motivo = _motivoController.text.trim();

    try {
      if (widget.isLote) {
        final loteId = await _carteiraService.atribuirPrevisaoEmLote(
          notaSapIds: widget.notaSapIds,
          numeroPorNotaId: widget.numeroPorNotaId,
          mes: _mesSelecionado,
          ano: _anoSelecionado,
          motivo: motivo.isEmpty ? 'Atribuição em lote' : motivo,
        );

        if (!mounted) return;
        setState(() => _salvando = false);
        if (loteId != null && loteId.isNotEmpty) {
          Navigator.of(context).pop(loteId);
        } else {
          setState(() {
            _erroSalvar =
                'Não foi possível salvar a previsão em lote. Tente novamente.';
          });
        }
      } else {
        final ok = await _carteiraService.atribuirPrevisaoIndividual(
          notaSapId: widget.notaSapId!,
          numeroNota: widget.numeroNota ?? '',
          mes: _mesSelecionado,
          ano: _anoSelecionado,
          motivo: motivo.isEmpty ? null : motivo,
        );

        if (!mounted) return;
        setState(() => _salvando = false);
        if (ok) {
          Navigator.of(context).pop(true);
        } else {
          setState(() {
            _erroSalvar = 'Não foi possível salvar a previsão. Tente novamente.';
          });
        }
      }
    } catch (e) {
      debugPrint('[PrevisaoDialog] Erro ao salvar previsão: $e');
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erroSalvar = 'Não foi possível salvar a previsão. Tente novamente.';
      });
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
    required bool expandirParaEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();
    final deveExpandir = isClaroEstreito || expandirParaEstreito;

    return DropdownButtonFormField<int>(
      initialValue: _mesSelecionado,
      isExpanded: deveExpandir,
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
            maxLines: deveExpandir ? 1 : null,
            overflow: deveExpandir ? TextOverflow.ellipsis : null,
            style: isClaroEstreito
                ? (tfTypography?.bodyMedium ?? const TextStyle(fontSize: 13)).copyWith(
                    color: tfColors?.textPrimary ?? colors.onSurface,
                  )
                : const TextStyle(fontSize: 13),
          ),
        );
      }),
      onChanged: _salvando
          ? null
          : (val) {
              if (val != null) setState(() => _mesSelecionado = val);
            },
    );
  }

  Widget _buildDropdownAno({
    required List<int> anos,
    required TaskFlowThemeExtension? ext,
    required ColorScheme colors,
    required bool isClaroEstreito,
    required bool expandirParaEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();
    final deveExpandir = isClaroEstreito || expandirParaEstreito;

    return DropdownButtonFormField<int>(
      initialValue: _anoSelecionado,
      isExpanded: deveExpandir,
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
            maxLines: deveExpandir ? 1 : null,
            overflow: deveExpandir ? TextOverflow.ellipsis : null,
            style: isClaroEstreito
                ? (tfTypography?.bodyMedium ?? const TextStyle(fontSize: 13)).copyWith(
                    color: tfColors?.textPrimary ?? colors.onSurface,
                  )
                : const TextStyle(fontSize: 13),
          ),
        );
      }).toList(),
      onChanged: _salvando
          ? null
          : (val) {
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
          onPressed: _salvando ? null : () => Navigator.of(context).pop(null),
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
    required bool expandirParaEstreito,
  }) {
    final tfColors = ext?.colors;
    final tfTypography = ext?.typography;
    final spacing = ext?.spacing ?? const TFSpacing();
    final radius = ext?.radius ?? const TFRadius();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isViolacao = analiseRisco['tipo'] == 'violacao' || (analiseRisco['violacoes'] ?? 0) > 0;
    final dangerText = tfColors != null
        ? (isDark ? tfColors.danger : TFPrimitiveColors.red700)
        : Colors.red.shade900;
    final warningText = tfColors != null
        ? (isDark ? tfColors.warning : tfColors.warningForeground)
        : Colors.amber.shade900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_erroSalvar != null) ...[
          Container(
            padding: EdgeInsets.all(isClaroEstreito ? spacing.md : 12),
            decoration: BoxDecoration(
              color: tfColors?.dangerBackground ?? colors.errorContainer,
              borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
              border: Border.all(
                color: (tfColors?.danger ?? colors.error).withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 20,
                  color: tfColors?.danger ?? colors.error,
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    _erroSalvar!,
                    style: (tfTypography?.bodySmall ?? const TextStyle(fontSize: 12))
                        .copyWith(
                      color: dangerText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isClaroEstreito ? spacing.md : 12),
        ],

        // Seleção de Mês e Ano
        if (isClaroEstreito)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDropdownMes(
                ext: ext,
                colors: colors,
                isClaroEstreito: true,
                expandirParaEstreito: expandirParaEstreito,
              ),
              SizedBox(height: spacing.lg),
              _buildDropdownAno(
                anos: anos,
                ext: ext,
                colors: colors,
                isClaroEstreito: true,
                expandirParaEstreito: expandirParaEstreito,
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildDropdownMes(
                  ext: ext,
                  colors: colors,
                  isClaroEstreito: false,
                  expandirParaEstreito: expandirParaEstreito,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _buildDropdownAno(
                  anos: anos,
                  ext: ext,
                  colors: colors,
                  isClaroEstreito: false,
                  expandirParaEstreito: expandirParaEstreito,
                ),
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
                  ? (tfColors?.dangerBackground ??
                      (tfColors?.danger ?? Colors.red).withValues(alpha: 0.08))
                  : (tfColors?.warningBackground ??
                      Colors.amber.withValues(alpha: 0.12)),
              borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
              border: Border.all(
                color: isViolacao
                    ? (tfColors?.danger ?? Colors.red).withValues(alpha: 0.45)
                    : (tfColors?.warning ?? Colors.amber)
                        .withValues(alpha: isClaroEstreito ? 0.6 : 0.45),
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
                      : warningText,
                ),
                SizedBox(width: isClaroEstreito ? spacing.sm : 10),
                Expanded(
                  child: Text(
                    widget.isLote
                        ? (isViolacao
                            ? '${analiseRisco["violacoes"]} nota(s) possuem prazo SAP anterior à previsão escolhida!'
                            : '${analiseRisco["coincidem"]} nota(s) vencem no mesmo mês da previsão escolhida (atenção SIT-2).')
                        : analiseRisco['mensagem'].toString(),
                    style: (isClaroEstreito
                            ? (tfTypography?.bodySmall ?? const TextStyle(fontSize: 12))
                            : const TextStyle(fontSize: 12))
                        .copyWith(
                      fontWeight: FontWeight.bold,
                      color: isViolacao ? dangerText : warningText,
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
                  Expanded(
                    child: Text(
                      'Histórico de Reprogramações (${_historico?.length ?? 0})',
                      softWrap: true,
                      style: (isClaroEstreito
                              ? (tfTypography?.labelMedium ??
                                  const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))
                              : const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))
                          .copyWith(
                        fontWeight: FontWeight.bold,
                        color: tfColors?.primary ?? colors.primary,
                      ),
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
            else if (_erroHistorico != null)
              Container(
                padding: EdgeInsets.all(spacing.sm),
                decoration: BoxDecoration(
                  color: tfColors?.dangerBackground ?? colors.errorContainer,
                  borderRadius: BorderRadius.circular(radius.sm),
                  border: Border.all(
                    color: (tfColors?.danger ?? colors.error).withValues(alpha: 0.45),
                  ),
                ),
                child: Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _erroHistorico!,
                      style: TextStyle(
                        fontSize: 11,
                        color: dangerText,
                      ),
                    ),
                    TextButton.icon(
                      key: const ValueKey<String>('previsao_historico_retry_btn'),
                      onPressed: _carregarHistorico,
                      icon: const Icon(Icons.refresh, size: 14),
                      label: const Text('Tentar novamente'),
                      style: TextButton.styleFrom(
                        foregroundColor: tfColors?.primary ?? colors.primary,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              )
            else if (_historico == null || _historico!.isEmpty)
              Text(
                'Nenhum histórico registrado para esta nota.',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
                ),
              )
            else
              Container(
                padding: EdgeInsets.all(isClaroEstreito ? spacing.sm : 8),
                decoration: BoxDecoration(
                  color: tfColors?.surfaceSecondary ?? colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(isClaroEstreito ? radius.sm : 8),
                  border: Border.all(
                    color: tfColors?.borderSubtle ?? colors.outlineVariant,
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
                            color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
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
                                    color: tfColors?.textPrimary ?? colors.onSurface,
                                  ),
                                ),
                                Text(
                                  'Por: ${h.alteradoPorNome ?? "Usuário"} em ${h.alteradoEm.day}/${h.alteradoEm.month}/${h.alteradoEm.year} ${h.alteradoEm.hour}:${h.alteradoEm.minute.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
                                  ),
                                ),
                                if (h.motivo != null && h.motivo!.isNotEmpty)
                                  Text(
                                    'Motivo: ${h.motivo}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontStyle: FontStyle.italic,
                                      color: tfColors?.textSecondary ?? colors.onSurfaceVariant,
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
    final loteVazio = widget.isLote && widget.notaSapIds.isEmpty;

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
            onPressed: (_salvando || loteVazio) ? null : _salvar,
            icon: _salvando
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tfColors?.primaryForeground ?? colors.onPrimary,
                    ),
                  )
                : const Icon(Icons.check, size: 16),
            label: Text(
              _salvando ? 'Salvando...' : 'Salvar Previsão',
              softWrap: true,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: tfColors?.primary ?? colors.primary,
              foregroundColor: tfColors?.primaryForeground ?? colors.onPrimary,
              minimumSize: const Size(0, 44),
              padding: EdgeInsets.symmetric(horizontal: spacing.lg, vertical: spacing.md),
            ),
          ),
        ],
      );
    }

    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: (_salvando || loteVazio) ? null : _salvar,
          icon: _salvando
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: tfColors?.primaryForeground ?? colors.onPrimary,
                  ),
                )
              : const Icon(Icons.check, size: 16),
          label: Text(_salvando ? 'Salvando...' : 'Salvar Previsão'),
          style: ElevatedButton.styleFrom(
            backgroundColor: tfColors?.primary ?? colors.primary,
            foregroundColor: tfColors?.primaryForeground ?? colors.onPrimary,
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
    final expandirParaEstreito = mediaQuery.size.width < TFBreakpoints.xs;
    final spacing = ext?.spacing ?? const TFSpacing();
    final radius = ext?.radius ?? const TFRadius();
    final now = DateTime.now();
    final anosSet = <int>{
      for (var i = 0; i < 6; i++) now.year + i,
      _anoSelecionado,
    };
    final anos = anosSet.toList()..sort();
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
      expandirParaEstreito: expandirParaEstreito,
    );
    final footer = _buildFooter(
      ext: ext,
      colors: colors,
      isClaroEstreito: isClaroEstreito,
    );

    if (isClaroEstreito) {
      return PopScope(
        canPop: !_salvando,
        child: Dialog(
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
        ),
      );
    }

    return PopScope(
      canPop: !_salvando,
      child: Dialog(
        backgroundColor: ext?.colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: ext?.colors.borderSubtle ?? colors.outlineVariant),
        ),
        insetPadding: EdgeInsets.symmetric(
          horizontal: expandirParaEstreito ? 16 : 24,
          vertical: expandirParaEstreito ? 16 : 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: (mediaQuery.size.height * 0.90).clamp(320.0, 680.0),
          ),
          child: Padding(
            padding: EdgeInsets.all(expandirParaEstreito ? 18 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cabeçalho
                header,
                Divider(height: 24, color: ext?.colors.borderSubtle),

                Flexible(
                  child: SingleChildScrollView(
                    child: body,
                  ),
                ),
                Divider(height: 24, color: ext?.colors.borderSubtle),

                // Botões de Ação
                footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
