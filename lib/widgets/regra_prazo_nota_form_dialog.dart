import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/regra_prazo_nota.dart';
import '../models/segmento.dart';
import '../services/segmento_service.dart';

class RegraPrazoNotaFormDialog extends StatefulWidget {
  final RegraPrazoNota? regra;

  const RegraPrazoNotaFormDialog({
    super.key,
    this.regra,
  });

  @override
  State<RegraPrazoNotaFormDialog> createState() => _RegraPrazoNotaFormDialogState();
}

class _RegraPrazoNotaFormDialogState extends State<RegraPrazoNotaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _diasPrazoController;
  late TextEditingController _descricaoController;
  String? _selectedPrioridade;
  String? _selectedDataReferencia;
  Set<String> _selectedSegmentoIds = {};
  bool _ativo = true;
  bool _isSaving = false;
  List<Segmento> _segmentos = [];
  bool _isLoadingSegmentos = true;
  bool _segmentosError = false;
  SegmentoService? _segmentoServiceInstance;
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();

  final List<String> _prioridades = [
    'Alta',
    'Baixa',
    'Emergência',
    'Média',
    'Monitoramento',
    'Por Oportunidade',
    'Urgência',
  ];

  final List<Map<String, String>> _dataReferencias = [
    {'value': 'criacao', 'label': 'Data de Criação'},
    {'value': 'inicio_desejado', 'label': 'Início da Avaria'},
  ];

  @override
  void initState() {
    super.initState();
    _diasPrazoController = TextEditingController(
      text: widget.regra?.diasPrazo.toString() ?? '',
    );
    _descricaoController = TextEditingController(
      text: widget.regra?.descricao ?? '',
    );
    _selectedPrioridade = widget.regra?.prioridade;
    _selectedDataReferencia = widget.regra?.dataReferencia;
    _selectedSegmentoIds = widget.regra?.segmentoIds.toSet() ?? {};
    _ativo = widget.regra?.ativo ?? true;
    _loadSegmentos();
  }

  Future<void> _loadSegmentos() async {
    if (mounted) {
      setState(() {
        _isLoadingSegmentos = true;
        _segmentosError = false;
      });
    }
    try {
      final segmentos = await _segmentoService.getAllSegmentos();
      if (mounted) {
        setState(() {
          _segmentos = segmentos;
          _isLoadingSegmentos = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar segmentos: $e');
      if (mounted) {
        setState(() {
          _isLoadingSegmentos = false;
          _segmentosError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _diasPrazoController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  void _save() {
    if (_isSaving) return;

    if (_formKey.currentState!.validate()) {
      if (_selectedPrioridade == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, selecione uma prioridade'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (_selectedDataReferencia == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, selecione a data de referência'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() => _isSaving = true);

      final regra = RegraPrazoNota(
        id: widget.regra?.id ?? '',
        prioridade: _selectedPrioridade!,
        diasPrazo: int.parse(_diasPrazoController.text.trim()),
        dataReferencia: _selectedDataReferencia!,
        segmentoIds: _selectedSegmentoIds.toList(),
        ativo: _ativo,
        descricao: _descricaoController.text.trim().isEmpty 
            ? null 
            : _descricaoController.text.trim(),
        createdAt: widget.regra?.createdAt,
        updatedAt: DateTime.now(),
      );

      Navigator.of(context).pop(regra);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.regra != null;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFFormDialog(
      title: isEditing ? 'Editar Regra de Prazo' : 'Nova Regra de Prazo',
      subtitle: 'Defina os prazos regulamentares para atendimento de notas.',
      saveLabel: isEditing ? 'Salvar Alterações' : 'Criar Regra',
      isSaving: _isSaving,
      onSave: _save,
      onCancel: () => Navigator.of(context).pop(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TFDropdown<String>(
              label: 'Prioridade',
              isRequired: true,
              value: _selectedPrioridade,
              items: _prioridades,
              displayText: (p) => p,
              onChanged: (value) {
                setState(() {
                  _selectedPrioridade = value;
                });
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Selecione uma prioridade';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            TFTextField(
              controller: _diasPrazoController,
              label: 'Dias de Prazo',
              hint: 'Ex: 5, 10, 30',
              helperText: 'Quantidade de dias para conclusão',
              required: true,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Informe a quantidade de dias';
                }
                final dias = int.tryParse(value.trim());
                if (dias == null || dias <= 0) {
                  return 'Dias deve ser um número maior que zero';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            TFDropdown<String>(
              label: 'Data de Referência',
              isRequired: true,
              value: _selectedDataReferencia,
              items: _dataReferencias.map((d) => d['value']!).toList(),
              displayText: (val) {
                final match = _dataReferencias.firstWhere(
                  (d) => d['value'] == val,
                  orElse: () => {'label': val},
                );
                return match['label']!;
              },
              onChanged: (value) {
                setState(() {
                  _selectedDataReferencia = value;
                });
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Selecione a data de referência';
                }
                return null;
              },
            ),
            SizedBox(height: spacing.md),
            _isLoadingSegmentos
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: TFLoading(
                        mode: TFLoadingMode.section,
                        message: 'Carregando segmentos...',
                      ),
                    ),
                  )
                : _segmentosError
                    ? TFCard(
                        child: Padding(
                          padding: EdgeInsets.all(spacing.sm),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Não foi possível carregar os segmentos.',
                                  style: typography.bodySmall.copyWith(
                                    color: colors.danger,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadSegmentos,
                                child: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TFCard(
                    child: Material(
                      color: Colors.transparent,
                      child: ExpansionTile(
                      tilePadding: EdgeInsets.symmetric(horizontal: spacing.sm),
                      title: Text(
                        'Segmentos Aplicáveis',
                        style: typography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        _selectedSegmentoIds.isEmpty
                            ? 'Todos os segmentos (regra ampla)'
                            : '${_selectedSegmentoIds.length} segmento(s) selecionado(s)',
                        style: typography.bodySmall.copyWith(
                          color: _selectedSegmentoIds.isEmpty
                              ? colors.primary
                              : colors.textSecondary,
                        ),
                      ),
                      children: [
                        CheckboxListTile(
                          title: Text(
                            'Todos os Segmentos',
                            style: typography.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: _selectedSegmentoIds.isEmpty,
                          activeColor: colors.primary,
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                _selectedSegmentoIds.clear();
                              }
                            });
                          },
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        const Divider(height: 1),
                        ..._segmentos.map((segmento) {
                          final isSelected = _selectedSegmentoIds.contains(segmento.id);
                          return CheckboxListTile(
                            title: Text(
                              segmento.segmento,
                              style: typography.bodyMedium,
                            ),
                            value: isSelected,
                            activeColor: colors.primary,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedSegmentoIds.add(segmento.id);
                                } else {
                                  _selectedSegmentoIds.remove(segmento.id);
                                }
                              });
                            },
                            controlAffinity: ListTileControlAffinity.leading,
                          );
                        }),
                      ],
                    ),
                  ),
                ),
            SizedBox(height: spacing.md),
            TFTextField(
              controller: _descricaoController,
              label: 'Descrição',
              hint: 'Descrição opcional da regra',
              maxLines: 3,
            ),
            SizedBox(height: spacing.md),
            TFSwitch(
              value: _ativo,
              label: 'Regra Ativa',
              description: 'Se desativada, a regra não será aplicada no cálculo de prazos',
              onChanged: (value) {
                setState(() {
                  _ativo = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
