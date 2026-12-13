import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../design_system/taskflow_design_system.dart';
import '../services/app_download_service.dart';

class AppDownloadQrDialog extends StatefulWidget {
  final String? initialTab; // 'android' ou 'ios'

  const AppDownloadQrDialog({
    super.key,
    this.initialTab,
  });

  static Future<void> show(BuildContext context, {String? initialTab}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AppDownloadQrDialog(initialTab: initialTab),
    );
  }

  @override
  State<AppDownloadQrDialog> createState() => _AppDownloadQrDialogState();
}

class _AppDownloadQrDialogState extends State<AppDownloadQrDialog> {
  final _downloadService = AppDownloadService.instance;
  String _androidUrl = '';
  String _iosUrl = '';
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarUrls();
  }

  Future<void> _carregarUrls() async {
    final android = await _downloadService.getAndroidUrl();
    final ios = await _downloadService.getIosUrl();
    if (mounted) {
      setState(() {
        _androidUrl = android;
        _iosUrl = ios;
        _carregando = false;
      });
    }
  }

  void _mostrarDialogConfigurarLinks() async {
    final currentAndroidUrl = await _downloadService.getAndroidUrl();
    final currentIpaUrl = await _downloadService.getIpaUrl();
    final currentIosUrl = await _downloadService.getIosUrl();

    if (!mounted) return;

    final androidController = TextEditingController(text: currentAndroidUrl);
    final ipaController = TextEditingController(text: currentIpaUrl);
    final iosController = TextEditingController(text: currentIosUrl);

    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 540,
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.link_rounded, color: Color(0xFF2563EB)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Configurar Links de Download Mobile',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Ajuste as URLs utilizadas nos QR Codes e links diretos do aplicativo.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),
                const Text(
                  'URL do APK Android (Instalação Direta):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: androidController,
                  decoration: InputDecoration(
                    hintText: 'https://.../taskflow.apk',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    suffixIcon: IconButton(
                      tooltip: 'Restaurar padrão',
                      icon: const Icon(Icons.restore, size: 18),
                      onPressed: () => androidController.text = AppDownloadService.defaultAndroidUrl,
                    ),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 16),
                const Text(
                  'URL do TestFlight iOS (Apple):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: iosController,
                  decoration: InputDecoration(
                    hintText: 'https://testflight.apple.com/join/...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    suffixIcon: IconButton(
                      tooltip: 'Restaurar padrão',
                      icon: const Icon(Icons.restore, size: 18),
                      onPressed: () => iosController.text = AppDownloadService.defaultIosUrl,
                    ),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        await _downloadService.setUrls(
                          androidUrl: androidController.text.trim(),
                          ipaUrl: ipaController.text.trim(),
                          iosUrl: iosController.text.trim(),
                        );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                          if (mounted) {
                            AppDownloadQrDialog.show(context);
                          }
                        }
                      },
                      child: const Text('Salvar Alterações'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDownloadQrDialogView(
      initialTab: widget.initialTab,
      isLoading: _carregando,
      androidUrl: _androidUrl,
      iosUrl: _iosUrl,
      onDownloadAndroid: () => _downloadService.downloadAndroid(),
      onOpenIosInstall: () => _downloadService.openIosInstall(),
      onConfigureLinks: () {
        Navigator.of(context).pop();
        _mostrarDialogConfigurarLinks();
      },
      onClose: () => Navigator.of(context).pop(),
    );
  }
}

/// Componente puro de apresentação do modal de download mobile via QR Code.
/// Recebe URLs e ações prontas e roteia pelo tema: aplica a composição
/// responsiva apenas no tema Claro e preserva exatamente a geometria e os
/// estilos legados nos temas Escuro e AXIA.
class AppDownloadQrDialogView extends StatefulWidget {
  final String? initialTab; // 'android' ou 'ios'
  final bool isLoading;
  final String androidUrl;
  final String iosUrl;
  final VoidCallback onDownloadAndroid;
  final VoidCallback onOpenIosInstall;
  final VoidCallback onConfigureLinks;
  final VoidCallback? onClose;

  const AppDownloadQrDialogView({
    super.key,
    this.initialTab,
    this.isLoading = false,
    required this.androidUrl,
    required this.iosUrl,
    required this.onDownloadAndroid,
    required this.onOpenIosInstall,
    required this.onConfigureLinks,
    this.onClose,
  });

  @override
  State<AppDownloadQrDialogView> createState() => _AppDownloadQrDialogViewState();
}

class _AppDownloadQrDialogViewState extends State<AppDownloadQrDialogView>
    with SingleTickerProviderStateMixin {
  String? _linkCopiadoFeedback;
  Timer? _copyFeedbackTimer;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == 'ios' ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _copyFeedbackTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  TFSemanticColors _resolveColors(BuildContext context) {
    final ext = Theme.of(context).extension<TaskFlowThemeExtension>();
    if (ext != null) return ext.colors;
    return Theme.of(context).brightness == Brightness.dark
        ? TFSemanticColors.dark()
        : TFSemanticColors.light();
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = _resolveColors(context);
    if (colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
        theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite) {
      return false;
    }
    return true;
  }

  void _handleClose() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _selectMobileTab(int index) {
    if (_tabController.index == index) return;
    setState(() => _tabController.index = index);
  }

  void _copiarParaClipboard(String url, String platformName) {
    Clipboard.setData(ClipboardData(text: url));
    setState(() => _linkCopiadoFeedback = platformName);

    final isClaro = _isClaroTheme(context);
    final colors = _resolveColors(context);
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: isClaro ? colors.textInverse : Colors.white,
              size: 20,
            ),
            SizedBox(width: isClaro ? spacing.sm : 8),
            Expanded(
              child: Text(
                'Link do $platformName copiado para a área de transferência!',
                style: isClaro
                    ? typography.bodySmall.copyWith(
                        color: colors.textInverse,
                        fontWeight: FontWeight.w500,
                      )
                    : const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: isClaro ? colors.textPrimary : const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isClaro ? radius.sm : 8),
        ),
      ),
    );

    _copyFeedbackTimer?.cancel();
    _copyFeedbackTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _linkCopiadoFeedback == platformName) {
        setState(() => _linkCopiadoFeedback = null);
      }
    });
  }

  List<_PlatformCardItem> _buildPlatformItems(
    BuildContext context, {
    required bool isClaro,
  }) {
    final colors = _resolveColors(context);
    return [
      _PlatformCardItem(
        title: 'Android',
        badgeText: 'Instalação Direta (.APK)',
        badgeColor: isClaro ? TFPrimitiveColors.green700 : const Color(0xFF2E7D32),
        badgeBgColor: isClaro ? colors.successBackground : const Color(0xFFE8F5E9),
        icon: Icons.android_rounded,
        iconColor: isClaro ? TFPrimitiveColors.green700 : const Color(0xFF2E7D32),
        url: widget.androidUrl,
        actionButtonLabel: 'Baixar APK',
        actionButtonIcon: Icons.download_rounded,
        actionButtonColor: isClaro ? TFPrimitiveColors.green700 : const Color(0xFF2E7D32),
        actionButtonForeground: isClaro ? colors.successForeground : Colors.white,
        onActionPressed: widget.onDownloadAndroid,
        tipText:
            'Ao baixar, autorize a instalação de fontes desconhecidas se solicitado pelo navegador.',
      ),
      _PlatformCardItem(
        title: 'iOS (iPhone / iPad)',
        badgeText: 'Apple TestFlight',
        badgeColor: isClaro ? colors.primaryHover : const Color(0xFF1D4ED8),
        badgeBgColor: isClaro ? colors.infoBackground : const Color(0xFFEFF6FF),
        icon: Icons.apple_rounded,
        iconColor: isClaro ? colors.textPrimary : const Color(0xFF1E293B),
        url: widget.iosUrl,
        actionButtonLabel: 'Abrir no TestFlight',
        actionButtonIcon: Icons.open_in_new_rounded,
        actionButtonColor: isClaro ? colors.primary : const Color(0xFF2563EB),
        actionButtonForeground: isClaro ? colors.primaryForeground : Colors.white,
        onActionPressed: widget.onOpenIosInstall,
        tipText:
            'Requer o aplicativo TestFlight instalado pela App Store para aceitar o convite público.',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isClaro = _isClaroTheme(context);
    final items = _buildPlatformItems(context, isClaro: isClaro);
    if (!isClaro) {
      return _buildLegacyDialog(context, items);
    }
    return _buildClaroDialog(context, items);
  }

  // ---------------------------------------------------------------------------
  // Apresentação Claro (responsiva: 320/200%, 390/160%, tablet e desktop)
  // ---------------------------------------------------------------------------

  Widget _buildClaroDialog(BuildContext context, List<_PlatformCardItem> items) {
    final colors = _resolveColors(context);
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final elevation = context.tfElevation;

    final screenSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isDesktop = screenSize.width >= 720;
    final isCompact = screenSize.width < 600;
    final isTightViewport = !isDesktop &&
        (screenSize.height <= 680 || screenSize.width <= 360) &&
        textScale >= 1.5;

    final insetH = isCompact ? spacing.sm : spacing.lg;
    final insetV =
        isTightViewport ? spacing.sm : (isCompact ? spacing.md : spacing.xxl);
    final dialogMaxHeight = isTightViewport
        ? math.max(320.0, screenSize.height - (insetV * 2))
        : screenSize.height * (isCompact ? 0.94 : 0.9);
    final bodyPadding = isTightViewport
        ? EdgeInsets.fromLTRB(
            spacing.md, spacing.sm + spacing.xxs, spacing.md, spacing.md)
        : (isCompact
            ? EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, spacing.lg)
            : EdgeInsets.fromLTRB(
                spacing.xxl, spacing.xl, spacing.xxl, spacing.xl));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: insetH, vertical: insetV),
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: isDesktop ? 780 : 440,
            maxHeight: dialogMaxHeight,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(radius.lg),
            border: Border.all(color: colors.borderDefault),
            boxShadow: elevation.overlay,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildClaroHeader(
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  radius: radius,
                  isDesktop: isDesktop,
                  isCompact: isCompact,
                  showSubtitleInHeader: !isTightViewport,
                ),
                Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                if (widget.isLoading)
                  Padding(
                    padding: EdgeInsets.all(spacing.huge),
                    child: Center(
                      child: CircularProgressIndicator(color: colors.primary),
                    ),
                  )
                else
                  Flexible(
                    child: SingleChildScrollView(
                      padding: bodyPadding,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildClaroPlatformCard(
                                    item: items[0],
                                    colors: colors,
                                    typography: typography,
                                    spacing: spacing,
                                    radius: radius,
                                    textScale: textScale,
                                    isCompact: false,
                                  ),
                                ),
                                SizedBox(width: spacing.xl),
                                Expanded(
                                  child: _buildClaroPlatformCard(
                                    item: items[1],
                                    colors: colors,
                                    typography: typography,
                                    spacing: spacing,
                                    radius: radius,
                                    textScale: textScale,
                                    isCompact: false,
                                  ),
                                ),
                              ],
                            )
                          else
                            _buildClaroMobileTabbed(
                              items: items,
                              colors: colors,
                              typography: typography,
                              spacing: spacing,
                              radius: radius,
                              elevation: elevation,
                              textScale: textScale,
                              isTightViewport: isTightViewport,
                            ),
                          SizedBox(
                            height: isTightViewport ? spacing.md : spacing.xl,
                          ),
                          _buildClaroFooterNotes(
                            colors: colors,
                            typography: typography,
                            spacing: spacing,
                            radius: radius,
                          ),
                        ],
                      ),
                    ),
                  ),
                _buildClaroBottomBar(
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  radius: radius,
                  textScale: textScale,
                  isCompact: isCompact,
                  isTightViewport: isTightViewport,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroHeader({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required bool isDesktop,
    required bool isCompact,
    required bool showSubtitleInHeader,
  }) {
    final subtitleWidget = Text(
      'Aponte a câmera do seu smartphone para o QR Code para instalar',
      style: typography.bodySmall.copyWith(
        color: colors.textSecondary,
        height: 1.3,
      ),
    );

    return Container(
      padding: isCompact
          ? EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm + spacing.xxs,
              spacing.xs,
              spacing.sm + spacing.xxs,
            )
          : EdgeInsets.fromLTRB(spacing.xxl, spacing.lg, spacing.md, spacing.lg),
      color: colors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment:
                isDesktop ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.all(
                  isCompact ? spacing.xs + spacing.xxs : spacing.sm + spacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: BorderRadius.circular(radius.md),
                ),
                child: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: colors.primary,
                  size: isCompact ? 20 : 24,
                ),
              ),
              SizedBox(width: isCompact ? spacing.sm : spacing.md + spacing.xxs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Instalar Task Flow no Celular',
                      style: typography.sectionTitle.copyWith(
                        color: colors.textPrimary,
                        fontSize: isDesktop ? 18 : typography.sectionTitle.fontSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        height: 1.2,
                      ),
                    ),
                    if (showSubtitleInHeader && isDesktop) ...[
                      SizedBox(height: spacing.xxs),
                      subtitleWidget,
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: colors.textSecondary, size: 22),
                tooltip: 'Fechar',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: _handleClose,
              ),
            ],
          ),
          if (showSubtitleInHeader && !isDesktop) ...[
            SizedBox(height: spacing.xs + spacing.xxs),
            Padding(
              padding: EdgeInsets.only(right: spacing.sm),
              child: subtitleWidget,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClaroMobileTabbed({
    required List<_PlatformCardItem> items,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFElevation elevation,
    required double textScale,
    required bool isTightViewport,
  }) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        final selectedIndex = _tabController.index;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, tabConstraints) {
                final stackTabs =
                    tabConstraints.maxWidth < 340 || textScale > 1.25;

                final androidTab = _buildClaroMobileTabButton(
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  radius: radius,
                  elevation: elevation,
                  icon: Icons.android_rounded,
                  iconColor: TFPrimitiveColors.green700,
                  label: 'Android (APK)',
                  isSelected: selectedIndex == 0,
                  onTap: () => _selectMobileTab(0),
                );

                final iosTab = _buildClaroMobileTabButton(
                  colors: colors,
                  typography: typography,
                  spacing: spacing,
                  radius: radius,
                  elevation: elevation,
                  icon: Icons.apple_rounded,
                  iconColor: colors.textPrimary,
                  label: 'iOS (TestFlight)',
                  isSelected: selectedIndex == 1,
                  onTap: () => _selectMobileTab(1),
                );

                return Container(
                  padding: EdgeInsets.all(spacing.xs),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(radius.md),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: stackTabs
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            androidTab,
                            SizedBox(height: spacing.xs),
                            iosTab,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: androidTab),
                            SizedBox(width: spacing.xs),
                            Expanded(child: iosTab),
                          ],
                        ),
                );
              },
            ),
            if (isTightViewport) ...[
              SizedBox(height: spacing.sm + spacing.xxs),
              Text(
                'Aponte a câmera do seu smartphone para o QR Code para instalar',
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
            SizedBox(height: isTightViewport ? spacing.md : spacing.lg),
            _buildClaroPlatformCard(
              item: items[selectedIndex],
              colors: colors,
              typography: typography,
              spacing: spacing,
              radius: radius,
              textScale: textScale,
              isCompact: true,
            ),
          ],
        );
      },
    );
  }

  Widget _buildClaroMobileTabButton({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required TFElevation elevation,
    required IconData icon,
    required Color iconColor,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final borderRadius = BorderRadius.circular(radius.sm);

    return Semantics(
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? colors.surface : Colors.transparent,
          borderRadius: borderRadius,
          border: Border.all(
            color: isSelected ? colors.borderDefault : Colors.transparent,
          ),
          boxShadow: isSelected ? elevation.raised : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: borderRadius,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: iconColor),
                  SizedBox(width: spacing.xs + spacing.xxs),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      softWrap: true,
                      style: typography.labelMedium.copyWith(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: isSelected
                            ? colors.textPrimary
                            : colors.textSecondary,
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

  Widget _buildClaroPlatformCard({
    required _PlatformCardItem item,
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required double textScale,
    required bool isCompact,
  }) {
    final linkCopiado = _linkCopiadoFeedback == item.title;

    return Container(
      padding: EdgeInsets.all(isCompact ? spacing.md : spacing.lg + spacing.xxs),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(radius.lg),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, cardConstraints) {
          final availableWidth = cardConstraints.maxWidth;
          final qrSize = math.min(
            160.0,
            math.max(120.0, availableWidth - (spacing.lg * 2)),
          );
          final stackActions = availableWidth < 290 ||
              (textScale > 1.25 && availableWidth < 360);

          final copyButton = OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor:
                  linkCopiado ? colors.successBackground : colors.surface,
              foregroundColor: linkCopiado
                  ? TFPrimitiveColors.green700
                  : colors.textPrimary,
              side: BorderSide(
                color: linkCopiado
                    ? TFPrimitiveColors.green700
                    : colors.borderDefault,
              ),
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm + spacing.xxs,
                vertical: spacing.sm + spacing.xxs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius.sm),
              ),
            ),
            onPressed: () => _copiarParaClipboard(item.url, item.title),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  linkCopiado ? Icons.check_circle_rounded : Icons.copy_rounded,
                  size: 16,
                  color: linkCopiado
                      ? TFPrimitiveColors.green700
                      : colors.textSecondary,
                ),
                SizedBox(width: spacing.xs + spacing.xxs),
                Flexible(
                  child: Text(
                    linkCopiado ? 'Copiado!' : 'Copiar Link',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: typography.labelMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: linkCopiado
                          ? TFPrimitiveColors.green700
                          : colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );

          final actionButton = ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: item.actionButtonColor,
              foregroundColor: item.actionButtonForeground,
              elevation: 0,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.sm + spacing.xxs,
                vertical: spacing.sm + spacing.xxs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius.sm),
              ),
            ),
            onPressed: item.onActionPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.actionButtonIcon, size: 16),
                SizedBox(width: spacing.xs + spacing.xxs),
                Flexible(
                  child: Text(
                    item.actionButtonLabel,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: typography.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.actionButtonForeground,
                    ),
                  ),
                ),
              ],
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon, color: item.iconColor, size: 22),
                  SizedBox(width: spacing.sm),
                  Flexible(
                    child: Text(
                      item.title,
                      textAlign: TextAlign.center,
                      softWrap: true,
                      style: typography.sectionTitle.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing.xs + spacing.xxs),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm + spacing.xxs,
                  vertical: spacing.xs,
                ),
                decoration: BoxDecoration(
                  color: item.badgeBgColor,
                  borderRadius: BorderRadius.circular(radius.full),
                ),
                child: Text(
                  item.badgeText,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: typography.labelSmall.copyWith(
                    color: item.badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(height: spacing.lg),
              Container(
                padding: EdgeInsets.all(spacing.md),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(radius.md),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: item.url.isNotEmpty
                    ? QrImageView(
                        data: item.url,
                        version: QrVersions.auto,
                        size: qrSize,
                        backgroundColor: Colors.white,
                        errorCorrectionLevel: QrErrorCorrectLevel.M,
                      )
                    : SizedBox(
                        width: qrSize,
                        height: qrSize,
                        child: Center(
                          child: Text(
                            'URL não definida',
                            textAlign: TextAlign.center,
                            style: typography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
              ),
              SizedBox(height: spacing.md),
              Text(
                'Escaneie com a câmera do celular',
                textAlign: TextAlign.center,
                style: typography.caption.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: spacing.lg),
              if (stackActions)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    copyButton,
                    SizedBox(height: spacing.sm),
                    actionButton,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: copyButton),
                    SizedBox(width: spacing.sm),
                    Expanded(child: actionButton),
                  ],
                ),
              SizedBox(height: spacing.md),
              Container(
                padding: EdgeInsets.all(spacing.sm + spacing.xxs),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(radius.sm),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                    SizedBox(width: spacing.xs + spacing.xxs),
                    Expanded(
                      child: Text(
                        item.tipText,
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildClaroFooterNotes({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
  }) {
    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(radius.md),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.devices_rounded, size: 18, color: colors.textSecondary),
          SizedBox(width: spacing.sm + spacing.xxs),
          Expanded(
            child: Text(
              'O Task Flow Mobile sincroniza automaticamente todas as atividades, ordens e tarefas diretamente com a versão Web em tempo real.',
              style: typography.bodySmall.copyWith(
                color: colors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroBottomBar({
    required TFSemanticColors colors,
    required TFTypography typography,
    required TFSpacing spacing,
    required TFRadius radius,
    required double textScale,
    required bool isCompact,
    required bool isTightViewport,
  }) {
    return Container(
      padding: isTightViewport
          ? EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm)
          : (isCompact
              ? EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm + spacing.xxs,
                )
              : EdgeInsets.symmetric(
                  horizontal: spacing.xxl,
                  vertical: spacing.md + spacing.xxs,
                )),
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, barConstraints) {
          final availableWidth = barConstraints.maxWidth;
          final stackFooterActions = availableWidth < 300 ||
              (textScale > 1.25 && availableWidth < 460);

          final configButton = TextButton(
            style: TextButton.styleFrom(
              foregroundColor: colors.textSecondary,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.sm,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius.sm),
              ),
            ),
            onPressed: widget.onConfigureLinks,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.settings_outlined,
                  size: 16,
                  color: colors.textSecondary,
                ),
                SizedBox(width: spacing.xs + spacing.xxs),
                Flexible(
                  child: Text(
                    'Configurar Links',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: typography.labelMedium.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );

          final doneButton = ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.primaryForeground,
              elevation: 0,
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: spacing.xl,
                vertical: spacing.sm + spacing.xxs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius.sm),
              ),
            ),
            onPressed: _handleClose,
            child: Text(
              'Concluído',
              textAlign: TextAlign.center,
              softWrap: true,
              style: typography.labelLarge.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.primaryForeground,
              ),
            ),
          );

          if (stackFooterActions) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                configButton,
                SizedBox(
                  height: isTightViewport ? spacing.xs + spacing.xxs : spacing.sm,
                ),
                doneButton,
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: configButton),
              SizedBox(width: spacing.sm),
              Flexible(child: doneButton),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Apresentação Legada (Escuro e AXIA — geometria e estilos originais intactos)
  // ---------------------------------------------------------------------------

  Widget _buildLegacyDialog(BuildContext context, List<_PlatformCardItem> items) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 720;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: isDesktop ? 780 : 440,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLegacyHeader(),
                if (widget.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: CircularProgressIndicator(),
                  )
                else
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildLegacyPlatformCard(items[0])),
                                const SizedBox(width: 20),
                                Expanded(child: _buildLegacyPlatformCard(items[1])),
                              ],
                            )
                          else
                            _buildLegacyMobileTabbed(items),
                          const SizedBox(height: 20),
                          _buildLegacyFooterNotes(),
                        ],
                      ),
                    ),
                  ),
                _buildLegacyBottomBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A), // Slate 900
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Instalar Task Flow no Celular',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Aponte a câmera do seu smartphone para o QR Code para instalar',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white70, size: 22),
            tooltip: 'Fechar',
            onPressed: _handleClose,
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyMobileTabbed(List<_PlatformCardItem> items) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TabBar(
            controller: _tabController,
            indicator: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: const Color(0xFF0F172A),
            unselectedLabelColor: const Color(0xFF64748B),
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            tabs: const [
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.android_rounded, size: 18, color: Color(0xFF2E7D32)),
                    SizedBox(width: 6),
                    Text('Android (APK)'),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.apple_rounded, size: 18, color: Color(0xFF1E293B)),
                    SizedBox(width: 6),
                    Text('iOS (TestFlight)'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 470,
          child: TabBarView(
            controller: _tabController,
            children: items
                .map(
                  (item) => SingleChildScrollView(
                    child: _buildLegacyPlatformCard(item),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyPlatformCard(_PlatformCardItem item) {
    final bool linkCopiado = _linkCopiadoFeedback == item.title;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, color: item.iconColor, size: 22),
              const SizedBox(width: 8),
              Text(
                item.title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: item.badgeBgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              item.badgeText,
              style: TextStyle(
                color: item.badgeColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: item.url.isNotEmpty
                ? QrImageView(
                    data: item.url,
                    version: QrVersions.auto,
                    size: 160.0,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                  )
                : const SizedBox(
                    width: 160,
                    height: 160,
                    child: Center(
                      child: Text(
                        'URL não definida',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            'Escaneie com a câmera do celular',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: Icon(
                    linkCopiado ? Icons.check_circle_rounded : Icons.copy_rounded,
                    size: 15,
                    color: linkCopiado
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFF475569),
                  ),
                  label: Text(
                    linkCopiado ? 'Copiado!' : 'Copiar Link',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: linkCopiado
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFF475569),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        linkCopiado ? const Color(0xFFE8F5E9) : Colors.white,
                    side: BorderSide(
                      color: linkCopiado
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFCBD5E1),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => _copiarParaClipboard(item.url, item.title),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  icon: Icon(item.actionButtonIcon, size: 16),
                  label: Text(
                    item.actionButtonLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: item.actionButtonColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: item.onActionPressed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.tipText,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF64748B),
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyFooterNotes() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        children: [
          Icon(Icons.devices_rounded, size: 18, color: Color(0xFF475569)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'O Task Flow Mobile sincroniza automaticamente todas as atividades, ordens e tarefas diretamente com a versão Web em tempo real.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyBottomBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          TextButton.icon(
            icon: const Icon(
              Icons.settings_outlined,
              size: 16,
              color: Color(0xFF64748B),
            ),
            label: const Text(
              'Configurar Links',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onPressed: widget.onConfigureLinks,
          ),
          const Spacer(),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: _handleClose,
            child: const Text(
              'Concluído',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlatformCardItem {
  final String title;
  final String badgeText;
  final Color badgeColor;
  final Color badgeBgColor;
  final IconData icon;
  final Color iconColor;
  final String url;
  final String actionButtonLabel;
  final IconData actionButtonIcon;
  final Color actionButtonColor;
  final Color actionButtonForeground;
  final VoidCallback onActionPressed;
  final String tipText;

  const _PlatformCardItem({
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    required this.badgeBgColor,
    required this.icon,
    required this.iconColor,
    required this.url,
    required this.actionButtonLabel,
    required this.actionButtonIcon,
    required this.actionButtonColor,
    required this.actionButtonForeground,
    required this.onActionPressed,
    required this.tipText,
  });
}
