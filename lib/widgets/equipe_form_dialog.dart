import 'package:flutter/material.dart';
import 'package:dropdown_search/dropdown_search.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/equipe.dart';
import '../models/executor.dart';
import '../models/equipe_executor.dart';
import '../models/regional.dart';
import '../models/divisao.dart';
import '../models/segmento.dart';
import '../services/executor_service.dart';
import '../services/regional_service.dart';
import '../services/divisao_service.dart';
import '../services/segmento_service.dart';
import '../services/auth_service_simples.dart';

class EquipeFormDialog extends StatefulWidget {
  final Equipe? equipe;

  const EquipeFormDialog({
    super.key,
    this.equipe,
  });

  @override
  State<EquipeFormDialog> createState() => _EquipeFormDialogState();
}

class _EquipeFormDialogState extends State<EquipeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nomeController;
  late TextEditingController _descricaoController;
  ExecutorService? _executorServiceInstance;
  RegionalService? _regionalServiceInstance;
  DivisaoService? _divisaoServiceInstance;
  SegmentoService? _segmentoServiceInstance;
  AuthServiceSimples? _authServiceInstance;

  ExecutorService get _executorService =>
      _executorServiceInstance ??= ExecutorService();
  RegionalService get _regionalService =>
      _regionalServiceInstance ??= RegionalService();
  DivisaoService get _divisaoService =>
      _divisaoServiceInstance ??= DivisaoService();
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();
  AuthServiceSimples get _authService =>
      _authServiceInstance ??= AuthServiceSimples();
  
  List<Executor> _executores = [];
  List<Regional> _regionais = [];
  List<Divisao> _allDivisoes = [];
  List<Divisao> _filteredDivisoes = [];
  List<Segmento> _segmentos = [];
  List<EquipeExecutor> _equipeExecutores = [];
  
  String _tipo = 'FIXA';
  Regional? _selectedRegional;
  Divisao? _selectedDivisao;
  Segmento? _selectedSegmento;
  bool _ativo = true;
  bool _isSaving = false;
  
  bool _isLoadingExecutores = true;
  bool _isLoadingRegionais = true;
  bool _isLoadingDivisoes = true;
  bool _isLoadingSegmentos = true;
  int _execSeq = 0;

  @override
  void initState() {
    super.initState();
    _nomeController = TextEditingController(
      text: widget.equipe?.nome ?? '',
    );
    _descricaoController = TextEditingController(
      text: widget.equipe?.descricao ?? '',
    );
    _tipo = widget.equipe?.tipo ?? 'FIXA';
    _ativo = widget.equipe?.ativo ?? true;
    _equipeExecutores = widget.equipe?.executores.toList() ?? [];
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadRegionais(),
      _loadDivisoes(),
      _loadSegmentos(),
    ]);
    await _loadExecutores();
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  Future<void> _loadExecutores() async {
    if (!mounted) return;
    final seq = ++_execSeq;
    setState(() => _isLoadingExecutores = true);
    try {
      final usuario = _authService.currentUser;
      final executores = await _executorService.getExecutoresPorPerfilUsuario(
        regionalIds: usuario?.regionalIds ?? [],
        divisaoIds: usuario?.divisaoIds ?? [],
        segmentoIds: usuario?.segmentoIds ?? [],
        formRegionalId: _selectedRegional?.id,
        formDivisaoId: _selectedDivisao?.id,
        formSegmentoId: _selectedSegmento?.id,
      );
      if (mounted && seq == _execSeq) {
        setState(() {
          _executores = executores;
          _isLoadingExecutores = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar executores por perfil: $e');
      try {
        final executores = await _executorService.getExecutoresAtivos();
        if (mounted && seq == _execSeq) {
          setState(() {
            _executores = executores;
            _isLoadingExecutores = false;
          });
        }
      } catch (err) {
        if (mounted && seq == _execSeq) {
          setState(() => _isLoadingExecutores = false);
        }
      }
    }
  }

  Future<void> _loadRegionais() async {
    if (!mounted) return;
    setState(() => _isLoadingRegionais = true);
    try {
      final regionais = await _regionalService.getAllRegionais();
      if (!mounted) return;
      setState(() {
        _regionais = regionais;
        _isLoadingRegionais = false;

        if (widget.equipe != null && widget.equipe!.regionalId != null) {
          try {
            _selectedRegional = regionais.firstWhere(
              (r) => r.id == widget.equipe!.regionalId,
            );
          } catch (e) {
            _selectedRegional = null;
          }
        }
      });
    } catch (e) {
      debugPrint('Erro ao carregar regionais: $e');
      if (mounted) setState(() => _isLoadingRegionais = false);
    }
  }

  Future<void> _loadDivisoes() async {
    if (!mounted) return;
    setState(() => _isLoadingDivisoes = true);
    try {
      final divisoes = await _divisaoService.getAllDivisoes();
      if (!mounted) return;
      setState(() {
        _allDivisoes = divisoes;
        _isLoadingDivisoes = false;
        _updateFilteredDivisoes();

        if (widget.equipe != null && widget.equipe!.divisaoId != null) {
          try {
            _selectedDivisao = _filteredDivisoes.firstWhere(
              (d) => d.id == widget.equipe!.divisaoId,
            );
          } catch (e) {
            _selectedDivisao = null;
          }
        }
      });
    } catch (e) {
      debugPrint('Erro ao carregar divisões: $e');
      if (mounted) setState(() => _isLoadingDivisoes = false);
    }
  }

  Future<void> _loadSegmentos() async {
    if (!mounted) return;
    setState(() => _isLoadingSegmentos = true);
    try {
      final segmentos = await _segmentoService.getAllSegmentos();
      if (!mounted) return;
      setState(() {
        _segmentos = segmentos;
        _isLoadingSegmentos = false;

        if (widget.equipe != null && widget.equipe!.segmentoId != null) {
          try {
            _selectedSegmento = segmentos.firstWhere(
              (s) => s.id == widget.equipe!.segmentoId,
            );
          } catch (e) {
            _selectedSegmento = null;
          }
        }
      });
    } catch (e) {
      debugPrint('Erro ao carregar segmentos: $e');
      if (mounted) setState(() => _isLoadingSegmentos = false);
    }
  }

  void _updateFilteredDivisoes() {
    if (_selectedRegional != null) {
      _filteredDivisoes = _allDivisoes
          .where((d) => d.atuaNaRegional(_selectedRegional!.id))
          .toList();
    } else {
      _filteredDivisoes = _allDivisoes;
    }
  }

  void _onRegionalChanged(Regional? regional) {
    setState(() {
      _selectedRegional = regional;
      _selectedDivisao = null;
      _updateFilteredDivisoes();
    });
    _loadExecutores();
  }

  void _onDivisaoChanged(Divisao? divisao) {
    setState(() {
      _selectedDivisao = divisao;
    });
    _loadExecutores();
  }

  void _onSegmentoChanged(Segmento? segmento) {
    setState(() {
      _selectedSegmento = segmento;
    });
    _loadExecutores();
  }

  void _adicionarExecutor(Executor executor, String papel) {
    final index = _equipeExecutores.indexWhere(
      (e) => e.executorId == executor.id,
    );
    
    if (index >= 0) {
      _equipeExecutores[index] = EquipeExecutor(
        executorId: executor.id,
        executorNome: executor.nomeCompleto ?? executor.nome,
        papel: papel,
      );
    } else {
      _equipeExecutores.add(EquipeExecutor(
        executorId: executor.id,
        executorNome: executor.nomeCompleto ?? executor.nome,
        papel: papel,
      ));
    }
  }

  void _removerExecutor(String executorId) {
    setState(() {
      _equipeExecutores.removeWhere((e) => e.executorId == executorId);
    });
  }

  void _alterarPapel(String executorId, String novoPapel) {
    setState(() {
      final index = _equipeExecutores.indexWhere(
        (e) => e.executorId == executorId,
      );
      if (index >= 0) {
        final executor = _equipeExecutores[index];
        _equipeExecutores[index] = EquipeExecutor(
          executorId: executor.executorId,
          executorNome: executor.executorNome,
          papel: novoPapel,
        );
      }
    });
  }

  void _save() {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSaving = true);
      final equipe = Equipe(
        id: widget.equipe?.id ?? '',
        nome: _nomeController.text.trim(),
        descricao: _descricaoController.text.trim().isEmpty
            ? null
            : _descricaoController.text.trim(),
        tipo: _tipo,
        regionalId: _selectedRegional?.id,
        divisaoId: _selectedDivisao?.id,
        segmentoId: _selectedSegmento?.id,
        ativo: _ativo,
        executores: _equipeExecutores,
      );

      Navigator.of(context).pop(equipe);
    }
  }

  bool _isLightTheme(BuildContext context) {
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

  bool _fitsComposicaoHeaderInSingleRow(
    BuildContext context,
    double maxWidth,
    String titleText,
  ) {
    if (!maxWidth.isFinite) return true;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final baseStyle = DefaultTextStyle.of(context).style;
    final titleWidth = _measureSingleLineWidth(
      context,
      titleText,
      baseStyle.merge(
        typography.bodyMedium.copyWith(fontWeight: FontWeight.w600),
      ),
    );
    final buttonTextWidth = _measureSingleLineWidth(
      context,
      'Adicionar Executor',
      baseStyle.merge(typography.labelSmall),
    );
    // leadingIcon (16) + gap (spacing.sm) + padding horizontal (spacing.md * 2) + folga (4)
    final buttonWidth =
        16.0 + spacing.sm + buttonTextWidth + (spacing.md * 2) + 4.0;
    return (titleWidth + spacing.sm + buttonWidth) <= maxWidth;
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

  Widget _buildSearchableDropdown<T extends Object>({
    required String label,
    required T? value,
    required List<T> items,
    required String Function(T) getDisplayText,
    required void Function(T?) onChanged,
    bool isRequired = false,
    bool isLoading = false,
    String? hint,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isLight = _isLightTheme(context);

    final labelText = Text(
      label,
      style: typography.labelMedium.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              isLight ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            isLight ? Flexible(child: labelText) : labelText,
            if (isRequired) ...[
              SizedBox(width: spacing.xxs),
              Text(
                '*',
                style: typography.labelMedium.copyWith(
                  color: colors.danger,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.xxs),
        DropdownSearch<T>(
          popupProps: PopupProps.menu(
            showSearchBox: true,
            searchFieldProps: TextFieldProps(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Pesquisar $label...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            menuProps: MenuProps(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
            ),
            constraints: const BoxConstraints(maxHeight: 280),
          ),
          items: (filter, loadProps) => items,
          selectedItem: value,
          itemAsString: getDisplayText,
          compareFn: (a, b) => a == b,
          onChanged: onChanged,
          enabled: !isLoading,
          filterFn: (item, filter) {
            if (filter.isEmpty) return true;
            return getDisplayText(item).toLowerCase().contains(filter.toLowerCase());
          },
          decoratorProps: DropDownDecoratorProps(
            decoration: InputDecoration(
              isDense: true,
              hintText: isLoading ? 'Carregando...' : (hint ?? 'Selecione $label'),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: colors.primary, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.equipe != null;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isLight = _isLightTheme(context);
    final mediaQuery = MediaQuery.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final availableHeight = mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final moveSubtitleToBody = isLight &&
        (availableHeight < 460 ||
            (mediaQuery.size.width <= 360 && textScale >= 1.75));
    const subtitleText = 'Atualize os dados e a composição da equipe.';
    final composicaoTitle = 'Composição da Equipe (${_equipeExecutores.length})';

    Widget buildAddExecutorButton({required bool stacked}) {
      return TFButton(
        label: 'Adicionar Executor',
        leadingIcon: Icons.group_add_rounded,
        size: TFButtonSize.small,
        variant: TFButtonVariant.secondary,
        fullWidth: stacked,
        allowMultiline: stacked,
        onPressed: _showAdicionarExecutoresDialog,
      );
    }

    return TFFormDialog(
      title: isEditing ? 'Editar Equipe' : 'Nova Equipe',
      subtitle: moveSubtitleToBody ? null : subtitleText,
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Equipe',
      isSaving: _isSaving,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (moveSubtitleToBody) ...[
              Text(
                subtitleText,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: spacing.md),
            ],
            if (isLight)
              _buildWrappingFieldLabel(
                context,
                'Nome da Equipe',
                isRequired: true,
              ),
            TFTextField(
              label: isLight ? null : 'Nome da Equipe',
              controller: _nomeController,
              required: true,
              hint: 'Informe o nome da equipe',
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Campo obrigatório';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            if (isLight) _buildWrappingFieldLabel(context, 'Descrição'),
            TFTextField(
              label: isLight ? null : 'Descrição',
              controller: _descricaoController,
              hint: 'Descrição operacional da equipe (opcional)',
              maxLines: 2,
            ),
            SizedBox(height: spacing.md),
            TFDropdown<String>(
              label: 'Tipo',
              isRequired: true,
              value: _tipo,
              items: const ['FIXA', 'FLEXIVEL'],
              displayText: (t) => t == 'FIXA' ? 'Fixa' : 'Flexível',
              onChanged: (val) {
                if (val != null) {
                  setState(() => _tipo = val);
                }
              },
            ),
            SizedBox(height: spacing.lg),
            Text(
              'Vínculos Organizacionais (Opcionais)',
              style: typography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: spacing.sm),
            _buildSearchableDropdown<Regional>(
              label: 'Regional',
              value: _selectedRegional,
              items: _regionais,
              getDisplayText: (r) => r.regional,
              isLoading: _isLoadingRegionais,
              hint: 'Selecione uma Regional',
              onChanged: _onRegionalChanged,
            ),
            SizedBox(height: spacing.md),
            _buildSearchableDropdown<Divisao>(
              label: 'Divisão',
              value: _selectedDivisao,
              items: _filteredDivisoes,
              getDisplayText: (d) => d.divisao,
              isLoading: _isLoadingDivisoes,
              hint: 'Selecione uma Divisão',
              onChanged: _onDivisaoChanged,
            ),
            SizedBox(height: spacing.md),
            _buildSearchableDropdown<Segmento>(
              label: 'Segmento',
              value: _selectedSegmento,
              items: _segmentos,
              getDisplayText: (s) => s.segmento,
              isLoading: _isLoadingSegmentos,
              hint: 'Selecione um Segmento',
              onChanged: _onSegmentoChanged,
            ),
            SizedBox(height: spacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final stackHeader = isLight &&
                    !_fitsComposicaoHeaderInSingleRow(
                      context,
                      constraints.maxWidth,
                      composicaoTitle,
                    );
                final titleText = Text(
                  composicaoTitle,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: isLight ? null : TextOverflow.ellipsis,
                );
                if (stackHeader) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      titleText,
                      SizedBox(height: spacing.xs),
                      buildAddExecutorButton(stacked: true),
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: titleText),
                    SizedBox(width: spacing.sm),
                    buildAddExecutorButton(stacked: false),
                  ],
                );
              },
            ),
            SizedBox(height: spacing.xs),
            Container(
              constraints: BoxConstraints(
                maxHeight: isLight && textScale > 1.15 ? 260 : 220,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: _isLoadingExecutores
                  ? const Center(child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ))
                  : _equipeExecutores.isEmpty
                      ? Padding(
                          padding: EdgeInsets.all(spacing.md),
                          child: Center(
                            child: Text(
                              'Nenhum executor alocado nesta equipe',
                              style: typography.bodySmall.copyWith(color: colors.textSecondary),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: _equipeExecutores.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: colors.borderSubtle),
                          itemBuilder: (context, index) {
                            final equipeExecutor = _equipeExecutores[index];
                            final executor = _executores.firstWhere(
                              (e) => e.id == equipeExecutor.executorId,
                              orElse: () => Executor(
                                id: equipeExecutor.executorId,
                                nome: equipeExecutor.executorNome,
                              ),
                            );
                            final nameText = Text(
                              executor.nomeCompleto ?? executor.nome,
                              style: typography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            );
                            final roleDropdown = Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: isLight ? colors.surfaceSecondary : Colors.grey[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isLight ? colors.borderDefault : Colors.grey[300]!,
                                ),
                              ),
                              child: DropdownButton<String>(
                                value: equipeExecutor.papel,
                                isDense: true,
                                isExpanded: true,
                                underline: const SizedBox(),
                                style: isLight
                                    ? typography.bodySmall.copyWith(color: colors.textPrimary)
                                    : TextStyle(fontSize: 12, color: colors.textPrimary),
                                items: const [
                                  DropdownMenuItem(value: 'FISCAL', child: Text('Fiscal')),
                                  DropdownMenuItem(value: 'TST', child: Text('TST')),
                                  DropdownMenuItem(value: 'ENCARREGADO', child: Text('Encarregado')),
                                  DropdownMenuItem(value: 'EXECUTOR', child: Text('Executor')),
                                ],
                                onChanged: (novoPapel) {
                                  if (novoPapel != null) {
                                    _alterarPapel(executor.id, novoPapel);
                                  }
                                },
                              ),
                            );
                            final removeButton = IconButton(
                              icon: Icon(Icons.delete_outline_rounded, size: 18, color: colors.danger),
                              onPressed: () => _removerExecutor(executor.id),
                              tooltip: 'Remover da equipe',
                            );

                            return Padding(
                              padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final stackItem = isLight &&
                                      (constraints.maxWidth < 360 || textScale > 1.15);
                                  if (stackItem) {
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(child: nameText),
                                            removeButton,
                                          ],
                                        ),
                                        SizedBox(height: spacing.xs),
                                        roleDropdown,
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(flex: 4, child: nameText),
                                      SizedBox(width: spacing.sm),
                                      Expanded(flex: 3, child: roleDropdown),
                                      removeButton,
                                    ],
                                  );
                                },
                              ),
                            );
                          },
                        ),
            ),
            SizedBox(height: spacing.lg),
            TFSwitch(
              label: 'Ativo',
              description: 'Define se a equipe está ativa para execução e programação de tarefas',
              value: _ativo,
              onChanged: (value) => setState(() => _ativo = value),
            ),
          ],
        ),
      ),
    );
  }

  void _showAdicionarExecutoresDialog() {
    final executoresDisponiveis = _executores.where((executor) {
      return !_equipeExecutores.any((e) => e.executorId == executor.id);
    }).toList();

    if (executoresDisponiveis.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum executor disponível no escopo selecionado'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final Set<String> selecionadosIds = {};
    String papelPadrao = 'EXECUTOR';
    String? modalSegmentoId = _selectedSegmento?.id;
    String query = '';
    final searchCtrl = TextEditingController();
    final scrollController = ScrollController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDlgState) {
          final filtrados = executoresDisponiveis.where((e) {
            // Filtro por Segmento selecionado no modal
            if (modalSegmentoId != null && modalSegmentoId!.isNotEmpty) {
              final temSegmentoId = e.segmentoIds.contains(modalSegmentoId);
              final temSegmentoNome = _segmentos.any(
                (s) => s.id == modalSegmentoId && e.segmentos.any((seg) => seg.toLowerCase() == s.segmento.toLowerCase()),
              );
              // Se o executor tem segmentos específicos e não bate com o selecionado, filtra
              if (!temSegmentoId && !temSegmentoNome && e.segmentoIds.isNotEmpty) {
                return false;
              }
            }

            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            final n = (e.nomeCompleto ?? e.nome).toLowerCase();
            final f = (e.funcao ?? '').toLowerCase();
            final m = (e.matricula ?? '').toLowerCase();
            final d = (e.divisao ?? '').toLowerCase();
            final s = e.segmentos.join(' ').toLowerCase();
            return n.contains(q) || f.contains(q) || m.contains(q) || d.contains(q) || s.contains(q);
          }).toList();

          final todosFiltradosSelecionados = filtrados.isNotEmpty &&
              filtrados.every((e) => selecionadosIds.contains(e.id));

          final isLight = _isLightTheme(ctx);
          final colors = ctx.tfColors;
          final typography = ctx.tfTypography;
          final spacing = ctx.tfSpacing;
          final mediaQuery = MediaQuery.of(ctx);
          final screenHeight = mediaQuery.size.height;
          final isMobile = TFBreakpoints.isMobile(ctx);
          final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
          final availableHeight = screenHeight - mediaQuery.viewInsets.bottom;
          final useCompactLight = isLight && (isMobile || textScale > 1.15);
          final useScrollableLightBody =
              isLight && (availableHeight < 480 || useCompactLight);

          void toggleSelecionarTodos() {
            setDlgState(() {
              if (todosFiltradosSelecionados) {
                for (final e in filtrados) {
                  selecionadosIds.remove(e.id);
                }
              } else {
                for (final e in filtrados) {
                  selecionadosIds.add(e.id);
                }
              }
            });
          }

          void confirmarAdicao() {
            setState(() {
              for (final id in selecionadosIds) {
                final exec = _executores.firstWhere((e) => e.id == id);
                _adicionarExecutor(exec, papelPadrao);
              }
            });
            Navigator.of(ctx).pop();
          }

          final searchField = TextField(
            controller: searchCtrl,
            autofocus: !(isLight && isMobile),
            decoration: InputDecoration(
              hintText: 'Pesquisar por nome, matrícula, função ou segmento...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        setDlgState(() {
                          query = '';
                          searchCtrl.clear();
                        });
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: isLight ? colors.surfaceSecondary : Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? colors.borderDefault : Colors.grey[300]!,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isLight ? colors.borderDefault : Colors.grey[300]!,
                ),
              ),
            ),
            onChanged: (v) => setDlgState(() => query = v),
          );

          final dropdownBg = isLight ? colors.surfaceSecondary : Colors.grey[100];
          final dropdownBorder = isLight ? colors.borderDefault : Colors.grey[300]!;
          final dropdownTextStyle = isLight
              ? typography.bodySmall.copyWith(color: colors.textPrimary)
              : const TextStyle(fontSize: 12, color: Colors.black87);

          final papelDropdown = Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: dropdownBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: dropdownBorder),
            ),
            child: DropdownButton<String>(
              value: papelPadrao,
              isDense: true,
              isExpanded: useCompactLight,
              underline: const SizedBox(),
              style: dropdownTextStyle,
              items: const [
                DropdownMenuItem(value: 'EXECUTOR', child: Text('Executor')),
                DropdownMenuItem(value: 'ENCARREGADO', child: Text('Encarregado')),
                DropdownMenuItem(value: 'TST', child: Text('TST')),
                DropdownMenuItem(value: 'FISCAL', child: Text('Fiscal')),
              ],
              onChanged: (p) {
                if (p != null) setDlgState(() => papelPadrao = p);
              },
            ),
          );

          final segmentoDropdown = Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: dropdownBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: dropdownBorder),
            ),
            child: DropdownButton<String?>(
              value: modalSegmentoId,
              isDense: true,
              isExpanded: useCompactLight,
              underline: const SizedBox(),
              style: dropdownTextStyle,
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todos os Segmentos'),
                ),
                ..._segmentos.map(
                  (s) => DropdownMenuItem<String?>(
                    value: s.id,
                    child: Text(s.segmento),
                  ),
                ),
              ],
              onChanged: (sId) {
                setDlgState(() => modalSegmentoId = sId);
              },
            ),
          );

          final selectAllLabel = todosFiltradosSelecionados
              ? 'Desmarcar Todos'
              : 'Selecionar Todos';

          final filtersSection = useCompactLight
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Papel',
                      style: typography.labelMedium.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    papelDropdown,
                    if (_segmentos.isNotEmpty) ...[
                      SizedBox(height: spacing.xs),
                      Text(
                        'Segmento',
                        style: typography.labelMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      SizedBox(height: spacing.xxs),
                      segmentoDropdown,
                    ],
                    SizedBox(height: spacing.xs),
                    TFButton(
                      label: selectAllLabel,
                      leadingIcon: Icons.done_all,
                      size: TFButtonSize.small,
                      variant: TFButtonVariant.tertiary,
                      fullWidth: true,
                      allowMultiline: true,
                      onPressed: filtrados.isEmpty ? null : toggleSelecionarTodos,
                    ),
                  ],
                )
              : Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Papel: ',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const SizedBox(width: 4),
                        papelDropdown,
                      ],
                    ),
                    if (_segmentos.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Segmento: ',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(width: 4),
                          segmentoDropdown,
                        ],
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.done_all, size: 16),
                      label: Text(
                        selectAllLabel,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: filtrados.isEmpty ? null : toggleSelecionarTodos,
                    ),
                  ],
                );

          Widget buildExecutorTile(int idx) {
            final exec = filtrados[idx];
            final isSelected = selecionadosIds.contains(exec.id);
            final subtitleParts = <String>[];
            if (exec.funcao != null && exec.funcao!.isNotEmpty) {
              subtitleParts.add(exec.funcao!);
            }
            if (exec.matricula != null && exec.matricula!.isNotEmpty) {
              subtitleParts.add('Matrícula: ${exec.matricula}');
            }
            if (exec.divisao != null && exec.divisao!.isNotEmpty) {
              subtitleParts.add(exec.divisao!);
            }
            if (exec.segmentos.isNotEmpty) {
              subtitleParts.add('Segmento: ${exec.segmentos.join(", ")}');
            }

            return CheckboxListTile(
              value: isSelected,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                exec.nomeCompleto ?? exec.nome,
                style: isLight
                    ? typography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      )
                    : const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              subtitle: subtitleParts.isNotEmpty
                  ? Text(
                      subtitleParts.join(' • '),
                      style: isLight
                          ? typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            )
                          : TextStyle(color: Colors.grey[600], fontSize: 11),
                    )
                  : null,
              onChanged: (val) {
                setDlgState(() {
                  if (val == true) {
                    selecionadosIds.add(exec.id);
                  } else {
                    selecionadosIds.remove(exec.id);
                  }
                });
              },
            );
          }

          final listSection = filtrados.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: Center(
                    child: Text(
                      'Nenhum executor encontrado',
                      style: isLight
                          ? typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            )
                          : TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                  ),
                )
              : useScrollableLightBody
                  ? ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtrados.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) => buildExecutorTile(idx),
                    )
                  : Scrollbar(
                      controller: scrollController,
                      thumbVisibility: true,
                      child: ListView.separated(
                        controller: scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: filtrados.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) => buildExecutorTile(idx),
                      ),
                    );

          final countText = Text(
            '${selecionadosIds.length} selecionado(s)',
            style: isLight
                ? typography.labelMedium.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  )
                : const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1726C8),
                  ),
          );

          final addLabel = 'Adicionar (${selecionadosIds.length})';
          final onConfirm = selecionadosIds.isEmpty ? null : confirmarAdicao;

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            insetPadding: isLight
                ? EdgeInsets.symmetric(
                    horizontal: isMobile ? spacing.sm : 20,
                    vertical: isMobile ? spacing.md : 24,
                  )
                : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 680,
                maxHeight: isLight
                    ? (availableHeight * 0.9).clamp(240.0, 750.0)
                    : (screenHeight * 0.85).clamp(450.0, 750.0),
              ),
              child: Padding(
                padding: EdgeInsets.all(isLight && isMobile ? spacing.md : 20),
                child: Column(
                  mainAxisSize:
                      useScrollableLightBody ? MainAxisSize.min : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        Icon(
                          Icons.group_add_rounded,
                          color: isLight ? colors.primary : const Color(0xFF1726C8),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Adicionar Executores',
                            style: isLight
                                ? (useScrollableLightBody
                                        ? typography.cardTitle
                                        : typography.sectionTitle)
                                    .copyWith(color: colors.textPrimary)
                                : const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (useScrollableLightBody)
                      Flexible(
                        child: Scrollbar(
                          controller: scrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: scrollController,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                searchField,
                                const SizedBox(height: 10),
                                filtersSection,
                                const SizedBox(height: 8),
                                const Divider(height: 1),
                                listSection,
                              ],
                            ),
                          ),
                        ),
                      )
                    else ...[
                      searchField,
                      const SizedBox(height: 10),
                      filtersSection,
                      const SizedBox(height: 8),
                      const Divider(height: 1),
                      Expanded(child: listSection),
                    ],
                    const Divider(height: 1),
                    const SizedBox(height: 12),

                    // Footer Buttons
                    if (isLight)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stackFooter =
                              constraints.maxWidth < 380 || textScale > 1.15;
                          if (stackFooter) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                countText,
                                SizedBox(height: spacing.xs),
                                TFButton(
                                  label: 'Cancelar',
                                  variant: TFButtonVariant.secondary,
                                  fullWidth: true,
                                  allowMultiline: true,
                                  onPressed: () => Navigator.of(ctx).pop(),
                                ),
                                SizedBox(height: spacing.xs),
                                TFButton(
                                  label: addLabel,
                                  variant: TFButtonVariant.primary,
                                  fullWidth: true,
                                  allowMultiline: true,
                                  onPressed: onConfirm,
                                ),
                              ],
                            );
                          }
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: countText),
                              SizedBox(width: spacing.sm),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TFButton(
                                    label: 'Cancelar',
                                    variant: TFButtonVariant.secondary,
                                    onPressed: () => Navigator.of(ctx).pop(),
                                  ),
                                  SizedBox(width: spacing.sm),
                                  TFButton(
                                    label: addLabel,
                                    variant: TFButtonVariant.primary,
                                    onPressed: onConfirm,
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      )
                    else
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          countText,
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Cancelar'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1726C8),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: onConfirm,
                                child: Text(addLabel),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        searchCtrl.dispose();
        scrollController.dispose();
      });
    });
  }
}
