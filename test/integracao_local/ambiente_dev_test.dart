import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/config/supabase_config.dart';

void main() {
  test('a configuração explícita seleciona os serviços documentados de DEV', () {
    expect(const String.fromEnvironment('ENVIRONMENT'), 'dev');
    // Testa só a seleção do ambiente. Nenhum cliente faz requisições.
    final supabase = Uri.tryParse(SupabaseConfig.supabaseUrl);
    final api = Uri.tryParse(SupabaseConfig.apiBaseUrl);
    const hostDev = '212.85.0.249';
    expect(supabase?.host == hostDev, isTrue,
      reason:'o host efetivo do Supabase deve corresponder ao DEV documentado');
    expect(api?.host == hostDev, isTrue,
      reason:'o host efetivo da API deve corresponder ao DEV documentado');
  });
}
