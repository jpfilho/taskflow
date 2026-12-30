import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/segmento.dart';
import '../utils/responsive.dart';
import '../services/auth_service_simples.dart';
import '../services/segmento_service.dart';
import '../services/theme_service.dart';
import '../services/usuario_service.dart';
import '../providers/theme_provider.dart';
import 'perfil_usuario_view.dart';
import 'sync_status_widget.dart';
import 'gantt_chart.dart';
import '../design_system/components/inputs/tf_periodo_picker.dart';
import '../design_system/taskflow_design_system.dart';
import 'app_download_qr_dialog.dart';
import 'dart:async';
import '../services/unread_chat_manager.dart';

const List<({String mode, IconData icon, String label})> _kAtividadesViewModes = [
  (mode: 'split', icon: Icons.table_chart, label: 'Tabela/Gantt'),
  (mode: 'planner', icon: Icons.view_kanban, label: 'Planner'),
  (mode: 'calendar', icon: Icons.calendar_month, label: 'Calendário'),
  (mode: 'feed', icon: Icons.dynamic_feed, label: 'Feed'),
  (mode: 'dashboard', icon: Icons.dashboard, label: 'Dashboard'),
  (mode: 'report', icon: Icons.print, label: 'Relatório de Impressão'),
];

const List<({GanttScale scale, String desktopLabel, String mobileLabel})>
    _kGanttScaleOptions = [
  (scale: GanttScale.daily, desktopLabel: 'Diário', mobileLabel: 'Dia'),
  (scale: GanttScale.weekly, desktopLabel: 'Semanal', mobileLabel: 'Sem'),
  (scale: GanttScale.biweekly, desktopLabel: 'Quinzenal', mobileLabel: 'Quin'),
  (scale: GanttScale.monthly, desktopLabel: 'Mensal', mobileLabel: 'Mês'),
  (scale: GanttScale.quarterly, desktopLabel: 'Trimestral', mobileLabel: 'Trim'),
  (scale: GanttScale.semiAnnual, desktopLabel: 'Semestral', mobileLabel: 'Semest'),
];

String _formatHeaderDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year.toString().substring(2)}';
}

String _formatHeaderShortDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
}

class HeaderBar extends StatefulWidget {
  static const String vivaEngageCommunityUrl =
      'https://engage.cloud.microsoft/main/org/eletrobras.com/groups/eyJfdHlwZSI6Ikdyb3VwIiwiaWQiOiIyMTA0Nzc0MDA5MDEyMjI0In0/new';
  static const String vivaEngageTooltip =
      'Tutoriais e Comunidade TaskFlow (Viva Engage)';
  static const ValueKey<String> segmentSelectorPillKey =
      ValueKey<String>('header_segment_selector_pill');
  static const ValueKey<String> segmentSelectorDialogKey =
      ValueKey<String>('header_segment_selector_dialog');

  static Future<void> openVivaEngageCommunity(BuildContext context) async {
    final uri = Uri.parse(vivaEngageCommunityUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível abrir a comunidade do TaskFlow no Viva Engage.',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível abrir a comunidade do TaskFlow no Viva Engage.',
            ),
          ),
        );
      }
    }
  }

  final DateTime startDate;
  final DateTime endDate;
  final Function(DateTime, DateTime) onDateRangeChanged;
  final VoidCallback onCreate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onCreateSubtask;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onLogout;
  final Function(String)? onSearch;
  final TextEditingController? searchController;
  final VoidCallback? onChat;
  final int unreadChatCount;
  final Widget? notificationsButton;
  final VoidCallback? onConfig;
  final Future<void> Function()? onPerfilUpdated;
  final Function(String)? onViewModeChanged;
  final String? currentViewMode;
  final VoidCallback? onToggleGantt;
  final bool? showGantt;
  final bool? isAtividadesScreen;
  final GanttScale? ganttScale;
  final ValueChanged<GanttScale>? onGanttScaleChanged;
  final bool canEditTasks;
  /// Botão "Atualizar" na tela de Atividades (recarrega tarefas e reaplica filtros).
  final Future<void> Function()? onRefreshAtividades;
  final bool isAtividadesRefreshing;
  /// Tela de Horas: botão Atualizar e seletor Tabela/Metas no header.
  final bool? isHorasScreen;
  final String? horasViewMode;
  final Function(String)? onHorasViewModeChanged;
  final VoidCallback? onRefreshHoras;
  /// Visualização horária do Gantt
  final bool? showHourlyView;
  final VoidCallback? onToggleHourlyView;
  final bool isConflictFilterActive;
  final VoidCallback? onClearConflictFilter;

  const HeaderBar({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.onDateRangeChanged,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    this.onCreateSubtask,
    this.onMenuPressed,
    this.onLogout,
    this.onSearch,
    this.searchController,
    this.onChat,
    this.unreadChatCount = 0,
    this.notificationsButton,
    this.onConfig,
    this.onPerfilUpdated,
    this.onViewModeChanged,
    this.currentViewMode,
    this.onToggleGantt,
    this.showGantt,
    this.isAtividadesScreen,
    this.ganttScale,
    this.onGanttScaleChanged,
    this.canEditTasks = true,
    this.onRefreshAtividades,
    this.isAtividadesRefreshing = false,
    this.isHorasScreen,
    this.horasViewMode,
    this.onHorasViewModeChanged,
    this.onRefreshHoras,
    this.showHourlyView,
    this.onToggleHourlyView,
    this.isConflictFilterActive = false,
    this.onClearConflictFilter,
  });

  /// Indica se o cabeçalho deve usar o layout responsivo exclusivo do tema
  /// Claro no fluxo de Atividades, preservando Escuro, AXIA e demais telas.
  static bool shouldUseLightAtividadesLayout(
    BuildContext context, {
    required bool isAtividadesScreen,
    bool isLightThemeSelected = true,
  }) {
    if (!isAtividadesScreen || !isLightThemeSelected) return false;
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;

    const axiaNavy = Color(0xFF0A003C);
    const axiaBlue = Color(0xFF0000FF);
    const axiaOffWhite = Color(0xFFFAF5F0);
    if (theme.appBarTheme.backgroundColor == axiaNavy ||
        theme.colorScheme.secondary == axiaNavy ||
        theme.colorScheme.primary == axiaBlue ||
        theme.scaffoldBackgroundColor == axiaOffWhite) {
      return false;
    }
    return true;
  }

  @override
  State<HeaderBar> createState() => _HeaderBarState();
}

class _HeaderBarState extends State<HeaderBar> {
  String _perfilTexto = '';
  bool _focoNoPeriodoDesktop = false;
  List<Segmento> _segmentosDivisao = const [];
  Set<String> _selectedSegmentoIds = const {};
  String _divisaoLabel = '';
  String _lastDivisoesSignature = '';
  bool _isSavingSegmentos = false;
  int _segmentLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _carregarPerfilUsuario();
  }

  @override
  void didUpdateWidget(HeaderBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Recarregar perfil se o widget foi atualizado (ex: após atualizar perfil)
    if (widget.onPerfilUpdated != null) {
      _carregarPerfilUsuario();
    }
  }

  @override
  void dispose() {
    _segmentLoadToken++;
    super.dispose();
  }

  Future<void> _carregarPerfilUsuario({bool forceReloadSegmentos = false}) async {
    try {
      final authService = AuthServiceSimples();
      final usuario = authService.currentUser;

      String novoPerfilTexto = '';
      if (usuario != null) {
        if (usuario.isRoot && usuario.divisaoIds.isEmpty) {
          novoPerfilTexto = 'ROOT';
        } else if (usuario.temPerfilConfigurado()) {
          final regional =
              usuario.regionais.isNotEmpty ? usuario.regionais.first : '';
          final divisao =
              usuario.divisoes.isNotEmpty ? usuario.divisoes.first : '';
          if (regional.isNotEmpty && divisao.isNotEmpty) {
            novoPerfilTexto = '$regional.$divisao';
          } else if (regional.isNotEmpty) {
            novoPerfilTexto = regional;
          } else if (usuario.isRoot) {
            novoPerfilTexto = 'ROOT';
          }
        }
      }

      if (usuario == null || usuario.divisaoIds.isEmpty) {
        _segmentLoadToken++;
        if (mounted) {
          setState(() {
            _perfilTexto = novoPerfilTexto;
            _segmentosDivisao = const [];
            _selectedSegmentoIds = const {};
            _divisaoLabel = '';
            _lastDivisoesSignature = '';
          });
        }
        return;
      }

      final divisaoNames =
          usuario.divisoes.where((d) => d.trim().isNotEmpty).join(', ');
      final currentSelected = usuario.segmentoIds.toSet();
      final sortedDivIds = [...usuario.divisaoIds]..sort();
      final signature = '${usuario.id ?? ""}:${sortedDivIds.join(",")}';

      if (mounted) {
        setState(() {
          _perfilTexto = novoPerfilTexto;
          _divisaoLabel = divisaoNames;
          _selectedSegmentoIds = currentSelected;
        });
      }

      if (forceReloadSegmentos || signature != _lastDivisoesSignature) {
        _lastDivisoesSignature = signature;
        await _carregarSegmentosDaDivisao(usuario);
      }
    } catch (e) {
      print('Erro ao carregar perfil do usuário no header: $e');
      if (mounted) {
        setState(() {
          _perfilTexto = '';
        });
      }
    }
  }

  Future<void> _carregarSegmentosDaDivisao(Usuario usuario) async {
    final token = ++_segmentLoadToken;
    try {
      var segmentos =
          await SegmentoService().getSegmentosPorDivisoes(usuario.divisaoIds);
      if (!mounted || token != _segmentLoadToken) return;

      // Fallback offline: se não retornou do servidor mas o usuário tem segmentos no cache
      if (segmentos.isEmpty &&
          usuario.segmentoIds.isNotEmpty &&
          usuario.segmentos.length == usuario.segmentoIds.length) {
        segmentos = List<Segmento>.generate(
          usuario.segmentoIds.length,
          (i) => Segmento(
            id: usuario.segmentoIds[i],
            segmento: usuario.segmentos[i],
          ),
        );
      }

      final validIds = segmentos.map((s) => s.id).toSet();
      final latestUser = AuthServiceSimples().currentUser ?? usuario;
      final selected = validIds.isEmpty
          ? latestUser.segmentoIds.toSet()
          : latestUser.segmentoIds.where(validIds.contains).toSet();

      setState(() {
        _segmentosDivisao = segmentos;
        _selectedSegmentoIds = selected;
      });
    } catch (_) {
      if (!mounted || token != _segmentLoadToken) return;
    }
  }

  Future<void> _aplicarSegmentosSelecionados(Set<String> novosIds) async {
    if (_isSavingSegmentos) return;
    final authService = AuthServiceSimples();
    final usuario = authService.currentUser;
    if (usuario == null || usuario.id == null || usuario.id!.trim().isEmpty) {
      return;
    }
    if (setEquals(novosIds, _selectedSegmentoIds)) return;

    setState(() => _isSavingSegmentos = true);
    try {
      final orderedSelected = _segmentosDivisao
          .where((s) => novosIds.contains(s.id))
          .toList();
      final selectedIdsList = orderedSelected.isNotEmpty
          ? orderedSelected.map((s) => s.id).toList()
          : novosIds.toList();
      final selectedNamesList =
          orderedSelected.map((s) => s.segmento).toList();

      final atualizado = await UsuarioService().atualizarSegmentosPerfil(
        usuarioId: usuario.id!,
        segmentoIds: selectedIdsList,
        segmentoNomes: selectedNamesList,
        usuarioBase: usuario,
      );

      if (atualizado != null) {
        await authService.atualizarUsuarioAtual(atualizado);
      }
      if (!mounted) return;

      setState(() {
        _selectedSegmentoIds =
            Set<String>.from(atualizado?.segmentoIds ?? selectedIdsList);
        _isSavingSegmentos = false;
      });

      await widget.onPerfilUpdated?.call();
      if (!mounted) return;

      final resumo = selectedNamesList.isEmpty
          ? 'Exibindo todos os segmentos da divisão'
          : 'Segmento(s) ativo(s): ${selectedNamesList.join(", ")}';
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(resumo),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingSegmentos = false);
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível atualizar os segmentos do perfil. Tente novamente.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final themeProvider = ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    
    return StreamBuilder<String>(
      stream: ColorThemeNotifier().colorChangeStream.where((barType) => barType == 'appbar'),
      builder: (context, streamSnapshot) {
        return FutureBuilder<Map<String, Color>>(
          future: Future.wait([
            ThemeService.getBarBackgroundColor(currentTheme, barType: 'appbar'),
            ThemeService.getBarTextColor(currentTheme, barType: 'appbar'),
            ThemeService.getBarIconColor(currentTheme, barType: 'appbar'),
          ]).then((colors) => {
            'background': colors[0],
            'text': colors[1],
            'icon': colors[2],
          }),
          builder: (context, snapshot) {
        final backgroundColor = snapshot.data?['background'] ?? ThemeService.getBarBackgroundColorSync(currentTheme);
        final textColor = snapshot.data?['text'] ?? ThemeService.getBarTextColorSync(currentTheme);
        final iconColor = snapshot.data?['icon'] ?? ThemeService.getBarIconColorSync(currentTheme);

        if (HeaderBar.shouldUseLightAtividadesLayout(
          context,
          isAtividadesScreen: widget.isAtividadesScreen == true,
          isLightThemeSelected: currentTheme == AppTheme.light,
        )) {
          return HeaderBarLightAtividadesLayout(
            backgroundColor: backgroundColor,
            textColor: textColor,
            iconColor: iconColor,
            isMobile: isMobile,
            userName: _resolveUserName(),
            title: _resolveHeaderTitle(),
            startDate: widget.startDate,
            endDate: widget.endDate,
            onDateRangeChanged: widget.onDateRangeChanged,
            onOpenPeriodoPicker: _openPeriodoPicker,
            onCreate: widget.onCreate,
            onMenuPressed: widget.onMenuPressed,
            onSearch: widget.onSearch,
            searchController: widget.searchController,
            onChat: widget.onChat,
            unreadChatCount: widget.unreadChatCount,
            chatButtonBuilder: (_, minExtent) => _buildChatBadgeButton(
              iconColor,
              isMobile: isMobile,
              compact: true,
              minExtent: minExtent,
            ),
            notificationsButton: widget.notificationsButton,
            onConfig: widget.onConfig,
            canEditTasks: widget.canEditTasks,
            onViewModeChanged: widget.onViewModeChanged,
            currentViewMode: widget.currentViewMode,
            onToggleGantt: widget.onToggleGantt,
            showGantt: widget.showGantt,
            ganttScale: widget.ganttScale,
            onGanttScaleChanged: widget.onGanttScaleChanged,
            onRefreshAtividades: widget.onRefreshAtividades,
            isAtividadesRefreshing: widget.isAtividadesRefreshing,
            isConflictFilterActive: widget.isConflictFilterActive,
            onClearConflictFilter: widget.onClearConflictFilter,
            syncStatusWidget: const SyncStatusWidget(),
            accountMenuBuilder: (_, minExtent) => _buildAccountMenuButton(
              iconColor,
              isMobile: isMobile,
              compact: true,
              minExtent: minExtent,
            ),
            onLogout: widget.onLogout,
            onOpenCommunity: () => HeaderBar.openVivaEngageCommunity(context),
            onInstallMobile: () => AppDownloadQrDialog.show(context),
            availableSegmentos: _segmentosDivisao,
            selectedSegmentoIds: _selectedSegmentoIds,
            divisaoLabel: _divisaoLabel,
            isSavingSegmentos: _isSavingSegmentos,
            onSegmentosChanged: _aplicarSegmentosSelecionados,
          );
        }

        return Container(
          // No mobile, deixe a altura se ajustar ao conteúdo para evitar overflow.
          height: isMobile ? null : 60,
          color: backgroundColor,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 8 : 16,
            vertical: isMobile ? 8 : 0,
          ),
          child: isMobile 
              ? _buildMobileHeader(context, textColor, iconColor)
              : _buildDesktopHeader(context, textColor, iconColor),
        );
          },
        );
      },
    );
  }

  Widget _buildMobileHeader(BuildContext context, Color textColor, Color iconColor) {
    final themeProvider = ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    final barBackground = ThemeService.getBarBackgroundColorSync(currentTheme);
    
    // Mobile: barra ergonômica com altura adequada para touch (50px)
    return Container(
      height: 50,
      color: barBackground,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Container(
            constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Esquerda: Botão Menu (Drawer) + Perfil Rápido
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(Icons.menu, color: iconColor, size: 22),
                      onPressed: widget.onMenuPressed,
                      tooltip: 'Menu do Sistema',
                      padding: const EdgeInsets.all(8),
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                    const SizedBox(width: 4),
                    _buildAccountMenuButton(iconColor, isMobile: true),
                  ],
                ),

                const SizedBox(width: 8),

                // Centro: Seletor de Segmentos da Divisão + Período + Controles Contextuais
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_segmentosDivisao.isNotEmpty) ...[
                      HeaderSegmentSelectorPill(
                        availableSegmentos: _segmentosDivisao,
                        selectedSegmentoIds: _selectedSegmentoIds,
                        divisaoLabel: _divisaoLabel,
                        isSaving: _isSavingSegmentos,
                        textColor: textColor,
                        iconColor: iconColor,
                        isMobile: true,
                        onApply: _aplicarSegmentosSelecionados,
                      ),
                      const SizedBox(width: 6),
                    ],
                    _buildPeriodoPickerButton(isMobile: true),
                    if (widget.isAtividadesScreen == true && widget.onRefreshAtividades != null) ...[
                      const SizedBox(width: 6),
                      _buildRefreshAtividadesButton(iconColor, isMobile: true),
                    ],
                    if (widget.isAtividadesScreen == true &&
                        widget.showGantt == true &&
                        widget.onGanttScaleChanged != null &&
                        widget.ganttScale != null) ...[
                      const SizedBox(width: 6),
                      _buildGanttScaleDropdown(
                        isMobile: true,
                        textColor: textColor,
                        iconColor: iconColor,
                      ),
                    ],
                  ],
                ),

                const SizedBox(width: 8),

                // Direita: Ações Rápidas (Conflitos, Criar, Chat, Config)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isConflictFilterActive)
                      _buildClearConflictButton(isMobile: true),
                    if (widget.canEditTasks)
                      IconButton(
                        icon: Icon(Icons.add_circle, color: iconColor, size: 22),
                        onPressed: widget.onCreate,
                        tooltip: 'Criar Tarefa',
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      ),
                    const SizedBox(width: 2),
                    _buildChatBadgeButton(iconColor, isMobile: true),
                    if (widget.notificationsButton != null) ...[
                      const SizedBox(width: 2),
                      widget.notificationsButton!,
                    ],
                    if (widget.canEditTasks) ...[
                      const SizedBox(width: 2),
                      IconButton(
                        icon: Icon(Icons.settings, color: iconColor, size: 20),
                        onPressed: widget.onConfig,
                        tooltip: 'Configurações',
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      ),
                    ],
                    const SizedBox(width: 4),
                    _buildCommunityTutorialsButton(isMobile: true),
                    const SizedBox(width: 2),
                    _buildDownloadMobileButton(iconColor, isMobile: true),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopHeader(BuildContext context, Color textColor, Color iconColor) {
    final themeProvider = ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    final backgroundColor = ThemeService.getBarBackgroundColorSync(currentTheme);
    final focusStyle = ButtonStyle(
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (!states.contains(WidgetState.focused)) return null;
        final contraste = ThemeData.estimateBrightnessForColor(backgroundColor) ==
                Brightness.dark
            ? Colors.white
            : TFPrimitiveColors.navy800;
        return BorderSide(color: contraste, width: 2);
      }),
    );
    
    // Verificar tipo de dispositivo
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isDesktop = Responsive.isDesktop(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isLargeDesktop = isDesktop && screenWidth >= 1280;
    
    // Detectar se é tablet mesmo quando em landscape (largura > 1024 mas altura < 1024)
    final isTabletLandscape = !isMobile && screenWidth >= 1024 && screenHeight < 1024;
    
    return Builder(
      builder: (context) => Row(
        children: [
          // Usuário e título
          CircleAvatar(
            radius: 16,
            backgroundColor: textColor,
            child: Icon(Icons.person, size: 20, color: backgroundColor),
          ),
          const SizedBox(width: 12),
          Text(
            _resolveUserName(),
            style: TextStyle(color: textColor, fontSize: 14),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Row(
              children: [
                if (_segmentosDivisao.isNotEmpty) ...[
                  Flexible(
                    child: Text(
                      _resolveHeaderTitle(),
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: HeaderSegmentSelectorPill(
                      availableSegmentos: _segmentosDivisao,
                      selectedSegmentoIds: _selectedSegmentoIds,
                      divisaoLabel: _divisaoLabel,
                      isSaving: _isSavingSegmentos,
                      textColor: textColor,
                      iconColor: iconColor,
                      isMobile: false,
                      onApply: _aplicarSegmentosSelecionados,
                    ),
                  ),
                  const Spacer(),
                ] else
                  Expanded(
                    child: Text(
                      _resolveHeaderTitle(),
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (widget.onSearch != null && !isMobile && !isTablet) ...[
                  const SizedBox(width: 12),
                  Flexible(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 200),
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: _buildSearchInput(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Seletor de visualização (apenas quando onViewModeChanged estiver definido E estiver na tela de atividades)
          if (widget.onViewModeChanged != null && 
              widget.currentViewMode != null && 
              widget.isAtividadesScreen == true &&
              !isMobile && 
              (isTablet || isTabletLandscape || isLargeDesktop)) ...[
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                color: textColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _kAtividadesViewModes
                    .map((m) => _buildViewModeButton(m.icon, m.label, m.mode))
                    .toList(),
              ),
            ),
          ],
          // Botão Atualizar Horas (antes das opções de visualização)
          if (widget.isHorasScreen == true && widget.onRefreshHoras != null &&
              !isMobile &&
              (isTablet || isTabletLandscape || isLargeDesktop)) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Atualizar dados',
              child: IconButton(
                icon: Icon(Icons.refresh, size: 20, color: iconColor),
                onPressed: widget.onRefreshHoras,
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(),
                tooltip: 'Atualizar dados',
              ),
            ),
          ],
          // Seletor de visualização Horas (referência: barra com ícones, estilo tela Atividades)
          if (widget.isHorasScreen == true &&
              widget.horasViewMode != null &&
              widget.onHorasViewModeChanged != null &&
              !isMobile &&
              (isTablet || isTabletLandscape || isLargeDesktop)) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHorasViewModeButton(iconColor, Icons.table_chart, 'Tabela', 'tabela'),
                  _buildHorasViewModeButton(iconColor, Icons.track_changes, 'Metas', 'metas'),
                ],
              ),
            ),
          ],
          // Botão Atualizar (apenas na tela de Atividades)
          if (widget.isAtividadesScreen == true && widget.onRefreshAtividades != null) ...[
            const SizedBox(width: 8),
            _buildRefreshAtividadesButton(iconColor, isMobile: false),
          ],
          // Botão para mostrar/ocultar Gantt (apenas quando o modo for 'split' E estiver na tela de atividades)
          if (widget.onToggleGantt != null && 
              widget.currentViewMode == 'split' && 
              widget.isAtividadesScreen == true) ...[
            const SizedBox(width: 8),
            _buildToggleGanttButton(iconColor),
            // Seletor de escala do Gantt (apenas quando o Gantt está visível)
            if (widget.showGantt == true && 
                widget.onGanttScaleChanged != null && 
                widget.ganttScale != null) ...[
              const SizedBox(width: 8),
              _buildGanttScaleDropdown(
                isMobile: false,
                textColor: textColor,
                iconColor: iconColor,
              ),
            ],
          ],
          const SizedBox(width: 20),
          // Seletor de datas (clicável)
          _buildPeriodoPickerButton(isMobile: false),
          const SizedBox(width: 8),
          // Widget de status de sincronização
          const SyncStatusWidget(),
          const SizedBox(width: 8),
          // Ações
          IconButton(
            icon: Icon(Icons.add_circle_outline, color: iconColor),
            onPressed: widget.canEditTasks ? widget.onCreate : null,
            tooltip: 'Criar',
            style: focusStyle,
          ),
          if (widget.isConflictFilterActive)
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: _buildClearConflictButton(isMobile: false),
            ),
          _buildChatBadgeButton(iconColor, isMobile: false, style: focusStyle),
          if (widget.notificationsButton != null)
            widget.notificationsButton!,
          if (widget.canEditTasks)
            IconButton(
              icon: Icon(Icons.settings, color: iconColor),
              onPressed: widget.onConfig,
              tooltip: 'Configurações',
            ),
          const SizedBox(width: 6),
          // Pílula em destaque para vídeos tutoriais e comunidade TaskFlow no Viva Engage
          _buildCommunityTutorialsButton(
            isMobile: false,
            compactLabel: screenWidth < 1120,
          ),
          const SizedBox(width: 4),
          // Botão para instalar no celular via QR Code (Android / iOS)
          _buildDownloadMobileButton(iconColor),
          const SizedBox(width: 8),
          // Menu do usuário com perfil e logout
          _buildAccountMenuButton(iconColor, isMobile: false),
        ],
      ),
    );
  }

  String _resolveUserName() {
    return AuthServiceSimples().getUserName() ??
        AuthServiceSimples().getUserEmail() ??
        'Usuário';
  }

  String _resolveHeaderTitle() {
    return _perfilTexto.isNotEmpty
        ? 'Programação Mensal: $_perfilTexto'
        : 'Programação Mensal';
  }

  Widget _buildViewModeButton(IconData icon, String tooltip, String mode) {
    final themeProvider = ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    final iconColor = ThemeService.getBarIconColorSync(currentTheme);

    final isSelected = widget.currentViewMode == mode;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () => widget.onViewModeChanged?.call(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? iconColor.withOpacity(0.2) : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(
            icon,
            color: isSelected ? iconColor : iconColor.withOpacity(0.7),
            size: 20,
          ),
        ),
      ),
    );
  }

  /// Botão de modo de visualização da tela Horas (ícone apenas, estilo referência).
  Widget _buildHorasViewModeButton(Color iconColor, IconData icon, String tooltip, String value) {
    final isSelected = widget.horasViewMode == value;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => widget.onHorasViewModeChanged?.call(value),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? iconColor.withOpacity(0.25) : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isSelected ? iconColor : iconColor.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCommunityTutorialsButton({
    bool isMobile = false,
    bool compactLabel = false,
  }) {
    return _VivaEngageTutorialsPillButton(
      isMobile: isMobile,
      compactLabel: compactLabel,
      onPressed: () => HeaderBar.openVivaEngageCommunity(context),
    );
  }

  Widget _buildDownloadMobileButton(Color iconColor, {bool isMobile = false}) {
    return IconButton(
      tooltip: 'Instalar no Celular (QR Codes Android e iOS)',
      icon: Icon(
        Icons.install_mobile_rounded,
        color: iconColor,
        size: isMobile ? 20 : 22,
      ),
      padding: isMobile ? const EdgeInsets.symmetric(horizontal: 2) : const EdgeInsets.all(8),
      constraints: isMobile ? const BoxConstraints(minWidth: 36, minHeight: 36) : const BoxConstraints(),
      onPressed: () => AppDownloadQrDialog.show(context),
    );
  }

  Future<void> _openPeriodoPicker() async {
    final picked = await showTFPeriodoPicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: widget.startDate,
        end: widget.endDate,
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      widget.onDateRangeChanged(picked.start, picked.end);
    }
  }

  Future<void> _handleAccountMenuSelection(String value) async {
    if (value == 'perfil') {
      final resultado = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const PerfilUsuarioView(),
        ),
      );
      if (resultado == true) {
        if (widget.onPerfilUpdated != null) {
          await widget.onPerfilUpdated!();
        }
        if (mounted) {
          await _carregarPerfilUsuario(forceReloadSegmentos: true);
        }
      }
    } else if (value == 'logout') {
      widget.onLogout?.call();
    }
  }

  Widget _buildSearchInput() {
    return TextField(
      controller: widget.searchController,
      onChanged: widget.onSearch,
      decoration: const InputDecoration(
        hintText: 'Buscar...',
        prefixIcon: Icon(Icons.search, size: 18),
        border: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      style: const TextStyle(fontSize: 12),
    );
  }

  Widget _buildPeriodoPickerButton({required bool isMobile}) {
    if (isMobile) {
      return InkWell(
        onTap: _openPeriodoPicker,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today, size: 14, color: Colors.black87),
              const SizedBox(width: 6),
              Text(
                '${_formatHeaderShortDate(widget.startDate)} - ${_formatHeaderShortDate(widget.endDate)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return InkWell(
      onTap: _openPeriodoPicker,
      onFocusChange: (focused) => setState(() => _focoNoPeriodoDesktop = focused),
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final tf = context.tfColors;
          final pillBg = isDark ? tf.surfaceElevated : Colors.white;
          final pillFg = isDark ? tf.textPrimary : const Color(0xFF111827);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            foregroundDecoration: _focoNoPeriodoDesktop
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isDark ? tf.textPrimary : TFPrimitiveColors.navy800,
                      width: 2,
                    ),
                  )
                : null,
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(6),
              border: isDark
                  ? Border.all(color: tf.borderDefault, width: 1)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_formatHeaderDate(widget.startDate)} a ${_formatHeaderDate(widget.endDate)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: pillFg,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.calendar_today, size: 15, color: pillFg),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRefreshAtividadesButton(
    Color iconColor, {
    required bool isMobile,
  }) {
    return Tooltip(
      message: 'Atualizar dados',
      child: widget.isAtividadesRefreshing
          ? SizedBox(
              width: isMobile ? 18 : 20,
              height: isMobile ? 18 : 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: isMobile
                    ? null
                    : AlwaysStoppedAnimation<Color>(iconColor),
              ),
            )
          : IconButton(
              icon: Icon(Icons.refresh, size: isMobile ? 19 : 20, color: iconColor),
              onPressed: () async {
                await widget.onRefreshAtividades?.call();
              },
              padding: isMobile ? EdgeInsets.zero : const EdgeInsets.all(8),
              constraints: isMobile
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : const BoxConstraints(),
              tooltip: isMobile ? null : 'Atualizar dados',
            ),
    );
  }

  Widget _buildToggleGanttButton(Color iconColor) {
    return Tooltip(
      message: widget.showGantt == true ? 'Ocultar Gantt' : 'Mostrar Gantt',
      child: IconButton(
        icon: Icon(
          widget.showGantt == true ? Icons.timeline : Icons.timeline_outlined,
          color: iconColor,
          size: 20,
        ),
        onPressed: widget.onToggleGantt,
        padding: const EdgeInsets.all(8),
        constraints: const BoxConstraints(),
      ),
    );
  }

  Widget _buildGanttScaleDropdown({
    required bool isMobile,
    required Color textColor,
    required Color iconColor,
  }) {
    final currentValue = widget.ganttScale == GanttScale.hourly
        ? GanttScale.daily
        : widget.ganttScale;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isMobile ? Colors.white : textColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(isMobile ? 6 : 4),
      ),
      child: DropdownButton<GanttScale>(
        value: currentValue,
        isDense: true,
        underline: const SizedBox.shrink(),
        dropdownColor: Colors.white,
        icon: Icon(
          Icons.arrow_drop_down,
          color: isMobile ? Colors.black87 : Colors.white,
          size: isMobile ? 18 : 20,
        ),
        style: TextStyle(
          fontSize: isMobile ? 11 : 12,
          color: isMobile ? Colors.black87 : Colors.white,
          fontWeight: isMobile ? FontWeight.w600 : FontWeight.w500,
        ),
        selectedItemBuilder: isMobile
            ? null
            : (context) => _kGanttScaleOptions
                .map(
                  (opt) => Text(
                    opt.desktopLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
                .toList(),
        items: _kGanttScaleOptions
            .map(
              (opt) => DropdownMenuItem<GanttScale>(
                value: opt.scale,
                child: Text(
                  isMobile ? opt.mobileLabel : opt.desktopLabel,
                  style: TextStyle(
                    color: Colors.grey[900],
                    fontSize: isMobile ? 12 : 13,
                  ),
                ),
              ),
            )
            .toList(),
        onChanged: (v) {
          if (v != null) widget.onGanttScaleChanged!(v);
        },
      ),
    );
  }

  Widget _buildClearConflictButton({required bool isMobile}) {
    if (isMobile) {
      return IconButton(
        icon: const Icon(Icons.filter_alt_off, color: Colors.redAccent, size: 20),
        onPressed: widget.onClearConflictFilter,
        tooltip: 'Limpar Filtro',
        padding: const EdgeInsets.symmetric(horizontal: 2),
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      );
    }
    return ElevatedButton.icon(
      onPressed: widget.onClearConflictFilter,
      icon: const Icon(Icons.filter_alt_off, size: 18),
      label: const Text('Limpar Filtro'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    );
  }

  Widget _buildChatBadgeButton(
    Color iconColor, {
    required bool isMobile,
    bool compact = false,
    double minExtent = 36,
    ButtonStyle? style,
  }) {
    return ListenableBuilder(
      listenable: UnreadChatManager(),
      builder: (context, _) {
        final unread = UnreadChatManager().isInitialized
            ? UnreadChatManager().totalUnread
            : widget.unreadChatCount;
        return Badge(
          isLabelVisible: unread > 0,
          label: Text(
            unread > 99 ? '99+' : '$unread',
            style: TextStyle(
              fontSize: isMobile ? 9 : 10,
              color: Colors.white,
              fontWeight: compact ? FontWeight.w600 : null,
            ),
          ),
          backgroundColor: Colors.red,
          child: compact
              ? _buildLightCompactIconButton(
                  icon: isMobile ? Icons.chat_bubble_outline : Icons.chat,
                  iconColor: iconColor,
                  tooltip: 'Chat',
                  onPressed: widget.onChat,
                  iconSize: 20,
                  minExtent: minExtent,
                )
              : IconButton(
                  icon: Icon(
                    isMobile ? Icons.chat_bubble_outline : Icons.chat,
                    color: iconColor,
                    size: isMobile ? 20 : null,
                  ),
                  onPressed: widget.onChat,
                  tooltip: 'Chat',
                  style: style,
                  padding: isMobile ? const EdgeInsets.symmetric(horizontal: 2) : null,
                  constraints: isMobile
                      ? const BoxConstraints(minWidth: 36, minHeight: 36)
                      : null,
                ),
        );
      },
    );
  }

  Widget _buildAccountMenuButton(
    Color iconColor, {
    required bool isMobile,
    bool compact = false,
    double minExtent = 36,
  }) {
    final userName = AuthServiceSimples().getUserName() ?? 'U';
    return _buildHeaderAccountMenu(
      iconColor: iconColor,
      userName: userName,
      isMobile: isMobile,
      compact: compact,
      minExtent: minExtent,
      hasLogout: widget.onLogout != null,
      onSelected: _handleAccountMenuSelection,
    );
  }
}

Widget _buildLightCompactIconButton({
  required IconData icon,
  required Color iconColor,
  required String tooltip,
  required VoidCallback? onPressed,
  double iconSize = 20,
  double minExtent = 36,
  Color? backgroundColor,
}) {
  final effectiveColor =
      onPressed == null ? iconColor.withValues(alpha: 0.45) : iconColor;
  return IconButton(
    icon: Icon(icon, color: effectiveColor, size: iconSize),
    onPressed: onPressed,
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: backgroundColor,
      foregroundColor: effectiveColor,
      disabledForegroundColor: iconColor.withValues(alpha: 0.45),
      minimumSize: Size(minExtent, minExtent),
      fixedSize: Size(minExtent, minExtent),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );
}

Widget _buildHeaderAccountMenu({
  required Color iconColor,
  required String userName,
  required bool isMobile,
  required bool compact,
  required double minExtent,
  required bool hasLogout,
  required ValueChanged<String> onSelected,
}) {
  final initial =
      userName.isNotEmpty ? userName.substring(0, 1).toUpperCase() : 'U';
  final itemTextStyle = compact
      ? TextStyle(
          fontSize: isMobile ? 13 : 14,
          color: const Color(0xFF111827),
        )
      : (isMobile ? const TextStyle(fontSize: 13) : null);

  PopupMenuItem<String> buildItem(
    String value,
    IconData icon,
    Color color,
    String label,
  ) => PopupMenuItem<String>(
    value: value,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: isMobile ? 18 : 20, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: itemTextStyle,
          ),
        ),
      ],
    ),
  );

  List<PopupMenuEntry<String>> buildItems(BuildContext context) => [
    buildItem('perfil', Icons.person, Colors.blue, 'Meu Perfil'),
    if (hasLogout) buildItem('logout', Icons.logout, Colors.red, 'Sair'),
  ];

  if (!compact && !isMobile) {
    return PopupMenuButton<String>(
      icon: Icon(Icons.account_circle, color: iconColor),
      color: Colors.white,
      itemBuilder: buildItems,
      onSelected: onSelected,
    );
  }

  final avatarText = Text(
    initial,
    style: TextStyle(
      color: iconColor,
      fontSize: 12,
      fontWeight: FontWeight.bold,
    ),
  );
  final mobileAvatar = CircleAvatar(
    radius: compact ? 13 : 14,
    backgroundColor: iconColor.withValues(alpha: 0.2),
    child: compact
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: avatarText,
            ),
          )
        : avatarText,
  );

  return PopupMenuButton<String>(
    tooltip: compact ? 'Conta do usuário' : null,
    offset: Offset(0, compact ? 40 : 42),
    color: Colors.white,
    itemBuilder: buildItems,
    onSelected: onSelected,
    child: compact
        ? SizedBox(
            width: minExtent,
            height: minExtent,
            child: Center(
              child: isMobile
                  ? mobileAvatar
                  : Icon(Icons.account_circle, color: iconColor, size: 22),
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: mobileAvatar,
          ),
  );
}

/// Composição visual pura do cabeçalho Claro no fluxo de Atividades.
/// Permite reutilizar os callbacks do [HeaderBar] em produção e testar o
/// layout responsivo offline sem acoplar serviços de rede/autenticação.
class HeaderBarLightAtividadesLayout extends StatelessWidget {
  final Color backgroundColor;
  final Color textColor;
  final Color iconColor;
  final bool isMobile;
  final String userName;
  final String title;
  final DateTime startDate;
  final DateTime endDate;
  final Function(DateTime, DateTime) onDateRangeChanged;
  final VoidCallback? onOpenPeriodoPicker;
  final VoidCallback onCreate;
  final VoidCallback? onMenuPressed;
  final Function(String)? onSearch;
  final TextEditingController? searchController;
  final VoidCallback? onChat;
  final int unreadChatCount;
  final Widget Function(BuildContext context, double minExtent)?
      chatButtonBuilder;
  final Widget? notificationsButton;
  final VoidCallback? onConfig;
  final bool canEditTasks;
  final Function(String)? onViewModeChanged;
  final String? currentViewMode;
  final VoidCallback? onToggleGantt;
  final bool? showGantt;
  final GanttScale? ganttScale;
  final ValueChanged<GanttScale>? onGanttScaleChanged;
  final Future<void> Function()? onRefreshAtividades;
  final bool isAtividadesRefreshing;
  final bool isConflictFilterActive;
  final VoidCallback? onClearConflictFilter;
  final Widget syncStatusWidget;
  final Widget Function(BuildContext context, double minExtent)?
      accountMenuBuilder;
  final VoidCallback? onOpenPerfil;
  final VoidCallback? onLogout;
  final VoidCallback? onOpenCommunity;
  final VoidCallback? onInstallMobile;
  final List<Segmento> availableSegmentos;
  final Set<String> selectedSegmentoIds;
  final String divisaoLabel;
  final bool isSavingSegmentos;
  final Future<void> Function(Set<String>)? onSegmentosChanged;

  const HeaderBarLightAtividadesLayout({
    super.key,
    this.backgroundColor = const Color(0xFF1E3A5F),
    this.textColor = Colors.white,
    this.iconColor = Colors.white,
    required this.isMobile,
    this.userName = 'Usuário',
    this.title = 'Programação Mensal',
    required this.startDate,
    required this.endDate,
    required this.onDateRangeChanged,
    this.onOpenPeriodoPicker,
    required this.onCreate,
    this.onMenuPressed,
    this.onSearch,
    this.searchController,
    this.onChat,
    this.unreadChatCount = 0,
    this.chatButtonBuilder,
    this.notificationsButton,
    this.onConfig,
    this.canEditTasks = true,
    this.onViewModeChanged,
    this.currentViewMode,
    this.onToggleGantt,
    this.showGantt,
    this.ganttScale,
    this.onGanttScaleChanged,
    this.onRefreshAtividades,
    this.isAtividadesRefreshing = false,
    this.isConflictFilterActive = false,
    this.onClearConflictFilter,
    this.syncStatusWidget = const SizedBox.shrink(),
    this.accountMenuBuilder,
    this.onOpenPerfil,
    this.onLogout,
    this.onOpenCommunity,
    this.onInstallMobile,
    this.availableSegmentos = const [],
    this.selectedSegmentoIds = const {},
    this.divisaoLabel = '',
    this.isSavingSegmentos = false,
    this.onSegmentosChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (isMobile) {
      return _buildMobile(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final isTablet = Responsive.isTablet(context);
        final isDesktop = Responsive.isDesktop(context);
        final isLargeDesktop = isDesktop && screenWidth >= 1280;
        final isTabletLandscape = screenWidth >= 1024 && screenHeight < 1024;

        final showViewModes =
            onViewModeChanged != null &&
            currentViewMode != null &&
            (isTablet || isTabletLandscape || isLargeDesktop);
        final showSearch = onSearch != null && !isTablet;
        final showRefresh = onRefreshAtividades != null;
        final showToggleGantt =
            onToggleGantt != null && currentViewMode == 'split';
        final showGanttScale =
            showToggleGantt &&
            showGantt == true &&
            onGanttScaleChanged != null &&
            ganttScale != null;

        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : screenWidth;
        final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
        final estimatedSingleRowWidth = _estimateDesktopSingleRowWidth(
          textScale: textScale,
          showViewModes: showViewModes,
          showSearch: showSearch,
          showRefresh: showRefresh,
          showToggleGantt: showToggleGantt,
          showGanttScale: showGanttScale,
        );

        final useSingleRow =
            textScale <= 1.25 && availableWidth >= estimatedSingleRowWidth;

        return _buildDesktop(
          context,
          availableWidth: availableWidth,
          useSingleRow: useSingleRow,
          showViewModes: showViewModes,
          showSearch: showSearch,
          showRefresh: showRefresh,
          showToggleGantt: showToggleGantt,
          showGanttScale: showGanttScale,
        );
      },
    );
  }

  double _estimateDesktopSingleRowWidth({
    required double textScale,
    required bool showViewModes,
    required bool showSearch,
    required bool showRefresh,
    required bool showToggleGantt,
    required bool showGanttScale,
  }) {
    double width = 24 + (showSearch ? 330 : 210);
    if (showViewModes) width += 224;
    if (showRefresh) width += 42;
    if (showToggleGantt) width += 40;
    if (showGanttScale) width += 136 * textScale;
    width += 176 * textScale + 16;
    if (syncStatusWidget is! SizedBox) width += 80 * textScale;
    if (isConflictFilterActive) width += 138 * textScale;
    width += 40 + 42 + 40 + 36 + (116 * textScale);
    if (availableSegmentos.isNotEmpty) width += 150 * textScale;
    if (notificationsButton != null) width += 48;
    if (canEditTasks) width += 40;
    return width;
  }

  Future<void> _handlePeriodoTap(BuildContext context) async {
    if (onOpenPeriodoPicker != null) {
      onOpenPeriodoPicker!();
      return;
    }
    final picked = await showTFPeriodoPicker(
      context: context,
      initialDateRange: DateTimeRange(start: startDate, end: endDate),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      onDateRangeChanged(picked.start, picked.end);
    }
  }

  Widget _buildChatButton(BuildContext context, {required double minExtent}) {
    if (chatButtonBuilder != null) {
      return chatButtonBuilder!(context, minExtent);
    }
    return Badge(
      isLabelVisible: unreadChatCount > 0,
      label: Text(
        unreadChatCount > 99 ? '99+' : '$unreadChatCount',
        style: TextStyle(
          fontSize: isMobile ? 9 : 10,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: Colors.red,
      child: _buildLightCompactIconButton(
        icon: isMobile ? Icons.chat_bubble_outline : Icons.chat,
        iconColor: iconColor,
        tooltip: 'Chat',
        onPressed: onChat,
        iconSize: 20,
        minExtent: minExtent,
      ),
    );
  }

  Widget _buildAccountButton(
    BuildContext context, {
    required double minExtent,
  }) {
    if (accountMenuBuilder != null) {
      return accountMenuBuilder!(context, minExtent);
    }
    return _buildHeaderAccountMenu(
      iconColor: iconColor,
      userName: userName,
      isMobile: isMobile,
      compact: true,
      minExtent: minExtent,
      hasLogout: onLogout != null,
      onSelected: (value) {
        if (value == 'perfil') {
          onOpenPerfil?.call();
        } else if (value == 'logout') {
          onLogout?.call();
        }
      },
    );
  }

  Widget _buildMobile(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final minExtent = screenWidth >= 350 ? 38.0 : 36.0;
    final showRefresh = onRefreshAtividades != null;
    final showGanttScale =
        showGantt == true &&
        onGanttScaleChanged != null &&
        ganttScale != null;

    return Material(
      color: backgroundColor,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Linha 1: navegação primária e sinalização sempre na área de toque
              Row(
                children: [
                  _buildLightCompactIconButton(
                    icon: Icons.menu,
                    iconColor: iconColor,
                    tooltip: 'Menu do Sistema',
                    onPressed: onMenuPressed,
                    iconSize: 22,
                    minExtent: minExtent,
                  ),
                  const SizedBox(width: 2),
                  _buildAccountButton(context, minExtent: 34),
                  const Spacer(),
                  if (canEditTasks) ...[
                    _buildLightCompactIconButton(
                      icon: Icons.add_circle,
                      iconColor: iconColor,
                      tooltip: 'Criar Tarefa',
                      onPressed: onCreate,
                      iconSize: 21,
                      minExtent: minExtent,
                    ),
                    const SizedBox(width: 2),
                  ],
                  _buildChatButton(context, minExtent: minExtent),
                  if (notificationsButton != null) ...[
                    const SizedBox(width: 6),
                    _buildNotificationsSlot(minExtent: minExtent),
                  ],
                  if (canEditTasks) ...[
                    const SizedBox(width: 2),
                    _buildLightCompactIconButton(
                      icon: Icons.settings,
                      iconColor: iconColor,
                      tooltip: 'Configurações',
                      onPressed: onConfig,
                      minExtent: minExtent,
                    ),
                  ],
                ],
              ),
              // Linha 2: controles contextuais (período, conflito, atualização, escala Gantt)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.only(top: 5),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: iconColor.withValues(alpha: 0.16)),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (availableSegmentos.isNotEmpty) ...[
                        HeaderSegmentSelectorPill(
                          availableSegmentos: availableSegmentos,
                          selectedSegmentoIds: selectedSegmentoIds,
                          divisaoLabel: divisaoLabel,
                          isSaving: isSavingSegmentos,
                          textColor: textColor,
                          iconColor: iconColor,
                          isMobile: true,
                          onApply: onSegmentosChanged,
                        ),
                        const SizedBox(width: 6),
                      ],
                      _buildPeriodoPill(context, mobile: true),
                      if (isConflictFilterActive) ...[
                        const SizedBox(width: 6),
                        _buildClearConflict(mobile: true),
                      ],
                      if (showRefresh) ...[
                        const SizedBox(width: 6),
                        _buildRefresh(minExtent: 34),
                      ],
                      if (showGanttScale) ...[
                        const SizedBox(width: 6),
                        _buildGanttScale(mobile: true),
                      ],
                      const SizedBox(width: 6),
                      _buildCommunityTutorials(context, minExtent: 34, mobile: true),
                      const SizedBox(width: 6),
                      _buildInstallMobile(minExtent: 34, mobile: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktop(
    BuildContext context, {
    required double availableWidth,
    required bool useSingleRow,
    required bool showViewModes,
    required bool showSearch,
    required bool showRefresh,
    required bool showToggleGantt,
    required bool showGanttScale,
  }) {
    final useStackedIdentity =
        !useSingleRow || availableWidth < 1600 || showSearch;

    Widget buildSearchBox({double? width, required double radius}) => ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: width ?? 0,
            maxWidth: width ?? 150,
            minHeight: 34,
            maxHeight: 34,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: TextField(
              controller: searchController,
              onChanged: onSearch,
              decoration: const InputDecoration(
                hintText: 'Buscar...',
                prefixIcon: Icon(Icons.search, size: 18),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        );

    final showSegmentSelector = availableSegmentos.isNotEmpty;
    final showInlineSegmentOnTopRow =
        showSegmentSelector && availableWidth >= 960;

    final identityTextColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: textColor,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          userName,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.85),
            fontSize: 11,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    final identityContent = <Widget>[
      CircleAvatar(
        radius: 15,
        backgroundColor: textColor,
        child: Icon(Icons.person, size: 18, color: backgroundColor),
      ),
      const SizedBox(width: 8),
      if (useStackedIdentity)
        if (showInlineSegmentOnTopRow)
          Flexible(child: identityTextColumn)
        else
          Expanded(child: identityTextColumn)
      else ...[
        Flexible(
          flex: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              userName,
              style: TextStyle(color: textColor, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (showInlineSegmentOnTopRow)
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          )
        else
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      if (showInlineSegmentOnTopRow) ...[
        const SizedBox(width: 8),
        Flexible(
          child: HeaderSegmentSelectorPill(
            availableSegmentos: availableSegmentos,
            selectedSegmentoIds: selectedSegmentoIds,
            divisaoLabel: divisaoLabel,
            isSaving: isSavingSegmentos,
            textColor: textColor,
            iconColor: iconColor,
            isMobile: false,
            onApply: onSegmentosChanged,
          ),
        ),
      ],
    ];

    final actionExtent = useSingleRow ? 36.0 : 38.0;
    final primaryActions = <Widget>[
      _buildLightCompactIconButton(
        icon: Icons.add_circle_outline,
        iconColor: iconColor,
        tooltip: 'Criar',
        onPressed: canEditTasks ? onCreate : null,
        iconSize: 21,
        minExtent: actionExtent,
      ),
      const SizedBox(width: 2),
      _buildChatButton(context, minExtent: actionExtent),
      if (notificationsButton != null) ...[
        const SizedBox(width: 4),
        _buildNotificationsSlot(minExtent: actionExtent),
      ],
      if (canEditTasks) ...[
        const SizedBox(width: 2),
        _buildLightCompactIconButton(
          icon: Icons.settings,
          iconColor: iconColor,
          tooltip: 'Configurações',
          onPressed: onConfig,
          minExtent: actionExtent,
        ),
      ],
      const SizedBox(width: 2),
      _buildCommunityTutorials(
        context,
        minExtent: actionExtent,
        mobile: false,
        compactLabel: availableWidth < 920,
      ),
      const SizedBox(width: 2),
      _buildInstallMobile(minExtent: actionExtent, mobile: false),
      const SizedBox(width: 2),
      _buildAccountButton(context, minExtent: actionExtent),
    ];

    if (useSingleRow) {
      return Material(
        color: backgroundColor,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    ...identityContent,
                    if (showSearch) ...[
                      const SizedBox(width: 8),
                      Flexible(child: buildSearchBox(radius: 4)),
                    ],
                  ],
                ),
              ),
              if (showViewModes) ...[
                const SizedBox(width: 8),
                _buildViewModeBar(),
              ],
              if (showRefresh) ...[
                const SizedBox(width: 6),
                _buildRefresh(),
              ],
              if (showToggleGantt) ...[
                const SizedBox(width: 4),
                _buildToggleGantt(),
                if (showGanttScale) ...[
                  const SizedBox(width: 4),
                  _buildGanttScale(mobile: false),
                ],
              ],
              const SizedBox(width: 8),
              _buildPeriodoPill(context, mobile: false),
              const SizedBox(width: 6),
              syncStatusWidget,
              if (isConflictFilterActive) ...[
                const SizedBox(width: 6),
                _buildClearConflict(mobile: false),
              ],
              const SizedBox(width: 4),
              ...primaryActions,
            ],
          ),
        ),
      );
    }

    return Material(
      color: backgroundColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (showInlineSegmentOnTopRow)
                  Expanded(
                    child: Row(
                      children: identityContent,
                    ),
                  )
                else
                  ...identityContent,
                const SizedBox(width: 8),
                ...primaryActions,
              ],
            ),
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: iconColor.withValues(alpha: 0.16)),
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (showSegmentSelector && !showInlineSegmentOnTopRow)
                    HeaderSegmentSelectorPill(
                      availableSegmentos: availableSegmentos,
                      selectedSegmentoIds: selectedSegmentoIds,
                      divisaoLabel: divisaoLabel,
                      isSaving: isSavingSegmentos,
                      textColor: textColor,
                      iconColor: iconColor,
                      isMobile: false,
                      onApply: onSegmentosChanged,
                    ),
                  _buildPeriodoPill(context, mobile: false),
                  if (showViewModes) _buildViewModeMenu(),
                  if (showRefresh) _buildRefresh(),
                  if (showToggleGantt) _buildToggleGantt(),
                  if (showToggleGantt && showGanttScale)
                    _buildGanttScale(mobile: false),
                  if (isConflictFilterActive) _buildClearConflict(mobile: false),
                  syncStatusWidget,
                  if (showSearch) buildSearchBox(width: 180, radius: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationsSlot({double minExtent = 36}) {
    return IconTheme.merge(
      data: IconThemeData(color: iconColor, size: 20),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: iconColor,
            minimumSize: Size(minExtent, minExtent),
            padding: const EdgeInsets.all(6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        child: notificationsButton!,
      ),
    );
  }

  Widget _buildCommunityTutorials(
    BuildContext context, {
    required double minExtent,
    required bool mobile,
    bool compactLabel = false,
  }) {
    return _VivaEngageTutorialsPillButton(
      isMobile: mobile,
      compactLabel: compactLabel,
      onPressed:
          onOpenCommunity ?? () => HeaderBar.openVivaEngageCommunity(context),
    );
  }

  Widget _buildInstallMobile({
    required double minExtent,
    required bool mobile,
  }) {
    return _buildLightCompactIconButton(
      icon: Icons.install_mobile_rounded,
      iconColor: iconColor,
      tooltip: 'Instalar no Celular (QR Codes Android e iOS)',
      onPressed: onInstallMobile,
      iconSize: mobile ? 19 : 20,
      minExtent: minExtent,
    );
  }

  Widget _buildPeriodoPill(BuildContext context, {required bool mobile}) {
    final label = mobile
        ? '${_formatHeaderShortDate(startDate)} - ${_formatHeaderShortDate(endDate)}'
        : '${_formatHeaderDate(startDate)} a ${_formatHeaderDate(endDate)}';
    const pillFg = Color(0xFF111827);

    return Tooltip(
      message: 'Selecionar período',
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(mobile ? 8 : 6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _handlePeriodoTap(context),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: mobile ? 8 : 10,
              vertical: mobile ? 5 : 6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mobile) ...[
                  const Icon(Icons.calendar_today, size: 14, color: pillFg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: pillFg,
                  ),
                ),
                if (!mobile) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.calendar_today, size: 14, color: pillFg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRefresh({double minExtent = 36}) {
    if (isAtividadesRefreshing) {
      return Tooltip(
        message: 'Atualizar dados',
        child: SizedBox(
          width: minExtent,
          height: minExtent,
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(iconColor),
              ),
            ),
          ),
        ),
      );
    }
    return _buildLightCompactIconButton(
      icon: Icons.refresh,
      iconColor: iconColor,
      tooltip: 'Atualizar dados',
      onPressed: () {
        onRefreshAtividades?.call();
      },
      iconSize: 19,
      minExtent: minExtent,
    );
  }

  Widget _buildToggleGantt() {
    return _buildLightCompactIconButton(
      icon: showGantt == true ? Icons.timeline : Icons.timeline_outlined,
      iconColor: iconColor,
      tooltip: showGantt == true ? 'Ocultar Gantt' : 'Mostrar Gantt',
      onPressed: onToggleGantt,
    );
  }

  Widget _buildGanttScale({required bool mobile}) {
    final currentValue =
        ganttScale == GanttScale.hourly ? GanttScale.daily : ganttScale;
    final fgColor = mobile ? const Color(0xFF111827) : textColor;
    final arrowColor = mobile ? const Color(0xFF111827) : iconColor;
    final fontSize = mobile ? 11.0 : 12.0;

    return Tooltip(
      message: 'Escala do Gantt',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: mobile ? Colors.white : textColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
          border: mobile
              ? null
              : Border.all(color: textColor.withValues(alpha: 0.22), width: 1),
        ),
        child: DropdownButton<GanttScale>(
          value: currentValue,
          isDense: true,
          itemHeight: null,
          underline: const SizedBox.shrink(),
          dropdownColor: Colors.white,
          icon: Icon(Icons.arrow_drop_down, size: 18, color: arrowColor),
          style: TextStyle(
            fontSize: fontSize,
            color: fgColor,
            fontWeight: FontWeight.w600,
          ),
          selectedItemBuilder: (context) => _kGanttScaleOptions
              .map(
                (opt) => Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    mobile ? opt.mobileLabel : opt.desktopLabel,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
          items: _kGanttScaleOptions
              .map(
                (opt) => DropdownMenuItem<GanttScale>(
                  value: opt.scale,
                  child: Text(
                    mobile ? opt.mobileLabel : opt.desktopLabel,
                    style: TextStyle(
                      color: Colors.grey[900],
                      fontSize: mobile ? 12 : 13,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onGanttScaleChanged!(v);
          },
        ),
      ),
    );
  }

  Widget _buildViewModeBar() {
    return Container(
      decoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: _kAtividadesViewModes.map((item) {
          final isSelected = currentViewMode == item.mode;
          return Tooltip(
            message: item.label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onViewModeChanged?.call(item.mode),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? iconColor.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    item.icon,
                    color: isSelected
                        ? iconColor
                        : iconColor.withValues(alpha: 0.72),
                    size: 19,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildViewModeMenu() {
    final current = _kAtividadesViewModes.firstWhere(
      (m) => m.mode == currentViewMode,
      orElse: () => _kAtividadesViewModes.first,
    );
    return PopupMenuButton<String>(
      tooltip: 'Modo de visualização',
      offset: const Offset(0, 40),
      color: Colors.white,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 360),
      onSelected: (mode) => onViewModeChanged?.call(mode),
      itemBuilder: (context) => _kAtividadesViewModes.map((item) {
        final isSelected = item.mode == currentViewMode;
        return PopupMenuItem<String>(
          value: item.mode,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: 18,
                color: isSelected
                    ? const Color(0xFF1E3A5F)
                    : const Color(0xFF475569),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  item.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: const Color(0xFF111827),
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                const Icon(Icons.check, size: 16, color: Color(0xFF1E3A5F)),
              ],
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: textColor.withValues(alpha: 0.22),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(current.icon, size: 16, color: iconColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                current.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 18, color: iconColor),
          ],
        ),
      ),
    );
  }

  Widget _buildClearConflict({required bool mobile}) {
    if (mobile) {
      return _buildLightCompactIconButton(
        icon: Icons.filter_alt_off,
        iconColor: Colors.white,
        backgroundColor: const Color(0xFFDC2626),
        tooltip: 'Limpar Filtro',
        onPressed: onClearConflictFilter,
        iconSize: 18,
        minExtent: 34,
      );
    }
    return Tooltip(
      message: 'Limpar Filtro',
      child: ElevatedButton.icon(
        onPressed: onClearConflictFilter,
        icon: const Icon(Icons.filter_alt_off, size: 16),
        label: const Text(
          'Limpar Filtro',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFDC2626),
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
    );
  }
}

class _VivaEngageTutorialsPillButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool isMobile;
  final bool compactLabel;

  const _VivaEngageTutorialsPillButton({
    required this.onPressed,
    this.isMobile = false,
    this.compactLabel = false,
  });

  @override
  State<_VivaEngageTutorialsPillButton> createState() =>
      _VivaEngageTutorialsPillButtonState();
}

class _VivaEngageTutorialsPillButtonState
    extends State<_VivaEngageTutorialsPillButton> {
  bool _isFocused = false;
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = _isHovered
        ? TFPrimitiveColors.amber100
        : TFPrimitiveColors.amber400;
    const fgColor = TFPrimitiveColors.navy900;

    return Semantics(
      button: true,
      label: HeaderBar.vivaEngageTooltip,
      child: Tooltip(
        message: HeaderBar.vivaEngageTooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('header_viva_engage_tutorials_pill'),
            onTap: widget.onPressed,
            onHover: (hovered) {
              if (_isHovered != hovered) {
                setState(() => _isHovered = hovered);
              }
            },
            onFocusChange: (focused) {
              if (_isFocused != focused) {
                setState(() => _isFocused = focused);
              }
            },
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              constraints: BoxConstraints(
                minHeight: widget.isMobile ? 30 : 32,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: widget.isMobile ? 7 : 8,
                vertical: widget.isMobile ? 4 : 5,
              ),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _isFocused
                      ? Colors.white
                      : TFPrimitiveColors.amber100,
                  width: _isFocused ? 2.0 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_circle_fill_rounded,
                    size: widget.isMobile ? 15 : 16,
                    color: fgColor,
                  ),
                  if (!widget.compactLabel) ...[
                    const SizedBox(width: 4),
                    Text(
                      'Tutoriais',
                      maxLines: 1,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: widget.isMobile ? 11 : 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.1,
                        height: 1.1,
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: TFPrimitiveColors.navy900,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'NOVO',
                      maxLines: 1,
                      style: TextStyle(
                        color: TFPrimitiveColors.amber100,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        height: 1.0,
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
}

/// Pílula compacta no `HeaderBar` logo após a informação do usuário para
/// selecionar rapidamente um ou mais segmentos vinculados à divisão atual do perfil.
class HeaderSegmentSelectorPill extends StatefulWidget {
  final List<Segmento> availableSegmentos;
  final Set<String> selectedSegmentoIds;
  final String divisaoLabel;
  final bool isSaving;
  final Color textColor;
  final Color iconColor;
  final bool isMobile;
  final Future<void> Function(Set<String>)? onApply;

  const HeaderSegmentSelectorPill({
    super.key,
    required this.availableSegmentos,
    required this.selectedSegmentoIds,
    this.divisaoLabel = '',
    this.isSaving = false,
    this.textColor = Colors.white,
    this.iconColor = Colors.white,
    this.isMobile = false,
    this.onApply,
  });

  @override
  State<HeaderSegmentSelectorPill> createState() =>
      _HeaderSegmentSelectorPillState();
}

class _HeaderSegmentSelectorPillState extends State<HeaderSegmentSelectorPill> {
  bool _isFocused = false;
  bool _isHovered = false;

  List<Segmento> get _selectedItems => widget.availableSegmentos
      .where((s) => widget.selectedSegmentoIds.contains(s.id))
      .toList();

  String _buildLabel() {
    final total = widget.availableSegmentos.length;
    final selected = _selectedItems;
    if (selected.isEmpty || (selected.length == total && total > 1)) {
      return widget.isMobile ? 'Seg.: Todos ($total)' : 'Segmentos: Todos ($total)';
    }
    if (selected.length == 1) {
      return selected.first.segmento;
    }
    return '${selected.first.segmento} +${selected.length - 1}';
  }

  String _buildTooltip() {
    final selected = _selectedItems;
    final prefix = widget.divisaoLabel.trim().isNotEmpty
        ? 'Segmentos (${widget.divisaoLabel}): '
        : 'Segmentos da divisão: ';
    if (selected.isEmpty) {
      return '${prefix}Todos (${widget.availableSegmentos.map((s) => s.segmento).join(", ")}) — clique para filtrar';
    }
    return '$prefix${selected.map((s) => s.segmento).join(", ")} — clique para alterar';
  }

  Future<void> _openSelectorDialog() async {
    if (widget.isSaving || widget.availableSegmentos.isEmpty) return;

    Offset? anchorOffset;
    Size? anchorSize;
    final renderObj = context.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      anchorOffset = renderObj.localToGlobal(Offset.zero);
      anchorSize = renderObj.size;
    }

    final result = await showDialog<Set<String>>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (dialogContext) => _HeaderSegmentMultiSelectDialog(
        availableSegmentos: widget.availableSegmentos,
        initialSelectedIds: widget.selectedSegmentoIds,
        divisaoLabel: widget.divisaoLabel,
        anchorOffset: anchorOffset,
        anchorSize: anchorSize,
      ),
    );

    if (result != null && mounted) {
      await widget.onApply?.call(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedItems;
    final isFilteredSubset = selected.isNotEmpty &&
        selected.length < widget.availableSegmentos.length;
    final singleCustomColor =
        (selected.length == 1 && selected.first.cor?.trim().isNotEmpty == true)
            ? selected.first.backgroundColor
            : null;

    final pillBg = widget.isMobile
        ? Colors.white
        : (_isHovered
            ? widget.textColor.withValues(alpha: 0.22)
            : widget.textColor.withValues(alpha: 0.14));
    final pillFg =
        widget.isMobile ? TFPrimitiveColors.navy900 : widget.textColor;
    final pillIcon =
        widget.isMobile ? TFPrimitiveColors.navy800 : widget.iconColor;
    final borderColor = _isFocused
        ? (widget.isMobile ? TFPrimitiveColors.navy800 : Colors.white)
        : (isFilteredSubset
            ? TFPrimitiveColors.amber400
            : (widget.isMobile
                ? TFPrimitiveColors.slate300
                : widget.textColor.withValues(alpha: 0.28)));

    return Semantics(
      button: true,
      label: _buildTooltip(),
      child: Tooltip(
        message: _buildTooltip(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: widget.isMobile ? 155 : 190,
            minHeight: widget.isMobile ? 28 : 30,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: HeaderBar.segmentSelectorPillKey,
              onTap: widget.isSaving ? null : _openSelectorDialog,
              onHover: (hovered) {
                if (_isHovered != hovered) {
                  setState(() => _isHovered = hovered);
                }
              },
              onFocusChange: (focused) {
                if (_isFocused != focused) {
                  setState(() => _isFocused = focused);
                }
              },
              borderRadius: BorderRadius.circular(widget.isMobile ? 8 : 6),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.isMobile ? 8 : 9,
                  vertical: widget.isMobile ? 4 : 5,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(widget.isMobile ? 8 : 6),
                  border: Border.all(
                    color: borderColor,
                    width: _isFocused ? 2.0 : (isFilteredSubset ? 1.4 : 1.0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (singleCustomColor != null)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: singleCustomColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.8),
                            width: 1,
                          ),
                        ),
                      )
                    else
                      Icon(
                        Icons.layers_outlined,
                        size: widget.isMobile ? 13 : 14,
                        color: isFilteredSubset && !widget.isMobile
                            ? TFPrimitiveColors.amber400
                            : pillIcon,
                      ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _buildLabel(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pillFg,
                          fontSize: widget.isMobile ? 11 : 12,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    if (widget.isSaving)
                      SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(pillIcon),
                        ),
                      )
                    else
                      Icon(
                        Icons.arrow_drop_down,
                        size: widget.isMobile ? 16 : 18,
                        color: pillIcon,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderSegmentMultiSelectDialog extends StatefulWidget {
  final List<Segmento> availableSegmentos;
  final Set<String> initialSelectedIds;
  final String divisaoLabel;
  final Offset? anchorOffset;
  final Size? anchorSize;

  const _HeaderSegmentMultiSelectDialog({
    required this.availableSegmentos,
    required this.initialSelectedIds,
    required this.divisaoLabel,
    this.anchorOffset,
    this.anchorSize,
  });

  @override
  State<_HeaderSegmentMultiSelectDialog> createState() =>
      _HeaderSegmentMultiSelectDialogState();
}

class _HeaderSegmentMultiSelectDialogState
    extends State<_HeaderSegmentMultiSelectDialog> {
  late Set<String> _draftSelectedIds;

  @override
  void initState() {
    super.initState();
    final validIds = widget.availableSegmentos.map((s) => s.id).toSet();
    _draftSelectedIds =
        widget.initialSelectedIds.where(validIds.contains).toSet();
  }

  void _toggleSegmento(String id) {
    setState(() {
      if (_draftSelectedIds.contains(id)) {
        _draftSelectedIds.remove(id);
      } else {
        _draftSelectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final isCompactViewport = screenSize.width < 520;

    final primaryActionBg =
        isDark ? TFPrimitiveColors.blue700 : TFPrimitiveColors.navy800;
    final subtitleText = widget.divisaoLabel.trim().isNotEmpty
        ? 'Divisão: ${widget.divisaoLabel}'
        : 'Selecione um ou mais segmentos para filtrar sua visão';

    final card = Material(
      key: HeaderBar.segmentSelectorDialogKey,
      color: colors.surface,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.borderDefault, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isCompactViewport ? screenSize.width - 24 : 340,
          maxHeight: (screenSize.height * 0.72).clamp(240.0, 440.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              decoration: BoxDecoration(
                color: isDark
                    ? colors.surfaceElevated
                    : TFPrimitiveColors.navy800,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.layers_outlined,
                    size: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Segmentos da Divisão',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          subtitleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18, color: Colors.white),
                    tooltip: 'Fechar',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  bottom: BorderSide(color: colors.borderSubtle, width: 1),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    _draftSelectedIds.isEmpty
                        ? 'Todos ativos (${widget.availableSegmentos.length})'
                        : '${_draftSelectedIds.length} de ${widget.availableSegmentos.length} selecionado(s)',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        key: const ValueKey('header_segment_select_all'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(() {
                            _draftSelectedIds = widget.availableSegmentos
                                .map((s) => s.id)
                                .toSet();
                          });
                        },
                        child: Text(
                          'Todos',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? colors.info : colors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton(
                        key: const ValueKey('header_segment_clear_all'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _draftSelectedIds.isEmpty
                            ? null
                            : () {
                                setState(() {
                                  _draftSelectedIds = <String>{};
                                });
                              },
                        child: Text(
                          'Limpar',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _draftSelectedIds.isEmpty
                                ? colors.textSecondary.withValues(alpha: 0.45)
                                : colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: widget.availableSegmentos.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 0.6,
                  color: colors.borderSubtle,
                ),
                itemBuilder: (context, index) {
                  final seg = widget.availableSegmentos[index];
                  final checked = _draftSelectedIds.contains(seg.id);
                  final hasCustomColor = seg.cor?.trim().isNotEmpty == true;

                  return InkWell(
                    key: ValueKey('header_segment_option_${seg.id}'),
                    onTap: () => _toggleSegmento(seg.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: Checkbox(
                              value: checked,
                              activeColor: primaryActionBg,
                              checkColor: Colors.white,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (_) => _toggleSegmento(seg.id),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (hasCustomColor) ...[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: seg.backgroundColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  seg.segmento,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: checked
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                if (seg.descricao != null &&
                                    seg.descricao!.trim().isNotEmpty)
                                  Text(
                                    seg.descricao!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: colors.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                border: Border(
                  top: BorderSide(color: colors.borderSubtle, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    key: const ValueKey('header_segment_cancel_button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                      backgroundColor: colors.surface,
                      side: BorderSide(color: colors.borderStrong),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const ValueKey('header_segment_apply_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryActionBg,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: () => Navigator.of(context)
                        .pop(Set<String>.from(_draftSelectedIds)),
                    icon: const Icon(Icons.check, size: 15),
                    label: const Text(
                      'Aplicar',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!isCompactViewport &&
        widget.anchorOffset != null &&
        widget.anchorSize != null) {
      final maxLeft = (screenSize.width - 352).clamp(12.0, screenSize.width);
      final left = widget.anchorOffset!.dx.clamp(12.0, maxLeft);
      final top = (widget.anchorOffset!.dy + widget.anchorSize!.height + 6)
          .clamp(8.0, (screenSize.height - 260).clamp(8.0, screenSize.height));

      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: card,
          ),
        ],
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: card,
      ),
    );
  }
}

