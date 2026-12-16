import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';
import '../../models/task_table_column.dart';
import '../../services/theme_service.dart';

/// Diálogo modal que permite selecionar quais colunas da tabela de atividades serão exibidas,
/// oferecendo presets inteligentes e persistência completa em SharedPreferences.
class TaskTableColumnPickerDialog extends StatefulWidget {
  final bool isMobile;

  const TaskTableColumnPickerDialog({
    super.key,
    this.isMobile = false,
  });

  /// Exibe o diálogo de seleção de colunas.
  static Future<bool?> show(BuildContext context, {bool isMobile = false}) {
    return showDialog<bool>(
      context: context,
      builder: (context) => TaskTableColumnPickerDialog(isMobile: isMobile),
    );
  }

  @override
  State<TaskTableColumnPickerDialog> createState() =>
      _TaskTableColumnPickerDialogState();
}

class _TaskTableColumnPickerDialogState
    extends State<TaskTableColumnPickerDialog> {
  final TaskTableColumnService _service = TaskTableColumnService.instance;
  late Set<TaskTableColumn> _selectedColumns;
  late String _activePresetId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedColumns = Set<TaskTableColumn>.from(_service.visibleColumns);
    _activePresetId = _service.activePresetId;
  }

  void _applyPreset(TaskTablePreset preset) {
    setState(() {
      _selectedColumns = Set<TaskTableColumn>.from(preset.columns);
      // Garantir sempre as obrigatórias
      _selectedColumns.add(TaskTableColumn.status);
      _selectedColumns.add(TaskTableColumn.tarefa);
      _activePresetId = preset.id;
    });
  }

  void _toggleColumn(TaskTableColumn column, bool? value) {
    if (column.isRequired) return; // Não pode ser desmarcada

    setState(() {
      if (value == true) {
        _selectedColumns.add(column);
      } else {
        _selectedColumns.remove(column);
      }
      _activePresetId = 'custom';
    });
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        theme.brightness == Brightness.light &&
        colors.primary != ThemeService.axiaBlue &&
        colors.background != ThemeService.axiaOffWhite;
  }

  Future<void> _showSavePresetDialog() async {
    if (_isSaving) return;
    final controller = TextEditingController();
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);

    try {
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) {
          if (!isClaro) {
            return AlertDialog(
              scrollable: true,
              title: const Row(
                children: [
                  Icon(Icons.bookmark_add_outlined, size: 22, color: Colors.blue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Salvar Preset',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dê um nome para salvar a seleção atual de colunas nas suas preferências:',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Ex: Visão Semanal, Modo Resumido...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isNotEmpty) Navigator.of(ctx).pop(text);
                },
                child: const Text('Salvar'),
              ),
            ],
          );
        }

        final dialogColors = ctx.tfColors;
        final mqSize = MediaQuery.sizeOf(ctx);
        final viewInsets = MediaQuery.viewInsetsOf(ctx);
        final availableHeight = mqSize.height - viewInsets.bottom;
        final isNarrow = mqSize.width < 420;
        final isCompactHeight = availableHeight < 520;

        void submitPreset() {
          final text = controller.text.trim();
          if (text.isNotEmpty) Navigator.of(ctx).pop(text);
        }

        return AlertDialog(
          scrollable: true,
          backgroundColor: dialogColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: dialogColors.borderDefault),
          ),
          insetPadding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 16 : 32,
            vertical: isCompactHeight ? 12 : 24,
          ),
          titlePadding: EdgeInsets.fromLTRB(
            isNarrow ? 16 : 24,
            isCompactHeight ? 14 : 20,
            isNarrow ? 16 : 24,
            8,
          ),
          contentPadding: EdgeInsets.fromLTRB(
            isNarrow ? 16 : 24,
            8,
            isNarrow ? 16 : 24,
            isCompactHeight ? 12 : 16,
          ),
          actionsPadding: EdgeInsets.fromLTRB(
            isNarrow ? 16 : 24,
            0,
            isNarrow ? 16 : 24,
            isCompactHeight ? 12 : 16,
          ),
          actionsOverflowButtonSpacing: 8,
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.bookmark_add_outlined,
                  size: 22,
                  color: dialogColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Salvar Preset',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: dialogColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isNarrow
                  ? (mqSize.width - 64).clamp(200.0, 400.0)
                  : 400,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dê um nome para salvar a seleção atual de colunas nas suas preferências:',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: dialogColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => submitPreset(),
                  style: TextStyle(
                    fontSize: 14,
                    color: dialogColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Ex: Visão Semanal, Modo Resumido...',
                    hintStyle: const TextStyle(color: Color(0xFF64748B)),
                    filled: true,
                    fillColor: dialogColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: dialogColors.borderDefault),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: dialogColors.borderDefault),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: dialogColors.borderFocus,
                        width: 2,
                      ),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              style: TextButton.styleFrom(
                foregroundColor: dialogColors.textPrimary,
                side: BorderSide(color: dialogColors.borderDefault),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: submitPreset,
              style: ElevatedButton.styleFrom(
                backgroundColor: dialogColors.primary,
                foregroundColor: dialogColors.primaryForeground,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

      if (name != null && name.isNotEmpty && mounted) {
        setState(() => _isSaving = true);
        try {
          await _service.saveCustomPreset(name, _selectedColumns);
          if (!mounted) return;
          setState(() {
            _activePresetId = _service.activePresetId;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Preset "$name" salvo com sucesso nas preferências!'),
              backgroundColor: colors.success,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        } catch (e) {
          debugPrint('[TaskTableColumnPickerDialog] Erro ao salvar preset: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Não foi possível salvar o preset.'),
                backgroundColor: colors.danger,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        } finally {
          if (mounted) setState(() => _isSaving = false);
        }
      }
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    }
  }

  Future<void> _deletePreset(TaskTablePreset preset) async {
    if (_isSaving) return;
    final colors = context.tfColors;
    setState(() => _isSaving = true);
    try {
      await _service.deleteCustomPreset(preset.id);
      if (!mounted) return;
      setState(() {
        _activePresetId = _service.activePresetId;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Preset "${preset.name}" excluído das preferências.'),
          backgroundColor: colors.textSecondary,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('[TaskTableColumnPickerDialog] Erro ao excluir preset: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível excluir o preset.'),
            backgroundColor: colors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleApplyColumns() async {
    if (_isSaving) return;
    final colors = context.tfColors;
    setState(() => _isSaving = true);
    try {
      await _service.saveColumns(_selectedColumns, presetId: _activePresetId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('[TaskTableColumnPickerDialog] Erro ao aplicar colunas: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível salvar as colunas.'),
            backgroundColor: colors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final totalWidthFull = _service.calculateTotalWidth(widget.isMobile, TaskTableColumnService.presetAll.columns);
    final currentWidth = _service.calculateTotalWidth(widget.isMobile, _selectedColumns);
    final savedGanttPixels = (totalWidthFull - currentWidth).clamp(0.0, 9999.0);
    final allPresets = _service.allPresets;

    if (_isClaroTheme(context)) {
      return _buildClaroDialog(
        context: context,
        colors: colors,
        currentWidth: currentWidth,
        savedGanttPixels: savedGanttPixels,
        allPresets: allPresets,
      );
    }

    return TFModalDialog(
      title: 'Colunas da Tabela & Presets',
      subtitle: 'Configurações de colunas salvas nas preferências para otimizar o Gantt',
      icon: Icons.tune_rounded,
      size: TFDialogSize.medium,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Métricas de Espaço Ganho para o Gantt ──
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: savedGanttPixels > 0
                    ? Colors.green.withValues(alpha: 0.08)
                    : colors.surfaceSecondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: savedGanttPixels > 0
                      ? Colors.green.withValues(alpha: 0.3)
                      : colors.borderSubtle,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    savedGanttPixels > 0 ? Icons.tune_rounded : Icons.analytics_outlined,
                    color: savedGanttPixels > 0 ? Colors.green[700] : colors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_selectedColumns.length} de ${TaskTableColumn.values.length} colunas ativas • Largura: ${currentWidth.toInt()}px',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          savedGanttPixels > 0
                              ? '🎯 +${savedGanttPixels.toInt()}px liberados diretamente para o gráfico Gantt!'
                              : 'Visualização completa de todas as 15 colunas.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: savedGanttPixels > 0 ? FontWeight.w600 : FontWeight.normal,
                            color: savedGanttPixels > 0 ? Colors.green[700] : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Cabeçalho de Presets com Ação de Salvar ──
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'PRESETS SALVOS EM PREFERENCES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: colors.textSecondary,
                  ),
                ),
                InkWell(
                  onTap: _showSavePresetDialog,
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 14, color: colors.primary),
                        const SizedBox(width: 2),
                        Text(
                          'Salvar Seleção',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Chips de Presets (Sistema + Usuário) ──
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: allPresets.map((preset) {
                final isMatch = _activePresetId == preset.id ||
                    _isEqualColumns(_selectedColumns, preset.columns);

                return _buildPresetChip(
                  preset: preset,
                  isActive: isMatch,
                  onTap: () => _applyPreset(preset),
                  onDelete: preset.isCustom ? () => _deletePreset(preset) : null,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),

            // ── Lista de Colunas (Checkboxes) ──
            Text(
              'COLUNAS INDIVIDUAIS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: widget.isMobile ? 1 : 2,
                mainAxisExtent: 44,
                crossAxisSpacing: 8,
                mainAxisSpacing: 4,
              ),
              itemCount: TaskTableColumn.values.length,
              itemBuilder: (context, index) {
                final column = TaskTableColumn.values[index];
                final isChecked = _selectedColumns.contains(column);

                return InkWell(
                  onTap: column.isRequired
                      ? null
                      : () => _toggleColumn(column, !isChecked),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: isChecked
                          ? colors.primary.withValues(alpha: 0.04)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isChecked
                            ? colors.primary.withValues(alpha: 0.2)
                            : colors.borderSubtle.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: isChecked,
                          onChanged: column.isRequired
                              ? null
                              : (val) => _toggleColumn(column, val),
                          activeColor: colors.primary,
                        ),
                        Icon(
                          column.icon,
                          size: 16,
                          color: isChecked ? colors.primary : colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            column.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isChecked ? FontWeight.w600 : FontWeight.normal,
                              color: isChecked ? colors.textPrimary : colors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (column.isRequired)
                          Tooltip(
                            message: 'Coluna obrigatória para subtarefas',
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.lock_outline, size: 14, color: Colors.grey[400]),
                            ),
                          )
                        else
                          Text(
                            '${column.width(widget.isMobile).toInt()}px',
                            style: TextStyle(fontSize: 10, color: colors.textSecondary),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      primaryAction: TFButton(
        label: 'Aplicar',
        variant: TFButtonVariant.primary,
        leadingIcon: Icons.check,
        loading: _isSaving,
        onPressed: _isSaving ? null : () => _handleApplyColumns(),
      ),
      secondaryAction: TFButton(
        label: 'Cancelar',
        variant: TFButtonVariant.ghost,
        onPressed: () => Navigator.of(context).pop(false),
      ),
    );
  }

  Widget _buildPresetChip({
    required TaskTablePreset preset,
    required bool isActive,
    required VoidCallback onTap,
    VoidCallback? onDelete,
  }) {
    final colors = context.tfColors;

    return Tooltip(
      message: preset.description,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.only(
            left: 12,
            right: onDelete != null ? 6 : 12,
            top: 5,
            bottom: 5,
          ),
          decoration: BoxDecoration(
            color: isActive ? colors.primary : colors.surfaceSecondary,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive ? colors.primary : colors.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                preset.name,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  color: isActive ? Colors.white : colors.textPrimary,
                ),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  onTap: onDelete,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: isActive ? Colors.white70 : colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClaroDialog({
    required BuildContext context,
    required TFSemanticColors colors,
    required double currentWidth,
    required double savedGanttPixels,
    required List<TaskTablePreset> allPresets,
  }) {
    const subtitleText =
        'Configurações de colunas salvas nas preferências para otimizar o Gantt';
    final mediaQuery = MediaQuery.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0);
    final availableHeight =
        mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final moveSubtitleToBody =
        availableHeight < 560 || (availableHeight < 700 && textScale >= 1.35);

    return TFModalDialog(
      title: 'Colunas da Tabela & Presets',
      subtitle: moveSubtitleToBody ? null : subtitleText,
      icon: Icons.tune_rounded,
      size: TFDialogSize.medium,
      content: LayoutBuilder(
        builder: (context, constraints) {
          final localWidth = constraints.maxWidth;
          final useSingleColumn = widget.isMobile ||
              localWidth < 460 ||
              (textScale >= 1.3 && localWidth < 540);
          final tileWidth = useSingleColumn ? localWidth : (localWidth - 8) / 2;
          final stackColumnMeta = tileWidth < 360 && textScale >= 1.35;
          final hasSavings = savedGanttPixels > 0;
          const successTextColor = Color(0xFF166534);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (moveSubtitleToBody) ...[
                Text(
                  subtitleText,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── Resumo da Seleção e Espaço Ganho para o Gantt (Tema Claro) ──
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: hasSavings
                      ? const Color(0xFFF0FDF4)
                      : colors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: hasSavings
                        ? const Color(0xFF86EFAC)
                        : colors.borderDefault,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        hasSavings
                            ? Icons.tune_rounded
                            : Icons.analytics_outlined,
                        color: hasSavings ? successTextColor : colors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_selectedColumns.length} de ${TaskTableColumn.values.length} colunas ativas • Largura: ${currentWidth.toInt()}px',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hasSavings
                                ? '🎯 +${savedGanttPixels.toInt()}px liberados diretamente para o gráfico Gantt!'
                                : 'Visualização completa de todas as ${TaskTableColumn.values.length} colunas.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              fontWeight: hasSavings
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: hasSavings
                                  ? successTextColor
                                  : colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Cabeçalho de Presets com Ação de Salvar ──
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text(
                      'PRESETS SALVOS EM PREFERENCES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: colors.textSecondary,
                      ),
                    ),
                    Material(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: _showSavePresetDialog,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add,
                                size: 16,
                                color: colors.primaryHover,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Salvar Seleção',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: colors.primaryHover,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // ── Chips de Presets (Sistema + Usuário) ──
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allPresets.map((preset) {
                  final isMatch = _activePresetId == preset.id ||
                      _isEqualColumns(_selectedColumns, preset.columns);

                  return _buildClaroPresetChip(
                    preset: preset,
                    isActive: isMatch,
                    colors: colors,
                    onTap: () => _applyPreset(preset),
                    onDelete:
                        preset.isCustom ? () => _deletePreset(preset) : null,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Divider(color: colors.borderSubtle),
              const SizedBox(height: 12),

              // ── Lista de Colunas (Checkboxes) ──
              Text(
                'COLUNAS INDIVIDUAIS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              _buildClaroColumnsList(
                colors: colors,
                useSingleColumn: useSingleColumn,
                stackColumnMeta: stackColumnMeta,
              ),
            ],
          );
        },
      ),
      primaryAction: Expanded(
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TFButton(
              label: 'Cancelar',
              variant: TFButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TFButton(
              label: 'Aplicar',
              variant: TFButtonVariant.primary,
              leadingIcon: Icons.check,
              loading: _isSaving,
              onPressed: _isSaving ? null : () => _handleApplyColumns(),
            ),
          ],
        ),
      ),
      secondaryAction: null,
    );
  }

  Widget _buildClaroPresetChip({
    required TaskTablePreset preset,
    required bool isActive,
    required TFSemanticColors colors,
    required VoidCallback onTap,
    VoidCallback? onDelete,
  }) {
    return Semantics(
      button: true,
      selected: isActive,
      child: Tooltip(
        message: preset.description,
        child: Material(
          color: isActive ? colors.primary : colors.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: EdgeInsets.only(
                left: 12,
                right: onDelete != null ? 6 : 12,
                top: 6,
                bottom: 6,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isActive ? colors.primaryPressed : colors.borderDefault,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isActive) ...[
                    Icon(
                      Icons.check,
                      size: 14,
                      color: colors.primaryForeground,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      preset.name,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.w600,
                        color: isActive
                            ? colors.primaryForeground
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                  if (onDelete != null) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Excluir preset ${preset.name}',
                      child: Semantics(
                        button: true,
                        label: 'Excluir preset ${preset.name}',
                        child: InkWell(
                          onTap: onDelete,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: isActive
                                  ? colors.primaryForeground
                                  : colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroColumnsList({
    required TFSemanticColors colors,
    required bool useSingleColumn,
    required bool stackColumnMeta,
  }) {
    const columns = TaskTableColumn.values;
    if (useSingleColumn) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < columns.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _buildClaroColumnTile(
              column: columns[i],
              colors: colors,
              stackMeta: stackColumnMeta,
            ),
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < columns.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildClaroColumnTile(
                  column: columns[i],
                  colors: colors,
                  stackMeta: stackColumnMeta,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: i + 1 < columns.length
                    ? _buildClaroColumnTile(
                        column: columns[i + 1],
                        colors: colors,
                        stackMeta: stackColumnMeta,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildClaroColumnTile({
    required TaskTableColumn column,
    required TFSemanticColors colors,
    required bool stackMeta,
  }) {
    final isChecked = _selectedColumns.contains(column);
    final isRequired = column.isRequired;

    final backgroundColor = isRequired
        ? colors.surfaceSecondary
        : (isChecked ? colors.primary.withValues(alpha: 0.06) : colors.surface);
    final borderColor = isRequired
        ? colors.borderDefault
        : (isChecked
            ? colors.primary.withValues(alpha: 0.35)
            : colors.borderDefault);

    final Widget metaBadge = isRequired
        ? Tooltip(
            message: 'Coluna obrigatória para subtarefas',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.borderDefault),
              ),
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 13,
                    color: colors.textPrimary,
                  ),
                  Text(
                    'Obrigatória',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          )
        : Text(
            '${column.width(widget.isMobile).toInt()}px',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          );

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: isRequired ? null : () => _toggleColumn(column, !isChecked),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: stackMeta
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: isChecked,
                onChanged: isRequired
                    ? null
                    : (val) => _toggleColumn(column, val),
                activeColor: colors.primary,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                fillColor: isRequired
                    ? WidgetStateProperty.all(colors.textSecondary)
                    : null,
                checkColor: isRequired ? colors.primaryForeground : null,
              ),
              const SizedBox(width: 4),
              Padding(
                padding: EdgeInsets.only(top: stackMeta ? 8 : 0),
                child: Icon(
                  column.icon,
                  size: 18,
                  color: isRequired
                      ? colors.textPrimary
                      : (isChecked ? colors.primary : colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: stackMeta ? 4 : 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        column.label,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: isChecked || isRequired
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isChecked || isRequired
                              ? colors.textPrimary
                              : colors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (stackMeta) ...[
                        const SizedBox(height: 4),
                        metaBadge,
                      ],
                    ],
                  ),
                ),
              ),
              if (!stackMeta) ...[
                const SizedBox(width: 8),
                metaBadge,
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool _isEqualColumns(Set<TaskTableColumn> a, Set<TaskTableColumn> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }
}
