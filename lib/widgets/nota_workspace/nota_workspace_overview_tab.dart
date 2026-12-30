import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../design_system/foundations/tf_breakpoints.dart';
import '../../design_system/foundations/tf_colors.dart';
import '../../design_system/foundations/tf_radius.dart';
import '../../design_system/theme/taskflow_theme_extension.dart';
import '../../models/nota_sap.dart';
import '../../models/nota_sap_tag.dart';
import '../../services/auth_service_simples.dart';
import '../../services/nota_sap_tag_service.dart';
import '../../services/theme_service.dart';
import '../../services/usuario_service.dart';
import 'nota_tag_selector_dialog.dart';

class NotaWorkspaceOverviewTab extends StatefulWidget {
  final NotaSAP nota;
  final NotaSapTagService? tagService;
  final Usuario? usuario;
  final VoidCallback? onTagsChanged;
  final List<Map<String, dynamic>> tarefasProgramadas;
  final FutureOr<void> Function(String taskId)? onAbrirTarefa;

  const NotaWorkspaceOverviewTab({
    super.key,
    required this.nota,
    this.tagService,
    this.usuario,
    this.onTagsChanged,
    this.tarefasProgramadas = const [],
    this.onAbrirTarefa,
  });

  @override
  State<NotaWorkspaceOverviewTab> createState() => _NotaWorkspaceOverviewTabState();
}

class _NotaWorkspaceOverviewTabState extends State<NotaWorkspaceOverviewTab> {
  late NotaSapTagService _tagService;
  List<NotaSapTag> _tagsDaNota = [];
  bool _carregandoTags = true;
  bool _mutandoTags = false;
  int _tagsLoadSeq = 0;
  String? _erroTags;

  @override
  void initState() {
    super.initState();
    _tagService = widget.tagService ?? NotaSapTagService();
    _carregarTags();
  }

  @override
  void didUpdateWidget(covariant NotaWorkspaceOverviewTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final serviceMudou = widget.tagService != oldWidget.tagService;
    if (serviceMudou) {
      _tagService = widget.tagService ?? NotaSapTagService();
    }
    if (oldWidget.nota.id != widget.nota.id || serviceMudou) {
      _carregarTags();
    }
  }

  Future<void> _carregarTags() async {
    if (!mounted) return;
    final seq = ++_tagsLoadSeq;
    final notaIdAlvo = widget.nota.id;
    setState(() {
      _carregandoTags = true;
      _erroTags = null;
    });

    try {
      final tags = await _tagService.listarTagsDaNota(notaIdAlvo);
      if (!mounted || seq != _tagsLoadSeq || widget.nota.id != notaIdAlvo) {
        return;
      }
      setState(() {
        _tagsDaNota = tags;
        _carregandoTags = false;
      });
    } catch (e) {
      debugPrint('[NotaWorkspaceOverviewTab] Erro ao carregar tags: $e');
      if (!mounted || seq != _tagsLoadSeq || widget.nota.id != notaIdAlvo) {
        return;
      }
      setState(() {
        _erroTags = 'Não foi possível carregar as tags da nota. Tente novamente.';
        _carregandoTags = false;
      });
    }
  }

  Future<void> _adicionarTag() async {
    if (_mutandoTags) return;

    final tagEscolhida = await NotaSapTagSelectorDialog.show(
      context,
      notaSapId: widget.nota.id,
      tagsAtuaisDaNota: _tagsDaNota,
      tagService: _tagService,
      usuario: widget.usuario,
    );

    if (!mounted) return;
    if (tagEscolhida == null || tagEscolhida.id == null) return;

    final colors = context.tfColors;
    final user = widget.usuario ?? AuthServiceSimples().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nenhum usuário logado para vincular a tag.',
            style: TextStyle(color: colors.warningForeground),
          ),
          backgroundColor: colors.warning,
        ),
      );
      return;
    }

    setState(() => _mutandoTags = true);
    try {
      await _tagService.vincularTag(
        notaSapId: widget.nota.id,
        tagId: tagEscolhida.id!,
        usuario: user,
      );

      if (!mounted) return;
      await _carregarTags();
      if (!mounted) return;
      widget.onTagsChanged?.call();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tag "${tagEscolhida.nome}" vinculada à nota.',
            style: TextStyle(color: colors.successForeground),
          ),
          backgroundColor: colors.success,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('[NotaWorkspaceOverviewTab] Erro ao vincular tag: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível vincular a tag à nota. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutandoTags = false);
      }
    }
  }

  Future<void> _removerTag(NotaSapTag tag) async {
    if (_mutandoTags || tag.id == null) return;

    final colors = context.tfColors;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColors = ctx.tfColors;
        return AlertDialog(
          backgroundColor: dlgColors.surface,
          title: Text(
            'Remover Tag da Nota',
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: Text(
            'Deseja desvincular a tag "${tag.nome}" desta nota?',
            style: TextStyle(color: dlgColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgColors.danger,
                foregroundColor: dlgColors.dangerForeground,
              ),
              child: const Text('Remover'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (confirmou != true) return;

    setState(() => _mutandoTags = true);
    try {
      await _tagService.desvincularTag(
        notaSapId: widget.nota.id,
        tagId: tag.id!,
      );

      if (!mounted) return;
      await _carregarTags();
      if (!mounted) return;
      widget.onTagsChanged?.call();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tag "${tag.nome}" desvinculada.'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('[NotaWorkspaceOverviewTab] Erro ao desvincular tag: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível desvincular a tag. Tente novamente.',
              style: TextStyle(color: colors.dangerForeground),
            ),
            backgroundColor: colors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutandoTags = false);
      }
    }
  }

  Color _corDaTag(BuildContext context, String? hex) {
    final fallback = context.tfColors.textSecondary;
    if (hex == null || hex.isEmpty) return fallback;
    try {
      final cleaned = hex.replaceAll('#', '');
      return Color(int.parse('0xFF$cleaned'));
    } catch (_) {
      return fallback;
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    if (dt.hour == 0 && dt.minute == 0) {
      return '$d/$m/$y';
    }
    return '$d/$m/$y $h:$min';
  }

  void _copiarTexto(BuildContext context, String rotulo, String valor) {
    Clipboard.setData(ClipboardData(text: valor));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$rotulo copiado para a área de transferência'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatTaskShortDate(dynamic raw) {
    if (raw == null) return '';
    final dt = raw is DateTime ? raw : DateTime.tryParse(raw.toString());
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  List<Map<String, dynamic>> _extractScheduledTasks() {
    final result = <Map<String, dynamic>>[];
    final seenTaskIds = <String>{};

    for (final entry in widget.tarefasProgramadas) {
      final rawTask = entry['tarefa'];
      final map = rawTask is Map
          ? rawTask.map((k, v) => MapEntry(k.toString(), v))
          : entry;
      final id = (map['id'] ?? entry['task_id'] ?? '').toString().trim();
      final nome = (map['tarefa'] ?? '').toString().trim();
      if (id.isEmpty && nome.isEmpty) continue;
      if (id.isNotEmpty && !seenTaskIds.add(id)) continue;
      result.add(map);
    }

    if (result.isEmpty &&
        widget.nota.tarefaId != null &&
        widget.nota.tarefaId!.trim().isNotEmpty) {
      result.add({
        'id': widget.nota.tarefaId!.trim(),
        'tarefa': widget.nota.tarefaNome ?? widget.nota.tarefaId!.trim(),
        'status': widget.nota.tarefaStatus ?? '',
      });
    }
    return result;
  }

  Widget _buildTarefasProgramadasCard(
    BuildContext context, {
    required List<Map<String, dynamic>> tarefas,
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark
        ? TFPrimitiveColors.green500.withValues(alpha: 0.10)
        : TFPrimitiveColors.green50;
    final cardBorder = isDark
        ? TFPrimitiveColors.green500.withValues(alpha: 0.40)
        : TFPrimitiveColors.green600.withValues(alpha: 0.45);
    final accentGreen =
        isDark ? const Color(0xFF4ADE80) : TFPrimitiveColors.green700;

    return Container(
      key: const ValueKey('nota_workspace_overview_tarefas_card'),
      padding: EdgeInsets.all(isCompact ? spacing.sm : spacing.md),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.event_available_rounded, size: 18, color: accentGreen),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  tarefas.length == 1
                      ? 'Tarefa Programada Vinculada'
                      : 'Tarefas Programadas Vinculadas (${tarefas.length})',
                  style: typography.cardTitle.copyWith(
                    color: accentGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          for (var i = 0; i < tarefas.length; i++) ...[
            if (i > 0) SizedBox(height: spacing.xs),
            Builder(
              builder: (context) {
                final t = tarefas[i];
                final taskId = (t['id'] ?? '').toString().trim();
                final canOpenTask =
                    taskId.isNotEmpty && widget.onAbrirTarefa != null;
                final titulo = (t['tarefa'] ?? t['id'] ?? 'Tarefa sem título')
                    .toString()
                    .trim();
                final status = (t['status'] ?? '').toString().trim();
                final local = (t['local'] ?? '').toString().trim();
                final tipo = (t['tipo'] ?? '').toString().trim();
                final ini = _formatTaskShortDate(t['data_inicio']);
                final fim = _formatTaskShortDate(t['data_fim']);
                final periodo = ini.isNotEmpty && fim.isNotEmpty
                    ? (ini == fim ? ini : '$ini a $fim')
                    : (ini.isNotEmpty ? ini : fim);
                final equipes = (t['lista_equipes'] is List)
                    ? (t['lista_equipes'] as List)
                        .map((e) => e.toString().trim())
                        .where((e) => e.isNotEmpty)
                        .toList()
                    : const <String>[];
                final executores = (t['lista_executores'] is List)
                    ? (t['lista_executores'] as List)
                        .map((e) => e.toString().trim())
                        .where((e) => e.isNotEmpty)
                        .toList()
                    : const <String>[];

                return Container(
                  padding: EdgeInsets.all(spacing.sm),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: canOpenTask
                                ? InkWell(
                                    onTap: () => widget.onAbrirTarefa!(taskId),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Text(
                                      titulo,
                                      style: typography.bodyMedium.copyWith(
                                        color: colors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                : Text(
                                    titulo,
                                    style: typography.bodyMedium.copyWith(
                                      color: colors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                          if (status.isNotEmpty) ...[
                            SizedBox(width: spacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accentGreen.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: accentGreen.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: accentGreen,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          IconButton(
                            icon: Icon(
                              Icons.copy_rounded,
                              size: 15,
                              color: colors.textSecondary,
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.only(left: 6),
                            constraints: const BoxConstraints(),
                            tooltip: 'Copiar nome da tarefa',
                            onPressed: () =>
                                _copiarTexto(context, 'Tarefa', titulo),
                          ),
                          if (canOpenTask) ...[
                            SizedBox(width: spacing.xs),
                            ElevatedButton.icon(
                              key: ValueKey('nota_overview_ir_para_tarefa_$taskId'),
                              onPressed: () => widget.onAbrirTarefa!(taskId),
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 14,
                              ),
                              label: const Text('Ir para Tarefa'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark
                                    ? TFPrimitiveColors.blue700
                                    : TFPrimitiveColors.navy800,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TFRadius.r8),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (periodo.isNotEmpty ||
                          local.isNotEmpty ||
                          tipo.isNotEmpty ||
                          equipes.isNotEmpty ||
                          executores.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            if (periodo.isNotEmpty)
                              Text(
                                'Período: $periodo',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            if (local.isNotEmpty)
                              Text(
                                'Local: $local',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            if (tipo.isNotEmpty)
                              Text(
                                'Tipo: $tipo',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            if (equipes.isNotEmpty)
                              Text(
                                'Equipe: ${equipes.join(", ")}',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            if (executores.isNotEmpty)
                              Text(
                                'Executores: ${executores.join(", ")}',
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isWide = MediaQuery.of(context).size.width >= 800;
    final isLightTheme = ThemeService.getCurrentTheme() == AppTheme.light;

    return LayoutBuilder(
      builder: (context, constraints) {
        final localWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = isLightTheme && localWidth < TFBreakpoints.xs;
        final showWideLayout = isWide && !isCompact;

        final scheduledTasks = _extractScheduledTasks();

        return SingleChildScrollView(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Banner de prazo / vencimento se existir
              if (widget.nota.dataVencimento != null ||
                  widget.nota.diasRestantes != null) ...[
                _buildPrazoBanner(
                  context,
                  colors,
                  typography,
                  spacing,
                  isCompact: isCompact,
                ),
                SizedBox(height: spacing.md),
              ],

              if (scheduledTasks.isNotEmpty) ...[
                _buildTarefasProgramadasCard(
                  context,
                  tarefas: scheduledTasks,
                  isCompact: isCompact,
                ),
                SizedBox(height: spacing.md),
              ],

              // Seção TAGS (Requisitos 49 e 50)
              _buildTagsCard(context, isCompact: isCompact),

              SizedBox(height: spacing.md),

              // Seção 1: Identificação e Localização (em 2 colunas se wide)
              if (showWideLayout)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildCard(
                        context,
                        title: 'Identificação SAP',
                        icon: Icons.assignment_outlined,
                        children: [
                          _buildInfoRow(
                            context,
                            'Número da Nota',
                            widget.nota.nota,
                            isCopyable: true,
                          ),
                          _buildInfoRow(
                            context,
                            'Ordem Vinculada',
                            widget.nota.ordem ?? '-',
                            isCopyable: widget.nota.ordem != null &&
                                widget.nota.ordem!.isNotEmpty,
                          ),
                          _buildInfoRow(
                            context,
                            'Tipo de Nota',
                            widget.nota.tipo ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Prioridade',
                            widget.nota.textPrioridade ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Descrição',
                            widget.nota.descricao ?? '-',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      child: _buildCard(
                        context,
                        title: 'Localização e Ativo',
                        icon: Icons.location_on_outlined,
                        children: [
                          _buildInfoRow(
                            context,
                            'Local de Instalação',
                            widget.nota.localInstalacao ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Local',
                            widget.nota.local ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Sala',
                            widget.nota.sala ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Equipamento',
                            widget.nota.equipamento ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Centro de Trabalho',
                            widget.nota.centroTrabalhoResponsavel ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Executor',
                            widget.nota.denominacaoExecutor ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'GPM',
                            widget.nota.gpm ?? '-',
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                _buildCard(
                  context,
                  title: 'Identificação SAP',
                  icon: Icons.assignment_outlined,
                  isCompact: isCompact,
                  children: [
                    _buildInfoRow(
                      context,
                      'Número da Nota',
                      widget.nota.nota,
                      isCopyable: true,
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Ordem Vinculada',
                      widget.nota.ordem ?? '-',
                      isCopyable: widget.nota.ordem != null &&
                          widget.nota.ordem!.isNotEmpty,
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Tipo de Nota',
                      widget.nota.tipo ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Prioridade',
                      widget.nota.textPrioridade ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Descrição',
                      widget.nota.descricao ?? '-',
                      isCompact: isCompact,
                    ),
                  ],
                ),
                SizedBox(height: spacing.md),
                _buildCard(
                  context,
                  title: 'Localização e Ativo',
                  icon: Icons.location_on_outlined,
                  isCompact: isCompact,
                  children: [
                    _buildInfoRow(
                      context,
                      'Local de Instalação',
                      widget.nota.localInstalacao ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Local',
                      widget.nota.local ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Sala',
                      widget.nota.sala ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Equipamento',
                      widget.nota.equipamento ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Centro de Trabalho',
                      widget.nota.centroTrabalhoResponsavel ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Executor',
                      widget.nota.denominacaoExecutor ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'GPM',
                      widget.nota.gpm ?? '-',
                      isCompact: isCompact,
                    ),
                  ],
                ),
              ],

              SizedBox(height: spacing.md),

              // Seção 2: Status e Datas (em 2 colunas se wide)
              if (showWideLayout)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildCard(
                        context,
                        title: 'Status do Sistema e Usuário',
                        icon: Icons.info_outline,
                        children: [
                          _buildInfoRow(
                            context,
                            'Status do Sistema',
                            widget.nota.statusSistema ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Status do Usuário',
                            widget.nota.statusUsuario ?? '-',
                          ),
                          _buildInfoRow(
                            context,
                            'Centro',
                            widget.nota.centro ?? '-',
                          ),
                          if (widget.nota.tarefaId != null)
                            _buildInfoRow(
                              context,
                              'Tarefa Vinculada',
                              widget.nota.tarefaNome ?? widget.nota.tarefaId!,
                            ),
                          if (widget.nota.tarefaStatus != null)
                            _buildInfoRow(
                              context,
                              'Status Tarefa',
                              widget.nota.tarefaStatus!,
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      child: _buildCard(
                        context,
                        title: 'Datas e Prazos',
                        icon: Icons.calendar_today_outlined,
                        children: [
                          _buildInfoRow(
                            context,
                            'Data de Criação',
                            _formatDate(widget.nota.criadoEm),
                          ),
                          _buildInfoRow(
                            context,
                            'Início Desejado',
                            _formatDate(widget.nota.inicioDesejado),
                          ),
                          _buildInfoRow(
                            context,
                            'Conclusão Desejada',
                            _formatDate(widget.nota.conclusaoDesejada),
                          ),
                          _buildInfoRow(
                            context,
                            'Data de Vencimento',
                            _formatDate(widget.nota.dataVencimento),
                          ),
                          if (widget.nota.inicioAvaria != null)
                            _buildInfoRow(
                              context,
                              'Início da Avaria',
                              _formatDate(widget.nota.inicioAvaria),
                            ),
                          if (widget.nota.fimAvaria != null)
                            _buildInfoRow(
                              context,
                              'Fim da Avaria',
                              _formatDate(widget.nota.fimAvaria),
                            ),
                          if (widget.nota.encerramento != null)
                            _buildInfoRow(
                              context,
                              'Encerramento',
                              _formatDate(widget.nota.encerramento),
                            ),
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                _buildCard(
                  context,
                  title: 'Status do Sistema e Usuário',
                  icon: Icons.info_outline,
                  isCompact: isCompact,
                  children: [
                    _buildInfoRow(
                      context,
                      'Status do Sistema',
                      widget.nota.statusSistema ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Status do Usuário',
                      widget.nota.statusUsuario ?? '-',
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Centro',
                      widget.nota.centro ?? '-',
                      isCompact: isCompact,
                    ),
                    if (widget.nota.tarefaId != null)
                      _buildInfoRow(
                        context,
                        'Tarefa Vinculada',
                        widget.nota.tarefaNome ?? widget.nota.tarefaId!,
                        isCompact: isCompact,
                      ),
                    if (widget.nota.tarefaStatus != null)
                      _buildInfoRow(
                        context,
                        'Status Tarefa',
                        widget.nota.tarefaStatus!,
                        isCompact: isCompact,
                      ),
                  ],
                ),
                SizedBox(height: spacing.md),
                _buildCard(
                  context,
                  title: 'Datas e Prazos',
                  icon: Icons.calendar_today_outlined,
                  isCompact: isCompact,
                  children: [
                    _buildInfoRow(
                      context,
                      'Data de Criação',
                      _formatDate(widget.nota.criadoEm),
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Início Desejado',
                      _formatDate(widget.nota.inicioDesejado),
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Conclusão Desejada',
                      _formatDate(widget.nota.conclusaoDesejada),
                      isCompact: isCompact,
                    ),
                    _buildInfoRow(
                      context,
                      'Data de Vencimento',
                      _formatDate(widget.nota.dataVencimento),
                      isCompact: isCompact,
                    ),
                    if (widget.nota.inicioAvaria != null)
                      _buildInfoRow(
                        context,
                        'Início da Avaria',
                        _formatDate(widget.nota.inicioAvaria),
                        isCompact: isCompact,
                      ),
                    if (widget.nota.fimAvaria != null)
                      _buildInfoRow(
                        context,
                        'Fim da Avaria',
                        _formatDate(widget.nota.fimAvaria),
                        isCompact: isCompact,
                      ),
                    if (widget.nota.encerramento != null)
                      _buildInfoRow(
                        context,
                        'Encerramento',
                        _formatDate(widget.nota.encerramento),
                        isCompact: isCompact,
                      ),
                  ],
                ),
              ],

              // Seção 3: Detalhes / Texto Longo (se houver)
              if (widget.nota.detalhes != null &&
                  widget.nota.detalhes!.trim().isNotEmpty) ...[
                SizedBox(height: spacing.md),
                _buildCard(
                  context,
                  title: 'Descrição Detalhada / Observações SAP',
                  icon: Icons.notes_outlined,
                  isCompact: isCompact,
                  children: [
                    SelectableText(
                      widget.nota.detalhes!,
                      style: typography.bodyMedium
                          .copyWith(color: colors.textPrimary, height: 1.4),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTagsCard(BuildContext context, {bool isCompact = false}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderSubtle),
      ),
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact)
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sell_outlined, size: 18, color: colors.primary),
                      SizedBox(width: spacing.xs),
                      Flexible(
                        child: Text(
                          'Tags da Nota',
                          style: typography.sectionTitle.copyWith(
                            color: colors.textPrimary,
                            fontSize: 14.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _mutandoTags ? null : _adicionarTag,
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      'Adicionar Tag',
                      style: typography.labelMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.borderDefault),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.md,
                        vertical: spacing.sm,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TFRadius.r8),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Icon(Icons.sell_outlined, size: 18, color: colors.primary),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    'Tags da Nota',
                    style: typography.sectionTitle.copyWith(
                      color: colors.textPrimary,
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Flexible(
                  child: OutlinedButton.icon(
                    onPressed: _mutandoTags ? null : _adicionarTag,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text(
                      'Adicionar Tag',
                      style: TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.borderDefault),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                  ),
                ),
              ],
            ),
          Divider(height: spacing.lg, color: colors.borderSubtle),
          if (_carregandoTags)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_erroTags != null)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.dangerBackground,
                borderRadius: BorderRadius.circular(TFRadius.r8),
                border: Border.all(color: colors.danger.withValues(alpha: 0.45)),
              ),
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 16, color: colors.danger),
                      SizedBox(width: spacing.xs),
                      Flexible(
                        child: Text(
                          _erroTags!,
                          style: typography.caption.copyWith(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? colors.danger
                                : TFPrimitiveColors.red700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    key: const ValueKey<String>('overview_tags_retry_btn'),
                    onPressed: _carregarTags,
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Tentar novamente'),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            )
          else if (_tagsDaNota.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Nenhuma tag vinculada a esta nota. Utilize o botão acima para adicionar classificações (ex: Vegetação, SF6, Prioritária).',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            Wrap(
              spacing: isCompact ? spacing.sm : 8,
              runSpacing: isCompact ? spacing.sm : 8,
              children: _tagsDaNota.map((tag) {
                final cor = _corDaTag(context, tag.cor);
                return Chip(
                  avatar: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: cor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  label: Text(
                    tag.ativo ? tag.nome : '${tag.nome} (inativa)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tag.ativo ? colors.textPrimary : colors.textSecondary,
                      fontStyle: tag.ativo ? FontStyle.normal : FontStyle.italic,
                    ),
                  ),
                  deleteIcon: Icon(
                    Icons.close,
                    size: 16,
                    color: colors.textSecondary,
                  ),
                  onDeleted: _mutandoTags ? null : () => _removerTag(tag),
                  backgroundColor: cor.withAlpha(
                    Theme.of(context).brightness == Brightness.dark ? 45 : 25,
                  ),
                  side: BorderSide(
                    color: cor.withAlpha(
                      Theme.of(context).brightness == Brightness.dark ? 110 : 80,
                    ),
                    width: 1,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildPrazoBanner(
    BuildContext context,
    dynamic colors,
    dynamic typography,
    dynamic spacing, {
    bool isCompact = false,
  }) {
    final tfColors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dias = widget.nota.diasRestantes;
    final isVencido = dias != null && dias < 0;
    final isUrgente = dias != null && dias >= 0 && dias <= 3;

    Color bg;
    Color border;
    Color textCol;
    IconData icon;
    String statusTexto;

    if (isVencido) {
      bg = tfColors.dangerBackground;
      border = tfColors.danger.withValues(alpha: isDark ? 0.55 : 0.40);
      textCol = isDark ? tfColors.danger : Colors.red.shade700;
      icon = Icons.warning_amber_rounded;
      statusTexto = 'Vencida há ${dias.abs()} dia(s)';
    } else if (isUrgente) {
      bg = tfColors.warningBackground;
      border = tfColors.warning.withValues(alpha: isDark ? 0.55 : 0.50);
      textCol = isDark ? tfColors.warning : TFPrimitiveColors.amber700;
      icon = Icons.access_time_filled;
      statusTexto = dias == 0 ? 'Vence hoje' : 'Vence em $dias dia(s)';
    } else {
      bg = isDark ? tfColors.surface : tfColors.infoBackground;
      border = tfColors.info.withValues(alpha: isDark ? 0.55 : 0.35);
      textCol = Colors.blue.shade700;
      icon = Icons.calendar_month;
      statusTexto = dias != null ? 'Prazo: $dias dia(s) restantes' : 'Com prazo definido';
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: border),
      ),
      child: isCompact
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: spacing.xxs),
                  child: Icon(icon, size: 20, color: textCol),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: spacing.sm,
                      runSpacing: spacing.xs,
                      children: [
                        Text(
                          statusTexto,
                          style: typography.bodyMedium.copyWith(
                            color: textCol,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.nota.dataVencimento != null)
                          Text(
                            'Vencimento: ${_formatDate(widget.nota.dataVencimento)}',
                            style: typography.caption.copyWith(
                              color: textCol,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Icon(icon, size: 20, color: textCol),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: spacing.sm,
                    runSpacing: spacing.xs,
                    children: [
                      Text(
                        statusTexto,
                        style: typography.bodyMedium.copyWith(
                          color: textCol,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.nota.dataVencimento != null)
                        Text(
                          'Vencimento: ${_formatDate(widget.nota.dataVencimento)}',
                          style: typography.caption.copyWith(
                            color: textCol,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
    bool isCompact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r12),
        border: Border.all(color: colors.borderSubtle),
      ),
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: spacing.xxs),
                  child: Icon(icon, size: 18, color: colors.primary),
                ),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    title,
                    style: typography.sectionTitle.copyWith(
                      color: colors.textPrimary,
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(icon, size: 18, color: colors.primary),
                SizedBox(width: spacing.xs),
                Expanded(
                  child: Text(
                    title,
                    style: typography.sectionTitle.copyWith(
                      color: colors.textPrimary,
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          Divider(height: spacing.lg, color: colors.borderSubtle),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value, {
    bool isCopyable = false,
    bool isCompact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final canCopy = isCopyable && value.isNotEmpty && value != '-';

    if (isCompact) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs + spacing.xxs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: spacing.xxs),
                  SelectableText(
                    value,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (canCopy) ...[
              SizedBox(width: spacing.sm),
              Tooltip(
                message: 'Copiar $label',
                child: Material(
                  color: colors.surfaceSecondary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                    side: BorderSide(color: colors.borderSubtle),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(TFRadius.r8),
                    onTap: () => _copiarTexto(context, label, value),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: Icon(
                          Icons.copy,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.xs * 0.7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    value,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (canCopy) ...[
                  SizedBox(width: spacing.xs),
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => _copiarTexto(context, label, value),
                    child: Padding(
                      padding: const EdgeInsets.all(2.0),
                      child: Icon(
                        Icons.copy,
                        size: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
