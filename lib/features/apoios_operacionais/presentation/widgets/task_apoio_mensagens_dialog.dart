import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../notificacoes/data/notificacoes_gateway_service.dart';
import '../../../notificacoes/domain/models/notificacao_interna.dart';

/// Conversa operacional vinculada a uma solicitação de apoio.
/// Acessível exclusivamente às unidades participantes; não expõe chat privado
/// de outras divisões e não altera o status formal da solicitação.
class TaskApoioMensagensDialog extends StatefulWidget {
  final String solicitacaoId;
  final String tituloSolicitacao;
  final String usuarioAtualId;
  final String usuarioAtualNome;
  final bool modoDemonstracao;
  final NotificacoesGatewayService? gateway;

  const TaskApoioMensagensDialog({
    super.key,
    required this.solicitacaoId,
    required this.tituloSolicitacao,
    required this.usuarioAtualId,
    required this.usuarioAtualNome,
    this.modoDemonstracao = false,
    this.gateway,
  });

  @override
  State<TaskApoioMensagensDialog> createState() =>
      _TaskApoioMensagensDialogState();
}

class _TaskApoioMensagensDialogState extends State<TaskApoioMensagensDialog> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _fmt = DateFormat('dd/MM HH:mm');
  late final NotificacoesGatewayService _gateway;

  bool _carregando = true;
  bool _enviando = false;
  String? _erro;
  List<ApoioMensagemOperacional> _mensagens = [];

  static const String _escopoTexto =
      'Conversa restrita às unidades envolvidas. Decisões formais devem ser registradas pelos botões de ação.';

  @override
  void initState() {
    super.initState();
    _gateway = widget.gateway ?? NotificacoesGatewayService();
    _carregar();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return theme.brightness == Brightness.light &&
        colors.primary != TFPrimitiveColors.axiaBlue &&
        colors.background != TFPrimitiveColors.axiaOffWhite;
  }

  void _rolarParaFinalSePossivel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      if (maxExtent > 0) {
        _scrollCtrl.jumpTo(maxExtent);
      }
    });
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      if (widget.modoDemonstracao) {
        _mensagens = [
          ApoioMensagemOperacional(
            id: 'demo-msg-1',
            solicitacaoId: widget.solicitacaoId,
            autorUsuarioId: 'demo-sol',
            autorNome: 'Coordenação Manutenção (Demo)',
            mensagem:
                '[DEMONSTRAÇÃO] Favor confirmar se o caminhão Munck possui lança de 12m para acesso na SE.',
            createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
          ),
        ];
      } else {
        _mensagens =
            await _gateway.listarMensagensSolicitacao(widget.solicitacaoId);
      }
    } catch (e) {
      _erro = e.toString();
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _enviar() async {
    final texto = _msgCtrl.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    try {
      if (widget.modoDemonstracao) {
        setState(() {
          _mensagens = [
            ..._mensagens,
            ApoioMensagemOperacional(
              id: 'demo-msg-${DateTime.now().microsecondsSinceEpoch}',
              solicitacaoId: widget.solicitacaoId,
              autorUsuarioId: widget.usuarioAtualId,
              autorNome: widget.usuarioAtualNome,
              mensagem: texto,
              createdAt: DateTime.now(),
            ),
          ];
          _msgCtrl.clear();
        });
        _rolarParaFinalSePossivel();
      } else {
        final nova = await _gateway.enviarMensagemSolicitacao(
          widget.solicitacaoId,
          texto,
        );
        if (!mounted) return;
        setState(() {
          _mensagens = [..._mensagens, nova];
          _msgCtrl.clear();
        });
        _rolarParaFinalSePossivel();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar mensagem: $e')),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    if (_isClaroTheme(context)) {
      return _buildClaroDialog(context, colors, typo);
    }
    return _buildLegacyDialog(context, colors, typo);
  }

  Widget _buildLegacyDialog(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.chat_bubble_outline, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Esclarecimentos: ${widget.tituloSolicitacao}',
                      style: typo.cardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                _escopoTexto,
                style: typo.labelSmall.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Expanded(
                child: _carregando
                    ? const Center(child: CircularProgressIndicator())
                    : _erro != null
                        ? Center(
                            child: Text(
                              _erro!,
                              style: typo.bodySmall.copyWith(color: colors.danger),
                            ),
                          )
                        : _mensagens.isEmpty
                            ? Center(
                                child: Text(
                                  'Nenhuma mensagem registrada ainda.',
                                  style: typo.bodySmall.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                itemCount: _mensagens.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final m = _mensagens[idx];
                                  final ehMinha =
                                      m.autorUsuarioId == widget.usuarioAtualId;
                                  return Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: ehMinha
                                          ? colors.primary.withValues(alpha: 0.08)
                                          : colors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: colors.borderSubtle),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              m.autorNome,
                                              style: typo.labelSmall.copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: colors.textPrimary,
                                              ),
                                            ),
                                            Text(
                                              _fmt.format(m.createdAt.toLocal()),
                                              style: typo.labelSmall.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          m.mensagem,
                                          style: typo.bodySmall.copyWith(
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Escreva um esclarecimento operacional...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _enviar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _enviando ? null : _enviar,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClaroDialog(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final mediaQuery = MediaQuery.of(context);
    final mqSize = mediaQuery.size;
    final viewInsets = mediaQuery.viewInsets;
    final textScale = mediaQuery.textScaler.scale(1.0);
    final availableHeight =
        (mqSize.height - viewInsets.bottom).clamp(0.0, mqSize.height);
    final isNarrow = mqSize.width < 420;
    final hasKeyboard = viewInsets.bottom > 0;
    final isCompactHeight = availableHeight < 480;
    final moveScopeToBody =
        hasKeyboard || availableHeight < 560 || (isNarrow && textScale >= 1.8);

    final horizontalInset = isNarrow ? 10.0 : 24.0;
    final verticalInset = isCompactHeight ? 8.0 : (isNarrow ? 12.0 : 24.0);
    final rawMaxWidth = mqSize.width - (horizontalInset * 2);
    final maxDialogWidth = isNarrow
        ? (rawMaxWidth > 0 ? rawMaxWidth.clamp(1.0, 580.0) : 580.0)
        : 580.0;
    final rawMaxHeight = availableHeight - (verticalInset * 2);
    final maxDialogHeight =
        rawMaxHeight > 0 ? rawMaxHeight.clamp(1.0, 620.0) : 620.0;

    return Dialog(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: horizontalInset,
        vertical: verticalInset,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.borderDefault),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxDialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Column(
          key: const ValueKey('apoio_mensagens_claro_dialog'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildClaroHeader(
              context: context,
              typo: typo,
              isNarrow: isNarrow,
              isCompactHeight: isCompactHeight,
            ),
            if (!moveScopeToBody) ...[
              _buildClaroScopeNotice(
                colors: colors,
                typo: typo,
                isNarrow: isNarrow,
                inScrollableBody: false,
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            ],
            Expanded(
              child: ColoredBox(
                color: colors.background,
                child: _buildClaroBody(
                  colors: colors,
                  typo: typo,
                  isNarrow: isNarrow,
                  textScale: textScale,
                  moveScopeToBody: moveScopeToBody,
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),
            _buildClaroComposer(
              colors: colors,
              typo: typo,
              isNarrow: isNarrow,
              isCompactHeight: isCompactHeight,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClaroHeader({
    required BuildContext context,
    required TFTypography typo,
    required bool isNarrow,
    required bool isCompactHeight,
  }) {
    return Container(
      key: const ValueKey('apoio_mensagens_claro_header'),
      color: TFPrimitiveColors.navy800,
      padding: EdgeInsets.fromLTRB(
        isNarrow ? 12 : 16,
        isCompactHeight ? 8 : 12,
        isNarrow ? 6 : 10,
        isCompactHeight ? 8 : 12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 16,
                      color: TFPrimitiveColors.navy100,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Esclarecimentos',
                        style: typo.labelSmall.copyWith(
                          color: TFPrimitiveColors.navy100,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isCompactHeight ? 2 : 4),
                Text(
                  widget.tituloSolicitacao,
                  style: typo.sectionTitle.copyWith(
                    color: Colors.white,
                    fontSize: isNarrow ? 15 : 16,
                    height: 1.25,
                  ),
                  maxLines: isCompactHeight ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Fechar',
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(40, 40),
              padding: const EdgeInsets.all(8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroScopeNotice({
    required TFSemanticColors colors,
    required TFTypography typo,
    required bool isNarrow,
    required bool inScrollableBody,
  }) {
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.lock_outline,
            size: 15,
            color: TFPrimitiveColors.navy800,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _escopoTexto,
            style: typo.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.35,
            ),
          ),
        ),
      ],
    );

    if (inScrollableBody) {
      return Container(
        key: const ValueKey('apoio_mensagens_claro_scope'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: TFPrimitiveColors.slate100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: content,
      );
    }

    return Container(
      key: const ValueKey('apoio_mensagens_claro_scope'),
      color: TFPrimitiveColors.slate100,
      padding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 12 : 16,
        vertical: 8,
      ),
      child: content,
    );
  }

  Widget _buildClaroBody({
    required TFSemanticColors colors,
    required TFTypography typo,
    required bool isNarrow,
    required double textScale,
    required bool moveScopeToBody,
  }) {
    final horizontalPadding = isNarrow ? 10.0 : 16.0;

    if (_carregando) {
      if (!moveScopeToBody) {
        return Center(
          child: CircularProgressIndicator(color: colors.primary),
        );
      }
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildClaroScopeNotice(
              colors: colors,
              typo: typo,
              isNarrow: isNarrow,
              inScrollableBody: true,
            ),
            const SizedBox(height: 24),
            Center(
              child: CircularProgressIndicator(color: colors.primary),
            ),
          ],
        ),
      );
    }

    if (_erro != null) {
      final errorCard = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: TFPrimitiveColors.red50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.danger.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.error_outline,
                size: 18,
                color: TFPrimitiveColors.red700,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _erro!,
                style: typo.bodySmall.copyWith(
                  color: TFPrimitiveColors.red700,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (moveScopeToBody) ...[
              _buildClaroScopeNotice(
                colors: colors,
                typo: typo,
                isNarrow: isNarrow,
                inScrollableBody: true,
              ),
              const SizedBox(height: 12),
            ],
            errorCard,
          ],
        ),
      );
    }

    if (_mensagens.isEmpty) {
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (moveScopeToBody) ...[
              _buildClaroScopeNotice(
                colors: colors,
                typo: typo,
                isNarrow: isNarrow,
                inScrollableBody: true,
              ),
              const SizedBox(height: 20),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.forum_outlined,
                    size: 28,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nenhuma mensagem registrada ainda.',
                    textAlign: TextAlign.center,
                    style: typo.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bodyWidth = constraints.maxWidth;
        final itemCount = _mensagens.length + (moveScopeToBody ? 1 : 0);

        return ListView.separated(
          controller: _scrollCtrl,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 12,
          ),
          itemCount: itemCount,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, idx) {
            if (moveScopeToBody && idx == 0) {
              return _buildClaroScopeNotice(
                colors: colors,
                typo: typo,
                isNarrow: isNarrow,
                inScrollableBody: true,
              );
            }
            final m = _mensagens[moveScopeToBody ? idx - 1 : idx];
            return _buildClaroMessageCard(
              mensagem: m,
              colors: colors,
              typo: typo,
              isNarrow: isNarrow,
              textScale: textScale,
              bodyWidth: bodyWidth,
              horizontalPadding: horizontalPadding,
            );
          },
        );
      },
    );
  }

  Widget _buildClaroMessageCard({
    required ApoioMensagemOperacional mensagem,
    required TFSemanticColors colors,
    required TFTypography typo,
    required bool isNarrow,
    required double textScale,
    required double bodyWidth,
    required double horizontalPadding,
  }) {
    final ehMinha = mensagem.autorUsuarioId == widget.usuarioAtualId;
    final timestamp = _fmt.format(mensagem.createdAt.toLocal());
    final indent = isNarrow ? 8.0 : 24.0;
    final cardInnerWidth =
        bodyWidth - (horizontalPadding * 2) - indent - 24.0;
    final stackAuthorMeta =
        cardInnerWidth < 360 || (textScale >= 1.5 && cardInnerWidth < 540);

    final bgColor = ehMinha ? TFPrimitiveColors.navy50 : colors.surface;
    final borderColor =
        ehMinha ? TFPrimitiveColors.blue200 : colors.borderDefault;
    final accentColor =
        ehMinha ? TFPrimitiveColors.navy800 : TFPrimitiveColors.slate400;
    final authorColor =
        ehMinha ? TFPrimitiveColors.navy800 : colors.textPrimary;

    return Padding(
      padding: EdgeInsets.only(
        left: ehMinha ? indent : 0,
        right: ehMinha ? 0 : indent,
      ),
      child: Container(
        key: ValueKey('apoio_mensagens_claro_msg_${mensagem.id}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: accentColor, width: 3),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (stackAuthorMeta) ...[
                Text(
                  mensagem.autorNome,
                  style: typo.labelMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: authorColor,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (ehMinha) _buildClaroOwnBadge(typo),
                    Text(
                      timestamp,
                      style: typo.labelSmall.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            mensagem.autorNome,
                            style: typo.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                              color: authorColor,
                              height: 1.25,
                            ),
                          ),
                          if (ehMinha) _buildClaroOwnBadge(typo),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        timestamp,
                        style: typo.labelSmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              Text(
                mensagem.mensagem,
                style: typo.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClaroOwnBadge(TFTypography typo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.blue100,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: TFPrimitiveColors.blue200),
      ),
      child: Text(
        'Você',
        style: typo.micro.copyWith(
          color: TFPrimitiveColors.navy800,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildClaroComposer({
    required TFSemanticColors colors,
    required TFTypography typo,
    required bool isNarrow,
    required bool isCompactHeight,
  }) {
    return Container(
      key: const ValueKey('apoio_mensagens_claro_composer'),
      color: colors.surface,
      padding: EdgeInsets.fromLTRB(
        isNarrow ? 10 : 16,
        8,
        isNarrow ? 10 : 16,
        isCompactHeight ? 8 : 12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: TextField(
              controller: _msgCtrl,
              readOnly: _enviando,
              maxLines: 1,
              textInputAction: TextInputAction.send,
              style: typo.bodyLarge.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Escreva um esclarecimento operacional...',
                hintStyle: typo.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
                filled: true,
                fillColor: colors.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: colors.borderDefault),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: colors.borderDefault),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: colors.borderFocus, width: 2),
                ),
              ),
              onSubmitted: (_) => _enviar(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Enviar mensagem',
            onPressed: _enviando ? null : _enviar,
            style: IconButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              disabledBackgroundColor: colors.disabled,
              disabledForegroundColor: colors.textSecondary,
              minimumSize: const Size(44, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: _enviando
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.textSecondary,
                    ),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
