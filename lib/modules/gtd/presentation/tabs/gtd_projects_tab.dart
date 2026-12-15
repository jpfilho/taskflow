import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/usuario_service.dart';
import '../../data/models/gtd_models.dart';
import '../../domain/usecases/gtd_actions_usecase.dart';
import '../../domain/usecases/gtd_inbox_usecase.dart';
import '../../domain/usecases/gtd_projects_usecase.dart';
import '../widgets/gtd_card.dart';
import '../widgets/gtd_empty_state.dart';
import '../widgets/gtd_origin_capture_tile.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
@visibleForTesting
bool isClaroGtdProjectsTheme(BuildContext context) {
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

/// Aba Projetos: lista com progresso e ao abrir — ações do projeto + Adicionar ação.
class GtdProjectsTab extends StatefulWidget {
  const GtdProjectsTab({
    super.key,
    this.forceLegacyLayout = false,
    this.getProjectsOverride,
    this.getProjectProgressOverride,
    this.listarUsuariosOverride,
    this.getActionsByProjectOverride,
    this.createProjectOverride,
    this.updateProjectOverride,
    this.createActionOverride,
    this.updateActionOverride,
    this.deleteActionOverride,
    this.getInboxItemOverride,
  });

  @visibleForTesting
  final bool forceLegacyLayout;

  @visibleForTesting
  final Future<List<GtdProject>> Function()? getProjectsOverride;

  @visibleForTesting
  final Future<Map<String, ({int done, int total})>> Function()?
  getProjectProgressOverride;

  @visibleForTesting
  final Future<List<Usuario>> Function({bool apenasAtivos})?
  listarUsuariosOverride;

  @visibleForTesting
  final Future<List<GtdAction>> Function(String projectId)?
  getActionsByProjectOverride;

  @visibleForTesting
  final Future<GtdProject> Function(String name, {String? notes})?
  createProjectOverride;

  @visibleForTesting
  final Future<void> Function(GtdProject project)? updateProjectOverride;

  @visibleForTesting
  final Future<void> Function({required String title, required String projectId})?
  createActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? updateActionOverride;

  @visibleForTesting
  final Future<void> Function(GtdAction action)? deleteActionOverride;

  @visibleForTesting
  final Future<GtdInboxItem?> Function(String id)? getInboxItemOverride;

  @override
  State<GtdProjectsTab> createState() => _GtdProjectsTabState();
}

class _GtdProjectsTabState extends State<GtdProjectsTab> {
  GtdProjectsUseCase? _projectsUseCaseInstance;
  GtdActionsUseCase? _actionsUseCaseInstance;
  GtdInboxUseCase? _inboxUseCaseInstance;
  UsuarioService? _usuarioServiceInstance;

  GtdProjectsUseCase get _projectsUseCase =>
      _projectsUseCaseInstance ??= GtdProjectsUseCase();
  GtdActionsUseCase get _actionsUseCase =>
      _actionsUseCaseInstance ??= GtdActionsUseCase();
  GtdInboxUseCase get _inboxUseCase =>
      _inboxUseCaseInstance ??= GtdInboxUseCase();
  UsuarioService get _usuarioService =>
      _usuarioServiceInstance ??= UsuarioService();

  List<GtdProject> _projects = [];
  final Map<String, String> _userNames = {};
  Map<String, ({int done, int total})> _progress = {};
  GtdProject? _selected;
  List<GtdAction> _projectActions = [];
  bool _loading = true;
  bool _loadingProjectActions = false;
  String? _errorMessage;
  String? _projectErrorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<GtdProject>> _getProjects() {
    if (widget.getProjectsOverride != null) {
      return widget.getProjectsOverride!();
    }
    return _projectsUseCase.getProjects();
  }

  Future<Map<String, ({int done, int total})>> _getProjectProgress() {
    if (widget.getProjectProgressOverride != null) {
      return widget.getProjectProgressOverride!();
    }
    return _projectsUseCase.getProjectProgress();
  }

  Future<List<Usuario>> _listarUsuarios() {
    if (widget.listarUsuariosOverride != null) {
      return widget.listarUsuariosOverride!(apenasAtivos: true);
    }
    return _usuarioService.listarUsuarios(apenasAtivos: true);
  }

  Future<List<GtdAction>> _getActionsByProject(String projectId) {
    if (widget.getActionsByProjectOverride != null) {
      return widget.getActionsByProjectOverride!(projectId);
    }
    return _actionsUseCase.getActionsByProject(projectId);
  }

  Future<GtdProject> _createProjectItem(String name, {String? notes}) {
    if (widget.createProjectOverride != null) {
      return widget.createProjectOverride!(name, notes: notes);
    }
    return _projectsUseCase.createProject(name, notes: notes);
  }

  Future<void> _updateProject(GtdProject project) {
    if (widget.updateProjectOverride != null) {
      return widget.updateProjectOverride!(project);
    }
    return _projectsUseCase.updateProject(project);
  }

  Future<void> _createAction({
    required String title,
    required String projectId,
  }) async {
    if (widget.createActionOverride != null) {
      await widget.createActionOverride!(title: title, projectId: projectId);
      return;
    }
    await _actionsUseCase.createAction(title: title, projectId: projectId);
  }

  Future<void> _updateAction(GtdAction action) {
    if (widget.updateActionOverride != null) {
      return widget.updateActionOverride!(action);
    }
    return _actionsUseCase.updateAction(action);
  }

  Future<void> _deleteAction(GtdAction action) {
    if (widget.deleteActionOverride != null) {
      return widget.deleteActionOverride!(action);
    }
    return _actionsUseCase.deleteAction(action);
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
      final list = await _getProjects();
      final progress = await _getProjectProgress();
      final usuarios = await _listarUsuarios();
      final names = <String, String>{};
      for (final u in usuarios) {
        if (u.id != null && u.id!.isNotEmpty) {
          names[u.id!] = u.nome?.trim().isNotEmpty == true ? u.nome! : u.email;
        }
      }
      if (!mounted) return;
      setState(() {
        _projects = list;
        _progress = progress;
        _userNames.clear();
        _userNames.addAll(names);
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

  Future<void> _openProject(GtdProject p) async {
    if (!mounted) return;
    setState(() {
      _selected = p;
      _loadingProjectActions = true;
      _projectErrorMessage = null;
    });
    try {
      final actions = await _getActionsByProject(p.id);
      if (!mounted) return;
      setState(() {
        _selected = p;
        _projectActions = actions;
        _loadingProjectActions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _projectErrorMessage = e.toString();
        _loadingProjectActions = false;
      });
    }
  }

  Future<void> _addAction() async {
    if (_selected == null) return;
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return AlertDialog(
          title: const Text('Nova ação'),
          content: TextField(
            controller: c,
            decoration: const InputDecoration(
              labelText: 'Título',
              hintText: 'Próxima ação do projeto',
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    );
    if (title != null && title.isNotEmpty && _selected != null) {
      await _createAction(title: title, projectId: _selected!.id);
      _openProject(_selected!);
    }
  }

  Future<void> _showProjectAndamentoDialog() async {
    if (_selected == null) return;
    final notesController = TextEditingController(text: _selected!.notes ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Andamento: ${_selected!.name}'),
        content: SingleChildScrollView(
          child: TextField(
            controller: notesController,
            decoration: const InputDecoration(
              labelText: 'Notas / feedback do projeto',
              hintText: 'Ex: Fase 1 concluída. Próximo: orçamento.',
              alignLabelWithHint: true,
            ),
            maxLines: 5,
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
    );
    if (saved == true && _selected != null) {
      final updated = GtdProject(
        id: _selected!.id,
        userId: _selected!.userId,
        name: _selected!.name,
        notes: notesController.text.trim().isEmpty
            ? null
            : notesController.text.trim(),
        createdAt: _selected!.createdAt,
        updatedAt: DateTime.now().toUtc(),
      );
      await _updateProject(updated);
      if (!mounted) return;
      setState(() => _selected = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Andamento do projeto salvo.')),
      );
    }
  }

  Future<void> _showActionAndamentoDialog(GtdAction a) async {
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
    if (saved == true && _selected != null) {
      final newNotes = notesController.text.trim().isEmpty
          ? null
          : notesController.text.trim();
      await _updateAction(a.copyWith(notes: newNotes));
      _openProject(_selected!);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Andamento salvo.')));
      }
    }
  }

  Future<void> _handleActionPopup(GtdAction a, String value) async {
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
      if (result != null &&
          result.title.isNotEmpty &&
          mounted &&
          _selected != null) {
        await _updateAction(
          a.copyWith(
            title: result.title,
            priority: result.priority,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
        _openProject(_selected!);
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
      if (ok == true && mounted && _selected != null) {
        await _deleteAction(a);
        _openProject(_selected!);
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

  String _projectActionSummary(GtdAction a) {
    return [
      a.status.value,
      if (a.priority != null) 'Prioridade: ${gtdPriorityLabel(a.priority!)}',
      if (a.notes != null && a.notes!.isNotEmpty)
        a.notes!.length > 40 ? '${a.notes!.substring(0, 40)}...' : a.notes!,
    ].join(' • ');
  }

  Future<void> _createProject() async {
    final nameController = TextEditingController();
    final notesController = TextEditingController();
    final created = await showDialog<GtdProject>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo projeto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Nome do projeto',
                  hintText: 'Ex: Reforma da cozinha',
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  hintText: 'Detalhes do projeto',
                ),
                maxLines: 3,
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
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              final p = await _createProjectItem(
                name,
                notes: notesController.text.trim().isEmpty
                    ? null
                    : notesController.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx, p);
            },
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (created != null) {
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Projeto "${created.name}" criado.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final useClaro =
        !widget.forceLegacyLayout && isClaroGtdProjectsTheme(context);
    if (!useClaro) {
      return _buildLegacy(context);
    }
    return _buildClaro(context);
  }

  Widget _buildLegacyErrorState(
    BuildContext context, {
    required String title,
    required String message,
    required VoidCallback onRetry,
  }) {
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
            Text(title, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacy(BuildContext context) {
    if (_selected != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() {
                _selected = null;
                _projectErrorMessage = null;
              }),
            ),
            title: Text(_selected!.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.note_add),
                onPressed: _showProjectAndamentoDialog,
                tooltip: 'Andamento do projeto',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _addAction,
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar ação'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _showProjectAndamentoDialog,
                  icon: const Icon(Icons.note_add, size: 18),
                  label: const Text('Andamento'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loadingProjectActions
                ? const Center(child: CircularProgressIndicator())
                : _projectErrorMessage != null
                ? _buildLegacyErrorState(
                    context,
                    title: 'Erro ao carregar ações do projeto',
                    message: _projectErrorMessage!,
                    onRetry: () => _openProject(_selected!),
                  )
                : _projectActions.isEmpty
                ? const GtdEmptyState(
                    icon: Icons.list,
                    title: 'Nenhuma ação neste projeto',
                    subtitle: 'Toque em Adicionar ação.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _projectActions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = _projectActions[i];
                      return GtdCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                a.status == GtdActionStatus.done
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: a.status == GtdActionStatus.done
                                    ? Colors.green
                                    : null,
                              ),
                              title: Text(a.title),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_projectActionSummary(a)),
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
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 16,
                                right: 16,
                                bottom: 8,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _showActionAndamentoDialog(a),
                                    icon: const Icon(Icons.note_add, size: 16),
                                    label: const Text('Andamento'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert, size: 20),
                                    onSelected: (value) =>
                                        _handleActionPopup(a, value),
                                    itemBuilder: _buildPopupItems,
                                  ),
                                ],
                              ),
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

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return _buildLegacyErrorState(
        context,
        title: 'Erro ao carregar projetos',
        message: _errorMessage!,
        onRetry: _load,
      );
    }
    if (_projects.isEmpty) {
      return Column(
        children: [
          const Expanded(
            child: GtdEmptyState(
              icon: Icons.folder_open,
              title: 'Nenhum projeto',
              subtitle: 'Toque em Novo projeto para criar um.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _createProject,
              icon: const Icon(Icons.add),
              label: const Text('Novo projeto'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      );
    }

    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          itemCount: _projects.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final p = _projects[i];
            final prog = _progress[p.id] ?? (done: 0, total: 0);
            return GtdCard(
              onTap: () => _openProject(p),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(p.name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: prog.total > 0 ? prog.done / prog.total : 0,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${prog.done} / ${prog.total} ações',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton(
            onPressed: _createProject,
            tooltip: 'Novo projeto',
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }

  Widget _buildClaroErrorPanel({
    required Key panelKey,
    required String title,
    required String message,
    required VoidCallback onRetry,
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
            key: panelKey,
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
                  title,
                  textAlign: TextAlign.center,
                  style: typography.sectionTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (message.isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: spacing.md),
                FilledButton.icon(
                  onPressed: onRetry,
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
      key: const ValueKey('gtd_projects_claro_surface'),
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

          if (_selected != null) {
            final shouldStackProjectActions =
                availableWidth < 460 || (availableWidth < 560 && isLargeText);

            final addActionButton = FilledButton.icon(
              onPressed: _addAction,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Adicionar ação'),
              style: FilledButton.styleFrom(
                backgroundColor: TFPrimitiveColors.navy800,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactWidth ? 12 : 16,
                  vertical: shouldStackProjectActions ? 12 : 10,
                ),
              ),
            );

            final projectAndamentoButton = OutlinedButton.icon(
              onPressed: _showProjectAndamentoDialog,
              icon: const Icon(Icons.note_add, size: 18),
              label: const Text('Andamento'),
              style: OutlinedButton.styleFrom(
                foregroundColor: TFPrimitiveColors.navy800,
                side: BorderSide(color: colors.borderDefault),
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactWidth ? 12 : 16,
                  vertical: shouldStackProjectActions ? 12 : 10,
                ),
              ),
            );

            final minEmptyDetailHeight =
                (!isCompactWidth &&
                    !isLargeText &&
                    constraints.hasBoundedHeight)
                ? math.max(0.0, availableHeight - 176.0)
                : 0.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  key: const ValueKey('gtd_projects_claro_detail_header'),
                  color: colors.surface,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: colors.borderSubtle),
                      ),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.xs,
                      vertical: spacing.xs,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          color: TFPrimitiveColors.navy800,
                          tooltip: 'Voltar para projetos',
                          onPressed: () => setState(() {
                            _selected = null;
                            _projectErrorMessage = null;
                          }),
                        ),
                        Expanded(
                          child: Text(
                            _selected!.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: typography.sectionTitle.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.note_add),
                          color: TFPrimitiveColors.navy800,
                          onPressed: _showProjectAndamentoDialog,
                          tooltip: 'Andamento do projeto',
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    physics: const ClampingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          key: const ValueKey(
                            'gtd_projects_claro_detail_actions',
                          ),
                          padding: EdgeInsets.all(horizontalPadding),
                          child: shouldStackProjectActions
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    addActionButton,
                                    SizedBox(height: spacing.sm),
                                    projectAndamentoButton,
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(child: addActionButton),
                                    SizedBox(width: spacing.sm),
                                    projectAndamentoButton,
                                  ],
                                ),
                        ),
                      ),
                      if (_loadingProjectActions)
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
                      else if (_projectErrorMessage != null)
                        SliverToBoxAdapter(
                          child: _buildClaroErrorPanel(
                            panelKey: const ValueKey(
                              'gtd_projects_claro_detail_error_panel',
                            ),
                            title: 'Não foi possível carregar as ações',
                            message: _projectErrorMessage!,
                            onRetry: () => _openProject(_selected!),
                            colors: colors,
                            typography: typography,
                            spacing: spacing,
                            radius: radius,
                            horizontalPadding: horizontalPadding,
                          ),
                        )
                      else if (_projectActions.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              0,
                              horizontalPadding,
                              spacing.lg,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: minEmptyDetailHeight,
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 560,
                                  ),
                                  child: Container(
                                    key: const ValueKey(
                                      'gtd_projects_claro_detail_empty_panel',
                                    ),
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: BorderRadius.circular(
                                        radius.lg,
                                      ),
                                      border: Border.all(
                                        color: colors.borderSubtle,
                                      ),
                                    ),
                                    child: const GtdEmptyState(
                                      icon: Icons.list,
                                      title: 'Nenhuma ação neste projeto',
                                      subtitle: 'Toque em Adicionar ação.',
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
                            0,
                            horizontalPadding,
                            spacing.lg,
                          ),
                          sliver: SliverList.separated(
                            itemCount: _projectActions.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final a = _projectActions[i];
                              final isDone = a.status == GtdActionStatus.done;
                              return GtdCard(
                                key: ValueKey(
                                  'gtd_projects_claro_action_card_${a.id}',
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Icon(
                                            isDone
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                            size: 20,
                                            color: isDone
                                                ? colors.success
                                                : colors.textMuted,
                                          ),
                                        ),
                                        SizedBox(width: spacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                a.title,
                                                style: typography.bodyLarge
                                                    .copyWith(
                                                      color: colors.textPrimary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                _projectActionSummary(a),
                                                style: typography.bodyMedium
                                                    .copyWith(
                                                      color:
                                                          colors.textSecondary,
                                                    ),
                                              ),
                                              if (a.sourceInboxId != null)
                                                GtdOriginCaptureTile(
                                                  sourceInboxId:
                                                      a.sourceInboxId!,
                                                  inboxUseCase: _inboxUseCase,
                                                ),
                                              if (a.delegatedToUserId !=
                                                  null) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Delegado: ${_userNames[a.delegatedToUserId] ?? a.delegatedToUserId}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        color: colors
                                                            .textSecondary,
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
                                                        color: colors
                                                            .textSecondary,
                                                      ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Divider(
                                      height: 16,
                                      color: colors.borderSubtle,
                                    ),
                                    Wrap(
                                      key: ValueKey(
                                        'gtd_projects_claro_action_row_${a.id}',
                                      ),
                                      spacing: spacing.sm,
                                      runSpacing: spacing.xs,
                                      alignment: isCompactWidth
                                          ? WrapAlignment.start
                                          : WrapAlignment.end,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _showActionAndamentoDialog(a),
                                          icon: const Icon(
                                            Icons.note_add,
                                            size: 16,
                                          ),
                                          label: const Text('Andamento'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                TFPrimitiveColors.navy800,
                                            side: BorderSide(
                                              color: colors.borderDefault,
                                            ),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isCompactWidth
                                                  ? 10
                                                  : 12,
                                              vertical: 8,
                                            ),
                                            visualDensity: isCompactWidth
                                                ? VisualDensity.compact
                                                : VisualDensity.standard,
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
                                              _handleActionPopup(a, value),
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
                  ),
                ),
              ],
            );
          }

          if (_loading) {
            return const Center(
              child: CircularProgressIndicator(
                color: TFPrimitiveColors.navy800,
              ),
            );
          }

          if (_errorMessage != null) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: _buildClaroErrorPanel(
                panelKey: const ValueKey('gtd_projects_claro_error_panel'),
                title: 'Não foi possível carregar os projetos',
                message: _errorMessage!,
                onRetry: _load,
                colors: colors,
                typography: typography,
                spacing: spacing,
                radius: radius,
                horizontalPadding: horizontalPadding,
              ),
            );
          }

          if (_projects.isEmpty) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.all(horizontalPadding),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (!isCompactWidth && !isLargeText)
                            ? math.max(0.0, availableHeight - 132.0)
                            : 0.0,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Container(
                            key: const ValueKey(
                              'gtd_projects_claro_empty_panel',
                            ),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(radius.lg),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: const GtdEmptyState(
                              icon: Icons.folder_open,
                              title: 'Nenhum projeto',
                              subtitle: 'Toque em Novo projeto para criar um.',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(color: colors.borderSubtle),
                    ),
                  ),
                  padding: EdgeInsets.all(horizontalPadding),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isCompactWidth ? double.infinity : 320,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _createProject,
                          icon: const Icon(Icons.add),
                          label: const Text('Novo projeto'),
                          style: FilledButton.styleFrom(
                            backgroundColor: TFPrimitiveColors.navy800,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return Stack(
            children: [
              ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  spacing.md,
                  horizontalPadding,
                  88,
                ),
                itemCount: _projects.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final p = _projects[i];
                  final prog = _progress[p.id] ?? (done: 0, total: 0);
                  final ratio = prog.total > 0 ? prog.done / prog.total : 0.0;
                  return GtdCard(
                    key: ValueKey('gtd_projects_claro_card_${p.id}'),
                    onTap: () => _openProject(p),
                    padding: EdgeInsets.all(
                      isCompactWidth ? spacing.md : spacing.lg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          p.name,
                          style: typography.sectionTitle.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(height: spacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(radius.sm),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: TFPrimitiveColors.navy50,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              TFPrimitiveColors.navy800,
                            ),
                          ),
                        ),
                        SizedBox(height: spacing.xs),
                        Text(
                          '${prog.done} / ${prog.total} ações',
                          style: typography.bodyMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: FloatingActionButton(
                  onPressed: _createProject,
                  tooltip: 'Novo projeto',
                  backgroundColor: TFPrimitiveColors.navy800,
                  foregroundColor: Colors.white,
                  child: const Icon(Icons.add),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
