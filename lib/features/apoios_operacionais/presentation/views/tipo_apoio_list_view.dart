import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';
import '../../data/repositories/supabase_apoios_gateway_repository.dart';
import '../../domain/models/task_apoio_tipo.dart';

/// Tela de cadastro e manutenção de Tipos de Apoio Operacional (`tasks_apoios_tipos`).
class TipoApoioListView extends StatefulWidget {
  final SupabaseApoiosGatewayRepository? repository;

  const TipoApoioListView({super.key, this.repository});

  @override
  State<TipoApoioListView> createState() => _TipoApoioListViewState();
}

class _TipoApoioListViewState extends State<TipoApoioListView> {
  late final SupabaseApoiosGatewayRepository _repo =
      widget.repository ?? SupabaseApoiosGatewayRepository();
  final TextEditingController _buscaCtrl = TextEditingController();

  bool _carregando = true;
  bool _apenasAtivos = false;
  String? _erro;
  List<TaskApoioTipo> _tipos = const [];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final lista = await _repo.listarTodosTipos();
      if (!mounted) return;
      setState(() => _tipos = lista);
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  List<TaskApoioTipo> get _filtrados {
    final termo = _buscaCtrl.text.trim().toLowerCase();
    return _tipos.where((t) {
      if (_apenasAtivos && !t.ativo) return false;
      if (termo.isEmpty) return true;
      return t.nome.toLowerCase().contains(termo) ||
          t.codigo.toLowerCase().contains(termo) ||
          (t.descricao?.toLowerCase().contains(termo) ?? false);
    }).toList();
  }

  bool _isLightThemeOnly(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  Future<void> _abrirFormulario([TaskApoioTipo? existente]) async {
    final useLightEvolution = _isLightThemeOnly(context);
    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => _TipoApoioFormDialog(
        repository: _repo,
        existente: existente,
        ordemSugerida: (_tipos.length + 1) * 10,
        useLightEvolution: useLightEvolution,
      ),
    );

    if (salvo == true && mounted) {
      await _carregar();
    }
  }

  Future<void> _alternarAtivo(TaskApoioTipo tipo) async {
    try {
      await _repo.atualizarTipoApoio(tipo.id, ativo: !tipo.ativo);
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _excluir(TaskApoioTipo tipo) async {
    final useLightEvolution = _isLightThemeOnly(context);
    final colors = context.tfColors;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: useLightEvolution && viewportWidth < 480
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        titleTextStyle: useLightEvolution && viewportWidth < 480
            ? context.tfTypography.sectionTitle.copyWith(
                color: colors.textPrimary,
              )
            : null,
        title: const Text('Excluir Tipo de Apoio'),
        content: SingleChildScrollView(
          child: Text(
            'Deseja excluir "${tipo.nome}"? Caso já esteja em uso por solicitações, recomenda-se apenas inativar.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: useLightEvolution
                ? FilledButton.styleFrom(
                    backgroundColor: colors.danger,
                    foregroundColor: colors.dangerForeground,
                  )
                : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await _repo.excluirTipoApoio(tipo.id);
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final itens = _filtrados;

    if (_isLightThemeOnly(context)) {
      return _buildLightScaffold(context, colors, typo, itens);
    }

    return _buildLegacyScaffold(colors, typo, itens);
  }

  Widget _buildLightScaffold(
    BuildContext context,
    TFSemanticColors colors,
    TFTypography typo,
    List<TaskApoioTipo> itens,
  ) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompact = viewportWidth < 600;
    final isDesktop = viewportWidth >= 1024;
    final horizontalPadding = isCompact ? 12.0 : (isDesktop ? 24.0 : 16.0);

    final double? toolbarHeight;
    if (isCompact) {
      toolbarHeight = textScale >= 1.8
          ? 88.0
          : (textScale > 1.3 ? 76.0 : null);
    } else {
      toolbarHeight = textScale > 1.3 ? 68.0 : null;
    }

    final titleStyle = isCompact
        ? typo.sectionTitle.copyWith(
            fontSize: viewportWidth < 360 ? 15 : 16,
            color: Colors.white,
            fontWeight: FontWeight.w600,
            height: 1.2,
          )
        : (textScale > 1.3 && !isDesktop
            ? typo.pageTitle.copyWith(
                fontSize: 18,
                color: Colors.white,
              )
            : typo.pageTitle.copyWith(color: Colors.white));

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor:
            Theme.of(context).appBarTheme.backgroundColor ??
            TFPrimitiveColors.navy800,
        foregroundColor:
            Theme.of(context).appBarTheme.foregroundColor ?? Colors.white,
        toolbarHeight: toolbarHeight,
        titleSpacing: isCompact ? 12 : null,
        title: Text(
          'Tipos de Apoio',
          maxLines: isCompact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: titleStyle,
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
          ),
          if (!isCompact)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _buildLightNovoTipoButton(
                colors,
                typo,
                compact: false,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildLightToolbar(
            colors: colors,
            typo: typo,
            itensCount: itens.length,
            totalCount: _tipos.length,
            isCompact: isCompact,
            isDesktop: isDesktop,
            horizontalPadding: horizontalPadding,
          ),
          Expanded(
            child: _carregando
                ? _buildLightLoadingState(colors, typo)
                : _erro != null
                    ? _buildLightErrorState(colors, typo)
                    : itens.isEmpty
                        ? _buildLightEmptyState(colors, typo)
                        : _buildLightList(
                            itens: itens,
                            colors: colors,
                            typo: typo,
                            isCompact: isCompact,
                            horizontalPadding: horizontalPadding,
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightToolbar({
    required TFSemanticColors colors,
    required TFTypography typo,
    required int itensCount,
    required int totalCount,
    required bool isCompact,
    required bool isDesktop,
    required double horizontalPadding,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              isCompact ? 10 : 12,
              horizontalPadding,
              isCompact ? 10 : 12,
            ),
            child: isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLightSearchField(colors, typo),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildLightFilterChip(
                            colors,
                            typo,
                            compact: true,
                          ),
                          _buildLightNovoTipoButton(
                            colors,
                            typo,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: isDesktop ? 380 : 320,
                          child: _buildLightSearchField(colors, typo),
                        ),
                        _buildLightFilterChip(
                          colors,
                          typo,
                          compact: false,
                        ),
                        if (!_carregando && _erro == null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: TFPrimitiveColors.navy50,
                              borderRadius: TFRadius.borderRadiusXs,
                              border: Border.all(
                                color: TFPrimitiveColors.navy100,
                              ),
                            ),
                            child: Text(
                              '$itensCount de $totalCount',
                              style: typo.labelSmall.copyWith(
                                color: TFPrimitiveColors.navy800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildLightSearchField(
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return TextField(
      controller: _buscaCtrl,
      onChanged: (_) => setState(() {}),
      style: typo.bodyMedium.copyWith(color: colors.textPrimary),
      decoration: InputDecoration(
        hintText: 'Buscar por nome, código ou descrição...',
        hintStyle: typo.bodyMedium.copyWith(color: colors.textSecondary),
        prefixIcon: Icon(Icons.search, size: 18, color: colors.textSecondary),
        filled: true,
        fillColor: colors.background,
        border: OutlineInputBorder(
          borderRadius: TFRadius.borderRadiusSm,
          borderSide: BorderSide(color: colors.borderDefault),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: TFRadius.borderRadiusSm,
          borderSide: BorderSide(color: colors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: TFRadius.borderRadiusSm,
          borderSide: BorderSide(color: colors.borderFocus, width: 2),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        suffixIcon: _buscaCtrl.text.isNotEmpty
            ? IconButton(
                tooltip: 'Limpar busca',
                icon: const Icon(Icons.clear, size: 16),
                onPressed: () {
                  _buscaCtrl.clear();
                  setState(() {});
                },
              )
            : null,
      ),
    );
  }

  Widget _buildLightFilterChip(
    TFSemanticColors colors,
    TFTypography typo, {
    required bool compact,
  }) {
    return FilterChip(
      label: const Text('Apenas ativos', softWrap: true),
      selected: _apenasAtivos,
      onSelected: (v) => setState(() => _apenasAtivos = v),
      selectedColor: TFPrimitiveColors.navy100,
      checkmarkColor: TFPrimitiveColors.navy800,
      backgroundColor: colors.background,
      side: BorderSide(
        color: _apenasAtivos
            ? TFPrimitiveColors.navy800
            : colors.borderDefault,
      ),
      labelStyle: (compact ? typo.labelMedium : typo.labelLarge).copyWith(
        color: _apenasAtivos
            ? TFPrimitiveColors.navy800
            : colors.textPrimary,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: 6,
      ),
      labelPadding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6),
    );
  }

  Widget _buildLightNovoTipoButton(
    TFSemanticColors colors,
    TFTypography typo, {
    required bool compact,
  }) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.primaryForeground,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          vertical: compact ? 10 : 12,
        ),
        textStyle: compact ? typo.labelMedium : typo.labelLarge,
      ),
      onPressed: () => _abrirFormulario(),
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Novo Tipo', softWrap: true),
    );
  }

  Widget _buildLightLoadingState(
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: colors.primary),
            const SizedBox(height: 12),
            Text(
              'Carregando tipos de apoio...',
              textAlign: TextAlign.center,
              style: typo.bodyMedium.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightErrorState(
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TFCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 32, color: colors.danger),
                const SizedBox(height: 12),
                Text(
                  _erro!,
                  textAlign: TextAlign.center,
                  style: typo.bodyMedium.copyWith(color: colors.textPrimary),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _carregar,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLightEmptyState(
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.handshake_outlined,
                size: 36,
                color: colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhum tipo de apoio encontrado.',
                textAlign: TextAlign.center,
                style: typo.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLightList({
    required List<TaskApoioTipo> itens,
    required TFSemanticColors colors,
    required TFTypography typo,
    required bool isCompact,
    required double horizontalPadding,
  }) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: isCompact ? 12 : 16,
      ),
      itemCount: itens.length,
      separatorBuilder: (_, _) => SizedBox(height: isCompact ? 10 : 8),
      itemBuilder: (ctx, idx) {
        final t = itens[idx];
        final card = isCompact
            ? _buildLightCompactCard(t, colors, typo)
            : _buildLightWideCard(t, colors, typo);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: SizedBox(
              width: double.infinity,
              child: card,
            ),
          ),
        );
      },
    );
  }

  Widget _buildLightCodigoBadge(
    TaskApoioTipo tipo,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    final Color bg = tipo.ativo
        ? TFPrimitiveColors.navy50
        : colors.surfaceSecondary;
    final Color fg = tipo.ativo
        ? TFPrimitiveColors.navy800
        : colors.textSecondary;
    final Color border = tipo.ativo
        ? TFPrimitiveColors.navy100
        : colors.borderDefault;

    return Semantics(
      label: 'Código: ${tipo.codigo}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(color: border),
        ),
        child: Text(
          tipo.codigo,
          softWrap: true,
          style: typo.labelSmall.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  Widget _buildLightItemActions(
    TaskApoioTipo t,
    TFSemanticColors colors,
  ) {
    return Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        IconButton(
          tooltip: t.ativo ? 'Inativar' : 'Ativar',
          icon: Icon(
            t.ativo ? Icons.toggle_on : Icons.toggle_off_outlined,
            color: t.ativo ? colors.success : colors.textSecondary,
          ),
          onPressed: () => _alternarAtivo(t),
        ),
        IconButton(
          tooltip: 'Editar',
          icon: const Icon(
            Icons.edit_outlined,
            color: TFPrimitiveColors.navy800,
          ),
          onPressed: () => _abrirFormulario(t),
        ),
        IconButton(
          tooltip: 'Excluir',
          icon: Icon(
            Icons.delete_outline,
            color: colors.danger,
          ),
          onPressed: () => _excluir(t),
        ),
      ],
    );
  }

  Widget _buildLightCompactCard(
    TaskApoioTipo t,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return TFCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: t.ativo
                      ? TFPrimitiveColors.navy50
                      : colors.surfaceSecondary,
                  borderRadius: TFRadius.borderRadiusSm,
                  border: Border.all(
                    color: t.ativo
                        ? TFPrimitiveColors.navy100
                        : colors.borderSubtle,
                  ),
                ),
                child: Icon(
                  Icons.handshake_outlined,
                  size: 18,
                  color: t.ativo
                      ? TFPrimitiveColors.navy800
                      : colors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.nome,
                  softWrap: true,
                  style: typo.cardTitle.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildLightCodigoBadge(t, colors, typo),
              TFStatusBadge(
                label: t.ativo ? 'Ativo' : 'Inativo',
                severity: t.ativo
                    ? TFStatusSeverity.success
                    : TFStatusSeverity.warning,
                compact: true,
              ),
            ],
          ),
          if (t.descricao != null && t.descricao!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              t.descricao!,
              softWrap: true,
              style: typo.bodySmall.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: colors.borderSubtle),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Ordem ${t.ordem}',
                  softWrap: true,
                  style: typo.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                _buildLightItemActions(t, colors),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightWideCard(
    TaskApoioTipo t,
    TFSemanticColors colors,
    TFTypography typo,
  ) {
    return TFCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: t.ativo
                  ? TFPrimitiveColors.navy50
                  : colors.surfaceSecondary,
              borderRadius: TFRadius.borderRadiusSm,
              border: Border.all(
                color: t.ativo
                    ? TFPrimitiveColors.navy100
                    : colors.borderSubtle,
              ),
            ),
            child: Icon(
              Icons.handshake_outlined,
              size: 20,
              color: t.ativo
                  ? TFPrimitiveColors.navy800
                  : colors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      t.nome,
                      softWrap: true,
                      style: typo.cardTitle.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    _buildLightCodigoBadge(t, colors, typo),
                    TFStatusBadge(
                      label: t.ativo ? 'Ativo' : 'Inativo',
                      severity: t.ativo
                          ? TFStatusSeverity.success
                          : TFStatusSeverity.warning,
                      compact: true,
                    ),
                  ],
                ),
                if (t.descricao != null && t.descricao!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    t.descricao!,
                    softWrap: true,
                    style: typo.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildLightItemActions(t, colors),
        ],
      ),
    );
  }

  Widget _buildLegacyScaffold(
    TFSemanticColors colors,
    TFTypography typo,
    List<TaskApoioTipo> itens,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tipos de Apoio'),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _abrirFormulario(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Novo Tipo'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 340,
                  child: TextField(
                    controller: _buscaCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Buscar por nome, código ou descrição...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixIcon: _buscaCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _buscaCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                FilterChip(
                  label: const Text('Apenas ativos'),
                  selected: _apenasAtivos,
                  onSelected: (v) => setState(() => _apenasAtivos = v),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_erro!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _carregar,
                                child: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : itens.isEmpty
                        ? Center(
                            child: Text(
                              'Nenhum tipo de apoio encontrado.',
                              style: typo.bodyMedium.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: itens.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (ctx, idx) {
                              final t = itens[idx];
                              return TFCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.handshake_outlined,
                                      color: t.ativo
                                          ? colors.primary
                                          : colors.textSecondary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                t.nome,
                                                style: typo.bodyMedium.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              TFStatusBadge(
                                                label: t.codigo,
                                                severity:
                                                    TFStatusSeverity.neutral,
                                                compact: true,
                                              ),
                                              TFStatusBadge(
                                                label: t.ativo
                                                    ? 'Ativo'
                                                    : 'Inativo',
                                                severity: t.ativo
                                                    ? TFStatusSeverity.success
                                                    : TFStatusSeverity.warning,
                                                compact: true,
                                              ),
                                            ],
                                          ),
                                          if (t.descricao != null &&
                                              t.descricao!.trim().isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              t.descricao!,
                                              style: typo.bodySmall.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: t.ativo ? 'Inativar' : 'Ativar',
                                      icon: Icon(
                                        t.ativo
                                            ? Icons.toggle_on
                                            : Icons.toggle_off_outlined,
                                        color: t.ativo
                                            ? colors.success
                                            : colors.textSecondary,
                                      ),
                                      onPressed: () => _alternarAtivo(t),
                                    ),
                                    IconButton(
                                      tooltip: 'Editar',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => _abrirFormulario(t),
                                    ),
                                    IconButton(
                                      tooltip: 'Excluir',
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: colors.danger,
                                      ),
                                      onPressed: () => _excluir(t),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo stateful dedicado para o formulário de criação/edição de Tipo de Apoio.
/// Mantém os [TextEditingController]s vivos até o término da transição de saída da rota.
class _TipoApoioFormDialog extends StatefulWidget {
  final SupabaseApoiosGatewayRepository repository;
  final TaskApoioTipo? existente;
  final int ordemSugerida;
  final bool useLightEvolution;

  const _TipoApoioFormDialog({
    required this.repository,
    required this.existente,
    required this.ordemSugerida,
    required this.useLightEvolution,
  });

  @override
  State<_TipoApoioFormDialog> createState() => _TipoApoioFormDialogState();
}

class _TipoApoioFormDialogState extends State<_TipoApoioFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _codigoCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _ordemCtrl;

  late bool _ativo;
  late bool _codigoEditadoManual;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final existente = widget.existente;
    _nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    _codigoCtrl = TextEditingController(text: existente?.codigo ?? '');
    _descCtrl = TextEditingController(text: existente?.descricao ?? '');
    _ordemCtrl = TextEditingController(
      text: (existente?.ordem ?? widget.ordemSugerida).toString(),
    );
    _ativo = existente?.ativo ?? true;
    _codigoEditadoManual = existente != null;
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _codigoCtrl.dispose();
    _descCtrl.dispose();
    _ordemCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _salvando = true);
    try {
      final ordem = int.tryParse(_ordemCtrl.text.trim()) ?? 0;
      final existente = widget.existente;
      if (existente == null) {
        await widget.repository.criarTipoApoio(
          codigo: _codigoCtrl.text.trim(),
          nome: _nomeCtrl.text.trim(),
          descricao: _descCtrl.text.trim(),
          ordem: ordem,
          ativo: _ativo,
        );
      } else {
        await widget.repository.atualizarTipoApoio(
          existente.id,
          codigo: _codigoCtrl.text.trim(),
          nome: _nomeCtrl.text.trim(),
          descricao: _descCtrl.text.trim(),
          ordem: ordem,
          ativo: _ativo,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existente = widget.existente;
    final colors = context.tfColors;
    final typo = context.tfTypography;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompactLight = widget.useLightEvolution && viewportWidth < 480;

    return AlertDialog(
      insetPadding: isCompactLight
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      titleTextStyle: isCompactLight
          ? typo.sectionTitle.copyWith(color: colors.textPrimary)
          : null,
      titlePadding: isCompactLight
          ? const EdgeInsets.fromLTRB(20, 18, 20, 8)
          : null,
      contentPadding: isCompactLight
          ? const EdgeInsets.fromLTRB(20, 8, 20, 8)
          : null,
      actionsPadding: isCompactLight
          ? const EdgeInsets.fromLTRB(16, 4, 16, 12)
          : null,
      title: Text(
        existente == null ? 'Novo Tipo de Apoio' : 'Editar Tipo de Apoio',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stackOrdemAtivo = widget.useLightEvolution &&
                    (constraints.maxWidth < 320 || textScale >= 1.5);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _nomeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nome *',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        if (!_codigoEditadoManual) {
                          _codigoCtrl.text = v
                              .trim()
                              .toUpperCase()
                              .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
                              .replaceAll(RegExp(r'^_+|_+$'), '');
                        }
                      },
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Informe o nome do tipo de apoio'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codigoCtrl,
                      decoration: InputDecoration(
                        labelText: 'Código *',
                        helperText: 'Ex.: APOIO_TECNICO, FROTA_VEICULOS',
                        helperMaxLines: widget.useLightEvolution ? 2 : null,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) => _codigoEditadoManual = true,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Informe o código identificador'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descrição',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (stackOrdemAtivo) ...[
                      TextFormField(
                        controller: _ordemCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Ordem',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Ativo'),
                        value: _ativo,
                        onChanged: (v) => setState(() => _ativo = v),
                      ),
                    ] else
                      Row(
                        children: [
                          SizedBox(
                            width: 120,
                            child: TextFormField(
                              controller: _ordemCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Ordem',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Ativo'),
                              value: _ativo,
                              onChanged: (v) => setState(() => _ativo = v),
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

