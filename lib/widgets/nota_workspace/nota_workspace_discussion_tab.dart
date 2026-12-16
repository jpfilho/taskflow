import 'package:flutter/material.dart';
import '../../design_system/foundations/tf_breakpoints.dart';
import '../../design_system/foundations/tf_colors.dart';
import '../../design_system/foundations/tf_radius.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../models/nota_sap_analise.dart';
import '../../services/auth_service_simples.dart';
import '../../services/nota_sap_analise_service.dart';
import '../../services/theme_service.dart';
import '../../services/usuario_service.dart';

class NotaWorkspaceDiscussionTab extends StatefulWidget {
  final String notaSapId;
  final NotaSapAnaliseService service;
  final Usuario? usuario;

  const NotaWorkspaceDiscussionTab({
    super.key,
    required this.notaSapId,
    required this.service,
    this.usuario,
  });

  @override
  State<NotaWorkspaceDiscussionTab> createState() =>
      _NotaWorkspaceDiscussionTabState();
}

class _NotaWorkspaceDiscussionTabState
    extends State<NotaWorkspaceDiscussionTab> {
  final TextEditingController _mensagemController = TextEditingController();
  final FocusNode _mensagemFocusNode = FocusNode(
    debugLabel: 'NotaDiscussionComposerFocus',
  );
  final GlobalKey _inputContainerKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  List<NotaSapComentario> _comentarios = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isDeleting = false;
  int _loadSeq = 0;
  String? _erro;

  NotaSapComentario? _replyingTo;
  NotaSapComentario? _editingComentario;

  @override
  void initState() {
    super.initState();
    _carregarComentariosEIniciarRealtime();
  }

  @override
  void didUpdateWidget(covariant NotaWorkspaceDiscussionTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notaSapId != widget.notaSapId ||
        oldWidget.service != widget.service) {
      oldWidget.service.cancelarAssinaturaComentarios(oldWidget.notaSapId);
      _editingComentario = null;
      _replyingTo = null;
      _mensagemController.clear();
      _carregarComentariosEIniciarRealtime();
    }
  }

  Future<void> _carregarComentariosEIniciarRealtime() async {
    if (!mounted) return;
    final seq = ++_loadSeq;
    final notaSapIdAlvo = widget.notaSapId;
    setState(() {
      _isLoading = true;
      _erro = null;
    });

    try {
      final list = await widget.service.listarComentarios(notaSapIdAlvo);
      if (!mounted ||
          seq != _loadSeq ||
          widget.notaSapId != notaSapIdAlvo) {
        return;
      }

      setState(() {
        _comentarios = list;
        _isLoading = false;
      });
      _scrollToBottom();

      widget.service.assinarComentarios(
        notaSapId: notaSapIdAlvo,
        onNovoComentario: (novo) {
          if (!mounted ||
              seq != _loadSeq ||
              widget.notaSapId != notaSapIdAlvo) {
            return;
          }
          final existe = _comentarios.any((c) => c.id == novo.id);
          if (!existe) {
            setState(() {
              _comentarios.add(novo);
            });
            _scrollToBottom();
          }
        },
        onAtualizacao: (atualizado) {
          if (!mounted ||
              seq != _loadSeq ||
              widget.notaSapId != notaSapIdAlvo) {
            return;
          }
          setState(() {
            final idx = _comentarios.indexWhere((c) => c.id == atualizado.id);
            if (idx != -1) {
              if (atualizado.isDeleted) {
                _comentarios.removeAt(idx);
              } else {
                _comentarios[idx] = atualizado;
              }
            }
          });
        },
        onExclusao: (idExcluido) {
          if (!mounted ||
              seq != _loadSeq ||
              widget.notaSapId != notaSapIdAlvo) {
            return;
          }
          setState(() {
            _comentarios.removeWhere((c) => c.id == idExcluido);
          });
        },
      );
    } catch (e) {
      debugPrint('[NotaWorkspaceDiscussionTab] Erro ao carregar comentários: $e');
      if (!mounted ||
          seq != _loadSeq ||
          widget.notaSapId != notaSapIdAlvo) {
        return;
      }
      setState(() {
        _erro =
            'Não foi possível carregar a discussão técnica. Tente novamente.';
        _isLoading = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _loadSeq++;
    widget.service.cancelarAssinaturaComentarios(widget.notaSapId);
    _mensagemController.dispose();
    _mensagemFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _enviarMensagem() async {
    if (_isSending) return;
    final texto = _mensagemController.text.trim();
    if (texto.isEmpty) return;

    final colors = context.tfColors;
    var userId = widget.usuario?.id ?? 'usuario_local';
    var userName =
        widget.usuario?.nome ?? widget.usuario?.email ?? 'Usuário';
    if (widget.usuario == null) {
      try {
        final auth = AuthServiceSimples();
        final user = auth.currentUser;
        userId = user?.id ?? 'usuario_local';
        userName = auth.getUserName() ?? user?.email ?? 'Usuário';
      } catch (e) {
        debugPrint(
          '[NotaWorkspaceDiscussionTab] Erro ao resolver usuário atual: $e',
        );
      }
    }

    final editando = _editingComentario;
    final respondendo = _replyingTo;
    setState(() => _isSending = true);

    try {
      if (editando != null && editando.id != null) {
        final editado = await widget.service.editarComentario(
          editando.id!,
          texto,
        );
        if (!mounted) return;
        setState(() {
          final idx = _comentarios.indexWhere((c) => c.id == editando.id);
          if (idx != -1) {
            _comentarios[idx] = editado;
          }
          _editingComentario = null;
          _mensagemController.clear();
        });
      } else {
        final novo = await widget.service.adicionarComentario(
          notaSapId: widget.notaSapId,
          mensagem: texto,
          usuarioId: userId,
          usuarioNome: userName,
          replyToId: respondendo?.id,
        );
        if (!mounted) return;

        setState(() {
          final existe = _comentarios.any((c) => c.id == novo.id);
          if (!existe) {
            _comentarios.add(novo);
          }
          _replyingTo = null;
          _mensagemController.clear();
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('[NotaWorkspaceDiscussionTab] Erro ao enviar mensagem: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível enviar a mensagem. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _confirmarExclusao(NotaSapComentario comentario) async {
    if (_isDeleting || comentario.id == null) return;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Text(
            'Excluir Comentário',
            style: typography.sectionTitle.copyWith(color: dlgColors.textPrimary),
          ),
          content: Text(
            'Deseja realmente remover esta mensagem da discussão técnica?',
            style: typography.bodyMedium.copyWith(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancelar',
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgColors.danger,
                foregroundColor: dlgColors.dangerForeground,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmou != true) return;
    setState(() => _isDeleting = true);
    try {
      await widget.service.excluirComentario(
        comentario.id!,
        notaSapId: widget.notaSapId,
      );
      if (!mounted) return;
      setState(() {
        _comentarios.removeWhere((c) => c.id == comentario.id);
      });
    } catch (e) {
      debugPrint('[NotaWorkspaceDiscussionTab] Erro ao excluir comentário: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível excluir o comentário. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _iniciarEdicao(NotaSapComentario c) {
    if (_isSending) return;
    setState(() {
      _editingComentario = c;
      _replyingTo = null;
      _mensagemController.text = c.mensagem;
    });
  }

  void _cancelarEdicaoOuReply() {
    if (_isSending) return;
    setState(() {
      _editingComentario = null;
      _replyingTo = null;
      _mensagemController.clear();
    });
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    var currentUserId = widget.usuario?.id;
    if (currentUserId == null) {
      try {
        currentUserId = AuthServiceSimples().currentUser?.id;
      } catch (_) {}
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isClaroEstreito =
            ThemeService.getCurrentTheme() == AppTheme.light &&
                constraints.maxWidth < TFBreakpoints.xs;
        final maxHeight = constraints.maxHeight;
        final isClaroCompactoVertical =
            isClaroEstreito && maxHeight.isFinite && maxHeight < 460.0;
        final temBarraAuxiliar =
            _replyingTo != null || _editingComentario != null;
        final alturaMinimaSplit = temBarraAuxiliar ? 210.0 : 150.0;
        final usarFluxoUnicoRolavel = isClaroEstreito &&
            maxHeight.isFinite &&
            maxHeight < alturaMinimaSplit;

        final bannerInformativo = _buildBannerInformativo(
          colors: colors,
          typography: typography,
          spacing: spacing,
          isCompacto: isClaroCompactoVertical,
        );
        final barraAuxiliar = temBarraAuxiliar
            ? _buildBarraReplyOuEdicao(
                colors: colors,
                typography: typography,
                spacing: spacing,
                isClaroEstreito: isClaroEstreito,
              )
            : null;
        final campoInput = _buildCampoInput(
          colors: colors,
          typography: typography,
          spacing: spacing,
          isCompacto: isClaroCompactoVertical,
        );

        if (usarFluxoUnicoRolavel) {
          return SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                bannerInformativo,
                _buildCorpoMensagensFluxoUnico(
                  context,
                  currentUserId: currentUserId,
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  isClaroEstreito: isClaroEstreito,
                ),
                if (barraAuxiliar != null) barraAuxiliar,
                campoInput,
              ],
            ),
          );
        }

        return Column(
          children: [
            if (!isClaroCompactoVertical) bannerInformativo,
            Expanded(
              child: _buildAreaMensagensRolavel(
                context,
                currentUserId: currentUserId,
                colors: colors,
                typography: typography,
                spacing: spacing,
                isClaroEstreito: isClaroEstreito,
                isCompacto: isClaroCompactoVertical,
                bannerNoScroll:
                    isClaroCompactoVertical ? bannerInformativo : null,
              ),
            ),
            if (barraAuxiliar != null) barraAuxiliar,
            campoInput,
          ],
        );
      },
    );
  }

  Widget _buildBannerInformativo({
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    bool isCompacto = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompacto ? spacing.sm : spacing.md,
        vertical: isCompacto ? spacing.xs : spacing.sm,
      ),
      color: colors.surfaceSecondary,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.forum_outlined, color: colors.primary, size: 18),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              'Discussão técnica em tempo real dedicada a esta Nota SAP. Comentários registrados aqui ficam preservados no histórico técnico.',
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoErro({
    required dynamic spacing,
    bool isCompacto = false,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.all(isCompacto ? spacing.md : spacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _erro!,
            style: TextStyle(
              color: isDark ? colors.danger : TFPrimitiveColors.red700,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: spacing.md),
          OutlinedButton(
            onPressed: _carregarComentariosEIniciarRealtime,
            child: const Text('Tentar Novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoVazio({
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    bool isClaroEstreito = false,
  }) {
    return Padding(
      padding: isClaroEstreito
          ? EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.md,
            )
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: isClaroEstreito ? 36 : 48,
            color: colors.textSecondary.withAlpha(100),
          ),
          SizedBox(height: isClaroEstreito ? spacing.sm : spacing.md),
          Text(
            'Nenhum comentário registrado ainda',
            textAlign: TextAlign.center,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: spacing.xs),
          Text(
            'Utilize o campo abaixo para compartilhar orientações técnicas, alertas de segurança ou dúvidas com a equipe.',
            style: typography.caption.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildCorpoMensagensFluxoUnico(
    BuildContext context, {
    required String? currentUserId,
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    required bool isClaroEstreito,
  }) {
    if (_isLoading) {
      return Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_erro != null) {
      return Center(
        child: _buildEstadoErro(spacing: spacing, isCompacto: true),
      );
    }
    if (_comentarios.isEmpty) {
      return Center(
        child: _buildEstadoVazio(
          colors: colors,
          typography: typography,
          spacing: spacing,
          isClaroEstreito: true,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.all(spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: _comentarios.map((c) {
          final isMe = currentUserId != null && c.usuarioId == currentUserId;
          NotaSapComentario? replyMsg;
          if (c.replyToId != null) {
            replyMsg = _comentarios.cast<NotaSapComentario?>().firstWhere(
                  (item) => item?.id == c.replyToId,
                  orElse: () => null,
                );
          }
          return _buildMessageItem(
            context,
            c: c,
            isMe: isMe,
            replyMsg: replyMsg,
            colors: colors,
            typography: typography,
            spacing: spacing,
            isClaroEstreito: isClaroEstreito,
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAreaMensagensRolavel(
    BuildContext context, {
    required String? currentUserId,
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    required bool isClaroEstreito,
    required bool isCompacto,
    Widget? bannerNoScroll,
  }) {
    if (_isLoading) {
      if (isClaroEstreito) {
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bannerNoScroll != null) bannerNoScroll,
              Padding(
                padding: EdgeInsets.all(spacing.lg),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    if (_erro != null) {
      if (isClaroEstreito) {
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bannerNoScroll != null) bannerNoScroll,
              Center(
                child: _buildEstadoErro(
                  spacing: spacing,
                  isCompacto: isCompacto,
                ),
              ),
            ],
          ),
        );
      }
      return Center(
        child: _buildEstadoErro(spacing: spacing),
      );
    }

    if (_comentarios.isEmpty) {
      if (isClaroEstreito) {
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bannerNoScroll != null) bannerNoScroll,
              Center(
                child: _buildEstadoVazio(
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  isClaroEstreito: true,
                ),
              ),
            ],
          ),
        );
      }
      return Center(
        child: _buildEstadoVazio(
          colors: colors,
          typography: typography,
          spacing: spacing,
        ),
      );
    }

    if (bannerNoScroll != null) {
      return ListView.builder(
        controller: _scrollController,
        padding: EdgeInsets.only(bottom: spacing.xs),
        itemCount: _comentarios.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: EdgeInsets.only(bottom: spacing.sm),
              child: bannerNoScroll,
            );
          }

          final c = _comentarios[index - 1];
          final isMe = currentUserId != null && c.usuarioId == currentUserId;

          NotaSapComentario? replyMsg;
          if (c.replyToId != null) {
            replyMsg = _comentarios.cast<NotaSapComentario?>().firstWhere(
                  (item) => item?.id == c.replyToId,
                  orElse: () => null,
                );
          }

          return Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing.sm),
            child: _buildMessageItem(
              context,
              c: c,
              isMe: isMe,
              replyMsg: replyMsg,
              colors: colors,
              typography: typography,
              spacing: spacing,
              isClaroEstreito: isClaroEstreito,
            ),
          );
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.all(spacing.md),
      itemCount: _comentarios.length,
      itemBuilder: (context, index) {
        final c = _comentarios[index];
        final isMe = currentUserId != null && c.usuarioId == currentUserId;

        NotaSapComentario? replyMsg;
        if (c.replyToId != null) {
          replyMsg = _comentarios.cast<NotaSapComentario?>().firstWhere(
                (item) => item?.id == c.replyToId,
                orElse: () => null,
              );
        }

        return _buildMessageItem(
          context,
          c: c,
          isMe: isMe,
          replyMsg: replyMsg,
          colors: colors,
          typography: typography,
          spacing: spacing,
          isClaroEstreito: isClaroEstreito,
        );
      },
    );
  }

  Widget _buildBarraReplyOuEdicao({
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    required bool isClaroEstreito,
  }) {
    return Container(
      padding: isClaroEstreito
          ? EdgeInsets.fromLTRB(
              spacing.md,
              spacing.xs,
              spacing.xs,
              spacing.xs,
            )
          : EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.xs,
            ),
      color: colors.surfaceSecondary,
      child: Row(
        children: [
          Icon(
            _editingComentario != null
                ? Icons.edit_outlined
                : Icons.reply_outlined,
            size: 16,
            color: colors.primary,
          ),
          SizedBox(width: spacing.xs),
          Expanded(
            child: isClaroEstreito && _editingComentario == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Respondendo a ${_replyingTo?.usuarioNome ?? 'Usuário'}',
                        style: typography.caption.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '"${_replyingTo?.mensagem ?? ''}"',
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  )
                : Text(
                    _editingComentario != null
                        ? 'Editando comentário'
                        : 'Respondendo a ${_replyingTo?.usuarioNome ?? 'Usuário'}: "${_replyingTo?.mensagem ?? ''}"',
                    style: typography.caption.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            constraints: isClaroEstreito
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            onPressed: _isSending ? null : _cancelarEdicaoOuReply,
            tooltip: 'Cancelar',
          ),
        ],
      ),
    );
  }

  Widget _buildCampoInput({
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    bool isCompacto = false,
  }) {
    return Container(
      key: _inputContainerKey,
      padding: isCompacto
          ? EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs)
          : EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _mensagemController,
              focusNode: _mensagemFocusNode,
              maxLines: isCompacto ? 2 : 3,
              minLines: 1,
              style: typography.bodyMedium.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                isDense: isCompacto,
                hintText: _editingComentario != null
                    ? 'Atualize seu comentário...'
                    : 'Escreva um comentário técnico...',
                hintStyle: TextStyle(color: colors.textSecondary),
                filled: true,
                fillColor: colors.surfaceSecondary,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: isCompacto ? spacing.sm : spacing.md,
                  vertical: isCompacto ? spacing.xs : spacing.sm,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  borderSide: BorderSide(color: colors.borderSubtle),
                ),
              ),
              onSubmitted: (_) => _enviarMensagem(),
            ),
          ),
          SizedBox(width: spacing.sm),
          IconButton(
            constraints: isCompacto
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            style: IconButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
            ),
            icon: _isSending
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primaryForeground,
                    ),
                  )
                : Icon(
                    _editingComentario != null ? Icons.check : Icons.send,
                    size: 18,
                  ),
            tooltip: _editingComentario != null ? 'Salvar Edição' : 'Enviar',
            onPressed: _isSending ? null : _enviarMensagem,
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(
    BuildContext context, {
    required NotaSapComentario c,
    required bool isMe,
    required NotaSapComentario? replyMsg,
    required dynamic colors,
    required dynamic typography,
    required dynamic spacing,
    bool isClaroEstreito = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isClaroEstreito)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: colors.primary.withAlpha(30),
                    child: Text(
                      (c.usuarioNome != null && c.usuarioNome!.isNotEmpty)
                          ? c.usuarioNome![0].toUpperCase()
                          : 'U',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.usuarioNome ?? 'Usuário',
                        softWrap: true,
                        style: typography.labelMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      SizedBox(height: spacing.xxs),
                      Wrap(
                        spacing: spacing.xs,
                        runSpacing: spacing.xxs,
                        children: [
                          Text(
                            _formatDate(c.createdAt),
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                              fontSize: 10.0,
                            ),
                          ),
                          if (c.updatedAt != null &&
                              c.updatedAt != c.createdAt)
                            Text(
                              '(editado)',
                              style: typography.caption.copyWith(
                                color: colors.textSecondary,
                                fontSize: 10.0,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                      if (isMe)
                        Wrap(
                          spacing: spacing.xs,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.reply, size: 16),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              tooltip: 'Responder',
                              onPressed: () {
                                setState(() {
                                  _replyingTo = c;
                                  _editingComentario = null;
                                });
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              tooltip: 'Editar',
                              onPressed: () => _iniciarEdicao(c),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 16),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              color: colors.danger,
                              tooltip: 'Excluir',
                              onPressed: _isDeleting
                                  ? null
                                  : () => _confirmarExclusao(c),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (!isMe) ...[
                  SizedBox(width: spacing.xs),
                  IconButton(
                    icon: const Icon(Icons.reply, size: 16),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    tooltip: 'Responder',
                    onPressed: () {
                      setState(() {
                        _replyingTo = c;
                        _editingComentario = null;
                      });
                    },
                  ),
                ],
              ],
            )
          else
            Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: colors.primary.withAlpha(30),
                child: Text(
                  (c.usuarioNome != null && c.usuarioNome!.isNotEmpty)
                      ? c.usuarioNome![0].toUpperCase()
                      : 'U',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colors.primary,
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.usuarioNome ?? 'Usuário',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typography.labelMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Flexible(
                      child: Text(
                        _formatDate(c.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                          fontSize: 10.0,
                        ),
                      ),
                    ),
                    if (c.updatedAt != null && c.updatedAt != c.createdAt) ...[
                      SizedBox(width: spacing.xs),
                      Text(
                        '(editado)',
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                          fontSize: 10.0,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: spacing.xs),
              IconButton(
                icon: const Icon(Icons.reply, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Responder',
                onPressed: () {
                  setState(() {
                    _replyingTo = c;
                    _editingComentario = null;
                  });
                },
              ),
              if (isMe) ...[
                SizedBox(width: spacing.sm),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Editar',
                  onPressed: () => _iniciarEdicao(c),
                ),
                SizedBox(width: spacing.sm),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 16),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  color: colors.danger,
                  tooltip: 'Excluir',
                  onPressed: _isDeleting ? null : () => _confirmarExclusao(c),
                ),
              ],
            ],
          ),
          SizedBox(height: spacing.xs * 0.5),

          if (replyMsg != null)
            Container(
              margin: EdgeInsets.only(left: 28, bottom: spacing.xs),
              padding: EdgeInsets.all(spacing.xs),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border(left: BorderSide(color: colors.primary, width: 3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    replyMsg.usuarioNome ?? 'Usuário',
                    style: typography.caption.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.0,
                      color: colors.primary,
                    ),
                  ),
                  Text(
                    replyMsg.mensagem,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontSize: 11.0,
                    ),
                  ),
                ],
              ),
            ),

          Container(
            margin: const EdgeInsets.only(left: 28),
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: isMe
                  ? colors.primary.withAlpha(15)
                  : colors.surface,
              borderRadius: BorderRadius.circular(TFRadius.r8),
              border: Border.all(
                color: isMe
                    ? colors.primary.withAlpha(50)
                    : colors.borderSubtle,
              ),
            ),
            child: SelectableText(
              c.mensagem,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
