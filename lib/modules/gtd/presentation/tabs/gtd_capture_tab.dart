import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../data/models/gtd_models.dart';
import '../../domain/gtd_session.dart';
import '../../domain/usecases/gtd_inbox_usecase.dart';
import '../widgets/gtd_card.dart';
import '../widgets/gtd_empty_state.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
bool _isClaroGtdCaptureTheme(BuildContext context) {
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

/// Aba Capturar: campo único grande + lista de itens recentes.
class GtdCaptureTab extends StatefulWidget {
  const GtdCaptureTab({
    super.key,
    this.tabController,
    this.inboxUseCase,
    this.currentUserIdOverride,
  });

  /// Se informado, a lista é recarregada ao exibir esta aba (índice 1).
  final TabController? tabController;

  @visibleForTesting
  final GtdInboxUseCase? inboxUseCase;

  @visibleForTesting
  final String? currentUserIdOverride;

  @override
  State<GtdCaptureTab> createState() => _GtdCaptureTabState();
}

class _GtdCaptureTabState extends State<GtdCaptureTab> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final GtdInboxUseCase _inboxUseCase =
      widget.inboxUseCase ?? GtdInboxUseCase();
  List<GtdInboxItem> _items = [];
  String _searchQuery = '';
  bool _loading = false;

  static const int _captureTabIndex = 1;

  String? get _currentUserId =>
      widget.currentUserIdOverride ?? GtdSession.currentUserId;

  @override
  void initState() {
    super.initState();
    widget.tabController?.addListener(_onTabChanged);
    _load();
  }

  @override
  void dispose() {
    widget.tabController?.removeListener(_onTabChanged);
    _controller.dispose();
    _focusNode.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (widget.tabController?.index == _captureTabIndex) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final list = await _inboxUseCase.getInboxItems();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e, st) {
      debugPrint('GTD Capturar _load: $e\n$st');
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar lista: ${e.toString()}'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    try {
      await _inboxUseCase.capture(text);
      _controller.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Salvo na caixa de entrada.')),
        );
      }
    } catch (e, st) {
      debugPrint('GTD Capturar erro: $e\n$st');
      if (mounted) {
        final isAuth = e is StateError && e.message.contains('autenticado');
        final message = isAuth
            ? 'Faça login para usar o GTD.'
            : 'Erro: ${e.toString()}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              message,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
            ),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(label: 'OK', onPressed: () {}),
          ),
        );
      }
    }
  }

  List<GtdInboxItem> get _filteredItems {
    if (_searchQuery.trim().isEmpty) return _items;
    final q = _searchQuery.trim().toLowerCase();
    return _items.where((i) => i.content.toLowerCase().contains(q)).toList();
  }

  Future<void> _concludeItem(GtdInboxItem item) async {
    if (item.processedAt != null) return;
    await _inboxUseCase.markProcessed(item);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Captura concluída.')));
    }
  }

  Future<void> _editItem(GtdInboxItem item) async {
    final isClaro = _isClaroGtdCaptureTheme(context);
    final ctrl = TextEditingController(text: item.content);
    final newContent = await showDialog<String>(
      context: context,
      builder: (ctx) {
        if (!isClaro) {
          return AlertDialog(
            title: const Text('Editar captura'),
            content: TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Conteúdo',
                border: OutlineInputBorder(),
              ),
              maxLines: 4,
              autofocus: true,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('Salvar'),
              ),
            ],
          );
        }

        final ext =
            Theme.of(ctx).extension<TaskFlowThemeExtension>() ??
            TaskFlowThemeExtension.light();
        final colors = ext.colors;
        final typography = ext.typography;
        final radius = ext.radius;
        return AlertDialog(
          backgroundColor: colors.surface,
          scrollable: true,
          title: Text(
            'Editar captura',
            style: typography.sectionTitle.copyWith(color: colors.textPrimary),
          ),
          content: TextField(
            controller: ctrl,
            style: typography.bodyLarge.copyWith(color: colors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Conteúdo',
              labelStyle: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
              filled: true,
              fillColor: colors.surface,
              border: OutlineInputBorder(
                borderRadius: radius.borderSm,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: radius.borderSm,
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius.borderSm,
                borderSide: BorderSide(color: colors.borderFocus, width: 2),
              ),
            ),
            minLines: 2,
            maxLines: 4,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                textStyle: typography.labelLarge,
              ),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.primaryForeground,
                textStyle: typography.labelLarge,
                shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
              ),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    if (newContent != null && newContent.isNotEmpty && mounted) {
      await _inboxUseCase.updateItem(item, newContent);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Captura atualizada.')));
      }
    }
  }

  Future<void> _deleteItem(GtdInboxItem item) async {
    final isClaro = _isClaroGtdCaptureTheme(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        if (!isClaro) {
          return AlertDialog(
            title: const Text('Excluir captura?'),
            content: const Text(
              'Esta captura será removida. Não é possível desfazer.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          );
        }

        final ext =
            Theme.of(ctx).extension<TaskFlowThemeExtension>() ??
            TaskFlowThemeExtension.light();
        final colors = ext.colors;
        final typography = ext.typography;
        final radius = ext.radius;
        return AlertDialog(
          backgroundColor: colors.surface,
          scrollable: true,
          title: Text(
            'Excluir captura?',
            style: typography.sectionTitle.copyWith(color: colors.textPrimary),
          ),
          content: Text(
            'Esta captura será removida. Não é possível desfazer.',
            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                textStyle: typography.labelLarge,
              ),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.danger,
                foregroundColor: colors.dangerForeground,
                textStyle: typography.labelLarge,
                shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (ok == true && mounted) {
      await _inboxUseCase.deleteItem(item);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Captura excluída.')));
      }
    }
  }

  Future<void> _onItemAction(GtdInboxItem item, String value) async {
    if (value == 'conclude') {
      await _concludeItem(item);
      return;
    }
    if (value == 'edit') {
      await _editItem(item);
      return;
    }
    if (value == 'delete') {
      await _deleteItem(item);
    }
  }

  List<PopupMenuEntry<String>> _buildItemMenuEntries(
    GtdInboxItem item, {
    required bool isClaro,
    TFSemanticColors? colors,
    TFTypography? typography,
  }) {
    if (!isClaro) {
      return [
        if (item.processedAt == null)
          const PopupMenuItem(
            value: 'conclude',
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, size: 20),
                SizedBox(width: 12),
                Text('Concluir'),
              ],
            ),
          ),
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, size: 20),
              SizedBox(width: 12),
              Text('Editar'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 20),
              SizedBox(width: 12),
              Text('Excluir'),
            ],
          ),
        ),
      ];
    }

    final resolvedColors = colors ?? TFSemanticColors.light();
    final resolvedTypography = typography ?? TFTypography.regular();
    final itemStyle = resolvedTypography.bodyMedium.copyWith(
      color: resolvedColors.textPrimary,
    );

    return [
      if (item.processedAt == null)
        PopupMenuItem(
          value: 'conclude',
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 20,
                color: TFPrimitiveColors.green700,
              ),
              const SizedBox(width: 12),
              Flexible(child: Text('Concluir', style: itemStyle)),
            ],
          ),
        ),
      PopupMenuItem(
        value: 'edit',
        child: Row(
          children: [
            Icon(Icons.edit, size: 20, color: resolvedColors.textSecondary),
            const SizedBox(width: 12),
            Flexible(child: Text('Editar', style: itemStyle)),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: Row(
          children: [
            Icon(Icons.delete_outline, size: 20, color: resolvedColors.danger),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Excluir',
                style: itemStyle.copyWith(color: TFPrimitiveColors.red700),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isClaroGtdCaptureTheme(context);
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.enter &&
            !HardwareKeyboard.instance.isShiftPressed) {
          _save();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: isClaro
          ? _buildClaroContent(context)
          : _buildLegacyContent(context),
    );
  }

  Widget _buildLegacyContent(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_currentUserId == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Sessão não encontrada. Faça login novamente para salvar no GTD.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          GtdCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'O que está na sua cabeça?',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  textInputAction: TextInputAction.newline,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  label: const Text('Salvar'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter para salvar',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Pesquisar nas capturas...',
              prefixIcon: Icon(Icons.search, size: 20),
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? const GtdEmptyState(
                        icon: Icons.inbox,
                        title: 'Nada capturado ainda',
                        subtitle: 'Digite acima e salve para começar.',
                      )
                    : _filteredItems.isEmpty
                        ? GtdEmptyState(
                            icon: Icons.search_off,
                            title: 'Nenhum resultado',
                            subtitle: _searchQuery.trim().isEmpty
                                ? null
                                : 'Nada encontrado para "$_searchQuery".',
                          )
                        : ListView.separated(
                            itemCount: _filteredItems.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final item = _filteredItems[i];
                              return GtdCard(
                                padding: const EdgeInsets.all(12),
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    item.processedAt != null
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    color: item.processedAt != null
                                        ? Colors.green
                                        : null,
                                  ),
                                  title: Text(item.content),
                                  subtitle: item.processedAt != null
                                      ? Text(
                                          'Concluído',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        )
                                      : null,
                                  trailing: PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert),
                                    onSelected: (value) =>
                                        _onItemAction(item, value),
                                    itemBuilder: (context) =>
                                        _buildItemMenuEntries(
                                          item,
                                          isClaro: false,
                                        ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroContent(BuildContext context) {
    final ext =
        Theme.of(context).extension<TaskFlowThemeExtension>() ??
        TaskFlowThemeExtension.light();
    final colors = ext.colors;
    final typography = ext.typography;
    final spacing = ext.spacing;
    final radius = ext.radius;

    final mediaQuery = MediaQuery.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0);
    final keyboardOpen = mediaQuery.viewInsets.bottom > 0;
    final isLargeText = textScale >= 1.5;

    return ColoredBox(
      key: const ValueKey('gtd_capture_claro_surface'),
      color: colors.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : mediaQuery.size.width;
          final isCompactWidth = availableWidth < 420;
          final isWideFooter = availableWidth >= 600;
          final isTightCompact =
              isCompactWidth && (isLargeText || keyboardOpen);

          const double maxDesktopWidth = 880.0;
          final double horizontalPadding = availableWidth > maxDesktopWidth
              ? (availableWidth - maxDesktopWidth) / 2
              : (isCompactWidth ? spacing.md : spacing.lg);
          final double topPadding = isTightCompact
              ? spacing.sm
              : (availableWidth >= 1024 ? spacing.xl : spacing.lg);
          final double bottomPadding = keyboardOpen ? spacing.md : spacing.xl;

          final int captureMinLines = isTightCompact
              ? 1
              : (isCompactWidth ? 2 : 3);
          final int captureMaxLines = isTightCompact ? 3 : 4;

          final saveButton = FilledButton.icon(
            key: const ValueKey('gtd_capture_claro_save_button'),
            onPressed: _save,
            icon: const Icon(Icons.add_circle_outline, size: 20),
            label: const Text('Salvar'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              textStyle: typography.labelLarge,
              minimumSize: const Size(48, 44),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.lg,
                vertical: isTightCompact ? spacing.sm : spacing.md,
              ),
              shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
            ),
          );

          final enterHint = Text(
            'Enter para salvar',
            style: typography.bodySmall.copyWith(color: colors.textSecondary),
          );

          return CustomScrollView(
            key: const ValueKey('gtd_capture_claro_scroll'),
            controller: _scrollController,
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  topPadding,
                  horizontalPadding,
                  spacing.md,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_currentUserId == null)
                        Padding(
                          padding: EdgeInsets.only(bottom: spacing.md),
                          child: Container(
                            key: const ValueKey(
                              'gtd_capture_claro_session_banner',
                            ),
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.dangerBackground,
                              borderRadius: radius.borderMd,
                              border: Border.all(
                                color: colors.danger.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'Sessão não encontrada. Faça login novamente para salvar no GTD.',
                              style: typography.bodyMedium.copyWith(
                                color: TFPrimitiveColors.red700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      Container(
                        key: const ValueKey('gtd_capture_claro_card'),
                        padding: EdgeInsets.symmetric(
                          horizontal: isTightCompact ? spacing.md : spacing.lg,
                          vertical: isTightCompact ? spacing.sm : spacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: radius.borderMd,
                          border: Border.all(color: colors.borderDefault),
                          boxShadow: [
                            BoxShadow(
                              color: colors.textPrimary.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              key: const ValueKey('gtd_capture_claro_input'),
                              controller: _controller,
                              focusNode: _focusNode,
                              minLines: captureMinLines,
                              maxLines: captureMaxLines,
                              style: typography.bodyLarge.copyWith(
                                color: colors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'O que está na sua cabeça?',
                                hintStyle: typography.bodyLarge.copyWith(
                                  color: colors.textSecondary,
                                ),
                                filled: true,
                                fillColor: colors.background,
                                isDense: isTightCompact,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: isTightCompact
                                      ? spacing.sm
                                      : spacing.md,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: radius.borderSm,
                                  borderSide: BorderSide(
                                    color: colors.borderSubtle,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: radius.borderSm,
                                  borderSide: BorderSide(
                                    color: colors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: radius.borderSm,
                                  borderSide: BorderSide(
                                    color: colors.borderFocus,
                                    width: 2,
                                  ),
                                ),
                              ),
                              textInputAction: TextInputAction.newline,
                            ),
                            SizedBox(
                              height: isTightCompact ? spacing.sm : spacing.md,
                            ),
                            if (isWideFooter)
                              Row(
                                children: [
                                  Expanded(child: enterHint),
                                  SizedBox(width: spacing.md),
                                  saveButton,
                                ],
                              )
                            else
                              saveButton,
                          ],
                        ),
                      ),
                      if (!isWideFooter) ...[
                        SizedBox(height: spacing.xs + spacing.xxs),
                        enterHint,
                      ],
                      SizedBox(
                        height: isTightCompact ? spacing.md : spacing.lg,
                      ),
                      TextField(
                        key: const ValueKey('gtd_capture_claro_search'),
                        controller: _searchController,
                        style: typography.bodyMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Pesquisar nas capturas...',
                          hintStyle: typography.bodyMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                          filled: true,
                          fillColor: colors.surface,
                          border: OutlineInputBorder(
                            borderRadius: radius.borderSm,
                            borderSide: BorderSide(color: colors.borderDefault),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: radius.borderSm,
                            borderSide: BorderSide(color: colors.borderDefault),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: radius.borderSm,
                            borderSide: BorderSide(
                              color: colors.borderFocus,
                              width: 2,
                            ),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: spacing.md,
                            vertical: isTightCompact ? spacing.sm : spacing.md,
                          ),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ],
                  ),
                ),
              ),
              if (_loading)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    spacing.lg,
                    horizontalPadding,
                    bottomPadding,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: CircularProgressIndicator(color: colors.primary),
                    ),
                  ),
                )
              else if (_items.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    spacing.xs,
                    horizontalPadding,
                    bottomPadding,
                  ),
                  sliver: const SliverToBoxAdapter(
                    child: GtdEmptyState(
                      icon: Icons.inbox,
                      title: 'Nada capturado ainda',
                      subtitle: 'Digite acima e salve para começar.',
                    ),
                  ),
                )
              else if (_filteredItems.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    spacing.xs,
                    horizontalPadding,
                    bottomPadding,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: GtdEmptyState(
                      icon: Icons.search_off,
                      title: 'Nenhum resultado',
                      subtitle: _searchQuery.trim().isEmpty
                          ? null
                          : 'Nada encontrado para "$_searchQuery".',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    0,
                    horizontalPadding,
                    bottomPadding,
                  ),
                  sliver: SliverList.separated(
                    itemCount: _filteredItems.length,
                    separatorBuilder: (context, index) =>
                        SizedBox(height: spacing.sm),
                    itemBuilder: (context, i) {
                      final item = _filteredItems[i];
                      return _buildClaroInboxItemCard(
                        context,
                        item: item,
                        colors: colors,
                        typography: typography,
                        spacing: spacing,
                        radius: radius,
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildClaroInboxItemCard(
    BuildContext context, {
    required GtdInboxItem item,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
  }) {
    final isProcessed = item.processedAt != null;
    return Material(
      key: ValueKey('gtd_capture_claro_item_${item.id}'),
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderMd,
        side: BorderSide(color: colors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _editItem(item),
        borderRadius: radius.borderMd,
        hoverColor: colors.hover,
        focusColor: colors.focus,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            spacing.md,
            spacing.md,
            spacing.xs,
            spacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  isProcessed
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: isProcessed
                      ? TFPrimitiveColors.green700
                      : colors.textSecondary,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.content,
                      style: typography.bodyLarge.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    if (isProcessed) ...[
                      SizedBox(height: spacing.xs),
                      Text(
                        'Concluído',
                        style: typography.bodySmall.copyWith(
                          color: TFPrimitiveColors.green700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: colors.textSecondary),
                color: colors.surfaceElevated,
                onSelected: (value) => _onItemAction(item, value),
                itemBuilder: (context) => _buildItemMenuEntries(
                  item,
                  isClaro: true,
                  colors: colors,
                  typography: typography,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
