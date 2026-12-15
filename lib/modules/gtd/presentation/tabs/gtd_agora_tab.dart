import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/usuario_service.dart';
import '../../data/models/gtd_models.dart';
import '../../domain/gtd_session.dart';
import '../../domain/usecases/gtd_actions_usecase.dart';
import '../../domain/usecases/gtd_inbox_usecase.dart';
import '../../domain/usecases/gtd_projects_usecase.dart';
import '../widgets/gtd_card.dart';
import '../widgets/gtd_empty_state.dart';
import '../widgets/gtd_origin_capture_tile.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
@visibleForTesting
bool isClaroGtdAgoraTheme(BuildContext context) {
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

/// Aba Agora: próximas ações com filtros e swipe actions.
class GtdAgoraTab extends StatefulWidget {
  const GtdAgoraTab({
    super.key,
    this.forceLegacyLayout = false,
    this.getContextsOverride,
    this.listarUsuariosOverride,
    this.getNextActionsOverride,
    this.completeActionOverride,
    this.moveToSomedayOverride,
    this.moveToWaitingOverride,
    this.setAlarmOverride,
    this.deferActionOverride,
    this.updateActionOverride,
    this.deleteActionOverride,
    this.getInboxItemOverride,
    this.currentUserIdOverride,
  });

  @visibleForTesting
  final bool forceLegacyLayout;

  @visibleForTesting
  final Future<List<GtdContext>> Function()? getContextsOverride;

  @visibleForTesting
  final Future<List<Usuario>> Function({bool apenasAtivos})?
  listarUsuariosOverride;

  @visibleForTesting
  final Future<List<GtdAction>> Function({
    String? contextId,
    String? energy,
    String? priority,
    bool withDueOnly,
    bool withoutDueOnly,
    String? search,
  })?
  getNextActionsOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? completeActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? moveToSomedayOverride;

  @visibleForTesting
  final Future<void> Function(
    GtdAction action,
    String waitingFor, {
    String? delegatedToUserId,
  })?
  moveToWaitingOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action, DateTime? alarmAt)?
  setAlarmOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action, DateTime dueAt)?
  deferActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? updateActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? deleteActionOverride;

  @visibleForTesting
  final Future<GtdInboxItem?> Function(String id)? getInboxItemOverride;

  @visibleForTesting
  final String? currentUserIdOverride;

  @override
  State<GtdAgoraTab> createState() => _GtdAgoraTabState();
}

class _GtdAgoraTabState extends State<GtdAgoraTab> {
  GtdActionsUseCase? _actionsUseCaseInstance;
  GtdProjectsUseCase? _projectsUseCaseInstance;
  GtdInboxUseCase? _inboxUseCaseInstance;
  UsuarioService? _usuarioServiceInstance;

  GtdActionsUseCase get _actionsUseCase =>
      _actionsUseCaseInstance ??= GtdActionsUseCase();
  GtdProjectsUseCase get _projectsUseCase =>
      _projectsUseCaseInstance ??= GtdProjectsUseCase();
  GtdInboxUseCase get _inboxUseCase =>
      _inboxUseCaseInstance ??= GtdInboxUseCase();
  UsuarioService get _usuarioService =>
      _usuarioServiceInstance ??= UsuarioService();

  final _searchController = TextEditingController();

  List<GtdAction> _actions = [];
  List<GtdContext> _contexts = [];
  List<Usuario> _usuarios = [];
  final Map<String, String> _userNames = {}; // id -> nome ou email
  String? _filterContextId;
  String? _filterEnergy;
  String? _filterPriority;
  bool _filterWithDue = false;
  bool _filterWithoutDue = false;
  String _search = '';
  bool _loading = true;
  String? _errorMessage;

  bool get _hasActiveFilters =>
      _filterContextId != null ||
      _filterEnergy != null ||
      _filterPriority != null ||
      _filterWithDue ||
      _filterWithoutDue ||
      _search.trim().isNotEmpty;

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

  Future<List<GtdContext>> _getContexts() {
    if (widget.getContextsOverride != null) {
      return widget.getContextsOverride!();
    }
    return _projectsUseCase.getContexts();
  }

  Future<List<Usuario>> _listarUsuarios() {
    if (widget.listarUsuariosOverride != null) {
      return widget.listarUsuariosOverride!(apenasAtivos: true);
    }
    return _usuarioService.listarUsuarios(apenasAtivos: true);
  }

  Future<List<GtdAction>> _getNextActions() {
    final search = _search.isEmpty ? null : _search;
    if (widget.getNextActionsOverride != null) {
      return widget.getNextActionsOverride!(
        contextId: _filterContextId,
        energy: _filterEnergy,
        priority: _filterPriority,
        withDueOnly: _filterWithDue,
        withoutDueOnly: _filterWithoutDue,
        search: search,
      );
    }
    return _actionsUseCase.getNextActions(
      contextId: _filterContextId,
      energy: _filterEnergy,
      priority: _filterPriority,
      withDueOnly: _filterWithDue,
      withoutDueOnly: _filterWithoutDue,
      search: search,
    );
  }

  Future<void> _completeAction(GtdAction a) {
    if (widget.completeActionOverride != null) {
      return widget.completeActionOverride!(a);
    }
    return _actionsUseCase.completeAction(a);
  }

  Future<void> _moveToSomeday(GtdAction a) {
    if (widget.moveToSomedayOverride != null) {
      return widget.moveToSomedayOverride!(a);
    }
    return _actionsUseCase.moveToSomeday(a);
  }

  Future<void> _moveToWaiting(
    GtdAction a,
    String waitingFor, {
    String? delegatedToUserId,
  }) {
    if (widget.moveToWaitingOverride != null) {
      return widget.moveToWaitingOverride!(
        a,
        waitingFor,
        delegatedToUserId: delegatedToUserId,
      );
    }
    return _actionsUseCase.moveToWaiting(
      a,
      waitingFor,
      delegatedToUserId: delegatedToUserId,
    );
  }

  Future<void> _setAlarm(GtdAction a, DateTime? alarmAt) {
    if (widget.setAlarmOverride != null) {
      return widget.setAlarmOverride!(a, alarmAt);
    }
    return _actionsUseCase.setAlarm(a, alarmAt);
  }

  Future<void> _deferAction(GtdAction a, DateTime dueAt) {
    if (widget.deferActionOverride != null) {
      return widget.deferActionOverride!(a, dueAt);
    }
    return _actionsUseCase.deferAction(a, dueAt);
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

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _search = '';
      _filterContextId = null;
      _filterEnergy = null;
      _filterPriority = null;
      _filterWithDue = false;
      _filterWithoutDue = false;
    });
    _load();
  }

  Future<void> _showAndamentoDialog(GtdAction a) async {
    final notesController = TextEditingController(text: a.notes ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            'Andamento: ${a.title.length > 30 ? "${a.title.substring(0, 30)}..." : a.title}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notas / feedback de andamento',
                    hintText: 'Ex: 50% feito. Bloqueado por X.',
                    alignLabelWithHint: true,
                  ),
                  maxLines: 5,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final update = await showDialog<String>(
                      context: ctx,
                      builder: (c) {
                        final ctrl = TextEditingController();
                        return AlertDialog(
                          title: const Text('Adicionar atualização'),
                          content: TextField(
                            controller: ctrl,
                            decoration: const InputDecoration(
                              hintText: 'O que aconteceu?',
                            ),
                            autofocus: true,
                            maxLines: 2,
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(c, ctrl.text.trim()),
                              child: const Text('Adicionar'),
                            ),
                          ],
                        );
                      },
                    );
                    if (update != null && update.isNotEmpty) {
                      final now = DateTime.now().toLocal();
                      final line =
                          '\n${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} - $update';
                      notesController.text =
                          (notesController.text + line).trim();
                      setDialogState(() {});
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Adicionar linha datada'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final newNotes = notesController.text.trim().isEmpty
          ? null
          : notesController.text.trim();
      await _updateAction(a.copyWith(notes: newNotes));
      _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Andamento salvo.')));
      }
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final contexts = await _getContexts();
      final usuarios = await _listarUsuarios();
      final names = <String, String>{};
      for (final u in usuarios) {
        if (u.id != null && u.id!.isNotEmpty) {
          names[u.id!] = u.nome?.trim().isNotEmpty == true ? u.nome! : u.email;
        }
      }
      final list = await _getNextActions();
      if (!mounted) return;
      setState(() {
        _contexts = contexts;
        _usuarios = usuarios;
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

  Future<void> _selectContextFilter() async {
    if (_filterContextId != null) {
      setState(() => _filterContextId = null);
    } else if (_contexts.isNotEmpty) {
      final id = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Contexto'),
          children: _contexts
              .map(
                (c) => ListTile(
                  title: Text(c.name),
                  onTap: () => Navigator.pop(ctx, c.id),
                ),
              )
              .toList(),
        ),
      );
      if (id != null && mounted) setState(() => _filterContextId = id);
    }
    _load();
  }

  Future<void> _selectEnergyFilter() async {
    if (_filterEnergy != null) {
      setState(() => _filterEnergy = null);
    } else {
      final v = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Energia'),
          children: [
            ListTile(
              title: const Text('Baixa'),
              onTap: () => Navigator.pop(ctx, 'low'),
            ),
            ListTile(
              title: const Text('Média'),
              onTap: () => Navigator.pop(ctx, 'med'),
            ),
            ListTile(
              title: const Text('Alta'),
              onTap: () => Navigator.pop(ctx, 'high'),
            ),
          ],
        ),
      );
      if (v != null && mounted) setState(() => _filterEnergy = v);
    }
    _load();
  }

  Future<void> _selectPriorityFilter() async {
    if (_filterPriority != null) {
      setState(() => _filterPriority = null);
    } else {
      final v = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Prioridade'),
          children: [
            ListTile(
              title: const Text('Alta'),
              onTap: () => Navigator.pop(ctx, 'high'),
            ),
            ListTile(
              title: const Text('Média'),
              onTap: () => Navigator.pop(ctx, 'med'),
            ),
            ListTile(
              title: const Text('Baixa'),
              onTap: () => Navigator.pop(ctx, 'low'),
            ),
          ],
        ),
      );
      if (v != null && mounted) setState(() => _filterPriority = v);
    }
    _load();
  }

  Future<void> _handleSetAlarm(GtdAction a) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: a.alarmAt?.toLocal() ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(a.alarmAt?.toLocal() ?? now),
    );
    if (!mounted) return;
    final alarmAt = time != null
        ? DateTime(date.year, date.month, date.day, time.hour, time.minute)
              .toUtc()
        : DateTime(date.year, date.month, date.day).toUtc();
    await _setAlarm(a, alarmAt);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarme: ${alarmAt.toLocal().toString().substring(0, 16)}',
          ),
        ),
      );
    }
  }

  Future<void> _handleRemoveAlarm(GtdAction a) async {
    await _setAlarm(a, null);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Alarme removido.')));
    }
  }

  Future<void> _handleCalendar(GtdAction a) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: a.dueAt?.toLocal() ?? now,
      firstDate: now,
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
    await _deferAction(a, dueAt);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data definida: ${dueAt.toLocal().toString().substring(0, 16)}',
          ),
        ),
      );
    }
  }

  Future<void> _handleComplete(GtdAction a) async {
    await _completeAction(a);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ação concluída.')));
    }
  }

  Future<void> _handleDelegate(GtdAction a) async {
    final currentUserId =
        widget.currentUserIdOverride ?? GtdSession.currentUserId;
    final delegaveis = _usuarios
        .where((u) => (u.id ?? '').isNotEmpty && u.id != currentUserId)
        .toList();
    final result = await showDialog<({String? userId, String waitingFor})>(
      context: context,
      builder: (ctx) {
        final selectedId = ValueNotifier<String?>(null);
        final c = TextEditingController(text: a.waitingFor ?? '');
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Delegar'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Delegar para usuário',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedId.value,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('—'),
                        ),
                        ...delegaveis.map(
                          (u) => DropdownMenuItem<String?>(
                            value: u.id,
                            child: Text(
                              ((u.nome ?? '').trim().isNotEmpty)
                                  ? (u.nome ?? '').trim()
                                  : u.email,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        selectedId.value = v;
                        setDialogState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: c,
                      decoration: const InputDecoration(
                        labelText: 'Aguardando (opcional)',
                        hintText: 'Ex: Resposta até sexta',
                      ),
                      maxLines: 1,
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
                  onPressed: () {
                    if (selectedId.value == null && c.text.trim().isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Selecione um usuário ou descreva o que está aguardando.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(ctx, (
                      userId: selectedId.value,
                      waitingFor: c.text.trim(),
                    ));
                  },
                  child: const Text('Delegar'),
                ),
              ],
            );
          },
        );
      },
    );
    if (result != null &&
        (result.userId != null || result.waitingFor.isNotEmpty)) {
      await _moveToWaiting(
        a,
        result.waitingFor,
        delegatedToUserId: result.userId,
      );
      _load();
      if (mounted) {
        final msg = result.userId != null
            ? 'Delegado para: ${_userNames[result.userId] ?? result.userId}'
            : 'Movido para aguardando: ${result.waitingFor}';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _handleMoveToSomeday(GtdAction a) async {
    await _moveToSomeday(a);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Movido para Algum dia.')));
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

  String _energyLabel() {
    if (_filterEnergy == null) return 'Energia';
    if (_filterEnergy == 'low') return 'Baixa';
    if (_filterEnergy == 'med') return 'Média';
    return 'Alta';
  }

  String _routineLabel(String? rule) {
    if (rule == 'daily') return 'Rotina diária';
    if (rule == 'weekly') return 'Rotina semanal';
    if (rule == 'monthly') return 'Rotina mensal';
    return 'Rotina';
  }

  String _actionMetaSummary(GtdAction a) {
    return [
      if (a.dueAt != null)
        'Data: ${a.dueAt!.toLocal().toString().substring(0, 16)}',
      if (a.priority != null) 'Prioridade: ${gtdPriorityLabel(a.priority!)}',
      if (a.energy != null) 'Energia: ${a.energy}',
      if (a.timeMin != null) '${a.timeMin} min',
    ].join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final useClaro = !widget.forceLegacyLayout && isClaroGtdAgoraTheme(context);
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
              'Erro ao carregar ações',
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Buscar ações',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) {
                  setState(() => _search = v);
                  _load();
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Contexto'),
                    selected: _filterContextId != null,
                    onSelected: (_) => _selectContextFilter(),
                  ),
                  FilterChip(
                    label: Text(_energyLabel()),
                    selected: _filterEnergy != null,
                    onSelected: (_) => _selectEnergyFilter(),
                  ),
                  FilterChip(
                    label: Text(
                      _filterPriority == null
                          ? 'Prioridade'
                          : gtdPriorityLabel(_filterPriority!),
                    ),
                    selected: _filterPriority != null,
                    onSelected: (_) => _selectPriorityFilter(),
                  ),
                  FilterChip(
                    label: const Text('Com data'),
                    selected: _filterWithDue,
                    onSelected: (v) {
                      setState(() {
                        _filterWithDue = v;
                        if (v) _filterWithoutDue = false;
                      });
                      _load();
                    },
                  ),
                  FilterChip(
                    label: const Text('Sem data'),
                    selected: _filterWithoutDue,
                    onSelected: (v) {
                      setState(() {
                        _filterWithoutDue = v;
                        if (v) _filterWithDue = false;
                      });
                      _load();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? _buildLegacyErrorState(context)
              : _actions.isEmpty
              ? const GtdEmptyState(
                  icon: Icons.play_circle_outline,
                  title: 'Nenhuma próxima ação',
                  subtitle: 'Processe o inbox ou adicione ações em Projetos.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _actions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final a = _actions[i];
                    return Dismissible(
                      key: ValueKey(a.id),
                      background: Container(
                        color: Colors.green,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 16),
                        child: const Icon(Icons.check, color: Colors.white),
                      ),
                      secondaryBackground: Container(
                        color: Colors.orange,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        child: const Icon(Icons.schedule, color: Colors.white),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          await _completeAction(a);
                          _load();
                          return true;
                        }
                        await _moveToSomeday(a);
                        _load();
                        return true;
                      },
                      child: GtdCard(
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontStyle: FontStyle.italic,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  if (a.waitingFor != null &&
                                      a.waitingFor!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Aguardando: ${a.waitingFor}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  if (a.isRoutine || a.alarmAt != null) ...[
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        if (a.isRoutine)
                                          Chip(
                                            label: Text(
                                              _routineLabel(a.recurrenceRule),
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                            padding: EdgeInsets.zero,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        if (a.alarmAt != null)
                                          Chip(
                                            avatar: const Icon(
                                              Icons.alarm,
                                              size: 16,
                                              color: Colors.orange,
                                            ),
                                            label: Text(
                                              'Alarme ${a.alarmAt!.toLocal().toString().substring(11, 16)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                            padding: EdgeInsets.zero,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _handleSetAlarm(a),
                                  icon: Icon(
                                    a.alarmAt != null
                                        ? Icons.alarm_on
                                        : Icons.alarm_add,
                                    size: 18,
                                  ),
                                  label: Text(
                                    a.alarmAt != null
                                        ? 'Alterar alarme'
                                        : 'Alarme',
                                  ),
                                ),
                                if (a.alarmAt != null) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(Icons.alarm_off, size: 20),
                                    onPressed: () => _handleRemoveAlarm(a),
                                    tooltip: 'Remover alarme',
                                  ),
                                ],
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showAndamentoDialog(a),
                                  icon: const Icon(Icons.note_add, size: 18),
                                  label: const Text('Andamento'),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _handleCalendar(a),
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    size: 18,
                                  ),
                                  label: const Text('Calendário'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonalIcon(
                                  onPressed: () => _handleComplete(a),
                                  icon: const Icon(Icons.check, size: 18),
                                  label: const Text('Concluir'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.green.shade100,
                                    foregroundColor: Colors.green.shade800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _handleDelegate(a),
                                  icon: const Icon(
                                    Icons.person_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Delegar'),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _handleMoveToSomeday(a),
                                  icon: const Icon(Icons.schedule, size: 18),
                                  label: const Text('Algum dia'),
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
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildClaroFilterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
    required TFSemanticColors colors,
    required TFTypography typography,
    required bool isCompactWidth,
    required bool isLargeText,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      backgroundColor: colors.surface,
      selectedColor: TFPrimitiveColors.navy50,
      checkmarkColor: TFPrimitiveColors.navy800,
      side: BorderSide(
        color: selected ? TFPrimitiveColors.navy800 : colors.borderDefault,
      ),
      padding: isCompactWidth
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
          : null,
      labelPadding: isCompactWidth
          ? const EdgeInsets.symmetric(horizontal: 4)
          : null,
      labelStyle: typography.labelMedium.copyWith(
        fontSize: (isCompactWidth && isLargeText) ? 12.0 : null,
        color: selected ? TFPrimitiveColors.navy800 : colors.textPrimary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      visualDensity: isCompactWidth
          ? VisualDensity.compact
          : VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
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
            key: const ValueKey('gtd_agora_claro_error_panel'),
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
                  'Não foi possível carregar as ações',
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
      key: const ValueKey('gtd_agora_claro_surface'),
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

          final filterPanel = Container(
            key: const ValueKey('gtd_agora_claro_filter_panel'),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Buscar ações',
                    prefixIcon: Icon(
                      Icons.search,
                      color: colors.textSecondary,
                    ),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.close,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            tooltip: 'Limpar busca',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _search = '');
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
                      borderSide: BorderSide(
                        color: colors.borderFocus,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: (v) {
                    setState(() => _search = v);
                    _load();
                  },
                ),
                SizedBox(height: isCompactWidth ? spacing.sm : spacing.md),
                Wrap(
                  spacing: spacing.sm,
                  runSpacing: spacing.sm,
                  children: [
                    _buildClaroFilterChip(
                      label: 'Contexto',
                      selected: _filterContextId != null,
                      onSelected: (_) => _selectContextFilter(),
                      colors: colors,
                      typography: typography,
                      isCompactWidth: isCompactWidth,
                      isLargeText: isLargeText,
                    ),
                    _buildClaroFilterChip(
                      label: _energyLabel(),
                      selected: _filterEnergy != null,
                      onSelected: (_) => _selectEnergyFilter(),
                      colors: colors,
                      typography: typography,
                      isCompactWidth: isCompactWidth,
                      isLargeText: isLargeText,
                    ),
                    _buildClaroFilterChip(
                      label: _filterPriority == null
                          ? 'Prioridade'
                          : gtdPriorityLabel(_filterPriority!),
                      selected: _filterPriority != null,
                      onSelected: (_) => _selectPriorityFilter(),
                      colors: colors,
                      typography: typography,
                      isCompactWidth: isCompactWidth,
                      isLargeText: isLargeText,
                    ),
                    _buildClaroFilterChip(
                      label: 'Com data',
                      selected: _filterWithDue,
                      onSelected: (v) {
                        setState(() {
                          _filterWithDue = v;
                          if (v) _filterWithoutDue = false;
                        });
                        _load();
                      },
                      colors: colors,
                      typography: typography,
                      isCompactWidth: isCompactWidth,
                      isLargeText: isLargeText,
                    ),
                    _buildClaroFilterChip(
                      label: 'Sem data',
                      selected: _filterWithoutDue,
                      onSelected: (v) {
                        setState(() {
                          _filterWithoutDue = v;
                          if (v) _filterWithDue = false;
                        });
                        _load();
                      },
                      colors: colors,
                      typography: typography,
                      isCompactWidth: isCompactWidth,
                      isLargeText: isLargeText,
                    ),
                  ],
                ),
              ],
            ),
          );

          final secondaryButtonStyle = OutlinedButton.styleFrom(
            foregroundColor: TFPrimitiveColors.navy800,
            side: BorderSide(color: colors.borderDefault),
            padding: EdgeInsets.symmetric(
              horizontal: isCompactWidth ? 10 : 12,
              vertical: 8,
            ),
            visualDensity: isCompactWidth
                ? VisualDensity.compact
                : VisualDensity.standard,
          );

          final completeButtonStyle = FilledButton.styleFrom(
            backgroundColor: colors.successBackground,
            foregroundColor: TFPrimitiveColors.green700,
            padding: EdgeInsets.symmetric(
              horizontal: isCompactWidth ? 10 : 12,
              vertical: 8,
            ),
            visualDensity: isCompactWidth
                ? VisualDensity.compact
                : VisualDensity.standard,
          );

          final minEmptyHeight =
              (!isCompactWidth && !isLargeText && constraints.hasBoundedHeight)
              ? math.max(0.0, availableHeight - 176.0)
              : 0.0;

          return CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: filterPanel),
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
                            key: const ValueKey('gtd_agora_claro_empty_panel'),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(radius.lg),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GtdEmptyState(
                                  icon: Icons.play_circle_outline,
                                  title: 'Nenhuma próxima ação',
                                  subtitle: _hasActiveFilters
                                      ? 'Nenhuma ação corresponde aos filtros ativos. Limpe os filtros ou ajuste a busca.'
                                      : 'Processe o inbox ou adicione ações em Projetos.',
                                ),
                                if (_hasActiveFilters)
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
                                        'gtd_agora_claro_clear_filters',
                                      ),
                                      onPressed: _clearFilters,
                                      icon: const Icon(
                                        Icons.filter_alt_off,
                                        size: 18,
                                      ),
                                      label: const Text('Limpar filtros'),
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
                      return Dismissible(
                        key: ValueKey(a.id),
                        background: Container(
                          decoration: BoxDecoration(
                            color: colors.success,
                            borderRadius: BorderRadius.circular(radius.lg),
                          ),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 16),
                          child: const Icon(Icons.check, color: Colors.white),
                        ),
                        secondaryBackground: Container(
                          decoration: BoxDecoration(
                            color: colors.warning,
                            borderRadius: BorderRadius.circular(radius.lg),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(
                            Icons.schedule,
                            color: Colors.white,
                          ),
                        ),
                        confirmDismiss: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            await _completeAction(a);
                            _load();
                            return true;
                          }
                          await _moveToSomeday(a);
                          _load();
                          return true;
                        },
                        child: GtdCard(
                          key: ValueKey('gtd_agora_claro_card_${a.id}'),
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
                              if (a.isRoutine || a.alarmAt != null) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: spacing.sm,
                                  runSpacing: spacing.xs,
                                  children: [
                                    if (a.isRoutine)
                                      Chip(
                                        backgroundColor:
                                            TFPrimitiveColors.navy50,
                                        side: const BorderSide(
                                          color: TFPrimitiveColors.navy100,
                                        ),
                                        label: Text(
                                          _routineLabel(a.recurrenceRule),
                                          style: typography.labelMedium
                                              .copyWith(
                                                color:
                                                    TFPrimitiveColors.navy800,
                                              ),
                                        ),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    if (a.alarmAt != null)
                                      Chip(
                                        backgroundColor:
                                            colors.warningBackground,
                                        side: BorderSide(
                                          color: colors.warning.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                        avatar: const Icon(
                                          Icons.alarm,
                                          size: 16,
                                          color: TFPrimitiveColors.amber700,
                                        ),
                                        label: Text(
                                          'Alarme ${a.alarmAt!.toLocal().toString().substring(11, 16)}',
                                          style: typography.labelMedium
                                              .copyWith(
                                                color:
                                                    TFPrimitiveColors.amber700,
                                              ),
                                        ),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                              ],
                              Divider(height: 16, color: colors.borderSubtle),
                              Wrap(
                                key: ValueKey(
                                  'gtd_agora_claro_actions_${a.id}',
                                ),
                                spacing: spacing.sm,
                                runSpacing: spacing.sm,
                                alignment: isCompactWidth
                                    ? WrapAlignment.start
                                    : WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _handleSetAlarm(a),
                                    icon: Icon(
                                      a.alarmAt != null
                                          ? Icons.alarm_on
                                          : Icons.alarm_add,
                                      size: 18,
                                    ),
                                    label: Text(
                                      a.alarmAt != null
                                          ? 'Alterar alarme'
                                          : 'Alarme',
                                    ),
                                    style: secondaryButtonStyle,
                                  ),
                                  if (a.alarmAt != null)
                                    IconButton(
                                      icon: Icon(
                                        Icons.alarm_off,
                                        size: 20,
                                        color: colors.textSecondary,
                                      ),
                                      onPressed: () => _handleRemoveAlarm(a),
                                      tooltip: 'Remover alarme',
                                    ),
                                  OutlinedButton.icon(
                                    onPressed: () => _showAndamentoDialog(a),
                                    icon: const Icon(Icons.note_add, size: 18),
                                    label: const Text('Andamento'),
                                    style: secondaryButtonStyle,
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _handleCalendar(a),
                                    icon: const Icon(
                                      Icons.calendar_today,
                                      size: 18,
                                    ),
                                    label: const Text('Calendário'),
                                    style: secondaryButtonStyle,
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: () => _handleComplete(a),
                                    icon: const Icon(Icons.check, size: 18),
                                    label: const Text('Concluir'),
                                    style: completeButtonStyle,
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _handleDelegate(a),
                                    icon: const Icon(
                                      Icons.person_outline,
                                      size: 18,
                                    ),
                                    label: const Text('Delegar'),
                                    style: secondaryButtonStyle,
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _handleMoveToSomeday(a),
                                    icon: const Icon(Icons.schedule, size: 18),
                                    label: const Text('Algum dia'),
                                    style: secondaryButtonStyle,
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
