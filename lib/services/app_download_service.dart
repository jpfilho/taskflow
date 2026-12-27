import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/supabase_config.dart';

class AppDownloadService {
  AppDownloadService._();
  static final AppDownloadService instance = AppDownloadService._();

  static const String currentMobileReleaseTag = '73';
  static const String _env = String.fromEnvironment('ENVIRONMENT', defaultValue: '');

  static const String _keyAndroidUrl = 'mobile_download_android_url';
  static const String _keyIosUrl = 'mobile_download_ios_url';
  static const String _keyIpaUrl = 'mobile_download_ipa_url';

  static bool get _isProductionRuntime {
    if (_env == 'production' || _env == 'prod') return true;
    if (_env == 'dev') return false;
    if (kIsWeb) {
      return Uri.base.host.contains('10.140.50.12');
    }
    return kReleaseMode;
  }

  // URL padrão de APK: em Produção aponta para o download direto do Nginx (:8085/downloads/taskflow.apk)
  // publicado atomicamente junto com o release; em DEV mantém o bucket público do Supabase Storage.
  static String get defaultAndroidUrl {
    final proxyOrigin = SupabaseConfig.activeProxyOrigin;
    if (proxyOrigin != null) {
      return '$proxyOrigin/downloads/taskflow.apk?v=$currentMobileReleaseTag';
    }
    if (_isProductionRuntime) {
      return 'http://10.140.50.12:8085/downloads/taskflow.apk?v=$currentMobileReleaseTag';
    }
    final base = SupabaseConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$base/storage/v1/object/public/anexos-tarefas/downloads/taskflow.apk?v=$currentMobileReleaseTag';
  }

  // URL padrão de IPA hospedado no Supabase Storage do próprio projeto (bucket anexos-tarefas)
  static String get defaultIpaUrl {
    final base = SupabaseConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$base/storage/v1/object/public/anexos-tarefas/downloads/taskflow.ipa?v=$currentMobileReleaseTag';
  }

  // URL padrão de instalação iOS (TestFlight Público Oficial)
  static const String defaultIosUrl = 'https://testflight.apple.com/join/6AGWTTYj';

  Future<String> getAndroidUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_keyAndroidUrl);
      if (saved == null ||
          saved.trim().isEmpty ||
          saved.contains('/downloads/taskflow.apk')) {
        return defaultAndroidUrl;
      }
      return saved;
    } catch (_) {
      return defaultAndroidUrl;
    }
  }

  Future<String> getIpaUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyIpaUrl) ?? defaultIpaUrl;
    } catch (_) {
      return defaultIpaUrl;
    }
  }

  Future<String> getIosUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyIosUrl) ?? defaultIosUrl;
    } catch (_) {
      return defaultIosUrl;
    }
  }

  Future<void> setUrls({String? androidUrl, String? ipaUrl, String? iosUrl}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (androidUrl != null && androidUrl.trim().isNotEmpty) {
        await prefs.setString(_keyAndroidUrl, androidUrl.trim());
      }
      if (ipaUrl != null && ipaUrl.trim().isNotEmpty) {
        await prefs.setString(_keyIpaUrl, ipaUrl.trim());
      }
      if (iosUrl != null && iosUrl.trim().isNotEmpty) {
        await prefs.setString(_keyIosUrl, iosUrl.trim());
      }
    } catch (e) {
      // Ignora erro de persistência
    }
  }

  Future<bool> downloadAndroid() async {
    final url = await getAndroidUrl();
    final uri = Uri.parse(url);
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> downloadIpa() async {
    final url = await getIpaUrl();
    final uri = Uri.parse(url);
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> openIosInstall() async {
    final url = await getIosUrl();
    final uri = Uri.parse(url);
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
