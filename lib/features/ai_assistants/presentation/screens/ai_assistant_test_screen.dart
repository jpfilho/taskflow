import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../data/services/taskflow_ai_gateway_service.dart';
import '../../domain/models/ai_assistant_config.dart';
import '../widgets/ai_chart_widget.dart';
import '../widgets/ai_media_gallery_widget.dart';
import '../widgets/user_memory_dialog.dart';

class _ChatMessageItem {
  final String role;
  String content;
  List<String> toolsUsed;
  String? modelUsed;

  _ChatMessageItem({
    required this.role,
    required this.content,
    List<String>? toolsUsed,
  }) : toolsUsed = toolsUsed ?? [];
}

class AiAssistantTestScreen extends StatefulWidget {
  final AiAssistantConfig assistant;
  final TaskflowAiGatewayService? gatewayService;
  final AiGatewayStatus? gatewayStatus;
  final ImageProvider Function(String url)? mediaImageProviderBuilder;

  const AiAssistantTestScreen({
    super.key,
    required this.assistant,
    this.gatewayService,
    this.gatewayStatus,
    this.mediaImageProviderBuilder,
  });

  @override
  State<AiAssistantTestScreen> createState() => _AiAssistantTestScreenState();
}

class _AiAssistantTestScreenState extends State<AiAssistantTestScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  late final TaskflowAiGatewayService _gatewayService;

  final List<_ChatMessageItem> _messages = [];
  AiGatewayStatus? _status;
  int _memoryFactsCount = 0;
  bool _isLoading = false;
  bool _isRestoringHistory = true;
  bool _showSystemPrompt = false;
  String _liveStreamStatus = '';

  static const List<String> _quickSuggestions = [
    'Gere um resumo operacional do meu escopo com gráfico das Notas SAP abertas por prioridade',
    'Mostre as fotos e imagens dos principais defeitos da sala 01K1',
    'Detalhe a Nota SAP 11506705 incluindo anexos e histórico do equipamento',
    'Quais SIs e ATs estão abertas nos meus centros de trabalho?',
  ];

  @override
  void initState() {
    super.initState();
    _gatewayService = widget.gatewayService ?? TaskflowAiGatewayService();
    _status = widget.gatewayStatus;
    _memoryFactsCount = widget.gatewayStatus?.memoryFactsCount ?? 0;
    _initializeStatusAndUserMemory();
  }

  Future<void> _initializeStatusAndUserMemory() async {
    final results = await Future.wait([
      _gatewayService.getStatus(),
      _gatewayService.getUserMemory(assistantId: widget.assistant.id),
    ]);
    if (!mounted) return;
    final nextStatus = results[0] as AiGatewayStatus;
    final memSnap = results[1] as AiUserMemorySnapshot;

    setState(() {
      _status = nextStatus;
      _memoryFactsCount = memSnap.facts.isNotEmpty
          ? memSnap.facts.length
          : nextStatus.memoryFactsCount;
      if (_messages.isEmpty && memSnap.conversation.isNotEmpty) {
        for (final saved in memSnap.conversation) {
          _messages.add(
            _ChatMessageItem(
              role: saved.role,
              content: saved.content,
              toolsUsed: List<String>.from(saved.toolsUsed),
            ),
          );
        }
      }
      _isRestoringHistory = false;
    });
    if (_messages.isNotEmpty) {
      _scrollToBottom();
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _clearConversation() async {
    setState(() => _messages.clear());
    await _gatewayService.clearAssistantConversation(widget.assistant.id);
  }

  Future<void> _openUserMemoryDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => UserMemoryDialog(
        gatewayService: _gatewayService,
        onFactsCountChanged: (count) {
          if (mounted) {
            setState(() => _memoryFactsCount = count);
          }
        },
      ),
    );
  }

  Future<void> _sendMessage([String? presetPrompt]) async {
    final text = (presetPrompt ?? _messageController.text).trim();
    if (text.isEmpty || _isLoading) return;

    final history = _messages
        .where((m) =>
            (m.role == 'user' || m.role == 'assistant') &&
            m.content.trim().isNotEmpty)
        .map((m) => <String, String>{
              'role': m.role,
              'content': m.content,
            })
        .toList();

    late final int assistantIdx;
    setState(() {
      _messages.add(_ChatMessageItem(role: 'user', content: text));
      assistantIdx = _messages.length;
      // Cria bolha do assistente imediatamente para escrita progressiva em tempo real
      _messages.add(_ChatMessageItem(role: 'assistant', content: ''));
      if (presetPrompt == null) {
        _messageController.clear();
      }
      _isLoading = true;
      _liveStreamStatus = 'Iniciando transmissão com o Gateway IA...';
    });

    _scrollToBottom();

    const operationalAndChartInstructions = '''
# FERRAMENTAS OPERACIONAIS (100% DA BASE), EVIDÊNCIAS VISUAIS (FOTOS/VÍDEOS), MEMÓRIA E GRÁFICOS
1. Todas as ferramentas já aplicam automaticamente o filtro de perfil do usuário logado (Regional, Divisão e Segmentos).
2. SEMPRE que o usuário perguntar rankings, totais, comparações ou "qual subestação / equipamento / sala / executor / divisão / mês tem mais..." (abertas, concluídas ou todas), acione OBRIGATORIAMENTE `analisar_agrupamento_operacional` (ou `resumo_operacional`), que varre 100% dos registros do escopo sem limite de 30 linhas! Use `consultar_*` apenas quando precisar listar exemplos individuais.
3. SEMPRE que o usuário pedir fotos, imagens, vídeos, anexos ou evidências visuais de defeitos (por sala, equipamento, subestação, número de nota ou palavra-chave do defeito), acione OBRIGATORIAMENTE `consultar_imagens_anexos_defeitos`! A interface do TaskFlow anexa e renderiza automaticamente a galeria interativa ao final da sua resposta: NUNCA crie blocos placeholder nem blocos de gráfico vazios para representar a galeria!
4. Quando o usuário pedir explicitamente para lembrar uma preferência, foco operacional, subestação ou formato de resposta, acione `salvar_memoria_usuario`.
5. Somente quando o usuário pedir um gráfico quantitativo com números reais (NUNCA com "data": [] vazio nem "type": "none"), insira um bloco cercado em linha própria iniciando com ```chart e JSON válido:
```chart
{
  "type": "bar",
  "title": "Título explicativo do gráfico",
  "data": [
    {"label": "Categoria A", "value": 15},
    {"label": "Categoria B", "value": 8}
  ]
}
```
Tipos suportados: "bar", "pie" ou "line". Escreva a análise textual fora do bloco de gráfico e não escreva crases triplas soltas no meio de frases.
''';

    final consolidatedSystemPrompt = [
      widget.assistant.systemPrompt,
      operationalAndChartInstructions,
    ].join('\n\n');

    final executedTools = <String>[];
    String? resolvedModel;
    String fullResponse = '';

    try {
      final stream = _gatewayService.generateEventsStream(
        assistantId: widget.assistant.id,
        systemPrompt: consolidatedSystemPrompt,
        userPrompt: text,
        modelName: widget.assistant.modelName,
        temperature: widget.assistant.temperature,
        maxTokens: widget.assistant.maxTokens,
        history: history,
      );

      await for (final event in stream) {
        if (!mounted) return;

        if (event.errorText != null && event.errorText!.isNotEmpty) {
          throw Exception(event.errorText);
        }

        if (event.statusText != null && event.statusText!.isNotEmpty) {
          setState(() => _liveStreamStatus = event.statusText!);
        }

        if (event.toolsUsed.isNotEmpty) {
          bool changed = false;
          for (final t in event.toolsUsed) {
            if (!executedTools.contains(t)) {
              executedTools.add(t);
              changed = true;
            }
          }
          if (changed) {
            if (executedTools.contains('salvar_memoria_usuario')) {
              _gatewayService.getUserMemory().then((snap) {
                if (mounted) {
                  setState(() => _memoryFactsCount = snap.facts.length);
                }
              });
            }
            setState(() {
              _messages[assistantIdx].toolsUsed =
                  List<String>.from(executedTools);
            });
          }
        }

        if (event.model != null && event.model!.isNotEmpty) {
          resolvedModel = event.model;
          _messages[assistantIdx].modelUsed = resolvedModel;
        }

        if (event.deltaText != null && event.deltaText!.isNotEmpty) {
          fullResponse += event.deltaText!;
          setState(() {
            _liveStreamStatus = '';
            _messages[assistantIdx].content = fullResponse;
            _messages[assistantIdx].toolsUsed =
                List<String>.from(executedTools);
          });
          _scrollToBottom();
        }
      }

      if (mounted && _messages[assistantIdx].content.trim().isEmpty) {
        setState(() {
          _messages[assistantIdx].content =
              'A IA concluiu a solicitação sem texto adicional.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      final cleanErr = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        if (fullResponse.isNotEmpty) {
          _messages[assistantIdx].content =
              '$fullResponse\n\nFalha na comunicação: $cleanErr';
        } else {
          _messages[assistantIdx] = _ChatMessageItem(
            role: 'error',
            content: cleanErr,
          );
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _liveStreamStatus = '';
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = _status;
    final scopeText = status?.userScope?.displayLabel ??
        _gatewayService.fallbackLocalScopeLabel;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.assistant.name,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
            ),
            Text(
              status != null && status.online
                  ? '${status.providerLabel} · Escopo: $scopeText'
                  : 'Escopo: $scopeText',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: OutlinedButton.icon(
              onPressed: _openUserMemoryDialog,
              icon: Icon(
                Icons.psychology_alt_outlined,
                size: 16,
                color: isDark ? colors.info : colors.primary,
              ),
              label: Text('Memória ($_memoryFactsCount)'),
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surfaceSecondary,
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                visualDensity: VisualDensity.compact,
                textStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Limpar Conversa deste Assistente',
            onPressed: _isLoading ? null : _clearConversation,
          ),
          IconButton(
            icon: Icon(
              _showSystemPrompt ? Icons.visibility : Icons.visibility_off,
            ),
            tooltip: 'Inspecionar Prompt do Sistema',
            onPressed: () {
              setState(() => _showSystemPrompt = !_showSystemPrompt);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (status != null)
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: status.online
                    ? colors.infoBackground
                    : colors.warningBackground,
                border: Border(
                  bottom: BorderSide(color: colors.borderDefault),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    status.online
                        ? Icons.verified_user_outlined
                        : Icons.cloud_off_outlined,
                    size: 15,
                    color: status.online ? colors.info : colors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.online
                          ? 'Filtro de perfil ativo ($scopeText) · Ferramentas Read-Only (${status.toolsAvailable.length}): ${status.toolsAvailable.map((t) => t.name).join(", ")}'
                          : (status.errorMessage ?? 'Gateway IA desconectado.'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          if (_showSystemPrompt)
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 170),
              margin: const EdgeInsets.all(10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: colors.borderDefault),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Prompt do Sistema Consolidado',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                      ),
                      InkWell(
                        onTap: () =>
                            setState(() => _showSystemPrompt = false),
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: SingleChildScrollView(
                      child: SelectableText(
                        widget.assistant.systemPrompt,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isRestoringHistory
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.forum_outlined,
                                  size: 44,
                                  color: colors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Converse com ${widget.assistant.name}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'As respostas são transmitidas em tempo real, respeitam seu escopo ($scopeText) e ficam salvas na memória exclusiva do seu usuário:',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: colors.textSecondary),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: _quickSuggestions.map((suggestion) {
                                    return ActionChip(
                                      avatar: Icon(
                                        Icons.bolt_outlined,
                                        size: 15,
                                        color: isDark
                                            ? colors.info
                                            : colors.primary,
                                      ),
                                      backgroundColor: colors.surface,
                                      side: BorderSide(
                                          color: colors.borderDefault),
                                      label: Text(
                                        suggestion,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontSize: 12,
                                              color: colors.textPrimary,
                                            ),
                                      ),
                                      onPressed: _isLoading
                                          ? null
                                          : () => _sendMessage(suggestion),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];
                          final isUser = msg.role == 'user';
                          final isError = msg.role == 'error';
                          final isLastActiveAssistant =
                              _isLoading && index == _messages.length - 1;

                          return Align(
                            alignment: isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.80,
                              ),
                              margin: const EdgeInsets.symmetric(vertical: 5),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: isUser
                                    ? colors.primary
                                    : (isError
                                        ? colors.dangerBackground
                                        : colors.surface),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(TFRadius.r12),
                                  topRight: const Radius.circular(TFRadius.r12),
                                  bottomLeft: isUser
                                      ? const Radius.circular(TFRadius.r12)
                                      : Radius.zero,
                                  bottomRight: isUser
                                      ? Radius.zero
                                      : const Radius.circular(TFRadius.r12),
                                ),
                                border: isUser
                                    ? null
                                    : Border.all(
                                        color: isError
                                            ? colors.danger
                                            : colors.borderDefault,
                                      ),
                              ),
                              child: isUser
                                  ? SelectableText(
                                      msg.content,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontSize: 13.5,
                                            color: colors.primaryForeground,
                                          ),
                                    )
                                  : _buildAssistantMessage(
                                      context,
                                      msg,
                                      isError,
                                      isLastActiveAssistant,
                                    ),
                            ),
                          );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.borderDefault)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13.5,
                          color: colors.textPrimary,
                        ),
                    decoration: InputDecoration(
                      hintText:
                          'Pergunte sobre dados do seu escopo, peça um gráfico ou diga "Lembre que..."',
                      hintStyle:
                          Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                      fillColor: colors.background,
                      filled: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r12),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r12),
                        borderSide: BorderSide(color: colors.borderDefault),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r12),
                        borderSide: BorderSide(
                          color: isDark ? colors.info : colors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _isLoading ? null : () => _sendMessage(),
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('Enviar'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TFRadius.r12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssistantMessage(
    BuildContext context,
    _ChatMessageItem msg,
    bool isError,
    bool isStreamingActive,
  ) {
    final theme = Theme.of(context);
    final colors = context.tfColors;

    if (isError) {
      return SelectableText(
        msg.content,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 13.5,
          color: colors.danger,
        ),
      );
    }

    final List<Widget> children = [];

    if (msg.toolsUsed.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: msg.toolsUsed.map((tool) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: BorderRadius.circular(TFRadius.r4),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.storage_outlined, size: 12, color: colors.info),
                    const SizedBox(width: 4),
                    Text(
                      'Tool: $tool',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      );
    }

    if (isStreamingActive &&
        (_liveStreamStatus.isNotEmpty || msg.content.isEmpty)) {
      children.add(
        Padding(
          padding: EdgeInsets.only(bottom: msg.content.isNotEmpty ? 8 : 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _liveStreamStatus.isNotEmpty
                      ? _liveStreamStatus
                      : 'Escrevendo resposta...',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final content = msg.content;
    // Exige cerca de bloco Markdown no inicio da linha (multiLine: true) para nunca confundir
    // mencoes inline como "O bloco ` ```chart ` acima" no meio de uma frase com abertura de bloco!
    final RegExp regExp = RegExp(
      r'^[ \t]*```(chart|media|gallery)[ \t]*\r?\n([\s\S]*?)^[ \t]*```[ \t]*(?=\r?\n|$)',
      multiLine: true,
    );

    int lastIndex = 0;
    for (final Match match in regExp.allMatches(content)) {
      if (match.start > lastIndex) {
        final textBefore = content.substring(lastIndex, match.start).trim();
        if (textBefore.isNotEmpty) {
          children.add(_buildMarkdownSegment(textBefore, theme, colors));
        }
      }

      final blockKind = (match.group(1) ?? '').toLowerCase();
      final blockPayload = match.group(2)?.trim() ?? '';
      if (blockPayload.isNotEmpty) {
        if (blockKind == 'chart') {
          children.add(AiChartWidget(jsonContent: blockPayload));
        } else {
          children.add(
            AiMediaGalleryWidget(
              jsonContent: blockPayload,
              gatewayBaseUrl: _gatewayService.gatewayBaseUrl,
              isStreaming: isStreamingActive,
              imageProviderBuilder: widget.mediaImageProviderBuilder,
            ),
          );
        }
      }

      lastIndex = match.end;
    }

    if (lastIndex < content.length) {
      String textAfter = content.substring(lastIndex).trim();
      // Se estiver transmitindo um bloco ```chart ou ```media no inicio da linha ainda sem fechamento ```, evita piscar JSON bruto na tela
      final unclosedMatch = RegExp(
        r'^[ \t]*```(chart|media|gallery)[ \t]*\r?\n[\s\S]*$',
        multiLine: true,
      ).firstMatch(textAfter);
      if (isStreamingActive && unclosedMatch != null) {
        final kind = (unclosedMatch.group(1) ?? '').toLowerCase();
        textAfter = textAfter.substring(0, unclosedMatch.start).trim();
        if (textAfter.isNotEmpty) {
          children.add(_buildMarkdownSegment(textAfter, theme, colors));
        }
        if (kind != 'chart') {
          children.add(
            AiMediaGalleryWidget(
              jsonContent: '',
              gatewayBaseUrl: _gatewayService.gatewayBaseUrl,
              isStreaming: true,
              imageProviderBuilder: widget.mediaImageProviderBuilder,
            ),
          );
        }
      } else if (textAfter.isNotEmpty) {
        children.add(_buildMarkdownSegment(textAfter, theme, colors));
      }
    }

    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildMarkdownSegment(
    String markdownText,
    ThemeData theme,
    TFSemanticColors colors,
  ) {
    return MarkdownBody(
      data: markdownText,
      selectable: true,
      styleSheet: _getMarkdownStyleSheet(theme, colors),
      onTapLink: (text, href, title) {
        if (href == null || href.trim().isEmpty) return;
        final uri = Uri.tryParse(href.trim());
        if (uri != null) {
          launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }

  MarkdownStyleSheet _getMarkdownStyleSheet(
    ThemeData theme,
    TFSemanticColors colors,
  ) {
    return MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: TextStyle(fontSize: 13.5, color: colors.textPrimary, height: 1.45),
      h1: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      h2: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      h3: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      strong: TextStyle(
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      listBullet: TextStyle(color: colors.textPrimary),
      tableBody: TextStyle(fontSize: 12.5, color: colors.textPrimary),
      tableHead: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      code: TextStyle(
        fontFamily: 'monospace',
        fontSize: 12,
        color: colors.textPrimary,
        backgroundColor: colors.surfaceSecondary,
      ),
    );
  }
}
