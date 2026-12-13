import 'package:flutter/material.dart';
import '../../../design_system/foundations/tf_colors.dart';
import '../../core/theme/tf_mobile_spacing.dart';
import '../../core/theme/tf_mobile_typography.dart';
import '../../core/theme/tf_mobile_colors.dart';
import '../../core/theme/tf_mobile_status_colors.dart';
import '../../core/widgets/tf_mobile_card.dart';
import '../../core/widgets/tf_mobile_buttons.dart';
import '../../core/widgets/tf_mobile_status_chip.dart';
import '../../core/widgets/tf_mobile_states.dart';
import '../../core/navigation/tf_mobile_navigator.dart';
import '../feed/widgets/tf_feed_card.dart';
import 'models/mobile_today_view_model.dart';
import 'adapters/mobile_today_adapter.dart';

/// Tela inicial "Hoje" do TaskFlow Mobile.
/// Central operacional do operador sem dados fictícios em produção.
class MobileTodayScreen extends StatefulWidget {
  final TFMobileNavigator navigator;
  final MobileTodayAdapter? adapter;

  const MobileTodayScreen({
    super.key,
    required this.navigator,
    this.adapter,
  });

  @override
  State<MobileTodayScreen> createState() => _MobileTodayScreenState();
}

class _MobileTodayScreenState extends State<MobileTodayScreen> {
  late MobileTodayAdapter _adapter;
  late Future<MobileTodayViewModel> _futureData;

  @override
  void initState() {
    super.initState();
    _adapter = widget.adapter ?? MobileTodayAdapter();
    _futureData = _adapter.loadTodayData();
  }

  @override
  void didUpdateWidget(covariant MobileTodayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.adapter != oldWidget.adapter) {
      _adapter = widget.adapter ?? MobileTodayAdapter();
      _futureData = _adapter.loadTodayData();
    }
  }

  void _loadData() {
    setState(() {
      _futureData = _adapter.loadTodayData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = TFMobileColors.textPrimary(context);
    final textSecondary = TFMobileColors.textSecondary(context);
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light &&
        theme.colorScheme.primary != TFPrimitiveColors.axiaBlue &&
        theme.colorScheme.secondary != TFPrimitiveColors.axiaNavy;
    final textSize = MediaQuery.textScalerOf(context).scale(16);
    final viewport = MediaQuery.sizeOf(context);
    final isCompactOrScaledLight =
        isLight && (viewport.width <= 360 || textSize > 16);
    final useCompactCounterGrid = isLight && textSize > 16;

    final emptyActivityTitle = Text(
      'Nenhuma atividade agendada',
      style: TFMobileTypography.titleMedium,
    );
    final happeningTitle = _buildSectionHeader('ACONTECENDO AGORA');
    final feedButton = TextButton(
      onPressed: () => widget.navigator.goToFeed(),
      child: Text(
        'Ver Feed',
        style: TFMobileTypography.label.copyWith(
          color: TFMobileColors.primaryBlue,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return RefreshIndicator(
      onRefresh: () async {
        _loadData();
        await _futureData;
      },
      child: FutureBuilder<MobileTodayViewModel>(
        future: _futureData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: TFLoadingState(message: 'Carregando suas atividades de hoje...'),
            );
          }

          final data = snapshot.data ??
              const MobileTodayViewModel(
                userName: 'Colaborador',
                userRole: 'Operação',
                formattedDate: 'Hoje',
              );

          return ListView(
            padding: const EdgeInsets.all(TFMobileSpacing.lg),
            children: [
              // Saudação e Data
              Text(
                'Bom dia, ${data.userName}',
                style: TFMobileTypography.display.copyWith(color: textPrimary),
              ),
              const SizedBox(height: 2.0),
              Text(
                data.formattedDate,
                style: TFMobileTypography.bodyMedium.copyWith(color: textSecondary),
              ),

              const SizedBox(height: TFMobileSpacing.lg),

              // Card de Recursos do Dia (Veículo e Turma) ou Estado Vazio
              _buildDailyResourcesCard(
                data,
                stackVehicleStatus: isCompactOrScaledLight,
              ),

              const SizedBox(height: TFMobileSpacing.xl),

              // Resumo Numérico das Atividades de Hoje
              _buildSectionHeader('MINHAS ATIVIDADES DE HOJE (${data.totalTasksToday})'),
              if (!data.hasTasksToday)
                Container(
                  padding: const EdgeInsets.all(TFMobileSpacing.lg),
                  margin: const EdgeInsets.only(bottom: TFMobileSpacing.md),
                  decoration: BoxDecoration(
                    color: TFMobileColors.surface(context),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: TFMobileColors.border(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: isLight
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          const Icon(Icons.assignment_turned_in_outlined, color: Colors.grey, size: 24.0),
                          const SizedBox(width: TFMobileSpacing.sm),
                          if (isLight)
                            Expanded(child: emptyActivityTitle)
                          else
                            emptyActivityTitle,
                        ],
                      ),
                      const SizedBox(height: TFMobileSpacing.xs),
                      Text(
                        'Você não possui ordens ou tarefas alocadas para o dia de hoje.',
                        style: TFMobileTypography.bodyMedium.copyWith(color: textSecondary),
                      ),
                      const SizedBox(height: TFMobileSpacing.md),
                      TFSecondaryButton(
                        label: 'Ver Todas as Atividades',
                        height: 48.0,
                        onPressed: () => widget.navigator.goToTasks(),
                      ),
                    ],
                  ),
                )
              else ...[
                // Resumo dos contadores
                _buildCountersSection(
                  data,
                  useCompactGrid: useCompactCounterGrid,
                  isLight: isLight,
                ),
                const SizedBox(height: TFMobileSpacing.md),

                // Próxima Atividade em Destaque
                if (data.nextTask != null)
                  TFMobileCard(
                    title: data.nextTask!.title,
                    subtitle: data.nextTask!.location,
                    status: data.nextTask!.status,
                    leadingAccent: TFMobileColors.primaryBlue,
                    stackStatusAboveTitle: isCompactOrScaledLight,
                    metadata: [
                      _buildMetaItem(
                        Icons.access_time_rounded,
                        data.nextTask!.timeRange,
                        allowWrap: isLight,
                      ),
                      if (data.nextTask!.sapOrderOrNote != null)
                        _buildMetaItem(
                          Icons.assignment_outlined,
                          data.nextTask!.sapOrderOrNote!,
                          allowWrap: isLight,
                        ),
                    ],
                    primaryAction: TFPrimaryButton(
                      label: data.nextTask!.status == TFOperationalStatus.emExecucao
                          ? 'Continuar Execução'
                          : 'Iniciar Atividade',
                      height: 48.0,
                      onPressed: () {
                        widget.navigator.openTaskDetail(data.nextTask!.id, taskTitle: data.nextTask!.title);
                      },
                    ),
                  ),
              ],

              const SizedBox(height: TFMobileSpacing.xl),

              // Seção: ACONTECENDO AGORA (Sincronizada com o Feed)
              if (isLight)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: TFMobileSpacing.sm,
                  children: [happeningTitle, feedButton],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [happeningTitle, feedButton],
                ),
              if (!data.hasHappeningNow)
                Container(
                  padding: const EdgeInsets.all(TFMobileSpacing.md),
                  decoration: BoxDecoration(
                    color: TFMobileColors.surface(context),
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: TFMobileColors.border(context)),
                  ),
                  child: _buildEmptyFeedMessage(
                    wrapAction: isCompactOrScaledLight,
                    textSecondary: textSecondary,
                  ),
                )
              else
                ...data.happeningNowEvents.map((item) {
                  return TFFeedCard(
                    item: item,
                    onViewLinkedEntity: () {
                      if (item.linkedEntityId != null) {
                        widget.navigator.openTaskDetail(item.linkedEntityId!, taskTitle: item.linkedEntityTitle);
                      }
                    },
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCountersSection(
    MobileTodayViewModel data, {
    required bool useCompactGrid,
    required bool isLight,
  }) {
    if (useCompactGrid) {
      return Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCounterBadge(
                  'Pendentes',
                  data.pendingTasks,
                  const Color(0xFFB45309),
                  const Color(0xFFFEF3C7),
                  centerLabel: true,
                ),
                const SizedBox(width: TFMobileSpacing.sm),
                _buildCounterBadge(
                  'Em Execução',
                  data.inProgressTasks,
                  TFMobileColors.primaryBlue,
                  const Color(0xFFDBEAFE),
                  centerLabel: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: TFMobileSpacing.sm),
          Row(
            children: [
              _buildCounterBadge(
                'Concluídas',
                data.completedTasks,
                TFMobileColors.success,
                const Color(0xFFDCFCE7),
                centerLabel: true,
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        _buildCounterBadge(
          'Pendentes',
          data.pendingTasks,
          const Color(0xFFB45309),
          const Color(0xFFFEF3C7),
          centerLabel: isLight,
        ),
        const SizedBox(width: TFMobileSpacing.sm),
        _buildCounterBadge(
          'Em Execução',
          data.inProgressTasks,
          TFMobileColors.primaryBlue,
          const Color(0xFFDBEAFE),
          centerLabel: isLight,
        ),
        const SizedBox(width: TFMobileSpacing.sm),
        _buildCounterBadge(
          'Concluídas',
          data.completedTasks,
          TFMobileColors.success,
          const Color(0xFFDCFCE7),
          centerLabel: isLight,
        ),
      ],
    );
  }

  Widget _buildEmptyFeedMessage({
    required bool wrapAction,
    required Color textSecondary,
  }) {
    const icon = Icon(
      Icons.info_outline_rounded,
      color: Colors.grey,
      size: 20.0,
    );
    final message = Text(
      'Nenhuma atualização recente no momento.',
      style: TFMobileTypography.caption.copyWith(color: textSecondary),
    );
    final button = TextButton(
      onPressed: () => widget.navigator.goToFeed(),
      child: const Text('Ir para o Feed'),
    );

    if (wrapAction) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon,
              const SizedBox(width: TFMobileSpacing.sm),
              Expanded(child: message),
            ],
          ),
          const SizedBox(height: TFMobileSpacing.xs),
          button,
        ],
      );
    }

    return Row(
      children: [
        icon,
        const SizedBox(width: TFMobileSpacing.sm),
        Expanded(child: message),
        button,
      ],
    );
  }

  Widget _buildDailyResourcesCard(
    MobileTodayViewModel data, {
    bool stackVehicleStatus = false,
  }) {
    final surfaceColor = TFMobileColors.surface(context);
    final borderColor = TFMobileColors.border(context);
    final textSecondary = TFMobileColors.textSecondary(context);

    return Container(
      padding: const EdgeInsets.all(TFMobileSpacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        children: [
          // Veículo
          Row(
            crossAxisAlignment: stackVehicleStatus
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              const Icon(Icons.directions_car_rounded, color: TFMobileColors.primaryBlue, size: 24.0),
              const SizedBox(width: TFMobileSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Veículo do Dia', style: TFMobileTypography.caption.copyWith(color: textSecondary)),
                    Text(
                      data.hasAssignedVehicle
                          ? '${data.vehicle!.model} (${data.vehicle!.plate})'
                          : 'Nenhum veículo associado hoje',
                      style: TFMobileTypography.titleMedium,
                    ),
                    if (stackVehicleStatus && data.hasAssignedVehicle) ...[
                      const SizedBox(height: TFMobileSpacing.xs),
                      const TFMobileStatusChip.operational(
                        status: TFOperationalStatus.emExecucao,
                        dense: true,
                      ),
                    ],
                  ],
                ),
              ),
              if (!stackVehicleStatus && data.hasAssignedVehicle)
                const TFMobileStatusChip.operational(status: TFOperationalStatus.emExecucao, dense: true),
            ],
          ),
          const Divider(height: 16.0),
          // Equipe
          Row(
            children: [
              const Icon(Icons.group_rounded, color: Color(0xFF0369A1), size: 24.0),
              const SizedBox(width: TFMobileSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Equipe Operacional', style: TFMobileTypography.caption.copyWith(color: textSecondary)),
                    Text(
                      data.hasAssignedTeam
                          ? '${data.team!.teamName} (${data.team!.membersCount} técnicos)'
                          : 'Nenhuma equipe associada',
                      style: TFMobileTypography.titleMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCounterBadge(
    String label,
    int count,
    Color color,
    Color bg, {
    bool centerLabel = false,
  }) {
    return Expanded(
      child: Container(
        padding: centerLabel
            ? const EdgeInsets.symmetric(
                horizontal: TFMobileSpacing.xs,
                vertical: TFMobileSpacing.sm,
              )
            : const EdgeInsets.symmetric(vertical: TFMobileSpacing.sm),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              count.toString(),
              style: TFMobileTypography.titleLarge.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              textAlign: centerLabel ? TextAlign.center : null,
              style: TFMobileTypography.caption.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaItem(IconData icon, String text, {bool allowWrap = false}) {
    final textWidget = Text(text, style: TFMobileTypography.caption);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14.0, color: TFMobileColors.textSecondary(context)),
        const SizedBox(width: 4.0),
        if (allowWrap) Flexible(child: textWidget) else textWidget,
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: TFMobileSpacing.sm),
      child: Text(
        title,
        style: TFMobileTypography.titleMedium.copyWith(
          color: TFMobileColors.primaryBlue,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
