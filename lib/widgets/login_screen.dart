import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math' as math;
import 'dart:ui';
import '../design_system/foundations/tf_colors.dart';
import '../design_system/theme/taskflow_theme_extension.dart';
import '../services/auth_service_simples.dart';
import '../services/biometric_service.dart';
import '../services/azure_auth_service.dart';
import '../services/azure_auth_service_stub.dart'
    if (dart.library.js) '../services/azure_auth_service_web.dart';

// Design System Tokens
class AxiaColors {
  static const primaryBlue = Color(0xFF0000FF);
  static const blue1 = Color(0xFF1726C8);
  static const purple = Color(0xFF0A003C);
  static const neutral = Color(0xFFE8E5E3);
  static const offWhite = Color(0xFFFAF5F0);
  static const grey1 = Color(0xFF1A1F25);
  static const glassOverlay = Color(0x80000000); // 50% opacity black
}

enum _AuthFeedback { error, warning, success }

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({super.key, this.onLoginSuccess});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // O cartão de autenticação mantém a superfície escura em todos os temas.
  static final _cardColors = TFSemanticColors.dark();
  static const _fieldErrorColor = TFPrimitiveColors.red100;

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nomeController = TextEditingController(); // Para registro
  final _authService = AuthServiceSimples();
  final _biometricService = BiometricService();
  final _azureAuthService = AzureAuthService();
  final _azureAuthServiceWeb = AzureAuthServiceWeb();
  final bool _azureLoginEnabled = true; // Ativado para login Microsoft Entra ID
  final _identifierFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _nomeFocusNode = FocusNode();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isLoginMode = true; // true = login, false = registro
  bool _isAdLogin = false; // true = login com Active Directory Chesf
  bool _showBiometricOption = false;

  // Validação só fica "ativa" depois da primeira tentativa de submissão.
  bool _submitAttempted = false;
  // Muda a cada troca de modo para descartar estados de erro antigos.
  int _formEpoch = 0;

  @override
  void initState() {
    super.initState();
    _checkBiometricAvailability();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nomeController.dispose();
    _identifierFocusNode.dispose();
    _passwordFocusNode.dispose();
    _nomeFocusNode.dispose();
    super.dispose();
  }

  Future<void> _checkBiometricAvailability() async {
    final shouldShow = await _biometricService.shouldShowBiometricOption();
    if (mounted) {
      setState(() {
        _showBiometricOption = shouldShow;
      });
    }
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final credentials = await _biometricService.getSavedCredentials();
      if (credentials['email'] != null && mounted) {
        _emailController.text = credentials['email']!;
      }
    } catch (e) {
      print('Erro ao carregar credenciais salvas: $e');
    }
  }

  Future<void> _handleSubmit() async {
    // Evita submissão duplicada (Enter ignora o botão desabilitado).
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) {
      if (!_submitAttempted) {
        setState(() => _submitAttempted = true);
      }
      final firstInvalidField =
          _validateIdentifier(_emailController.text) != null
          ? _identifierFocusNode
          : _passwordFocusNode;
      firstInvalidField.requestFocus();
      return;
    }

    _submitAttempted = true;
    setState(() => _isLoading = true);

    try {
      if (_isAdLogin) {
        // Autenticação com Active Directory (Rede Chesf)
        final response = await _authService.signInWithAD(
          username: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (mounted) {
          if (response.sucesso) {
            await _biometricService.saveCredentials(
              _emailController.text.trim(),
              _passwordController.text,
            );

            _showFeedback(
              'Bem-vindo(a), ${response.usuario?.nome ?? "Usuário"}! Autenticado via Rede Chesf.',
              _AuthFeedback.success,
            );
            widget.onLoginSuccess?.call();
          } else {
            _showFeedback(
              response.erro ?? 'Erro ao autenticar com a rede Chesf',
              _AuthFeedback.error,
            );
          }
        }
        return;
      }

      if (_isLoginMode) {
        // Login
        final response = await _authService.signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (mounted) {
          if (response.sucesso) {
            // Salvar credenciais para autenticação biométrica
            await _biometricService.saveCredentials(
              _emailController.text.trim(),
              _passwordController.text,
            );

            _showFeedback(
              'Login realizado com sucesso!',
              _AuthFeedback.success,
            );
            // Notificar sucesso
            widget.onLoginSuccess?.call();
          } else {
            _showFeedback(
              response.erro ?? 'Erro ao fazer login',
              _AuthFeedback.error,
            );
          }
        }
      } else {
        // Registro
        final response = await _authService.signUpWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          nome: _nomeController.text.trim().isNotEmpty
              ? _nomeController.text.trim()
              : null,
        );

        if (mounted) {
          if (response.sucesso) {
            _showFeedback(
              'Conta criada e você foi logado automaticamente!',
              _AuthFeedback.success,
            );
            // Notificar sucesso
            widget.onLoginSuccess?.call();
          } else {
            _showFeedback(
              response.erro ?? 'Erro ao criar conta',
              _AuthFeedback.error,
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        _showFeedback(
          'Erro: ${e.toString()}',
          _AuthFeedback.error,
          duration: const Duration(seconds: 5),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleBiometricAuth() async {
    if (_isLoading) return;
    try {
      setState(() => _isLoading = true);

      // Autenticar com biometria
      final authenticated = await _biometricService.authenticate();

      if (!authenticated) {
        if (mounted) {
          setState(() => _isLoading = false);
          _showFeedback(
            'Autenticação biométrica cancelada ou falhou',
            _AuthFeedback.warning,
          );
        }
        return;
      }

      // Obter credenciais salvas
      final credentials = await _biometricService.getSavedCredentials();

      if (credentials['email'] == null || credentials['password'] == null) {
        if (mounted) {
          setState(() => _isLoading = false);
          _showFeedback(
            'Credenciais não encontradas. Faça login manualmente.',
            _AuthFeedback.warning,
          );
        }
        return;
      }

      // Preencher campos
      _emailController.text = credentials['email']!;
      _passwordController.text = credentials['password']!;

      // Fazer login
      final response = await _authService.signInWithEmail(
        email: credentials['email']!,
        password: credentials['password']!,
      );

      if (mounted) {
        setState(() => _isLoading = false);

        if (response.sucesso) {
          _showFeedback(
            'Login realizado com sucesso!',
            _AuthFeedback.success,
          );
          widget.onLoginSuccess?.call();
        } else {
          _showFeedback(
            response.erro ?? 'Erro ao fazer login',
            _AuthFeedback.error,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showFeedback(
          'Erro na autenticação biométrica: ${e.toString()}',
          _AuthFeedback.error,
        );
      }
    }
  }

  Future<void> _handleMicrosoftLogin() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      String? email;

      if (kIsWeb) {
        final result = await _azureAuthServiceWeb.signInInteractive();
        if (!result.sucesso) {
          throw Exception(result.erro ?? 'Falha ao autenticar na Microsoft');
        }
        email = result.email;
      } else {
        final result = await _azureAuthService.signInInteractive();
        if (!result.sucesso) {
          throw Exception(result.erro ?? 'Falha ao autenticar na Microsoft');
        }
        email = result.email;
      }

      if (email == null || email.isEmpty) {
        throw Exception('Email não retornado pela conta Microsoft');
      }

      final response = await _authService.signInWithAzureEmail(
        email: email,
      );

      if (mounted) {
        if (response.sucesso) {
          _showFeedback(
            'Bem-vindo(a), ${response.usuario?.nome ?? email}! Autenticado com Microsoft.',
            _AuthFeedback.success,
          );
          widget.onLoginSuccess?.call();
        } else {
          _showFeedback(
            response.erro ?? 'Erro ao vincular conta Microsoft',
            _AuthFeedback.error,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showFeedback(
          'Autenticação Microsoft: ${e.toString()}',
          _AuthFeedback.error,
          duration: const Duration(seconds: 6),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _temFormatoDeEmail(String valor) => valor.contains('@');

  String? _validateIdentifier(String? value) {
    if (value == null || value.trim().isEmpty) {
      return _isAdLogin ? 'Digite seu usuário de rede' : 'Digite seu email';
    }
    if (!_isAdLogin && !_temFormatoDeEmail(value)) return 'Email inválido';
    return null;
  }

  void _handleResetPassword() {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showFeedback(
        'Digite seu email para redefinir a senha',
        _AuthFeedback.warning,
      );
      return;
    }
    if (!_temFormatoDeEmail(email)) {
      _showFeedback('Email inválido', _AuthFeedback.error);
      return;
    }

    // O serviço existente apenas consulta o cadastro e não envia um link.
    _showFeedback(
      'A recuperação por email ainda não está disponível. '
      'Procure o suporte do Task Flow.',
      _AuthFeedback.warning,
    );
  }

  void _showFeedback(
    String message,
    _AuthFeedback feedback, {
    Duration duration = const Duration(seconds: 4),
  }) {
    final colors = context.tfColors;
    final (background, icon) = switch (feedback) {
      _AuthFeedback.error => (colors.dangerBackground, Icons.error_outline),
      _AuthFeedback.warning => (colors.warningBackground, Icons.info_outline),
      _AuthFeedback.success => (
        colors.successBackground,
        Icons.check_circle_outline,
      ),
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: background,
        duration: duration,
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: colors.textPrimary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _selectEmailAuthMode() {
    if (!_isAdLogin) return; // idempotente: já está no modo Email
    setState(() {
      _isAdLogin = false;
      _submitAttempted = false;
      _formEpoch++;
      _emailController.clear();
      _passwordController.clear();
    });
  }

  void _selectAdAuthMode() {
    if (_isAdLogin) return; // idempotente: já está no modo AD
    setState(() {
      _isAdLogin = true;
      _isLoginMode = true;
      _submitAttempted = false;
      _formEpoch++;
      _emailController.clear();
      _passwordController.clear();
    });
  }

  void _toggleAuthRegistrationMode() {
    setState(() {
      _isLoginMode = !_isLoginMode;
      _submitAttempted = false;
      _formEpoch++;
      _passwordController.clear();
      _nomeController.clear();
    });
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }

    final tfTheme = theme.extension<TaskFlowThemeExtension>();
    if (tfTheme != null) {
      final colors = tfTheme.colors;
      final isAxia =
          colors.primary == TFPrimitiveColors.axiaBlue ||
          colors.background == TFPrimitiveColors.axiaOffWhite ||
          colors.textPrimary == TFPrimitiveColors.axiaNavy;
      return !isAxia;
    }

    final isAxiaFallback =
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxiaFallback;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth > 600;
    final isClaro = _isClaroTheme(context);
    final isCompact = isClaro && screenWidth < 480;
    final isVeryCompact = isClaro && screenWidth < 360;
    final outerPadding = isVeryCompact
        ? const EdgeInsets.symmetric(horizontal: 12.0, vertical: 16.0)
        : isCompact
            ? const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0)
            : const EdgeInsets.all(24.0);
    final cardPadding = isVeryCompact
        ? const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0)
        : isCompact
            ? const EdgeInsets.all(20.0)
            : const EdgeInsets.all(32.0);
    final cardBorderRadius = isCompact ? 24.0 : 32.0;
    final logoSize = isCompact ? 64.0 : 80.0;
    final headerSpacing = isCompact ? 24.0 : 48.0;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0F172A),
                  AxiaColors.purple,
                  AxiaColors.grey1,
                ],
              ),
            ),
          ),

          // Glass / Blur Overlay
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: AxiaColors.glassOverlay),
            ),
          ),

          // Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: outerPadding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isDesktop ? 450 : double.infinity,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Entrance Animation Wrapper could go here
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: const Duration(seconds: 1),
                          builder: (context, value, child) {
                            return Opacity(
                              opacity: value,
                              child: Transform.translate(
                                offset: Offset(0, 50 * (1 - value)),
                                child: child,
                              ),
                            );
                          },
                          child: Column(
                            children: [
                              // Logo/Ícone
                              Icon(
                                Icons.task_alt,
                                size: logoSize,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Task Flow',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              if (!_isLoginMode) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Crie sua conta',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.white.withOpacity(0.8),
                                    fontWeight: FontWeight.w300,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: headerSpacing),

                        // Form Card with Glassmorphism
                        ClipRRect(
                          borderRadius: BorderRadius.circular(cardBorderRadius),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                            child: Container(
                              padding: cardPadding,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(
                                  cardBorderRadius,
                                ),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.2),
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Seletor de Modo de Autenticação (Padrão ou AD Chesf)
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.25),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.1),
                                      ),
                                    ),
                                    padding: const EdgeInsets.all(4),
                                    child: isClaro
                                        ? _buildClaroAuthModeSelector()
                                        : _buildLegacyAuthModeSelector(),
                                  ),
                                  const SizedBox(height: 24),

                                  // Campo Usuário / Email
                                  _buildTextField(
                                    controller: _emailController,
                                    focusNode: _identifierFocusNode,
                                    fieldKey: ValueKey('field-email-$_formEpoch'),
                                    textInputAction: TextInputAction.next,
                                    label: _isAdLogin
                                        ? 'Usuário de Rede (AD)'
                                        : 'Email',
                                    icon: _isAdLogin
                                        ? Icons.badge_outlined
                                        : Icons.email_outlined,
                                    keyboardType: _isAdLogin
                                        ? TextInputType.text
                                        : TextInputType.emailAddress,
                                    hintText: _isAdLogin
                                        ? 'Ex: matrícula ou login de rede'
                                        : 'seu.email@empresa.com',
                                    helperText: _isAdLogin
                                        ? 'Domínio: redechesf.local'
                                        : null,
                                    isClaro: isClaro,
                                    validator: _validateIdentifier,
                                  ),

                                  if (!_isLoginMode) ...[
                                    const SizedBox(height: 20),
                                    _buildTextField(
                                      controller: _nomeController,
                                      focusNode: _nomeFocusNode,
                                      fieldKey: ValueKey('field-nome-$_formEpoch'),
                                      textInputAction: TextInputAction.next,
                                      label: 'Nome (opcional)',
                                      icon: Icons.person_outline,
                                      isClaro: isClaro,
                                    ),
                                  ],

                                  const SizedBox(height: 20),

                                  // Campo Senha
                                  _buildTextField(
                                    controller: _passwordController,
                                    focusNode: _passwordFocusNode,
                                    fieldKey: ValueKey('field-senha-$_formEpoch'),
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _handleSubmit(),
                                    label: 'Senha',
                                    icon: Icons.lock_outline,
                                    obscureText: _obscurePassword,
                                    isClaro: isClaro,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: Colors.white70,
                                      ),
                                      tooltip: isClaro
                                          ? (_obscurePassword
                                                ? 'Mostrar senha'
                                                : 'Ocultar senha')
                                          : null,
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Digite sua senha';
                                      }
                                      if (!_isLoginMode && value.length < 6) {
                                        return 'Senha deve ter pelo menos 6 caracteres';
                                      }
                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 32),

                                  // Botão de ação (Premium Blue)
                                  ElevatedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : _handleSubmit,
                                    style:
                                        ElevatedButton.styleFrom(
                                          backgroundColor: _isAdLogin
                                              ? const Color(0xFF0078D4)
                                              : AxiaColors.primaryBlue,
                                          foregroundColor: Colors.white,
                                          padding: isClaro
                                              ? EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: isCompact ? 16 : 20,
                                                )
                                              : const EdgeInsets.symmetric(
                                                  vertical: 20,
                                                ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                          elevation: 0,
                                        ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            height: 24,
                                            width: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    Colors.white,
                                                  ),
                                            ),
                                          )
                                        : Text(
                                            _isAdLogin
                                                ? 'ENTRAR COM REDE CHESF'
                                                : (_isLoginMode
                                                    ? 'ENTRAR'
                                                    : 'CRIAR CONTA'),
                                            textAlign: isClaro
                                                ? TextAlign.center
                                                : null,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 1.5,
                                            ),
                                          ),
                                  ),

                                  if (_azureLoginEnabled) ...[
                                    const SizedBox(height: 20),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Divider(
                                            color: Colors.white.withOpacity(0.2),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          child: Text(
                                            'OU',
                                            style: TextStyle(
                                              color: Colors.white.withOpacity(0.5),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Divider(
                                            color: Colors.white.withOpacity(0.2),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),

                                    // Botão Microsoft Entra ID
                                    OutlinedButton(
                                      onPressed: _isLoading
                                          ? null
                                          : _handleMicrosoftLogin,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        backgroundColor:
                                            Colors.white.withOpacity(0.06),
                                        side: BorderSide(
                                          color: Colors.white.withOpacity(0.2),
                                        ),
                                        padding: isClaro
                                            ? EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: isCompact ? 14 : 18,
                                              )
                                            : const EdgeInsets.symmetric(
                                                vertical: 18,
                                              ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          // 4 cores Microsoft
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: Wrap(
                                              spacing: 2,
                                              runSpacing: 2,
                                              children: const [
                                                ColoredBox(
                                                  color: Color(0xFFF25022),
                                                  child: SizedBox(
                                                    width: 7,
                                                    height: 7,
                                                  ),
                                                ),
                                                ColoredBox(
                                                  color: Color(0xFF7FBA00),
                                                  child: SizedBox(
                                                    width: 7,
                                                    height: 7,
                                                  ),
                                                ),
                                                ColoredBox(
                                                  color: Color(0xFF00A4EF),
                                                  child: SizedBox(
                                                    width: 7,
                                                    height: 7,
                                                  ),
                                                ),
                                                ColoredBox(
                                                  color: Color(0xFFFFB900),
                                                  child: SizedBox(
                                                    width: 7,
                                                    height: 7,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          if (isClaro)
                                            const Flexible(
                                              child: Text(
                                                'Entrar com Microsoft (Entra ID)',
                                                textAlign: TextAlign.center,
                                                softWrap: true,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            )
                                          else
                                            const Text(
                                              'Entrar com Microsoft (Entra ID)',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  if (!_isAdLogin) ...[
                                    const SizedBox(height: 20),
                                    // Link para alternar
                                    TextButton(
                                      onPressed: _isLoading
                                          ? null
                                          : _toggleAuthRegistrationMode,
                                      child: Text(
                                        _isLoginMode
                                            ? 'CRIAR UMA CONTA'
                                            : 'JÁ TENHO UMA CONTA',
                                        textAlign: isClaro
                                            ? TextAlign.center
                                            : null,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ),

                                    if (_isLoginMode) ...[
                                      TextButton(
                                        onPressed: _isLoading
                                            ? null
                                            : _handleResetPassword,
                                        child: Text(
                                          'ESQUECEU A SENHA?',
                                          textAlign: isClaro
                                              ? TextAlign.center
                                              : null,
                                          style: TextStyle(
                                            color: _cardColors.textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Biometric Option
                        if (_isLoginMode && _showBiometricOption) ...[
                          const SizedBox(height: 24),
                          Center(
                            child: IconButton(
                              icon: const Icon(
                                Icons.fingerprint,
                                color: Colors.white,
                                size: 40,
                              ),
                              onPressed: _isLoading
                                  ? null
                                  : _handleBiometricAuth,
                              tooltip: 'Entrar com Biometria',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyAuthModeSelector() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _selectEmailAuthMode,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: !_isAdLogin
                    ? AxiaColors.primaryBlue
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.mail_outline, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Email Task Flow',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: _selectAdAuthMode,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: _isAdLogin
                    ? const Color(0xFF0078D4)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.domain, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Rede Chesf (AD)',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClaroAuthModeSelector() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackModes = _shouldStackAuthModes(context, constraints.maxWidth);
        final emailOption = _buildClaroAuthModeOption(
          icon: Icons.mail_outline,
          label: 'Email Task Flow',
          isSelected: !_isAdLogin,
          activeColor: AxiaColors.primaryBlue,
          isStacked: stackModes,
          onTap: _selectEmailAuthMode,
        );
        final adOption = _buildClaroAuthModeOption(
          icon: Icons.domain,
          label: 'Rede Chesf (AD)',
          isSelected: _isAdLogin,
          activeColor: const Color(0xFF0078D4),
          isStacked: stackModes,
          onTap: _selectAdAuthMode,
        );

        if (stackModes) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [emailOption, const SizedBox(height: 4), adOption],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: emailOption),
              const SizedBox(width: 4),
              Expanded(child: adOption),
            ],
          ),
        );
      },
    );
  }

  bool _shouldStackAuthModes(BuildContext context, double availableWidth) {
    const labelStyle = TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w600,
      fontSize: 12,
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);

    double measureWidth(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // Icon (16) + gap (6) + horizontal padding (8 * 2) + safety buffer (4)
    const horizontalChrome = 42.0;
    final requiredTabWidth =
        math.max(
          measureWidth('Email Task Flow'),
          measureWidth('Rede Chesf (AD)'),
        ) +
        horizontalChrome;

    return (requiredTabWidth * 2 + 4) > availableWidth;
  }

  Widget _buildClaroAuthModeOption({
    required IconData icon,
    required String label,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
    required bool isStacked,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? activeColor : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          focusColor: Colors.white.withValues(alpha: 0.16),
          hoverColor: Colors.white.withValues(alpha: 0.08),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isStacked ? 12 : 8,
                vertical: 10,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      softWrap: true,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isClaro,
    FocusNode? focusNode,
    Key? fieldKey,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? hintText,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      autovalidateMode: _submitAttempted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        helperText: helperText,
        helperMaxLines: isClaro ? 2 : null,
        errorMaxLines: isClaro ? 3 : null,
        errorStyle: const TextStyle(
          color: _fieldErrorColor,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: _cardColors.textSecondary),
        helperStyle: TextStyle(color: _cardColors.textSecondary, fontSize: 11),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
          return TextStyle(
            color: states.contains(WidgetState.error)
                ? _fieldErrorColor
                : _cardColors.textSecondary,
          );
        }),
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
        prefixIcon: Icon(icon, color: Colors.white70),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: _cardColors.textMuted.withValues(alpha: 0.75),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: _cardColors.borderFocus, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _fieldErrorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _fieldErrorColor, width: 2),
        ),
      ),
      validator: validator,
    );
  }
}
