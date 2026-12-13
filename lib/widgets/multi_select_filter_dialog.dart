import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';

class MultiSelectFilterDialog extends StatefulWidget {
  final String title;
  final List<String> options;
  final Set<String> selectedValues;
  final Function(Set<String>) onSelectionChanged;
  final String? searchHint;
  final bool responsiveActions;

  const MultiSelectFilterDialog({
    super.key,
    required this.title,
    required this.options,
    required this.selectedValues,
    required this.onSelectionChanged,
    this.searchHint,
    this.responsiveActions = false,
  });

  @override
  State<MultiSelectFilterDialog> createState() =>
      _MultiSelectFilterDialogState();
}

class _MultiSelectFilterDialogState extends State<MultiSelectFilterDialog> {
  late Set<String> _selectedValues;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _selectedValues = Set<String>.from(widget.selectedValues);
    _searchController.text = _searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<String> get _filteredOptions {
    if (_searchQuery.isEmpty) {
      return widget.options;
    }
    final query = _searchQuery.toLowerCase();
    return widget.options
        .where((option) => option.toLowerCase().contains(query))
        .toList();
  }

  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(context);
    final media = MediaQuery.of(context).size;
    final dialogWidth = media.width > 560 ? 560.0 : media.width * 0.94;
    final dialogHeight = media.height * 0.86;

    final allFilteredSelected =
        _filteredOptions.isNotEmpty &&
        _filteredOptions.every((o) => _selectedValues.contains(o));

    final cancelButton = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: colors.textSecondary,
      ),
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Cancelar'),
    );
    final applyButton = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.primaryForeground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
      ),
      onPressed: () {
        widget.onSelectionChanged(_selectedValues);
        Navigator.of(context).pop(_selectedValues);
      },
      child: const Text('Aplicar'),
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderDefault),
      ),
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints.tightFor(
          width: dialogWidth,
          height: dialogHeight,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    icon: Icon(Icons.close, color: colors.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.borderSubtle),

            // Search
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: colors.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  hintText: widget.searchHint ?? 'Pesquisar empregado...',
                  hintStyle: TextStyle(color: colors.textMuted),
                  prefixIcon: Icon(Icons.search, color: colors.textSecondary),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Limpar',
                          icon: Icon(Icons.clear, color: colors.textSecondary),
                          onPressed: () {
                            setState(() {
                              _searchQuery = '';
                              _searchController.clear();
                            });
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: colors.surfaceSecondary,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderDefault),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderDefault),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
                  ),
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),

            // Selected count + Select All / Deselect All
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '${_selectedValues.length} selecionado(s)',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.primary,
                          disabledForegroundColor: colors.textDisabled,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.done_all, size: 18),
                        onPressed:
                            _filteredOptions.isEmpty || allFilteredSelected
                            ? null
                            : () {
                                setState(() {
                                  _selectedValues.addAll(_filteredOptions);
                                });
                              },
                        label: const Text('Selecionar Todos'),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.danger,
                          disabledForegroundColor: colors.textDisabled,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.remove_done, size: 18),
                        onPressed: _selectedValues.isEmpty
                            ? null
                            : () {
                                setState(() {
                                  if (_searchQuery.isEmpty) {
                                    _selectedValues.clear();
                                  } else {
                                    final removedAny = _filteredOptions.any(
                                      _selectedValues.contains,
                                    );
                                    if (removedAny) {
                                      _filteredOptions.forEach(
                                        _selectedValues.remove,
                                      );
                                    } else {
                                      _selectedValues.clear();
                                    }
                                  }
                                });
                              },
                        label: const Text('Desmarcar Todos'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.borderSubtle),

            // Options list
            Expanded(
              child: _filteredOptions.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum empregado encontrado',
                        style: TextStyle(color: colors.textMuted),
                      ),
                    )
                  : Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                        itemCount: _filteredOptions.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: colors.borderSubtle),
                        itemBuilder: (context, index) {
                          final option = _filteredOptions[index];
                          final isSelected = _selectedValues.contains(option);
                          return CheckboxListTile(
                            dense: false,
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                            activeColor: colors.primary,
                            checkColor: colors.primaryForeground,
                            side: BorderSide(
                              color: colors.borderStrong,
                              width: 1.5,
                            ),
                            hoverColor: colors.hover,
                            value: isSelected,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedValues.add(option);
                                } else {
                                  _selectedValues.remove(option);
                                }
                              });
                            },
                            title: Text(
                              option,
                              style: TextStyle(
                                fontSize: 14,
                                color: colors.textPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),

            Divider(height: 1, color: colors.borderSubtle),

            // Footer actions
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: widget.responsiveActions
                    ? OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: 12,
                        overflowSpacing: 8,
                        children: [
                          cancelButton,
                          applyButton,
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          cancelButton,
                          const SizedBox(width: 12),
                          applyButton,
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
