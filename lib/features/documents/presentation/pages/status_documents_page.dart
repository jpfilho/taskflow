import 'package:flutter/material.dart';
import '../../../../design_system/components/buttons/tf_button.dart';
import '../../../../design_system/components/cards/tf_card.dart';
import '../../../../design_system/components/feedback/tf_empty_state.dart';
import '../../../../design_system/components/feedback/tf_loading.dart';
import '../../../../design_system/components/layout/tf_page_header.dart';
import '../../../../design_system/components/status/tf_status_badge.dart';
import '../../../../design_system/foundations/tf_breakpoints.dart';
import '../../../../design_system/foundations/tf_colors.dart';
import '../../../../design_system/foundations/tf_icons.dart';
import '../../../../design_system/foundations/tf_radius.dart';
import '../../../../design_system/theme/taskflow_theme_extension.dart';
import '../../data/models/document_status.dart';
import '../../data/repositories/supabase_documents_repository.dart';
import '../widgets/document_status_badge.dart';

class StatusDocumentsPage extends StatefulWidget {
  final SupabaseDocumentsRepository repository;

  const StatusDocumentsPage({
    super.key,
    required this.repository,
  });

  @override
  State<StatusDocumentsPage> createState() => _StatusDocumentsPageState();
}

class _StatusDocumentsPageState extends State<StatusDocumentsPage> {
  Future<List<DocumentStatus>>? _future;

  @override
  void initState() {
    super.initState();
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

  void _load() {
    setState(() {
      _future = widget.repository.listStatuses();
    });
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
    final typography = context.tfTypography;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            TFPageHeader(
              title: 'Status de Documentos',
              subtitle: 'Classificações e etapas do ciclo de vida documental.',
              secondaryActions: [
                TFButton(
                  label: 'Voltar',
                  variant: TFButtonVariant.secondary,
                  leadingIcon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: FutureBuilder<List<DocumentStatus>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: TFLoading(message: 'Carregando status cadastrados...'));
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: TFEmptyState(
                        title: 'Erro ao carregar status',
                        description: snapshot.error.toString(),
                        icon: TFIcons.warning,
                        action: TFButton(
                          label: 'Tentar Novamente',
                          leadingIcon: TFIcons.refresh,
                          onPressed: _load,
                        ),
                      ),
                    );
                  }
                  final list = snapshot.data ?? [];
                  if (list.isEmpty) {
                    return Center(
                      child: TFEmptyState(
                        title: 'Nenhum status cadastrado',
                        description: 'Configure os status operacionais no Supabase.',
                        icon: Icons.tune_rounded,
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: EdgeInsets.all(spacing.md),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => SizedBox(height: spacing.xs),
                    itemBuilder: (context, index) {
                      final status = list[index];
                      return TFCard(
                        padding: EdgeInsets.all(spacing.sm),
                        child: Row(
                          children: [
                            DocumentStatusBadge(status: status),
                            SizedBox(width: spacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    status.nome,
                                    style: typography.bodyMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  if (status.descricao != null && status.descricao!.isNotEmpty)
                                    Text(
                                      status.descricao!,
                                      style: typography.caption.copyWith(color: colors.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightScaffold(BuildContext context) {
    final colors = context.tfColors;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final useCompactLayout = viewportWidth < TFBreakpoints.md || textScale > 1.25;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: FutureBuilder<List<DocumentStatus>>(
          future: _future,
          builder: (context, snapshot) {
            if (useCompactLayout) {
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildLightHeader(context, isCompact: true),
                  ),
                  ..._buildLightSlivers(context, snapshot),
                ],
              );
            }

            return Column(
              children: [
                _buildLightHeader(context, isCompact: false),
                Expanded(
                  child: _buildLightDesktopContent(context, snapshot),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLightHeader(BuildContext context, {required bool isCompact}) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;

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
              title: 'Status de Documentos',
              subtitle: 'Classificações e etapas do ciclo de vida documental.',
              leading: Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy800,
                  borderRadius: TFRadius.borderRadiusFull,
                ),
              ),
              secondaryActions: [
                TFButton(
                  label: 'Voltar',
                  variant: TFButtonVariant.secondary,
                  leadingIcon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            )
          : Column(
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
                            'Status de Documentos',
                            softWrap: true,
                            style: typography.pageTitle.copyWith(color: colors.textPrimary),
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            'Classificações e etapas do ciclo de vida documental.',
                            softWrap: true,
                            style: typography.bodyMedium.copyWith(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.sm),
                TFButton(
                  label: 'Voltar',
                  variant: TFButtonVariant.secondary,
                  leadingIcon: Icons.arrow_back_rounded,
                  allowMultiline: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
    );
  }

  List<Widget> _buildLightSlivers(
    BuildContext context,
    AsyncSnapshot<List<DocumentStatus>> snapshot,
  ) {
    final spacing = context.tfSpacing;

    if (snapshot.connectionState == ConnectionState.waiting) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: TFLoading(message: 'Carregando status cadastrados...')),
        ),
      ];
    }
    if (snapshot.hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.all(spacing.md),
            child: TFEmptyState(
              title: 'Erro ao carregar status',
              description: snapshot.error.toString(),
              icon: TFIcons.warning,
              action: TFButton(
                label: 'Tentar Novamente',
                leadingIcon: TFIcons.refresh,
                allowMultiline: true,
                onPressed: _load,
              ),
            ),
          ),
        ),
      ];
    }
    final list = snapshot.data ?? [];
    if (list.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.all(spacing.md),
            child: const TFEmptyState(
              title: 'Nenhum status cadastrado',
              description: 'Configure os status operacionais no Supabase.',
              icon: Icons.tune_rounded,
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: EdgeInsets.all(spacing.md),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
          itemBuilder: (context, index) => _buildLightStatusCard(context, list[index]),
        ),
      ),
    ];
  }

  Widget _buildLightDesktopContent(
    BuildContext context,
    AsyncSnapshot<List<DocumentStatus>> snapshot,
  ) {
    final spacing = context.tfSpacing;

    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: TFLoading(message: 'Carregando status cadastrados...'));
    }
    if (snapshot.hasError) {
      return Center(
        child: TFEmptyState(
          title: 'Erro ao carregar status',
          description: snapshot.error.toString(),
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
    final list = snapshot.data ?? [];
    if (list.isEmpty) {
      return const Center(
        child: TFEmptyState(
          title: 'Nenhum status cadastrado',
          description: 'Configure os status operacionais no Supabase.',
          icon: Icons.tune_rounded,
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(spacing.md),
      itemCount: list.length,
      separatorBuilder: (_, __) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _buildLightStatusCard(context, list[index]),
    );
  }

  Widget _buildLightStatusCard(BuildContext context, DocumentStatus status) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final typography = context.tfTypography;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackItem = constraints.maxWidth < 520 || textScale > 1.25;

          final textColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                status.nome,
                softWrap: true,
                style: typography.bodyMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              if (status.descricao != null && status.descricao!.isNotEmpty) ...[
                SizedBox(height: spacing.xxs),
                Text(
                  status.descricao!,
                  softWrap: true,
                  style: typography.caption.copyWith(color: colors.textSecondary),
                ),
              ],
            ],
          );

          if (stackItem) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLightStatusBadge(context, status),
                SizedBox(height: spacing.sm),
                textColumn,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.35,
                ),
                child: _buildLightStatusBadge(context, status),
              ),
              SizedBox(width: spacing.md),
              Expanded(child: textColumn),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLightStatusBadge(BuildContext context, DocumentStatus status) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (status.corFundo != null && status.corFundo!.isNotEmpty) {
      return Semantics(
        label: 'Status: ${status.nome}',
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
          decoration: BoxDecoration(
            color: status.backgroundColor,
            borderRadius: TFRadius.borderRadiusFull,
          ),
          child: Text(
            status.nome,
            softWrap: true,
            style: typography.caption.copyWith(
              color: status.textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final severity = DocumentStatusBadge.mapSeverity(status.nome);
    final (Color bg, Color fg, Color border) = switch (severity) {
      TFStatusSeverity.neutral => (
          colors.surfaceSecondary,
          colors.textSecondary,
          colors.borderDefault,
        ),
      TFStatusSeverity.info => (
          colors.infoBackground,
          colors.info,
          colors.info,
        ),
      TFStatusSeverity.success => (
          colors.successBackground,
          colors.success,
          colors.success,
        ),
      TFStatusSeverity.warning => (
          colors.warningBackground,
          colors.warning,
          colors.warning,
        ),
      TFStatusSeverity.danger => (
          colors.dangerBackground,
          colors.danger,
          colors.danger,
        ),
    };

    return Semantics(
      label: 'Status: ${status.nome}',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: TFRadius.borderRadiusXs,
          border: Border.all(color: border.withValues(alpha: 0.35), width: 1.0),
        ),
        child: Text(
          status.nome,
          softWrap: true,
          style: typography.labelSmall.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
