import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/local.dart';
import '../models/regional.dart';
import '../models/divisao.dart';
import '../models/segmento.dart';
import '../services/regional_service.dart';
import '../services/divisao_service.dart';
import '../services/segmento_service.dart';

class LocalFormDialog extends StatefulWidget {
  final Local? local;

  const LocalFormDialog({
    super.key,
    this.local,
  });

  @override
  State<LocalFormDialog> createState() => _LocalFormDialogState();
}

class _LocalFormDialogState extends State<LocalFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _localFieldKey = GlobalKey();
  late TextEditingController _localController;
  late TextEditingController _descricaoController;
  late TextEditingController _localInstalacaoSapController;
  late FocusNode _localFocusNode;

  RegionalService? _regionalServiceInstance;
  DivisaoService? _divisaoServiceInstance;
  SegmentoService? _segmentoServiceInstance;
  RegionalService get _regionalService =>
      _regionalServiceInstance ??= RegionalService();
  DivisaoService get _divisaoService =>
      _divisaoServiceInstance ??= DivisaoService();
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();

  List<Regional> _regionais = [];
  List<Divisao> _divisoes = [];
  List<Segmento> _segmentos = [];

  bool _isLoading = true;
  bool _isSaving = false;

  // Flags de associação
  bool _paraTodaRegional = false;
  bool _paraTodaDivisao = false;

  // Seleções específicas
  Regional? _selectedRegional;
  Divisao? _selectedDivisao;
  Segmento? _selectedSegmento;

  @override
  void initState() {
    super.initState();
    _localController = TextEditingController(
      text: widget.local?.local ?? '',
    );
    _descricaoController = TextEditingController(
      text: widget.local?.descricao ?? '',
    );
    _localInstalacaoSapController = TextEditingController(
      text: widget.local?.localInstalacaoSap ?? '',
    );
    _localFocusNode = FocusNode(debugLabel: 'Local');

    if (widget.local != null) {
      _paraTodaRegional = widget.local!.paraTodaRegional;
      _paraTodaDivisao = widget.local!.paraTodaDivisao;
    }

    _loadData();
  }

  @override
  void dispose() {
    _localController.dispose();
    _descricaoController.dispose();
    _localInstalacaoSapController.dispose();
    _localFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted && !_isLoading) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final futures = await Future.wait([
        _regionalService.getAllRegionais(),
        _divisaoService.getAllDivisoes(),
        _segmentoService.getAllSegmentos(),
      ]);

      if (!mounted) return;
      setState(() {
        _regionais = futures[0] as List<Regional>;
        _divisoes = futures[1] as List<Divisao>;
        _segmentos = futures[2] as List<Segmento>;
        _isLoading = false;

        if (widget.local != null) {
          if (widget.local!.regionalId != null &&
              widget.local!.regionalId!.isNotEmpty &&
              _regionais.isNotEmpty) {
            _selectedRegional = _regionais.firstWhere(
              (r) => r.id == widget.local!.regionalId,
              orElse: () => _regionais.first,
            );
          }
          if (widget.local!.divisaoId != null &&
              widget.local!.divisaoId!.isNotEmpty &&
              _divisoes.isNotEmpty) {
            _selectedDivisao = _divisoes.firstWhere(
              (d) => d.id == widget.local!.divisaoId,
              orElse: () => _divisoes.first,
            );
          }
          if (widget.local!.segmentoId != null &&
              widget.local!.segmentoId!.isNotEmpty &&
              _segmentos.isNotEmpty) {
            _selectedSegmento = _segmentos.firstWhere(
              (s) => s.id == widget.local!.segmentoId,
              orElse: () => _segmentos.first,
            );
          }
        }
      });
    } catch (e) {
      debugPrint('Erro ao carregar dados: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _scrollContextIntoView(GlobalKey key) {
    if (key.currentContext == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = key.currentContext;
      if (current != null) {
        Scrollable.ensureVisible(
          current,
          alignment: 0.15,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _save() {
    if (_formKey.currentState!.validate()) {
      if (!_paraTodaRegional &&
          !_paraTodaDivisao &&
          _selectedRegional == null &&
          _selectedDivisao == null &&
          _selectedSegmento == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Selecione pelo menos uma associação (Toda Regional, Toda Divisão, ou uma associação específica)',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (_isSaving) return;
      setState(() => _isSaving = true);

      final local = Local(
        id: widget.local?.id ?? '',
        local: _localController.text.trim(),
        descricao: _descricaoController.text.trim().isEmpty
            ? null
            : _descricaoController.text.trim(),
        localInstalacaoSap: _localInstalacaoSapController.text.trim().isEmpty
            ? null
            : _localInstalacaoSapController.text.trim(),
        paraTodaRegional: _paraTodaRegional,
        paraTodaDivisao: _paraTodaDivisao,
        regionalId: _paraTodaRegional ? null : _selectedRegional?.id,
        divisaoId: _paraTodaDivisao ? null : _selectedDivisao?.id,
        segmentoId: _selectedSegmento?.id,
        createdAt: widget.local?.createdAt,
        updatedAt: DateTime.now(),
      );

      Navigator.of(context).pop(local);
    } else if (LocalFormDialogPresentation.isLightTheme(context)) {
      _localFocusNode.requestFocus();
      _scrollContextIntoView(_localFieldKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LocalFormDialogPresentation(
      formKey: _formKey,
      localFieldKey: _localFieldKey,
      localFocusNode: _localFocusNode,
      isEditing: widget.local != null,
      localController: _localController,
      descricaoController: _descricaoController,
      localInstalacaoSapController: _localInstalacaoSapController,
      isLoading: _isLoading,
      isSaving: _isSaving,
      paraTodaRegional: _paraTodaRegional,
      paraTodaDivisao: _paraTodaDivisao,
      regionais: _regionais,
      divisoes: _divisoes,
      segmentos: _segmentos,
      selectedRegional: _selectedRegional,
      selectedDivisao: _selectedDivisao,
      selectedSegmento: _selectedSegmento,
      onParaTodaRegionalChanged: (val) {
        setState(() {
          _paraTodaRegional = val;
          if (_paraTodaRegional) _selectedRegional = null;
        });
      },
      onParaTodaDivisaoChanged: (val) {
        setState(() {
          _paraTodaDivisao = val;
          if (_paraTodaDivisao) _selectedDivisao = null;
        });
      },
      onRegionalChanged: (value) => setState(() => _selectedRegional = value),
      onDivisaoChanged: (value) => setState(() => _selectedDivisao = value),
      onSegmentoChanged: (value) => setState(() => _selectedSegmento = value),
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}

/// Composição visual pura do formulário de Locais.
///
/// Reutilizada por [LocalFormDialog] sem acoplar estado de serviço, sessão ou
/// rede, permitindo auditar apresentação responsiva, foco e escalas de texto.
class LocalFormDialogPresentation extends StatelessWidget {
  static const String _subtitleText =
      'Atualize as informações do local e suas associações operacionais.';

  final GlobalKey<FormState> formKey;
  final GlobalKey? localFieldKey;
  final FocusNode? localFocusNode;
  final bool isEditing;
  final TextEditingController localController;
  final TextEditingController descricaoController;
  final TextEditingController localInstalacaoSapController;
  final bool isLoading;
  final bool isSaving;
  final bool paraTodaRegional;
  final bool paraTodaDivisao;
  final List<Regional> regionais;
  final List<Divisao> divisoes;
  final List<Segmento> segmentos;
  final Regional? selectedRegional;
  final Divisao? selectedDivisao;
  final Segmento? selectedSegmento;
  final ValueChanged<bool> onParaTodaRegionalChanged;
  final ValueChanged<bool> onParaTodaDivisaoChanged;
  final ValueChanged<Regional?> onRegionalChanged;
  final ValueChanged<Divisao?> onDivisaoChanged;
  final ValueChanged<Segmento?> onSegmentoChanged;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  const LocalFormDialogPresentation({
    super.key,
    required this.formKey,
    this.localFieldKey,
    this.localFocusNode,
    required this.isEditing,
    required this.localController,
    required this.descricaoController,
    required this.localInstalacaoSapController,
    required this.isLoading,
    required this.isSaving,
    required this.paraTodaRegional,
    required this.paraTodaDivisao,
    required this.regionais,
    required this.divisoes,
    required this.segmentos,
    required this.selectedRegional,
    required this.selectedDivisao,
    required this.selectedSegmento,
    required this.onParaTodaRegionalChanged,
    required this.onParaTodaDivisaoChanged,
    required this.onRegionalChanged,
    required this.onDivisaoChanged,
    required this.onSegmentoChanged,
    required this.onSave,
    required this.onCancel,
  });

  static bool isLightTheme(BuildContext context) {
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

  static String formatRegional(Regional regional) {
    return '${regional.regional} - ${regional.divisao} - ${regional.empresa}';
  }

  static String formatDivisao(Divisao divisao) {
    return '${divisao.divisao} - ${divisao.regional}';
  }

  Widget _buildWrappingFieldLabel(
    BuildContext context,
    String label, {
    bool isRequired = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: typography.labelMedium.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          if (isRequired) ...[
            SizedBox(width: spacing.xxs),
            Text(
              '*',
              style: typography.labelMedium.copyWith(
                color: colors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLightTheme(context)) {
      return _buildClaroDialog(context);
    }
    return _buildLegacyDialog(context);
  }

  Widget _buildClaroDialog(BuildContext context) {
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final colors = context.tfColors;
    final mediaQuery = MediaQuery.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final availableHeight = mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final moveSubtitleToBody = availableHeight < 520 ||
        (mediaQuery.size.width <= 420 && textScale >= 1.5);

    return TFFormDialog(
      title: isEditing ? 'Editar Local' : 'Novo Local',
      subtitle: moveSubtitleToBody ? null : _subtitleText,
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Local',
      isSaving: isSaving,
      onSave: onSave,
      onCancel: onCancel,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (moveSubtitleToBody) ...[
              Text(
                _subtitleText,
                softWrap: true,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: spacing.md),
            ],
            KeyedSubtree(
              key: localFieldKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildWrappingFieldLabel(
                    context,
                    'Local',
                    isRequired: true,
                  ),
                  TFTextField(
                    label: null,
                    controller: localController,
                    focusNode: localFocusNode,
                    required: true,
                    hint: 'Ex: Subestação Centro, Almoxarifado Central',
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Campo obrigatório';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.md),
            _buildWrappingFieldLabel(context, 'Descrição'),
            TFTextField(
              label: null,
              controller: descricaoController,
              hint: 'Descrição do local e pontos de referência',
              maxLines: 2,
            ),
            SizedBox(height: spacing.md),
            _buildWrappingFieldLabel(context, 'Local de Instalação SAP'),
            TFTextField(
              label: null,
              controller: localInstalacaoSapController,
              hint: 'Ex: BR-SE-01-TR01',
            ),
            SizedBox(height: spacing.lg),
            Text(
              'Escopo de Associação',
              softWrap: true,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              padding: EdgeInsets.all(spacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TFSwitch(
                    label: 'Para Toda Regional',
                    description: 'Disponível em todas as regionais cadastradas',
                    value: paraTodaRegional,
                    onChanged: onParaTodaRegionalChanged,
                  ),
                  Divider(height: spacing.md, color: colors.borderSubtle),
                  TFSwitch(
                    label: 'Para Toda Divisão',
                    description: 'Disponível em todas as divisões operacionais',
                    value: paraTodaDivisao,
                    onChanged: onParaTodaDivisaoChanged,
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.lg),
            Text(
              'Associações Específicas',
              softWrap: true,
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            _ClaroLocalDropdown<Regional>(
              label: 'Regional Específica',
              value: selectedRegional,
              items: regionais,
              isLoading: isLoading,
              enabled: !paraTodaRegional,
              disabledHint: 'Abrange todas as regionais',
              displayText: formatRegional,
              onChanged: onRegionalChanged,
            ),
            SizedBox(height: spacing.md),
            _ClaroLocalDropdown<Divisao>(
              label: 'Divisão Específica',
              value: selectedDivisao,
              items: divisoes,
              isLoading: isLoading,
              enabled: !paraTodaDivisao,
              disabledHint: 'Abrange todas as divisões',
              displayText: formatDivisao,
              onChanged: onDivisaoChanged,
            ),
            SizedBox(height: spacing.md),
            _ClaroLocalDropdown<Segmento>(
              label: 'Segmento Específico',
              value: selectedSegmento,
              items: segmentos,
              isLoading: isLoading,
              displayText: (segmento) => segmento.segmento,
              onChanged: onSegmentoChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final colors = context.tfColors;

    return TFFormDialog(
      title: isEditing ? 'Editar Local' : 'Novo Local',
      subtitle: _subtitleText,
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Local',
      isSaving: isSaving,
      onSave: onSave,
      onCancel: onCancel,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TFTextField(
              label: 'Local',
              controller: localController,
              required: true,
              hint: 'Ex: Subestação Centro, Almoxarifado Central',
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Campo obrigatório';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            TFTextField(
              label: 'Descrição',
              controller: descricaoController,
              hint: 'Descrição do local e pontos de referência',
              maxLines: 2,
            ),
            SizedBox(height: spacing.md),
            TFTextField(
              label: 'Local de Instalação SAP',
              controller: localInstalacaoSapController,
              hint: 'Ex: BR-SE-01-TR01',
            ),
            SizedBox(height: spacing.lg),
            Text(
              'Escopo de Associação',
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              padding: EdgeInsets.all(spacing.sm),
              child: Column(
                children: [
                  TFSwitch(
                    label: 'Para Toda Regional',
                    description: 'Disponível em todas as regionais cadastradas',
                    value: paraTodaRegional,
                    onChanged: onParaTodaRegionalChanged,
                  ),
                  Divider(height: spacing.md, color: colors.borderSubtle),
                  TFSwitch(
                    label: 'Para Toda Divisão',
                    description: 'Disponível em todas as divisões operacionais',
                    value: paraTodaDivisao,
                    onChanged: onParaTodaDivisaoChanged,
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.lg),
            Text(
              'Associações Específicas',
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            TFDropdown<Regional>(
              label: 'Regional Específica',
              value: selectedRegional,
              items: regionais,
              isLoading: isLoading,
              enabled: !paraTodaRegional,
              displayText: formatRegional,
              onChanged: onRegionalChanged,
            ),
            SizedBox(height: spacing.md),
            TFDropdown<Divisao>(
              label: 'Divisão Específica',
              value: selectedDivisao,
              items: divisoes,
              isLoading: isLoading,
              enabled: !paraTodaDivisao,
              displayText: formatDivisao,
              onChanged: onDivisaoChanged,
            ),
            SizedBox(height: spacing.md),
            TFDropdown<Segmento>(
              label: 'Segmento Específico',
              value: selectedSegmento,
              items: segmentos,
              isLoading: isLoading,
              displayText: (segmento) => segmento.segmento,
              onChanged: onSegmentoChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ClaroLocalDropdown<T> extends StatefulWidget {
  final String label;
  final T? value;
  final List<T> items;
  final String Function(T) displayText;
  final ValueChanged<T?>? onChanged;
  final bool enabled;
  final bool isLoading;
  final String? disabledHint;

  const _ClaroLocalDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.displayText,
    required this.onChanged,
    this.enabled = true,
    this.isLoading = false,
    this.disabledHint,
  });

  @override
  State<_ClaroLocalDropdown<T>> createState() => _ClaroLocalDropdownState<T>();
}

class _ClaroLocalDropdownState<T> extends State<_ClaroLocalDropdown<T>> {
  late final FocusNode _focusNode;
  bool _hasFocus = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(debugLabel: widget.label);
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() {
        _hasFocus = _focusNode.hasFocus;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final density = context.tfDensity;

    final isEnabled =
        widget.enabled && !widget.isLoading && widget.onChanged != null;
    final effectiveValue =
        widget.items.contains(widget.value) ? widget.value : null;

    final (double fieldHeight, EdgeInsets contentPadding) = switch (density.mode) {
      TFDensityMode.comfortable => (
          48.0,
          EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
        ),
      TFDensityMode.compact => (
          40.0,
          EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
        ),
      TFDensityMode.dense => (
          36.0,
          EdgeInsets.symmetric(horizontal: spacing.xs, vertical: spacing.xxs),
        ),
    };

    final Color borderColor;
    if (!isEnabled) {
      borderColor = colors.borderSubtle;
    } else if (_hasFocus) {
      borderColor = colors.borderFocus;
    } else if (_isHovered) {
      borderColor = colors.borderStrong;
    } else {
      borderColor = colors.borderDefault;
    }

    final backgroundColor = !isEnabled
        ? colors.surfaceSecondary.withValues(alpha: 0.7)
        : colors.surface;

    final String hintText;
    if (widget.isLoading) {
      hintText = 'Carregando opções...';
    } else if (!widget.enabled && widget.disabledHint != null) {
      hintText = widget.disabledHint!;
    } else {
      hintText = 'Selecione uma opção';
    }

    final mediaQuery = MediaQuery.of(context);
    final availableHeight = math.max(
      160.0,
      mediaQuery.size.height - mediaQuery.viewInsets.bottom,
    );
    final menuMaxHeight =
        math.max(160.0, math.min(320.0, availableHeight * 0.55));

    final hintWidget = Text(
      hintText,
      softWrap: true,
      style: typography.bodyMedium.copyWith(
        color: colors.textSecondary,
      ),
    );

    return Semantics(
      container: true,
      label: widget.label,
      enabled: isEnabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  softWrap: true,
                  style: typography.labelMedium.copyWith(
                    color: isEnabled ? colors.textPrimary : colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          MouseRegion(
            onEnter: (_) {
              if (isEnabled) setState(() => _isHovered = true);
            },
            onExit: (_) {
              if (_isHovered) setState(() => _isHovered = false);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: BoxConstraints(minHeight: fieldHeight),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: TFRadius.borderRadiusMd,
                border: Border.all(
                  color: borderColor,
                  width: _hasFocus ? 2.0 : 1.0,
                ),
                boxShadow: _hasFocus
                    ? [
                        BoxShadow(
                          color: colors.focus,
                          blurRadius: 0,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: effectiveValue,
                  focusNode: _focusNode,
                  focusColor: Colors.transparent,
                  isDense: false,
                  isExpanded: true,
                  itemHeight: null,
                  menuMaxHeight: menuMaxHeight,
                  padding: contentPadding,
                  alignment: AlignmentDirectional.centerStart,
                  elevation: 3,
                  dropdownColor: colors.surfaceElevated,
                  borderRadius: TFRadius.borderRadiusMd,
                  hint: hintWidget,
                  disabledHint: hintWidget,
                  icon: widget.isLoading
                      ? Padding(
                          padding: EdgeInsets.only(left: spacing.xs),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primary,
                            ),
                          ),
                        )
                      : Padding(
                          padding: EdgeInsets.only(left: spacing.xs),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: isEnabled
                                ? colors.textSecondary
                                : colors.textDisabled,
                            size: 20,
                          ),
                        ),
                  style: typography.bodyMedium.copyWith(
                    color: isEnabled ? colors.textPrimary : colors.textSecondary,
                  ),
                  selectedItemBuilder: (context) => widget.items.map((item) {
                    if (item != effectiveValue) {
                      return const SizedBox.shrink();
                    }
                    return Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        widget.displayText(item),
                        softWrap: true,
                        style: typography.bodyMedium.copyWith(
                          color: isEnabled
                              ? colors.textPrimary
                              : colors.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                  items: widget.items.map((item) {
                    final isSelected = item == effectiveValue;
                    return DropdownMenuItem<T>(
                      value: item,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: spacing.sm),
                        child: Text(
                          widget.displayText(item),
                          softWrap: true,
                          style: typography.bodyMedium.copyWith(
                            color:
                                isSelected ? colors.primary : colors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: isEnabled ? widget.onChanged : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
