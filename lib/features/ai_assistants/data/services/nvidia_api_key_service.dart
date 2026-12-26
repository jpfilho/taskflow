import 'taskflow_ai_gateway_service.dart';

/// Servico legado neutralizado por seguranca:
/// chaves de IA nao sao mais lidas nem gravadas na tabela publica `ai_configs` pelo frontend.
/// Consulta apenas metadados mascarados do Gateway backend.
class NvidiaApiKeyService {
  static final NvidiaApiKeyService _instance = NvidiaApiKeyService._internal();
  factory NvidiaApiKeyService() => _instance;
  NvidiaApiKeyService._internal();

  final TaskflowAiGatewayService _gateway = TaskflowAiGatewayService();

  bool isEnvApiKey() => true;

  Future<bool> hasApiKey() async {
    final status = await _gateway.getStatus();
    return status.online && status.configured;
  }

  Future<String> getMaskedApiKey() async {
    final status = await _gateway.getStatus();
    return status.maskedKey;
  }
}
