import 'dart:async';
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/grupo_chat.dart';
import '../models/mensagem.dart';
import '../services/chat_service.dart';
import '../services/theme_service.dart';
import '../services/unread_chat_manager.dart';

class ChatGruposList extends StatefulWidget {
  final String comunidadeId;
  final Function(String) onGrupoSelected;
  final VoidCallback onBack;
  final bool isEmbedded;
  final Widget? embeddedTitle;
  final Future<List<GrupoChat>> Function(String comunidadeId)? loadGrupos;
  final int Function(String grupoKey)? getUnreadCount;

  const ChatGruposList({
    super.key,
    required this.comunidadeId,
    required this.onGrupoSelected,
    required this.onBack,
    this.isEmbedded = false,
    this.embeddedTitle,
    this.loadGrupos,
    this.getUnreadCount,
  });

  @override
  State<ChatGruposList> createState() => _ChatGruposListState();
}

class _ChatGruposListState extends State<ChatGruposList> {
  final ChatService _chatService = ChatService();
  final UnreadChatManager _unreadChatManager = UnreadChatManager();
  StreamSubscription<Mensagem>? _mensagemEnviadaSub;
  List<GrupoChat> _grupos = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _unreadChatManager.addListener(_onUnreadManagerChanged);
    _mensagemEnviadaSub = ChatService.onMensagemEnviada.listen((msg) {
      if (mounted) {
        _atualizarUltimaMensagemLocal(msg);
      }
    });
    _loadGrupos();
  }

  @override
  void dispose() {
    _mensagemEnviadaSub?.cancel();
    _unreadChatManager.removeListener(_onUnreadManagerChanged);
    super.dispose();
  }

  void _onUnreadManagerChanged() {
    if (mounted) {
      _loadGrupos(silent: true);
    }
  }

  int _getUnreadForGroup(String grupoKey) {
    if (widget.getUnreadCount != null) {
      return widget.getUnreadCount!(grupoKey);
    }
    return _unreadChatManager.getUnreadForGroup(grupoKey);
  }

  void _atualizarUltimaMensagemLocal(Mensagem msg) {
    if (_grupos.isEmpty) return;
    final index = _grupos.indexWhere((g) => g.id == msg.grupoId);
    if (index != -1) {
      final grupo = _grupos[index];
      String? preview = msg.conteudo.trim();
      if (preview.isEmpty) {
        if (msg.tipo == 'imagem') {
          preview = '📷 Imagem';
        } else if (msg.tipo == 'audio') {
          preview = '🎵 Áudio';
        } else if (msg.tipo == 'video') {
          preview = '🎥 Vídeo';
        } else if (msg.tipo == 'documento') {
          preview = '📄 Documento';
        }
      }
      final updated = grupo.copyWith(
        ultimaMensagemAt: msg.createdAt,
        ultimaMensagemPreview: preview,
        totalMensagens: (grupo.totalMensagens ?? 0) + 1,
      );
      final novaLista = List<GrupoChat>.from(_grupos);
      novaLista.removeAt(index);
      novaLista.insert(0, updated);
      setState(() {
        _grupos = novaLista;
      });
    } else {
      _loadGrupos(silent: true);
    }
  }

  Future<void> _loadGrupos({bool silent = false}) async {
    if (!mounted) return;
    if (!silent && !_isLoading) {
      setState(() => _isLoading = true);
    }
    try {
      // Carregar grupos da comunidade (já vem com a última mensagem pré-populada e ordenados)
      final grupos = widget.loadGrupos != null
          ? await widget.loadGrupos!(widget.comunidadeId)
          : await _chatService.listarGruposPorComunidade(widget.comunidadeId);

      if (!mounted) return;
      setState(() {
        _grupos = grupos;
        _isLoading = false;
      });
    } catch (e) {
      print('Erro ao carregar grupos: $e');
      if (!mounted) return;
      if (!silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatarData(DateTime? date) {
    if (date == null) return '';

    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Ontem';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else {
      return '${date.day}/${date.month}';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ThemeService.getCurrentTheme() != AppTheme.light) {
      return _buildLegacyScaffold(context);
    }
    return _buildLightScaffold(context);
  }

  Widget _buildLightScaffold(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final headerColor =
        Theme.of(context).appBarTheme.backgroundColor ??
        TFPrimitiveColors.navy800;
    final headerButtonStyle = _headerIconButtonStyle(colors, radius, borders);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: headerColor,
        foregroundColor: colors.textInverse,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: !widget.isEmbedded,
        title: widget.isEmbedded && widget.embeddedTitle != null
            ? DefaultTextStyle.merge(
                style: typography.sectionTitle.copyWith(
                  color: colors.textInverse,
                  fontSize: 18,
                ),
                child: widget.embeddedTitle!,
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Grupos',
                  maxLines: 1,
                  softWrap: false,
                  style: typography.sectionTitle.copyWith(
                    color: colors.textInverse,
                    fontSize: 18,
                  ),
                ),
              ),
        leading: widget.isEmbedded
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Voltar',
                onPressed: widget.onBack,
                style: headerButtonStyle,
              ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: spacing.xs),
            child: IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Atualizar grupos',
              onPressed: _loadGrupos,
              style: headerButtonStyle,
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (_isLoading) {
            return Semantics(
              liveRegion: true,
              child: const Center(
                child: SingleChildScrollView(
                  child: TFLoading(
                    mode: TFLoadingMode.page,
                    message: 'Carregando grupos...',
                  ),
                ),
              ),
            );
          }

          if (_grupos.isEmpty) {
            return const TFEmptyState(
              icon: TFIcons.chat,
              title: 'Nenhum grupo encontrado',
              description:
                  'Quando houver grupos disponíveis nesta comunidade, eles aparecerão aqui.',
              fullPage: true,
            );
          }

          final isCompactWidth = constraints.maxWidth < TFBreakpoints.xs;
          final isWideDesktop = constraints.maxWidth >= TFBreakpoints.md;
          final effectiveTextScale =
              MediaQuery.textScalerOf(context).scale(14) / 14;
          final stackMetadata = isCompactWidth && effectiveTextScale >= 1.3;

          return RefreshIndicator(
            onRefresh: _loadGrupos,
            color: colors.primary,
            backgroundColor: colors.surface,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: isCompactWidth ? spacing.md : spacing.lg,
                vertical: isCompactWidth ? spacing.md : spacing.lg,
              ),
              itemCount: _grupos.length,
              separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
              itemBuilder: (context, index) {
                final grupo = _grupos[index];
                final grupoKey = grupo.id ?? grupo.tarefaId;
                final naoLidas = _getUnreadForGroup(grupoKey);
                final tile = _LightGrupoTile(
                  key: ValueKey<String>('chat_grupo_item_$grupoKey'),
                  dateKey: ValueKey<String>('chat_grupo_date_$grupoKey'),
                  totalBadgeKey: ValueKey<String>(
                    'chat_grupo_total_badge_$grupoKey',
                  ),
                  unreadBadgeKey: ValueKey<String>(
                    'chat_grupo_unread_badge_$grupoKey',
                  ),
                  grupo: grupo,
                  formattedDate: _formatarData(grupo.ultimaMensagemAt),
                  unread: naoLidas,
                  stackMetadata: stackMetadata,
                  onTap: () => widget.onGrupoSelected(grupoKey),
                );

                if (isWideDesktop) {
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: SizedBox(width: double.infinity, child: tile),
                    ),
                  );
                }
                return tile;
              },
            ),
          );
        },
      ),
    );
  }

  ButtonStyle _headerIconButtonStyle(
    TFSemanticColors colors,
    TFRadius radius,
    TFBorders borders,
  ) {
    return ButtonStyle(
      foregroundColor: WidgetStatePropertyAll<Color>(colors.textInverse),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(44, 44)),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: radius.borderSm),
      ),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused)) {
          return colors.textInverse.withValues(alpha: 0.22);
        }
        if (states.contains(WidgetState.pressed)) {
          return colors.textInverse.withValues(alpha: 0.20);
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.textInverse.withValues(alpha: 0.12);
        }
        return null;
      }),
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: colors.textInverse,
            width: borders.widthFocus,
          );
        }
        return BorderSide.none;
      }),
    );
  }

  Widget _buildLegacyScaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: widget.isEmbedded && widget.embeddedTitle != null
            ? widget.embeddedTitle
            : const Text('Grupos'),
        backgroundColor: const Color(0xFF075E54),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: !widget.isEmbedded,
        leading: widget.isEmbedded
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadGrupos,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _grupos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhum grupo encontrado',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadGrupos,
                  child: ListView.builder(
                    itemCount: _grupos.length,
                    itemBuilder: (context, index) {
                      final grupo = _grupos[index];
                      final grupoKey = grupo.id ?? grupo.tarefaId;
                      final naoLidas = _getUnreadForGroup(grupoKey);

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF075E54),
                          child: Text(
                            grupo.tarefaNome.isNotEmpty
                                ? grupo.tarefaNome[0].toUpperCase()
                                : 'G',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          grupo.tarefaNome,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          grupo.ultimaMensagemPreview ?? 'Nenhuma mensagem',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey[600],
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (grupo.ultimaMensagemAt != null)
                              Text(
                                _formatarData(grupo.ultimaMensagemAt),
                                style: TextStyle(
                                  color: naoLidas > 0
                                      ? const Color(0xFF075E54)
                                      : Colors.grey[600],
                                  fontSize: 11,
                                  fontWeight: naoLidas > 0
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (grupo.totalMensagens != null &&
                                    grupo.totalMensagens! > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    margin: EdgeInsets.only(
                                      right: naoLidas > 0 ? 4 : 0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[200],
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Colors.grey[350]!,
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.chat_bubble_outline,
                                          size: 9,
                                          color: Colors.grey[600],
                                        ),
                                        const SizedBox(width: 2.5),
                                        Text(
                                          '${grupo.totalMensagens}',
                                          style: TextStyle(
                                            color: Colors.grey[700],
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (naoLidas > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF25D366), // Verde do WhatsApp
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      naoLidas > 99
                                          ? '99+'
                                          : naoLidas.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        onTap: () => widget.onGrupoSelected(grupoKey),
                      );
                    },
                  ),
                ),
    );
  }
}

class _LightGrupoTile extends StatefulWidget {
  final Key dateKey;
  final Key totalBadgeKey;
  final Key unreadBadgeKey;
  final GrupoChat grupo;
  final String formattedDate;
  final int unread;
  final bool stackMetadata;
  final VoidCallback onTap;

  const _LightGrupoTile({
    super.key,
    required this.dateKey,
    required this.totalBadgeKey,
    required this.unreadBadgeKey,
    required this.grupo,
    required this.formattedDate,
    required this.unread,
    required this.stackMetadata,
    required this.onTap,
  });

  @override
  State<_LightGrupoTile> createState() => _LightGrupoTileState();
}

class _LightGrupoTileState extends State<_LightGrupoTile> {
  bool _isFocused = false;
  bool _isHovered = false;

  String get _initial => widget.grupo.tarefaNome.isNotEmpty
      ? widget.grupo.tarefaNome[0].toUpperCase()
      : 'G';

  String get _preview {
    final preview = widget.grupo.ultimaMensagemPreview?.trim();
    if (preview != null && preview.isNotEmpty) {
      return preview;
    }
    return 'Nenhuma mensagem';
  }

  static String _totalMessagesSemanticsLabel(int total) {
    if (total == 1) {
      return '1 mensagem no total';
    }
    return '$total mensagens no total';
  }

  static String _unreadSemanticsLabel(int unread) {
    if (unread == 1) {
      return '1 mensagem não lida';
    }
    if (unread > 99) {
      return 'Mais de 99 mensagens não lidas';
    }
    return '$unread mensagens não lidas';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;

    final borderColor = _isFocused
        ? colors.borderFocus
        : (_isHovered ? colors.borderStrong : colors.borderSubtle);
    final borderWidth = _isFocused ? borders.widthFocus : borders.widthSubtle;

    final totalMensagens = widget.grupo.totalMensagens ?? 0;
    final hasDate = widget.formattedDate.isNotEmpty;

    final Widget titleWidget = Text(
      widget.grupo.tarefaNome,
      style: typography.cardTitle.copyWith(
        color: colors.textPrimary,
      ),
    );

    final Widget previewWidget = Text(
      _preview,
      style: typography.bodyMedium.copyWith(
        color: colors.textSecondary,
      ),
    );

    final Widget? dateWidget = hasDate
        ? Text(
            widget.formattedDate,
            key: widget.dateKey,
            maxLines: 1,
            softWrap: false,
            style: typography.labelMedium.copyWith(
              color: widget.unread > 0 ? colors.primary : colors.textSecondary,
              fontWeight: widget.unread > 0 ? FontWeight.w600 : FontWeight.w500,
            ),
          )
        : null;

    final Widget? totalBadge = totalMensagens > 0
        ? Semantics(
            label: _totalMessagesSemanticsLabel(totalMensagens),
            excludeSemantics: true,
            child: Container(
              key: widget.totalBadgeKey,
              constraints: const BoxConstraints(minHeight: 24),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xxs + 1,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                borderRadius: radius.borderFull,
                border: Border.all(
                  color: colors.borderSubtle,
                  width: borders.widthSubtle,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    TFIcons.chat,
                    size: 12,
                    color: colors.textSecondary,
                  ),
                  SizedBox(width: spacing.xs),
                  Text(
                    '$totalMensagens',
                    style: typography.labelMedium.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
        : null;

    final Widget? unreadBadge = widget.unread > 0
        ? Semantics(
            label: _unreadSemanticsLabel(widget.unread),
            excludeSemantics: true,
            child: Container(
              key: widget.unreadBadgeKey,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xxs + 1,
              ),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: radius.borderFull,
              ),
              child: Text(
                widget.unread > 99 ? '99+' : widget.unread.toString(),
                textAlign: TextAlign.center,
                style: typography.labelMedium.copyWith(
                  color: colors.primaryForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        : null;

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: radius.borderMd,
            boxShadow: _isFocused
                ? [
                    BoxShadow(
                      color: colors.focus,
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius.borderMd,
              side: BorderSide(
                color: borderColor,
                width: borderWidth,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: radius.borderMd,
              hoverColor: colors.hover,
              focusColor: colors.focus,
              splashColor: colors.selected,
              highlightColor: colors.selected,
              onFocusChange: (focused) {
                if (_isFocused != focused) {
                  setState(() => _isFocused = focused);
                }
              },
              onHover: (hovered) {
                if (_isHovered != hovered) {
                  setState(() => _isHovered = hovered);
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.md,
                    vertical: spacing.md,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: TFPrimitiveColors.navy800,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _initial,
                              style: typography.sectionTitle.copyWith(
                                color: colors.textInverse,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.stackMetadata) ...[
                              titleWidget,
                              SizedBox(height: spacing.xs),
                              previewWidget,
                              if (dateWidget != null ||
                                  totalBadge != null ||
                                  unreadBadge != null) ...[
                                SizedBox(height: spacing.sm),
                                Wrap(
                                  spacing: spacing.sm,
                                  runSpacing: spacing.xs,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (dateWidget != null) dateWidget,
                                    if (totalBadge != null) totalBadge,
                                    if (unreadBadge != null) unreadBadge,
                                  ],
                                ),
                              ],
                            ] else ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: titleWidget),
                                  if (dateWidget != null) ...[
                                    SizedBox(width: spacing.sm),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: dateWidget,
                                    ),
                                  ],
                                ],
                              ),
                              SizedBox(height: spacing.xs),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(child: previewWidget),
                                  if (totalBadge != null ||
                                      unreadBadge != null) ...[
                                    SizedBox(width: spacing.sm),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (totalBadge != null) totalBadge,
                                        if (totalBadge != null &&
                                            unreadBadge != null)
                                          SizedBox(width: spacing.xs),
                                        if (unreadBadge != null) unreadBadge,
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      ExcludeSemantics(
                        child: Icon(
                          TFIcons.chevronRight,
                          size: 20,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
