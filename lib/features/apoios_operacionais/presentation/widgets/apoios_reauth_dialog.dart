import 'package:flutter/material.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../services/auth_service_simples.dart';
import '../../data/services/apoios_auth_session_service.dart';

/// Diálogo compacto para autenticar/renovar a sessão do gateway de Apoios
/// Operacionais sem exigir logout completo do TaskFlow.
class ApoiosReauthDialog extends StatefulWidget {
  final String? initialEmail;

  const ApoiosReauthDialog({super.key, this.initialEmail});

  /// Abre o diálogo e retorna `true` se a autenticação nos Apoios foi concluída.
  static Future<bool> show(
    BuildContext context, {
    String? initialEmail,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => ApoiosReauthDialog(initialEmail: initialEmail),
    );
    return result == true;
  }

  @override
  State<ApoiosReauthDialog> createState() => _ApoiosReauthDialogState();
}

class _ApoiosReauthDialogState extends State<ApoiosReauthDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final emailAtual =
        widget.initialEmail ?? AuthServiceSimples().currentUser?.email ?? '';
    _emailCtrl = TextEditingController(text: emailAtual);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    final ok = await ApoiosAuthSessionService().authenticateWithPassword(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _submitting = false;
      _error =
          'Não foi possível autenticar. Verifique seu usuário/e-mail e senha.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.lock_open_outlined, size: 22),
          SizedBox(width: 8),
          Expanded(child: Text('Autenticar em Apoios Operacionais')),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Confirme sua senha (TaskFlow ou rede AD) para liberar o acesso às solicitações de apoio.',
                style: typo.bodySmall.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Usuário ou e-mail',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Informe seu usuário ou e-mail'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordCtrl,
                enabled: !_submitting,
                obscureText: _obscurePassword,
                autofocus: _emailCtrl.text.trim().isNotEmpty,
                decoration: InputDecoration(
                  labelText: 'Senha',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                onFieldSubmitted: (_) => _submitting ? null : _submit(),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Informe sua senha' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: typo.bodySmall.copyWith(color: colors.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check, size: 18),
          label: Text(_submitting ? 'Autenticando...' : 'Autenticar'),
        ),
      ],
    );
  }
}
