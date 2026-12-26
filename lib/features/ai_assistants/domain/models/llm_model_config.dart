class LlmModelConfig {
  final String provider;
  final String name;
  final String label;
  final String description;
  final bool enabled;

  const LlmModelConfig({
    required this.provider,
    required this.name,
    required this.label,
    required this.description,
    this.enabled = true,
  });

  factory LlmModelConfig.fromJson(Map<String, dynamic> json) {
    return LlmModelConfig(
      provider: json['provider']?.toString() ?? 'gateway',
      name: json['name']?.toString() ?? 'gemini-3-flash-preview',
      label: json['label']?.toString() ?? json['name']?.toString() ?? 'Modelo Padrão',
      description: json['description']?.toString() ?? '',
      enabled: json['enabled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'name': name,
        'label': label,
        'description': description,
        'enabled': enabled,
      };
}

const List<LlmModelConfig> defaultGatewayModels = [
  LlmModelConfig(
    provider: 'gemini',
    name: 'gemini-3-flash-preview',
    label: 'Google Gemini 3 Flash (Recomendado DEV)',
    description:
        'Modelo rápido de última geração do Google (1M tokens) com Function Calling determinista e gráficos.',
  ),
  LlmModelConfig(
    provider: 'gemini',
    name: 'gemini-3-pro-preview',
    label: 'Google Gemini 3 Pro (Análise Profunda)',
    description:
        'Raciocínio avançado para diagnóstico técnico SAP, correlação de histórico e relatórios executivos.',
  ),
  LlmModelConfig(
    provider: 'gemini',
    name: 'gemini-2.5-flash',
    label: 'Google Gemini 2.5 Flash (Compatibilidade)',
    description: 'Alternativa estável para chaves do Google AI Studio com cota padrão.',
  ),
  LlmModelConfig(
    provider: 'openai_compatible',
    name: 'nvidia/nemotron-3.5-lightning-30b-a3b',
    label: 'Nemotron 3.5 Lightning 30B (Gateway DEV + Tools)',
    description:
        'Baixa latência e alta precisão em Function Calling para consultas SAP, Tarefas, ATs e SIs.',
  ),
  LlmModelConfig(
    provider: 'openai_compatible',
    name: 'nvidia/nemotron-3-nano-omni-30b-a3b-reasoning',
    label: 'Nemotron 3 Reasoning 30B (Gateway DEV)',
    description: 'Raciocínio estruturado passo a passo com suporte a ferramentas operacionais.',
  ),
  LlmModelConfig(
    provider: 'openai_compatible',
    name: 'gpt-5-mini',
    label: 'GPT-5 Mini (Proxy OpenAI / Compatível)',
    description: 'Modelo rápido via endpoint OpenAI Chat Completions ou proxy corporativo.',
  ),
  LlmModelConfig(
    provider: 'copilot',
    name: 'copilot-studio-agent',
    label: 'Microsoft Copilot Studio (Produção Corporativa)',
    description:
        'Agente corporativo homologado no Microsoft 365 conectado às ferramentas MCP do TaskFlow.',
  ),
];

/// Mantido por compatibilidade com referências antigas.
const List<LlmModelConfig> availableNvidiaModels = defaultGatewayModels;
