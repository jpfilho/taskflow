import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/task.dart';
import '../../../../services/theme_service.dart';
import '../../domain/enums/task_apoio_enums.dart';

/// Resultado do diálogo "Vincular atividade existente".
class TaskApoioVincularResultado {
  final Task taskSelecionada;
  final TaskApoioFinalidadeVinculo finalidade;
  final bool autorizadoDireto;
  final String? observacao;

  const TaskApoioVincularResultado({
    required this.taskSelecionada,
    required this.finalidade,
    required this.autorizadoDireto,
    this.observacao,
  });
}

/// Diálogo "Vincular atividade existente" (Item 12).
/// Realiza pesquisa paginada/sob demanda usando callback fornecido pelo chamador,
/// evitando carregar toda a programação de outras divisões indiscriminadamente.
class TaskApoioVincularDialog extends StatefulWidget {
  final String taskPrincipalId;
  final String? divisaoPrincipalId;
  final Future<List<Task>> Function({
    String? termo,
    String? regional,
    String? divisao,
    String? status,
    int limit,
    int offset,
  }) onBuscarAtividades;
  final bool Function(Task taskDestino)? verificarAutorizacaoDireta;

  const TaskApoioVincularDialog({
    super.key,
    required this.taskPrincipalId,
    this.divisaoPrincipalId,
    required this.onBuscarAtividades,
    this.verificarAutorizacaoDireta,
  });

  @override
  State<TaskApoioVincularDialog> createState() =>
      _TaskApoioVincularDialogState();
}

class _TaskApoioVincularDialogState extends State<TaskApoioVincularDialog> {
  final _buscaCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();
  final _fmt = DateFormat('dd/MM HH:mm');

  TaskApoioFinalidadeVinculo _finalidade =
      TaskApoioFinalidadeVinculo.apoioOperacional;
  List<Task> _resultados = const [];
  Task? _selecionada;
  bool _carregando = false;
  String? _erro;
  int _offset = 0;
  static const int _pageSize = 20;
  static const List<(TaskApoioFinalidadeVinculo, String)> _finalidadeOpcoes = [
    (
      TaskApoioFinalidadeVinculo.apoioOperacional,
      'Atendimento de solicitação existente',
    ),
    (
      TaskApoioFinalidadeVinculo.vinculoDireto,
      'Apoio direto',
    ),
    (
      TaskApoioFinalidadeVinculo.programacaoConjunta,
      'Programação conjunta',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _executarBusca(reset: true);
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _executarBusca({bool reset = false}) async {
    if (reset) _offset = 0;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final lista = await widget.onBuscarAtividades(
        termo: _buscaCtrl.text.trim(),
        limit: _pageSize,
        offset: _offset,
      );
      if (!mounted) return;
      setState(() {
        _resultados = lista
            .where((t) => t.id != widget.taskPrincipalId)
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;

    final autorizadoDireto = _selecionada != null &&
        (widget.verificarAutorizacaoDireta?.call(_selecionada!) ??
            (_selecionada!.divisaoId == widget.divisaoPrincipalId));

    if (ThemeService.getCurrentTheme() == AppTheme.light) {
      return _buildLightDialog(context, autorizadoDireto: autorizadoDireto);
    }

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.link_rounded, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Vincular atividade existente',
              style: typo.sectionTitle,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _buscaCtrl,
                    decoration: const InputDecoration(
                      labelText:
                          'Buscar por descrição, local, Nota/Ordem SAP ou unidade',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _executarBusca(reset: true),
                  ),
                ),
                const SizedBox(width: 8),
                TFButton(
                  label: 'Buscar',
                  size: TFButtonSize.small,
                  variant: TFButtonVariant.secondary,
                  onPressed: () => _executarBusca(reset: true),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TaskApoioFinalidadeVinculo>(
              initialValue: _finalidade,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Finalidade do relacionamento',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(
                  value: TaskApoioFinalidadeVinculo.apoioOperacional,
                  child: Text('Atendimento de solicitação existente'),
                ),
                DropdownMenuItem(
                  value: TaskApoioFinalidadeVinculo.vinculoDireto,
                  child: Text('Apoio direto'),
                ),
                DropdownMenuItem(
                  value: TaskApoioFinalidadeVinculo.programacaoConjunta,
                  child: Text('Programação conjunta'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _finalidade = v);
              },
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _erro != null
                      ? Center(
                          child: TFStatusBadge(
                            label: 'Falha na busca: $_erro',
                            severity: TFStatusSeverity.danger,
                            icon: Icons.error_outline,
                          ),
                        )
                      : _resultados.isEmpty
                          ? Center(
                              child: Text(
                                'Nenhuma atividade encontrada para os filtros.',
                                style: typo.bodySmall,
                              ),
                            )
                          : ListView.separated(
                              itemCount: _resultados.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (_, idx) {
                                final t = _resultados[idx];
                                final selected = _selecionada?.id == t.id;
                                return TFCard(
                                  variant: TFCardVariant.interactive,
                                  selected: selected,
                                  padding: const EdgeInsets.all(10),
                                  onTap: () => setState(() => _selecionada = t),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              t.tarefa,
                                              style: typo.labelMedium.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          TFStatusBadge(
                                            label: t.status,
                                            compact: true,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${t.regional} / ${t.divisao} • ${t.locais.join(', ')}',
                                        style: typo.bodySmall.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        'Período: ${_fmt.format(t.dataInicio.toLocal())} – ${_fmt.format(t.dataFim.toLocal())}'
                                        '${t.frota.isNotEmpty ? ' • Frota: ${t.frota}' : ''}',
                                        style: typo.bodySmall.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
            if (_selecionada != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: autorizadoDireto
                      ? colors.successBackground
                      : colors.warningBackground,
                  borderRadius: TFRadius.borderRadiusSm,
                  border: Border.all(
                    color: (autorizadoDireto ? colors.success : colors.warning)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      autorizadoDireto
                          ? Icons.verified_user_outlined
                          : Icons.hourglass_top_rounded,
                      size: 16,
                      color: autorizadoDireto ? colors.success : colors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        autorizadoDireto
                            ? 'Vínculo direto autorizado entre atividades sob sua gestão'
                            : 'Outra unidade: vínculo ficará aguardando confirmação da unidade responsável',
                        style: typo.bodySmall.copyWith(
                          color: autorizadoDireto
                              ? colors.success
                              : colors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _obsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Observação do vínculo (opcional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TFButton(
          label: 'Cancelar',
          variant: TFButtonVariant.tertiary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        TFButton(
          label: autorizadoDireto
              ? 'Vincular atividade'
              : 'Solicitar confirmação de vínculo',
          variant: TFButtonVariant.primary,
          leadingIcon: Icons.link_rounded,
          onPressed: _selecionada == null
              ? null
              : () => Navigator.of(context).pop(
                    TaskApoioVincularResultado(
                      taskSelecionada: _selecionada!,
                      finalidade: _finalidade,
                      autorizadoDireto: autorizadoDireto,
                      observacao: _obsCtrl.text.trim().isEmpty
                          ? null
                          : _obsCtrl.text.trim(),
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildLightDialog(
    BuildContext context, {
    required bool autorizadoDireto,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final screenSize = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final isNarrowScreen = screenSize.width < 600;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isNarrowScreen ? spacing.md : spacing.xxl,
        vertical: isNarrowScreen ? spacing.md : spacing.xxl,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fallbackWidth = math.max(
            280.0,
            screenSize.width - (isNarrowScreen ? spacing.md * 2 : spacing.xxl * 2),
          );
          final fallbackHeight = math.max(
            200.0,
            screenSize.height -
                viewInsets.vertical -
                (isNarrowScreen ? spacing.md * 2 : spacing.xxl * 2),
          );
          final localMaxWidth =
              constraints.maxWidth.isFinite ? constraints.maxWidth : fallbackWidth;
          final localMaxHeight = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : fallbackHeight;

          final dialogWidth =
              localMaxWidth >= 628.0 ? 628.0 : localMaxWidth;
          final isCompactWidth = dialogWidth < 520.0;
          final isLargeText = textScale >= 1.25;
          final isTightHeight = localMaxHeight < 700.0;
          final isUltraTightHeight = localMaxHeight < 280.0;
          final useScrollableContent =
              isCompactWidth || isLargeText || isTightHeight;
          final stackSearch = isLargeText || dialogWidth < 360.0;

          final horizontalPad = isCompactWidth ? spacing.lg : spacing.xxl;
          final verticalPad = isCompactWidth ? spacing.md : spacing.lg;

          final header = _buildLightHeader(
            context,
            horizontalPad: horizontalPad,
            verticalPad: verticalPad,
            isCompactWidth: isCompactWidth,
          );
          final footer = _buildLightFooter(
            context,
            autorizadoDireto: autorizadoDireto,
            horizontalPad: horizontalPad,
            isCompactFooter: isCompactWidth || isLargeText,
          );

          final listMaxHeight = isTightHeight
              ? math.max(120.0, math.min(200.0, localMaxHeight * 0.42))
              : (isLargeText ? 280.0 : 250.0);

          final Widget scrollableChildren = Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLightSearchSection(
                  context,
                  isCompactWidth: isCompactWidth,
                  isLargeText: isLargeText,
                  stackSearch: stackSearch,
                ),
                SizedBox(height: spacing.sm + spacing.xxs),
                _buildLightFinalidadeField(context),
                SizedBox(height: spacing.sm + spacing.xxs),
                _buildLightResultsContainer(
                  context,
                  isCompact: isCompactWidth,
                  isLargeText: isLargeText,
                  boundedMaxHeight: listMaxHeight,
                ),
                if (_selecionada != null) ...[
                  SizedBox(height: spacing.sm),
                  _buildLightAuthorizationBanner(
                    context,
                    autorizadoDireto: autorizadoDireto,
                  ),
                  SizedBox(height: spacing.sm),
                  _buildLightObservacaoField(),
                ],
              ],
            ),
          );

          final Widget contentBody = useScrollableContent
              ? (isUltraTightHeight
                  ? scrollableChildren
                  : SingleChildScrollView(
                      primary: false,
                      child: scrollableChildren,
                    ))
              : Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: verticalPad,
                  ),
                  child: SizedBox(
                    height: math.min(
                      460.0,
                      math.max(220.0, localMaxHeight - 230.0),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildLightSearchSection(
                          context,
                          isCompactWidth: false,
                          isLargeText: false,
                          stackSearch: false,
                        ),
                        SizedBox(height: spacing.sm + spacing.xxs),
                        _buildLightFinalidadeField(context),
                        SizedBox(height: spacing.sm + spacing.xxs),
                        Expanded(
                          child: _buildLightResultsContainer(
                            context,
                            isCompact: false,
                            isLargeText: false,
                          ),
                        ),
                        if (_selecionada != null) ...[
                          SizedBox(height: spacing.sm),
                          _buildLightAuthorizationBanner(
                            context,
                            autorizadoDireto: autorizadoDireto,
                          ),
                          SizedBox(height: spacing.sm),
                          _buildLightObservacaoField(),
                        ],
                      ],
                    ),
                  ),
                );

          return Container(
            width: dialogWidth,
            constraints: BoxConstraints(maxHeight: localMaxHeight),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: TFRadius.borderRadiusLg,
              border: Border.all(color: colors.borderDefault),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: isUltraTightHeight
                ? SingleChildScrollView(
                    primary: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                        contentBody,
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                        footer,
                      ],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      Flexible(child: contentBody),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      footer,
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildLightHeader(
    BuildContext context, {
    required double horizontalPad,
    required double verticalPad,
    required bool isCompactWidth,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(spacing.xs),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: TFRadius.borderRadiusSm,
            ),
            child: Icon(
              Icons.link_rounded,
              color: colors.primary,
              size: isCompactWidth ? 18 : 20,
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              'Vincular atividade existente',
              style: typo.sectionTitle.copyWith(color: colors.textPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightSearchSection(
    BuildContext context, {
    required bool isCompactWidth,
    required bool isLargeText,
    required bool stackSearch,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;
    final useCompactLabel = isCompactWidth || isLargeText;

    final searchField = TextField(
      controller: _buscaCtrl,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: useCompactLabel
            ? 'Buscar atividade'
            : 'Buscar por descrição, local, Nota/Ordem SAP ou unidade',
        hintText: useCompactLabel
            ? 'Descrição, local, Nota/Ordem SAP ou unidade'
            : null,
        hintMaxLines: 2,
        floatingLabelBehavior: useCompactLabel
            ? FloatingLabelBehavior.always
            : FloatingLabelBehavior.auto,
        prefixIcon: const Icon(Icons.search, size: 18),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 38,
          minHeight: 38,
        ),
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onSubmitted: (_) => _executarBusca(reset: true),
    );

    if (stackSearch) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          SizedBox(height: spacing.sm),
          OutlinedButton(
            onPressed: () => _executarBusca(reset: true),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              backgroundColor: colors.surface,
              side: BorderSide(color: colors.borderDefault),
              shape: RoundedRectangleBorder(
                borderRadius: TFRadius.borderRadiusSm,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              minimumSize: const Size(double.infinity, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Buscar',
              style: typo.labelMedium.copyWith(color: colors.textPrimary),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        SizedBox(width: spacing.sm),
        TFButton(
          label: 'Buscar',
          size: TFButtonSize.small,
          variant: TFButtonVariant.secondary,
          onPressed: () => _executarBusca(reset: true),
        ),
      ],
    );
  }

  Widget _buildLightFinalidadeField(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    return DropdownButtonFormField<TaskApoioFinalidadeVinculo>(
      initialValue: _finalidade,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      decoration: const InputDecoration(
        labelText: 'Finalidade do relacionamento',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      selectedItemBuilder: (context) => _finalidadeOpcoes
          .map(
            (opt) => Align(
              alignment: Alignment.centerLeft,
              child: Text(
                opt.$2,
                style: typo.bodyMedium.copyWith(color: colors.textPrimary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      items: _finalidadeOpcoes
          .map(
            (opt) => DropdownMenuItem<TaskApoioFinalidadeVinculo>(
              value: opt.$1,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: spacing.xs),
                child: Text(
                  opt.$2,
                  style: typo.bodyMedium.copyWith(color: colors.textPrimary),
                  softWrap: true,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) setState(() => _finalidade = v);
      },
    );
  }

  Widget _buildLightResultsContainer(
    BuildContext context, {
    required bool isCompact,
    required bool isLargeText,
    double? boundedMaxHeight,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    Widget inner;
    if (_carregando) {
      inner = Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: const Center(child: CircularProgressIndicator()),
      );
    } else if (_erro != null) {
      inner = SingleChildScrollView(
        primary: false,
        padding: EdgeInsets.all(spacing.sm),
        child: Container(
          padding: EdgeInsets.all(spacing.md),
          decoration: BoxDecoration(
            color: colors.dangerBackground,
            borderRadius: TFRadius.borderRadiusSm,
            border: Border.all(
              color: colors.danger.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline,
                      size: 18,
                      color: colors.danger,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      'Falha na busca: $_erro',
                      style: typo.bodySmall.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _executarBusca(reset: true),
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: colors.danger,
                  ),
                  label: Text(
                    'Tentar novamente',
                    style: typo.labelSmall.copyWith(color: colors.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.danger,
                    backgroundColor: colors.surface,
                    side: BorderSide(
                      color: colors.danger.withValues(alpha: 0.45),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: TFRadius.borderRadiusSm,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.md,
                      vertical: spacing.xs,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (_resultados.isEmpty) {
      inner = Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Center(
          child: Text(
            'Nenhuma atividade encontrada para os filtros.',
            style: typo.bodySmall.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      inner = ListView.separated(
        primary: false,
        shrinkWrap: boundedMaxHeight != null,
        padding: EdgeInsets.all(spacing.xs),
        itemCount: _resultados.length,
        separatorBuilder: (_, _) => SizedBox(height: spacing.xs + spacing.xxs),
        itemBuilder: (_, idx) {
          final task = _resultados[idx];
          final selected = _selecionada?.id == task.id;
          return _buildLightTaskCard(
            context,
            task: task,
            selected: selected,
            isCompact: isCompact,
            isLargeText: isLargeText,
          );
        },
      );
    }

    final decoration = BoxDecoration(
      color: colors.background,
      borderRadius: TFRadius.borderRadiusMd,
      border: Border.all(color: colors.borderSubtle),
    );

    if (boundedMaxHeight != null) {
      return Container(
        constraints: BoxConstraints(
          minHeight: 88,
          maxHeight: _resultados.isNotEmpty && !_carregando && _erro == null
              ? boundedMaxHeight
              : double.infinity,
        ),
        decoration: decoration,
        clipBehavior: Clip.antiAlias,
        child: inner,
      );
    }

    return Container(
      decoration: decoration,
      clipBehavior: Clip.antiAlias,
      child: inner,
    );
  }

  Widget _buildLightTaskCard(
    BuildContext context, {
    required Task task,
    required bool selected,
    required bool isCompact,
    required bool isLargeText,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    final unidadeLocal = task.locais.isNotEmpty
        ? '${task.regional} / ${task.divisao} • ${task.locais.join(', ')}'
        : '${task.regional} / ${task.divisao}';
    final periodoFrota =
        'Período: ${_fmt.format(task.dataInicio.toLocal())} – ${_fmt.format(task.dataFim.toLocal())}'
        '${task.frota.isNotEmpty ? ' • Frota: ${task.frota}' : ''}';

    final statusPill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs,
      ),
      decoration: BoxDecoration(
        color: selected ? colors.surface : colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusXs,
        border: Border.all(
          color: selected
              ? colors.primary.withValues(alpha: 0.45)
              : colors.borderDefault,
        ),
      ),
      child: Text(
        task.status,
        style: typo.micro.copyWith(
          color: selected ? colors.primary : colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    final selectionIcon = Icon(
      selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
      size: isCompact ? 18 : 20,
      color: selected ? colors.primary : colors.textMuted,
    );

    return Semantics(
      button: true,
      selected: selected,
      child: TFCard(
        variant: TFCardVariant.interactive,
        selected: selected,
        padding: EdgeInsets.all(spacing.md),
        onTap: () => setState(() => _selecionada = task),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isCompact || isLargeText) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: selectionIcon,
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      task.tarefa,
                      style: typo.labelMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing.xs),
              Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: statusPill,
                  ),
                  if (selected)
                    Text(
                      'Selecionada',
                      style: typo.micro.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: selectionIcon,
                  ),
                  SizedBox(width: spacing.sm),
                  Expanded(
                    child: Text(
                      task.tarefa,
                      style: typo.labelMedium.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: statusPill,
                  ),
                ],
              ),
            ],
            SizedBox(height: spacing.xs),
            Text(
              unidadeLocal,
              style: typo.bodySmall.copyWith(color: colors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: spacing.xxs),
            Text(
              periodoFrota,
              style: typo.bodySmall.copyWith(color: colors.textSecondary),
              maxLines: isLargeText ? 3 : 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightAuthorizationBanner(
    BuildContext context, {
    required bool autorizadoDireto,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: autorizadoDireto
            ? colors.successBackground
            : colors.warningBackground,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(
          color: (autorizadoDireto ? colors.success : colors.warning)
              .withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              autorizadoDireto
                  ? Icons.verified_user_outlined
                  : Icons.hourglass_top_rounded,
              size: 16,
              color: autorizadoDireto ? colors.success : colors.warning,
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Text(
              autorizadoDireto
                  ? 'Vínculo direto autorizado entre atividades sob sua gestão'
                  : 'Outra unidade: vínculo ficará aguardando confirmação da unidade responsável',
              style: typo.bodySmall.copyWith(
                color: autorizadoDireto
                    ? colors.textPrimary
                    : colors.warningForeground,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightObservacaoField() {
    return TextField(
      controller: _obsCtrl,
      minLines: 1,
      maxLines: 2,
      decoration: const InputDecoration(
        labelText: 'Observação do vínculo (opcional)',
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _buildLightFooter(
    BuildContext context, {
    required bool autorizadoDireto,
    required double horizontalPad,
    required bool isCompactFooter,
  }) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final spacing = context.tfSpacing;

    final primaryLabel = autorizadoDireto
        ? 'Vincular atividade'
        : 'Solicitar confirmação de vínculo';
    final VoidCallback? onConfirm = _selecionada == null
        ? null
        : () => Navigator.of(context).pop(
              TaskApoioVincularResultado(
                taskSelecionada: _selecionada!,
                finalidade: _finalidade,
                autorizadoDireto: autorizadoDireto,
                observacao: _obsCtrl.text.trim().isEmpty
                    ? null
                    : _obsCtrl.text.trim(),
              ),
            );

    if (isCompactFooter) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: spacing.md,
        ),
        color: colors.surfaceSecondary.withValues(alpha: 0.4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: onConfirm,
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.primaryForeground,
                disabledBackgroundColor: colors.disabled,
                disabledForegroundColor: colors.textDisabled,
                shape: RoundedRectangleBorder(
                  borderRadius: TFRadius.borderRadiusSm,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm + spacing.xxs,
                ),
                minimumSize: const Size(double.infinity, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.link_rounded,
                    size: 18,
                    color: onConfirm == null
                        ? colors.textDisabled
                        : colors.primaryForeground,
                  ),
                  SizedBox(width: spacing.sm),
                  Flexible(
                    child: Text(
                      primaryLabel,
                      style: typo.labelMedium.copyWith(
                        color: onConfirm == null
                            ? colors.textDisabled
                            : colors.primaryForeground,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.sm),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.primary,
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.borderDefault),
                shape: RoundedRectangleBorder(
                  borderRadius: TFRadius.borderRadiusSm,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm,
                ),
                minimumSize: const Size(double.infinity, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Cancelar',
                style: typo.labelMedium.copyWith(color: colors.primary),
                textAlign: TextAlign.center,
                softWrap: true,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: spacing.md,
      ),
      color: colors.surfaceSecondary.withValues(alpha: 0.4),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing.sm,
        runSpacing: spacing.sm,
        children: [
          TFButton(
            label: 'Cancelar',
            variant: TFButtonVariant.tertiary,
            onPressed: () => Navigator.of(context).pop(),
          ),
          TFButton(
            label: primaryLabel,
            variant: TFButtonVariant.primary,
            leadingIcon: Icons.link_rounded,
            onPressed: onConfirm,
          ),
        ],
      ),
    );
  }
}
