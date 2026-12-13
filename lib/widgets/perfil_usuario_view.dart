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

class PerfilUsuarioView extends StatefulWidget {
  const PerfilUsuarioView({super.key});

  @override
  State<PerfilUsuarioView> createState() => _PerfilUsuarioViewState();
}

class _PerfilUsuarioViewState extends State<PerfilUsuarioView> {
  final AuthServiceSimples _authService = AuthServiceSimples();
  final UsuarioService _usuarioService = UsuarioService();
  final RegionalService _regionalService = RegionalService();
  final DivisaoService _divisaoService = DivisaoService();
  final SegmentoService _segmentoService = SegmentoService();

  bool _isLoading = true;
  bool _isSaving = false;

  Usuario? _usuario;
  List<Regional> _todasRegionais = [];
  List<Divisao> _todasDivisoes = [];
  List<Segmento> _todosSegmentos = [];

  Set<String> _selectedRegionalIds = {};
  Set<String> _selectedDivisaoIds = {};
  Set<String> _selectedSegmentoIds = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Carregar usuário atual
      final usuario = _authService.currentUser;
      if (usuario == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Usuário não autenticado')),
          );
          Navigator.pop(context);
        }
        return;
      }

      // Recarregar usuário com perfil completo
      final usuarioCompleto = await _usuarioService.obterUsuarioPorId(usuario.id!);
      if (usuarioCompleto == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Erro ao carregar perfil do usuário')),
          );
        }
        return;
      }

      // Carregar todas as opções disponíveis
      final regionais = await _regionalService.getAllRegionais();
      final divisoes = await _divisaoService.getAllDivisoes();
      final segmentos = await _segmentoService.getAllSegmentos();

      setState(() {
        _usuario = usuarioCompleto;
        _todasRegionais = regionais;
        _todasDivisoes = divisoes;
        _todosSegmentos = segmentos;

        // Inicializar seleções com o perfil atual
        _selectedRegionalIds = Set.from(usuarioCompleto.regionalIds);
        _selectedDivisaoIds = Set.from(usuarioCompleto.divisaoIds);
        _selectedSegmentoIds = Set.from(usuarioCompleto.segmentoIds);

        _isLoading = false;
      });
    } catch (e) {
      print('Erro ao carregar dados: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar dados: $e')),
        );
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _salvarPerfil() async {
    if (_usuario == null || _usuario!.id == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      // Remover todas as associações antigas
      await _usuarioService.removerPerfilCompleto(_usuario!.id!);

      // Adicionar novas associações
      await _usuarioService.atualizarPerfil(
        usuarioId: _usuario!.id!,
        regionalIds: _selectedRegionalIds.toList(),
        divisaoIds: _selectedDivisaoIds.toList(),
        segmentoIds: _selectedSegmentoIds.toList(),
      );

      // Recarregar usuário atualizado
      final usuarioAtualizado = await _usuarioService.obterUsuarioPorId(_usuario!.id!);
      if (usuarioAtualizado != null) {
        print('✅ Perfil atualizado carregado:');
        print('   Regional IDs: ${usuarioAtualizado.regionalIds}');
        print('   Divisão IDs: ${usuarioAtualizado.divisaoIds}');
        print('   Segmento IDs: ${usuarioAtualizado.segmentoIds}');

        // Atualizar no AuthService e no cache (para não perder perfil ao voltar para atividades)
        await _authService.atualizarUsuarioAtual(usuarioAtualizado);
        print('✅ Usuário atualizado no AuthService e no cache');
      } else {
        print('❌ Erro: Não foi possível recarregar o usuário atualizado');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perfil salvo com sucesso! Recarregue a tela para ver as tarefas.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        // Recarregar dados do perfil
        await _loadData();

        // Navegar de volta e passar resultado para recarregar tarefas
        if (context.mounted) {
          Navigator.pop(context, true); // true indica que o perfil foi atualizado
        }
      }
    } catch (e) {
      print('Erro ao salvar perfil: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar perfil: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isClaroPerfilTheme(context);
    final tfTheme = context.tfTheme;
    final colors = tfTheme.colors;
    final spacing = tfTheme.spacing;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: isClaro ? colors.background : null,
        appBar: AppBar(
          title: const Text('Meu Perfil'),
        ),
        body: Center(
          child: CircularProgressIndicator(
            color: isClaro ? colors.primary : null,
          ),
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

          // Regionais
          PerfilUsuarioSectionCard<Regional>(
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

          SizedBox(height: buttonGap),

          // Botão salvar
          _buildSaveButton(context, isClaro: isClaro),
        ],
      );
    }

    return Scaffold(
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
              icon: const Icon(Icons.save),
              onPressed: _salvarPerfil,
              tooltip: 'Salvar perfil',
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
        onPressed: _isSaving ? null : _salvarPerfil,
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
              final isEnabled =
                  isItemEnabled == null || isItemEnabled!(rawItem);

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

              if (!isEnabled) {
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
