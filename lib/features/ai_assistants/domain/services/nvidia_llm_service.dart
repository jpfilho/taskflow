import '../../data/services/taskflow_ai_gateway_service.dart';
import 'llm_provider.dart';

/// Adaptador legado mantido apenas para compatibilidade interna:
/// delega todas as chamadas ao [TaskflowAiGatewayService] no servidor backend,
/// evitando bloqueios de CORS no Flutter Web e exposicao de chaves no cliente.
class NvidiaLlmService implements LlmProvider {
  final TaskflowAiGatewayService _gateway = TaskflowAiGatewayService();

  @override
  Future<String> generateResponse({
    required String systemPrompt,
    required String userPrompt,
    required String modelName,
    double temperature = 0.3,
    int maxTokens = 4096,
    List<Map<String, String>>? history,
  }) {
    return _gateway.generateResponse(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      modelName: modelName,
      temperature: temperature,
      maxTokens: maxTokens,
      history: history,
    );
  }

  @override
  Stream<String> generateResponseStream({
    required String systemPrompt,
    required String userPrompt,
    required String modelName,
    double temperature = 0.3,
    int maxTokens = 4096,
    List<Map<String, String>>? history,
  }) {
    return _gateway.generateResponseStream(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      modelName: modelName,
      temperature: temperature,
      maxTokens: maxTokens,
      history: history,
    );
  }
}
