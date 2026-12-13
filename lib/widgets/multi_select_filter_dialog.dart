import 'dart:math' as math;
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

  bool _isClaroTheme(BuildContext context, TFSemanticColors colors) {
    if (Theme.of(context).brightness != Brightness.light) {
      return false;
    }
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  TextStyle _headerTitleStyle(
    TFSemanticColors colors, {
    required bool compact,
    required bool tight,
    required double textScale,
  }) {
    final fontSize = tight && textScale >= 1.8
        ? 12.5
        : tight
        ? 15.0
        : 18.0;
    return TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
      height: tight
          ? 1.12
          : compact
          ? 1.15
          : null,
    );
  }

  double _measureTitleHeight(
    BuildContext context,
    double maxWidth,
    TextStyle style,
  ) {
    if (!maxWidth.isFinite || maxWidth <= 0) {
      return 0;
    }
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: widget.title, style: effectiveStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: maxWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  Widget _buildHeader(
    TFSemanticColors colors, {
    required bool compact,
    bool tight = false,
    double textScale = 1.0,
  }) {
    final titleStyle = _headerTitleStyle(
      colors,
      compact: compact,
      tight: tight,
      textScale: textScale,
    );

    return Padding(
      padding: tight
          ? const EdgeInsets.fromLTRB(10, 4, 2, 4)
          : compact
          ? const EdgeInsets.fromLTRB(12, 4, 4, 4)
          : const EdgeInsets.fromLTRB(16, 14, 8, 10),
      child: Row(
        crossAxisAlignment: compact
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              widget.title,
              style: titleStyle,
              softWrap: compact ? true : null,
              overflow: compact ? null : TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'Fechar',
            iconSize: tight ? 20 : null,
            icon: Icon(
              Icons.close,
              size: tight ? 20 : null,
              color: colors.textSecondary,
            ),
            style: tight
                ? IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    padding: const EdgeInsets.all(4),
                  )
                : compact
                ? IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(40, 40),
                    padding: const EdgeInsets.all(8),
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(
    TFSemanticColors colors, {
    required bool compact,
    bool tight = false,
  }) {
    return Padding(
      padding: tight
          ? const EdgeInsets.fromLTRB(10, 4, 10, 4)
          : compact
          ? const EdgeInsets.fromLTRB(12, 6, 12, 6)
          : const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        controller: _searchController,
        autofocus: true,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 14,
          height: tight
              ? 1.15
              : compact
              ? 1.2
              : null,
        ),
        decoration: InputDecoration(
          hintText: widget.searchHint ?? 'Pesquisar empregado...',
          hintStyle: TextStyle(color: colors.textMuted),
          prefixIcon: Icon(Icons.search, color: colors.textSecondary),
          prefixIconConstraints: tight
              ? const BoxConstraints(minWidth: 36, minHeight: 36)
              : compact
              ? const BoxConstraints(minWidth: 38, minHeight: 38)
              : null,
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: 'Limpar',
                  icon: Icon(Icons.clear, color: colors.textSecondary),
                  style: compact
                      ? IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(36, 36),
                          padding: const EdgeInsets.all(6),
                        )
                      : null,
                  onPressed: () {
                    setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                    });
                  },
                )
              : null,
          suffixIconConstraints: tight
              ? const BoxConstraints(minWidth: 36, minHeight: 36)
              : compact
              ? const BoxConstraints(minWidth: 38, minHeight: 38)
              : null,
          isDense: true,
          contentPadding: tight
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
              : compact
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
              : null,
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
    );
  }

  Widget _buildBulkActions(
    TFSemanticColors colors,
    List<String> filteredOptions,
    bool allFilteredSelected, {
    required bool compact,
  }) {
    final selectAllStyle = TextButton.styleFrom(
      foregroundColor: colors.primary,
      disabledForegroundColor: colors.textDisabled,
      visualDensity: VisualDensity.compact,
      tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );

    final deselectAllStyle = TextButton.styleFrom(
      foregroundColor: colors.danger,
      disabledForegroundColor: colors.textDisabled,
      visualDensity: VisualDensity.compact,
      tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );

    return Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
            overflow: compact ? null : TextOverflow.ellipsis,
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              TextButton.icon(
                style: selectAllStyle,
                icon: const Icon(Icons.done_all, size: 18),
                onPressed: filteredOptions.isEmpty || allFilteredSelected
                    ? null
                    : () {
                        setState(() {
                          _selectedValues.addAll(filteredOptions);
                        });
                      },
                label: const Text('Selecionar Todos'),
              ),
              TextButton.icon(
                style: deselectAllStyle,
                icon: const Icon(Icons.remove_done, size: 18),
                onPressed: _selectedValues.isEmpty
                    ? null
                    : () {
                        setState(() {
                          if (_searchQuery.isEmpty) {
                            _selectedValues.clear();
                          } else {
                            final removedAny = filteredOptions.any(
                              _selectedValues.contains,
                            );
                            if (removedAny) {
                              filteredOptions.forEach(_selectedValues.remove);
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
    );
  }

  Widget _buildOptionTile(
    TFSemanticColors colors,
    String option, {
    required bool compact,
    bool tight = false,
  }) {
    final isSelected = _selectedValues.contains(option);
    return CheckboxListTile(
      dense: false,
      visualDensity: tight ? VisualDensity.compact : null,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.symmetric(horizontal: tight ? 4 : 8),
      activeColor: colors.primary,
      checkColor: colors.primaryForeground,
      side: BorderSide(color: colors.borderStrong, width: 1.5),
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
          height: tight
              ? 1.2
              : compact
              ? 1.25
              : null,
        ),
      ),
    );
  }

  Widget _buildFooter(
    TFSemanticColors colors, {
    required bool compact,
    bool tight = false,
  }) {
    final cancelButton = TextButton(
      style: TextButton.styleFrom(
        foregroundColor: colors.textSecondary,
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        minimumSize: tight
            ? const Size(48, 36)
            : compact
            ? const Size(48, 40)
            : null,
        padding: tight
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
            : compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
            : null,
      ),
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Cancelar'),
    );
    final applyButton = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.primaryForeground,
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
        minimumSize: tight
            ? const Size(48, 36)
            : compact
            ? const Size(48, 40)
            : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: tight
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
            : compact
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      onPressed: () {
        widget.onSelectionChanged(_selectedValues);
        Navigator.of(context).pop(_selectedValues);
      },
      child: const Text('Aplicar'),
    );

    final useOverflowBar = compact || widget.responsiveActions;

    return SafeArea(
      top: false,
      child: Padding(
        padding: tight
            ? const EdgeInsets.fromLTRB(12, 4, 12, 4)
            : compact
            ? const EdgeInsets.fromLTRB(12, 6, 12, 6)
            : const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: useOverflowBar
            ? OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 12,
                overflowSpacing: tight
                    ? 4
                    : compact
                    ? 6
                    : 8,
                children: [cancelButton, applyButton],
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
    );
  }

  Widget _buildCompactClaroBody(
    BuildContext context,
    TFSemanticColors colors,
    List<String> filteredOptions,
    bool allFilteredSelected,
    BoxConstraints constraints, {
    required bool tight,
    required double textScale,
  }) {
    final headerHorizontalChrome = tight ? 44.0 : 56.0;
    final titleStyle = _headerTitleStyle(
      colors,
      compact: true,
      tight: tight,
      textScale: textScale,
    );
    final measuredHeaderHeight =
        _measureTitleHeight(
          context,
          math.max(0.0, constraints.maxWidth - headerHorizontalChrome),
          titleStyle,
        ) +
        8.0;
    final pinFooter = constraints.maxHeight >= 220;
    final pinTopChrome =
        constraints.maxHeight >= 280 &&
        measuredHeaderHeight <= constraints.maxHeight * 0.36;

    final emptyStateContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Center(
        child: Text(
          'Nenhum empregado encontrado',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.textMuted, height: 1.25),
        ),
      ),
    );

    final slivers = <Widget>[
      if (!pinTopChrome) ...[
        SliverToBoxAdapter(
          child: _buildHeader(
            colors,
            compact: true,
            tight: tight,
            textScale: textScale,
          ),
        ),
        SliverToBoxAdapter(child: Divider(height: 1, color: colors.borderSubtle)),
        SliverToBoxAdapter(
          child: _buildSearchField(colors, compact: true, tight: tight),
        ),
        SliverToBoxAdapter(child: Divider(height: 1, color: colors.borderSubtle)),
      ],
      if (filteredOptions.isEmpty) ...[
        SliverToBoxAdapter(child: emptyStateContent),
        SliverToBoxAdapter(child: Divider(height: 1, color: colors.borderSubtle)),
        SliverToBoxAdapter(
          child: _buildBulkActions(
            colors,
            filteredOptions,
            allFilteredSelected,
            compact: true,
          ),
        ),
      ] else ...[
        SliverToBoxAdapter(
          child: _buildBulkActions(
            colors,
            filteredOptions,
            allFilteredSelected,
            compact: true,
          ),
        ),
        SliverToBoxAdapter(child: Divider(height: 1, color: colors.borderSubtle)),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            tight ? 4 : 8,
            4,
            tight ? 4 : 8,
            4,
          ),
          sliver: SliverList.separated(
            itemCount: filteredOptions.length,
            separatorBuilder: (context, index) =>
                Divider(height: 1, color: colors.borderSubtle),
            itemBuilder: (context, index) => _buildOptionTile(
              colors,
              filteredOptions[index],
              compact: true,
              tight: tight,
            ),
          ),
        ),
      ],
      if (!pinFooter) ...[
        SliverToBoxAdapter(child: Divider(height: 1, color: colors.borderSubtle)),
        SliverToBoxAdapter(
          child: _buildFooter(colors, compact: true, tight: tight),
        ),
      ],
    ];

    final scrollArea = Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: CustomScrollView(
        controller: _scrollController,
        slivers: slivers,
      ),
    );

    if (!pinFooter) {
      return scrollArea;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pinTopChrome) ...[
          _buildHeader(
            colors,
            compact: true,
            tight: tight,
            textScale: textScale,
          ),
          Divider(height: 1, color: colors.borderSubtle),
          _buildSearchField(colors, compact: true, tight: tight),
          Divider(height: 1, color: colors.borderSubtle),
        ],
        Expanded(child: scrollArea),
        Divider(height: 1, color: colors.borderSubtle),
        _buildFooter(colors, compact: true, tight: tight),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _resolveColors(context);
    final mediaQuery = MediaQuery.of(context);
    final media = mediaQuery.size;
    final viewInsets = mediaQuery.viewInsets;
    final isClaro = _isClaroTheme(context, colors);
    final usableWidth = math.max(0.0, media.width - viewInsets.horizontal);
    final usableHeight = math.max(0.0, media.height - viewInsets.vertical);
    final textScale = mediaQuery.textScaler.scale(14.0) / 14.0;
    final useCompactClaroLayout =
        isClaro && (usableWidth < 600 || usableHeight < 600 || textScale > 1.15);
    final useTightClaroLayout =
        useCompactClaroLayout && (usableWidth < 360 || usableHeight < 420);

    final insetPadding = useTightClaroLayout
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
        : useCompactClaroLayout
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 24);
    final availableWidth = math.max(0.0, usableWidth - insetPadding.horizontal);
    final availableHeight = math.max(0.0, usableHeight - insetPadding.vertical);

    final dialogWidth = useTightClaroLayout
        ? math.min(560.0, availableWidth)
        : useCompactClaroLayout
        ? math.min(560.0, math.min(media.width * 0.94, availableWidth))
        : (media.width > 560 ? 560.0 : media.width * 0.94);
    final dialogHeight = useCompactClaroLayout
        ? math.min(media.height * 0.86, availableHeight)
        : media.height * 0.86;

    final filteredOptions = _filteredOptions;
    final allFilteredSelected =
        filteredOptions.isNotEmpty &&
        filteredOptions.every((o) => _selectedValues.contains(o));

    return Dialog(
      insetPadding: insetPadding,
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
        child: useCompactClaroLayout
            ? LayoutBuilder(
                builder: (layoutContext, constraints) => _buildCompactClaroBody(
                  layoutContext,
                  colors,
                  filteredOptions,
                  allFilteredSelected,
                  constraints,
                  tight: useTightClaroLayout,
                  textScale: textScale,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  _buildHeader(colors, compact: false),
                  Divider(height: 1, color: colors.borderSubtle),

                  // Search
                  _buildSearchField(colors, compact: false),

                  // Selected count + Select All / Deselect All
                  _buildBulkActions(
                    colors,
                    filteredOptions,
                    allFilteredSelected,
                    compact: false,
                  ),
                  Divider(height: 1, color: colors.borderSubtle),

                  // Options list
                  Expanded(
                    child: filteredOptions.isEmpty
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
                              itemCount: filteredOptions.length,
                              separatorBuilder: (context, index) =>
                                  Divider(height: 1, color: colors.borderSubtle),
                              itemBuilder: (context, index) =>
                                  _buildOptionTile(
                                    colors,
                                    filteredOptions[index],
                                    compact: false,
                                  ),
                            ),
                          ),
                  ),

                  Divider(height: 1, color: colors.borderSubtle),

                  // Footer actions
                  _buildFooter(colors, compact: false),
                ],
              ),
      ),
    );
  }
}
