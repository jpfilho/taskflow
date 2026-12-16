import 'package:flutter/material.dart';
import '../../design_system/foundations/tf_breakpoints.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../design_system/foundations/tf_radius.dart';
import '../../models/nota_sap_analise.dart';
import '../../services/nota_sap_analise_service.dart';
import '../../services/theme_service.dart';

class NotaWorkspaceMaterialsTab extends StatefulWidget {
  final String notaSapId;
  final String? analiseId;
  final NotaSapAnaliseService service;

  const NotaWorkspaceMaterialsTab({
    super.key,
    required this.notaSapId,
    this.analiseId,
    required this.service,
  });

  @override
  State<NotaWorkspaceMaterialsTab> createState() =>
      _NotaWorkspaceMaterialsTabState();
}

class _NotaWorkspaceMaterialsTabState extends State<NotaWorkspaceMaterialsTab> {
  List<NotaSapMaterial> _materiais = [];
  bool _isLoading = true;
  bool _excluindo = false;
  int _loadSeq = 0;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregarMateriais();
  }

  @override
  void didUpdateWidget(covariant NotaWorkspaceMaterialsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notaSapId != widget.notaSapId ||
        oldWidget.service != widget.service) {
      _carregarMateriais();
    }
  }

  String _formatarQuantidade(double quantidade) {
    if (quantidade == quantidade.truncateToDouble()) {
      return quantidade.toInt().toString();
    }
    return quantidade.toString();
  }

  Future<void> _carregarMateriais() async {
    if (!mounted) return;
    final seq = ++_loadSeq;
    final notaSapIdAlvo = widget.notaSapId;
    setState(() {
      _isLoading = true;
      _erro = null;
    });

    try {
      final list = await widget.service.listarMateriais(notaSapIdAlvo);
      if (!mounted || seq != _loadSeq || widget.notaSapId != notaSapIdAlvo) {
        return;
      }
      setState(() {
        _materiais = list;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[NotaWorkspaceMaterialsTab] Erro ao carregar materiais: $e');
      if (!mounted || seq != _loadSeq || widget.notaSapId != notaSapIdAlvo) {
        return;
      }
      setState(() {
        _erro = 'Não foi possível carregar os materiais. Tente novamente.';
        _isLoading = false;
      });
    }
  }

  Future<void> _abrirDialogFormulario([NotaSapMaterial? materialExistente]) async {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final isEdicao = materialExistente != null;
    final formKey = GlobalKey<FormState>();

    final codigoController =
        TextEditingController(text: materialExistente?.codigoSap ?? '');
    final descricaoController =
        TextEditingController(text: materialExistente?.descricao ?? '');
    final quantidadeController = TextEditingController(
      text: _formatarQuantidade(materialExistente?.quantidade ?? 1.0),
    );
    final unidadeController =
        TextEditingController(text: materialExistente?.unidade ?? 'UN');
    final observacaoController =
        TextEditingController(text: materialExistente?.observacao ?? '');
    var status =
        materialExistente?.statusMaterial ?? NotaMaterialStatus.naoVerificado;

    bool? salvou;
    try {
      salvou = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          var salvando = false;
          return StatefulBuilder(
            builder: (dlgContext, setDialogState) {
              final dlgColors = dlgContext.tfColors;
              final campoCodigo = TextFormField(
                controller: codigoController,
                enabled: !salvando,
                decoration: InputDecoration(
                  labelText: 'Código SAP',
                  hintText: 'Ex: 104256',
                  filled: true,
                  fillColor: dlgColors.surfaceSecondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                ),
              );
              final campoStatus = DropdownButtonFormField<NotaMaterialStatus>(
                isExpanded: true,
                initialValue: status,
                decoration: InputDecoration(
                  labelText: 'Status do Material',
                  filled: true,
                  fillColor: dlgColors.surfaceSecondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                ),
                items: NotaMaterialStatus.values.map((s) {
                  return DropdownMenuItem(
                    value: s,
                    child: Text(
                      s.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: _getMaterialStatusColor(dlgContext, s),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: salvando
                    ? null
                    : (val) {
                        if (val != null) {
                          setDialogState(() => status = val);
                        }
                      },
              );
              final campoQtd = TextFormField(
                controller: quantidadeController,
                enabled: !salvando,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Obrigatório';
                  }
                  final n = double.tryParse(val.replaceAll(',', '.'));
                  if (n == null || n <= 0) {
                    return 'Qtd inválida';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  labelText: 'Quantidade *',
                  filled: true,
                  fillColor: dlgColors.surfaceSecondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                ),
              );
              final campoUnidade = TextFormField(
                controller: unidadeController,
                enabled: !salvando,
                decoration: InputDecoration(
                  labelText: 'Unidade',
                  hintText: 'UN, M, KG, PC...',
                  filled: true,
                  fillColor: dlgColors.surfaceSecondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                  ),
                ),
              );

              return PopScope(
                canPop: !salvando,
                child: AlertDialog(
                  backgroundColor: dlgColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r12),
                    side: BorderSide(color: dlgColors.borderSubtle),
                  ),
                  title: Text(
                    isEdicao ? 'Editar Material' : 'Adicionar Material',
                    style: typography.sectionTitle
                        .copyWith(color: dlgColors.textPrimary),
                  ),
                  content: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 480,
                      maxHeight: MediaQuery.sizeOf(dlgContext).height * 0.72,
                    ),
                    child: SizedBox(
                      width: double.maxFinite,
                      child: Form(
                        key: formKey,
                        child: SingleChildScrollView(
                          child: LayoutBuilder(
                            builder: (_, box) {
                              final empilharPares = box.maxWidth < 380;
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (empilharPares) ...[
                                    campoCodigo,
                                    SizedBox(height: spacing.md),
                                    campoStatus,
                                  ] else
                                    Row(
                                      children: [
                                        Expanded(flex: 2, child: campoCodigo),
                                        SizedBox(width: spacing.md),
                                        Expanded(flex: 3, child: campoStatus),
                                      ],
                                    ),
                                  SizedBox(height: spacing.md),
                                  TextFormField(
                                    controller: descricaoController,
                                    enabled: !salvando,
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) {
                                        return 'Informe a descrição do material';
                                      }
                                      return null;
                                    },
                                    decoration: InputDecoration(
                                      labelText: 'Descrição *',
                                      hintText:
                                          'Ex: Disjuntor Tripolar 200A 69kV...',
                                      filled: true,
                                      fillColor: dlgColors.surfaceSecondary,
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(TFRadius.r8),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: spacing.md),
                                  if (empilharPares) ...[
                                    campoQtd,
                                    SizedBox(height: spacing.md),
                                    campoUnidade,
                                  ] else
                                    Row(
                                      children: [
                                        Expanded(child: campoQtd),
                                        SizedBox(width: spacing.md),
                                        Expanded(child: campoUnidade),
                                      ],
                                    ),
                                  SizedBox(height: spacing.md),
                                  TextFormField(
                                    controller: observacaoController,
                                    enabled: !salvando,
                                    maxLines: 2,
                                    decoration: InputDecoration(
                                      labelText: 'Observação / Reserva',
                                      hintText:
                                          'Ex: Material localizado no almoxarifado central...',
                                      filled: true,
                                      fillColor: dlgColors.surfaceSecondary,
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(TFRadius.r8),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed:
                          salvando ? null : () => Navigator.of(ctx).pop(false),
                      child: Text(
                        'Cancelar',
                        style: TextStyle(color: dlgColors.textSecondary),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: dlgColors.primary,
                        foregroundColor: dlgColors.primaryForeground,
                      ),
                      onPressed: salvando
                          ? null
                          : () async {
                              if (!(formKey.currentState?.validate() ?? false)) {
                                return;
                              }
                              final qtd = double.parse(
                                quantidadeController.text.replaceAll(',', '.'),
                              );
                              final novoMaterial = NotaSapMaterial(
                                id: materialExistente?.id,
                                notaSapId: widget.notaSapId,
                                analiseId: widget.analiseId,
                                codigoSap: codigoController.text.trim().isEmpty
                                    ? null
                                    : codigoController.text.trim(),
                                descricao: descricaoController.text.trim(),
                                quantidade: qtd,
                                unidade: unidadeController.text.trim().isEmpty
                                    ? 'UN'
                                    : unidadeController.text
                                        .trim()
                                        .toUpperCase(),
                                statusMaterial: status,
                                observacao:
                                    observacaoController.text.trim().isEmpty
                                        ? null
                                        : observacaoController.text.trim(),
                                createdAt: materialExistente?.createdAt ??
                                    DateTime.now(),
                                updatedAt: DateTime.now(),
                              );

                              setDialogState(() => salvando = true);
                              try {
                                if (isEdicao) {
                                  await widget.service
                                      .atualizarMaterial(novoMaterial);
                                } else {
                                  await widget.service
                                      .adicionarMaterial(novoMaterial);
                                }
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop(true);
                                }
                              } catch (e) {
                                debugPrint(
                                  '[NotaWorkspaceMaterialsTab] Erro ao salvar material: $e',
                                );
                                if (ctx.mounted) {
                                  setDialogState(() => salvando = false);
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Não foi possível salvar o material. Tente novamente.',
                                        style: TextStyle(
                                          color: colors.dangerForeground,
                                        ),
                                      ),
                                      backgroundColor: colors.danger,
                                    ),
                                  );
                                }
                              }
                            },
                      child: salvando
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: dlgColors.primaryForeground,
                              ),
                            )
                          : Text(isEdicao ? 'Salvar' : 'Adicionar'),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } finally {
      codigoController.dispose();
      descricaoController.dispose();
      quantidadeController.dispose();
      unidadeController.dispose();
      observacaoController.dispose();
    }

    if (!mounted) return;
    if (salvou == true) {
      _carregarMateriais();
    }
  }

  Future<void> _confirmarExclusao(NotaSapMaterial mat) async {
    if (_excluindo || mat.id == null) return;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Text(
            'Excluir Material',
            style: typography.sectionTitle.copyWith(color: dlgColors.textPrimary),
          ),
          content: Text(
            'Deseja realmente remover o material "${mat.descricao}" da lista?',
            style: typography.bodyMedium.copyWith(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancelar',
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgColors.danger,
                foregroundColor: dlgColors.dangerForeground,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmou != true) return;
    setState(() => _excluindo = true);
    try {
      await widget.service.excluirMaterial(mat.id!);
      if (!mounted) return;
      _carregarMateriais();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Material removido com sucesso'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('[NotaWorkspaceMaterialsTab] Erro ao excluir material: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível excluir o material. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _excluindo = false);
      }
    }
  }

  Color _getMaterialStatusColor(BuildContext context, NotaMaterialStatus s) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (s) {
      case NotaMaterialStatus.naoVerificado:
        return context.tfColors.textSecondary;
      case NotaMaterialStatus.disponivel:
        return isDark ? Colors.green.shade300 : Colors.green.shade700;
      case NotaMaterialStatus.reservado:
        return isDark ? Colors.blue.shade300 : Colors.blue.shade700;
      case NotaMaterialStatus.aguardandoMaterial:
        return isDark ? Colors.orange.shade300 : Colors.orange.shade800;
      case NotaMaterialStatus.aguardandoCompra:
        return isDark ? Colors.amber.shade300 : Colors.amber.shade900;
      case NotaMaterialStatus.substituido:
        return isDark ? Colors.purple.shade300 : Colors.purple.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final isWide = MediaQuery.of(context).size.width >= 800;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrowLight =
            ThemeService.getCurrentTheme() == AppTheme.light &&
            constraints.maxWidth < TFBreakpoints.xs;

        return SingleChildScrollView(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: isNarrowLight
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: spacing.xxs),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  color: colors.primary,
                                  size: 20,
                                ),
                              ),
                              SizedBox(width: spacing.sm),
                              Expanded(
                                child: Text(
                                  'Materiais previstos ou reservados para a intervenção. Esta lista é puramente de apoio e NÃO bloqueia a programação da Nota SAP.',
                                  style: typography.caption.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: spacing.sm),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.primaryForeground,
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                  vertical: spacing.sm,
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text(
                                'Adicionar Material',
                                softWrap: true,
                                textAlign: TextAlign.center,
                              ),
                              onPressed: () => _abrirDialogFormulario(),
                            ),
                          ),
                        ],
                      )
                    : LayoutBuilder(
                        builder: (ctx, bannerBox) {
                          if (bannerBox.maxWidth < 370) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.inventory_2_outlined,
                                        color: colors.primary, size: 20),
                                    SizedBox(width: spacing.sm),
                                    Expanded(
                                      child: Text(
                                        'Materiais previstos ou reservados para a intervenção. Esta lista é puramente de apoio e NÃO bloqueia a programação da Nota SAP.',
                                        style: typography.caption.copyWith(
                                          color: colors.textSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: spacing.sm),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colors.primary,
                                    foregroundColor: colors.primaryForeground,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: spacing.md,
                                      vertical: spacing.sm,
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Adicionar Material'),
                                  onPressed: () => _abrirDialogFormulario(),
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Icon(Icons.inventory_2_outlined,
                                  color: colors.primary, size: 20),
                              SizedBox(width: spacing.sm),
                              Expanded(
                                child: Text(
                                  'Materiais previstos ou reservados para a intervenção. Esta lista é puramente de apoio e NÃO bloqueia a programação da Nota SAP.',
                                  style: typography.caption.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              SizedBox(width: spacing.sm),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.primaryForeground,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: spacing.md,
                                    vertical: spacing.sm,
                                  ),
                                ),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Adicionar Material'),
                                onPressed: () => _abrirDialogFormulario(),
                              ),
                            ],
                          );
                        },
                      ),
              ),

          SizedBox(height: spacing.md),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(40.0),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_erro != null)
            Container(
              padding: EdgeInsets.all(spacing.lg),
              decoration: BoxDecoration(
                color: colors.dangerBackground,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(
                  color: colors.danger.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _erro!,
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? colors.danger
                          : Colors.red.shade800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: spacing.md),
                  OutlinedButton(
                    onPressed: _carregarMateriais,
                    child: const Text('Tentar Novamente'),
                  ),
                ],
              ),
            )
          else if (_materiais.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.category_outlined,
                      size: 48, color: colors.textSecondary.withAlpha(120)),
                  SizedBox(height: spacing.md),
                  Text(
                    'Nenhum material cadastrado para esta Nota SAP',
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    'Clique em "Adicionar Material" para registrar peças, cabos ou insumos necessários.',
                    style: typography.caption
                        .copyWith(color: colors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
              else if (isWide)
                _buildTabelaDesktop(colors, typography, spacing)
              else
                _buildCardsMobile(
                  colors,
                  typography,
                  spacing,
                  isNarrowLight: isNarrowLight,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabelaDesktop(
    dynamic colors,
    dynamic typography,
    dynamic spacing,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TFRadius.r12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor:
                WidgetStateProperty.all(colors.surfaceSecondary),
            columns: const [
              DataColumn(label: Text('Código SAP')),
              DataColumn(label: Text('Descrição')),
              DataColumn(label: Text('Qtd.')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Observação')),
              DataColumn(label: Text('Ações')),
            ],
            rows: _materiais.map((mat) {
              final statusColor =
                  _getMaterialStatusColor(context, mat.statusMaterial);

              return DataRow(
                cells: [
                  DataCell(
                    Text(mat.codigoSap ?? '-',
                        style: typography.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600)),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: Text(
                        mat.descricao,
                        style: typography.bodyMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${_formatarQuantidade(mat.quantidade)} ${mat.unidade}',
                      style: typography.bodyMedium
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withAlpha(30),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: statusColor.withAlpha(100)),
                      ),
                      child: Text(
                        mat.statusMaterial.label,
                        style: TextStyle(
                          fontSize: 12,
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Text(
                        mat.observacao ?? '-',
                        style: typography.caption
                            .copyWith(color: colors.textSecondary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          color: colors.primary,
                          tooltip: 'Editar',
                          onPressed: () => _abrirDialogFormulario(mat),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          color: colors.danger,
                          tooltip: 'Excluir',
                          onPressed:
                              _excluindo ? null : () => _confirmarExclusao(mat),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildCardsMobile(
    dynamic colors,
    dynamic typography,
    dynamic spacing, {
    bool isNarrowLight = false,
  }) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _materiais.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final mat = _materiais[index];
        final statusColor =
            _getMaterialStatusColor(context, mat.statusMaterial);

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r8),
            side: BorderSide(color: colors.borderSubtle),
          ),
          color: colors.surface,
          child: Padding(
            padding: EdgeInsets.all(spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isNarrowLight) ...[
                  if (mat.codigoSap != null && mat.codigoSap!.isNotEmpty) ...[
                    Text(
                      'SAP: ${mat.codigoSap}',
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                  ],
                  Text(
                    mat.descricao,
                    style: typography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withAlpha(30),
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                      border: Border.all(color: statusColor.withAlpha(100)),
                    ),
                    child: Text(
                      mat.statusMaterial.label,
                      style: typography.caption.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(height: spacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: spacing.sm,
                      runSpacing: spacing.xs,
                      children: [
                        Text(
                          'Quantidade: ${_formatarQuantidade(mat.quantidade)} ${mat.unidade}',
                          style: typography.caption.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              color: colors.primary,
                              tooltip: 'Editar',
                              onPressed: () => _abrirDialogFormulario(mat),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              color: colors.danger,
                              tooltip: 'Excluir',
                              onPressed: _excluindo
                                  ? null
                                  : () => _confirmarExclusao(mat),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (mat.codigoSap != null &&
                                mat.codigoSap!.isNotEmpty)
                              Text(
                                'SAP: ${mat.codigoSap}',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            Text(
                              mat.descricao,
                              style: typography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withAlpha(30),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: statusColor.withAlpha(100)),
                          ),
                          child: Text(
                            mat.statusMaterial.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Quantidade: ${_formatarQuantidade(mat.quantidade)} ${mat.unidade}',
                          style: typography.caption.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        color: colors.primary,
                        tooltip: 'Editar',
                        onPressed: () => _abrirDialogFormulario(mat),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        color: colors.danger,
                        tooltip: 'Excluir',
                        onPressed:
                            _excluindo ? null : () => _confirmarExclusao(mat),
                      ),
                    ],
                  ),
                ],
                if (mat.observacao != null && mat.observacao!.isNotEmpty) ...[
                  Divider(height: spacing.md, color: colors.borderSubtle),
                  Text(
                    'Obs: ${mat.observacao}',
                    style: typography.caption
                        .copyWith(color: colors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
