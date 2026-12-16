import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/si.dart';
import '../services/theme_service.dart';
import '../utils/responsive.dart';

class SiDashboardView extends StatelessWidget {
  /// Breakpoints e limiares exclusivos da adaptação responsiva do tema Claro
  /// (UI-SI-002.02). Escuro e AXIA preservam integralmente o layout legado.
  static const double claroStackSectionsWidth = TFBreakpoints.sm; // 768.0
  static const double claroStackTipoChartWidth = 445.0;
  static const double claroCompactCriticasWidth = 420.0;
  static const double claroDesktopKpiWidth = 1020.0;
  static const double claroTabletKpiWidth = 560.0;
  static const double claroTwoColKpiWidth = 320.0;
  static const double claroMinTouchTargetHeight = 48.0;

  static const Color _claroVioletAccent = Color(0xFF7C3AED);
  static const Color _claroTealAccent = Color(0xFF0F766E);

  // Chaves estáveis para inspeção e regressão em testes (Claro vs Escuro/AXIA)
  static const Key contextBannerKey = Key('si_dashboard_context_banner');
  static const Key overviewKpiGridClaroKey = Key('si_dashboard_kpi_claro_grid');
  static const Key overviewKpiGridLegacyKey = Key(
    'si_dashboard_kpi_legacy_grid',
  );
  static const Key monthlyChartCardKey = Key('si_dashboard_monthly_chart_card');
  static const Key monthlyChartClaroScrollKey = Key(
    'si_dashboard_monthly_chart_claro_scroll',
  );
  static const Key topLocaisAbertasCardKey = Key(
    'si_dashboard_top_locais_abertas_card',
  );
  static const Key topLocaisAbertasClaroListKey = Key(
    'si_dashboard_top_locais_abertas_claro_list',
  );
  static const Key topLocaisAbertasLegacyListKey = Key(
    'si_dashboard_top_locais_abertas_legacy_list',
  );
  static const Key tipoChartCardKey = Key('si_dashboard_tipo_chart_card');
  static const Key tipoChartClaroStackedKey = Key(
    'si_dashboard_tipo_chart_claro_stacked',
  );
  static const Key tipoChartClaroSideBySideKey = Key(
    'si_dashboard_tipo_chart_claro_side_by_side',
  );
  static const Key tipoChartLegacyRowKey = Key(
    'si_dashboard_tipo_chart_legacy_row',
  );
  static const Key tipoSelectedSummaryKey = Key(
    'si_dashboard_tipo_selected_summary',
  );
  static const Key criticasCardKey = Key('si_dashboard_criticas_card');
  static const Key criticasClaroListKey = Key(
    'si_dashboard_criticas_claro_list',
  );
  static const Key criticasLegacyListKey = Key(
    'si_dashboard_criticas_legacy_list',
  );
  static const Key rankingsClaroColumnKey = Key(
    'si_dashboard_rankings_claro_column',
  );
  static const Key rankingsClaroRowKey = Key('si_dashboard_rankings_claro_row');
  static const Key rankingsLegacyRowKey = Key(
    'si_dashboard_rankings_legacy_row',
  );

  static Key kpiCardKey(String id) => ValueKey<String>('si_dashboard_kpi_$id');
  static Key tipoLegendItemKey(int index) =>
      ValueKey<String>('si_dashboard_tipo_legend_item_$index');
  static Key topLocalAbertaRowKey(int index) =>
      ValueKey<String>('si_dashboard_top_local_aberta_row_$index');
  static Key rankingLocalRowKey(int index) =>
      ValueKey<String>('si_dashboard_ranking_local_row_$index');
  static Key rankingSolicitanteRowKey(int index) =>
      ValueKey<String>('si_dashboard_ranking_solicitante_row_$index');

  /// Resolve o tema efetivo respeitando [appTheme] explícito e, na ausência
  /// dele, identificando Dark/AXIA a partir do [ThemeData] ativo e do
  /// [ThemeService] (compatível com a montagem em `SIView` sem alterações lá).
  static AppTheme resolveEffectiveTheme(
    BuildContext context, {
    AppTheme? appTheme,
  }) {
    if (appTheme != null) return appTheme;
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      return AppTheme.dark;
    }
    final ext = theme.extension<TaskFlowThemeExtension>();
    if (ext != null) {
      if (ext.colors.primary == TFPrimitiveColors.axiaBlue ||
          ext.colors.background == TFPrimitiveColors.axiaOffWhite) {
        return AppTheme.axia;
      }
      return AppTheme.light;
    }
    return ThemeService.getCurrentTheme();
  }

  static bool shouldUseClaroAdaptiveLayout({required AppTheme appTheme}) {
    return appTheme == AppTheme.light;
  }

  static double effectiveTextScaleOf(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    return scaled < 1.0 ? 1.0 : scaled;
  }

  static bool shouldStackSectionsInClaro({
    required double viewportWidth,
    required double textScale,
  }) {
    final safeScale = textScale < 1.0 ? 1.0 : textScale;
    return viewportWidth < claroStackSectionsWidth ||
        (viewportWidth / safeScale) < claroStackSectionsWidth;
  }

  static int resolveClaroKpiColumns({
    required double availableWidth,
    required double textScale,
  }) {
    final safeScale = textScale < 1.0 ? 1.0 : textScale;
    final effectiveWidth = availableWidth / safeScale;
    if (effectiveWidth >= claroDesktopKpiWidth) return 6;
    if (effectiveWidth >= claroTabletKpiWidth) return 3;
    if (effectiveWidth >= claroTwoColKpiWidth) return 2;
    return 1;
  }

  static bool shouldStackTipoChartInClaro({
    required double availableWidth,
    required double textScale,
  }) {
    final safeScale = textScale < 1.0 ? 1.0 : textScale;
    return availableWidth < claroStackTipoChartWidth ||
        (availableWidth / safeScale) < claroStackTipoChartWidth;
  }

  static bool shouldUseCompactCriticasInClaro({
    required double availableWidth,
    required double textScale,
  }) {
    final safeScale = textScale < 1.0 ? 1.0 : textScale;
    return availableWidth < claroCompactCriticasWidth ||
        (availableWidth / safeScale) < claroCompactCriticasWidth;
  }

  static List<Color> resolveClaroTipoPalette(TFSemanticColors colors) {
    return [
      colors.primary,
      colors.success,
      colors.warning,
      _claroTealAccent,
      _claroVioletAccent,
      colors.danger,
    ];
  }

  final List<SI> sis;
  final Set<String> sisProgramadasIds;
  final AppTheme? appTheme;

  const SiDashboardView({
    super.key,
    required this.sis,
    this.sisProgramadasIds = const {},
    this.appTheme,
  });

  bool _isSiConcluida(SI si) {
    final statusUsr = (si.statusUsuario ?? '').toUpperCase();
    final statusSis = (si.statusSistema ?? '').toUpperCase();
    return statusUsr.contains('CONC') ||
        statusSis.contains('ENCE') ||
        statusSis.contains('ENTE');
  }

  bool _isSiCancelada(SI si) {
    final statusUsr = (si.statusUsuario ?? '').toUpperCase();
    final statusSis = (si.statusSistema ?? '').toUpperCase();
    return statusUsr.contains('CANC') || statusSis.contains('CANC');
  }

  Map<String, dynamic> _calculateStats(List<SI> listaSis) {
    int total = listaSis.length;
    int abertas = 0;
    int concluidas = 0;
    int canceladas = 0;
    int programadas = 0;
    int naoProgramadas = 0;
    int vencidas = 0;
    int emRisco = 0;
    int noPrazo = 0;
    int semPrazo = 0;

    final porStatusUsr = <String, int>{};
    final porStatusSis = <String, int>{};
    final porTipo = <String, int>{};
    final porLocal = <String, int>{};
    final porCriadoPor = <String, int>{};

    final sisVencidas = <SI>[];
    final sisEmRisco = <SI>[];

    final now = DateTime.now();
    final hojeSemHora = DateTime(now.year, now.month, now.day);

    for (var si in listaSis) {
      final statusUsr = si.statusUsuario?.toUpperCase() ?? 'SEM STATUS';
      porStatusUsr[statusUsr] = (porStatusUsr[statusUsr] ?? 0) + 1;

      final statusSis = si.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatusSis[statusSis] = (porStatusSis[statusSis] ?? 0) + 1;

      final tipo = si.tipo?.toUpperCase() ?? 'OUTROS';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;

      final isCanc = _isSiCancelada(si);
      final isConc = _isSiConcluida(si);

      if (isCanc) {
        canceladas++;
      } else if (isConc) {
        concluidas++;
      } else {
        abertas++;
      }

      final isProg = sisProgramadasIds.contains(si.id);
      if (isProg) {
        programadas++;
      } else {
        naoProgramadas++;
      }

      final local = si.local ?? si.localInstalacao ?? 'Sem Local';
      porLocal[local] = (porLocal[local] ?? 0) + 1;

      final criado = si.criadoPor ?? 'Não Identificado';
      porCriadoPor[criado] = (porCriadoPor[criado] ?? 0) + 1;

      final fim = si.dataFim;
      if (fim == null) {
        semPrazo++;
      } else {
        final fimSemHora = DateTime(fim.year, fim.month, fim.day);
        final diffDias = fimSemHora.difference(hojeSemHora).inDays;

        if (!isConc && !isCanc) {
          if (diffDias < 0) {
            vencidas++;
            sisVencidas.add(si);
          } else if (diffDias <= 7) {
            emRisco++;
            sisEmRisco.add(si);
          } else {
            noPrazo++;
          }
        }
      }
    }

    // Ordenar vencidas pelas mais antigas em atraso primeiro
    sisVencidas.sort((a, b) {
      final da = a.dataFim ?? DateTime.now();
      final db = b.dataFim ?? DateTime.now();
      return da.compareTo(db);
    });

    return {
      'total': total,
      'abertas': abertas,
      'concluidas': concluidas,
      'canceladas': canceladas,
      'programadas': programadas,
      'naoProgramadas': naoProgramadas,
      'vencidas': vencidas,
      'emRisco': emRisco,
      'noPrazo': noPrazo,
      'semPrazo': semPrazo,
      'porStatusUsr': porStatusUsr,
      'porStatusSis': porStatusSis,
      'porTipo': porTipo,
      'porLocal': porLocal,
      'porCriadoPor': porCriadoPor,
      'sisVencidas': sisVencidas,
      'sisEmRisco': sisEmRisco,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final stats = _calculateStats(sis);

    final effectiveTheme = resolveEffectiveTheme(context, appTheme: appTheme);
    final isClaro = shouldUseClaroAdaptiveLayout(appTheme: effectiveTheme);
    final textScale = effectiveTextScaleOf(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final stackSections = isClaro
        ? shouldStackSectionsInClaro(
            viewportWidth: viewportWidth,
            textScale: textScale,
          )
        : isMobile;

    final colors = context.tfColors;
    final typography = context.tfTypography;
    final total = stats['total'] as int;
    final abertas = stats['abertas'] as int;
    final concluidas = stats['concluidas'] as int;
    final canceladas = stats['canceladas'] as int;

    final contextMessage =
        'Universo carregado: $total SIs ($abertas abertas · $concluidas concluídas por status usuário/sistema · $canceladas canceladas)';

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Faixa discreta de contexto explicando o universo e a composição exata (inclui canceladas)
          Container(
            key: contextBannerKey,
            margin: const EdgeInsets.only(bottom: TFSpacing.s12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(TFRadius.r8),
              border: Border.all(color: colors.borderSubtle),
            ),
            child: isClaro
                ? Semantics(
                    container: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: TFSpacing.s8),
                        Expanded(
                          child: Text(
                            contextMessage,
                            style: typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  )
                : Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 15,
                        color: colors.textSecondary,
                      ),
                      Text(
                        contextMessage,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
          ),
          if (isClaro)
            _buildClaroOverviewCards(context, stats, isMobile, textScale)
          else
            _buildOverviewCards(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s16),
          if (!stackSections)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSisPorFimBaseMesChart(
                    context,
                    sis,
                    isMobile,
                    isClaro: isClaro,
                    textScale: textScale,
                  ),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildSisAbertasPorLocalChart(
                    context,
                    sis,
                    isMobile,
                    isClaro: isClaro,
                  ),
                ),
              ],
            )
          else ...[
            _buildSisPorFimBaseMesChart(
              context,
              sis,
              isMobile,
              isClaro: isClaro,
              textScale: textScale,
            ),
            const SizedBox(height: TFSpacing.s16),
            _buildSisAbertasPorLocalChart(
              context,
              sis,
              isMobile,
              isClaro: isClaro,
            ),
          ],
          const SizedBox(height: TFSpacing.s16),
          if (!stackSections)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSisPorTipoChart(
                    context,
                    stats,
                    isMobile,
                    isClaro: isClaro,
                    textScale: textScale,
                  ),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildSisCriticasList(
                    context,
                    stats,
                    isMobile,
                    isClaro: isClaro,
                    textScale: textScale,
                  ),
                ),
              ],
            )
          else ...[
            _buildSisPorTipoChart(
              context,
              stats,
              isMobile,
              isClaro: isClaro,
              textScale: textScale,
            ),
            const SizedBox(height: TFSpacing.s16),
            _buildSisCriticasList(
              context,
              stats,
              isMobile,
              isClaro: isClaro,
              textScale: textScale,
            ),
          ],
          const SizedBox(height: TFSpacing.s16),
          _buildRankingsSection(
            context,
            stats,
            isMobile,
            isClaro: isClaro,
            stackSections: stackSections,
          ),
        ],
      ),
    );
  }

  Widget _buildClaroOverviewCards(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile,
    double textScale,
  ) {
    final colors = context.tfColors;
    final total = stats['total'] as int;
    final abertas = stats['abertas'] as int;
    final vencidas = stats['vencidas'] as int;
    final canceladas = stats['canceladas'] as int;

    double calcPerc(int val) => total > 0 ? (val / total) * 100 : 0.0;
    final pctAtrasoSobreAbertas = abertas > 0
        ? (vencidas / abertas) * 100
        : 0.0;

    return LayoutBuilder(
      key: overviewKpiGridClaroKey,
      builder: (context, constraints) {
        final cols = resolveClaroKpiColumns(
          availableWidth: constraints.maxWidth,
          textScale: textScale,
        );
        final cards = [
          _buildClaroKpiCard(
            context,
            id: 'total',
            title: 'Total de SIs',
            valor: total,
            percentual: null,
            corTema: colors.primary,
            icon: Icons.description,
            extraNote: canceladas > 0 ? '$canceladas canceladas' : null,
          ),
          _buildClaroKpiCard(
            context,
            id: 'abertas',
            title: 'Abertas',
            valor: abertas,
            percentual: calcPerc(abertas),
            corTema: colors.warning,
            icon: Icons.pending_actions,
          ),
          _buildClaroKpiCard(
            context,
            id: 'concluidas',
            title: 'Concluídas',
            valor: stats['concluidas'] as int,
            percentual: calcPerc(stats['concluidas'] as int),
            corTema: colors.success,
            icon: Icons.check_circle_outline,
          ),
          _buildClaroKpiCard(
            context,
            id: 'programadas',
            title: 'Programadas',
            valor: stats['programadas'] as int,
            percentual: calcPerc(stats['programadas'] as int),
            corTema: colors.info,
            icon: Icons.event_available,
          ),
          _buildClaroKpiCard(
            context,
            id: 'nao_programadas',
            title: 'Não Programadas',
            valor: stats['naoProgramadas'] as int,
            percentual: calcPerc(stats['naoProgramadas'] as int),
            corTema: _claroVioletAccent,
            icon: Icons.event_busy,
          ),
          _buildClaroKpiCard(
            context,
            id: 'em_atraso',
            title: 'Em Atraso',
            valor: vencidas,
            percentual: calcPerc(vencidas),
            corTema: colors.danger,
            icon: Icons.warning_amber_rounded,
            extraNote: abertas > 0
                ? '${pctAtrasoSobreAbertas.toStringAsFixed(0)}% das abertas'
                : null,
          ),
        ];

        if (cols == 6) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: TFSpacing.s12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }

        final spacing = isMobile ? TFSpacing.s8 : TFSpacing.s12;
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                cards[i],
              ],
            ],
          );
        }

        final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((c) => SizedBox(width: itemWidth, child: c))
              .toList(),
        );
      },
    );
  }

  Widget _buildClaroKpiCard(
    BuildContext context, {
    required String id,
    required String title,
    required int valor,
    required double? percentual,
    required Color corTema,
    required IconData icon,
    String? extraNote,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final pctText = percentual != null
        ? '${percentual.toStringAsFixed(0)}%'
        : null;
    final semanticParts = <String>[
      title,
      '$valor',
      if (pctText != null) pctText,
      if (extraNote != null) extraNote,
    ];

    return Semantics(
      container: true,
      label: semanticParts.join(', '),
      child: TFCard(
        key: kpiCardKey(id),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Tooltip(
                    message: title,
                    child: Text(
                      title,
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      softWrap: true,
                    ),
                  ),
                ),
                const SizedBox(width: TFSpacing.s4),
                Icon(icon, color: corTema, size: 17),
              ],
            ),
            const SizedBox(height: TFSpacing.s8),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  valor.toString(),
                  style: typography.sectionTitle.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: corTema,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (pctText != null)
                  Text(
                    pctText,
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            if (extraNote != null) ...[
              const SizedBox(height: 2),
              Text(
                extraNote,
                style: typography.micro.copyWith(color: colors.textSecondary),
                softWrap: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewCards(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final total = stats['total'] as int;
    final abertas = stats['abertas'] as int;
    final vencidas = stats['vencidas'] as int;
    final canceladas = stats['canceladas'] as int;

    double calcPerc(int val) => total > 0 ? (val / total) * 100 : 0.0;
    final pctAtrasoSobreAbertas = abertas > 0
        ? (vencidas / abertas) * 100
        : 0.0;

    return LayoutBuilder(
      key: overviewKpiGridLegacyKey,
      builder: (context, constraints) {
        final cards = [
          _buildKpiCard(
            context,
            'Total de SIs',
            total,
            null,
            colors.primary,
            Icons.description,
            null,
            extraNote: canceladas > 0 ? '$canceladas canceladas' : null,
          ),
          _buildKpiCard(
            context,
            'Abertas',
            abertas,
            calcPerc(abertas),
            Theme.of(context).brightness == Brightness.light
                ? TFPrimitiveColors.amber700
                : colors.warning,
            Icons.pending_actions,
            null,
          ),
          _buildKpiCard(
            context,
            'Concluídas',
            stats['concluidas'] as int,
            calcPerc(stats['concluidas'] as int),
            colors.success,
            Icons.check_circle_outline,
            null,
          ),
          _buildKpiCard(
            context,
            'Programadas',
            stats['programadas'] as int,
            calcPerc(stats['programadas'] as int),
            colors.info,
            Icons.event_available,
            null,
          ),
          _buildKpiCard(
            context,
            'Não Programadas',
            stats['naoProgramadas'] as int,
            calcPerc(stats['naoProgramadas'] as int),
            const Color(0xFF8B5CF6),
            Icons.event_busy,
            null,
          ),
          _buildKpiCard(
            context,
            'Em Atraso',
            vencidas,
            calcPerc(vencidas),
            colors.danger,
            Icons.warning_amber_rounded,
            null,
            extraNote: abertas > 0
                ? '${pctAtrasoSobreAbertas.toStringAsFixed(0)}% das abertas'
                : null,
          ),
        ];

        // Em desktop largo (>= 1020px): 6 cards ocupando 100% da largura disponível
        if (!isMobile && constraints.maxWidth >= 1020) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: TFSpacing.s12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }

        final cols = isMobile ? 2 : 3;
        final spacing = isMobile ? TFSpacing.s8 : TFSpacing.s12;
        final itemWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((c) => SizedBox(width: itemWidth, child: c))
              .toList(),
        );
      },
    );
  }

  Widget _buildKpiCard(
    BuildContext context,
    String title,
    int valor,
    double? percentual,
    Color corTema,
    IconData icon,
    double? width, {
    String? extraNote,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final card = TFCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: corTema, size: 17),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                valor.toString(),
                style: typography.sectionTitle.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: corTema,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (percentual != null) ...[
                const SizedBox(width: 6),
                Text(
                  '${percentual.toStringAsFixed(0)}%',
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          if (extraNote != null) ...[
            const SizedBox(height: 2),
            Text(
              extraNote,
              style: typography.micro.copyWith(color: colors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
    if (width != null) return SizedBox(width: width, child: card);
    return card;
  }

  Widget _buildSisPorFimBaseMesChart(
    BuildContext context,
    List<SI> listaSis,
    bool isMobile, {
    required bool isClaro,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final anoAtual = DateTime.now().year;

    final mesLabels = [
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];
    final totaisPorMes = List<int>.filled(12, 0);
    final concPorMes = List<int>.filled(12, 0);

    for (var si in listaSis) {
      final fim = si.dataFim;
      if (fim == null || fim.year != anoAtual) continue;
      if (_isSiCancelada(si)) continue;

      final mIdx = fim.month - 1;
      if (mIdx >= 0 && mIdx < 12) {
        totaisPorMes[mIdx]++;
        if (_isSiConcluida(si)) {
          concPorMes[mIdx]++;
        }
      }
    }

    int maxVal = 0;
    for (int i = 0; i < 12; i++) {
      if (totaisPorMes[i] > maxVal) maxVal = totaisPorMes[i];
    }
    if (maxVal == 0) maxVal = 10;

    final barGroups = List.generate(12, (i) {
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: totaisPorMes[i].toDouble(),
            color: colors.primary,
            width: isMobile ? 8 : 12,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
          BarChartRodData(
            toY: concPorMes[i].toDouble(),
            color: colors.success,
            width: isMobile ? 8 : 12,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    });

    if (!isClaro) {
      return TFCard(
        key: monthlyChartCardKey,
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_month, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SIs por Data Fim em $anoAtual',
                    style: typography.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLegendIndicator(colors.primary, 'Total'),
                    const SizedBox(width: 8),
                    _buildLegendIndicator(colors.success, 'Concluídas'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            SizedBox(
              height: isMobile ? 220 : 260,
              child: BarChart(
                BarChartData(
                  maxY: (maxVal * 1.2).ceilToDouble(),
                  barGroups: barGroups,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) =>
                        FlLine(color: colors.borderSubtle, strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) => Text(
                          value.toInt().toString(),
                          style: typography.micro.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx >= 0 && idx < 12) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                mesLabels[idx],
                                style: typography.micro.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => colors.surface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final tipo = rodIndex == 0 ? 'Total' : 'Concluídas';
                        return BarTooltipItem(
                          '${mesLabels[group.x.toInt()]}\n$tipo: ${rod.toY.toInt()}',
                          TextStyle(
                            color: rodIndex == 0
                                ? colors.primary
                                : colors.success,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final safeScale = textScale < 1.0 ? 1.0 : textScale;
    final leftReservedSize = (36.0 * safeScale).clamp(36.0, 64.0);
    final bottomReservedSize = (24.0 * safeScale).clamp(24.0, 46.0);
    final chartHeight = (isMobile ? 220.0 : 260.0) + (safeScale - 1.0) * 28.0;
    final minChartWidth = leftReservedSize + (12 * (32.0 * safeScale));

    return TFCard(
      key: monthlyChartCardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final stackHeader = (availableWidth / safeScale) < 520.0;
          final needsHorizontalScroll = availableWidth < minChartWidth;

          final legendWidgets = [
            _buildClaroLegendIndicator(
              colors.primary,
              'Total',
              colors,
              typography,
            ),
            _buildClaroLegendIndicator(
              colors.success,
              'Concluídas',
              colors,
              typography,
            ),
          ];

          final barChartWidget = BarChart(
            BarChartData(
              maxY: (maxVal * 1.2).ceilToDouble(),
              barGroups: barGroups,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) =>
                    FlLine(color: colors.borderSubtle, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: leftReservedSize,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          value.toInt().toString(),
                          style: typography.micro.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: bottomReservedSize,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (idx >= 0 && idx < 12) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            mesLabels[idx],
                            style: typography.micro.copyWith(
                              color: colors.textSecondary,
                            ),
                            maxLines: 1,
                            softWrap: false,
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => colors.surfaceElevated,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final tipo = rodIndex == 0 ? 'Total' : 'Concluídas';
                    return BarTooltipItem(
                      '${mesLabels[group.x.toInt()]}\n$tipo: ${rod.toY.toInt()}',
                      TextStyle(
                        color: rodIndex == 0 ? colors.primary : colors.success,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
              ),
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (stackHeader) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.calendar_month,
                        color: colors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: TFSpacing.s8),
                    Expanded(
                      child: Text(
                        'SIs por Data Fim em $anoAtual',
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TFSpacing.s8),
                Wrap(
                  spacing: TFSpacing.s12,
                  runSpacing: TFSpacing.s4,
                  children: legendWidgets,
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.calendar_month, color: colors.primary, size: 20),
                    const SizedBox(width: TFSpacing.s8),
                    Expanded(
                      child: Text(
                        'SIs por Data Fim em $anoAtual',
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                        softWrap: true,
                      ),
                    ),
                    const SizedBox(width: TFSpacing.s8),
                    Wrap(
                      spacing: TFSpacing.s8,
                      runSpacing: TFSpacing.s4,
                      children: legendWidgets,
                    ),
                  ],
                ),
              const SizedBox(height: TFSpacing.s16),
              if (needsHorizontalScroll)
                SingleChildScrollView(
                  key: monthlyChartClaroScrollKey,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: minChartWidth,
                    height: chartHeight,
                    child: barChartWidget,
                  ),
                )
              else
                SizedBox(height: chartHeight, child: barChartWidget),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSisAbertasPorLocalChart(
    BuildContext context,
    List<SI> listaSis,
    bool isMobile, {
    required bool isClaro,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final abertasPorLocal = <String, int>{};
    for (var si in listaSis) {
      if (!_isSiConcluida(si) && !_isSiCancelada(si)) {
        final loc = si.local ?? si.localInstalacao ?? 'Sem Local';
        abertasPorLocal[loc] = (abertasPorLocal[loc] ?? 0) + 1;
      }
    }

    final sorted = abertasPorLocal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top7 = sorted.take(7).toList();
    final maxQtd = top7.isNotEmpty ? top7.first.value : 1;

    if (!isClaro) {
      return TFCard(
        key: topLocaisAbertasCardKey,
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.place, color: colors.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Top 7 Locais com Mais SIs Abertas',
                    style: typography.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            if (top7.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text('Nenhuma SI aberta registrada.'),
                ),
              )
            else
              Column(
                key: topLocaisAbertasLegacyListKey,
                children: top7.map((item) {
                  final progresso = item.value / maxQtd;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.key,
                                style: typography.caption.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.value} SIs',
                              style: typography.caption.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: progresso.clamp(0.0, 1.0),
                          backgroundColor: colors.surfaceSecondary,
                          color: colors.primary,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      );
    }

    return TFCard(
      key: topLocaisAbertasCardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.place, color: colors.warning, size: 20),
              ),
              const SizedBox(width: TFSpacing.s8),
              Expanded(
                child: Text(
                  'Top 7 Locais com Mais SIs Abertas',
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: TFSpacing.s16),
          if (top7.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  'Nenhuma SI aberta registrada.',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            Column(
              key: topLocaisAbertasClaroListKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: top7.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value;
                final progresso = item.value / maxQtd;
                final isLast = index == top7.length - 1;
                return Semantics(
                  container: true,
                  label: '${item.key}: ${item.value} SIs abertas',
                  child: Tooltip(
                    message: '${item.key} — ${item.value} SIs',
                    child: Padding(
                      key: topLocalAbertaRowKey(index),
                      padding: EdgeInsets.only(
                        bottom: isLast ? 0 : TFSpacing.s8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  item.key,
                                  style: typography.caption.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                  softWrap: true,
                                ),
                              ),
                              const SizedBox(width: TFSpacing.s8),
                              Text(
                                '${item.value} SIs',
                                textAlign: TextAlign.right,
                                style: typography.caption.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colors.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: TFSpacing.s4),
                          LinearProgressIndicator(
                            value: progresso.clamp(0.0, 1.0),
                            backgroundColor: colors.surfaceSecondary,
                            color: colors.primary,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildSisPorTipoChart(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile, {
    required bool isClaro,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final porTipo = stats['porTipo'] as Map<String, int>;

    final sorted = porTipo.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topTipos = sorted.take(5).toList();

    final legacyPalette = [
      colors.primary,
      colors.success,
      colors.warning,
      colors.info,
      const Color(0xFF8B5CF6),
      colors.danger,
    ];

    int totalVal = stats['total'] as int;

    if (!isClaro) {
      return TFCard(
        key: tipoChartCardKey,
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.category, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Text('Distribuição por Tipo de SI', style: typography.cardTitle),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            if (topTipos.isEmpty || totalVal == 0)
              const Center(child: Text('Sem dados de tipos.'))
            else
              Row(
                key: tipoChartLegacyRowKey,
                children: [
                  SizedBox(
                    height: 160,
                    width: 160,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: List.generate(topTipos.length, (i) {
                          final st = topTipos[i];
                          final cor = legacyPalette[i % legacyPalette.length];
                          return PieChartSectionData(
                            value: st.value.toDouble(),
                            color: cor,
                            title: '',
                            radius: 30,
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(topTipos.length, (i) {
                        final item = topTipos[i];
                        final cor = legacyPalette[i % legacyPalette.length];
                        final pct = totalVal > 0
                            ? (item.value / totalVal) * 100
                            : 0.0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: cor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      item.key,
                                      style: typography.caption.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${item.value} (${pct.toStringAsFixed(0)}%)',
                                    style: typography.caption.copyWith(
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  height: 5,
                                  child: LinearProgressIndicator(
                                    value: (pct / 100).clamp(0.0, 1.0),
                                    backgroundColor: colors.surfaceSecondary,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      cor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
          ],
        ),
      );
    }

    final claroPalette = resolveClaroTipoPalette(colors);

    return TFCard(
      key: tipoChartCardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.category, color: colors.primary, size: 20),
              ),
              const SizedBox(width: TFSpacing.s8),
              Expanded(
                child: Text(
                  'Distribuição por Tipo de SI',
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: TFSpacing.s16),
          if (topTipos.isEmpty || totalVal == 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(TFSpacing.s24),
                child: Text(
                  'Sem dados de tipos.',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            _SiTipoDistribuicaoClaro(
              topTipos: topTipos,
              totalVal: totalVal,
              palette: claroPalette,
              textScale: textScale,
            ),
        ],
      ),
    );
  }

  Widget _buildSisCriticasList(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile, {
    required bool isClaro,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final vencidas = stats['sisVencidas'] as List<SI>;
    final now = DateTime.now();
    final hojeSemHora = DateTime(now.year, now.month, now.day);

    if (!isClaro) {
      return TFCard(
        key: criticasCardKey,
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.report_problem, color: colors.danger, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SIs Críticas em Atraso (${vencidas.length})',
                    style: typography.cardTitle.copyWith(color: colors.danger),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s12),
            if (vencidas.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Center(
                  child: Text(
                    'Parabéns! Nenhuma SI em atraso no momento.',
                    style: TextStyle(color: Colors.green),
                  ),
                ),
              )
            else
              Column(
                key: criticasLegacyListKey,
                children: vencidas.take(6).map((si) {
                  final fim = si.dataFim!;
                  final fimSemHora = DateTime(fim.year, fim.month, fim.day);
                  final diasAtraso = hojeSemHora.difference(fimSemHora).inDays;

                  return Column(
                    children: [
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: colors.danger.withValues(alpha: 0.1),
                          child: Text(
                            '${diasAtraso}d',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: colors.danger,
                            ),
                          ),
                        ),
                        title: Text(
                          'SI ${si.solicitacao} - ${si.textoBreve ?? 'Sem Descrição'}',
                          style: typography.caption.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'Local: ${si.local ?? si.localInstalacao ?? 'N/A'} • Fim: ${fim.day.toString().padLeft(2, '0')}/${fim.month.toString().padLeft(2, '0')}/${fim.year}',
                          style: typography.micro.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.danger.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            si.statusUsuario ?? si.statusSistema ?? 'CRI.',
                            style: typography.micro.copyWith(
                              color: colors.danger,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                }).toList(),
              ),
            if (vencidas.length > 6) ...[
              const SizedBox(height: 8),
              Text(
                'Exibindo as 6 mais antigas de ${vencidas.length} em atraso. Para consultar todas, utilize a aba Tabela ordenada por Data Fim.',
                style: typography.micro.copyWith(color: colors.textSecondary),
              ),
            ],
          ],
        ),
      );
    }

    return TFCard(
      key: criticasCardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useCompactItem = shouldUseCompactCriticasInClaro(
            availableWidth: constraints.maxWidth,
            textScale: textScale,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.report_problem,
                      color: colors.danger,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: TFSpacing.s8),
                  Expanded(
                    child: Text(
                      'SIs Críticas em Atraso (${vencidas.length})',
                      style: typography.cardTitle.copyWith(
                        color: colors.danger,
                      ),
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: TFSpacing.s12),
              if (vencidas.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Center(
                    child: Text(
                      'Parabéns! Nenhuma SI em atraso no momento.',
                      style: typography.bodySmall.copyWith(
                        color: TFPrimitiveColors.green700,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                Column(
                  key: criticasClaroListKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: vencidas.take(6).map((si) {
                    final fim = si.dataFim!;
                    final fimSemHora = DateTime(fim.year, fim.month, fim.day);
                    final diasAtraso = hojeSemHora
                        .difference(fimSemHora)
                        .inDays;
                    final titulo =
                        'SI ${si.solicitacao} - ${si.textoBreve ?? 'Sem Descrição'}';
                    final subtitulo =
                        'Local: ${si.local ?? si.localInstalacao ?? 'N/A'} • Fim: ${fim.day.toString().padLeft(2, '0')}/${fim.month.toString().padLeft(2, '0')}/${fim.year}';
                    final statusTexto =
                        si.statusUsuario ?? si.statusSistema ?? 'CRI.';

                    final atrasoBadge = Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(TFRadius.rFull),
                      ),
                      child: Text(
                        '${diasAtraso}d',
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.danger,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    );

                    final statusBadge = Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.danger.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                      ),
                      child: Text(
                        statusTexto,
                        style: typography.micro.copyWith(
                          color: colors.danger,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );

                    return Semantics(
                      container: true,
                      label:
                          '$titulo, $diasAtraso dias de atraso, $subtitulo, status $statusTexto',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: claroMinTouchTargetHeight,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: TFSpacing.s8,
                              ),
                              child: useCompactItem
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Wrap(
                                          spacing: TFSpacing.s8,
                                          runSpacing: TFSpacing.s4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [atrasoBadge, statusBadge],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          titulo,
                                          style: typography.caption.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: colors.textPrimary,
                                          ),
                                          softWrap: true,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitulo,
                                          style: typography.micro.copyWith(
                                            color: colors.textSecondary,
                                          ),
                                          softWrap: true,
                                        ),
                                      ],
                                    )
                                  : Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        atrasoBadge,
                                        const SizedBox(width: TFSpacing.s12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Tooltip(
                                                message: titulo,
                                                child: Text(
                                                  titulo,
                                                  style: typography.caption
                                                      .copyWith(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            colors.textPrimary,
                                                      ),
                                                  softWrap: true,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                subtitulo,
                                                style: typography.micro
                                                    .copyWith(
                                                      color:
                                                          colors.textSecondary,
                                                    ),
                                                softWrap: true,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: TFSpacing.s8),
                                        statusBadge,
                                      ],
                                    ),
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              if (vencidas.length > 6) ...[
                const SizedBox(height: TFSpacing.s8),
                Text(
                  'Exibindo as 6 mais antigas de ${vencidas.length} em atraso. Para consultar todas, utilize a aba Tabela ordenada por Data Fim.',
                  style: typography.micro.copyWith(color: colors.textSecondary),
                  softWrap: true,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildRankingsSection(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile, {
    required bool isClaro,
    required bool stackSections,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final porLocal = stats['porLocal'] as Map<String, int>;
    final porCriado = stats['porCriadoPor'] as Map<String, int>;

    final topLocais =
        (porLocal.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(5)
            .toList();
    final topCriados =
        (porCriado.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(5)
            .toList();

    if (!isClaro) {
      return Row(
        key: rankingsLegacyRowKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TFCard(
              padding: const EdgeInsets.all(TFSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Top 5 Subestações / Locais', style: typography.cardTitle),
                  const SizedBox(height: TFSpacing.s8),
                  ...topLocais.map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              e.key,
                              style: typography.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${e.value} SIs',
                            style: typography.caption.copyWith(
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
            ),
          ),
          const SizedBox(width: TFSpacing.s12),
          Expanded(
            child: TFCard(
              padding: const EdgeInsets.all(TFSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Top 5 Solicitantes (Criado Por)',
                    style: typography.cardTitle,
                  ),
                  const SizedBox(height: TFSpacing.s8),
                  ...topCriados.map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              e.key,
                              style: typography.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${e.value} SIs',
                            style: typography.caption.copyWith(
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
            ),
          ),
        ],
      );
    }

    final locaisCard = _buildClaroRankingCard(
      context,
      title: 'Top 5 Subestações / Locais',
      entries: topLocais,
      rowKeyBuilder: rankingLocalRowKey,
    );

    final solicitantesCard = _buildClaroRankingCard(
      context,
      title: 'Top 5 Solicitantes (Criado Por)',
      entries: topCriados,
      rowKeyBuilder: rankingSolicitanteRowKey,
    );

    if (stackSections) {
      return Column(
        key: rankingsClaroColumnKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          locaisCard,
          const SizedBox(height: TFSpacing.s12),
          solicitantesCard,
        ],
      );
    }

    return Row(
      key: rankingsClaroRowKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: locaisCard),
        const SizedBox(width: TFSpacing.s12),
        Expanded(child: solicitantesCard),
      ],
    );
  }

  Widget _buildClaroRankingCard(
    BuildContext context, {
    required String title,
    required List<MapEntry<String, int>> entries,
    required Key Function(int index) rowKeyBuilder,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
            softWrap: true,
          ),
          const SizedBox(height: TFSpacing.s8),
          ...entries.asMap().entries.map((entry) {
            final index = entry.key;
            final e = entry.value;
            return Semantics(
              container: true,
              label: '${e.key}: ${e.value} SIs',
              child: Tooltip(
                message: '${e.key} — ${e.value} SIs',
                child: Padding(
                  key: rowKeyBuilder(index),
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          e.key,
                          style: typography.caption.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          softWrap: true,
                        ),
                      ),
                      const SizedBox(width: TFSpacing.s8),
                      Text(
                        '${e.value} SIs',
                        textAlign: TextAlign.right,
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildClaroLegendIndicator(
    Color color,
    String label,
    TFSemanticColors colors,
    TFTypography typography,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: TFSpacing.s4),
        Text(
          label,
          style: typography.caption.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildLegendIndicator(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Organização responsiva e acessível do gráfico "Distribuição por Tipo de SI"
/// exclusiva do tema Claro (UI-SI-002.02):
/// - Empilha donut + legenda em larguras/escalas apertadas para evitar cortes.
/// - Exibe o rótulo completo da categoria com quebra natural (sem reticências).
/// - Garante área de toque mínima acessível (>= 48dp) por item de legenda,
///   destaque visual na fatia selecionada e resumo completo acessível.
class _SiTipoDistribuicaoClaro extends StatefulWidget {
  final List<MapEntry<String, int>> topTipos;
  final int totalVal;
  final List<Color> palette;
  final double textScale;

  const _SiTipoDistribuicaoClaro({
    required this.topTipos,
    required this.totalVal,
    required this.palette,
    required this.textScale,
  });

  @override
  State<_SiTipoDistribuicaoClaro> createState() =>
      _SiTipoDistribuicaoClaroState();
}

class _SiTipoDistribuicaoClaroState extends State<_SiTipoDistribuicaoClaro> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant _SiTipoDistribuicaoClaro oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topTipos.length != widget.topTipos.length ||
        oldWidget.totalVal != widget.totalVal) {
      if (_selectedIndex != null &&
          _selectedIndex! >= widget.topTipos.length) {
        _selectedIndex = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final safeScale = widget.textScale < 1.0 ? 1.0 : widget.textScale;

    final int? activeIndex =
        (_selectedIndex != null && _selectedIndex! < widget.topTipos.length)
        ? _selectedIndex
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final stackLayout = SiDashboardView.shouldStackTipoChartInClaro(
          availableWidth: availableWidth,
          textScale: safeScale,
        );
        final stackCounterBelowLabel = (availableWidth / safeScale) < 200.0;

        final pieSize = stackLayout ? 148.0 : 160.0;
        final centerRadius = stackLayout ? 36.0 : 40.0;
        final baseRadius = stackLayout ? 28.0 : 30.0;
        final selectedRadius = stackLayout ? 34.0 : 36.0;

        final pieWidget = Semantics(
          label: 'Gráfico de distribuição por tipo de SI',
          child: SizedBox(
            height: pieSize,
            width: pieSize,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: centerRadius,
                sections: List.generate(widget.topTipos.length, (i) {
                  final st = widget.topTipos[i];
                  final cor = widget.palette[i % widget.palette.length];
                  final isSelected = activeIndex == i;
                  return PieChartSectionData(
                    value: st.value.toDouble(),
                    color: cor,
                    title: '',
                    radius: isSelected ? selectedRadius : baseRadius,
                  );
                }),
              ),
            ),
          ),
        );

        final legendColumn = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(widget.topTipos.length, (i) {
            final item = widget.topTipos[i];
            final cor = widget.palette[i % widget.palette.length];
            final pct = widget.totalVal > 0
                ? (item.value / widget.totalVal) * 100
                : 0.0;
            final isSelected = activeIndex == i;
            final countLabel = '${item.value} (${pct.toStringAsFixed(0)}%)';

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Semantics(
                button: true,
                selected: isSelected,
                label:
                    '${item.key}: ${item.value} SIs, ${pct.toStringAsFixed(0)} por cento',
                child: Tooltip(
                  message: '${item.key} — ${item.value} SIs ($countLabel)',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: SiDashboardView.tipoLegendItemKey(i),
                      borderRadius: BorderRadius.circular(TFRadius.r8),
                      onTap: () {
                        setState(() {
                          _selectedIndex = isSelected ? null : i;
                        });
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: SiDashboardView.claroMinTouchTargetHeight,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: TFSpacing.s8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colors.selected
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(TFRadius.r8),
                            border: Border.all(
                              color: isSelected ? cor : Colors.transparent,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (stackCounterBelowLabel) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: cor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: TFSpacing.s8),
                                    Expanded(
                                      child: Text(
                                        item.key,
                                        style: typography.caption.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colors.textPrimary,
                                        ),
                                        softWrap: true,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.only(left: 18),
                                  child: Text(
                                    countLabel,
                                    style: typography.caption.copyWith(
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ] else
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: cor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: TFSpacing.s8),
                                    Expanded(
                                      child: Text(
                                        item.key,
                                        style: typography.caption.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colors.textPrimary,
                                        ),
                                        softWrap: true,
                                      ),
                                    ),
                                    const SizedBox(width: TFSpacing.s8),
                                    Text(
                                      countLabel,
                                      textAlign: TextAlign.right,
                                      style: typography.caption.copyWith(
                                        color: colors.textSecondary,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  height: 5,
                                  child: LinearProgressIndicator(
                                    value: (pct / 100).clamp(0.0, 1.0),
                                    backgroundColor: colors.surfaceSecondary,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      cor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );

        Widget? selectedBanner;
        if (activeIndex != null) {
          final selected = widget.topTipos[activeIndex];
          final selectedColor =
              widget.palette[activeIndex % widget.palette.length];
          final selectedPct = widget.totalVal > 0
              ? (selected.value / widget.totalVal) * 100
              : 0.0;

          selectedBanner = Padding(
            padding: const EdgeInsets.only(top: TFSpacing.s8),
            child: Semantics(
              liveRegion: true,
              child: Container(
                key: SiDashboardView.tipoSelectedSummaryKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: TFSpacing.s12,
                  vertical: TFSpacing.s8,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(TFRadius.r8),
                  border: Border.all(color: selectedColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: selectedColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: TFSpacing.s8),
                    Expanded(
                      child: Text(
                        '${selected.key}: ${selected.value} SIs (${selectedPct.toStringAsFixed(0)}%)',
                        style: typography.caption.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (stackLayout) {
          return Column(
            key: SiDashboardView.tipoChartClaroStackedKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: pieWidget),
              const SizedBox(height: TFSpacing.s12),
              legendColumn,
              if (selectedBanner != null) selectedBanner,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              key: SiDashboardView.tipoChartClaroSideBySideKey,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                pieWidget,
                const SizedBox(width: TFSpacing.s24),
                Expanded(child: legendColumn),
              ],
            ),
            if (selectedBanner != null) selectedBanner,
          ],
        );
      },
    );
  }
}
