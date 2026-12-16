import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/frota.dart';
import '../models/regional.dart';
import '../models/divisao.dart';
import '../models/segmento.dart';
import '../services/frota_service.dart';
import '../services/regional_service.dart';
import '../services/divisao_service.dart';
import '../services/segmento_service.dart';
import 'frota_form_dialog.dart';
import 'multi_select_filter_dialog.dart';

class FrotaListView extends StatefulWidget {
  const FrotaListView({super.key});

  @override
  State<FrotaListView> createState() => _FrotaListViewState();
}

class _FrotaListViewState extends State<FrotaListView> {
  FrotaService? _frotaServiceInstance;
  RegionalService? _regionalServiceInstance;
  DivisaoService? _divisaoServiceInstance;
  SegmentoService? _segmentoServiceInstance;
  FrotaService get _frotaService => _frotaServiceInstance ??= FrotaService();
  RegionalService get _regionalService =>
      _regionalServiceInstance ??= RegionalService();
  DivisaoService get _divisaoService =>
      _divisaoServiceInstance ??= DivisaoService();
  SegmentoService get _segmentoService =>
      _segmentoServiceInstance ??= SegmentoService();

  List<Frota> _frotas = [];
  List<Frota> _filteredFrotas = [];
  bool _isLoading = true;
  int _loadSeq = 0;
  bool _mutacaoEmAndamento = false;
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 1;
  final int _itemsPerPage = 10;

  List<Regional> _regionais = [];
  List<Divisao> _divisoes = [];
  List<Segmento> _segmentos = [];

  // Filtros multiescolha por coluna
  Set<String> _selectedTipos = {};
  Set<String> _selectedMarcas = {};
  Set<String> _selectedPropriedades = {};
  Set<String> _selectedRegionais = {};
  Set<String> _selectedDivisoes = {};
  Set<String> _selectedSegmentos = {};

  bool get _hasActiveFilters =>
      _selectedTipos.isNotEmpty ||
      _selectedMarcas.isNotEmpty ||
      _selectedPropriedades.isNotEmpty ||
      _selectedRegionais.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  void _clearAllFilters() {
    setState(() {
      _selectedTipos.clear();
      _selectedMarcas.clear();
      _selectedPropriedades.clear();
      _selectedRegionais.clear();
      _selectedDivisoes.clear();
      _selectedSegmentos.clear();
      _searchController.clear();
      _currentPage = 1;
      _filteredFrotas = _applyFilter(_frotas);
    });
  }

  List<String> _getUniquePropriedades() {
    return _frotas
        .where((f) => f.ativo)
        .map((f) => Frota.getPropriedadeLabel(f.propriedade))
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    return _frotas
        .where((f) => f.ativo)
        .map((f) => _getTipoVeiculoLabel(f.tipoVeiculo))
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueMarcas() {
    return _frotas
        .where((f) => f.ativo && f.marca != null && f.marca!.trim().isNotEmpty)
        .map((f) => f.marca!.trim())
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueRegionais() {
    return _frotas
        .where((f) => f.ativo)
        .map((f) => _getRegionalNome(f.regionalId))
        .where((r) => r.isNotEmpty && r != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueDivisoes() {
    return _frotas
        .where((f) => f.ativo)
        .map((f) => _getDivisaoNome(f.divisaoId))
        .where((d) => d.isNotEmpty && d != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueSegmentos() {
    return _frotas
        .where((f) => f.ativo)
        .map((f) => _getSegmentoNome(f.segmentoId))
        .where((s) => s.isNotEmpty && s != '-')
        .toSet()
        .toList()
      ..sort();
  }

  @override
  void initState() {
    super.initState();
    _loadFrotas();
    _loadDependencies();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFrotas() async {
    final seq = ++_loadSeq;
    setState(() => _isLoading = true);

    try {
      final frotas = await _frotaService.getAllFrotas();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _frotas = frotas;
        _filteredFrotas = _applyFilter(frotas);
        _isLoading = false;
        _currentPage = 1;
      });
    } catch (e) {
      debugPrint('Erro ao carregar frota: $e');
      if (!mounted || seq != _loadSeq) return;
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _loadSeq) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar a frota.'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }
  }

  Future<void> _loadDependencies() async {
    try {
      final results = await Future.wait([
        _regionalService.getAllRegionais(),
        _divisaoService.getAllDivisoes(),
        _segmentoService.getAllSegmentos(),
      ]);
      if (mounted) {
        setState(() {
          _regionais = results[0] as List<Regional>;
          _divisoes = results[1] as List<Divisao>;
          _segmentos = results[2] as List<Segmento>;
        });
      }
    } catch (_) {}
  }

  List<Frota> _applyFilter(List<Frota> list) {
    final query = _searchController.text.toLowerCase().trim();
    final ativos = list.where((f) => f.ativo).toList();

    return ativos.where((frota) {
      final regionalNome = _getRegionalNome(frota.regionalId);
      final divisaoNome = _getDivisaoNome(frota.divisaoId);
      final segmentoNome = _getSegmentoNome(frota.segmentoId);
      final tipoLabel = _getTipoVeiculoLabel(frota.tipoVeiculo);
      final marcaStr = frota.marca?.trim() ?? '';
      final propLabel = Frota.getPropriedadeLabel(frota.propriedade);

      // Filtros multiescolha
      if (_selectedTipos.isNotEmpty && !_selectedTipos.contains(tipoLabel)) {
        return false;
      }
      if (_selectedMarcas.isNotEmpty && !_selectedMarcas.contains(marcaStr)) {
        return false;
      }
      if (_selectedPropriedades.isNotEmpty && !_selectedPropriedades.contains(propLabel)) {
        return false;
      }
      if (_selectedRegionais.isNotEmpty && !_selectedRegionais.contains(regionalNome)) {
        return false;
      }
      if (_selectedDivisoes.isNotEmpty && !_selectedDivisoes.contains(divisaoNome)) {
        return false;
      }
      if (_selectedSegmentos.isNotEmpty && !_selectedSegmentos.contains(segmentoNome)) {
        return false;
      }

      // Busca geral por texto
      if (query.isNotEmpty) {
        final matchesQuery = frota.nome.toLowerCase().contains(query) ||
            marcaStr.toLowerCase().contains(query) ||
            frota.placa.toLowerCase().contains(query) ||
            tipoLabel.toLowerCase().contains(query) ||
            propLabel.toLowerCase().contains(query) ||
            regionalNome.toLowerCase().contains(query) ||
            divisaoNome.toLowerCase().contains(query) ||
            segmentoNome.toLowerCase().contains(query);
        if (!matchesQuery) return false;
      }

      return true;
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _currentPage = 1;
      _filteredFrotas = _applyFilter(_frotas);
    });
  }

  String _getRegionalNome(String? id) {
    if (id == null) return '-';
    return _regionais.cast<Regional?>().firstWhere(
      (r) => r?.id == id,
      orElse: () => null,
    )?.regional ?? '-';
  }

  String _getDivisaoNome(String? id) {
    if (id == null) return '-';
    return _divisoes.cast<Divisao?>().firstWhere(
      (d) => d?.id == id,
      orElse: () => null,
    )?.divisao ?? '-';
  }

  String _getSegmentoNome(String? id) {
    if (id == null) return '-';
    return _segmentos.cast<Segmento?>().firstWhere(
      (s) => s?.id == id,
      orElse: () => null,
    )?.segmento ?? '-';
  }

  String _getTipoVeiculoLabel(String tipo) {
    switch (tipo) {
      case 'CARRO_LEVE':
        return 'Carro Leve';
      case 'MUNCK':
        return 'Munck';
      case 'TRATOR':
        return 'Trator';
      case 'CAMINHAO':
        return 'Caminhão';
      case 'PICKUP':
        return 'Pickup';
      case 'VAN':
        return 'Van';
      case 'MOTO':
        return 'Moto';
      case 'ONIBUS':
        return 'Ônibus';
      case 'OUTRO':
        return 'Outro';
      default:
        return tipo;
    }
  }

  List<Frota> get _paginatedFrotas {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    if (startIndex >= _filteredFrotas.length) return [];
    final endIndex = (startIndex + _itemsPerPage < _filteredFrotas.length)
        ? startIndex + _itemsPerPage
        : _filteredFrotas.length;
    return _filteredFrotas.sublist(startIndex, endIndex);
  }

  int get _totalPages => (_filteredFrotas.length / _itemsPerPage).ceil().clamp(1, 9999);

  Future<void> _createFrota() async {
    final result = await showDialog<Frota>(
      context: context,
      builder: (context) => const FrotaFormDialog(),
    );

    if (result != null) {
      try {
        await _frotaService.createFrota(result);
        await _loadFrotas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Frota criada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao criar frota: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _duplicateFrota(Frota frota) async {
    final duplicated = frota.copyWith(
      id: '',
      nome: '${frota.nome} (Cópia)',
      placa: '${frota.placa}-CP',
    );

    final result = await showDialog<Frota>(
      context: context,
      builder: (context) => FrotaFormDialog(frota: duplicated),
    );

    if (result != null) {
      try {
        await _frotaService.createFrota(result);
        await _loadFrotas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Frota duplicada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao duplicar frota: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _editFrota(Frota frota) async {
    final result = await showDialog<Frota>(
      context: context,
      builder: (context) => FrotaFormDialog(frota: frota),
    );

    if (result != null) {
      try {
        await _frotaService.updateFrota(frota.id, result);
        await _loadFrotas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Frota atualizada com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao atualizar frota: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  bool _isClaroTheme(BuildContext context) {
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

  bool _useCompactClaroLayout(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final viewportWidth = mediaQuery.size.width;
    final viewportHeight = mediaQuery.size.height;
    final textScale = mediaQuery.textScaler.scale(14.0) / 14.0;
    return viewportWidth < TFBreakpoints.sm ||
        viewportHeight < 600 ||
        textScale > 1.25;
  }

  Future<bool> _showClaroCompactDeleteConfirmDialog(Frota frota) async {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final screenHeight = MediaQuery.of(context).size.height;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.md,
        ),
        elevation: 0,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: 420.0,
            maxHeight: screenHeight * 0.88,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: TFRadius.borderRadiusLg,
            border: Border.all(color: colors.borderDefault),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  spacing.md,
                  spacing.md,
                  spacing.sm,
                  spacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.all(spacing.xs),
                      decoration: BoxDecoration(
                        color: colors.danger.withValues(alpha: 0.12),
                        borderRadius: TFRadius.borderRadiusMd,
                      ),
                      child: Icon(
                        TFIcons.delete,
                        size: 20,
                        color: colors.danger,
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        'Confirmar Exclusão',
                        softWrap: true,
                        style: typography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TFIconButton(
                      icon: TFIcons.close,
                      tooltip: 'Fechar',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(spacing.md),
                  child: Text(
                    'Deseja realmente excluir a frota "${frota.nome}"?\n\n'
                    'Placa: ${frota.placa}\n'
                    'Tipo: ${_getTipoVeiculoLabel(frota.tipoVeiculo)}',
                    softWrap: true,
                    style: typography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: colors.borderSubtle),
              Container(
                padding: EdgeInsets.all(spacing.md),
                color: colors.surfaceSecondary.withValues(alpha: 0.4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TFButton(
                      label: 'Cancelar',
                      variant: TFButtonVariant.secondary,
                      fullWidth: true,
                      allowMultiline: true,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                    SizedBox(height: spacing.sm),
                    TFButton(
                      label: 'Excluir',
                      variant: TFButtonVariant.danger,
                      fullWidth: true,
                      allowMultiline: true,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteFrota(Frota frota) async {
    final confirmed = _isClaroTheme(context) && _useCompactClaroLayout(context)
        ? await _showClaroCompactDeleteConfirmDialog(frota)
        : await TFModalDialog.confirm(
            context: context,
            title: 'Confirmar Exclusão',
            message: 'Deseja realmente excluir a frota "${frota.nome}"?\n\n'
                'Placa: ${frota.placa}\n'
                'Tipo: ${_getTipoVeiculoLabel(frota.tipoVeiculo)}',
            confirmLabel: 'Excluir',
            isDestructive: true,
          );

    if (confirmed == true) {
      if (_mutacaoEmAndamento) return;
      _mutacaoEmAndamento = true;
      try {
        await _frotaService.deleteFrota(frota.id);
        if (!mounted) return;
        await _loadFrotas();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Frota excluída com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erro ao excluir frota: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível excluir a frota.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        _mutacaoEmAndamento = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isClaroTheme(context)) {
      return _buildClaroScaffold(context);
    }
    return _buildLegacyScaffold(context);
  }

  Widget _buildClaroScaffold(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final mediaQuery = MediaQuery.of(context);
    final viewportWidth = mediaQuery.size.width;
    final viewportHeight = mediaQuery.size.height;
    final textScale = mediaQuery.textScaler.scale(14.0) / 14.0;
    final useCompactLayout = _useCompactClaroLayout(context);
    final useDesktopTable = viewportWidth >= TFBreakpoints.md &&
        viewportHeight >= 600 &&
        textScale < 1.4;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: useCompactLayout
            ? _buildClaroCompactScrollBody(context)
            : Padding(
                padding: EdgeInsets.all(spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildClaroHeader(context, isCompact: false),
                    SizedBox(height: spacing.md),
                    _buildClaroSearchAndFilters(context, isCompact: false),
                    SizedBox(height: spacing.md),
                    Expanded(
                      child: _buildClaroDesktopContent(
                        context,
                        useDesktopTable: useDesktopTable,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildClaroCompactScrollBody(BuildContext context) {
    final spacing = context.tfSpacing;
    final horizontalPadding = spacing.md;
    final items = _paginatedFrotas;

    return CustomScrollView(
      key: const ValueKey('frota_claro_scroll_view'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            spacing.md,
            horizontalPadding,
            spacing.sm,
          ),
          sliver: SliverToBoxAdapter(
            child: _buildClaroHeader(context, isCompact: true),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          sliver: SliverToBoxAdapter(
            child: _buildClaroSearchAndFilters(context, isCompact: true),
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: spacing.md)),
        if (_isLoading)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            sliver: const SliverToBoxAdapter(
              child: TFLoading(
                mode: TFLoadingMode.section,
                message: 'Carregando frota...',
              ),
            ),
          )
        else if (_filteredFrotas.isEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              spacing.lg,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildClaroEmptyState(context, isCompact: true),
            ),
          )
        else ...[
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
              itemBuilder: (context, index) => _buildClaroCard(
                context,
                items[index],
              ),
            ),
          ),
          if (_totalPages > 1)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                spacing.md,
                horizontalPadding,
                spacing.lg,
              ),
              sliver: SliverToBoxAdapter(
                child: _buildClaroPagination(context, isCompact: true),
              ),
            )
          else
            SliverToBoxAdapter(child: SizedBox(height: spacing.lg)),
        ],
      ],
    );
  }

  Widget _buildClaroDesktopContent(
    BuildContext context, {
    required bool useDesktopTable,
  }) {
    final spacing = context.tfSpacing;

    if (_isLoading) {
      return const Center(
        child: TFLoading(
          mode: TFLoadingMode.section,
          message: 'Carregando frota...',
        ),
      );
    }

    if (_filteredFrotas.isEmpty) {
      return _buildClaroEmptyState(context, isCompact: false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: useDesktopTable
              ? _buildClaroTableView(context)
              : _buildClaroCardsList(context),
        ),
        if (_totalPages > 1) ...[
          SizedBox(height: spacing.sm),
          _buildClaroPagination(context, isCompact: false),
        ],
      ],
    );
  }

  Widget _buildClaroHeader(BuildContext context, {required bool isCompact}) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final backButton = TFIconButton(
      icon: Icons.arrow_back_rounded,
      tooltip: 'Voltar',
      variant: TFIconButtonVariant.subtle,
      onPressed: () => Navigator.of(context).maybePop(),
    );

    final refreshButton = TFIconButton(
      icon: TFIcons.refresh,
      tooltip: 'Atualizar',
      variant: TFIconButtonVariant.standard,
      onPressed: _loadFrotas,
    );

    final createButton = TFButton(
      label: 'Nova Frota',
      leadingIcon: TFIcons.add,
      fullWidth: isCompact,
      allowMultiline: true,
      onPressed: _createFrota,
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              backButton,
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  'Frota',
                  softWrap: true,
                  style: typography.pageTitle.copyWith(
                    fontSize: 20,
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              refreshButton,
            ],
          ),
          SizedBox(height: spacing.xs),
          Text(
            'Cadastro e gestão patrimonial de veículos e equipamentos',
            softWrap: true,
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.35,
            ),
          ),
          SizedBox(height: spacing.sm),
          createButton,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        backButton,
        SizedBox(width: spacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Frota',
                softWrap: true,
                style: typography.pageTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: spacing.xxs),
              Text(
                'Cadastro e gestão patrimonial de veículos e equipamentos',
                softWrap: true,
                style: typography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: spacing.md),
        refreshButton,
        SizedBox(width: spacing.sm),
        createButton,
      ],
    );
  }

  String _formatClaroQuantityLabel() {
    final totalAtivos = _frotas.where((f) => f.ativo).length;
    final filteredCount = _filteredFrotas.length;
    if (_hasActiveFilters) {
      final totalNoun = totalAtivos == 1 ? 'veículo' : 'veículos';
      return '$filteredCount de $totalAtivos $totalNoun';
    }
    final noun = filteredCount == 1 ? 'veículo' : 'veículos';
    return '$filteredCount $noun';
  }

  Widget _buildClaroSearchAndFilters(
    BuildContext context, {
    required bool isCompact,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final searchField = TFTextField(
      controller: _searchController,
      hint: 'Buscar por nome, marca, placa, tipo ou regional...',
      prefixIcon: Icon(TFIcons.search, color: colors.textSecondary),
      suffixIcon: _searchController.text.isNotEmpty
          ? IconButton(
              tooltip: 'Limpar busca',
              icon: Icon(TFIcons.clear, size: 18, color: colors.textSecondary),
              onPressed: () => _searchController.clear(),
            )
          : null,
    );

    final clearFiltersButton = TFButton(
      label: 'Limpar Filtros',
      variant: TFButtonVariant.secondary,
      size: isCompact ? TFButtonSize.small : TFButtonSize.medium,
      leadingIcon: Icons.filter_alt_off,
      allowMultiline: true,
      onPressed: _clearAllFilters,
    );

    final quantityBadge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Text(
        _isLoading ? 'Carregando...' : _formatClaroQuantityLabel(),
        softWrap: true,
        style: typography.labelMedium.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    final filterChips = <Widget>[
      _buildClaroFilterChip(
        context: context,
        label: 'Tipo de Veículo',
        selectedValues: _selectedTipos,
        options: _getUniqueTipos(),
        onChanged: (values) {
          setState(() {
            _selectedTipos = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
      _buildClaroFilterChip(
        context: context,
        label: 'Marca / Modelo',
        selectedValues: _selectedMarcas,
        options: _getUniqueMarcas(),
        onChanged: (values) {
          setState(() {
            _selectedMarcas = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
      _buildClaroFilterChip(
        context: context,
        label: 'Propriedade',
        selectedValues: _selectedPropriedades,
        options: _getUniquePropriedades(),
        onChanged: (values) {
          setState(() {
            _selectedPropriedades = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
      _buildClaroFilterChip(
        context: context,
        label: 'Regional',
        selectedValues: _selectedRegionais,
        options: _getUniqueRegionais(),
        onChanged: (values) {
          setState(() {
            _selectedRegionais = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
      _buildClaroFilterChip(
        context: context,
        label: 'Divisão',
        selectedValues: _selectedDivisoes,
        options: _getUniqueDivisoes(),
        onChanged: (values) {
          setState(() {
            _selectedDivisoes = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
      _buildClaroFilterChip(
        context: context,
        label: 'Segmento',
        selectedValues: _selectedSegmentos,
        options: _getUniqueSegmentos(),
        onChanged: (values) {
          setState(() {
            _selectedSegmentos = values;
            _currentPage = 1;
            _filteredFrotas = _applyFilter(_frotas);
          });
        },
      ),
    ];

    return Container(
      key: const ValueKey('frota_claro_toolbar'),
      padding: EdgeInsets.all(isCompact ? spacing.sm : spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCompact) ...[
            searchField,
            SizedBox(height: spacing.sm),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing.sm,
              runSpacing: spacing.xs,
              children: [
                quantityBadge,
                if (_hasActiveFilters) clearFiltersButton,
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: searchField),
                SizedBox(width: spacing.sm),
                quantityBadge,
                if (_hasActiveFilters) ...[
                  SizedBox(width: spacing.sm),
                  clearFiltersButton,
                ],
              ],
            ),
          ],
          SizedBox(height: spacing.sm),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: filterChips,
          ),
        ],
      ),
    );
  }

  Widget _buildClaroFilterChip({
    required BuildContext context,
    required String label,
    required Set<String> selectedValues,
    required List<String> options,
    required ValueChanged<Set<String>> onChanged,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final hasSelection = selectedValues.isNotEmpty;
    final displayLabel = !hasSelection
        ? label
        : selectedValues.length == 1
            ? '$label: ${selectedValues.first}'
            : '$label (${selectedValues.length})';

    return Semantics(
      button: true,
      label: 'Filtro $displayLabel',
      child: Material(
        color: hasSelection
            ? colors.primary.withValues(alpha: 0.08)
            : colors.surfaceSecondary.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: TFRadius.borderRadiusSm,
          side: BorderSide(
            color: hasSelection ? colors.primary : colors.borderDefault,
            width: hasSelection ? 1.4 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => MultiSelectFilterDialog(
                title: label,
                options: options,
                selectedValues: selectedValues,
                onSelectionChanged: onChanged,
                searchHint: 'Pesquisar $label...',
                responsiveActions: true,
              ),
            );
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      displayLabel,
                      softWrap: true,
                      style: typography.bodySmall.copyWith(
                        color: hasSelection
                            ? colors.primaryPressed
                            : colors.textPrimary,
                        fontWeight:
                            hasSelection ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  SizedBox(width: spacing.xs),
                  if (hasSelection)
                    Tooltip(
                      message: 'Limpar filtro $label',
                      child: InkWell(
                        borderRadius: TFRadius.borderRadiusFull,
                        onTap: () => onChanged(<String>{}),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: colors.primaryPressed,
                          ),
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroEmptyState(
    BuildContext context, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isCatalogEmpty = _frotas.isEmpty;
    final hasSearch = _searchController.text.trim().isNotEmpty;
    final title = isCatalogEmpty
        ? 'Nenhum veículo cadastrado na frota'
        : 'Nenhum veículo encontrado';
    final description = isCatalogEmpty
        ? 'Cadastre o primeiro veículo ou equipamento da operação.'
        : 'Tente refinar sua busca.';
    final action = isCatalogEmpty
        ? TFButton(
            label: 'Cadastrar Primeiro Veículo',
            leadingIcon: TFIcons.add,
            fullWidth: isCompact,
            allowMultiline: true,
            onPressed: _createFrota,
          )
        : TFButton(
            label: hasSearch ? 'Limpar Busca' : 'Limpar Filtros',
            variant: TFButtonVariant.secondary,
            fullWidth: isCompact,
            allowMultiline: true,
            onPressed: _clearAllFilters,
          );

    if (isCompact) {
      return TFCard(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 48.0,
              height: 48.0,
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                TFIcons.search,
                size: 24.0,
                color: colors.textSecondary,
              ),
            ),
            SizedBox(height: spacing.sm),
            Text(
              title,
              softWrap: true,
              textAlign: TextAlign.center,
              style: typography.sectionTitle.copyWith(
                color: colors.textPrimary,
              ),
            ),
            SizedBox(height: spacing.xs),
            Text(
              description,
              softWrap: true,
              textAlign: TextAlign.center,
              style: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
            SizedBox(height: spacing.md),
            action,
          ],
        ),
      );
    }

    return TFCard(
      child: TFEmptyState(
        icon: TFIcons.search,
        title: title,
        description: description,
        action: action,
      ),
    );
  }

  Widget _buildClaroPlacaBadge(
    BuildContext context,
    String placa, {
    bool compact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? spacing.xs + 2 : spacing.sm,
        vertical: compact ? spacing.xxs : spacing.xxs + 1,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusXs,
        border: Border.all(color: colors.borderDefault),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            Icon(TFIcons.fleet, size: 14, color: colors.textSecondary),
            SizedBox(width: spacing.xs),
          ],
          Flexible(
            child: Text(
              placa,
              softWrap: true,
              style: typography.labelMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroMetaItem(BuildContext context, String label, String value) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: typography.bodySmall.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: value,
            style: typography.bodySmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      softWrap: true,
    );
  }

  Widget _buildClaroCardsList(BuildContext context) {
    final items = _paginatedFrotas;
    final spacing = context.tfSpacing;

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildClaroCard(context, items[index]),
    );
  }

  Widget _buildClaroCard(BuildContext context, Frota frota) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final marca = frota.marca?.trim();

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildClaroPlacaBadge(context, frota.placa),
              if (frota.emManutencao)
                const TFStatusBadge(
                  label: 'Manutenção',
                  severity: TFStatusSeverity.warning,
                  compact: true,
                ),
              TFStatusBadge(
                label: frota.ativo ? 'Ativo' : 'Inativo',
                severity: frota.ativo
                    ? TFStatusSeverity.success
                    : TFStatusSeverity.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: spacing.xs + 2),
          Text(
            frota.nome,
            softWrap: true,
            style: typography.cardTitle.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.md,
            runSpacing: spacing.xs,
            children: [
              _buildClaroMetaItem(
                context,
                'Tipo',
                _getTipoVeiculoLabel(frota.tipoVeiculo),
              ),
              if (marca != null && marca.isNotEmpty)
                _buildClaroMetaItem(context, 'Marca/Modelo', marca),
              _buildClaroMetaItem(
                context,
                'Propriedade',
                Frota.getPropriedadeLabel(frota.propriedade),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.sm,
              vertical: spacing.xs + 2,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary.withValues(alpha: 0.6),
              borderRadius: TFRadius.borderRadiusSm,
            ),
            child: Wrap(
              spacing: spacing.md,
              runSpacing: spacing.xs,
              children: [
                _buildClaroMetaItem(
                  context,
                  'Regional',
                  _getRegionalNome(frota.regionalId),
                ),
                _buildClaroMetaItem(
                  context,
                  'Divisão',
                  _getDivisaoNome(frota.divisaoId),
                ),
                _buildClaroMetaItem(
                  context,
                  'Segmento',
                  _getSegmentoNome(frota.segmentoId),
                ),
              ],
            ),
          ),
          SizedBox(height: spacing.sm),
          Divider(height: 1, color: colors.borderSubtle),
          SizedBox(height: spacing.sm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              Tooltip(
                message: 'Duplicar veículo',
                child: TFButton(
                  label: 'Duplicar',
                  leadingIcon: Icons.copy_rounded,
                  variant: TFButtonVariant.secondary,
                  size: TFButtonSize.small,
                  allowMultiline: true,
                  semanticLabel: 'Duplicar veículo ${frota.nome}',
                  onPressed: () => _duplicateFrota(frota),
                ),
              ),
              Tooltip(
                message: 'Editar',
                child: TFButton(
                  label: 'Editar',
                  leadingIcon: TFIcons.edit,
                  variant: TFButtonVariant.secondary,
                  size: TFButtonSize.small,
                  allowMultiline: true,
                  semanticLabel: 'Editar ${frota.nome}',
                  onPressed: () => _editFrota(frota),
                ),
              ),
              Tooltip(
                message: 'Excluir',
                child: TFButton(
                  label: 'Excluir',
                  leadingIcon: TFIcons.delete,
                  variant: TFButtonVariant.danger,
                  size: TFButtonSize.small,
                  allowMultiline: true,
                  semanticLabel: 'Excluir ${frota.nome}',
                  onPressed: () => _deleteFrota(frota),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClaroTableView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<Frota>(
      key: const ValueKey('frota_claro_table'),
      items: _paginatedFrotas,
      zebra: true,
      columns: [
        TFDataColumn<Frota>.text(
          id: 'nome',
          title: 'Veículo / Identificação',
          cellBuilder: (context, frota) {
            final marca = frota.marca?.trim();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  frota.nome,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (marca != null && marca.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    marca,
                    softWrap: true,
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        TFDataColumn<Frota>.text(
          id: 'placa',
          title: 'Placa',
          width: 140,
          cellBuilder: (context, frota) => _buildClaroPlacaBadge(
            context,
            frota.placa,
            compact: true,
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'tipo',
          title: 'Tipo / Propriedade',
          width: 160,
          cellBuilder: (context, frota) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _getTipoVeiculoLabel(frota.tipoVeiculo),
                softWrap: true,
                style: typography.bodyMedium.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                Frota.getPropriedadeLabel(frota.propriedade),
                softWrap: true,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'regional',
          title: 'Regional / Lotação',
          width: 176,
          cellBuilder: (context, frota) {
            final regional = _getRegionalNome(frota.regionalId);
            final divisao = _getDivisaoNome(frota.divisaoId);
            final segmento = _getSegmentoNome(frota.segmentoId);
            final extras = <String>[
              if (divisao != '-') divisao,
              if (segmento != '-') segmento,
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  regional,
                  softWrap: true,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (extras.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    extras.join(' • '),
                    softWrap: true,
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        TFDataColumn<Frota>(
          id: 'status',
          label: const Text('Status'),
          width: 168,
          cellBuilder: (context, frota) => Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (frota.emManutencao)
                const TFStatusBadge(
                  label: 'Manutenção',
                  severity: TFStatusSeverity.warning,
                  compact: true,
                ),
              TFStatusBadge(
                label: frota.ativo ? 'Ativo' : 'Inativo',
                severity: frota.ativo
                    ? TFStatusSeverity.success
                    : TFStatusSeverity.neutral,
                compact: true,
              ),
            ],
          ),
        ),
        TFDataColumn<Frota>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, frota) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => _duplicateFrota(frota),
              ),
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar',
                variant: TFIconButtonVariant.standard,
                onPressed: () => _editFrota(frota),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir',
                variant: TFIconButtonVariant.danger,
                onPressed: () => _deleteFrota(frota),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClaroPagination(
    BuildContext context, {
    required bool isCompact,
  }) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final infoText = Text(
      'Página $_currentPage de $_totalPages (${_filteredFrotas.length} veículos)',
      softWrap: true,
      style: typography.bodySmall.copyWith(
        color: colors.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );

    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TFIconButton(
          icon: Icons.chevron_left,
          tooltip: 'Página anterior',
          variant: TFIconButtonVariant.subtle,
          onPressed: _currentPage > 1
              ? () => setState(() => _currentPage--)
              : null,
        ),
        SizedBox(width: spacing.xs),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: TFRadius.borderRadiusSm,
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Text(
            '$_currentPage/$_totalPages',
            style: typography.labelMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        SizedBox(width: spacing.xs),
        TFIconButton(
          icon: Icons.chevron_right,
          tooltip: 'Próxima página',
          variant: TFIconButtonVariant.subtle,
          onPressed: _currentPage < _totalPages
              ? () => setState(() => _currentPage++)
              : null,
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? spacing.sm : spacing.md,
        vertical: spacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing.sm,
        runSpacing: spacing.xs,
        children: [infoText, controls],
      ),
    );
  }

  Widget _buildLegacyScaffold(BuildContext context) {
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TFPageHeader(
                title: 'Frota',
                subtitle: 'Cadastro e gestão patrimonial de veículos e equipamentos',
                onBack: () => Navigator.of(context).maybePop(),
                primaryAction: TFButton(
                  label: 'Nova Frota',
                  leadingIcon: TFIcons.add,
                  onPressed: _createFrota,
                ),
                secondaryActions: [
                  TFIconButton(
                    icon: TFIcons.refresh,
                    tooltip: 'Atualizar',
                    variant: TFIconButtonVariant.standard,
                    onPressed: _loadFrotas,
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TFTextField(
                      controller: _searchController,
                      hint: 'Buscar por nome, marca, placa, tipo ou regional...',
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  if (_hasActiveFilters) ...[
                    SizedBox(width: spacing.sm),
                    TFButton(
                      label: 'Limpar Filtros',
                      variant: TFButtonVariant.secondary,
                      leadingIcon: Icons.filter_alt_off,
                      onPressed: _clearAllFilters,
                    ),
                  ],
                ],
              ),
              SizedBox(height: spacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Tipo de Veículo',
                        selectedValues: _selectedTipos,
                        options: _getUniqueTipos(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedTipos = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Marca / Modelo',
                        selectedValues: _selectedMarcas,
                        options: _getUniqueMarcas(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedMarcas = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Propriedade',
                        selectedValues: _selectedPropriedades,
                        options: _getUniquePropriedades(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedPropriedades = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Regional',
                        selectedValues: _selectedRegionais,
                        options: _getUniqueRegionais(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedRegionais = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Divisão',
                        selectedValues: _selectedDivisoes,
                        options: _getUniqueDivisoes(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedDivisoes = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    SizedBox(
                      width: 170,
                      child: TFMultiSelectFilterField(
                        label: 'Segmento',
                        selectedValues: _selectedSegmentos,
                        options: _getUniqueSegmentos(),
                        isCompact: true,
                        onChanged: (values) {
                          setState(() {
                            _selectedSegmentos = values;
                            _currentPage = 1;
                            _filteredFrotas = _applyFilter(_frotas);
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: spacing.md),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: TFLoading(
                          mode: TFLoadingMode.section,
                          message: 'Carregando frota...',
                        ),
                      )
                    : _filteredFrotas.isEmpty
                        ? TFEmptyState(
                            icon: TFIcons.search,
                            title: _frotas.isEmpty
                                ? 'Nenhum veículo cadastrado na frota'
                                : 'Nenhum veículo encontrado',
                            description: _frotas.isEmpty
                                ? 'Cadastre o primeiro veículo ou equipamento da operação.'
                                : 'Tente refinar sua busca.',
                            action: _frotas.isEmpty
                                ? TFButton(
                                    label: 'Cadastrar Primeiro Veículo',
                                    leadingIcon: TFIcons.add,
                                    onPressed: _createFrota,
                                  )
                                : TFButton(
                                    label: 'Limpar Busca',
                                    variant: TFButtonVariant.secondary,
                                    onPressed: () => _searchController.clear(),
                                  ),
                          )
                        : Column(
                            children: [
                              Expanded(
                                child: isDesktop
                                    ? _buildTableView()
                                    : _buildCardsView(),
                              ),
                              if (_totalPages > 1) ...[
                                SizedBox(height: spacing.sm),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Página $_currentPage de $_totalPages (${_filteredFrotas.length} veículos)',
                                      style: typography.bodySmall.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        TFIconButton(
                                          icon: Icons.chevron_left,
                                          tooltip: 'Página anterior',
                                          variant: TFIconButtonVariant.standard,
                                          onPressed: _currentPage > 1
                                              ? () => setState(() => _currentPage--)
                                              : null,
                                        ),
                                        SizedBox(width: spacing.xs),
                                        TFIconButton(
                                          icon: Icons.chevron_right,
                                          tooltip: 'Próxima página',
                                          variant: TFIconButtonVariant.standard,
                                          onPressed: _currentPage < _totalPages
                                              ? () => setState(() => _currentPage++)
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: spacing.sm),
                              ],
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardsView() {
    final items = _paginatedFrotas;
    final spacing = context.tfSpacing;
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final frota = items[index];
        return TFCard(
          child: Padding(
            padding: EdgeInsets.all(spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        frota.nome,
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        if (frota.emManutencao)
                          Padding(
                            padding: EdgeInsets.only(right: spacing.xs),
                            child: const TFStatusBadge(
                              label: 'Manutenção',
                              severity: TFStatusSeverity.warning,
                              compact: true,
                            ),
                          ),
                        TFStatusBadge(
                          label: frota.ativo ? 'Ativo' : 'Inativo',
                          severity: frota.ativo
                              ? TFStatusSeverity.success
                              : TFStatusSeverity.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(
                  'Placa: ${frota.placa} • Tipo: ${_getTipoVeiculoLabel(frota.tipoVeiculo)}',
                  style: typography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (frota.marca != null && frota.marca!.isNotEmpty) ...[
                  SizedBox(height: spacing.xs),
                  Text(
                    'Marca/Modelo: ${frota.marca!}',
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: spacing.xs),
                Text(
                  'Propriedade: ${Frota.getPropriedadeLabel(frota.propriedade)} | Regional: ${_getRegionalNome(frota.regionalId)} | Divisão: ${_getDivisaoNome(frota.divisaoId)} | Segmento: ${_getSegmentoNome(frota.segmentoId)}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                SizedBox(height: spacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TFIconButton(
                      icon: Icons.copy_rounded,
                      tooltip: 'Duplicar veículo',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => _duplicateFrota(frota),
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.edit,
                      tooltip: 'Editar',
                      variant: TFIconButtonVariant.standard,
                      onPressed: () => _editFrota(frota),
                    ),
                    SizedBox(width: spacing.xs),
                    TFIconButton(
                      icon: TFIcons.delete,
                      tooltip: 'Excluir',
                      variant: TFIconButtonVariant.subtle,
                      onPressed: () => _deleteFrota(frota),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTableView() {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFDataTable<Frota>(
      items: _paginatedFrotas,
      columns: [
        TFDataColumn<Frota>.text(
          id: 'nome',
          title: 'Nome / Identificação',
          cellBuilder: (context, frota) => Text(
            frota.nome,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'placa',
          title: 'Placa',
          width: 120,
          cellBuilder: (context, frota) => Text(
            frota.placa,
            style: typography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'tipo',
          title: 'Tipo',
          width: 130,
          cellBuilder: (context, frota) => Text(
            _getTipoVeiculoLabel(frota.tipoVeiculo),
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'marca',
          title: 'Marca/Modelo',
          width: 140,
          cellBuilder: (context, frota) => Text(
            frota.marca ?? '-',
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'propriedade',
          title: 'Propriedade',
          width: 120,
          cellBuilder: (context, frota) => Text(
            Frota.getPropriedadeLabel(frota.propriedade),
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Frota>.text(
          id: 'regional',
          title: 'Regional',
          width: 130,
          cellBuilder: (context, frota) => Text(
            _getRegionalNome(frota.regionalId),
            style: typography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TFDataColumn<Frota>(
          id: 'status',
          label: const Text('Status'),
          width: 180,
          cellBuilder: (context, frota) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (frota.emManutencao)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: TFStatusBadge(
                    label: 'Manutenção',
                    severity: TFStatusSeverity.warning,
                    compact: true,
                  ),
                ),
              TFStatusBadge(
                label: frota.ativo ? 'Ativo' : 'Inativo',
                severity: frota.ativo
                    ? TFStatusSeverity.success
                    : TFStatusSeverity.neutral,
                compact: true,
              ),
            ],
          ),
        ),
        TFDataColumn<Frota>(
          id: 'acoes',
          label: const Text('Ações'),
          width: 160,
          alignment: Alignment.centerRight,
          cellBuilder: (context, frota) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TFIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Duplicar',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => _duplicateFrota(frota),
              ),
              TFIconButton(
                icon: TFIcons.edit,
                tooltip: 'Editar',
                variant: TFIconButtonVariant.standard,
                onPressed: () => _editFrota(frota),
              ),
              TFIconButton(
                icon: TFIcons.delete,
                tooltip: 'Excluir',
                variant: TFIconButtonVariant.subtle,
                onPressed: () => _deleteFrota(frota),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
