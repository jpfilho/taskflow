import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/config/supabase_config.dart';

void main() {
  group('SupabaseConfig - Proxy Reverso Autorizado', () {
    const proxyHttpHomolog = 'http://10.128.1.219:8085';
    const proxyHttpsIp = 'https://10.128.1.219';
    const proxyFqdn = 'https://taskflow.empresa.com.br';
    const multiProxyConfig = '$proxyHttpHomolog, $proxyHttpsIp, $proxyFqdn';

    test('normaliza origens explícitas de proxy (http://10.128.1.219:8085 e https://)', () {
      expect(
        SupabaseConfig.normalizeProxyOrigin('http://10.128.1.219:8085/'),
        equals('http://10.128.1.219:8085'),
      );
      expect(
        SupabaseConfig.normalizeProxyOrigin('https://TaskFlow.Empresa.com.br:443/'),
        equals('https://taskflow.empresa.com.br'),
      );
      expect(
        SupabaseConfig.normalizeProxyOrigin('https://10.128.1.219:8443/'),
        equals('https://10.128.1.219:8443'),
      );
    });

    test('rejeita origens malformadas, com caminho, query, credenciais ou protocolo inválido', () {
      expect(SupabaseConfig.normalizeProxyOrigin('ftp://taskflow.empresa.com.br'), isNull);
      expect(SupabaseConfig.normalizeProxyOrigin('http://10.128.1.219:8085/app'), isNull);
      expect(SupabaseConfig.normalizeProxyOrigin('https://taskflow.empresa.com.br?x=1'), isNull);
      expect(SupabaseConfig.normalizeProxyOrigin('https://user@taskflow.empresa.com.br'), isNull);
      expect(SupabaseConfig.normalizeProxyOrigin(''), isNull);
    });

    test('http://10.128.1.219:8085 autorizado tem precedência sobre ENVIRONMENT=production no Web', () {
      final browserUri = Uri.parse('http://10.128.1.219:8085/#/home');

      final supabaseUrl = SupabaseConfig.resolveSupabaseUrl(
        isWeb: true,
        isReleaseMode: true,
        currentUri: browserUri,
        environment: 'production',
        proxyOriginConfig: multiProxyConfig,
      );
      final apiUrl = SupabaseConfig.resolveApiBaseUrl(
        isWeb: true,
        isReleaseMode: true,
        currentUri: browserUri,
        environment: 'production',
        proxyOriginConfig: multiProxyConfig,
      );

      expect(supabaseUrl, equals('http://10.128.1.219:8085'));
      expect(apiUrl, equals('http://10.128.1.219:8085/node-api'));
    });

    test('origem HTTPS definitiva também funciona na mesma lista de origens autorizadas', () {
      final browserUri = Uri.parse('https://10.128.1.219/');

      expect(
        SupabaseConfig.resolveSupabaseUrl(
          isWeb: true,
          isReleaseMode: true,
          currentUri: browserUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('https://10.128.1.219'),
      );
      expect(
        SupabaseConfig.resolveApiBaseUrl(
          isWeb: true,
          isReleaseMode: true,
          currentUri: browserUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('https://10.128.1.219/node-api'),
      );
    });

    test('não adota indiscriminadamente origem ou porta diferente da autorizada (ex.: :8080 ou outro host)', () {
      for (final untrusted in [
        Uri.parse('http://10.128.1.219:8080/'),
        Uri.parse('http://10.128.1.219/'),
        Uri.parse('https://outro-host.empresa.com.br/'),
      ]) {
        expect(
          SupabaseConfig.resolveSupabaseUrl(
            isWeb: true,
            isReleaseMode: true,
            currentUri: untrusted,
            environment: 'production',
            proxyOriginConfig: multiProxyConfig,
          ),
          equals('http://10.140.50.12:8000'),
        );
        expect(
          SupabaseConfig.resolveApiBaseUrl(
            isWeb: true,
            isReleaseMode: true,
            currentUri: untrusted,
            environment: 'production',
            proxyOriginConfig: multiProxyConfig,
          ),
          equals('http://10.140.50.12:3001'),
        );
      }
    });

    test('preserva acesso direto de produção (http://10.140.50.12:8085) no mesmo build', () {
      final directProdUri = Uri.parse('http://10.140.50.12:8085/');

      expect(
        SupabaseConfig.resolveSupabaseUrl(
          isWeb: true,
          isReleaseMode: true,
          currentUri: directProdUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('http://10.140.50.12:8000'),
      );
      expect(
        SupabaseConfig.resolveApiBaseUrl(
          isWeb: true,
          isReleaseMode: true,
          currentUri: directProdUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('http://10.140.50.12:3001'),
      );
    });

    test('preserva integralmente aplicativos mobile/desktop (isWeb == false)', () {
      final anyUri = Uri.parse('http://10.128.1.219:8085/');

      expect(
        SupabaseConfig.resolveSupabaseUrl(
          isWeb: false,
          isReleaseMode: true,
          currentUri: anyUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('http://10.140.50.12:8000'),
      );
      expect(
        SupabaseConfig.resolveApiBaseUrl(
          isWeb: false,
          isReleaseMode: true,
          currentUri: anyUri,
          environment: 'production',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals('http://10.140.50.12:3001'),
      );
    });

    test('reescreve bidirecionalmente URLs persistidas do Supabase Storage com http://10.128.1.219:8085', () {
      const storedInternalSigned =
          'http://10.140.50.12:8000/storage/v1/object/sign/documents/laudo.pdf?token=eyJ123';
      const storedProxyPublic =
          'http://10.128.1.219:8085/storage/v1/object/public/demandas/foto.jpg';

      expect(
        SupabaseConfig.normalizeStorageUrl(
          storedInternalSigned,
          targetSupabaseBaseUrl: proxyHttpHomolog,
          proxyOriginConfig: multiProxyConfig,
        ),
        equals(
          'http://10.128.1.219:8085/storage/v1/object/sign/documents/laudo.pdf?token=eyJ123',
        ),
      );

      expect(
        SupabaseConfig.normalizeStorageUrl(
          storedProxyPublic,
          targetSupabaseBaseUrl: 'http://10.140.50.12:8000',
          proxyOriginConfig: multiProxyConfig,
        ),
        equals(
          'http://10.140.50.12:8000/storage/v1/object/public/demandas/foto.jpg',
        ),
      );
    });
  });
}
