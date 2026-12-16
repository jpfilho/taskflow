import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/divisao.dart';
import '../models/regional.dart';
import '../models/segmento.dart';
import '../services/regional_service.dart';
import '../services/segmento_service.dart';
import '../services/divisao_service.dart';
import '../config/supabase_config.dart';

bool isDivisaoFormLightTheme(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) {
    return false;
  }
  final colors = context.tfColors;
  final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      colors.textPrimary == TFPrimitiveColors.axiaNavy;
  return !isAxia;
}

class DivisaoFormDialog extends StatefulWidget {
  final Divisao? divisao;

  const DivisaoFormDialog({
    super.key,
    this.divisao,
  });

  @override
  State<DivisaoFormDialog> createState() => _DivisaoFormDialogState();
}

class _DivisaoFormDialogState extends State<DivisaoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _divisaoFieldKey = GlobalKey();
  final _regionaisSectionKey = GlobalKey();
  final _segmentosSectionKey = GlobalKey();
  late TextEditingController _divisaoController;
  final FocusNode _divisaoFocusNode = FocusNode();
  RegionalService? _regionalServiceInstance;
  SegmentoService? _segmentoServiceInstance;
  DivisaoService? _divisaoServiceInstance;
  RegionalService get _regionalService =>
      _regionalServiceInstance ??= RegionalService();
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();
  DivisaoService get _divisaoService =>
      _divisaoServiceInstance ??= DivisaoService();
  List<Regional> _regionais = [];
  List<Segmento> _segmentos = [];
  List<String> _selectedRegionalIds = [];
  List<String> _selectedSegmentoIds = [];
  bool _isLoadingRegionais = true;
  bool _isLoadingSegmentos = true;
  bool _isSaving = false;
  String? _regionalValidationError;
  String? _segmentoValidationError;
  final Map<String, TextEditingController> _telegramChatIdControllers = {};
  final Map<String, FocusNode> _telegramFocusNodes = {};

  @override
  void initState() {
    super.initState();
    _divisaoController = TextEditingController(
      text: widget.divisao?.divisao ?? '',
    );

    if (widget.divisao != null) {
      if (widget.divisao!.regionalIds.isNotEmpty) {
        _selectedRegionalIds = List<String>.from(widget.divisao!.regionalIds);
      } else if (widget.divisao!.regionalId.isNotEmpty) {
        _selectedRegionalIds = [widget.divisao!.regionalId];
      }

      if (widget.divisao!.segmentoIds.isNotEmpty) {
        _selectedSegmentoIds = List<String>.from(widget.divisao!.segmentoIds);
      }
    }

    _loadRegionais();
    _loadSegmentos().then((_) {
      if (widget.divisao != null) {
        _loadTelegramChatIds();
      }
    }).catchError((e) {
      print('Erro ao carregar segmentos: $e');
    });
  }

  Future<void> _loadTelegramChatIds() async {
    if (widget.divisao == null || widget.divisao!.segmentoIds.isEmpty) {
      return;
    }

    try {
      final supabase = SupabaseConfig.client;
      final divisaoId = widget.divisao!.id;

      final divisaoCompleta = await _divisaoService.getDivisaoById(divisaoId);
      if (!mounted || divisaoCompleta == null) {
        return;
      }

      for (var regionalId in divisaoCompleta.regionalIds) {
        for (var segmentoId in divisaoCompleta.segmentoIds) {
          final comunidade = await supabase
              .from('comunidades')
              .select('id')
              .eq('regional_id', regionalId)
              .eq('divisao_id', divisaoId)
              .eq('segmento_id', segmentoId)
              .maybeSingle();

          if (comunidade != null && comunidade['id'] != null) {
            final telegramCommunity = await supabase
                .from('telegram_communities')
                .select('telegram_chat_id')
                .eq('community_id', comunidade['id'])
                .maybeSingle();

            if (telegramCommunity != null && telegramCommunity['telegram_chat_id'] != null) {
              final chatId = telegramCommunity['telegram_chat_id'].toString();
              if (!_telegramChatIdControllers.containsKey(segmentoId)) {
                _telegramChatIdControllers[segmentoId] = TextEditingController();
              }
              _telegramChatIdControllers[segmentoId]!.text = chatId;
            }
          }
        }
      }
    } catch (e) {
      print('Erro ao carregar Chat IDs do Telegram: $e');
    }
  }

  TextEditingController _getChatIdController(String segmentoId) {
    if (!_telegramChatIdControllers.containsKey(segmentoId)) {
      _telegramChatIdControllers[segmentoId] = TextEditingController();
    }
    return _telegramChatIdControllers[segmentoId]!;
  }

  FocusNode _getTelegramFocusNode(String segmentoId) {
    return _telegramFocusNodes.putIfAbsent(segmentoId, FocusNode.new);
  }

  void _disposeLater(ChangeNotifier? notifier) {
    if (notifier == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifier.dispose();
    });
  }

  @override
  void dispose() {
    _divisaoController.dispose();
    _divisaoFocusNode.dispose();
    for (var controller in _telegramChatIdControllers.values) {
      controller.dispose();
    }
    _telegramChatIdControllers.clear();
    for (final focusNode in _telegramFocusNodes.values) {
      focusNode.dispose();
    }
    _telegramFocusNodes.clear();
    super.dispose();
  }

  Future<void> _loadRegionais() async {
    setState(() {
      _isLoadingRegionais = true;
    });

    try {
      final regionais = await _regionalService.getAllRegionais();
      if (!mounted) return;
      setState(() {
        _regionais = regionais;
        _isLoadingRegionais = false;

        // Se for criação e nenhuma selecionada, não pré-seleciona para o usuário escolher conscientemente
      });
    } catch (e) {
      debugPrint('Erro ao carregar regionais: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingRegionais = false;
      });
    }
  }

  Future<void> _loadSegmentos() async {
    setState(() {
      _isLoadingSegmentos = true;
    });

    try {
      final segmentos = await _segmentoService.getAllSegmentos();
      if (!mounted) return;
      setState(() {
        _segmentos = segmentos;
        _isLoadingSegmentos = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar segmentos: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingSegmentos = false;
      });
    }
  }

  void _toggleRegional(String regionalId) {
    setState(() {
      if (_selectedRegionalIds.contains(regionalId)) {
        _selectedRegionalIds.remove(regionalId);
      } else {
        _selectedRegionalIds.add(regionalId);
        _regionalValidationError = null;
      }
    });
  }

  void _toggleSegmento(String segmentoId) {
    TextEditingController? controllerToDispose;
    FocusNode? focusNodeToDispose;

    setState(() {
      if (_selectedSegmentoIds.contains(segmentoId)) {
        _selectedSegmentoIds.remove(segmentoId);
        controllerToDispose = _telegramChatIdControllers.remove(segmentoId);
        focusNodeToDispose = _telegramFocusNodes.remove(segmentoId);
      } else {
        _selectedSegmentoIds.add(segmentoId);
        _segmentoValidationError = null;
        _telegramChatIdControllers.putIfAbsent(
          segmentoId,
          TextEditingController.new,
        );
      }
    });

    _disposeLater(controllerToDispose);
    _disposeLater(focusNodeToDispose);
  }

  void _save() {
    final isLight = isDivisaoFormLightTheme(context);

    if (!_formKey.currentState!.validate()) {
      if (isLight) {
        _divisaoFocusNode.requestFocus();
        final fieldContext = _divisaoFieldKey.currentContext;
        if (fieldContext != null) {
          Scrollable.ensureVisible(fieldContext, duration: Duration.zero);
        }
      }
      return;
    }

    if (_selectedRegionalIds.isEmpty) {
      if (isLight) {
        setState(() {
          _regionalValidationError = 'Selecione pelo menos uma regional';
        });
        final sectionContext = _regionaisSectionKey.currentContext;
        if (sectionContext != null) {
          Scrollable.ensureVisible(sectionContext, duration: Duration.zero);
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione pelo menos uma regional'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedSegmentoIds.isEmpty) {
      if (isLight) {
        setState(() {
          _segmentoValidationError = 'Selecione pelo menos um segmento';
        });
        final sectionContext = _segmentosSectionKey.currentContext;
        if (sectionContext != null) {
          Scrollable.ensureVisible(sectionContext, duration: Duration.zero);
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione pelo menos um segmento'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    // Mapear nomes de regionais
    final regionaisNomes = _regionais
        .where((r) => _selectedRegionalIds.contains(r.id))
        .map((r) => r.regional)
        .toList();

    // Mapear nomes de segmentos
    final segmentosNomes = _segmentos
        .where((s) => _selectedSegmentoIds.contains(s.id))
        .map((s) => s.segmento)
        .toList();

    // Preservar regional legada estável
    String legacyRegionalId = '';
    String legacyRegionalNome = '';

    if (widget.divisao != null && _selectedRegionalIds.contains(widget.divisao!.regionalId)) {
      legacyRegionalId = widget.divisao!.regionalId;
      legacyRegionalNome = widget.divisao!.regional;
    } else if (_selectedRegionalIds.isNotEmpty) {
      legacyRegionalId = _selectedRegionalIds.first;
      final matchReg = _regionais.where((r) => r.id == legacyRegionalId);
      legacyRegionalNome = matchReg.isNotEmpty ? matchReg.first.regional : '';
    }

    final divisao = Divisao(
      id: widget.divisao?.id ?? '',
      divisao: _divisaoController.text.trim(),
      regionalId: legacyRegionalId,
      regional: legacyRegionalNome,
      regionalIds: _selectedRegionalIds,
      regionais: regionaisNomes,
      segmentoIds: _selectedSegmentoIds,
      segmentos: segmentosNomes,
      createdAt: widget.divisao?.createdAt,
      updatedAt: DateTime.now(),
    );

    final telegramChatIds = <String, String>{};
    for (var segmentoId in _selectedSegmentoIds) {
      final controller = _telegramChatIdControllers[segmentoId];
      if (controller != null) {
        var chatId = controller.text.trim();
        if (chatId.isNotEmpty) {
          chatId = chatId.replaceAll(RegExp(r'[^0-9-]'), '');

          if (chatId.isNotEmpty && chatId.startsWith('-') && chatId.length >= 10) {
            telegramChatIds[segmentoId] = chatId;
          }
        }
      }
    }

    Navigator.of(context).pop({
      'divisao': divisao,
      'telegram_chat_ids': telegramChatIds.isEmpty ? null : telegramChatIds,
    });
  }

  String _getRegionalDisplayText(Regional regional) {
    return '${regional.regional} (${regional.empresa})';
  }

  @override
  Widget build(BuildContext context) {
    if (!isDivisaoFormLightTheme(context)) {
      return _buildLegacyDialog(context);
    }
    return DivisaoFormLightPresentation(
      isEditing: widget.divisao != null,
      formKey: _formKey,
      divisaoFieldKey: _divisaoFieldKey,
      regionaisSectionKey: _regionaisSectionKey,
      segmentosSectionKey: _segmentosSectionKey,
      divisaoController: _divisaoController,
      divisaoFocusNode: _divisaoFocusNode,
      regionais: _regionais,
      segmentos: _segmentos,
      selectedRegionalIds: _selectedRegionalIds,
      selectedSegmentoIds: _selectedSegmentoIds,
      isLoadingRegionais: _isLoadingRegionais,
      isLoadingSegmentos: _isLoadingSegmentos,
      isSaving: _isSaving,
      regionalValidationError: _regionalValidationError,
      segmentoValidationError: _segmentoValidationError,
      regionalDisplayText: _getRegionalDisplayText,
      chatIdControllerFor: _getChatIdController,
      telegramFocusNodeFor: _getTelegramFocusNode,
      onToggleRegional: _toggleRegional,
      onToggleSegmento: _toggleSegmento,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final isEditing = widget.divisao != null;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFFormDialog(
      title: isEditing ? 'Editar Divisão' : 'Nova Divisão',
      subtitle: 'Configure as regionais de atuação e segmentos vinculados.',
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Divisão',
      isSaving: _isSaving,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TFTextField(
              label: 'Divisão',
              controller: _divisaoController,
              required: true,
              hint: 'Informe o nome da divisão (ex: NEPTMC)',
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Campo obrigatório';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),

            // SELEÇÃO MÚLTIPLA DE REGIONAIS
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Regionais de Atuação *',
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_selectedRegionalIds.isNotEmpty)
                  Text(
                    '${_selectedRegionalIds.length} selecionada(s)',
                    style: typography.bodySmall.copyWith(color: colors.primary),
                  ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              padding: EdgeInsets.all(spacing.sm),
              child: _isLoadingRegionais
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : _regionais.isEmpty
                      ? Padding(
                          padding: EdgeInsets.all(spacing.sm),
                          child: Text(
                            'Nenhuma regional cadastrada',
                            style: typography.bodySmall.copyWith(color: colors.textSecondary),
                          ),
                        )
                      : Column(
                          children: _regionais.map((regional) {
                            final isSelected = _selectedRegionalIds.contains(regional.id);
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedRegionalIds.remove(regional.id);
                                  } else {
                                    _selectedRegionalIds.add(regional.id);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.xs,
                                  vertical: spacing.xs,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _getRegionalDisplayText(regional),
                                        style: typography.bodyMedium.copyWith(
                                          color: isSelected ? colors.textPrimary : colors.textSecondary,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                    Checkbox(
                                      value: isSelected,
                                      onChanged: (value) {
                                        setState(() {
                                          if (value == true) {
                                            _selectedRegionalIds.add(regional.id);
                                          } else {
                                            _selectedRegionalIds.remove(regional.id);
                                          }
                                        });
                                      },
                                      activeColor: colors.primary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(TFRadius.r4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
            ),
            SizedBox(height: spacing.md),

            // SELEÇÃO MÚLTIPLA DE SEGMENTOS
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Segmentos *',
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_selectedSegmentoIds.isNotEmpty)
                  Text(
                    '${_selectedSegmentoIds.length} selecionado(s)',
                    style: typography.bodySmall.copyWith(color: colors.primary),
                  ),
              ],
            ),
            SizedBox(height: spacing.xs),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              padding: EdgeInsets.all(spacing.sm),
              child: _isLoadingSegmentos
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : _segmentos.isEmpty
                      ? Padding(
                          padding: EdgeInsets.all(spacing.sm),
                          child: Text(
                            'Nenhum segmento disponível',
                            style: typography.bodySmall.copyWith(color: colors.textSecondary),
                          ),
                        )
                      : Column(
                          children: _segmentos.map((segmento) {
                            final isSelected = _selectedSegmentoIds.contains(segmento.id);
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedSegmentoIds.remove(segmento.id);
                                    final removedController =
                                        _telegramChatIdControllers.remove(segmento.id);
                                    if (removedController != null) {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                        removedController.dispose();
                                      });
                                    }
                                  } else {
                                    _selectedSegmentoIds.add(segmento.id);
                                    if (!_telegramChatIdControllers.containsKey(segmento.id)) {
                                      _telegramChatIdControllers[segmento.id] = TextEditingController();
                                    }
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(TFRadius.r8),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.xs,
                                  vertical: spacing.xs,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        segmento.segmento,
                                        style: typography.bodyMedium.copyWith(
                                          color: isSelected ? colors.textPrimary : colors.textSecondary,
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                    Checkbox(
                                      value: isSelected,
                                      onChanged: (value) {
                                        setState(() {
                                          if (value == true) {
                                            _selectedSegmentoIds.add(segmento.id);
                                            if (!_telegramChatIdControllers.containsKey(segmento.id)) {
                                              _telegramChatIdControllers[segmento.id] = TextEditingController();
                                            }
                                          } else {
                                            _selectedSegmentoIds.remove(segmento.id);
                                            final removedController =
                                                _telegramChatIdControllers.remove(segmento.id);
                                            if (removedController != null) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                removedController.dispose();
                                              });
                                            }
                                          }
                                        });
                                      },
                                      activeColor: colors.primary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(TFRadius.r4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
            ),
            if (_selectedSegmentoIds.isNotEmpty) ...[
              SizedBox(height: spacing.lg),
              Divider(color: colors.borderSubtle),
              SizedBox(height: spacing.sm),
              Row(
                children: [
                  Icon(Icons.send_rounded, size: 16, color: colors.primary),
                  SizedBox(width: spacing.xs),
                  Text(
                    'Chat IDs do Telegram (Opcional)',
                    style: typography.cardTitle.copyWith(color: colors.textPrimary),
                  ),
                ],
              ),
              SizedBox(height: spacing.xs),
              Text(
                'Configure o ID numérico do grupo do Telegram para notificações automáticas das comunidades.',
                style: typography.bodySmall.copyWith(color: colors.textSecondary),
              ),
              SizedBox(height: spacing.md),
              ..._selectedSegmentoIds.map((segmentoId) {
                final segmento = _segmentos.firstWhere(
                  (s) => s.id == segmentoId,
                  orElse: () => Segmento(
                    id: segmentoId,
                    segmento: 'Segmento',
                  ),
                );
                final controller = _getChatIdController(segmentoId);
                return Padding(
                  padding: EdgeInsets.only(bottom: spacing.md),
                  child: TFTextField(
                    label: 'Chat ID - ${segmento.segmento}',
                    controller: controller,
                    hint: 'Ex: -1001234567890',
                    helperText: 'ID do grupo Telegram para as comunidades deste segmento',
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class DivisaoFormLightPresentation extends StatelessWidget {
  static const String dialogSubtitle =
      'Configure as regionais de atuação e segmentos vinculados.';

  final bool isEditing;
  final GlobalKey<FormState> formKey;
  final GlobalKey? divisaoFieldKey;
  final GlobalKey? regionaisSectionKey;
  final GlobalKey? segmentosSectionKey;
  final TextEditingController divisaoController;
  final FocusNode? divisaoFocusNode;
  final List<Regional> regionais;
  final List<Segmento> segmentos;
  final List<String> selectedRegionalIds;
  final List<String> selectedSegmentoIds;
  final bool isLoadingRegionais;
  final bool isLoadingSegmentos;
  final bool isSaving;
  final String? regionalValidationError;
  final String? segmentoValidationError;
  final String Function(Regional regional) regionalDisplayText;
  final TextEditingController Function(String segmentoId) chatIdControllerFor;
  final FocusNode Function(String segmentoId)? telegramFocusNodeFor;
  final ValueChanged<String> onToggleRegional;
  final ValueChanged<String> onToggleSegmento;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  const DivisaoFormLightPresentation({
    super.key,
    required this.isEditing,
    required this.formKey,
    this.divisaoFieldKey,
    this.regionaisSectionKey,
    this.segmentosSectionKey,
    required this.divisaoController,
    this.divisaoFocusNode,
    required this.regionais,
    required this.segmentos,
    required this.selectedRegionalIds,
    required this.selectedSegmentoIds,
    this.isLoadingRegionais = false,
    this.isLoadingSegmentos = false,
    this.isSaving = false,
    this.regionalValidationError,
    this.segmentoValidationError,
    required this.regionalDisplayText,
    required this.chatIdControllerFor,
    this.telegramFocusNodeFor,
    required this.onToggleRegional,
    required this.onToggleSegmento,
    required this.onSave,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final mediaQuery = MediaQuery.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0);
    final availableDialogHeight =
        mediaQuery.size.height - mediaQuery.viewInsets.bottom - (spacing.lg * 2);
    final useScrollableSubtitle = availableDialogHeight < 460 ||
        (mediaQuery.size.width < TFBreakpoints.xs && textScale >= 1.5);

    return TFFormDialog(
      title: isEditing ? 'Editar Divisão' : 'Nova Divisão',
      subtitle: useScrollableSubtitle ? null : dialogSubtitle,
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Divisão',
      isSaving: isSaving,
      onSave: onSave,
      onCancel: onCancel,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (useScrollableSubtitle) ...[
              Text(
                dialogSubtitle,
                softWrap: true,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: spacing.md),
            ],
            Column(
              key: divisaoFieldKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLightFieldLabel(
                  context,
                  label: 'Divisão',
                  required: true,
                ),
                TFTextField(
                  controller: divisaoController,
                  focusNode: divisaoFocusNode,
                  hint: 'Informe o nome da divisão (ex: NEPTMC)',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Campo obrigatório';
                    }
                    return null;
                  },
                ),
              ],
            ),
            SizedBox(height: spacing.md),

            // SELEÇÃO MÚLTIPLA DE REGIONAIS
            Column(
              key: regionaisSectionKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLightSectionHeader(
                  context,
                  title: 'Regionais de Atuação *',
                  countLabel: selectedRegionalIds.isNotEmpty
                      ? '${selectedRegionalIds.length} selecionada(s)'
                      : null,
                ),
                SizedBox(height: spacing.xs),
                _buildLightMultiSelectContainer(
                  context,
                  isLoading: isLoadingRegionais,
                  loadingLabel: 'Carregando regionais',
                  isEmpty: regionais.isEmpty,
                  emptyMessage: 'Nenhuma regional cadastrada',
                  errorText: regionalValidationError,
                  itemCount: regionais.length,
                  itemBuilder: (index) {
                    final regional = regionais[index];
                    final isSelected = selectedRegionalIds.contains(regional.id);
                    return _LightSelectableCheckboxTile(
                      label: regionalDisplayText(regional),
                      selected: isSelected,
                      onToggle: () => onToggleRegional(regional.id),
                    );
                  },
                ),
              ],
            ),
            SizedBox(height: spacing.md),

            // SELEÇÃO MÚLTIPLA DE SEGMENTOS
            Column(
              key: segmentosSectionKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLightSectionHeader(
                  context,
                  title: 'Segmentos *',
                  countLabel: selectedSegmentoIds.isNotEmpty
                      ? '${selectedSegmentoIds.length} selecionado(s)'
                      : null,
                ),
                SizedBox(height: spacing.xs),
                _buildLightMultiSelectContainer(
                  context,
                  isLoading: isLoadingSegmentos,
                  loadingLabel: 'Carregando segmentos',
                  isEmpty: segmentos.isEmpty,
                  emptyMessage: 'Nenhum segmento disponível',
                  errorText: segmentoValidationError,
                  itemCount: segmentos.length,
                  itemBuilder: (index) {
                    final segmento = segmentos[index];
                    final isSelected = selectedSegmentoIds.contains(segmento.id);
                    return _LightSelectableCheckboxTile(
                      label: segmento.segmento,
                      selected: isSelected,
                      onToggle: () => onToggleSegmento(segmento.id),
                    );
                  },
                ),
              ],
            ),

            if (selectedSegmentoIds.isNotEmpty)
              _buildLightTelegramSection(context),
          ],
        ),
      ),
    );
  }

  Widget _buildLightFieldLabel(
    BuildContext context, {
    required String label,
    bool required = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.xs),
      child: Wrap(
        spacing: spacing.xxs,
        runSpacing: spacing.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            softWrap: true,
            style: typography.labelMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
          if (required)
            Text(
              '*',
              style: typography.labelMedium.copyWith(
                color: colors.danger,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLightSectionHeader(
    BuildContext context, {
    required String title,
    String? countLabel,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        children: [
          Text(
            title,
            softWrap: true,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (countLabel != null)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xxs,
              ),
              decoration: BoxDecoration(
                color: colors.selected,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                countLabel,
                softWrap: true,
                style: typography.bodySmall.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLightMultiSelectContainer(
    BuildContext context, {
    required bool isLoading,
    required String loadingLabel,
    required bool isEmpty,
    required String emptyMessage,
    required String? errorText,
    required int itemCount,
    required Widget Function(int index) itemBuilder,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final hasError = errorText != null && errorText.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: colors.surfaceSecondary.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(TFRadius.r12),
            border: Border.all(
              color: hasError ? colors.danger : colors.borderDefault,
              width: hasError ? 1.5 : 1.0,
            ),
          ),
          padding: EdgeInsets.all(spacing.sm),
          child: isLoading
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(spacing.sm),
                    child: Semantics(
                      label: loadingLabel,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(spacing.sm),
                      child: Text(
                        emptyMessage,
                        softWrap: true,
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < itemCount; i++) ...[
                          if (i > 0) SizedBox(height: spacing.xs),
                          itemBuilder(i),
                        ],
                      ],
                    ),
        ),
        if (errorText != null && errorText.isNotEmpty) ...[
          SizedBox(height: spacing.xs),
          Text(
            errorText,
            softWrap: true,
            style: typography.caption.copyWith(
              color: colors.danger,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLightTelegramSection(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: spacing.lg),
        Divider(color: colors.borderSubtle),
        SizedBox(height: spacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.send_rounded, size: 16, color: colors.primary),
            ),
            SizedBox(width: spacing.xs),
            Expanded(
              child: Text(
                'Chat IDs do Telegram (Opcional)',
                softWrap: true,
                style: typography.cardTitle.copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.xs),
        Text(
          'Configure o ID numérico do grupo do Telegram para notificações automáticas das comunidades.',
          softWrap: true,
          style: typography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        SizedBox(height: spacing.md),
        ...selectedSegmentoIds.map((segmentoId) {
          final segmento = segmentos.firstWhere(
            (s) => s.id == segmentoId,
            orElse: () => Segmento(
              id: segmentoId,
              segmento: 'Segmento',
            ),
          );
          final controller = chatIdControllerFor(segmentoId);
          final focusNode = telegramFocusNodeFor?.call(segmentoId);
          return Padding(
            padding: EdgeInsets.only(bottom: spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLightFieldLabel(
                  context,
                  label: 'Chat ID - ${segmento.segmento}',
                ),
                TFTextField(
                  controller: controller,
                  focusNode: focusNode,
                  hint: 'Ex: -1001234567890',
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'ID do grupo Telegram para as comunidades deste segmento',
                  softWrap: true,
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _LightSelectableCheckboxTile extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onToggle;

  const _LightSelectableCheckboxTile({
    required this.label,
    required this.selected,
    required this.onToggle,
  });

  @override
  State<_LightSelectableCheckboxTile> createState() =>
      _LightSelectableCheckboxTileState();
}

class _LightSelectableCheckboxTileState
    extends State<_LightSelectableCheckboxTile> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Semantics(
      container: true,
      checked: widget.selected,
      label: widget.label,
      onTap: widget.onToggle,
      child: Material(
        color: widget.selected ? colors.selected : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
          side: BorderSide(
            color: _isFocused
                ? colors.borderFocus
                : (widget.selected
                    ? colors.primary.withValues(alpha: 0.35)
                    : colors.borderSubtle),
            width: _isFocused ? 2.0 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onToggle,
          onFocusChange: (focused) {
            if (_isFocused != focused) {
              setState(() => _isFocused = focused);
            }
            if (focused && mounted && Scrollable.maybeOf(context) != null) {
              Scrollable.ensureVisible(
                context,
                alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
                duration: Duration.zero,
              );
            }
          },
          hoverColor: colors.hover,
          focusColor: colors.focus.withValues(alpha: 0.25),
          splashColor: colors.selected,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        widget.label,
                        softWrap: true,
                        style: typography.bodyMedium.copyWith(
                          color: widget.selected
                              ? colors.textPrimary
                              : colors.textSecondary,
                          fontWeight: widget.selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: spacing.xs),
                  ExcludeFocus(
                    child: ExcludeSemantics(
                      child: Checkbox(
                        value: widget.selected,
                        onChanged: (_) => widget.onToggle(),
                        activeColor: colors.primary,
                        checkColor: colors.primaryForeground,
                        side: BorderSide(
                          color: colors.borderStrong,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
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
}
