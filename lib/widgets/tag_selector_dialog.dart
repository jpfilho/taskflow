import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/sap_selector_dialog_shell.dart';

class TagSelectorDialog extends StatefulWidget {
  final List<Map<String, dynamic>> notasDisponiveis;
  final List<Map<String, dynamic>> ordensDisponiveis;
  final String? refTypeAtual;
  final String? refIdAtual;
  
  const TagSelectorDialog({
    super.key,
    required this.notasDisponiveis,
    required this.ordensDisponiveis,
    this.refTypeAtual,
    this.refIdAtual,
  });
  
  @override
  State<TagSelectorDialog> createState() => _TagSelectorDialogState();
}

class _TagSelectorDialogState extends State<TagSelectorDialog> {
  String? _selectedType;
  String? _selectedId;
  String? _selectedLabel;
  bool? _selectedExecutado;
  
  @override
  void initState() {
    super.initState();
    _selectedType = widget.refTypeAtual ?? 'GERAL';
    _selectedId = widget.refIdAtual;
    
    if (_selectedType == 'NOTA' && _selectedId != null) {
      final nota = widget.notasDisponiveis.firstWhere(
        (n) => n['id'] == _selectedId,
        orElse: () => {},
      );
      if (nota.isNotEmpty) {
        _selectedLabel = nota['label'];
      }
    } else if (_selectedType == 'ORDEM' && _selectedId != null) {
      final ordem = widget.ordensDisponiveis.firstWhere(
        (o) => o['id'] == _selectedId,
        orElse: () => {},
      );
      if (ordem.isNotEmpty) {
        _selectedLabel = ordem['label'];
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final colors = EntitySelectorDialogShell.resolveColors(context);

    return EntitySelectorDialogShell(
      title: 'Vincular mensagem a',
      icon: Icons.label_outline,
      maxWidth: EntitySelectorDialogShell.preferredWidth(context, compact: true),
      maxHeight: EntitySelectorDialogShell.preferredHeight(context, compact: true),
      useExpandedBody: false,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTypeSelector(colors),
            if (_selectedType != 'GERAL') ...[
              const SizedBox(height: 20),
              _buildExecutadoSelector(colors),
              const SizedBox(height: 20),
              if (_selectedType == 'NOTA') _buildNotaTable(colors),
              if (_selectedType == 'ORDEM') _buildOrdemTable(colors),
            ],
          ],
        ),
      ),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.surfaceSecondary,
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.borderStrong, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              textStyle: (Theme.of(context).textTheme.labelLarge ??
                      const TextStyle())
                  .copyWith(fontWeight: FontWeight.w600),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, {
                'ref_type': _selectedType ?? 'GERAL',
                'ref_id': _selectedType == 'GERAL' ? null : _selectedId,
                'ref_label': _selectedType == 'GERAL' ? null : _selectedLabel,
                'ref_executado':
                    _selectedType == 'GERAL' ? null : _selectedExecutado,
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildTypeSelector(TFSemanticColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tipo:',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildTypeChip(
                'GERAL',
                Icons.chat_bubble_outline,
                colors.textSecondary,
                colors,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTypeChip(
                'NOTA',
                Icons.push_pin,
                colors.info,
                colors,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTypeChip(
                'ORDEM',
                Icons.receipt,
                colors.success,
                colors,
              ),
            ),
          ],
        ),
      ],
    );
  }
  
  Widget _buildTypeChip(
    String type,
    IconData icon,
    Color color,
    TFSemanticColors colors,
  ) {
    final isSelected = _selectedType == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedType = type;
          _selectedId = null;
          _selectedLabel = null;
          if (type == 'GERAL') {
            _selectedExecutado = null;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: isDark ? 0.22 : 0.14)
              : colors.surfaceSecondary,
          border: Border.all(
            color: isSelected ? color : colors.borderDefault,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? color : colors.textSecondary,
              size: 26,
            ),
            const SizedBox(height: 6),
            Text(
              type,
              style: TextStyle(
                color: isSelected ? color : colors.textPrimary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExecutadoSelector(TFSemanticColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Status: Executado?',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _buildRadioOption('Sim', true, colors.success, colors),
            _buildRadioOption('Não', false, colors.danger, colors),
            _buildRadioOption('Não aplicável', null, colors.textSecondary, colors),
          ],
        ),
      ],
    );
  }

  Widget _buildRadioOption(
    String label,
    bool? value,
    Color activeColor,
    TFSemanticColors colors,
  ) {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedExecutado = value;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Radio<bool?>(
            value: value,
            groupValue: _selectedExecutado,
            activeColor: activeColor,
            onChanged: (val) {
              setState(() {
                _selectedExecutado = val;
              });
            },
          ),
          Text(
            label,
            style: TextStyle(fontSize: 14, color: colors.textPrimary),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
  
  Widget _buildNotaTable(TFSemanticColors colors) {
    if (widget.notasDisponiveis.isEmpty) {
      return _buildEmptyState('Nenhuma nota vinculada a esta tarefa', colors);
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Selecionar Nota:',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildResponsiveTable(
          items: widget.notasDisponiveis,
          columns: const ['Sala', 'Nota', 'Descrição', 'Selecionar'],
          color: colors.info,
          colors: colors,
        ),
      ],
    );
  }
  
  Widget _buildOrdemTable(TFSemanticColors colors) {
    if (widget.ordensDisponiveis.isEmpty) {
      return _buildEmptyState('Nenhuma ordem vinculada a esta tarefa', colors);
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Selecionar Ordem:',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildResponsiveTable(
          items: widget.ordensDisponiveis,
          columns: const ['Sala', 'Ordem', 'Descrição', 'Selecionar'],
          color: colors.success,
          colors: colors,
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message, TFSemanticColors colors) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          message,
          style: TextStyle(
            color: colors.textMuted,
            fontStyle: FontStyle.italic,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildResponsiveTable({
    required List<Map<String, dynamic>> items,
    required List<String> columns,
    required Color color,
    required TFSemanticColors colors,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.borderDefault),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: EntitySelectorDialogShell.wrapSelectorTable(
            context,
            child: DataTable(
              border: EntitySelectorDialogShell.tableBorder(context),
              dataRowMaxHeight: 60,
              dataRowMinHeight: 48,
              columns: columns
                  .map(
                    (col) => DataColumn(
                      label: Text(
                        col,
                        style: EntitySelectorDialogShell.tableHeaderTextStyle(context),
                      ),
                    ),
                  )
                  .toList(),
            rows: items.map((item) {
              final isSelected = _selectedId == item['id'];
              
              return DataRow(
                color: WidgetStateProperty.resolveWith(
                  (states) => isSelected
                      ? color.withValues(alpha: isDark ? 0.22 : 0.14)
                      : Colors.transparent,
                ),
                cells: [
                  DataCell(
                    Text(
                      item['sala']?.toString() ?? '-',
                      style: TextStyle(color: colors.textPrimary),
                    ),
                  ),
                  DataCell(
                    Text(
                      item['label'] ?? '-',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  DataCell(
                    Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: Text(
                        item['descricao']?.toString() ?? '-',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    ),
                  ),
                  DataCell(
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelected ? color : colors.surface,
                        foregroundColor:
                            isSelected ? Colors.white : colors.textPrimary,
                        side: BorderSide(
                          color: isSelected ? color : colors.borderStrong,
                        ),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedId = item['id'];
                          _selectedLabel = item['label'];
                        });
                      },
                      child: Text(isSelected ? 'Selecionado' : 'Selecionar'),
                    ),
                  ),
                ],
              );
            }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
