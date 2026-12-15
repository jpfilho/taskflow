import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/usuario_service.dart';
import '../../data/models/gtd_models.dart';
import '../../domain/usecases/gtd_inbox_usecase.dart';
import '../../domain/usecases/gtd_actions_usecase.dart';
import '../../domain/usecases/gtd_projects_usecase.dart';
import '../../domain/usecases/gtd_reference_usecase.dart';
import '../widgets/gtd_card.dart';
import '../widgets/gtd_empty_state.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
@visibleForTesting
bool isClaroGtdProcessTheme(BuildContext context) {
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

/// Aba Processar: wizard por item do inbox (não processados).
class GtdProcessTab extends StatefulWidget {
  const GtdProcessTab({
    super.key,
    this.inboxUseCase,
    this.actionsUseCase,
    this.projectsUseCase,
    this.referenceUseCase,
    this.usuarioService,
  });

  @visibleForTesting
  final GtdInboxUseCase? inboxUseCase;

  @visibleForTesting
  final GtdActionsUseCase? actionsUseCase;

  @visibleForTesting
  final GtdProjectsUseCase? projectsUseCase;

  @visibleForTesting
  final GtdReferenceUseCase? referenceUseCase;

  @visibleForTesting
  final UsuarioService? usuarioService;

  @override
  State<GtdProcessTab> createState() => _GtdProcessTabState();
}

class _GtdProcessTabState extends State<GtdProcessTab> {
  late final GtdInboxUseCase _inboxUseCase =
      widget.inboxUseCase ?? GtdInboxUseCase();
  late final GtdActionsUseCase _actionsUseCase =
      widget.actionsUseCase ?? GtdActionsUseCase();
  late final GtdProjectsUseCase _projectsUseCase =
      widget.projectsUseCase ?? GtdProjectsUseCase();
  late final GtdReferenceUseCase _referenceUseCase =
      widget.referenceUseCase ?? GtdReferenceUseCase();
  late final UsuarioService _usuarioService =
      widget.usuarioService ?? UsuarioService();

  List<GtdInboxItem> _unprocessed = [];
  List<Usuario> _usuarios = [];
  GtdInboxItem?
  _current; // item sendo processado (primeiro da lista não processada)
  int _step = 0;
  bool _requiresAction = true;
  String? _nextActionTitle;
  String? _projectId;
  String? _contextId;
  String? _energy;
  String? _priority;
  int? _timeMin;
  DateTime? _dueAt;
  String? _waitingFor;
  String? _delegatedToUserId;
  bool _isRoutine = false;
  String? _recurrenceRule; // daily, weekly, monthly
  DateTime? _alarmAt;
  List<GtdContext> _contexts = [];
  List<GtdProject> _projects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _inboxUseCase.getInboxItems(unprocessedOnly: true);
    _contexts = await _projectsUseCase.getContexts();
    _projects = await _projectsUseCase.getProjects();
    final usuarios = await _usuarioService.listarUsuarios(apenasAtivos: true);
    if (!mounted) return;
    setState(() {
      _unprocessed = list;
      _current = list.isEmpty ? null : list.first;
      _step = 0;
      _requiresAction = true;
      _nextActionTitle = null;
      _projectId = null;
      _contextId = null;
      _energy = null;
      _priority = null;
      _timeMin = null;
      _dueAt = null;
      _waitingFor = null;
      _delegatedToUserId = null;
      _usuarios = usuarios;
      _isRoutine = false;
      _recurrenceRule = null;
      _alarmAt = null;
      _loading = false;
    });
  }

  Future<void> _finishNoAction(String disposition) async {
    if (_current == null) return;
    if (disposition == 'reference' || disposition == 'someday') {
      await _referenceUseCase.createReference(_current!.content);
    }
    await _inboxUseCase.markProcessed(_current!);
    await _load();
  }

  Future<GtdProject?> _showCreateProjectDialog() async {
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
                maxLines: 2,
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
              final p = await _projectsUseCase.createProject(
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
    return created;
  }

  Future<void> _createAndSelectProject() async {
    final created = await _showCreateProjectDialog();
    if (created != null && mounted) {
      await _load();
      setState(() => _projectId = created.id);
    }
  }

  Future<void> _pickAlarmAt() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _alarmAt?.toLocal() ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_alarmAt?.toLocal() ?? now),
    );
    if (!mounted) return;
    setState(() {
      _alarmAt = time != null
          ? DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            ).toUtc()
          : DateTime(date.year, date.month, date.day).toUtc();
    });
  }

  Future<void> _pickDueAt() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt?.toLocal() ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt?.toLocal() ?? now),
    );
    if (!mounted) return;
    setState(() {
      _dueAt = time != null
          ? DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            ).toUtc()
          : DateTime(date.year, date.month, date.day).toUtc();
    });
  }

  Future<void> _finishWithAction() async {
    if (_current == null ||
        (_nextActionTitle == null || _nextActionTitle!.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Informe a próxima ação.')));
      return;
    }
    final action = await _actionsUseCase.createAction(
      title: _nextActionTitle!.trim(),
      projectId: _projectId,
      contextId: _contextId,
      energy: _energy,
      priority: _priority,
      timeMin: _timeMin,
      dueAt: _dueAt,
      waitingFor: _waitingFor,
      isRoutine: _isRoutine,
      recurrenceRule: _recurrenceRule,
      alarmAt: _alarmAt,
      sourceInboxId: _current!.id,
      delegatedToUserId: _delegatedToUserId,
    );
    // Se preencheu "Aguardando" ou delegou para usuário, já cria como delegada (status waiting).
    if ((_waitingFor != null && _waitingFor!.trim().isNotEmpty) ||
        _delegatedToUserId != null) {
      await _actionsUseCase.moveToWaiting(
        action,
        _waitingFor?.trim() ?? '',
        delegatedToUserId: _delegatedToUserId,
      );
    }
    await _inboxUseCase.markProcessed(_current!);
    await _load();
  }

  ButtonStyle _claroOutlinedButtonStyle(bool isCompact) =>
      OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 12 : 16,
          vertical: 10,
        ),
        minimumSize: const Size(0, 44),
      );

  ButtonStyle _claroFilledButtonStyle(bool isCompact) => FilledButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 14 : 20,
          vertical: 12,
        ),
        minimumSize: const Size(0, 44),
      );

  Widget _claroDropdownText(String text) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );

  Widget _buildClaroDecisionGroup(bool isCompact) {
    return Wrap(
      key: const ValueKey('gtd_process_claro_decision_group'),
      spacing: 12,
      runSpacing: 8,
      children: [
        FilledButton(
          onPressed: () => setState(() {
            _step = 1;
            _requiresAction = true;
          }),
          style: _claroFilledButtonStyle(isCompact),
          child: const Text('Sim', softWrap: true),
        ),
        OutlinedButton(
          onPressed: () => setState(() {
            _step = 1;
            _requiresAction = false;
          }),
          style: _claroOutlinedButtonStyle(isCompact),
          child: const Text('Não', softWrap: true),
        ),
      ],
    );
  }

  Widget _buildClaroNoActionGroup() {
    return Wrap(
      key: const ValueKey('gtd_process_claro_no_action_group'),
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Lixo', softWrap: true, maxLines: 3),
          selected: false,
          onSelected: (_) => _finishNoAction('trash'),
        ),
        ChoiceChip(
          label: const Text('Referência', softWrap: true, maxLines: 3),
          selected: false,
          onSelected: (_) => _finishNoAction('reference'),
        ),
        ChoiceChip(
          label: const Text('Algum dia / Talvez', softWrap: true, maxLines: 3),
          selected: false,
          onSelected: (_) => _finishNoAction('someday'),
        ),
      ],
    );
  }

  Widget _buildClaroProjectControlGroup(
    BuildContext context, {
    required bool isCompact,
  }) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return LayoutBuilder(
      key: const ValueKey('gtd_process_claro_project_group'),
      builder: (context, constraints) {
        final stackVertically =
            constraints.maxWidth < 360 ||
            (constraints.maxWidth < 480 && textScale >= 1.5);

        final dropdown = DropdownButtonFormField<String?>(
          initialValue: _projectId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Projeto',
            hintText: 'Selecione ou crie',
          ),
          items: [
            DropdownMenuItem(value: null, child: _claroDropdownText('—')),
            ..._projects.map(
              (p) => DropdownMenuItem(
                value: p.id,
                child: _claroDropdownText(p.name),
              ),
            ),
            DropdownMenuItem(
              value: '__new_project__',
              child: Row(
                children: [
                  const Icon(Icons.add, size: 20),
                  const SizedBox(width: 8),
                  Flexible(child: _claroDropdownText('Novo projeto...')),
                ],
              ),
            ),
          ],
          onChanged: (v) async {
            if (v == '__new_project__') {
              await _createAndSelectProject();
            } else {
              setState(() => _projectId = v);
            }
          },
        );

        final createButton = OutlinedButton.icon(
          onPressed: _createAndSelectProject,
          style: _claroOutlinedButtonStyle(isCompact),
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Criar', softWrap: true),
        );

        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dropdown,
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: createButton,
                ),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: dropdown),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.45,
              ),
              child: createButton,
            ),
          ],
        );
      },
    );
  }

  Widget _buildClaroScheduleActionRow({
    required Key rowKey,
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required bool hasValue,
    required VoidCallback onClear,
    required String clearTooltip,
    required bool isCompact,
  }) {
    return Row(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: OutlinedButton.icon(
            onPressed: onPressed,
            style: _claroOutlinedButtonStyle(isCompact),
            icon: Icon(icon, size: 18),
            label: Text(label, softWrap: true),
          ),
        ),
        if (hasValue) ...[
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: onClear,
            tooltip: clearTooltip,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_current == null) {
      return GtdEmptyState(
        icon: Icons.check_circle_outline,
        title: 'Inbox zerado',
        subtitle: _unprocessed.isEmpty
            ? 'Não há itens para processar. Use Capturar para adicionar.'
            : null,
      );
    }

    final isClaro = isClaroGtdProcessTheme(context);
    final isCompact = MediaQuery.sizeOf(context).width < 420;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GtdCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _current!.content,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                if (_step == 0) ...[
                  Text(
                    'Isso exige ação?',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  if (isClaro)
                    _buildClaroDecisionGroup(isCompact)
                  else
                    Row(
                      children: [
                        FilledButton(
                          onPressed: () => setState(() {
                            _step = 1;
                            _requiresAction = true;
                          }),
                          child: const Text('Sim'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _step = 1;
                            _requiresAction = false;
                          }),
                          child: const Text('Não'),
                        ),
                      ],
                    ),
                ] else if (!_requiresAction) ...[
                  Text(
                    'O que fazer?',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  if (isClaro)
                    _buildClaroNoActionGroup()
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Lixo'),
                          selected: false,
                          onSelected: (_) => _finishNoAction('trash'),
                        ),
                        ChoiceChip(
                          label: const Text('Referência'),
                          selected: false,
                          onSelected: (_) => _finishNoAction('reference'),
                        ),
                        ChoiceChip(
                          label: const Text('Algum dia / Talvez'),
                          selected: false,
                          onSelected: (_) => _finishNoAction('someday'),
                        ),
                      ],
                    ),
                ] else ...[
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Próxima ação',
                      hintText: 'Ex: Ligar para João',
                    ),
                    onChanged: (v) => _nextActionTitle = v,
                  ),
                  const SizedBox(height: 12),
                  if (isClaro)
                    _buildClaroProjectControlGroup(
                      context,
                      isCompact: isCompact,
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String?>(
                            initialValue: _projectId,
                            decoration: const InputDecoration(
                              labelText: 'Projeto',
                              hintText: 'Selecione ou crie',
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('—'),
                              ),
                              ..._projects.map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(p.name),
                                ),
                              ),
                              const DropdownMenuItem(
                                value: '__new_project__',
                                child: Row(
                                  children: [
                                    Icon(Icons.add, size: 20),
                                    SizedBox(width: 8),
                                    Text('Novo projeto...'),
                                  ],
                                ),
                              ),
                            ],
                            onChanged: (v) async {
                              if (v == '__new_project__') {
                                await _createAndSelectProject();
                              } else {
                                setState(() => _projectId = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _createAndSelectProject,
                          icon: const Icon(Icons.add, size: 20),
                          label: const Text('Criar'),
                        ),
                      ],
                    ),
                  if (_contexts.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: _contextId,
                      isExpanded: isClaro,
                      decoration: const InputDecoration(labelText: 'Contexto'),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: isClaro
                              ? _claroDropdownText('—')
                              : const Text('—'),
                        ),
                        ..._contexts.map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: isClaro
                                ? _claroDropdownText(c.name)
                                : Text(c.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _contextId = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _energy,
                    isExpanded: isClaro,
                    decoration: const InputDecoration(labelText: 'Energia'),
                    items: isClaro
                        ? [
                            DropdownMenuItem(
                              value: null,
                              child: _claroDropdownText('—'),
                            ),
                            DropdownMenuItem(
                              value: 'low',
                              child: _claroDropdownText('Baixa'),
                            ),
                            DropdownMenuItem(
                              value: 'med',
                              child: _claroDropdownText('Média'),
                            ),
                            DropdownMenuItem(
                              value: 'high',
                              child: _claroDropdownText('Alta'),
                            ),
                          ]
                        : const [
                            DropdownMenuItem(value: null, child: Text('—')),
                            DropdownMenuItem(
                              value: 'low',
                              child: Text('Baixa'),
                            ),
                            DropdownMenuItem(
                              value: 'med',
                              child: Text('Média'),
                            ),
                            DropdownMenuItem(
                              value: 'high',
                              child: Text('Alta'),
                            ),
                          ],
                    onChanged: (v) => setState(() => _energy = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _priority,
                    isExpanded: isClaro,
                    decoration: const InputDecoration(labelText: 'Prioridade'),
                    items: isClaro
                        ? [
                            DropdownMenuItem(
                              value: null,
                              child: _claroDropdownText('—'),
                            ),
                            DropdownMenuItem(
                              value: 'high',
                              child: _claroDropdownText('Alta'),
                            ),
                            DropdownMenuItem(
                              value: 'med',
                              child: _claroDropdownText('Média'),
                            ),
                            DropdownMenuItem(
                              value: 'low',
                              child: _claroDropdownText('Baixa'),
                            ),
                          ]
                        : const [
                            DropdownMenuItem(value: null, child: Text('—')),
                            DropdownMenuItem(
                              value: 'high',
                              child: Text('Alta'),
                            ),
                            DropdownMenuItem(
                              value: 'med',
                              child: Text('Média'),
                            ),
                            DropdownMenuItem(
                              value: 'low',
                              child: Text('Baixa'),
                            ),
                          ],
                    onChanged: (v) => setState(() => _priority = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Tempo (min)',
                      hintText: 'Ex: 15',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) => _timeMin = int.tryParse(v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Aguardando (opcional)',
                      hintText: 'Ex: Resposta do João',
                    ),
                    onChanged: (v) => _waitingFor = v.isEmpty ? null : v,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _delegatedToUserId,
                    isExpanded: isClaro,
                    decoration: const InputDecoration(
                      labelText: 'Delegar para usuário (opcional)',
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: isClaro
                            ? _claroDropdownText('—')
                            : const Text('—'),
                      ),
                      ..._usuarios
                          .where((u) => (u.id ?? '').isNotEmpty)
                          .map((u) {
                            final displayName =
                                ((u.nome ?? '').trim().isNotEmpty)
                                    ? (u.nome ?? '').trim()
                                    : u.email;
                            return DropdownMenuItem<String?>(
                              value: u.id,
                              child: isClaro
                                  ? _claroDropdownText(displayName)
                                  : Text(displayName),
                            );
                          }),
                    ],
                    onChanged: (v) => setState(() => _delegatedToUserId = v),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _isRoutine,
                    onChanged: (v) =>
                        setState(() => _isRoutine = v ?? false),
                    title: const Text('Tarefa de rotina (recorrente)'),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (_isRoutine) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: _recurrenceRule,
                      isExpanded: isClaro,
                      decoration: const InputDecoration(
                        labelText: 'Repetir',
                        hintText: 'Frequência',
                      ),
                      items: isClaro
                          ? [
                              DropdownMenuItem(
                                value: null,
                                child: _claroDropdownText('—'),
                              ),
                              DropdownMenuItem(
                                value: 'daily',
                                child: _claroDropdownText('Diária'),
                              ),
                              DropdownMenuItem(
                                value: 'weekly',
                                child: _claroDropdownText('Semanal'),
                              ),
                              DropdownMenuItem(
                                value: 'monthly',
                                child: _claroDropdownText('Mensal'),
                              ),
                            ]
                          : const [
                              DropdownMenuItem(value: null, child: Text('—')),
                              DropdownMenuItem(
                                value: 'daily',
                                child: Text('Diária'),
                              ),
                              DropdownMenuItem(
                                value: 'weekly',
                                child: Text('Semanal'),
                              ),
                              DropdownMenuItem(
                                value: 'monthly',
                                child: Text('Mensal'),
                              ),
                            ],
                      onChanged: (v) => setState(() => _recurrenceRule = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (isClaro)
                    _buildClaroScheduleActionRow(
                      rowKey: const ValueKey('gtd_process_claro_alarm_row'),
                      onPressed: _pickAlarmAt,
                      icon: Icons.alarm,
                      label: _alarmAt != null
                          ? 'Alarme: ${_alarmAt!.toLocal().toString().substring(0, 16)}'
                          : 'Definir alarme',
                      hasValue: _alarmAt != null,
                      onClear: () => setState(() => _alarmAt = null),
                      clearTooltip: 'Remover alarme',
                      isCompact: isCompact,
                    )
                  else
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickAlarmAt,
                          icon: const Icon(Icons.alarm, size: 18),
                          label: Text(
                            _alarmAt != null
                                ? 'Alarme: ${_alarmAt!.toLocal().toString().substring(0, 16)}'
                                : 'Definir alarme',
                          ),
                        ),
                        if (_alarmAt != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _alarmAt = null),
                            tooltip: 'Remover alarme',
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 12),
                  if (isClaro)
                    _buildClaroScheduleActionRow(
                      rowKey: const ValueKey('gtd_process_claro_due_row'),
                      onPressed: _pickDueAt,
                      icon: Icons.calendar_today,
                      label: _dueAt != null
                          ? 'Data: ${_dueAt!.toLocal().toString().substring(0, 16)}'
                          : 'Colocar no calendário',
                      hasValue: _dueAt != null,
                      onClear: () => setState(() => _dueAt = null),
                      clearTooltip: 'Limpar data',
                      isCompact: isCompact,
                    )
                  else
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickDueAt,
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            _dueAt != null
                                ? 'Data: ${_dueAt!.toLocal().toString().substring(0, 16)}'
                                : 'Colocar no calendário',
                          ),
                        ),
                        if (_dueAt != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _dueAt = null),
                            tooltip: 'Limpar data',
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 24),
                  if (isClaro)
                    FilledButton(
                      onPressed: _finishWithAction,
                      style: _claroFilledButtonStyle(isCompact),
                      child: const Text(
                        'Criar ação e processar',
                        textAlign: TextAlign.center,
                        softWrap: true,
                      ),
                    )
                  else
                    FilledButton(
                      onPressed: _finishWithAction,
                      child: const Text('Criar ação e processar'),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
