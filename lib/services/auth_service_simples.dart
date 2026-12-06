import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/supabase_config.dart';
import 'usuario_service.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_cache_service.dart';
import '../features/apoios_operacionais/data/services/apoios_auth_session_service.dart';

// Classe simples para simular AuthResponse
class AuthResponse {
  final Usuario? usuario;
  final bool sucesso;
  final String? erro;

  AuthResponse({
    this.usuario,
    this.sucesso = false,
    this.erro,
  });
}

class AuthServiceSimples {
  static final AuthServiceSimples _instance = AuthServiceSimples._internal();
  factory AuthServiceSimples() => _instance;
  AuthServiceSimples._internal();

  final UsuarioService _usuarioService = UsuarioService();
  Usuario? _usuarioAtual;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  final AuthCacheService _authCache = AuthCacheService();

  static const String _sessionEmailKey = 'session_email';

  // Obter usuário atual
  Usuario? get currentUser => _usuarioAtual;

  /// Recarrega o usuário atual do backend (com perfil: regionais, divisões, segmentos).
  /// Útil quando a aba Frota ou outras telas dependem de regionalIds/segmentoIds atualizados.
  Future<Usuario?> refreshCurrentUser() async {
    if (_usuarioAtual?.id == null) return _usuarioAtual;
    try {
      final usuario = await _usuarioService.obterUsuarioPorId(_usuarioAtual!.id!);
      if (usuario != null) {
        _usuarioAtual = usuario;
        await _authCache.saveUser(usuario);
        return usuario;
      }
    } catch (e) {
      // Manter usuário atual em caso de erro (ex.: offline)
    }
    return _usuarioAtual;
  }

  // Verificar se está autenticado
  bool get isAuthenticated => _usuarioAtual != null;

  // Fazer login com email e senha
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final usuario = await _usuarioService.fazerLogin(
        email: email,
        senha: password,
      );

      if (usuario == null) {
        return AuthResponse(
          sucesso: false,
          erro: 'Email ou senha incorretos',
        );
      }

      _usuarioAtual = usuario;
      await _saveSession(usuario);
      await _authCache.saveUser(usuario);
      // Garantir credencial local para login offline
      await _usuarioService.salvarUsuarioLocalComSenha(usuario, password);
      // Obter token assinado para o gateway de Apoios Operacionais (sem bloquear login se offline)
      final apoiosAuth = ApoiosAuthSessionService();
      final okApoios = await apoiosAuth.authenticateWithPassword(
        email: email,
        password: password,
      );
      if (!okApoios && !apoiosAuth.hasValidToken) {
        await apoiosAuth.exchangeSupabaseSession();
      }
      return AuthResponse(
        usuario: usuario,
        sucesso: true,
      );
    } catch (e) {
      return AuthResponse(
        sucesso: false,
        erro: e.toString(),
      );
    }
  }

  /// Fazer login com credenciais do Active Directory (Rede Chesf)
  Future<AuthResponse> signInWithAD({
    required String username,
    required String password,
  }) async {
    try {
      final url = Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/ad-login');
      final payload = jsonEncode({
        'username': username.trim(),
        'password': password,
      });

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: payload,
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception(
            'Tempo limite ao contatar o servidor de autenticação de rede. Verifique se o backend está acessível.',
          );
        },
      );

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode != 200 || data['ok'] != true) {
        return AuthResponse(
          sucesso: false,
          erro: data['error'] as String? ?? 'Credenciais de rede inválidas ou erro no AD.',
        );
      }

      final userData = data['usuario'] as Map<String, dynamic>;
      final usuarioBase = Usuario.fromMap(userData);

      // Carregar perfil completo (regionais, divisões, segmentos)
      Usuario usuarioCompleto = usuarioBase;
      if (usuarioBase.id != null) {
        try {
          final perfilCarregado = await _usuarioService.obterUsuarioPorId(usuarioBase.id!);
          if (perfilCarregado != null) {
            usuarioCompleto = perfilCarregado;
          }
        } catch (_) {}
      }

      _usuarioAtual = usuarioCompleto;
      await _saveSession(usuarioCompleto);
      await _authCache.saveUser(usuarioCompleto);
      // Salva no banco local para permitir sessões offline
      await _usuarioService.salvarUsuarioLocalComSenha(usuarioCompleto, password);

      final apoiosToken = data['apoiosToken']?.toString();
      if (apoiosToken != null &&
          apoiosToken.isNotEmpty &&
          usuarioCompleto.id != null) {
        await ApoiosAuthSessionService().setToken(
          usuarioId: usuarioCompleto.id!,
          token: apoiosToken,
        );
      }

      return AuthResponse(
        usuario: usuarioCompleto,
        sucesso: true,
      );
    } catch (e) {
      return AuthResponse(
        sucesso: false,
        erro: 'Erro ao autenticar com a rede Chesf: $e',
      );
    }
  }

  // Registrar novo usuário
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? nome,
  }) async {
    try {
      // Verificar se o usuário já existe
      final usuarioExistente = await _usuarioService.obterUsuarioPorEmail(email);
      if (usuarioExistente != null) {
        return AuthResponse(
          sucesso: false,
          erro: 'Este email já está cadastrado',
        );
      }

      // Criar novo usuário
      final usuario = await _usuarioService.criarUsuario(
        email: email,
        senha: password,
        nome: nome,
      );

      // Fazer login automaticamente após cadastro
      _usuarioAtual = usuario;
      await _saveSession(usuario);
      await _authCache.saveUser(usuario);
      await _usuarioService.salvarUsuarioLocalComSenha(usuario, password);
      return AuthResponse(
        usuario: usuario,
        sucesso: true,
      );
    } catch (e) {
      return AuthResponse(
        sucesso: false,
        erro: e.toString(),
      );
    }
  }

  // Fazer logout
  Future<void> signOut() async {
    final prevUserId = _usuarioAtual?.id;
    _usuarioAtual = null;
    await _clearSession();
    await _authCache.clear();
    await ApoiosAuthSessionService().clearSession(usuarioId: prevUserId);
  }

  /// Atualizar usuário atual (usado após atualizar perfil).
  /// Também persiste no cache para que, ao reabrir o app ou restaurar sessão, o perfil atualizado seja usado.
  Future<void> atualizarUsuarioAtual(Usuario usuario) async {
    _usuarioAtual = usuario;
    await _authCache.saveUser(usuario);
  }

  // Obter nome do usuário
  String? getUserName() {
    return _usuarioAtual?.nome ?? _usuarioAtual?.email.split('@').first;
  }

  // Obter email do usuário
  String? getUserEmail() {
    return _usuarioAtual?.email;
  }

  // Redefinir senha (implementação simples - sem envio de email)
  Future<void> resetPassword(String email) async {
    // Por enquanto, apenas verificar se o usuário existe
    // Em produção, você pode implementar envio de email ou token de redefinição
    final usuario = await _usuarioService.obterUsuarioPorEmail(email);
    if (usuario == null) {
      throw Exception('Usuário não encontrado');
    }
    // Em produção, aqui você enviaria um email com link de redefinição
    // Por enquanto, apenas retorna sucesso (o usuário precisará alterar manualmente no banco)
  }

  /// Login com Azure AD (via email já autenticado pela Microsoft).
  /// Se o usuário não existir, cria um cadastro básico (sem senha) e retorna logado.
  Future<AuthResponse> signInWithAzureEmail({
    required String email,
    String? nome,
  }) async {
    try {
      final emailLower = email.toLowerCase().trim();
      if (emailLower.isEmpty) {
        return AuthResponse(sucesso: false, erro: 'Informe o email corporativo');
      }

      // Tenta localizar usuário
      final existente = await _usuarioService.obterUsuarioPorEmail(emailLower);
      if (existente != null) {
        _usuarioAtual = existente;
        await _saveSession(existente);
        await _authCache.saveUser(existente);
        await _restaurarSessaoApoios(existente);
        return AuthResponse(usuario: existente, sucesso: true);
      }

      // Cria usuário com senha aleatória (não usada neste fluxo)
      final randomPass = const Uuid().v4();
      final novo = await _usuarioService.criarUsuario(
        email: emailLower,
        senha: randomPass,
        nome: nome,
      );
      _usuarioAtual = novo;
      await _saveSession(novo);
      await _authCache.saveUser(novo);
      await _restaurarSessaoApoios(novo);
      return AuthResponse(usuario: novo, sucesso: true);
    } catch (e) {
      return AuthResponse(sucesso: false, erro: e.toString());
    }
  }

  // Persistência simples de sessão (email) para restaurar login
  Future<void> _saveSession(Usuario usuario) async {
    final email = usuario.email;
    // Tenta secure storage (mobile/https) e também shared_preferences (web/http)
    try {
      await _secureStorage.write(key: _sessionEmailKey, value: email);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionEmailKey, email);
    } catch (_) {}
  }

  Future<String?> _readSavedSessionEmail() async {
    String? email;
    try {
      email = await _secureStorage.read(key: _sessionEmailKey);
    } catch (_) {
      email = null;
    }
    if (email != null && email.isNotEmpty) return email;
    try {
      final prefs = await SharedPreferences.getInstance();
      email = prefs.getString(_sessionEmailKey);
    } catch (_) {
      email = null;
    }
    return email;
  }

  Future<void> _clearSession() async {
    try {
      await _secureStorage.delete(key: _sessionEmailKey);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionEmailKey);
    } catch (_) {}
  }

  Future<void> _restaurarSessaoApoios(Usuario usuario) async {
    final apoiosAuth = ApoiosAuthSessionService();
    if (usuario.id != null && usuario.id!.isNotEmpty) {
      await apoiosAuth.restoreTokenForUser(usuario.id!);
    }
    if (!apoiosAuth.hasValidToken) {
      await apoiosAuth.exchangeSupabaseSession();
    }
  }

  Future<bool> restoreSession() async {
    try {
      // 1) Tentar cache seguro (não depende de rede)
      final cached = await _authCache.loadUser();
      if (cached != null) {
        _usuarioAtual = cached;
        await _restaurarSessaoApoios(cached);
        return true;
      }

      // 2) Tentar email salvo
      final savedEmail = await _readSavedSessionEmail();
      if (savedEmail == null || savedEmail.isEmpty) return false;

      // 2a) Buscar local (offline-first)
      final localUser = await _usuarioService.obterUsuarioLocalPorEmail(savedEmail);
      if (localUser != null) {
        _usuarioAtual = localUser;
        await _authCache.saveUser(localUser);
        await _restaurarSessaoApoios(localUser);
        return true;
      }

      // 2b) Buscar remoto
      final usuario = await _usuarioService.obterUsuarioPorEmail(savedEmail);
      if (usuario == null) {
        await _clearSession();
        await _authCache.clear();
        return false;
      }
      _usuarioAtual = usuario;
      await _authCache.saveUser(usuario);
      await _restaurarSessaoApoios(usuario);
      return true;
    } catch (e) {
      return false;
    }
  }
}

