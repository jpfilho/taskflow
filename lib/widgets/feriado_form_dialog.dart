import 'dart:math' as math;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/feriado.dart';
import '../models/local.dart';
import '../services/feriado_service.dart';
import '../services/local_service.dart';

/// Escopo de injeção exclusivamente para testes offline de [FeriadoFormDialog],
/// preservando integralmente a assinatura pública e os serviços padrão em produção.
@visibleForTesting
class FeriadoFormTestScope extends InheritedWidget {
  final FeriadoService? feriadoService;
  final LocalService? localService;
  final double? dialogMaxWidth;

  const FeriadoFormTestScope({
    super.key,
    this.feriadoService,
    this.localService,
    this.dialogMaxWidth,
    required super.child,
  });

  static FeriadoFormTestScope? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<FeriadoFormTestScope>();
  }

  @override
  bool updateShouldNotify(FeriadoFormTestScope oldWidget) {
    return feriadoService != oldWidget.feriadoService ||
        localService != oldWidget.localService ||
        dialogMaxWidth != oldWidget.dialogMaxWidth;
  }
}

class FeriadoFormDialog extends StatefulWidget {
  final Feriado? feriado;
  final Function()? onSaved;

  const FeriadoFormDialog({
    super.key,
    this.feriado,
    this.onSaved,
  });

  @override
  State<FeriadoFormDialog> createState() => _FeriadoFormDialogState();
}

class _FeriadoFormDialogState extends State<FeriadoFormDialog> {
  static const String _subtitleText =
      'Atualize as datas e as localidades com vigência de feriado.';

  final _formKey = GlobalKey<FormState>();
  final _descricaoFieldKey = GlobalKey();
  FeriadoService? _feriadoServiceInstance;
  LocalService? _localServiceInstance;
  FeriadoService get _feriadoService =>
      _feriadoServiceInstance ??= FeriadoService();
  LocalService get _localService => _localServiceInstance ??= LocalService();

  DateTime? _selectedDate;
  final _descricaoController = TextEditingController();
  String _selectedTipo = 'NACIONAL';
  final _paisController = TextEditingController(text: 'Brasil');
  final _estadoController = TextEditingController();
  final _cidadeController = TextEditingController();
  final _searchController = TextEditingController();

  final FocusNode _descricaoFocusNode = FocusNode(debugLabel: 'feriado_descricao');
  final FocusNode _dateFocusNode = FocusNode(debugLabel: 'feriado_date');
  final FocusNode _tipoFocusNode = FocusNode(debugLabel: 'feriado_tipo');
  final FocusNode _selectAllFocusNode = FocusNode(debugLabel: 'feriado_select_all');
  final FocusNode _deselectAllFocusNode =
      FocusNode(debugLabel: 'feriado_deselect_all');
  final ScrollController _locaisScrollController = ScrollController();

  final List<String> _tipos = ['NACIONAL', 'ESTADUAL', 'MUNICIPAL', 'EVENTO'];

  bool _isLoadingLocais = true;
  bool _isSaving = false;
  bool _dateFocused = false;
  bool _tipoFocused = false;
  List<Local> _locaisPermitidos = [];
  List<Local> _todosLocais = [];
  Set<String> _locaisSelecionados = {};

  static bool _isLightTheme(BuildContext context) {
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

  @override
  void initState() {
    super.initState();
    final testScope = FeriadoFormTestScope.maybeOf(context);
    _feriadoServiceInstance = testScope?.feriadoService;
    _localServiceInstance = testScope?.localService;

    if (widget.feriado != null) {
      _selectedDate = widget.feriado!.data;
      _descricaoController.text = widget.feriado!.descricao;
      _selectedTipo = widget.feriado!.tipo;
      _paisController.text = widget.feriado!.pais ?? 'Brasil';
      _estadoController.text = widget.feriado!.estado ?? '';
      _cidadeController.text = widget.feriado!.cidade ?? '';
    } else {
      _selectedDate = DateTime.now();
      _paisController.text = 'Brasil';
    }
    _loadLocais();
    _searchController.addListener(_onSearchChanged);
    _tipoFocusNode.addListener(_handleTipoFocusChange);
  }

  void _onSearchChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _ensureContextVisible(BuildContext? targetContext) {
    if (!mounted || targetContext == null || !targetContext.mounted) return;
    if (Scrollable.maybeOf(targetContext) == null) return;
    Scrollable.ensureVisible(
      targetContext,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: Duration.zero,
    );
  }

  void _handleTipoFocusChange() {
    if (!mounted) return;
    setState(() {
      _tipoFocused = _tipoFocusNode.hasFocus;
    });
    if (_tipoFocusNode.hasFocus) {
      _ensureContextVisible(_tipoFocusNode.context);
    }
  }

  Future<void> _loadLocais() async {
    try {
      final locaisPermitidos =
          await _feriadoService.getLocaisPermitidosParaUsuarioAtual();
      final todosLocais = await _localService.getAllLocais();

      if (!mounted) return;
      setState(() {
        _locaisPermitidos = locaisPermitidos;
        _todosLocais = todosLocais;

        if (widget.feriado != null) {
          _locaisSelecionados = widget.feriado!.localIds.toSet();
        } else {
          if (_selectedTipo == 'NACIONAL') {
            _locaisSelecionados = todosLocais.map((l) => l.id).toSet();
          } else {
            _locaisSelecionados = locaisPermitidos.map((l) => l.id).toSet();
          }
        }
        _isLoadingLocais = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar locais do feriado: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingLocais = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _tipoFocusNode.removeListener(_handleTipoFocusChange);
    _descricaoController.dispose();
    _paisController.dispose();
    _estadoController.dispose();
    _cidadeController.dispose();
    _searchController.dispose();
    _descricaoFocusNode.dispose();
    _dateFocusNode.dispose();
    _tipoFocusNode.dispose();
    _selectAllFocusNode.dispose();
    _deselectAllFocusNode.dispose();
    _locaisScrollController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _onTipoChanged(String? tipo) {
    if (tipo == null) return;
    setState(() {
      _selectedTipo = tipo;
      if (tipo == 'NACIONAL') {
        _estadoController.clear();
        _cidadeController.clear();
        _locaisSelecionados = _todosLocais.map((l) => l.id).toSet();
      } else if (tipo == 'ESTADUAL') {
        _cidadeController.clear();
      }
    });
  }

  List<Local> _getFilteredLocais() {
    final query = _searchController.text.toLowerCase().trim();
    final source =
        _selectedTipo == 'NACIONAL' ? _todosLocais : _locaisPermitidos;

    if (query.isEmpty) return source;

    return source.where((l) {
      return l.local.toLowerCase().contains(query) ||
          l.regional.toLowerCase().contains(query) ||
          l.divisao.toLowerCase().contains(query) ||
          l.segmento.toLowerCase().contains(query);
    }).toList();
  }

  void _selectAllFilteredLocais(List<Local> filteredLocais) {
    setState(() {
      for (final l in filteredLocais) {
        _locaisSelecionados.add(l.id);
      }
    });
  }

  void _clearSelectedLocais(List<Local> filteredLocais) {
    setState(() {
      if (_searchController.text.trim().isEmpty) {
        _locaisSelecionados.clear();
      } else {
        final removedAny = filteredLocais.any(
          (l) => _locaisSelecionados.contains(l.id),
        );
        if (removedAny) {
          for (final l in filteredLocais) {
            _locaisSelecionados.remove(l.id);
          }
        } else {
          _locaisSelecionados.clear();
        }
      }
    });
  }

  void _toggleLocalSelection(String localId) {
    setState(() {
      if (_locaisSelecionados.contains(localId)) {
        _locaisSelecionados.remove(localId);
      } else {
        _locaisSelecionados.add(localId);
      }
    });
  }

  void _setLocalSelection(String localId, bool selected) {
    setState(() {
      if (selected) {
        _locaisSelecionados.add(localId);
      } else {
        _locaisSelecionados.remove(localId);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      if (_isLightTheme(context)) {
        _descricaoFocusNode.requestFocus();
        final fieldContext = _descricaoFieldKey.currentContext;
        if (fieldContext != null && Scrollable.maybeOf(fieldContext) != null) {
          Scrollable.ensureVisible(
            fieldContext,
            alignment: 0.15,
            duration: Duration.zero,
          );
        }
      }
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, selecione uma data')),
      );
      return;
    }

    if (_locaisSelecionados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione pelo menos um local aplicável'),
        ),
      );
      return;
    }

    if (_selectedTipo == 'ESTADUAL' &&
        (_paisController.text.isEmpty || _estadoController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('País e Estado são obrigatórios para feriado estadual'),
        ),
      );
      return;
    }

    if (_selectedTipo == 'MUNICIPAL' &&
        (_paisController.text.isEmpty ||
            _estadoController.text.isEmpty ||
            _cidadeController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'País, Estado e Cidade são obrigatórios para feriado municipal',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final feriado = Feriado(
        id: widget.feriado?.id ?? '',
        data: _selectedDate!,
        descricao: _descricaoController.text.trim(),
        tipo: _selectedTipo,
        pais: _paisController.text.trim().isEmpty
            ? null
            : _paisController.text.trim(),
        estado: _estadoController.text.trim().isEmpty
            ? null
            : _estadoController.text.trim(),
        cidade: _cidadeController.text.trim().isEmpty
            ? null
            : _cidadeController.text.trim(),
        localIds: _locaisSelecionados.toList(),
        createdAt: widget.feriado?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.feriado != null) {
        await _feriadoService.updateFeriado(feriado);
      } else {
        await _feriadoService.createFeriado(feriado);
      }

      if (mounted) {
        Navigator.of(context).pop();
        if (widget.onSaved != null) {
          widget.onSaved!();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.feriado != null
                  ? 'Feriado atualizado com sucesso'
                  : 'Feriado criado com sucesso',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorBackground = _isLightTheme(context)
            ? context.tfColors.danger
            : Colors.red;
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar feriado: $e'),
            backgroundColor: errorBackground,
          ),
        );
      }
    }
  }

  double _measureSingleLineWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  bool _fitsBulkActionsInSingleRow(BuildContext context, double maxWidth) {
    if (!maxWidth.isFinite) return true;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final labelStyle =
        DefaultTextStyle.of(context).style.merge(typography.labelMedium);
    final selectWidth = _measureSingleLineWidth(
      context,
      'Selecionar Todos',
      labelStyle,
    );
    final clearWidth = _measureSingleLineWidth(
      context,
      'Desmarcar Todos',
      labelStyle,
    );
    // ícone (17) + gap (8) + padding horizontal (spacing.md * 2) + borda/folga (4)
    final chromePerButton = 17.0 + 8.0 + (spacing.md * 2) + 4.0;
    final totalNeeded = (selectWidth + chromePerButton) +
        spacing.sm +
        (clearWidth + chromePerButton) +
        4.0;
    return totalNeeded <= maxWidth;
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

  Widget _buildTextField(
    BuildContext context, {
    required bool isLight,
    required String label,
    required TextEditingController controller,
    FocusNode? focusNode,
    GlobalKey? fieldKey,
    bool required = false,
    String? hint,
    FormFieldValidator<String>? validator,
    Widget? suffixIcon,
  }) {
    if (!isLight) {
      return TFTextField(
        label: label,
        controller: controller,
        required: required,
        hint: hint,
        validator: validator,
      );
    }

    return Column(
      key: fieldKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildWrappingFieldLabel(context, label, isRequired: required),
        TFTextField(
          label: null,
          controller: controller,
          focusNode: focusNode,
          required: required,
          hint: hint,
          validator: validator,
          suffixIcon: suffixIcon,
        ),
      ],
    );
  }

  Widget _buildDateSelector(
    BuildContext context,
    String formattedDate, {
    required bool isLight,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (!isLight) {
      return InkWell(
        onTap: () => _selectDate(context),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TFRadius.r8),
            border: Border.all(color: colors.borderSubtle),
            color: colors.surface,
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 20, color: colors.primary),
              SizedBox(width: spacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Data do Feriado *',
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    formattedDate,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final navyAccent = Theme.of(context).colorScheme.secondary;

    return Semantics(
      button: true,
      enabled: !_isSaving,
      label: 'Data do Feriado: $formattedDate',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(
            color: _dateFocused ? colors.primary : colors.borderDefault,
            width: _dateFocused ? 2.0 : 1.0,
          ),
          boxShadow: _dateFocused
              ? [
                  BoxShadow(
                    color: colors.focus,
                    blurRadius: 0,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            focusNode: _dateFocusNode,
            onFocusChange: (hasFocus) {
              if (!mounted) return;
              setState(() => _dateFocused = hasFocus);
              if (hasFocus) {
                _ensureContextVisible(_dateFocusNode.context);
              }
            },
            onTap: _isSaving ? null : () => _selectDate(context),
            hoverColor: colors.hover,
            focusColor: colors.focus.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(TFRadius.r8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 20,
                      color: navyAccent,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Data do Feriado *',
                            softWrap: true,
                            style: typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            formattedDate,
                            softWrap: true,
                            style: typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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

  Widget _buildTipoField(
    BuildContext context, {
    required bool isLight,
    required double availableHeight,
  }) {
    if (!isLight) {
      return TFDropdown<String>(
        label: 'Tipo de Feriado',
        isRequired: true,
        value: _selectedTipo,
        items: _tipos,
        displayText: (t) => t,
        onChanged: _onTipoChanged,
      );
    }

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final density = context.tfDensity;
    final isEnabled = !_isSaving;
    final menuMaxHeight =
        math.max(160.0, math.min(320.0, availableHeight * 0.55));

    final double fieldHeight = switch (density.mode) {
      TFDensityMode.comfortable => 48.0,
      TFDensityMode.compact => 44.0,
      TFDensityMode.dense => 40.0,
    };
    final EdgeInsets contentPadding = switch (density.mode) {
      TFDensityMode.comfortable =>
        EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
      TFDensityMode.compact =>
        EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
      TFDensityMode.dense =>
        EdgeInsets.symmetric(horizontal: spacing.xs, vertical: spacing.xxs),
    };

    return FormField<String>(
      initialValue: _selectedTipo,
      validator: (val) {
        if (val == null || val.isEmpty) {
          return 'Campo obrigatório';
        }
        return null;
      },
      builder: (FormFieldState<String> state) {
        final hasError = state.errorText != null && state.errorText!.isNotEmpty;
        final borderColor = !isEnabled
            ? colors.borderSubtle
            : hasError
                ? colors.danger
                : _tipoFocused
                    ? colors.primary
                    : colors.borderDefault;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildWrappingFieldLabel(
              context,
              'Tipo de Feriado',
              isRequired: true,
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: BoxConstraints(minHeight: fieldHeight),
              decoration: BoxDecoration(
                color: isEnabled
                    ? colors.surface
                    : colors.surfaceSecondary.withValues(alpha: 0.5),
                borderRadius: TFRadius.borderRadiusMd,
                border: Border.all(
                  color: borderColor,
                  width: _tipoFocused ? 2.0 : 1.0,
                ),
                boxShadow: _tipoFocused
                    ? [
                        BoxShadow(
                          color: colors.focus,
                          blurRadius: 0,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              padding: contentPadding,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _tipos.contains(_selectedTipo) ? _selectedTipo : null,
                  focusNode: _tipoFocusNode,
                  focusColor: Colors.transparent,
                  isDense: false,
                  isExpanded: true,
                  itemHeight: null,
                  menuMaxHeight: menuMaxHeight,
                  alignment: AlignmentDirectional.centerStart,
                  elevation: 3,
                  dropdownColor: colors.surfaceElevated,
                  borderRadius: TFRadius.borderRadiusMd,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: isEnabled
                        ? colors.textSecondary
                        : colors.textDisabled,
                    size: 20,
                  ),
                  style: typography.bodyMedium.copyWith(
                    color: isEnabled ? colors.textPrimary : colors.textDisabled,
                  ),
                  selectedItemBuilder: (context) => _tipos
                      .map(
                        (item) => Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            item,
                            softWrap: true,
                            style: typography.bodyMedium.copyWith(
                              color: isEnabled
                                  ? colors.textPrimary
                                  : colors.textDisabled,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  items: _tipos.map((item) {
                    final isSelected = item == _selectedTipo;
                    return DropdownMenuItem<String>(
                      value: item,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: spacing.xs),
                        child: Text(
                          item,
                          softWrap: true,
                          style: typography.bodyMedium.copyWith(
                            color: isSelected
                                ? colors.primary
                                : colors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: isEnabled
                      ? (String? newValue) {
                          state.didChange(newValue);
                          _onTipoChanged(newValue);
                        }
                      : null,
                ),
              ),
            ),
            if (hasError) ...[
              SizedBox(height: spacing.xxs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(TFIcons.error, size: 13, color: colors.danger),
                  SizedBox(width: spacing.xxs),
                  Expanded(
                    child: Text(
                      state.errorText!,
                      style: typography.bodySmall.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  ButtonStyle _buildClaroBulkButtonStyle(
    BuildContext context, {
    required Color enabledForeground,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
      ),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return colors.textDisabled;
        }
        return enabledForeground;
      }),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return colors.surfaceSecondary.withValues(alpha: 0.5);
        }
        if (states.contains(WidgetState.focused)) {
          return colors.focus.withValues(alpha: 0.14);
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.hover;
        }
        return colors.surface;
      }),
      overlayColor:
          WidgetStatePropertyAll(colors.focus.withValues(alpha: 0.16)),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: colors.primary, width: 2.0);
        }
        if (states.contains(WidgetState.disabled)) {
          return BorderSide(color: colors.borderSubtle);
        }
        return BorderSide(color: colors.borderDefault);
      }),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
      ),
      textStyle: WidgetStatePropertyAll(typography.labelMedium),
    );
  }

  Widget _buildBulkActions(
    BuildContext context,
    List<Local> filteredLocais, {
    required bool isLight,
  }) {
    final canSelectAll = filteredLocais.isNotEmpty &&
        !filteredLocais.every((l) => _locaisSelecionados.contains(l.id));
    final canDeselect = _locaisSelecionados.isNotEmpty;

    if (!isLight) {
      return Row(
        children: [
          TextButton.icon(
            onPressed: canSelectAll
                ? () => _selectAllFilteredLocais(filteredLocais)
                : null,
            icon: const Icon(Icons.done_all, size: 17),
            label: const Text('Selecionar Todos'),
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: canDeselect
                ? () => _clearSelectedLocais(filteredLocais)
                : null,
            icon: Icon(Icons.remove_done, size: 17, color: Colors.red.shade700),
            label: Text(
              'Desmarcar Todos',
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        ],
      );
    }

    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    final selectAllButton = TextButton.icon(
      focusNode: _selectAllFocusNode,
      onFocusChange: (hasFocus) {
        if (hasFocus) _ensureContextVisible(_selectAllFocusNode.context);
      },
      style: _buildClaroBulkButtonStyle(
        context,
        enabledForeground: colors.primary,
      ),
      onPressed:
          canSelectAll ? () => _selectAllFilteredLocais(filteredLocais) : null,
      icon: const Icon(Icons.done_all, size: 17),
      label: const Text('Selecionar Todos', softWrap: true),
    );

    final deselectAllButton = TextButton.icon(
      focusNode: _deselectAllFocusNode,
      onFocusChange: (hasFocus) {
        if (hasFocus) _ensureContextVisible(_deselectAllFocusNode.context);
      },
      style: _buildClaroBulkButtonStyle(
        context,
        enabledForeground: colors.danger,
      ),
      onPressed:
          canDeselect ? () => _clearSelectedLocais(filteredLocais) : null,
      icon: const Icon(Icons.remove_done, size: 17),
      label: const Text('Desmarcar Todos', softWrap: true),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (_fitsBulkActionsInSingleRow(context, constraints.maxWidth)) {
          return Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            children: [
              selectAllButton,
              deselectAllButton,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            selectAllButton,
            SizedBox(height: spacing.xs),
            deselectAllButton,
          ],
        );
      },
    );
  }

  Widget _buildLocaisContainer(
    BuildContext context,
    List<Local> filteredLocais, {
    required bool isLight,
    required bool useUnifiedScroll,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (!isLight) {
      return Container(
        constraints: const BoxConstraints(maxHeight: 200),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TFRadius.r12),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: _isLoadingLocais
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : filteredLocais.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(spacing.md),
                    child: Center(
                      child: Text(
                        'Nenhum local encontrado',
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filteredLocais.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: colors.borderSubtle,
                    ),
                    itemBuilder: (context, index) {
                      final local = filteredLocais[index];
                      final isSelected = _locaisSelecionados.contains(local.id);
                      return InkWell(
                        onTap: () => _toggleLocalSelection(local.id),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm,
                            vertical: spacing.xs,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      local.local,
                                      style: typography.bodyMedium.copyWith(
                                        color: colors.textPrimary,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                    Text(
                                      '${local.regional} • ${local.divisao} • ${local.segmento}',
                                      style: typography.bodySmall.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Checkbox(
                                value: isSelected,
                                activeColor: colors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r4),
                                ),
                                onChanged: (val) =>
                                    _setLocalSelection(local.id, val == true),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      );
    }

    Widget buildClaroListView() {
      final listView = ListView.separated(
        controller: useUnifiedScroll ? null : _locaisScrollController,
        primary: false,
        shrinkWrap: true,
        physics: useUnifiedScroll ? const NeverScrollableScrollPhysics() : null,
        itemCount: filteredLocais.length,
        separatorBuilder: (_, __) => Divider(
          height: 1,
          color: colors.borderSubtle,
        ),
        itemBuilder: (context, index) {
          final local = filteredLocais[index];
          final isSelected = _locaisSelecionados.contains(local.id);
          final metadataParts = <String>[
            local.regional.trim(),
            local.divisao.trim(),
            local.segmento.trim(),
          ].where((part) => part.isNotEmpty).toList();
          final metadataText = metadataParts.join(' • ');

          return _ClaroLocalTile(
            localName: local.local,
            metadataText: metadataText,
            isSelected: isSelected,
            onToggle: () => _toggleLocalSelection(local.id),
            onSetSelected: (selected) => _setLocalSelection(local.id, selected),
          );
        },
      );

      if (useUnifiedScroll) {
        return listView;
      }
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: Scrollbar(
          controller: _locaisScrollController,
          thumbVisibility: true,
          child: listView,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        clipBehavior: Clip.antiAlias,
        child: _isLoadingLocais
            ? Center(
                child: Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                ),
              )
            : filteredLocais.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(spacing.md),
                    child: Center(
                      child: Text(
                        'Nenhum local encontrado',
                        textAlign: TextAlign.center,
                        style: typography.bodySmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  )
                : buildClaroListView(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.feriado != null;
    final isLight = _isLightTheme(context);
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final filteredLocais = _getFilteredLocais();
    final mediaQuery = MediaQuery.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final availableHeight =
        mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final moveSubtitleToBody = isLight &&
        (availableHeight < 560 ||
            (mediaQuery.size.width <= 360 && textScale >= 1.75) ||
            (mediaQuery.viewInsets.bottom > 0 && textScale >= 1.5));
    final useUnifiedScroll = isLight &&
        (mediaQuery.size.width < TFBreakpoints.sm ||
            textScale >= 1.5 ||
            availableHeight < 460);

    final formattedDate = _selectedDate == null
        ? 'Selecione a data'
        : '${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}';
    final dialogMaxWidth =
        FeriadoFormTestScope.maybeOf(context)?.dialogMaxWidth ?? 540.0;

    return TFFormDialog(
      title: isEditing ? 'Editar Feriado' : 'Novo Feriado',
      subtitle: moveSubtitleToBody ? null : _subtitleText,
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Feriado',
      isSaving: _isSaving,
      maxWidth: dialogMaxWidth,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (moveSubtitleToBody) ...[
              Text(
                _subtitleText,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: spacing.md),
            ],
            _buildDateSelector(context, formattedDate, isLight: isLight),
            SizedBox(height: spacing.md),
            _buildTextField(
              context,
              isLight: isLight,
              label: 'Descrição do Feriado',
              controller: _descricaoController,
              focusNode: isLight ? _descricaoFocusNode : null,
              fieldKey: isLight ? _descricaoFieldKey : null,
              required: true,
              hint: 'Ex: Confraternização Universal, Aniversário da Cidade',
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Campo obrigatório';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            _buildTipoField(
              context,
              isLight: isLight,
              availableHeight: availableHeight,
            ),
            SizedBox(height: spacing.md),
            _buildTextField(
              context,
              isLight: isLight,
              label: 'País',
              controller: _paisController,
              hint: 'Brasil',
            ),
            if (_selectedTipo == 'ESTADUAL' ||
                _selectedTipo == 'MUNICIPAL') ...[
              SizedBox(height: spacing.md),
              _buildTextField(
                context,
                isLight: isLight,
                label: 'Estado (UF)',
                controller: _estadoController,
                required: true,
                hint: 'Ex: SP, RJ, MG',
              ),
            ],
            if (_selectedTipo == 'MUNICIPAL') ...[
              SizedBox(height: spacing.md),
              _buildTextField(
                context,
                isLight: isLight,
                label: 'Cidade',
                controller: _cidadeController,
                required: true,
                hint: 'Ex: São Paulo, Campinas',
              ),
            ],
            SizedBox(height: spacing.lg),
            Text(
              'Locais Aplicáveis (${_locaisSelecionados.length} selecionados)',
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.xs),
            _buildTextField(
              context,
              isLight: isLight,
              label: 'Filtrar Locais',
              controller: _searchController,
              hint: 'Buscar local por nome, regional ou divisão...',
              suffixIcon: isLight && _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      tooltip: 'Limpar busca',
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      onPressed: () => _searchController.clear(),
                    )
                  : null,
            ),
            SizedBox(height: spacing.xs),
            _buildBulkActions(context, filteredLocais, isLight: isLight),
            SizedBox(height: spacing.xs),
            _buildLocaisContainer(
              context,
              filteredLocais,
              isLight: isLight,
              useUnifiedScroll: useUnifiedScroll,
            ),
          ],
        ),
      ),
    );
  }
}

class _ClaroLocalTile extends StatefulWidget {
  final String localName;
  final String metadataText;
  final bool isSelected;
  final VoidCallback onToggle;
  final ValueChanged<bool> onSetSelected;

  const _ClaroLocalTile({
    required this.localName,
    required this.metadataText,
    required this.isSelected,
    required this.onToggle,
    required this.onSetSelected,
  });

  @override
  State<_ClaroLocalTile> createState() => _ClaroLocalTileState();
}

class _ClaroLocalTileState extends State<_ClaroLocalTile> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Semantics(
      checked: widget.isSelected,
      label: widget.localName,
      child: Material(
        color: widget.isSelected ? colors.selected : colors.surface,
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
          focusColor: colors.focus.withValues(alpha: 0.2),
          child: Container(
            foregroundDecoration: _isFocused
                ? BoxDecoration(
                    border: Border.all(color: colors.borderFocus, width: 2.0),
                  )
                : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.localName,
                            softWrap: true,
                            style: typography.bodyMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: widget.isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                          if (widget.metadataText.isNotEmpty) ...[
                            SizedBox(height: spacing.xxs),
                            Text(
                              widget.metadataText,
                              softWrap: true,
                              style: typography.bodySmall.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.xs),
                    ExcludeFocus(
                      child: Checkbox(
                        value: widget.isSelected,
                        activeColor: colors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        onChanged: (val) => widget.onSetSelected(val == true),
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
}
