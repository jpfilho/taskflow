import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../design_system/components/buttons/tf_button.dart';
import '../../../../design_system/components/buttons/tf_icon_button.dart';
import '../../../../design_system/components/feedback/tf_empty_state.dart';
import '../../../../design_system/components/feedback/tf_loading.dart';
import '../../../../design_system/components/inputs/tf_text_field.dart';
import '../../../../design_system/components/layout/tf_page_header.dart';
import '../../../../design_system/foundations/tf_breakpoints.dart';
import '../../../../design_system/foundations/tf_colors.dart';
import '../../../../design_system/foundations/tf_icons.dart';
import '../../../../design_system/foundations/tf_radius.dart';
import '../../../../design_system/theme/taskflow_theme_extension.dart';
import '../../../../services/usuario_service.dart';
import '../../application/controllers/upload_controller.dart';
import '../../data/models/document.dart';
import '../../data/models/document_status.dart';
import '../../data/repositories/supabase_documents_repository.dart';
import '../widgets/document_card.dart';
import 'document_detail_page.dart';
import 'document_upload_page.dart';
import 'status_documents_page.dart';

class DocumentsPage extends StatefulWidget {
  final SupabaseDocumentsRepository? repository;
  final Usuario? currentUser;
  final Future<List<DocumentUploadItem>> Function()? onPickFiles;

  const DocumentsPage({
    super.key,
    this.repository,
    this.currentUser,
    this.onPickFiles,
  });

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  late final SupabaseDocumentsRepository _repo;
  bool _loading = true;
  String? _error;
  List<Document> _docs = [];
  int _total = 0;
  String _search = '';
  int _page = 0;
  final int _pageSize = 20;
  String? _selectedStatusId;
  String? _selectedMime;
  List<DocumentStatus> _statuses = [];

  final _searchController = TextEditingController();
  final _lightScrollController = ScrollController();
  final _lightDesktopScrollController = ScrollController();

  final List<String> _mimeOptions = const [
    'pdf',
    'docx',
    'xlsx',
    'pptx',
    'txt',
    'zip',
    'image', // agrupa jpg/png/webp
  ];

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? SupabaseDocumentsRepository();
    _loadStatuses();
    _load();
  }

  bool _isTaskFlowLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    return colors.primary != TFPrimitiveColors.axiaBlue &&
        colors.background != TFPrimitiveColors.axiaOffWhite &&
        colors.textPrimary != TFPrimitiveColors.axiaNavy;
  }

  Future<void> _loadStatuses() async {
    try {
      final list = await _repo.listStatuses();
      if (mounted) {
        setState(() => _statuses = list);
      }
    } catch (_) {
      // silencioso, não bloqueia
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resp = await _repo.getDocuments(
        page: _page,
        pageSize: _pageSize,
        searchQuery: _search.isEmpty ? null : _search,
        statusDocumentId: _selectedStatusId,
      );
      final docs = (resp['documents'] as List?)?.cast<Document>() ?? [];
      final total = resp['total'] as int? ?? docs.length;
      if (mounted) {
        setState(() {
          _docs = docs;
          _total = total;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _resetLightScrollToTop() {
    if (_lightScrollController.hasClients) {
      _lightScrollController.jumpTo(0);
    }
    if (_lightDesktopScrollController.hasClients) {
      _lightDesktopScrollController.jumpTo(0);
    }
  }

  void _applyStatusFilter(String? statusId) {
    setState(() {
      _selectedStatusId = statusId;
      _page = 0;
    });
    _load();
  }

  void _nextPage() {
    _page += 1;
    _resetLightScrollToTop();
    _load();
  }

  void _prevPage() {
    if (_page == 0) return;
    _page -= 1;
    _resetLightScrollToTop();
    _load();
  }

  void _openUploadPage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => DocumentUploadPage(
              repository: _repo,
              currentUser: widget.currentUser,
              onPickFiles: widget.onPickFiles,
            ),
          ),
        )
        .then((_) => _load());
  }

  void _openStatusPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StatusDocumentsPage(repository: _repo),
      ),
    );
  }

  void _openDetailPage(Document doc) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => DocumentDetailPage(
              documentId: doc.id,
              repository: _repo,
            ),
          ),
        )
        .then((_) => _load());
  }

  List<Document> get _filteredDocs {
    if (_selectedMime == null) return _docs;
    final mime = _selectedMime!;
    return _docs.where((d) {
      final ext = d.file.extension?.toLowerCase() ?? '';
      final mt = d.file.mimeType.toLowerCase();
      if (mime == 'image') {
        return mt.contains('image/') || ['jpg', 'jpeg', 'png', 'webp'].contains(ext);
      }
      return ext == mime || mt.contains(mime);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _lightScrollController.dispose();
    _lightDesktopScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isTaskFlowLightTheme(context)) {
      return _buildLightScaffold(context);
    }
    return _buildLegacyScaffold(context);
  }

  Widget _buildLegacyScaffold(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            TFPageHeader(
              title: 'Gestão de Documentos',
              subtitle: 'Consulte, filtre e gerencie os documentos técnicos e operacionais.',
              primaryAction: TFButton(
                label: 'Upload de Documento',
                leadingIcon: TFIcons.add,
                onPressed: _openUploadPage,
              ),
              secondaryActions: [
                TFButton(
                  label: 'Status',
                  variant: TFButtonVariant.secondary,
                  leadingIcon: Icons.tune_rounded,
                  onPressed: _openStatusPage,
                ),
                TFIconButton(
                  icon: TFIcons.refresh,
                  tooltip: 'Atualizar Lista',
                  onPressed: _load,
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
              child: _buildSearchAndFilters(context),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing.md),
                child: _buildContent(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightScaffold(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final useCompactScroll = viewportWidth < TFBreakpoints.md || textScale > 1.25;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: useCompactScroll
            ? _buildLightScrollableBody(context)
            : Column(
                children: [
                  _buildLightHeaderSurface(context, isCompact: false),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.md,
                      vertical: spacing.sm,
                    ),
                    child: _buildLightSearchAndFilters(context),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: spacing.md),
                      child: _buildLightDesktopContent(context),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLightHeaderSurface(BuildContext context, {required bool isCompact}) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.md,
        spacing.md,
        isCompact ? spacing.md : 0,
      ),
      child: !isCompact
          ? TFPageHeader(
              title: 'Gestão de Documentos',
              subtitle: 'Consulte, filtre e gerencie os documentos técnicos e operacionais.',
              leading: Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy800,
                  borderRadius: TFRadius.borderRadiusFull,
                ),
              ),
              primaryAction: TFButton(
                label: 'Upload de Documento',
                leadingIcon: TFIcons.add,
                onPressed: _openUploadPage,
              ),
              secondaryActions: [
                TFButton(
                  label: 'Status',
                  variant: TFButtonVariant.secondary,
                  leadingIcon: Icons.tune_rounded,
                  onPressed: _openStatusPage,
                ),
                TFIconButton(
                  icon: TFIcons.refresh,
                  tooltip: 'Atualizar Lista',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: _load,
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final stackActions = constraints.maxWidth < 520 || textScale >= 1.5;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 4,
                          height: 28,
                          margin: const EdgeInsets.only(top: 2),
                          decoration: BoxDecoration(
                            color: TFPrimitiveColors.navy800,
                            borderRadius: TFRadius.borderRadiusFull,
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gestão de Documentos',
                                softWrap: true,
                                style: typography.pageTitle.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                              SizedBox(height: spacing.xxs),
                              Text(
                                'Consulte, filtre e gerencie os documentos técnicos e operacionais.',
                                softWrap: true,
                                style: typography.bodyMedium.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.sm),
                    if (stackActions) ...[
                      TFButton(
                        label: 'Upload de Documento',
                        leadingIcon: TFIcons.add,
                        fullWidth: true,
                        allowMultiline: true,
                        onPressed: _openUploadPage,
                      ),
                      SizedBox(height: spacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: TFButton(
                              label: 'Status',
                              variant: TFButtonVariant.secondary,
                              leadingIcon: Icons.tune_rounded,
                              fullWidth: true,
                              allowMultiline: true,
                              onPressed: _openStatusPage,
                            ),
                          ),
                          SizedBox(width: spacing.xs),
                          TFIconButton(
                            icon: TFIcons.refresh,
                            tooltip: 'Atualizar Lista',
                            variant: TFIconButtonVariant.subtle,
                            onPressed: _load,
                          ),
                        ],
                      ),
                    ] else
                      Wrap(
                        spacing: spacing.sm,
                        runSpacing: spacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TFButton(
                            label: 'Upload de Documento',
                            leadingIcon: TFIcons.add,
                            allowMultiline: true,
                            onPressed: _openUploadPage,
                          ),
                          TFButton(
                            label: 'Status',
                            variant: TFButtonVariant.secondary,
                            leadingIcon: Icons.tune_rounded,
                            allowMultiline: true,
                            onPressed: _openStatusPage,
                          ),
                          TFIconButton(
                            icon: TFIcons.refresh,
                            tooltip: 'Atualizar Lista',
                            variant: TFIconButtonVariant.subtle,
                            onPressed: _load,
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildLightSearchAndFilters(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TFTextField(
                controller: _searchController,
                hint: 'Buscar por título, descrição ou autor...',
                prefixIcon: const Icon(TFIcons.search),
                onChanged: (val) {
                  setState(() {
                    _search = val;
                    _page = 0;
                  });
                  _load();
                },
              ),
            ),
            if (_statuses.isNotEmpty) ...[
              SizedBox(width: spacing.sm),
              PopupMenuButton<_StatusFilterChoice>(
                tooltip: 'Filtrar por Status',
                initialValue: _selectedStatusId != null
                    ? _StatusFilterChoice.status(_selectedStatusId!)
                    : null,
                color: colors.surface,
                icon: Container(
                  padding: EdgeInsets.all(spacing.xs),
                  decoration: BoxDecoration(
                    color: _selectedStatusId != null
                        ? TFPrimitiveColors.navy50
                        : colors.surface,
                    borderRadius: TFRadius.borderRadiusMd,
                    border: Border.all(
                      color: _selectedStatusId != null
                          ? TFPrimitiveColors.navy800
                          : colors.borderDefault,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    color: _selectedStatusId != null
                        ? TFPrimitiveColors.navy800
                        : colors.textSecondary,
                    size: 20,
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem<_StatusFilterChoice>(
                    value: const _StatusFilterChoice.all(),
                    child: Text('Todos os Status', style: typography.bodyMedium),
                  ),
                  ..._statuses.map(
                    (s) => PopupMenuItem<_StatusFilterChoice>(
                      value: _StatusFilterChoice.status(s.id),
                      child: Text(s.nome, style: typography.bodyMedium),
                    ),
                  ),
                ],
                onSelected: (choice) => _applyStatusFilter(choice.statusId),
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _lightFormatChip(context, 'Todos os Formatos', null),
              ..._mimeOptions.map((m) => _lightFormatChip(context, m.toUpperCase(), m)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lightFormatChip(BuildContext context, String label, String? mime) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final isSelected = _selectedMime == mime;

    return Padding(
      padding: EdgeInsets.only(right: spacing.xs),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedMime = mime;
          });
        },
        borderRadius: TFRadius.borderRadiusFull,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.xs),
          decoration: BoxDecoration(
            color: isSelected ? TFPrimitiveColors.navy800 : colors.surface,
            borderRadius: TFRadius.borderRadiusFull,
            border: Border.all(
              color: isSelected ? TFPrimitiveColors.navy800 : colors.borderDefault,
            ),
          ),
          child: Text(
            label,
            style: typography.caption.copyWith(
              color: isSelected ? Colors.white : colors.textSecondary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLightScrollableBody(BuildContext context) {
    final spacing = context.tfSpacing;
    final docs = _filteredDocs;

    return CustomScrollView(
      controller: _lightScrollController,
      slivers: [
        SliverToBoxAdapter(
          child: _buildLightHeaderSurface(context, isCompact: true),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm,
              spacing.md,
              spacing.xs,
            ),
            child: _buildLightSearchAndFilters(context),
          ),
        ),
        if (_loading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: TFLoading(message: 'Carregando documentos...')),
          )
        else if (_error != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.all(spacing.md),
              child: TFEmptyState(
                title: 'Erro ao carregar documentos',
                description: _error!,
                icon: TFIcons.warning,
                action: TFButton(
                  label: 'Tentar Novamente',
                  leadingIcon: TFIcons.refresh,
                  allowMultiline: true,
                  onPressed: _load,
                ),
              ),
            ),
          )
        else if (docs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.all(spacing.md),
              child: TFEmptyState(
                title: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
                    ? 'Nenhum documento encontrado'
                    : 'Nenhum documento cadastrado',
                description: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
                    ? 'Tente ajustar os filtros ou termos de pesquisa aplicados.'
                    : 'Envie manuais, relatórios ou procedimentos para a biblioteca digital.',
                icon: Icons.folder_open_rounded,
                action: TFButton(
                  label: 'Upload de Documento',
                  leadingIcon: TFIcons.add,
                  allowMultiline: true,
                  onPressed: _openUploadPage,
                ),
              ),
            ),
          )
        else ...[
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            sliver: SliverList.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) => SizedBox(height: spacing.md),
              itemBuilder: (context, index) => _buildDocumentCardItem(context, docs[index]),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              spacing.md,
              spacing.xs,
              spacing.md,
              spacing.md,
            ),
            sliver: SliverToBoxAdapter(
              child: _buildLightPagination(context, docs.length),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLightDesktopContent(BuildContext context) {
    final spacing = context.tfSpacing;

    if (_loading) {
      return const Center(child: TFLoading(message: 'Carregando documentos...'));
    }
    if (_error != null) {
      return Center(
        child: TFEmptyState(
          title: 'Erro ao carregar documentos',
          description: _error!,
          icon: TFIcons.warning,
          action: TFButton(
            label: 'Tentar Novamente',
            leadingIcon: TFIcons.refresh,
            allowMultiline: true,
            onPressed: _load,
          ),
        ),
      );
    }
    final docs = _filteredDocs;
    if (docs.isEmpty) {
      return Center(
        child: TFEmptyState(
          title: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
              ? 'Nenhum documento encontrado'
              : 'Nenhum documento cadastrado',
          description: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
              ? 'Tente ajustar os filtros ou termos de pesquisa aplicados.'
              : 'Envie manuais, relatórios ou procedimentos para a biblioteca digital.',
          icon: Icons.folder_open_rounded,
          action: TFButton(
            label: 'Upload de Documento',
            leadingIcon: TFIcons.add,
            allowMultiline: true,
            onPressed: _openUploadPage,
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= TFBreakpoints.md;
              final isTablet = constraints.maxWidth >= TFBreakpoints.sm && !isDesktop;
              final crossAxisCount = isDesktop ? 3 : (isTablet ? 2 : 1);
              final rowCount = (docs.length / crossAxisCount).ceil();

              return ListView.separated(
                controller: _lightDesktopScrollController,
                padding: EdgeInsets.symmetric(vertical: spacing.sm),
                itemCount: rowCount,
                separatorBuilder: (_, __) => SizedBox(height: spacing.md),
                itemBuilder: (context, rowIndex) {
                  final startIndex = rowIndex * crossAxisCount;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int col = 0; col < crossAxisCount; col++) ...[
                        if (col > 0) SizedBox(width: spacing.md),
                        Expanded(
                          child: startIndex + col < docs.length
                              ? _buildDocumentCardItem(context, docs[startIndex + col])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
        _buildLightPagination(context, docs.length),
      ],
    );
  }

  Widget _buildDocumentCardItem(BuildContext context, Document doc) {
    return DocumentCard(
      document: doc,
      onTap: () => _openDetailPage(doc),
      onDownload: doc.file.url != null ? () => _openUrl(context, doc.file.url!) : null,
    );
  }

  Widget _buildLightPagination(BuildContext context, int currentCount) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520 || textScale > 1.25;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: TFRadius.borderRadiusMd,
            border: Border.all(color: colors.borderSubtle),
          ),
          child: isCompact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Total: $_total documentos',
                      softWrap: true,
                      style: typography.caption.copyWith(color: colors.textSecondary),
                    ),
                    SizedBox(height: spacing.xs),
                    Row(
                      children: [
                        TFIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Página Anterior',
                          variant: TFIconButtonVariant.subtle,
                          onPressed: _page > 0 ? _prevPage : null,
                        ),
                        SizedBox(width: spacing.xs),
                        Expanded(
                          child: Text(
                            'Página ${_page + 1}',
                            textAlign: TextAlign.center,
                            softWrap: true,
                            style: typography.caption.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(width: spacing.xs),
                        TFIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Próxima Página',
                          variant: TFIconButtonVariant.subtle,
                          onPressed: currentCount == _pageSize ? _nextPage : null,
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total: $_total documentos',
                      style: typography.caption.copyWith(color: colors.textSecondary),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TFIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Página Anterior',
                          variant: TFIconButtonVariant.subtle,
                          onPressed: _page > 0 ? _prevPage : null,
                        ),
                        SizedBox(width: spacing.xs),
                        Text(
                          'Página ${_page + 1}',
                          style: typography.caption.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: spacing.xs),
                        TFIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Próxima Página',
                          variant: TFIconButtonVariant.subtle,
                          onPressed: currentCount == _pageSize ? _nextPage : null,
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildSearchAndFilters(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TFTextField(
                controller: _searchController,
                hint: 'Buscar por título, descrição ou autor...',
                prefixIcon: const Icon(TFIcons.search),
                onChanged: (val) {
                  setState(() {
                    _search = val;
                    _page = 0;
                  });
                  _load();
                },
              ),
            ),
            if (_statuses.isNotEmpty) ...[
              SizedBox(width: spacing.sm),
              PopupMenuButton<_StatusFilterChoice>(
                tooltip: 'Filtrar por Status',
                initialValue: _selectedStatusId != null
                    ? _StatusFilterChoice.status(_selectedStatusId!)
                    : null,
                color: colors.surface,
                icon: Container(
                  padding: EdgeInsets.all(spacing.xs),
                  decoration: BoxDecoration(
                    color: _selectedStatusId != null ? colors.primary.withValues(alpha: 0.12) : colors.surface,
                    borderRadius: TFRadius.borderRadiusMd,
                    border: Border.all(
                      color: _selectedStatusId != null ? colors.primary : colors.borderSubtle,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    color: _selectedStatusId != null ? colors.primary : colors.textSecondary,
                    size: 20,
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem<_StatusFilterChoice>(
                    value: const _StatusFilterChoice.all(),
                    child: Text('Todos os Status', style: typography.bodyMedium),
                  ),
                  ..._statuses.map(
                    (s) => PopupMenuItem<_StatusFilterChoice>(
                      value: _StatusFilterChoice.status(s.id),
                      child: Text(s.nome, style: typography.bodyMedium),
                    ),
                  ),
                ],
                onSelected: (choice) => _applyStatusFilter(choice.statusId),
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _formatChip(context, 'Todos os Formatos', null),
              ..._mimeOptions.map((m) => _formatChip(context, m.toUpperCase(), m)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _formatChip(BuildContext context, String label, String? mime) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final isSelected = _selectedMime == mime;

    return Padding(
      padding: EdgeInsets.only(right: spacing.xs),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedMime = mime;
          });
        },
        borderRadius: TFRadius.borderRadiusFull,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xxs),
          decoration: BoxDecoration(
            color: isSelected ? colors.primary.withValues(alpha: 0.15) : colors.surface,
            borderRadius: TFRadius.borderRadiusFull,
            border: Border.all(
              color: isSelected ? colors.primary : colors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: typography.caption.copyWith(
              color: isSelected ? colors.primary : colors.textSecondary,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_loading) {
      return const Center(child: TFLoading(message: 'Carregando documentos...'));
    }
    if (_error != null) {
      return Center(
        child: TFEmptyState(
          title: 'Erro ao carregar documentos',
          description: _error!,
          icon: TFIcons.warning,
          action: TFButton(
            label: 'Tentar Novamente',
            leadingIcon: TFIcons.refresh,
            onPressed: _load,
          ),
        ),
      );
    }
    final docs = _filteredDocs;
    if (docs.isEmpty) {
      return Center(
        child: TFEmptyState(
          title: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
              ? 'Nenhum documento encontrado'
              : 'Nenhum documento cadastrado',
          description: _search.isNotEmpty || _selectedStatusId != null || _selectedMime != null
              ? 'Tente ajustar os filtros ou termos de pesquisa aplicados.'
              : 'Envie manuais, relatórios ou procedimentos para a biblioteca digital.',
          icon: Icons.folder_open_rounded,
          action: TFButton(
            label: 'Upload de Documento',
            leadingIcon: TFIcons.add,
            onPressed: _openUploadPage,
          ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= TFBreakpoints.md;
              final isTablet = constraints.maxWidth >= TFBreakpoints.sm && !isDesktop;
              final crossAxisCount = isDesktop ? 3 : (isTablet ? 2 : 1);

              return GridView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  childAspectRatio: isDesktop ? 2.4 : (isTablet ? 2.2 : 1.8),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  return _buildDocumentCardItem(context, doc);
                },
              );
            },
          ),
        ),
        _buildPagination(context, docs.length),
      ],
    );
  }

  Widget _buildPagination(BuildContext context, int currentCount) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total: $_total documentos',
            style: typography.caption.copyWith(color: colors.textSecondary),
          ),
          Row(
            children: [
              TFIconButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Página Anterior',
                onPressed: _page > 0 ? _prevPage : null,
              ),
              SizedBox(width: spacing.xs),
              Text(
                'Página ${_page + 1}',
                style: typography.caption.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: spacing.xs),
              TFIconButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Próxima Página',
                onPressed: currentCount == _pageSize ? _nextPage : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openUrl(BuildContext context, String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}

class _StatusFilterChoice {
  final String? statusId;

  const _StatusFilterChoice.all() : statusId = null;

  const _StatusFilterChoice.status(String id) : statusId = id;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is _StatusFilterChoice && other.statusId == statusId);
  }

  @override
  int get hashCode => statusId.hashCode;
}
