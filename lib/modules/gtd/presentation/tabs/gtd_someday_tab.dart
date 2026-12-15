import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/usuario_service.dart';
import '../../data/models/gtd_models.dart';
import '../../domain/usecases/gtd_actions_usecase.dart';
import '../../domain/usecases/gtd_inbox_usecase.dart';
import '../widgets/gtd_card.dart';
import '../widgets/gtd_empty_state.dart';
import '../widgets/gtd_origin_capture_tile.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
@visibleForTesting
bool isClaroGtdSomedayTheme(BuildContext context) {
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

/// Aba Algum dia: lista ações "algum dia/talvez" com busca e opção de colocar no calendário.
class GtdSomedayTab extends StatefulWidget {
  const GtdSomedayTab({
    super.key,
    this.forceLegacyLayout = false,
    this.listarUsuariosOverride,
    this.getSomedayActionsOverride,
    this.moveToNextOverride,
    this.updateActionOverride,
    this.deleteActionOverride,
    this.getInboxItemOverride,
  });

  @visibleForTesting
  final bool forceLegacyLayout;

  @visibleForTesting
  final Future<List<Usuario>> Function({bool apenasAtivos})?
  listarUsuariosOverride;

  @visibleForTesting
  final Future<List<GtdAction>> Function({String? search})?
  getSomedayActionsOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action, {DateTime? dueAt})?
  moveToNextOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? updateActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? deleteActionOverride;

  @visibleForTesting
  final Future<GtdInboxItem?> Function(String id)? getInboxItemOverride;

  @override
  State<GtdSomedayTab> createState() => _GtdSomedayTabState();
}

class _GtdSomedayTabState extends State<GtdSomedayTab> {
  GtdActionsUseCase? _actionsUseCaseInstance;
  GtdInboxUseCase? _inboxUseCaseInstance;
  UsuarioService? _usuarioServiceInstance;

  GtdActionsUseCase get _actionsUseCase =>
      _actionsUseCaseInstance ??= GtdActionsUseCase();
  GtdInboxUseCase get _inboxUseCase =>
      _inboxUseCaseInstance ??= GtdInboxUseCase();
  UsuarioService get _usuarioService =>
      _usuarioServiceInstance ??= UsuarioService();

  final _searchController = TextEditingController();
  List<GtdAction> _actions = [];
  final Map<String, String> _userNames = {};
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Usuario>> _listarUsuarios() {
    if (widget.listarUsuariosOverride != null) {
      return widget.listarUsuariosOverride!(apenasAtivos: true);
    }
    return _usuarioService.listarUsuarios(apenasAtivos: true);
  }

  Future<List<GtdAction>> _getSomedayActions() {
    final search = _searchController.text.trim().isEmpty
        ? null
        : _searchController.text.trim();
    if (widget.getSomedayActionsOverride != null) {
      return widget.getSomedayActionsOverride!(search: search);
    }
    return _actionsUseCase.getSomedayActions(search: search);
  }

  Future<void> _moveToNext(GtdAction a, {DateTime? dueAt}) {
    if (widget.moveToNextOverride != null) {
      return widget.moveToNextOverride!(a, dueAt: dueAt);
    }
    return _actionsUseCase.moveToNext(a, dueAt: dueAt);
  }

  Future<void> _updateAction(GtdAction a) {
    if (widget.updateActionOverride != null) {
      return widget.updateActionOverride!(a);
    }
    return _actionsUseCase.updateAction(a);
  }

  Future<void> _deleteAction(GtdAction a) {
    if (widget.deleteActionOverride != null) {
      return widget.deleteActionOverride!(a);
    }
    return _actionsUseCase.deleteAction(a);
  }

  Future<GtdInboxItem?> _getInboxItem(String id) {
    if (widget.getInboxItemOverride != null) {
      return widget.getInboxItemOverride!(id);
    }
    return _inboxUseCase.getInboxItem(id);
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final usuarios = await _listarUsuarios();
      final names = <String, String>{};
      for (final u in usuarios) {
        if (u.id != null && u.id!.isNotEmpty) {
          names[u.id!] = u.nome?.trim().isNotEmpty == true ? u.nome! : u.email;
        }
      }
      final list = await _getSomedayActions();
      if (!mounted) return;
      setState(() {
        _userNames.clear();
        _userNames.addAll(names);
        _actions = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pickDateAndMoveToNext(GtdAction a) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: a.dueAt?.toLocal() ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(a.dueAt?.toLocal() ?? now),
    );
    if (!mounted) return;
    final dueAt = time != null
        ? DateTime(date.year, date.month, date.day, time.hour, time.minute)
              .toUtc()
        : DateTime(date.year, date.month, date.day).toUtc();
    await _moveToNext(a, dueAt: dueAt);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Movido para Agora com data: ${dueAt.toLocal().toString().substring(0, 16)}',
          ),
        ),
      );
    }
  }

  Future<void> _handleMoveToNext(GtdAction a) async {
    await _moveToNext(a);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Movido para Agora.')));
    }
  }

  Future<void> _handlePopupAction(GtdAction a, String value) async {
    if (value == 'edit') {
      final ctrl = TextEditingController(text: a.title);
      String? selectedPriority = a.priority;
      GtdInboxItem? captureItem;
      if (a.sourceInboxId != null) {
        captureItem = await _getInboxItem(a.sourceInboxId!);
      }
      if (!mounted) return;
      final result = await showDialog<({String title, String? priority})>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Editar ação'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (captureItem != null) ...[
                      Text(
                        'Captura que gerou esta ação:',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            ctx,
                          ).colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SelectableText(
                          captureItem.content,
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Título',
                        border: OutlineInputBorder(),
                      ),
                      autofocus: true,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedPriority,
                      decoration: const InputDecoration(
                        labelText: 'Prioridade',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('—')),
                        DropdownMenuItem(value: 'high', child: Text('Alta')),
                        DropdownMenuItem(value: 'med', child: Text('Média')),
                        DropdownMenuItem(value: 'low', child: Text('Baixa')),
                      ],
                      onChanged: (v) {
                        setDialogState(() => selectedPriority = v);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, (
                    title: ctrl.text.trim(),
                    priority: selectedPriority,
                  )),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        ),
      );
      if (result != null && result.title.isNotEmpty && mounted) {
        await _updateAction(
          a.copyWith(
            title: result.title,
            priority: result.priority,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        _load();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Ação atualizada.')));
        }
      }
    } else if (value == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Excluir ação?'),
          content: const Text(
            'Esta ação será removida. Não é possível desfazer.',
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
        ),
      );
      if (ok == true && mounted) {
        await _deleteAction(a);
        _load();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Ação excluída.')));
        }
      }
    }
  }

  List<PopupMenuEntry<String>> _buildPopupItems(BuildContext context) {
    return const [
      PopupMenuItem(
        value: 'edit',
        child: Row(
          children: [
            Icon(Icons.edit, size: 20),
            SizedBox(width: 12),
            Text('Editar'),
          ],
        ),
      ),
      PopupMenuItem(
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

  String _actionMetaSummary(GtdAction a) {
    return [
      if (a.dueAt != null)
        'Data: ${a.dueAt!.toLocal().toString().substring(0, 16)}',
      if (a.priority != null) 'Prioridade: ${gtdPriorityLabel(a.priority!)}',
      if (a.energy != null) 'Energia: ${a.energy}',
      if (a.notes != null && a.notes!.isNotEmpty) a.notes!,
    ].join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final useClaro =
        !widget.forceLegacyLayout && isClaroGtdSomedayTheme(context);
    if (!useClaro) {
      return _buildLegacy(context);
    }
    return _buildClaro(context);
  }

  Widget _buildLegacyErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            const Text(
              'Erro ao carregar Algum dia',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacy(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Buscar em Algum dia',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => _load(),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? _buildLegacyErrorState(context)
              : _actions.isEmpty
              ? const GtdEmptyState(
                  icon: Icons.schedule,
                  title: 'Nenhum item em Algum dia',
                  subtitle:
                      'Mova ações da aba Agora para "Algum dia" ou use a busca acima.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _actions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final a = _actions[i];
                    return GtdCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(a.title),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_actionMetaSummary(a)),
                                if (a.sourceInboxId != null)
                                  GtdOriginCaptureTile(
                                    sourceInboxId: a.sourceInboxId!,
                                    inboxUseCase: _inboxUseCase,
                                  ),
                                if (a.delegatedToUserId != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Delegado: ${_userNames[a.delegatedToUserId] ?? a.delegatedToUserId}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontStyle: FontStyle.italic,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                                if (a.waitingFor != null &&
                                    a.waitingFor!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Aguardando: ${a.waitingFor}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => _pickDateAndMoveToNext(a),
                                icon: const Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                ),
                                label: const Text('Colocar no calendário'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () => _handleMoveToNext(a),
                                icon: const Icon(
                                  Icons.play_circle_outline,
                                  size: 18,
                                ),
                                label: const Text('Voltar para Agora'),
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, size: 20),
                                onSelected: (value) =>
                                    _handlePopupAction(a, value),
                                itemBuilder: _buildPopupItems,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildClaroErrorPanel({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required double horizontalPadding,
  }) {
    return Padding(
      padding: EdgeInsets.all(horizontalPadding),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            key: const ValueKey('gtd_someday_claro_error_panel'),
            width: double.infinity,
            padding: EdgeInsets.all(spacing.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(radius.lg),
              border: Border.all(color: colors.danger.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Container(
                    padding: EdgeInsets.all(spacing.md),
                    decoration: BoxDecoration(
                      color: colors.dangerBackground,
                      borderRadius: BorderRadius.circular(radius.sm),
                    ),
                    child: Icon(
                      Icons.error_outline,
                      size: 28,
                      color: colors.danger,
                    ),
                  ),
                ),
                SizedBox(height: spacing.md),
                Text(
                  'Não foi possível carregar Algum dia',
                  textAlign: TextAlign.center,
                  style: typography.sectionTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: spacing.md),
                FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Tentar novamente'),
                  style: FilledButton.styleFrom(
                    backgroundColor: TFPrimitiveColors.navy800,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaro(BuildContext context) {
    final ext =
        Theme.of(context).extension<TaskFlowThemeExtension>() ??
        TaskFlowThemeExtension.light();
    final colors = ext.colors;
    final typography = ext.typography;
    final spacing = ext.spacing;
    final radius = ext.radius;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= 1.5;

    return ColoredBox(
      key: const ValueKey('gtd_someday_claro_surface'),
      color: colors.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final availableHeight = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height;
          final isCompactWidth = availableWidth < 480;
          final horizontalPadding = isCompactWidth ? spacing.md : spacing.lg;
          final hasSearch = _searchController.text.trim().isNotEmpty;

          final searchPanel = Container(
            key: const ValueKey('gtd_someday_claro_search_panel'),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(bottom: BorderSide(color: colors.borderSubtle)),
            ),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              isCompactWidth ? spacing.md : spacing.lg,
              horizontalPadding,
              spacing.md,
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar em Algum dia',
                prefixIcon: Icon(Icons.search, color: colors.textSecondary),
                suffixIcon: hasSearch
                    ? IconButton(
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                        tooltip: 'Limpar busca',
                        onPressed: () {
                          _searchController.clear();
                          _load();
                        },
                      )
                    : null,
                filled: true,
                fillColor: colors.background,
                isDense: true,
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
                  borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
                ),
              ),
              onChanged: (_) => _load(),
            ),
          );

          final minEmptyHeight =
              (!isCompactWidth && !isLargeText && constraints.hasBoundedHeight)
              ? math.max(0.0, availableHeight - 120.0)
              : 0.0;

          return CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: searchPanel),
              if (_loading)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: spacing.xxl,
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: TFPrimitiveColors.navy800,
                      ),
                    ),
                  ),
                )
              else if (_errorMessage != null)
                SliverToBoxAdapter(
                  child: _buildClaroErrorPanel(
                    colors: colors,
                    typography: typography,
                    spacing: spacing,
                    radius: radius,
                    horizontalPadding: horizontalPadding,
                  ),
                )
              else if (_actions.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      isCompactWidth ? spacing.md : spacing.lg,
                      horizontalPadding,
                      spacing.lg,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minEmptyHeight),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Container(
                            key: const ValueKey(
                              'gtd_someday_claro_empty_panel',
                            ),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(radius.lg),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const GtdEmptyState(
                                  icon: Icons.schedule,
                                  title: 'Nenhum item em Algum dia',
                                  subtitle:
                                      'Mova ações da aba Agora para "Algum dia" ou use a busca acima.',
                                ),
                                if (hasSearch)
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPadding,
                                      0,
                                      horizontalPadding,
                                      isCompactWidth
                                          ? spacing.lg
                                          : spacing.xxl,
                                    ),
                                    child: OutlinedButton.icon(
                                      key: const ValueKey(
                                        'gtd_someday_claro_clear_search',
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        _load();
                                      },
                                      icon: const Icon(Icons.close, size: 18),
                                      label: const Text('Limpar busca'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            TFPrimitiveColors.navy800,
                                        side: const BorderSide(
                                          color: TFPrimitiveColors.navy800,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    spacing.md,
                    horizontalPadding,
                    spacing.lg,
                  ),
                  sliver: SliverList.separated(
                    itemCount: _actions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = _actions[i];
                      final meta = _actionMetaSummary(a);
                      return GtdCard(
                        key: ValueKey('gtd_someday_claro_card_${a.id}'),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              a.title,
                              style: typography.bodyLarge.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (meta.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                meta,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                            if (a.sourceInboxId != null)
                              GtdOriginCaptureTile(
                                sourceInboxId: a.sourceInboxId!,
                                inboxUseCase: _inboxUseCase,
                              ),
                            if (a.delegatedToUserId != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Delegado: ${_userNames[a.delegatedToUserId] ?? a.delegatedToUserId}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      fontStyle: FontStyle.italic,
                                      color: colors.textSecondary,
                                    ),
                              ),
                            ],
                            if (a.waitingFor != null &&
                                a.waitingFor!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Aguardando: ${a.waitingFor}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.textSecondary),
                              ),
                            ],
                            Divider(height: 16, color: colors.borderSubtle),
                            Wrap(
                              key: ValueKey(
                                'gtd_someday_claro_actions_${a.id}',
                              ),
                              spacing: spacing.sm,
                              runSpacing: spacing.sm,
                              alignment: isCompactWidth
                                  ? WrapAlignment.start
                                  : WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: () => _pickDateAndMoveToNext(a),
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    size: 18,
                                  ),
                                  label: const Text('Colocar no calendário'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: TFPrimitiveColors.navy50,
                                    foregroundColor: TFPrimitiveColors.navy800,
                                    side: const BorderSide(
                                      color: TFPrimitiveColors.navy100,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompactWidth ? 12 : 14,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _handleMoveToNext(a),
                                  icon: const Icon(
                                    Icons.play_circle_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Voltar para Agora'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: TFPrimitiveColors.navy800,
                                    side: BorderSide(
                                      color: colors.borderDefault,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompactWidth ? 12 : 14,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_vert,
                                    size: 20,
                                    color: colors.textSecondary,
                                  ),
                                  tooltip: 'Mais ações',
                                  onSelected: (value) =>
                                      _handlePopupAction(a, value),
                                  itemBuilder: _buildPopupItems,
                                ),
                              ],
                            ),
                          ],
                        ),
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
}
