import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/repositories/local_ai_assistant_repository.dart';
import '../../data/services/taskflow_ai_gateway_service.dart';
import '../../domain/models/ai_assistant_config.dart';
import '../../domain/models/llm_model_config.dart';
import '../../domain/models/prompt_version.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../../domain/services/prompt_builder_service.dart';
import '../widgets/model_selector.dart';
import '../widgets/prompt_editor_field.dart';
import 'ai_assistant_test_screen.dart';
import 'prompt_version_history_screen.dart';

class AiAssistantEditorScreen extends StatefulWidget {
  final AiAssistantConfig? assistant;
  final AiAssistantRepository? repository;
  final TaskflowAiGatewayService? gatewayService;
  final List<LlmModelConfig>? availableModels;
  final String? providerLabel;

  const AiAssistantEditorScreen({
    super.key,
    this.assistant,
    this.repository,
    this.gatewayService,
    this.availableModels,
    this.providerLabel,
  });

  @override
  State<AiAssistantEditorScreen> createState() =>
      _AiAssistantEditorScreenState();
}

class _AiAssistantEditorScreenState extends State<AiAssistantEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AiAssistantRepository _repository;
  late final TaskflowAiGatewayService _gatewayService;
  final _uuid = const Uuid();

  late String _id;
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _roleController;
  late TextEditingController _objectiveController;
  late TextEditingController _toneOfVoiceController;
  late TextEditingController _businessRulesController;
  late TextEditingController _avoidRulesController;
  late TextEditingController _contextController;
  late TextEditingController _systemPromptController;
  late String _modelName;
  late double _temperature;
  late int _maxTokens;
  late DateTime _createdAt;
  late List<PromptVersion> _versions;

  bool _isImproving = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LocalAiAssistantRepository();
    _gatewayService = widget.gatewayService ?? TaskflowAiGatewayService();

    final a = widget.assistant;
    _id = a?.id ?? _uuid.v4();
    _nameController = TextEditingController(text: a?.name ?? '');
    _descriptionController = TextEditingController(text: a?.description ?? '');
    _roleController = TextEditingController(text: a?.role ?? '');
    _objectiveController = TextEditingController(text: a?.objective ?? '');
    _toneOfVoiceController = TextEditingController(text: a?.toneOfVoice ?? '');
    _businessRulesController =
        TextEditingController(text: a?.businessRules ?? '');
    _avoidRulesController = TextEditingController(text: a?.avoidRules ?? '');
    _contextController = TextEditingController(text: a?.context ?? '');
    _systemPromptController =
        TextEditingController(text: a?.systemPrompt ?? '');
    _modelName = a?.modelName ??
        (widget.availableModels != null && widget.availableModels!.isNotEmpty
            ? widget.availableModels!.first.name
            : 'gemini-3-flash-preview');
    _temperature = a?.temperature ?? 0.3;
    _maxTokens = a?.maxTokens ?? 4096;
    _createdAt = a?.createdAt ?? DateTime.now();
    _versions =
        a?.versions != null ? List<PromptVersion>.from(a!.versions) : [];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _roleController.dispose();
    _objectiveController.dispose();
    _toneOfVoiceController.dispose();
    _businessRulesController.dispose();
    _avoidRulesController.dispose();
    _contextController.dispose();
    _systemPromptController.dispose();
    super.dispose();
  }

  void _consolidatePrompt() {
    final consolidated = PromptBuilderService.buildSystemPrompt(
      role: _roleController.text,
      objective: _objectiveController.text,
      context: _contextController.text,
      businessRules: _businessRulesController.text,
      avoidRules: _avoidRulesController.text,
      toneOfVoice: _toneOfVoiceController.text,
    );
    setState(() {
      _systemPromptController.text = consolidated;
    });
  }

  Future<void> _improvePromptWithAi() async {
    final colors = context.tfColors;
    if (_systemPromptController.text.trim().isEmpty) {
      _consolidatePrompt();
    }
    final currentPrompt = _systemPromptController.text.trim();
    if (currentPrompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Preencha os campos de prompt antes de solicitar melhorias.',
          ),
          backgroundColor: colors.danger,
        ),
      );
      return;
    }

    setState(() => _isImproving = true);

    try {
      const expertSystemPrompt =
          'Você é um especialista em engenharia de prompts corporativos para o TaskFlow (manutenção de sistemas de transmissão e SAP PM).\n'
          'Melhore o prompt abaixo sem alterar sua intenção principal.\n'
          'Torne-o claro, robusto, seguro, estruturado e orientado ao uso determinista das ferramentas do sistema.\n'
          'Preserve regras de negócio, tom de voz e restrições.\n'
          'Retorne apenas a versão melhorada do prompt.';

      final response = await _gatewayService.generateResponse(
        systemPrompt: expertSystemPrompt,
        userPrompt: currentPrompt,
        modelName: _modelName,
        temperature: 0.3,
        maxTokens: _maxTokens,
        useTools: false,
      );

      if (mounted) {
        _showImprovementComparisonDialog(currentPrompt, response);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao melhorar prompt: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: context.tfColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isImproving = false);
      }
    }
  }

  void _showImprovementComparisonDialog(String original, String improved) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.tfColors;
        return AlertDialog(
          backgroundColor: colors.surfaceElevated,
          title: Text(
            'Revisar Prompt Melhorado',
            style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
          ),
          content: SizedBox(
            width: MediaQuery.of(dialogContext).size.width * 0.82,
            height: MediaQuery.of(dialogContext).size.height * 0.58,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prompt Original',
                        style: Theme.of(dialogContext)
                            .textTheme
                            .labelLarge
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textSecondary,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(TFRadius.r8),
                            border: Border.all(color: colors.borderDefault),
                          ),
                          child: SingleChildScrollView(
                            child: SelectableText(
                              original,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Melhoria Proposta pelo Gateway IA',
                        style: Theme.of(dialogContext)
                            .textTheme
                            .labelLarge
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.infoBackground,
                            borderRadius: BorderRadius.circular(TFRadius.r8),
                            border: Border.all(color: colors.info),
                          ),
                          child: SingleChildScrollView(
                            child: SelectableText(
                              improved,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancelar',
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
            FilledButton(
              onPressed: () {
                setState(() {
                  _systemPromptController.text = improved;
                  _versions.add(
                    PromptVersion(
                      id: _uuid.v4(),
                      prompt: original,
                      changeNote: 'Versão anterior à melhoria automática com IA.',
                      createdAt: DateTime.now(),
                    ),
                  );
                });
                Navigator.pop(dialogContext);
              },
              child: const Text('Aceitar e Aplicar'),
            ),
          ],
        );
      },
    );
  }

  void _saveAssistant() {
    if (!_formKey.currentState!.validate()) return;

    if (_systemPromptController.text.trim().isEmpty) {
      _consolidatePrompt();
    }

    final currentPrompt = _systemPromptController.text.trim();
    final lastVer = _versions.isNotEmpty ? _versions.last.prompt : '';
    if (currentPrompt != lastVer) {
      _versions.add(
        PromptVersion(
          id: _uuid.v4(),
          prompt: currentPrompt,
          changeNote: widget.assistant == null
              ? 'Criação inicial do assistente.'
              : 'Edição manual do usuário.',
          createdAt: DateTime.now(),
        ),
      );
    }

    final newConfig = AiAssistantConfig(
      id: _id,
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      role: _roleController.text.trim(),
      objective: _objectiveController.text.trim(),
      toneOfVoice: _toneOfVoiceController.text.trim(),
      businessRules: _businessRulesController.text.trim(),
      avoidRules: _avoidRulesController.text.trim(),
      context: _contextController.text.trim(),
      systemPrompt: currentPrompt,
      modelProvider: 'gateway',
      modelName: _modelName,
      temperature: _temperature,
      maxTokens: _maxTokens,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      versions: _versions,
    );

    _repository.save(newConfig).then((_) {
      if (mounted) {
        Navigator.pop(context, true);
      }
    });
  }

  void _testAssistant() {
    if (_systemPromptController.text.trim().isEmpty) {
      _consolidatePrompt();
    }

    final tempConfig = AiAssistantConfig(
      id: _id,
      name: _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : 'Assistente em Teste',
      description: _descriptionController.text.trim(),
      role: _roleController.text.trim(),
      objective: _objectiveController.text.trim(),
      toneOfVoice: _toneOfVoiceController.text.trim(),
      businessRules: _businessRulesController.text.trim(),
      avoidRules: _avoidRulesController.text.trim(),
      context: _contextController.text.trim(),
      systemPrompt: _systemPromptController.text.trim(),
      modelProvider: 'gateway',
      modelName: _modelName,
      temperature: _temperature,
      maxTokens: _maxTokens,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      versions: _versions,
    );

    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => AiAssistantTestScreen(
          assistant: tempConfig,
          gatewayService: _gatewayService,
        ),
      ),
    );
  }

  InputDecoration _inputDeco(BuildContext context, String label) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: colors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colors.borderDefault),
        ),
        title: Text(
          widget.assistant == null
              ? 'Criar Assistente IA'
              : 'Editar Assistente IA',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_outlined),
            tooltip: 'Histórico de Versões',
            onPressed: () {
              Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (context) => PromptVersionHistoryScreen(
                    versions: _versions,
                    currentVersion:
                        _versions.isNotEmpty ? _versions.last : null,
                    onRestoreVersion: (version) {
                      setState(() {
                        _systemPromptController.text = version.prompt;
                      });
                    },
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.play_arrow_outlined),
            tooltip: 'Simular / Testar',
            onPressed: _testAssistant,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.textPrimary,
                          ),
                      decoration: _inputDeco(context, 'Nome do Assistente *'),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Informe o nome do assistente';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 2,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.textPrimary,
                          ),
                      decoration: _inputDeco(context, 'Descrição Curta'),
                    ),
                    const SizedBox(height: 18),
                    Divider(color: colors.borderDefault),
                    const SizedBox(height: 12),
                    ModelSelector(
                      selectedModelName: _modelName,
                      availableModels: widget.availableModels,
                      providerLabel: widget.providerLabel,
                      onModelChanged: (val) {
                        setState(() => _modelName = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Temperatura: ${_temperature.toStringAsFixed(1)}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                              ),
                              Slider(
                                value: _temperature,
                                min: 0.0,
                                max: 1.0,
                                divisions: 10,
                                onChanged: (val) {
                                  setState(() => _temperature = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            initialValue: _maxTokens.toString(),
                            keyboardType: TextInputType.number,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: colors.textPrimary),
                            decoration: _inputDeco(context, 'Max Tokens'),
                            onChanged: (val) {
                              final numVal = int.tryParse(val);
                              if (numVal != null && numVal >= 128) {
                                _maxTokens = numVal;
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Divider(color: colors.borderDefault),
                    const SizedBox(height: 12),
                    Text(
                      'Estruturação dos Campos de Prompt',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'Papel do Assistente',
                      hintText:
                          'Ex.: Você é um especialista em programação de manutenção eletromecânica...',
                      controller: _roleController,
                      icon: Icons.person_outline,
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'Objetivo',
                      hintText:
                          'Ex.: Analisar Notas SAP, histórico do equipamento e priorizar intervenções...',
                      controller: _objectiveController,
                      icon: Icons.track_changes,
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'Contexto',
                      hintText:
                          'Ex.: Conectado às ferramentas deterministas Read-Only do TaskFlow...',
                      controller: _contextController,
                      icon: Icons.info_outline,
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'Regras de Negócio',
                      hintText:
                          'Ex.: 1. Consulte detalhar_nota_sap antes de opinar sobre uma nota...',
                      controller: _businessRulesController,
                      icon: Icons.rule,
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'Tom de Voz',
                      hintText: 'Ex.: Técnico, objetivo e claro...',
                      controller: _toneOfVoiceController,
                      icon: Icons.record_voice_over_outlined,
                    ),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label: 'O que Evitar',
                      hintText:
                          'Ex.: Não inventar dados não retornados pelas ferramentas...',
                      controller: _avoidRulesController,
                      icon: Icons.block_outlined,
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.merge_type, size: 16),
                          label: const Text('Consolidar Prompt'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.surfaceSecondary,
                            foregroundColor: colors.textPrimary,
                            side: BorderSide(color: colors.borderStrong),
                          ),
                          onPressed: _consolidatePrompt,
                        ),
                        FilledButton.tonalIcon(
                          icon: _isImproving
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.auto_awesome, size: 16),
                          label: const Text('Melhorar com IA'),
                          onPressed:
                              _isImproving ? null : _improvePromptWithAi,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Divider(color: colors.borderDefault),
                    const SizedBox(height: 12),
                    PromptEditorField(
                      label:
                          'Prompt do Sistema Final (Enviado ao Gateway Multi-Provedor)',
                      hintText:
                          'Consolide os campos acima ou edite este prompt manualmente.',
                      controller: _systemPromptController,
                      maxLines: 8,
                      icon: Icons.terminal,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.borderDefault)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancelar',
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _saveAssistant,
                    child: const Text('Salvar Assistente'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
