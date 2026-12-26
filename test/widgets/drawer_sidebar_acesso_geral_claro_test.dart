import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/providers/theme_provider.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/utils/responsive.dart';
import 'package:task2026/widgets/sidebar.dart';

import '../helpers/real_font_loader.dart';

const bool _kFixtureIsWeb = true;
const Set<int> _kHeaderBarOnlyMenuIndices = {14, 15};

class _MockSyncStatusWidget extends StatelessWidget {
  const _MockSyncStatusWidget();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _MockPerfilUsuarioView extends StatelessWidget {
  const _MockPerfilUsuarioView();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Text('Perfil fictício aberto'));
}

class _FixtureAuthService {
  ({String email, bool isRoot})? get currentUser => (
        email: 'operador.ficticio@example.invalid',
        isRoot: false,
      );

  String? getUserName() =>
      'Operador fictício de Manutenção e Operação da Unidade Norte';
}

bool _isContextDescendantOrSame(
  BuildContext? candidate,
  BuildContext? ancestor,
) {
  if (candidate == null || ancestor == null) return false;
  if (identical(candidate, ancestor)) return true;
  var matched = false;
  candidate.visitAncestorElements((el) {
    if (identical(el, ancestor)) {
      matched = true;
      return false;
    }
    return true;
  });
  return matched;
}

Future<bool> _tabUntilFocused(
  WidgetTester tester,
  Finder target, {
  int maxTabs = 40,
}) async {
  for (var i = 0; i < maxTabs; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump();
    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus == null || primaryFocus is FocusScopeNode) {
      continue;
    }
    final focusContext = primaryFocus.context;
    final elements = target.evaluate();
    if (focusContext != null && elements.isNotEmpty) {
      final targetElement = elements.first;
      if (_isContextDescendantOrSame(focusContext, targetElement) ||
          _isContextDescendantOrSame(targetElement, focusContext)) {
        return true;
      }
    }
  }
  return false;
}

/// Harness local que integra o layout real de `_buildDrawer` (tema Claro,
/// preservando legado para Escuro e AXIA) com o [Sidebar] real, perfil
/// Operador fictício e callbacks simulados.
class _DrawerTaskFlowHarness extends StatefulWidget {
  final int initialSelectedIndex;
  final int melhoriasBugsCount;
  final VoidCallback? onBackToShortcuts;
  final VoidCallback? onLogout;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onExport;
  final ValueChanged<int>? onItemSelected;
  final ThemeProvider? themeProvider;

  const _DrawerTaskFlowHarness({
    super.key,
    this.initialSelectedIndex = 0,
    this.melhoriasBugsCount = 120,
    this.onBackToShortcuts,
    this.onLogout,
    this.onOpenProfile,
    this.onExport,
    this.onItemSelected,
    this.themeProvider,
  });

  @override
  State<_DrawerTaskFlowHarness> createState() => _DrawerTaskFlowHarnessState();
}

class _DrawerTaskFlowHarnessState extends State<_DrawerTaskFlowHarness> {
  late int _sidebarSelectedIndex;
  final _authService = _FixtureAuthService();

  @override
  void initState() {
    super.initState();
    _sidebarSelectedIndex = widget.initialSelectedIndex;
  }

  void _setSidebarIndex(int indice) {
    _sidebarSelectedIndex = indice;
    widget.onItemSelected?.call(indice);
  }

  void _exportData() {
    widget.onExport?.call();
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).pop();
    if (widget.onOpenProfile != null) {
      widget.onOpenProfile!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const _MockPerfilUsuarioView()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Responsive.isMobile(context);
    return Scaffold(
      drawer: mobile ? _buildDrawer() : null,
      endDrawer: mobile ? null : _buildDrawer(),
      body: Builder(
        builder: (context) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Destino selecionado: $_sidebarSelectedIndex'),
              TextButton(
                onPressed: () {
                  final scaffold = Scaffold.of(context);
                  if (mobile) {
                    scaffold.openDrawer();
                  } else {
                    scaffold.openEndDrawer();
                  }
                },
                child: const Text('Abrir menu de módulos'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    final showBackToShortcuts = widget.onBackToShortcuts != null;
    const menuVisibility = (
      isRoot: false,
      showGtd: false,
      showGtdAndSupressao: false,
    );
    final themeProvider = widget.themeProvider ?? ThemeProvider();
    final currentTheme = themeProvider.currentTheme;
    final barBg = ThemeService.getBarBackgroundColorSync(currentTheme);
    final iconColor = ThemeService.getBarIconColorSync(currentTheme);
    final user = _authService.currentUser;
    final userName = _authService.getUserName() ?? 'Usuário';
    final userEmail = user?.email ?? '';
    final useClaroLayout = Sidebar.shouldUseLightThemeLayout(
      context,
      isLightThemeSelected: currentTheme == AppTheme.light,
    );

    if (!useClaroLayout) {
      return Drawer(
        backgroundColor: barBg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                decoration: BoxDecoration(
                  color: barBg,
                  border: Border(
                    bottom: BorderSide(
                      color: iconColor.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: iconColor.withValues(alpha: 0.15),
                          child: Text(
                            userName.isNotEmpty
                                ? userName.substring(0, 1).toUpperCase()
                                : 'U',
                            style: TextStyle(
                              color: iconColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                style: TextStyle(
                                  color: iconColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (userEmail.isNotEmpty)
                                Text(
                                  userEmail,
                                  style: TextStyle(
                                    color: iconColor.withValues(alpha: 0.7),
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: iconColor, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: user?.isRoot == true
                                ? Colors.red.withValues(alpha: 0.2)
                                : Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            user?.isRoot == true ? 'ROOT' : 'OPERADOR',
                            style: TextStyle(
                              color: iconColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!_kFixtureIsWeb) const _MockSyncStatusWidget(),
                      ],
                    ),
                  ],
                ),
              ),
              if (showBackToShortcuts)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Material(
                    color: iconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onBackToShortcuts!();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.apps_rounded,
                              color: iconColor,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Início (Painel de Atalhos)',
                                style: TextStyle(
                                  color: iconColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              color: iconColor.withValues(alpha: 0.5),
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Sidebar(
                  isExpanded: true,
                  customWidth: double.infinity,
                  onToggle: () {
                    Navigator.of(context).pop();
                  },
                  selectedIndex: _sidebarSelectedIndex,
                  onItemSelected: (index) {
                    setState(() {
                      _setSidebarIndex(index);
                    });
                    Navigator.of(context).pop();
                  },
                  onExport: _exportData,
                  isRoot: menuVisibility.isRoot,
                  showGtd: menuVisibility.showGtd,
                  showGtdAndSupressao: menuVisibility.showGtdAndSupressao,
                  melhoriasBugsCountOverride: widget.melhoriasBugsCount,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: barBg,
                  border: Border(
                    top: BorderSide(
                      color: iconColor.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    TextButton.icon(
                      icon: Icon(
                        Icons.person_outline,
                        size: 18,
                        color: iconColor,
                      ),
                      label: Text(
                        'Meu Perfil',
                        style: TextStyle(fontSize: 12, color: iconColor),
                      ),
                      onPressed: () => _openProfile(context),
                    ),
                    const Spacer(),
                    if (widget.onLogout != null)
                      TextButton.icon(
                        icon: const Icon(
                          Icons.logout,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          'Sair',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.redAccent,
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onLogout!();
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    void ensureVisibleOnFocus(
      BuildContext targetContext,
      bool hasFocus, {
      double alignment = 0.2,
    }) {
      if (!hasFocus) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (targetContext.mounted && Scrollable.maybeOf(targetContext) != null) {
          Scrollable.ensureVisible(
            targetContext,
            alignment: alignment,
            duration: Duration.zero,
          );
        }
      });
    }

    final closeButton = Tooltip(
      message: 'Fechar menu',
      excludeFromSemantics: true,
      child: IconButton(
        icon: Semantics(
          label: 'Fechar menu',
          child: ExcludeSemantics(
            child: Icon(Icons.close, color: iconColor, size: 20),
          ),
        ),
        onPressed: () => Navigator.of(context).pop(),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          tapTargetSize: MaterialTapTargetSize.padded,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return iconColor.withValues(alpha: 0.22);
            }
            if (states.contains(WidgetState.hovered)) {
              return iconColor.withValues(alpha: 0.14);
            }
            return iconColor.withValues(alpha: 0.12);
          }),
          shape: WidgetStateProperty.resolveWith((states) {
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: states.contains(WidgetState.focused)
                  ? BorderSide(color: iconColor, width: 2)
                  : BorderSide.none,
            );
          }),
        ),
      ),
    );

    final roleBadgeRow = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: user?.isRoot == true
                ? Colors.red.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            user?.isRoot == true ? 'ROOT' : 'OPERADOR',
            style: TextStyle(
              color: iconColor,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),
        if (!_kFixtureIsWeb) const _MockSyncStatusWidget(),
      ],
    );

    Widget buildProfileHeader({required bool compact}) {
      return Container(
        padding: compact
            ? const EdgeInsets.fromLTRB(12, 6, 4, 6)
            : const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            bottom: BorderSide(
              color: iconColor.withValues(alpha: 0.15),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: compact ? 16 : 20,
                  backgroundColor: iconColor.withValues(alpha: 0.15),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        userName.isNotEmpty
                            ? userName.substring(0, 1).toUpperCase()
                            : 'U',
                        style: TextStyle(
                          color: iconColor,
                          fontWeight: FontWeight.bold,
                          fontSize: compact ? 13 : 16,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: compact ? 10 : 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          color: iconColor,
                          fontWeight: FontWeight.w700,
                          fontSize: compact ? 13 : 14,
                          height: compact ? 1.15 : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (userEmail.isNotEmpty)
                        Text(
                          userEmail,
                          style: TextStyle(
                            color: iconColor.withValues(alpha: 0.7),
                            fontSize: compact ? 10.5 : 11,
                            height: compact ? 1.15 : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                closeButton,
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 8),
              roleBadgeRow,
            ],
          ],
        ),
      );
    }

    Widget buildShortcutsButton({required bool compact}) {
      return Builder(
        builder: (itemContext) => Container(
          margin: compact
              ? const EdgeInsets.fromLTRB(10, 6, 10, 4)
              : const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Material(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              focusColor: iconColor.withValues(alpha: 0.2),
              hoverColor: iconColor.withValues(alpha: 0.12),
              onFocusChange: (focused) =>
                  ensureVisibleOnFocus(itemContext, focused, alignment: 0.15),
              onTap: () {
                Navigator.of(context).pop();
                widget.onBackToShortcuts!();
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 14,
                  vertical: compact ? 10 : 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.apps_rounded, color: iconColor, size: 20),
                    SizedBox(width: compact ? 10 : 12),
                    Expanded(
                      child: Text(
                        'Início (Painel de Atalhos)',
                        style: TextStyle(
                          color: iconColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: iconColor.withValues(alpha: 0.5),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget buildFooter({required bool compact}) {
      ButtonStyle footerButtonStyle(Color accent) {
        return ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(accent),
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return accent.withValues(alpha: 0.20);
            }
            if (states.contains(WidgetState.hovered)) {
              return accent.withValues(alpha: 0.10);
            }
            return accent.withValues(alpha: 0.12);
          }),
          shape: WidgetStateProperty.resolveWith((states) {
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: states.contains(WidgetState.focused)
                  ? BorderSide(color: accent, width: 2)
                  : BorderSide.none,
            );
          }),
        );
      }

      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(
              color: iconColor.withValues(alpha: 0.15),
            ),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Builder(
              builder: (buttonContext) => TextButton.icon(
                icon: Icon(Icons.person_outline, size: 18, color: iconColor),
                label: Text(
                  'Meu Perfil',
                  style: TextStyle(fontSize: 12, color: iconColor),
                ),
                style: footerButtonStyle(iconColor),
                onFocusChange: (focused) =>
                    ensureVisibleOnFocus(buttonContext, focused, alignment: 0.85),
                onPressed: () => _openProfile(context),
              ),
            ),
            if (widget.onLogout != null)
              Builder(
                builder: (buttonContext) => TextButton.icon(
                  icon: const Icon(
                    Icons.logout,
                    size: 18,
                    color: Colors.redAccent,
                  ),
                  label: const Text(
                    'Sair',
                    style: TextStyle(fontSize: 12, color: Colors.redAccent),
                  ),
                  style: footerButtonStyle(Colors.redAccent),
                  onFocusChange: (focused) =>
                      ensureVisibleOnFocus(buttonContext, focused, alignment: 0.85),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onLogout!();
                  },
                ),
              ),
          ],
        ),
      );
    }

    return Drawer(
      backgroundColor: barBg,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final extraScale = (textScale - 1.0).clamp(0.0, 2.0);
            final estimatedChromeHeight =
                (showBackToShortcuts ? 230.0 : 165.0) +
                (extraScale * (showBackToShortcuts ? 110.0 : 65.0));
            final minListHeight = 160.0 + (extraScale * 60.0);
            final useCompactDrawerScroll =
                constraints.maxHeight.isFinite &&
                (constraints.maxHeight - estimatedChromeHeight) < minListHeight;

            if (useCompactDrawerScroll) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildProfileHeader(compact: true),
                  Expanded(
                    child: Sidebar(
                      isExpanded: true,
                      customWidth: double.infinity,
                      onToggle: () {
                        Navigator.of(context).pop();
                      },
                      selectedIndex: _sidebarSelectedIndex,
                      onItemSelected: (index) {
                        setState(() {
                          _setSidebarIndex(index);
                        });
                        Navigator.of(context).pop();
                      },
                      onExport: _exportData,
                      isRoot: menuVisibility.isRoot,
                      showGtd: menuVisibility.showGtd,
                      showGtdAndSupressao: menuVisibility.showGtdAndSupressao,
                      melhoriasBugsCountOverride: widget.melhoriasBugsCount,
                      claroDrawerScrollSlots: (
                        header: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                              child: roleBadgeRow,
                            ),
                            if (showBackToShortcuts)
                              buildShortcutsButton(compact: true),
                          ],
                        ),
                        footer: buildFooter(compact: true),
                      ),
                    ),
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildProfileHeader(compact: false),
                if (showBackToShortcuts) buildShortcutsButton(compact: false),
                Expanded(
                  child: Sidebar(
                    isExpanded: true,
                    customWidth: double.infinity,
                    onToggle: () {
                      Navigator.of(context).pop();
                    },
                    selectedIndex: _sidebarSelectedIndex,
                    onItemSelected: (index) {
                      setState(() {
                        _setSidebarIndex(index);
                      });
                      Navigator.of(context).pop();
                    },
                    onExport: _exportData,
                    isRoot: menuVisibility.isRoot,
                    showGtd: menuVisibility.showGtd,
                    showGtdAndSupressao: menuVisibility.showGtdAndSupressao,
                    melhoriasBugsCountOverride: widget.melhoriasBugsCount,
                  ),
                ),
                buildFooter(compact: false),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget _buildTestApp({
  required double textScale,
  required Widget home,
  ThemeData? theme,
}) {
  final effectiveTheme = theme ?? TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: effectiveTheme.copyWith(
      textTheme: effectiveTheme.textTheme.apply(fontFamily: 'Roboto'),
    ),
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      );
    },
    home: home,
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadRealTestFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('Drawer integrado com Sidebar - acesso geral no tema Claro', () {
    testWidgets(
      '568x320 / 200%: altura útil >= 1 módulo completo, rolagem por gesto, último módulo legível/acionável, teclado, X acessível >= 48x48, Atalhos, Exportar, Perfil e Sair',
      (tester) async {
        tester.view.physicalSize = const Size(568, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final selectedIndices = <int>[];
        var atalhosCount = 0;
        var profileCount = 0;
        var logoutCount = 0;
        var exportCount = 0;

        await tester.pumpWidget(
          _buildTestApp(
            textScale: 2.0,
            home: _DrawerTaskFlowHarness(
              initialSelectedIndex: 0,
              melhoriasBugsCount: 120,
              onBackToShortcuts: () => atalhosCount++,
              onOpenProfile: () => profileCount++,
              onLogout: () => logoutCount++,
              onExport: () => exportCount++,
              onItemSelected: selectedIndices.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final abrir = find.text('Abrir menu de módulos');
        final drawer = find.byType(Drawer);
        final sidebar = find.byType(Sidebar);

        Future<void> abrirDrawer() async {
          await tester.tap(abrir);
          await tester.pumpAndSettle();
          expect(drawer, findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        await abrirDrawer();

        // Controle X com nome semântico não vazio, ação de toque e área >= 48x48 px.
        final botaoFechar = find.descendant(
          of: drawer,
          matching: find.widgetWithIcon(IconButton, Icons.close),
        );
        expect(botaoFechar, findsOneWidget);
        final closeSemantics =
            tester.getSemantics(botaoFechar).getSemanticsData();
        expect(closeSemantics.label.trim(), equals('Fechar menu'));
        expect(closeSemantics.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(closeSemantics.hasAction(SemanticsAction.tap), isTrue);
        final closeSize = tester.getSize(botaoFechar);
        expect(closeSize.width, greaterThanOrEqualTo(48.0));
        expect(closeSize.height, greaterThanOrEqualTo(48.0));

        // Altura útil da lista de módulos >= 1 linha completa (primeiro e último módulo).
        final lista =
            find.descendant(of: sidebar, matching: find.byType(Scrollable)).first;
        final areaLista = tester.getRect(lista);
        final primeiroModuloTexto = find.text('Atividades');
        final ultimoModuloTexto = find.text('Melhorias e Bugs');
        expect(primeiroModuloTexto, findsOneWidget);
        expect(ultimoModuloTexto, findsOneWidget);

        final primeiroModuloItem = find
            .ancestor(of: primeiroModuloTexto, matching: find.byType(InkWell))
            .first;
        final ultimoModuloItem = find
            .ancestor(of: ultimoModuloTexto, matching: find.byType(InkWell))
            .first;
        final alturaPrimeiroModulo = tester.getRect(primeiroModuloItem).height;
        final alturaUltimoModulo = tester.getRect(ultimoModuloItem).height;

        expect(
          areaLista.height,
          greaterThanOrEqualTo(alturaPrimeiroModulo),
          reason:
              'Em 568x320/2.0 a lista precisa comportar ao menos um módulo inteiro.',
        );
        expect(
          areaLista.height,
          greaterThanOrEqualTo(alturaUltimoModulo),
          reason:
              'Em 568x320/2.0 a lista precisa comportar integralmente o último módulo com badge.',
        );

        // Permissões de Operador preservadas (entradas restritas continuam ocultas).
        final restrictedAppItems = AppMenuConfig.allItems.where(
          (item) => !item.isVisible(
            isRoot: false,
            showGtd: false,
            showGtdAndSupressao: false,
          ),
        );
        for (final restricted in restrictedAppItems) {
          expect(
            find.text(restricted.label),
            findsNothing,
            reason:
                'Destino restrito não deve aparecer no perfil Operador: ${restricted.label}',
          );
        }
        final commonSidebarIndices = AppMenuConfig.getVisibleItems(
          isRoot: false,
          showGtd: false,
          showGtdAndSupressao: false,
        )
            .where((item) => !_kHeaderBarOnlyMenuIndices.contains(item.index))
            .map((item) => item.index)
            .toList();
        expect(
          commonSidebarIndices,
          equals(<int>[0, 1, 2, 20, 27, 16, 17, 18, 19, 23, 26]),
        );
        // Assistentes IA (28) visível exclusivamente para jpfilho@axia.com.br (nem mesmo outro root).
        expect(MenuVisibility.isAuthorizedAiEmail('jpfilho@axia.com.br'), isTrue);
        expect(MenuVisibility.isAuthorizedAiEmail('  JPFILHO@AXIA.COM.BR '), isTrue);
        expect(MenuVisibility.isAuthorizedAiEmail('admin@axia.com.br'), isFalse);
        expect(
          AppMenuConfig.getVisibleItems(
            isRoot: true,
            showGtd: true,
            showGtdAndSupressao: true,
            showAiAssistants: false,
          ).any((item) => item.index == 28),
          isFalse,
        );
        expect(
          AppMenuConfig.getVisibleItems(
            isRoot: false,
            showGtd: true,
            showGtdAndSupressao: true,
            showAiAssistants: true,
          ).any((item) => item.index == 28),
          isTrue,
        );

        // Atalho Início visível e acionável ao abrir.
        final atalhoInicio = find.text('Início (Painel de Atalhos)').hitTestable();
        expect(atalhoInicio, findsOneWidget);
        await tester.tap(atalhoInicio);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(atalhosCount, equals(1));

        // Reabre e valida gesto de rolagem + último módulo (índice 26) + badge 99+.
        await abrirDrawer();
        final scrollPosition = tester.state<ScrollableState>(lista).position;
        expect(scrollPosition.maxScrollExtent, greaterThan(0));
        await tester.timedDragFrom(
          areaLista.center,
          const Offset(0, -270),
          const Duration(milliseconds: 400),
        );
        await tester.pumpAndSettle();
        expect(
          scrollPosition.pixels,
          greaterThan(0),
          reason: 'O gesto vertical precisa rolar a lista de módulos.',
        );

        scrollPosition.jumpTo(scrollPosition.maxScrollExtent);
        await tester.pumpAndSettle();

        final recorteUltimo =
            tester.getRect(ultimoModuloItem).intersect(areaLista);
        final rectTextoUltimo = tester.getRect(ultimoModuloTexto);
        final alturaTextoVisivel =
            rectTextoUltimo.intersect(areaLista).height;
        expect(recorteUltimo.isEmpty, isFalse);
        expect(
          recorteUltimo.height,
          greaterThanOrEqualTo(alturaUltimoModulo - 1.0),
        );
        expect(
          alturaTextoVisivel,
          greaterThanOrEqualTo(rectTextoUltimo.height - 1.0),
        );
        expect(find.text('99+'), findsOneWidget);
        expect(find.text('Meu Perfil').hitTestable(), findsOneWidget);
        expect(find.text('Sair').hitTestable(), findsOneWidget);

        await tester.tapAt(recorteUltimo.center);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(find.text('Destino selecionado: 26'), findsOneWidget);
        expect(selectedIndices.last, equals(26));

        // Exportar, Meu Perfil, Sair e fechamento por X.
        await abrirDrawer();
        final exportFinder = find.bySemanticsLabel('Exportar');
        await tester.ensureVisible(exportFinder);
        await tester.pumpAndSettle();
        await tester.tap(exportFinder);
        await tester.pumpAndSettle();
        expect(exportCount, equals(1));

        final perfilFinder = find.text('Meu Perfil');
        await tester.ensureVisible(perfilFinder);
        await tester.pumpAndSettle();
        await tester.tap(perfilFinder);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(profileCount, equals(1));

        await abrirDrawer();
        final sairFinder = find.text('Sair');
        await tester.ensureVisible(sairFinder);
        await tester.pumpAndSettle();
        await tester.tap(sairFinder);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(logoutCount, equals(1));

        await abrirDrawer();
        await tester.tap(botaoFechar);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);

        // Foco e ativação por teclado: primeiro módulo (0), último módulo (26) e X.
        await abrirDrawer();
        final focusedFirst = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Atividades'),
        );
        expect(focusedFirst, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(find.text('Destino selecionado: 0'), findsOneWidget);

        await abrirDrawer();
        final focusedLast = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 99\+ em aberto')),
          maxTabs: 40,
        );
        expect(focusedLast, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);
        expect(find.text('Destino selecionado: 26'), findsOneWidget);

        await abrirDrawer();
        final focusedClose = await _tabUntilFocused(
          tester,
          botaoFechar,
          maxTabs: 40,
        );
        expect(focusedClose, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(drawer, findsNothing);

        expect(atalhosCount, equals(1));
        expect(profileCount, equals(1));
        expect(logoutCount, equals(1));
        expect(exportCount, equals(1));
        expect(tester.takeException(), isNull);
      },
    );

    const normalViewports = <(double, double, double)>[
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ];

    for (final (width, height, scale) in normalViewports) {
      testWidgets(
        '${width.toInt()}x${height.toInt()} / ${(scale * 100).round()}%: preserva geometria familiar do Claro, X acessível >= 48x48, rolagem, índice 26, teclado, Atalhos, Perfil e Sair',
        (tester) async {
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          var atalhosCount = 0;
          var profileCount = 0;
          var logoutCount = 0;

          await tester.pumpWidget(
            _buildTestApp(
              textScale: scale,
              home: _DrawerTaskFlowHarness(
                initialSelectedIndex: 0,
                melhoriasBugsCount: 7,
                onBackToShortcuts: () => atalhosCount++,
                onOpenProfile: () => profileCount++,
                onLogout: () => logoutCount++,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final abrir = find.text('Abrir menu de módulos');
          final drawer = find.byType(Drawer);
          final sidebar = find.byType(Sidebar);

          Future<void> abrirDrawer() async {
            await tester.tap(abrir);
            await tester.pumpAndSettle();
            expect(drawer, findsOneWidget);
            expect(tester.takeException(), isNull);
          }

          await abrirDrawer();

          // Controle X acessível e >= 48x48 px.
          final botaoFechar = find.descendant(
            of: drawer,
            matching: find.widgetWithIcon(IconButton, Icons.close),
          );
          expect(botaoFechar, findsOneWidget);
          final closeSemantics =
              tester.getSemantics(botaoFechar).getSemanticsData();
          expect(closeSemantics.label.trim(), equals('Fechar menu'));
          expect(closeSemantics.hasFlag(SemanticsFlag.isButton), isTrue);
          expect(closeSemantics.hasAction(SemanticsAction.tap), isTrue);
          final closeSize = tester.getSize(botaoFechar);
          expect(closeSize.width, greaterThanOrEqualTo(48.0));
          expect(closeSize.height, greaterThanOrEqualTo(48.0));

          // Geometria familiar preservada nas alturas usuais:
          // Atalhos e rodapé permanecem fora do Sidebar (fixos) e hit-testable.
          expect(
            find.descendant(
              of: sidebar,
              matching: find.text('Início (Painel de Atalhos)'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(of: sidebar, matching: find.text('Meu Perfil')),
            findsNothing,
          );
          expect(find.text('Meu Perfil').hitTestable(), findsOneWidget);
          expect(find.text('Sair').hitTestable(), findsOneWidget);

          // Atalhos.
          final areaInicio =
              find.text('Início (Painel de Atalhos)').hitTestable();
          expect(areaInicio, findsOneWidget);
          await tester.tap(areaInicio);
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(atalhosCount, equals(1));

          // Rolagem por gesto e seleção do último módulo (Melhorias e Bugs = 26).
          await abrirDrawer();
          final lista = find
              .descendant(of: sidebar, matching: find.byType(Scrollable))
              .first;
          final areaLista = tester.getRect(lista);
          final novoDestino = find.text('Melhorias e Bugs');
          final item = find
              .ancestor(of: novoDestino, matching: find.byType(InkWell))
              .first;
          expect(
            areaLista.height,
            greaterThanOrEqualTo(tester.getRect(item).height),
          );

          final pos = tester.state<ScrollableState>(lista).position;
          await tester.timedDragFrom(
            areaLista.center,
            const Offset(0, -270),
            const Duration(milliseconds: 400),
          );
          await tester.pumpAndSettle();
          expect(pos.pixels, greaterThan(0));

          pos.jumpTo(pos.maxScrollExtent);
          await tester.pumpAndSettle();

          final recorte = tester.getRect(item).intersect(areaLista);
          final rectTexto = tester.getRect(novoDestino);
          expect(recorte.isEmpty, isFalse);
          expect(
            rectTexto.intersect(areaLista).height,
            greaterThanOrEqualTo(rectTexto.height - 1.0),
          );
          expect(find.text('7'), findsOneWidget);

          await tester.tapAt(recorte.center);
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(find.text('Destino selecionado: 26'), findsOneWidget);

          // Foco e ativação por teclado até Melhorias e Bugs (26).
          await abrirDrawer();
          final focusedBugs = await _tabUntilFocused(
            tester,
            find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 7 em aberto')),
            maxTabs: 40,
          );
          expect(focusedBugs, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(find.text('Destino selecionado: 26'), findsOneWidget);

          // Meu Perfil por callback simulado.
          await abrirDrawer();
          await tester.tap(find.text('Meu Perfil'));
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(profileCount, equals(1));

          // Sair por callback simulado.
          await abrirDrawer();
          await tester.tap(find.text('Sair'));
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(logoutCount, equals(1));

          // Fechamento via botão X.
          await abrirDrawer();
          await tester.tap(botaoFechar);
          await tester.pumpAndSettle();
          expect(drawer, findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva comportamento legado nos temas Escuro e AXIA sem ativar layout do Claro',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final entry in <(String, ThemeData)>[
          ('Escuro', TaskFlowTheme.dark()),
          ('AXIA', TaskFlowTheme.axia()),
        ]) {
          await tester.pumpWidget(
            _buildTestApp(
              textScale: 1.0,
              theme: entry.$2,
              home: _DrawerTaskFlowHarness(
                key: ValueKey('drawer_${entry.$1}'),
                melhoriasBugsCount: 5,
                onBackToShortcuts: () {},
                onLogout: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Abrir menu de módulos'));
          await tester.pumpAndSettle();

          expect(find.byType(Drawer), findsOneWidget);
          expect(
            find.text('Menu'),
            findsNothing,
            reason:
                '${entry.$1} não deve ativar o cabeçalho exclusivo do tema Claro.',
          );
          expect(
            find.bySemanticsLabel('Fechar menu'),
            findsNothing,
            reason:
                '${entry.$1} deve preservar o Drawer legado sem alterações.',
          );
          expect(find.text('Atividades'), findsOneWidget);
          expect(find.text('Melhorias e Bugs'), findsOneWidget);

          final closeButton = find.descendant(
            of: find.byType(Drawer),
            matching: find.widgetWithIcon(IconButton, Icons.close),
          );
          await tester.tap(closeButton);
          await tester.pumpAndSettle();
          expect(find.byType(Drawer), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
