import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../services/auth_service_simples.dart';
import '../services/theme_service.dart';
import '../services/usuario_service.dart';
import '../services/regional_service.dart';
import '../services/divisao_service.dart';
import '../services/segmento_service.dart';
import '../models/regional.dart';
import '../models/divisao.dart';
import '../models/segmento.dart';

TFSemanticColors _resolvePerfilColors(BuildContext context) {
  final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
  if (ext != null) return ext.colors;
  return Theme.of(context).brightness == Brightness.dark
      ? TFSemanticColors.dark()
      : TFSemanticColors.light();
}

bool _isClaroPerfilTheme(BuildContext context) {
  final theme = Theme.of(context);
  final colors = _resolvePerfilColors(context);
  return theme.brightness == Brightness.light &&
      colors.primary != ThemeService.axiaBlue &&
      colors.background != ThemeService.axiaOffWhite;
}

enum _PerfilLoadStatus {
  loading,
  ready,
  error,
  unauthenticated,
}

enum _PerfilSaveFailure { write, confirmation }

enum _PerfilLoadStage {
  usuario,
  catalogos,
}

/// Snapshot imutável dos dados de usuário consumidos por [PerfilUsuarioView].
@visibleForTesting
class PerfilUsuarioDados {
  final String? id;
  final String? nome;
  final String? email;
  final List<String> regionalIds;
  final List<String> divisaoIds;
  final List<String> segmentoIds;
  final bool? _perfilConfigurado;
  final Usuario? _usuarioOriginal;

  const PerfilUsuarioDados({
    required this.id,
    required this.nome,
    required this.email,
    this.regionalIds = const [],
    this.divisaoIds = const [],
    this.segmentoIds = const [],
    bool? perfilConfigurado,
  })  : _perfilConfigurado = perfilConfigurado,
        _usuarioOriginal = null;

  PerfilUsuarioDados._fromUsuario(Usuario usuario)
      : id = usuario.id,
        nome = usuario.nome,
        email = usuario.email,
        regionalIds = List<String>.unmodifiable(usuario.regionalIds),
        divisaoIds = List<String>.unmodifiable(usuario.divisaoIds),
        segmentoIds = List<String>.unmodifiable(usuario.segmentoIds),
        _perfilConfigurado = usuario.temPerfilConfigurado(),
        _usuarioOriginal = usuario;

  bool temPerfilConfigurado() =>
      _perfilConfigurado ??
      (regionalIds.isNotEmpty ||
          divisaoIds.isNotEmpty ||
          segmentoIds.isNotEmpty);
}

/// Contrato mínimo de leitura e persistência para testes offline de
/// [PerfilUsuarioView], preservando a instanciação real dos serviços por padrão.
@visibleForTesting
abstract class PerfilUsuarioDataSource {
  PerfilUsuarioDados? get currentUser;
  Future<PerfilUsuarioDados?> obterUsuarioPorId(String id);
  Future<List<Regional>> getAllRegionais();
  Future<List<Divisao>> getAllDivisoes();
  Future<List<Segmento>> getAllSegmentos();
  Future<void> removerPerfilCompleto(String id);
  Future<void> atualizarPerfil({
    required String usuarioId,
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  });
  Future<void> atualizarUsuarioAtual(PerfilUsuarioDados usuario);
}

class _DefaultPerfilUsuarioDataSource implements PerfilUsuarioDataSource {
  final AuthServiceSimples _authService = AuthServiceSimples();
  final UsuarioService _usuarioService = UsuarioService();
  final RegionalService _regionalService = RegionalService();
  final DivisaoService _divisaoService = DivisaoService();
  final SegmentoService _segmentoService = SegmentoService();

  @override
  PerfilUsuarioDados? get currentUser {
    final usuario = _authService.currentUser;
    return usuario == null ? null : PerfilUsuarioDados._fromUsuario(usuario);
  }

  @override
  Future<PerfilUsuarioDados?> obterUsuarioPorId(String id) async {
    final usuario = await _usuarioService.obterUsuarioPorId(id);
    return usuario == null ? null : PerfilUsuarioDados._fromUsuario(usuario);
  }

  @override
  Future<List<Regional>> getAllRegionais() => _regionalService.getAllRegionais();

  @override
  Future<List<Divisao>> getAllDivisoes() => _divisaoService.getAllDivisoes();

  @override
  Future<List<Segmento>> getAllSegmentos() => _segmentoService.getAllSegmentos();

  @override
  Future<void> removerPerfilCompleto(String id) =>
      _usuarioService.removerPerfilCompleto(id);

  @override
  Future<void> atualizarPerfil({
    required String usuarioId,
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  }) =>
      _usuarioService.atualizarPerfil(
        usuarioId: usuarioId,
        regionalIds: regionalIds,
        divisaoIds: divisaoIds,
        segmentoIds: segmentoIds,
      );

  @override
  Future<void> atualizarUsuarioAtual(PerfilUsuarioDados usuario) async {
    final original = usuario._usuarioOriginal;
    if (original != null) {
      await _authService.atualizarUsuarioAtual(original);
    }
  }
}

class PerfilUsuarioView extends StatefulWidget {
  @visibleForTesting
  final PerfilUsuarioDataSource? dataSource;

  const PerfilUsuarioView({
    super.key,
    this.dataSource,
  });

  @override
  State<PerfilUsuarioView> createState() => _PerfilUsuarioViewState();
}

class _PerfilUsuarioViewState extends State<PerfilUsuarioView> {
  PerfilUsuarioDataSource? _defaultDataSource;
  PerfilUsuarioDataSource get _dataSource =>
      widget.dataSource ??
      (_defaultDataSource ??= _DefaultPerfilUsuarioDataSource());

  _PerfilLoadStatus _status = _PerfilLoadStatus.loading;
  bool _isSaving = false;
  _PerfilSaveFailure? _saveFailure;
  int _loadRequestToken = 0;
  bool _unauthenticatedHandled = false;

  String? _errorTitle;
  String? _errorMessage;

  PerfilUsuarioDados? _usuario;
  List<Regional> _todasRegionais = [];
  List<Divisao> _todasDivisoes = [];
  List<Segmento> _todosSegmentos = [];

  Set<String> _selectedRegionalIds = {};
  Set<String> _selectedDivisaoIds = {};
  Set<String> _selectedSegmentoIds = {};

  bool _selectionMatches(PerfilUsuarioDados usuario) =>
      setEquals(_selectedRegionalIds, usuario.regionalIds.toSet()) &&
      setEquals(_selectedDivisaoIds, usuario.divisaoIds.toSet()) &&
      setEquals(_selectedSegmentoIds, usuario.segmentoIds.toSet());

  bool get _hasChanges => _usuario != null && !_selectionMatches(_usuario!);

  bool get _canEditSelection =>
      !_isSaving && _saveFailure != _PerfilSaveFailure.confirmation;

  bool get _canSave =>
      _status == _PerfilLoadStatus.ready &&
      !_isSaving &&
      _usuario?.id?.trim().isNotEmpty == true &&
      (_hasChanges || _saveFailure != null);

  String get _saveLabel => _saveFailure == _PerfilSaveFailure.confirmation
      ? 'Tentar sincronizar perfil'
      : 'Salvar perfil';

  bool _isCurrentLoad(int token) => mounted && token == _loadRequestToken;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadData();
    });
  }

  @override
  void dispose() {
    _loadRequestToken++;
    super.dispose();
  }

  void _handleUnauthenticated() {
    if (!mounted || _unauthenticatedHandled) return;
    _unauthenticatedHandled = true;
    _loadRequestToken++;

    setState(() {
      _usuario = null;
      _todasRegionais = [];
      _todasDivisoes = [];
      _todosSegmentos = [];
      _selectedRegionalIds = {};
      _selectedDivisaoIds = {};
      _selectedSegmentoIds = {};
      _errorTitle = null;
      _errorMessage = null;
      _saveFailure = null;
      _status = _PerfilLoadStatus.unauthenticated;
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(content: Text('Usuário não autenticado')),
    );

    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _setErrorState({
    required String title,
    required String message,
    String? snackBarMessage,
  }) {
    if (!mounted) return;

    setState(() {
      _usuario = null;
      _todasRegionais = [];
      _todasDivisoes = [];
      _todosSegmentos = [];
      _selectedRegionalIds = {};
      _selectedDivisaoIds = {};
      _selectedSegmentoIds = {};
      _errorTitle = title;
      _errorMessage = message;
      _saveFailure = null;
      _status = _PerfilLoadStatus.error;
    });

    if (snackBarMessage != null) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(content: Text(snackBarMessage)),
      );
    }
  }

  Future<void> _loadData() async {
    final requestToken = ++_loadRequestToken;

    if (mounted && _status != _PerfilLoadStatus.loading) {
      setState(() {
        _status = _PerfilLoadStatus.loading;
        _errorTitle = null;
        _errorMessage = null;
      });
    }

    // Carregar usuário atual
    final usuarioSessao = _dataSource.currentUser;
    if (usuarioSessao == null) {
      if (!_isCurrentLoad(requestToken)) return;
      _handleUnauthenticated();
      return;
    }

    final usuarioId = usuarioSessao.id;
    if (usuarioId == null || usuarioId.trim().isEmpty) {
      if (!_isCurrentLoad(requestToken)) return;
      _setErrorState(
        title: 'Não foi possível carregar seu perfil',
        message:
            'Não foi possível identificar sua conta atual. Tente novamente para recarregar os dados.',
        snackBarMessage: 'Erro ao carregar perfil do usuário',
      );
      return;
    }

    var stage = _PerfilLoadStage.usuario;
    try {
      // Recarregar usuário com perfil completo
      final usuarioCompleto = await _dataSource.obterUsuarioPorId(usuarioId);
      if (!_isCurrentLoad(requestToken)) return;

      if (usuarioCompleto == null ||
          usuarioCompleto.id == null ||
          usuarioCompleto.id!.trim().isEmpty) {
        _setErrorState(
          title: 'Não foi possível carregar seu perfil',
          message:
              'Não encontramos o cadastro do seu perfil no momento. Tente novamente para recarregar os dados.',
          snackBarMessage: 'Erro ao carregar perfil do usuário',
        );
        return;
      }

      stage = _PerfilLoadStage.catalogos;
      // Carregar todas as opções disponíveis
      final regionais = await _dataSource.getAllRegionais();
      if (!_isCurrentLoad(requestToken)) return;

      final divisoes = await _dataSource.getAllDivisoes();
      if (!_isCurrentLoad(requestToken)) return;

      final segmentos = await _dataSource.getAllSegmentos();
      if (!_isCurrentLoad(requestToken)) return;

      setState(() {
        _usuario = usuarioCompleto;
        _todasRegionais = regionais;
        _todasDivisoes = divisoes;
        _todosSegmentos = segmentos;

        // Inicializar seleções com o perfil atual
        _selectedRegionalIds = Set<String>.from(usuarioCompleto.regionalIds);
        _selectedDivisaoIds = Set<String>.from(usuarioCompleto.divisaoIds);
        _selectedSegmentoIds = Set<String>.from(usuarioCompleto.segmentoIds);

        _errorTitle = null;
        _errorMessage = null;
        _status = _PerfilLoadStatus.ready;
      });
    } catch (e) {
      debugPrint('Erro ao carregar dados: $e');
      if (!_isCurrentLoad(requestToken)) return;
      final isCatalogoError = stage == _PerfilLoadStage.catalogos;
      _setErrorState(
        title: isCatalogoError
            ? 'Não foi possível carregar as opções do perfil'
            : 'Não foi possível carregar seu perfil',
        message: isCatalogoError
            ? 'Os catálogos de regionais, divisões e segmentos estão indisponíveis no momento. Tente novamente.'
            : 'Ocorreu uma falha ao consultar os dados do seu perfil. Tente novamente.',
      );
    }
  }

  Future<void> _salvarPerfil() async {
    if (!_canSave) return;
    final dataSource = _dataSource;
    final usuarioId = _usuario!.id!;
    final contaAtual = dataSource.currentUser;
    if (contaAtual == null) {
      _handleUnauthenticated();
      return;
    }
    if (contaAtual.id != usuarioId) {
      _setErrorState(
        title: 'A conta atual mudou',
        message: 'Recarregue o perfil da conta atual para continuar.',
      );
      return;
    }

    var gravacaoConcluida = _saveFailure == _PerfilSaveFailure.confirmation;
    final regionais = List<String>.unmodifiable(_selectedRegionalIds);
    final divisoes = List<String>.unmodifiable(_selectedDivisaoIds);
    final segmentos = List<String>.unmodifiable(_selectedSegmentoIds);
    setState(() => _isSaving = true);

    try {
      if (!gravacaoConcluida) {
        await dataSource.removerPerfilCompleto(usuarioId);
        await dataSource.atualizarPerfil(
          usuarioId: usuarioId,
          regionalIds: regionais,
          divisaoIds: divisoes,
          segmentoIds: segmentos,
        );
        gravacaoConcluida = true;
      }
      if (!mounted) return;

      final confirmado = await dataSource.obterUsuarioPorId(usuarioId);
      if (!mounted) return;
      if (dataSource.currentUser?.id != usuarioId) {
        _setErrorState(
          title: 'A conta atual mudou',
          message: 'Recarregue o perfil da conta atual para continuar.',
        );
        return;
      }
      if (confirmado == null ||
          confirmado.id != usuarioId ||
          !_selectionMatches(confirmado)) {
        setState(() => _saveFailure = _PerfilSaveFailure.confirmation);
        return;
      }

      await dataSource.atualizarUsuarioAtual(confirmado);
      if (!mounted) return;

      setState(() {
        _usuario = confirmado;
        _saveFailure = null;
      });
      final colors = context.tfColors;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Perfil salvo. Recarregue a Programação para ver as tarefas.',
            style: TextStyle(color: colors.textPrimary),
          ),
          backgroundColor: colors.successBackground,
          duration: const Duration(seconds: 3),
        ),
      );
      final navigator = Navigator.maybeOf(context);
      if (navigator != null && navigator.canPop()) {
        navigator.pop(true);
      }
    } catch (e) {
      debugPrint('Erro ao atualizar Meu Perfil: $e');
      if (mounted) {
        setState(() {
          _saveFailure = gravacaoConcluida
              ? _PerfilSaveFailure.confirmation
              : _PerfilSaveFailure.write;
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isClaroPerfilTheme(context);
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final spacing = tfTheme.spacing;

    if (_status == _PerfilLoadStatus.loading) {
      return Scaffold(
        backgroundColor: isClaro ? colors.background : null,
        appBar: AppBar(
          title: const Text('Meu Perfil'),
        ),
        body: Center(
          child: Semantics(
            label: 'Carregando dados do perfil',
            child: CircularProgressIndicator(
              color: isClaro ? colors.primary : null,
            ),
          ),
        ),
      );
    }

    if (_status == _PerfilLoadStatus.error) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        backgroundColor: isClaro ? colors.background : null,
        appBar: AppBar(
          title: const Text('Meu Perfil'),
        ),
        body: _buildFeedbackStateBody(
          context,
          key: const Key('perfil_usuario_error_state'),
          isClaro: isClaro,
          icon: Icons.error_outline,
          iconColor: isClaro
              ? TFPrimitiveColors.red700
              : (isDark ? colors.danger : Colors.red[700]!),
          iconBackgroundColor: isClaro
              ? TFPrimitiveColors.red50
              : (isDark
                  ? colors.danger.withValues(alpha: 0.16)
                  : Colors.red[50]!),
          title: _errorTitle ?? 'Não foi possível carregar seu perfil',
          message: _errorMessage ??
              'Ocorreu uma falha ao carregar seus dados. Tente novamente.',
          actionLabel: 'Tentar novamente',
          actionIcon: Icons.refresh,
          actionKey: const Key('perfil_usuario_retry_button'),
          onAction: _loadData,
        ),
      );
    }

    if (_status == _PerfilLoadStatus.unauthenticated) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
      return Scaffold(
        backgroundColor: isClaro ? colors.background : null,
        appBar: AppBar(
          title: const Text('Meu Perfil'),
        ),
        body: _buildFeedbackStateBody(
          context,
          key: const Key('perfil_usuario_unauthenticated_state'),
          isClaro: isClaro,
          icon: Icons.lock_outline,
          iconColor: isClaro
              ? TFPrimitiveColors.amber700
              : (isDark ? colors.warning : Colors.amber[800]!),
          iconBackgroundColor: isClaro
              ? colors.warningBackground
              : (isDark
                  ? colors.warning.withValues(alpha: 0.16)
                  : Colors.amber[50]!),
          title: 'Sessão encerrada',
          message:
              'Usuário não autenticado. Faça login novamente para acessar seu perfil.',
          actionLabel: canPop ? 'Voltar' : null,
          actionIcon: canPop ? Icons.arrow_back : null,
          actionKey: canPop ? const Key('perfil_usuario_back_button') : null,
          onAction: canPop ? () => Navigator.maybeOf(context)?.pop() : null,
        ),
      );
    }

    Widget buildContent({
      required double cardPadding,
      required bool isTight,
      required double sectionGap,
      required double buttonGap,
    }) {
      return Column(
        crossAxisAlignment:
            isClaro ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
        children: [
          // Informações do usuário
          _buildUserInfoCard(
            context,
            isClaro: isClaro,
            cardPadding: cardPadding,
            isTight: isTight,
          ),
          SizedBox(height: sectionGap),
          _buildSaveStatus(context),
          SizedBox(height: sectionGap),

          // Regionais
          PerfilUsuarioSectionCard<Regional>(
            editingEnabled: _canEditSelection,
            title: 'Regionais',
            icon: Icons.location_city,
            color: Colors.blue,
            items: _todasRegionais.map((r) => r.regional).toList(),
            selectedIds: _selectedRegionalIds,
            allItems: _todasRegionais,
            getItemId: _getItemId,
            onSelectionChanged: (selectedIds) {
              setState(() {
                _selectedRegionalIds = selectedIds;

                // Atualizar divisões válidas pelas novas regionais selecionadas
                final validDivisaoIds = _todasDivisoes
                    .where((d) =>
                        d.regionalIds.any((rId) => selectedIds.contains(rId)) ||
                        selectedIds.contains(d.regionalId))
                    .map((d) => d.id)
                    .toSet();

                // Desmarcar divisões que não pertencem mais a nenhuma regional selecionada
                _selectedDivisaoIds =
                    _selectedDivisaoIds.intersection(validDivisaoIds);

                // Atualizar segmentos válidos pelas divisões restantes
                final validSegmentoIds = _todasDivisoes
                    .where((d) => _selectedDivisaoIds.contains(d.id))
                    .expand((d) => d.segmentoIds)
                    .toSet();

                // Desmarcar segmentos que não pertencem mais a nenhuma divisão selecionada
                _selectedSegmentoIds =
                    _selectedSegmentoIds.intersection(validSegmentoIds);
              });
            },
          ),

          SizedBox(height: sectionGap),

          // Divisões (habilitadas apenas as cadastradas para as regionais selecionadas)
          PerfilUsuarioSectionCard<Divisao>(
            editingEnabled: _canEditSelection,
            title: 'Divisões',
            icon: Icons.business,
            color: Colors.orange,
            items: _todasDivisoes.map((d) => d.divisao).toList(),
            selectedIds: _selectedDivisaoIds,
            allItems: _todasDivisoes,
            getItemId: _getItemId,
            isItemEnabled: (Divisao d) {
              if (_selectedRegionalIds.isEmpty) return false;
              return d.regionalIds
                      .any((rId) => _selectedRegionalIds.contains(rId)) ||
                  _selectedRegionalIds.contains(d.regionalId);
            },
            disabledTooltip: _selectedRegionalIds.isEmpty
                ? 'Selecione uma Regional primeiro'
                : 'Divisão não cadastrada para a(s) regional(is) selecionada(s)',
            emptyParentMessage: _selectedRegionalIds.isEmpty
                ? 'Selecione ao menos uma Regional acima para habilitar as divisões correspondentes.'
                : null,
            onSelectionChanged: (selectedIds) {
              setState(() {
                _selectedDivisaoIds = selectedIds;

                // Atualizar segmentos válidos pelas novas divisões selecionadas
                final validSegmentoIds = _todasDivisoes
                    .where((d) => selectedIds.contains(d.id))
                    .expand((d) => d.segmentoIds)
                    .toSet();

                // Desmarcar segmentos que não pertencem mais a nenhuma divisão selecionada
                _selectedSegmentoIds =
                    _selectedSegmentoIds.intersection(validSegmentoIds);
              });
            },
          ),

          SizedBox(height: sectionGap),

          // Segmentos (habilitados apenas os cadastrados para as divisões selecionadas)
          PerfilUsuarioSectionCard<Segmento>(
            editingEnabled: _canEditSelection,
            title: 'Segmentos',
            icon: Icons.category,
            color: Colors.purple,
            items: _todosSegmentos.map((s) => s.segmento).toList(),
            selectedIds: _selectedSegmentoIds,
            allItems: _todosSegmentos,
            getItemId: _getItemId,
            isItemEnabled: (Segmento s) {
              if (_selectedDivisaoIds.isEmpty) return false;
              return _todasDivisoes
                  .where((d) => _selectedDivisaoIds.contains(d.id))
                  .any((d) => d.segmentoIds.contains(s.id));
            },
            disabledTooltip: _selectedDivisaoIds.isEmpty
                ? 'Selecione uma Divisão primeiro'
                : 'Segmento não cadastrado para a(s) divisão(ões) selecionada(s)',
            emptyParentMessage: _selectedDivisaoIds.isEmpty
                ? (_selectedRegionalIds.isEmpty
                    ? 'Selecione uma Regional e uma Divisão para habilitar os segmentos.'
                    : 'Selecione ao menos uma Divisão acima para habilitar os segmentos correspondentes.')
                : null,
            onSelectionChanged: (selectedIds) {
              setState(() {
                _selectedSegmentoIds = selectedIds;
              });
            },
          ),

          if (_saveFailure != _PerfilSaveFailure.confirmation) ...[
            SizedBox(height: buttonGap),
            _buildSaveButton(context, isClaro: isClaro),
          ],
        ],
      );
    }

    return PopScope<bool>(
      canPop: !_isSaving,
      child: Scaffold(
        backgroundColor: isClaro ? colors.background : null,
        appBar: AppBar(
          title: const Text('Meu Perfil'),
          actions: [
            if (_isSaving)
              Padding(
                padding: EdgeInsets.all(isClaro ? spacing.lg : 16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: isClaro
                        ? AlwaysStoppedAnimation<Color>(colors.textInverse)
                        : null,
                  ),
                ),
              )
            else
              IconButton(
                icon: Icon(_saveFailure == _PerfilSaveFailure.confirmation
                    ? Icons.sync
                    : Icons.save),
                onPressed: _canSave ? _salvarPerfil : null,
                tooltip: _saveLabel,
              ),
          ],
        ),
        body: isClaro
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final localWidth = constraints.maxWidth;
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final isCompact = localWidth < 460.0;
                  final isTight = localWidth < 360.0 ||
                      (localWidth < 460.0 && textScale >= 1.5);
                  final horizontalPadding = isTight
                      ? spacing.md
                      : (isCompact ? spacing.lg : spacing.xxl);
                  final verticalPadding = isTight ? spacing.md : spacing.xl;
                  final cardPadding = isTight
                      ? spacing.md
                      : (isCompact ? spacing.lg : spacing.xl);

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: verticalPadding,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: buildContent(
                          cardPadding: cardPadding,
                          isTight: isTight,
                          sectionGap: isTight ? spacing.lg : spacing.xxl,
                          buttonGap: isTight ? spacing.xxl : spacing.xxxl,
                        ),
                      ),
                    ),
                  );
                },
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: buildContent(
                  cardPadding: 16,
                  isTight: false,
                  sectionGap: 24,
                  buttonGap: 32,
                ),
              ),
      ),
    );
  }

  Widget _buildSaveStatus(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final (title, detail, icon, background) = switch ((_isSaving, _saveFailure)) {
      (true, _PerfilSaveFailure.confirmation) => (
        'Sincronizando o perfil',
        null,
        Icons.sync,
        colors.infoBackground,
      ),
      (true, _) => (
        'Salvando alterações do perfil',
        null,
        Icons.sync,
        colors.infoBackground,
      ),
      (false, _PerfilSaveFailure.confirmation) => (
        'Confirmação do perfil pendente',
        'Tente sincronizar para conferir as opções gravadas.',
        Icons.sync_problem,
        colors.warningBackground,
      ),
      (false, _PerfilSaveFailure.write) => (
        'Atualização do perfil incompleta',
        'Sua seleção foi mantida na tela. Você pode tentar salvar novamente.',
        Icons.error_outline,
        colors.dangerBackground,
      ),
      (false, null) => (
        _hasChanges ? 'Alterações pendentes' : 'Nenhuma alteração pendente',
        null,
        _hasChanges ? Icons.edit_outlined : Icons.check_circle_outline,
        colors.surfaceSecondary,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: background,
          borderRadius: context.tfRadius.borderSm,
        ),
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: colors.textPrimary),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tfTypography.labelLarge.copyWith(
                    color: colors.textPrimary,
                  )),
                  if (detail != null)
                    Text(detail, style: context.tfTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                    )),
                  if (!_isSaving &&
                      _saveFailure == _PerfilSaveFailure.confirmation)
                    TextButton(
                      onPressed: _salvarPerfil,
                      child: Text(
                        _saveLabel,
                        style: TextStyle(color: colors.textPrimary),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserInfoCard(
    BuildContext context, {
    required bool isClaro,
    required double cardPadding,
    required bool isTight,
  }) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final elevation = tfTheme.elevation;

    final showUnconfiguredWarning =
        _usuario != null && !_usuario!.temPerfilConfigurado();

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: isClaro && isTight
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            if (isClaro)
              Container(
                width: isTight ? 40.0 : 48.0,
                height: isTight ? 40.0 : 48.0,
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: radius.borderMd,
                ),
                child: Icon(
                  Icons.person,
                  size: isTight ? 22.0 : 26.0,
                  color: colors.primary,
                ),
              )
            else
              const Icon(Icons.person, size: 32),
            SizedBox(width: isClaro ? spacing.md : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _usuario?.nome ?? 'Sem nome',
                    style: isClaro
                        ? (isTight
                                ? typography.sectionTitle
                                : typography.pageTitle)
                            .copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          )
                        : const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                  ),
                  if (isClaro) SizedBox(height: spacing.xxs),
                  Text(
                    _usuario?.email ?? '',
                    style: isClaro
                        ? typography.bodyLarge.copyWith(
                            color: colors.textSecondary,
                          )
                        : TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: isClaro ? spacing.lg : 16),
        Text(
          'Configure seu perfil para ver apenas as tarefas relacionadas às suas regionais, divisões e segmentos.',
          style: isClaro
              ? typography.bodyLarge.copyWith(
                  color: colors.textSecondary,
                )
              : TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
        ),
        if (showUnconfiguredWarning)
          Padding(
            padding: EdgeInsets.only(top: isClaro ? spacing.md : 8),
            child: Container(
              padding: EdgeInsets.all(isClaro ? spacing.md : 8),
              decoration: BoxDecoration(
                color: isClaro ? TFPrimitiveColors.red50 : Colors.red[50],
                borderRadius: isClaro
                    ? radius.borderSm
                    : BorderRadius.circular(4),
                border: isClaro
                    ? borders.allSubtle(
                        colors.danger.withValues(alpha: 0.35),
                      )
                    : Border.all(color: Colors.red[300]!),
              ),
              child: Row(
                crossAxisAlignment: isClaro
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: isClaro ? spacing.xxs : 0),
                    child: Icon(
                      Icons.warning,
                      size: isClaro ? 18 : 16,
                      color: isClaro
                          ? TFPrimitiveColors.red700
                          : Colors.red[700],
                    ),
                  ),
                  SizedBox(width: isClaro ? spacing.sm : 8),
                  Expanded(
                    child: Text(
                      '⚠️ ATENÇÃO: Sem perfil configurado, você NÃO verá nenhuma tarefa. Configure seu perfil abaixo.',
                      style: isClaro
                          ? typography.labelMedium.copyWith(
                              color: TFPrimitiveColors.red700,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            )
                          : TextStyle(
                              fontSize: 12,
                              color: Colors.red[700],
                              fontWeight: FontWeight.bold,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (!isClaro) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: content,
        ),
      );
    }

    return Container(
      key: const Key('claro_perfil_user_card'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius.borderMd,
        border: borders.allSubtle(colors.borderDefault),
        boxShadow: elevation.raised,
      ),
      padding: EdgeInsets.all(cardPadding),
      child: content,
    );
  }

  Widget _buildSaveButton(BuildContext context, {required bool isClaro}) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;

    final ButtonStyle style = isClaro
        ? ElevatedButton.styleFrom(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.xl,
              vertical: spacing.lg,
            ),
            minimumSize: const Size(0, 48),
            backgroundColor: colors.primary,
            foregroundColor: colors.primaryForeground,
            disabledBackgroundColor: colors.disabled,
            disabledForegroundColor: colors.textDisabled,
            elevation: 0,
            textStyle: typography.labelLarge,
            shape: RoundedRectangleBorder(
              borderRadius: radius.borderSm,
            ),
          ).copyWith(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return colors.disabled;
              }
              if (states.contains(WidgetState.pressed)) {
                return colors.primaryPressed;
              }
              if (states.contains(WidgetState.hovered)) {
                return colors.primaryHover;
              }
              return colors.primary;
            }),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.focused)) {
                return colors.focus;
              }
              return null;
            }),
          )
        : ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          );

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _canSave ? _salvarPerfil : null,
        icon: _isSaving
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: isClaro
                      ? AlwaysStoppedAnimation<Color>(colors.textDisabled)
                      : null,
                ),
              )
            : const Icon(Icons.save),
        label: Text(
          _isSaving ? 'Salvando...' : 'Salvar Perfil',
          textAlign: isClaro ? TextAlign.center : null,
          softWrap: isClaro ? true : null,
        ),
        style: style,
      ),
    );
  }

  Widget _buildFeedbackStateBody(
    BuildContext context, {
    required Key key,
    required bool isClaro,
    required IconData icon,
    required Color iconColor,
    required Color iconBackgroundColor,
    required String title,
    required String message,
    String? actionLabel,
    IconData? actionIcon,
    Key? actionKey,
    VoidCallback? onAction,
  }) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final elevation = tfTheme.elevation;

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompact = localWidth < 460.0;
        final isTight =
            localWidth < 360.0 || (localWidth < 460.0 && textScale >= 1.5);
        final horizontalPadding =
            isTight ? spacing.md : (isCompact ? spacing.lg : spacing.xxl);
        final verticalPadding = isTight ? spacing.lg : spacing.xxl;
        final cardPadding =
            isTight ? spacing.lg : (isCompact ? spacing.xl : spacing.xxl);

        final ButtonStyle buttonStyle = isClaro
            ? ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(
                  horizontal: isTight ? spacing.lg : spacing.xl,
                  vertical: spacing.md,
                ),
                minimumSize: const Size(0, 48),
                backgroundColor: colors.primary,
                foregroundColor: colors.primaryForeground,
                disabledBackgroundColor: colors.disabled,
                disabledForegroundColor: colors.textDisabled,
                elevation: 0,
                textStyle: typography.labelLarge,
                shape: RoundedRectangleBorder(
                  borderRadius: radius.borderSm,
                ),
              ).copyWith(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return colors.disabled;
                  }
                  if (states.contains(WidgetState.pressed)) {
                    return colors.primaryPressed;
                  }
                  if (states.contains(WidgetState.hovered)) {
                    return colors.primaryHover;
                  }
                  return colors.primary;
                }),
                overlayColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return colors.focus;
                  }
                  return null;
                }),
              )
            : ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                minimumSize: const Size(0, 48),
              );

        final content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: isTight ? 44.0 : 52.0,
                    height: isTight ? 44.0 : 52.0,
                    decoration: BoxDecoration(
                      color: iconBackgroundColor,
                      borderRadius: isClaro
                          ? radius.borderMd
                          : BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: isTight ? 24.0 : 28.0,
                      color: iconColor,
                    ),
                  ),
                  SizedBox(height: isClaro ? spacing.lg : 16),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      softWrap: true,
                      style: isClaro
                          ? (isTight
                                  ? typography.sectionTitle
                                  : typography.pageTitle)
                              .copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            )
                          : const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                    ),
                  ),
                  SizedBox(height: isClaro ? spacing.sm : 8),
                  Text(
                    message,
                    softWrap: true,
                    style: isClaro
                        ? typography.bodyLarge.copyWith(
                            color: colors.textSecondary,
                            height: 1.4,
                          )
                        : TextStyle(
                            fontSize: 14,
                            color: colors.textSecondary,
                            height: 1.4,
                          ),
                  ),
                ],
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: isClaro ? spacing.xl : 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: actionKey,
                  onPressed: onAction,
                  icon: Icon(actionIcon ?? Icons.refresh),
                  label: Text(
                    actionLabel,
                    textAlign: TextAlign.center,
                    softWrap: true,
                  ),
                  style: buttonStyle,
                ),
              ),
            ],
          ],
        );

        final card = isClaro
            ? Container(
                key: key,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: radius.borderMd,
                  border: borders.allSubtle(colors.borderDefault),
                  boxShadow: elevation.raised,
                ),
                padding: EdgeInsets.all(cardPadding),
                child: content,
              )
            : Card(
                key: key,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: content,
                ),
              );

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: card,
            ),
          ),
        );
      },
    );
  }

  String _getItemId(dynamic item) {
    if (item is Regional) return item.id;
    if (item is Divisao) return item.id;
    if (item is Segmento) return item.id;
    return '';
  }
}

/// Componente visual de seção de seleção (Regionais, Divisões e Segmentos)
/// utilizado por [PerfilUsuarioView].
///
/// No tema Claro aplica tokens TFDS e cabeçalho adaptativo com quebra sob
/// largura reduzida ou texto ampliado; em Escuro e AXIA preserva integralmente
/// a apresentação anterior.
class PerfilUsuarioSectionCard<T> extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;
  final Set<String> selectedIds;
  final List<T> allItems;
  final String Function(T item) getItemId;
  final ValueChanged<Set<String>> onSelectionChanged;
  final bool Function(T item)? isItemEnabled;
  final bool editingEnabled;
  final String? disabledTooltip;
  final String? emptyParentMessage;

  const PerfilUsuarioSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
    required this.selectedIds,
    required this.allItems,
    required this.getItemId,
    required this.onSelectionChanged,
    this.isItemEnabled,
    this.editingEnabled = true,
    this.disabledTooltip,
    this.emptyParentMessage,
  });

  _ClaroSectionPalette _resolveClaroPalette(TFSemanticColors colors) {
    if (color == Colors.blue) {
      return _ClaroSectionPalette(
        accent: colors.primary,
        selectedText: colors.primaryPressed,
        selectedBg: colors.infoBackground,
        iconBg: colors.infoBackground,
      );
    }
    if (color == Colors.orange) {
      return _ClaroSectionPalette(
        accent: TFPrimitiveColors.amber700,
        selectedText: TFPrimitiveColors.amber700,
        selectedBg: TFPrimitiveColors.amber50,
        iconBg: colors.warningBackground,
      );
    }
    if (color == Colors.purple) {
      return const _ClaroSectionPalette(
        accent: Color(0xFF7E22CE),
        selectedText: Color(0xFF6B21A8),
        selectedBg: Color(0xFFF3E8FF),
        iconBg: Color(0xFFF3E8FF),
      );
    }
    return _ClaroSectionPalette(
      accent: colors.primary,
      selectedText: colors.primaryPressed,
      selectedBg: colors.selected,
      iconBg: colors.surfaceSecondary,
    );
  }

  void _toggleItemSelection({
    required String itemId,
    required bool select,
  }) {
    final newSelection = Set<String>.from(selectedIds);
    if (select) {
      newSelection.add(itemId);
    } else {
      newSelection.remove(itemId);
    }
    onSelectionChanged(newSelection);
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isClaroPerfilTheme(context);
    final availableCount = isItemEnabled != null
        ? allItems.where((item) => isItemEnabled!(item)).length
        : allItems.length;
    final counterText = isItemEnabled != null
        ? '${selectedIds.length} selecionado(s) • $availableCount disponível(is)'
        : '${selectedIds.length} selecionado(s)';

    if (!isClaro) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: Colors.grey[200]!),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _buildSectionBody(
            context,
            isClaro: false,
            isTight: false,
            useMultilineOption: false,
            availableCount: availableCount,
            counterText: counterText,
          ),
        ),
      );
    }

    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final elevation = tfTheme.elevation;

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompact = localWidth < 460.0;
        final isTight =
            localWidth < 360.0 || (localWidth < 460.0 && textScale >= 1.5);
        final useMultilineOption =
            localWidth < 340.0 || (localWidth < 460.0 && textScale >= 1.4);
        final cardPadding =
            isTight ? spacing.md : (isCompact ? spacing.lg : spacing.xl);

        return Container(
          key: Key('claro_perfil_section_$title'),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: radius.borderMd,
            border: borders.allSubtle(colors.borderDefault),
            boxShadow: elevation.raised,
          ),
          padding: EdgeInsets.all(cardPadding),
          child: _buildSectionBody(
            context,
            isClaro: true,
            isTight: isTight,
            useMultilineOption: useMultilineOption,
            availableCount: availableCount,
            counterText: counterText,
          ),
        );
      },
    );
  }

  Widget _buildClaroMultilineOption({
    required BuildContext context,
    required String itemLabel,
    required bool isSelected,
    required bool isEnabled,
    required VoidCallback? onTap,
    required _ClaroSectionPalette palette,
  }) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;

    final backgroundColor = isSelected
        ? palette.selectedBg
        : (isEnabled ? colors.surface : colors.surfaceSecondary);
    final borderColor = isSelected
        ? palette.accent
        : (isEnabled ? colors.borderDefault : colors.borderSubtle);
    final borderWidth =
        isSelected ? borders.widthDefault : borders.widthSubtle;
    final labelColor = isSelected
        ? palette.selectedText
        : (isEnabled ? colors.textPrimary : colors.textDisabled);

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: isEnabled,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: radius.borderSm,
          side: BorderSide(
            color: borderColor,
            width: borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.hover,
          focusColor: colors.focus,
          borderRadius: radius.borderSm,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1.0,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isSelected) ...[
                      Padding(
                        padding: EdgeInsets.only(top: spacing.xs),
                        child: Icon(
                          Icons.check,
                          size: 18,
                          color: palette.selectedText,
                        ),
                      ),
                      SizedBox(width: spacing.xs + spacing.xxs),
                    ],
                    Flexible(
                      child: Text(
                        itemLabel,
                        softWrap: true,
                        style: typography.bodyMedium.copyWith(
                          color: labelColor,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionBody(
    BuildContext context, {
    required bool isClaro,
    required bool isTight,
    required bool useMultilineOption,
    required int availableCount,
    required String counterText,
  }) {
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final typography = tfTheme.typography;
    final spacing = tfTheme.spacing;
    final radius = tfTheme.radius;
    final borders = tfTheme.borders;
    final claroPalette = _resolveClaroPalette(colors);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isClaro)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.md,
              runSpacing: spacing.sm,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: isTight ? 28.0 : 32.0,
                      height: isTight ? 28.0 : 32.0,
                      decoration: BoxDecoration(
                        color: claroPalette.iconBg,
                        borderRadius: radius.borderSm,
                      ),
                      child: Icon(
                        icon,
                        color: claroPalette.accent,
                        size: isTight ? 16.0 : 18.0,
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Flexible(
                      child: Text(
                        title,
                        style: typography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.sm + spacing.xxs,
                    vertical: spacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: radius.borderSm,
                    border: borders.allSubtle(colors.borderSubtle),
                  ),
                  child: Text(
                    counterText,
                    softWrap: true,
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                counterText,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        if (emptyParentMessage != null && availableCount == 0) ...[
          SizedBox(height: isClaro ? spacing.md : 10),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isClaro ? spacing.md : 10,
              vertical: isClaro ? spacing.sm : 6,
            ),
            decoration: BoxDecoration(
              color: isClaro ? TFPrimitiveColors.amber50 : Colors.amber[50],
              borderRadius:
                  isClaro ? radius.borderSm : BorderRadius.circular(6),
              border: isClaro
                  ? borders.allSubtle(colors.warning.withValues(alpha: 0.4))
                  : Border.all(color: Colors.amber[200]!),
            ),
            child: Row(
              crossAxisAlignment: isClaro
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: isClaro ? spacing.xxs : 0),
                  child: Icon(
                    Icons.info_outline,
                    size: isClaro ? 16 : 15,
                    color: isClaro
                        ? TFPrimitiveColors.amber700
                        : Colors.amber[800],
                  ),
                ),
                SizedBox(width: isClaro ? spacing.sm : 6),
                Expanded(
                  child: Text(
                    emptyParentMessage!,
                    style: isClaro
                        ? typography.bodySmall.copyWith(
                            color: colors.warningForeground,
                            height: 1.35,
                          )
                        : TextStyle(fontSize: 12, color: Colors.amber[900]),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: isClaro ? spacing.md + spacing.xxs : 14),
        if (items.isEmpty)
          Padding(
            padding: EdgeInsets.all(isClaro ? spacing.lg : 16),
            child: Center(
              child: Text(
                'Nenhum item disponível',
                textAlign: isClaro ? TextAlign.center : null,
                style: isClaro
                    ? typography.bodyMedium.copyWith(
                        color: colors.textSecondary,
                      )
                    : TextStyle(color: Colors.grey[600]),
              ),
            ),
          )
        else
          Wrap(
            spacing: isClaro ? spacing.sm : 8,
            runSpacing: isClaro ? spacing.sm : 8,
            children: items.asMap().entries.map((entry) {
              final index = entry.key;
              final itemLabel = entry.value;
              final rawItem = allItems[index];
              final itemId = getItemId(rawItem);
              final isSelected = selectedIds.contains(itemId);
              final isAvailable = isItemEnabled?.call(rawItem) ?? true;
              final isEnabled = isAvailable && editingEnabled;

              final Widget chip = isClaro && useMultilineOption
                  ? _buildClaroMultilineOption(
                      context: context,
                      itemLabel: itemLabel,
                      isSelected: isSelected,
                      isEnabled: isEnabled,
                      onTap: isEnabled
                          ? () => _toggleItemSelection(
                                itemId: itemId,
                                select: !isSelected,
                              )
                          : null,
                      palette: claroPalette,
                    )
                  : FilterChip(
                      label: Text(itemLabel, softWrap: isClaro ? true : null),
                      selected: isSelected,
                      onSelected: isEnabled
                          ? (selected) => _toggleItemSelection(
                                itemId: itemId,
                                select: selected,
                              )
                          : null,
                      selectedColor: isClaro
                          ? claroPalette.selectedBg
                          : color.withValues(alpha: 0.18),
                      checkmarkColor:
                          isClaro ? claroPalette.selectedText : color,
                      backgroundColor: isClaro
                          ? (isEnabled ? colors.surface : colors.surfaceSecondary)
                          : (isEnabled ? Colors.white : Colors.grey[100]),
                      disabledColor:
                          isClaro ? colors.surfaceSecondary : Colors.grey[100],
                      padding: isClaro
                          ? EdgeInsets.symmetric(
                              horizontal: spacing.sm,
                              vertical: spacing.xs,
                            )
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            isClaro ? radius.borderSm : BorderRadius.circular(8),
                        side: BorderSide(
                          color: isClaro
                              ? (isSelected
                                  ? claroPalette.accent
                                  : (isEnabled
                                      ? colors.borderDefault
                                      : colors.borderSubtle))
                              : (isSelected
                                  ? color
                                  : (isEnabled
                                      ? Colors.grey[300]!
                                      : Colors.grey[200]!)),
                          width: isClaro
                              ? (isSelected
                                  ? borders.widthDefault
                                  : borders.widthSubtle)
                              : (isSelected ? 1.5 : 1.0),
                        ),
                      ),
                      labelStyle: isClaro
                          ? typography.bodyMedium.copyWith(
                              color: isSelected
                                  ? claroPalette.selectedText
                                  : (isEnabled
                                      ? colors.textPrimary
                                      : colors.textDisabled),
                              fontWeight:
                                  isSelected ? FontWeight.w600 : FontWeight.w500,
                            )
                          : TextStyle(
                              color: isSelected
                                  ? color
                                  : (isEnabled
                                      ? Colors.black87
                                      : Colors.grey[400]),
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                    );

              if (!isAvailable) {
                return Opacity(
                  opacity: isClaro ? 0.55 : 0.38,
                  child: Tooltip(
                    message: disabledTooltip ??
                        'Não disponível para a seleção atual',
                    child: chip,
                  ),
                );
              }

              return chip;
            }).toList(),
          ),
      ],
    );
  }
}

@immutable
class _ClaroSectionPalette {
  final Color accent;
  final Color selectedText;
  final Color selectedBg;
  final Color iconBg;

  const _ClaroSectionPalette({
    required this.accent,
    required this.selectedText,
    required this.selectedBg,
    required this.iconBg,
  });
}
