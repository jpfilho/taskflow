import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/repositories/local_ai_assistant_repository.dart';
import '../../data/services/taskflow_ai_gateway_service.dart';
import '../../domain/models/ai_assistant_config.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../widgets/ai_assistant_card.dart';
import '../widgets/user_memory_dialog.dart';
import 'ai_assistant_editor_screen.dart';
import 'ai_assistant_test_screen.dart';

class AiAssistantsListScreen extends StatefulWidget {
  static const bool emConstrucao = false;

  final AiAssistantRepository? repository;
  final TaskflowAiGatewayService? gatewayService;

  const AiAssistantsListScreen({
    super.key,
    this.repository,
    this.gatewayService,
  });

  @override
  State<AiAssistantsListScreen> createState() => _AiAssistantsListScreenState();
}

class _AiAssistantsListScreenState extends State<AiAssistantsListScreen> {
  late final AiAssistantRepository _repository;
  late final TaskflowAiGatewayService _gatewayService;
  final _searchController = TextEditingController();

  List<AiAssistantConfig> _assistants = [];
  List<AiAssistantConfig> _filteredAssistants = [];
  AiGatewayStatus? _gatewayStatus;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LocalAiAssistantRepository();
    _gatewayService = widget.gatewayService ?? TaskflowAiGatewayService();
    _loadData();
    _searchController.addListener(_filterList);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _repository.getAll(),
      _gatewayService.getStatus(),
    ]);
    if (!mounted) return;
    final list = results[0] as List<AiAssistantConfig>;
    final status = results[1] as AiGatewayStatus;
    setState(() {
      _assistants = list;
      _filteredAssistants = _applySearch(list, _searchController.text);
      _gatewayStatus = status;
      _isLoading = false;
    });
  }

  List<AiAssistantConfig> _applySearch(
    List<AiAssistantConfig> source,
    String rawQuery,
  ) {
    final query = rawQuery.toLowerCase().trim();
    if (query.isEmpty) return source;
    return source.where((a) {
      return a.name.toLowerCase().contains(query) ||
          a.description.toLowerCase().contains(query);
    }).toList();
  }

  void _filterList() {
    setState(() {
      _filteredAssistants = _applySearch(_assistants, _searchController.text);
    });
  }

  Future<void> _openProviderConfigDialog() async {
    final status = _gatewayStatus ?? await _gatewayService.getStatus();
    if (!mounted) return;

    String selectedProvider =
        (status.provider == 'gemini' ||
                status.provider == 'openai_compatible' ||
                status.provider == 'copilot')
            ? status.provider
            : 'gemini';
    final apiKeyController = TextEditingController();
    final baseUrlController = TextEditingController();
    final defaultModelController = TextEditingController(
      text: status.defaultModel,
    );
    final copilotEndpointController = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final colors = ctx.tfColors;
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final accent = isDark ? colors.info : colors.primary;

            InputDecoration buildDeco(String label, String hint) {
              return InputDecoration(
                labelText: label,
                hintText: hint,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                filled: true,
                fillColor: colors.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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

            return AlertDialog(
              backgroundColor: colors.surfaceElevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TFRadius.r12),
                side: BorderSide(color: colors.borderDefault),
              ),
              title: Row(
                children: [
                  Icon(Icons.hub_outlined, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Provedor de IA (Gateway Servidor)',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 540,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: status.online
                              ? colors.infoBackground
                              : colors.warningBackground,
                          borderRadius: BorderRadius.circular(TFRadius.r8),
                          border: Border.all(
                            color: status.online ? colors.info : colors.warning,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status.online
                                  ? 'Ativo no servidor: ${status.providerLabel} (${status.configured ? "Configurado: ${status.maskedKey}" : "Aguardando chave"})'
                                  : (status.errorMessage ??
                                      'Gateway IA offline.'),
                              style: Theme.of(ctx)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'As credenciais ficam protegidas exclusivamente no servidor backend (.env 0600) e nunca são expostas ao navegador. Em Produção, basta definir AI_PROVIDER=copilot.',
                              style:
                                  Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        color: colors.textSecondary,
                                      ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Selecionar Provedor',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: selectedProvider,
                        isExpanded: true,
                        dropdownColor: colors.surfaceElevated,
                        decoration: buildDeco(
                          'Motor de IA',
                          'Selecione o provedor',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'gemini',
                            child: Text('Google Gemini API v1beta (DEV)'),
                          ),
                          DropdownMenuItem(
                            value: 'openai_compatible',
                            child: Text(
                              'Gateway OpenAI-Compatível / Proxy LLM (DEV)',
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'copilot',
                            child: Text(
                              'Microsoft Copilot Studio + MCP (Produção)',
                            ),
                          ),
                        ],
                        onChanged: status.allowDevConfig
                            ? (val) {
                                if (val == null) return;
                                setDialogState(() {
                                  selectedProvider = val;
                                  if (val == 'gemini') {
                                    defaultModelController.text =
                                        'gemini-3-flash-preview';
                                  } else if (val == 'copilot') {
                                    defaultModelController.text =
                                        'copilot-studio-agent';
                                  } else if (defaultModelController.text
                                      .startsWith('gemini-')) {
                                    defaultModelController.text =
                                        'nvidia/nemotron-3.5-lightning-30b-a3b';
                                  }
                                });
                              }
                            : null,
                      ),
                      const SizedBox(height: 12),
                      if (selectedProvider == 'gemini') ...[
                        TextField(
                          controller: apiKeyController,
                          obscureText: true,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Chave Google AI Studio (opcional se já salva)',
                            'Cole a chave AIza... para atualizar no servidor DEV',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: defaultModelController,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Modelo Padrão Gemini',
                            'Ex.: gemini-3-flash-preview ou gemini-2.5-flash',
                          ),
                        ),
                      ] else if (selectedProvider == 'openai_compatible') ...[
                        TextField(
                          controller: apiKeyController,
                          obscureText: true,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'API Key do Proxy / OpenAI / NVIDIA (opcional se já salva)',
                            'Cole gsk-..., nvapi-... ou sk-... para atualizar',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: baseUrlController,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Base URL (opcional)',
                            'Ex.: https://integrate.api.nvidia.com/v1',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: defaultModelController,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Modelo Padrão',
                            'Ex.: nvidia/nemotron-3.5-lightning-30b-a3b ou gpt-5-mini',
                          ),
                        ),
                      ] else ...[
                        TextField(
                          controller: copilotEndpointController,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Copilot Token Endpoint (Direct Line v3.0)',
                            'URL do Token Endpoint do Agente no Copilot Studio',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: apiKeyController,
                          obscureText: true,
                          enabled: status.allowDevConfig,
                          decoration: buildDeco(
                            'Direct Line Secret (alternativa ao Token Endpoint)',
                            'Segredo Direct Line do canal Web/Custom',
                          ),
                        ),
                      ],
                      if (errorMsg != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          errorMsg!,
                          style:
                              Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                    color: colors.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.pop(dialogContext),
                  child: Text(
                    'Fechar',
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ),
                if (status.allowDevConfig)
                  FilledButton.icon(
                    onPressed: isSaving
                        ? null
                        : () async {
                            setDialogState(() {
                              isSaving = true;
                              errorMsg = null;
                            });
                            try {
                              final next =
                                  await _gatewayService.updateDevConfig(
                                provider: selectedProvider,
                                apiKey: apiKeyController.text,
                                baseUrl: baseUrlController.text,
                                defaultModel: defaultModelController.text,
                                copilotTokenEndpoint:
                                    copilotEndpointController.text,
                              );
                              if (!mounted) return;
                              setState(() => _gatewayStatus = next);
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }
                            } catch (e) {
                              setDialogState(() {
                                isSaving = false;
                                errorMsg = e
                                    .toString()
                                    .replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    icon: isSaving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check, size: 16),
                    label: const Text('Aplicar no Servidor DEV'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _duplicateAssistant(AiAssistantConfig assistant) {
    final now = DateTime.now();
    const uuid = Uuid();
    final duplicate = assistant.copyWith(
      id: uuid.v4(),
      name: 'Cópia de ${assistant.name}',
      createdAt: now,
      updatedAt: now,
    );

    _repository.save(duplicate).then((_) => _loadData());
  }

  void _confirmDelete(AiAssistantConfig assistant) {
    final colors = context.tfColors;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.surfaceElevated,
        title: Text(
          'Excluir Assistente',
          style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
        ),
        content: Text(
          'Deseja excluir o assistente "${assistant.name}"? Esta ação não pode ser desfeita.',
          style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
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
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: colors.dangerForeground,
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              _repository.delete(assistant.id).then((_) => _loadData());
            },
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final status = _gatewayStatus;
    final isReady = status != null && status.online && status.configured;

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
        title: Row(
          children: [
            Icon(Icons.smart_toy_outlined, size: 20, color: colors.primary),
            const SizedBox(width: 8),
            Text(
              'Central de Assistentes IA',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: OutlinedButton.icon(
              onPressed: () async {
                await showDialog<void>(
                  context: context,
                  builder: (_) => UserMemoryDialog(
                    gatewayService: _gatewayService,
                    onFactsCountChanged: (_) => _loadData(),
                  ),
                );
              },
              icon: Icon(
                Icons.psychology_alt_outlined,
                size: 16,
                color: colors.primary,
              ),
              label: Text(
                'Memória (${status?.memoryFactsCount ?? 0})',
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surfaceSecondary,
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: _openProviderConfigDialog,
              icon: Icon(
                isReady ? Icons.verified_outlined : Icons.settings_ethernet,
                size: 16,
                color: isReady ? colors.success : colors.warning,
              ),
              label: Text(
                status == null
                    ? 'Verificando Gateway...'
                    : status.online
                        ? '${status.providerLabel} · ${status.toolsAvailable.length} tools'
                        : 'Gateway IA Offline (Configurar)',
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surfaceSecondary,
                foregroundColor: colors.textPrimary,
                side: BorderSide(
                  color: isReady ? colors.success : colors.borderStrong,
                ),
                textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (status != null)
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: status.online
                          ? colors.surface
                          : colors.warningBackground,
                      border: Border(
                        bottom: BorderSide(color: colors.borderDefault),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          status.online
                              ? Icons.bolt_outlined
                              : Icons.warning_amber_rounded,
                          size: 15,
                          color: status.online ? colors.success : colors.warning,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            status.online
                                ? 'Escopo do usuário: ${status.userScope?.displayLabel ?? _gatewayService.fallbackLocalScopeLabel} · Modelo: ${status.defaultModel}'
                                : (status.errorMessage ??
                                    'Gateway IA indisponível.'),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    color: colors.textPrimary,
                                  ),
                          decoration: InputDecoration(
                            hintText:
                                'Pesquisar assistentes por nome ou função...',
                            hintStyle:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: colors.textMuted,
                                    ),
                            prefixIcon: Icon(
                              Icons.search,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: colors.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              borderSide:
                                  BorderSide(color: colors.borderDefault),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              borderSide:
                                  BorderSide(color: colors.borderDefault),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Novo Assistente'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(TFRadius.r8),
                          ),
                        ),
                        onPressed: () async {
                          final result = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => AiAssistantEditorScreen(
                                repository: _repository,
                                gatewayService: _gatewayService,
                                availableModels: _gatewayStatus?.models,
                                providerLabel: _gatewayStatus?.providerLabel,
                              ),
                            ),
                          );
                          if (result == true) {
                            _loadData();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _filteredAssistants.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.smart_toy_outlined,
                                size: 44,
                                color: colors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _searchController.text.trim().isEmpty
                                    ? 'Nenhum assistente cadastrado.'
                                    : 'Nenhum assistente correspondente à busca.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 460,
                            mainAxisExtent: 226,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          itemCount: _filteredAssistants.length,
                          itemBuilder: (context, index) {
                            final assistant = _filteredAssistants[index];
                            return AiAssistantCard(
                              assistant: assistant,
                              onEdit: () async {
                                final result = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        AiAssistantEditorScreen(
                                      assistant: assistant,
                                      repository: _repository,
                                      gatewayService: _gatewayService,
                                      availableModels: _gatewayStatus?.models,
                                      providerLabel:
                                          _gatewayStatus?.providerLabel,
                                    ),
                                  ),
                                );
                                if (result == true) {
                                  _loadData();
                                }
                              },
                              onTest: () {
                                Navigator.push<void>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => AiAssistantTestScreen(
                                      assistant: assistant,
                                      gatewayService: _gatewayService,
                                      gatewayStatus: _gatewayStatus,
                                    ),
                                  ),
                                );
                              },
                              onDuplicate: () => _duplicateAssistant(assistant),
                              onDelete: () => _confirmDelete(assistant),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
