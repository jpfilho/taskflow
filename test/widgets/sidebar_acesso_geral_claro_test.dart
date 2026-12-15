import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/header_bar.dart';
import 'package:task2026/widgets/sidebar.dart';

/// Mapeia o rótulo exibido no [Sidebar] real para cada índice do [AppMenuConfig].
/// Nota: o índice 0 está rotulado como 'Programação' em [AppMenuConfig] e como
/// 'Atividades' no [Sidebar] de produção (preservado sem alterar contratos).
String _sidebarLabelFor(AppMenuItem item) {
  if (item.index == 0) {
    return 'Atividades';
  }
  return item.label;
}

/// Índices entregues pelo HeaderBar/footer global (não renderizados no Sidebar).
const Set<int> _kHeaderBarOnlyMenuIndices = {14, 15};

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
  int maxTabs = 30,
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

Widget _buildClaroTestApp({
  required double textScale,
  required Widget home,
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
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

class _DesktopSidebarHarness extends StatefulWidget {
  final bool initialExpanded;
  final int initialSelectedIndex;
  final int melhoriasBugsCount;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onExport;
  final ValueChanged<bool>? onExpandedChanged;

  const _DesktopSidebarHarness({
    required this.initialExpanded,
    required this.initialSelectedIndex,
    required this.melhoriasBugsCount,
    required this.onItemSelected,
    required this.onExport,
    this.onExpandedChanged,
  });

  @override
  State<_DesktopSidebarHarness> createState() => _DesktopSidebarHarnessState();
}

class _DesktopSidebarHarnessState extends State<_DesktopSidebarHarness> {
  late bool _isExpanded;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initialExpanded;
    _selectedIndex = widget.initialSelectedIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          Sidebar(
            isExpanded: _isExpanded,
            onToggle: () {
              setState(() => _isExpanded = !_isExpanded);
              widget.onExpandedChanged?.call(_isExpanded);
            },
            selectedIndex: _selectedIndex,
            onItemSelected: (index) {
              setState(() => _selectedIndex = index);
              widget.onItemSelected(index);
            },
            onExport: widget.onExport,
            isRoot: false,
            showGtd: false,
            showGtdAndSupressao: false,
            melhoriasBugsCountOverride: widget.melhoriasBugsCount,
          ),
          const Expanded(
            child: Center(
              child: Text('Área principal'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileDrawerSidebarHarness extends StatefulWidget {
  final GlobalKey<ScaffoldState> scaffoldKey;
  final int initialSelectedIndex;
  final int melhoriasBugsCount;
  final bool closeOnSelect;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onExport;

  const _MobileDrawerSidebarHarness({
    required this.scaffoldKey,
    required this.initialSelectedIndex,
    required this.melhoriasBugsCount,
    required this.closeOnSelect,
    required this.onItemSelected,
    required this.onExport,
  });

  @override
  State<_MobileDrawerSidebarHarness> createState() =>
      _MobileDrawerSidebarHarnessState();
}

class _MobileDrawerSidebarHarnessState
    extends State<_MobileDrawerSidebarHarness> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialSelectedIndex;
  }

  @override
  Widget build(BuildContext context) {
    const barBg = Color(0xFF1E3A5F);
    return Scaffold(
      key: widget.scaffoldKey,
      drawer: Drawer(
        backgroundColor: barBg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Simula o orçamento vertical real do Drawer externo (cabeçalho,
              // atalho Início e rodapé) sem reproduzir o overflow horizontal do
              // rodapé em Row do main.dart (registrado como lacuna externa).
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                decoration: BoxDecoration(
                  color: barBg,
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Operador Padrão',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'operador.padrao@fixture.local',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'OPERADOR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Início (Painel de Atalhos)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Sidebar(
                  isExpanded: true,
                  customWidth: double.infinity,
                  onToggle: () => Navigator.of(context).pop(),
                  selectedIndex: _selectedIndex,
                  onItemSelected: (index) {
                    setState(() => _selectedIndex = index);
                    widget.onItemSelected(index);
                    if (widget.closeOnSelect) {
                      Navigator.of(context).pop();
                    }
                  },
                  onExport: widget.onExport,
                  isRoot: false,
                  showGtd: false,
                  showGtdAndSupressao: false,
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
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                child: const Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Meu Perfil',
                      style: TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    Text(
                      'Sair',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: const Center(
        child: Text('Conteúdo móvel'),
      ),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Sidebar - acesso geral no tema Claro', () {
    testWidgets(
      'alinha destinos comuns ao AppMenuConfig, omite restritos e comprova Chat/Config no HeaderBar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final commonAppItems = AppMenuConfig.getVisibleItems(
          isRoot: false,
          showGtd: false,
          showGtdAndSupressao: false,
        );
        final expectedSidebarItems = commonAppItems
            .where((item) => !_kHeaderBarOnlyMenuIndices.contains(item.index))
            .toList();
        final restrictedAppItems = AppMenuConfig.allItems
            .where(
              (item) => !item.isVisible(
                isRoot: false,
                showGtd: false,
                showGtdAndSupressao: false,
              ),
            )
            .toList();

        // Garante que o fixture usa os índices reais do AppMenuConfig.
        expect(
          expectedSidebarItems.map((e) => e.index).toList(),
          equals(<int>[0, 1, 2, 20, 27, 16, 17, 18, 19, 23, 26]),
        );
        expect(
          commonAppItems.where((e) => e.index == 15 && e.label == 'Chat'),
          hasLength(1),
        );
        expect(
          commonAppItems
              .where((e) => e.index == 14 && e.label == 'Configurações'),
          hasLength(1),
        );

        final selectedIndices = <int>[];
        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            home: _DesktopSidebarHarness(
              initialExpanded: true,
              initialSelectedIndex: 0,
              melhoriasBugsCount: 7,
              onItemSelected: selectedIndices.add,
              onExport: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Verifica presença e ordem vertical real de todos os 11 destinos comuns.
        double previousDy = -1;
        for (final item in expectedSidebarItems) {
          final label = _sidebarLabelFor(item);
          final finder = find.text(label);
          expect(finder, findsOneWidget, reason: 'Destino ausente: $label');
          final dy = tester.getTopLeft(finder).dy;
          expect(
            dy,
            greaterThan(previousDy),
            reason: 'Ordem inesperada para $label (index ${item.index})',
          );
          previousDy = dy;
        }

        // Verifica que todas as entradas restritas (Dashboard, Root, Documentos,
        // GTD, Supressão, Linhas de Transmissão etc.) continuam ausentes.
        for (final restricted in restrictedAppItems) {
          expect(
            find.text(restricted.label),
            findsNothing,
            reason:
                'Entrada restrita não deve aparecer no perfil comum: ${restricted.label}',
          );
        }

        // Chat (15) e Configurações (14) não são itens do Sidebar; pertencem ao HeaderBar.
        expect(find.text('Chat'), findsNothing);
        expect(find.text('Configurações'), findsNothing);

        // Comprova entrega de Chat e Configurações via HeaderBar no tema Claro.
        var chatTriggered = false;
        var configTriggered = false;
        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            home: Scaffold(
              body: HeaderBarLightAtividadesLayout(
                isMobile: false,
                startDate: DateTime(2026, 5, 1),
                endDate: DateTime(2026, 5, 31),
                onDateRangeChanged: (_, __) {},
                onCreate: () {},
                onChat: () => chatTriggered = true,
                onConfig: () => configTriggered = true,
                canEditTasks: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Chat'), findsOneWidget);
        expect(find.byTooltip('Configurações'), findsNothing);
        await tester.tap(find.byTooltip('Chat'));
        await tester.pump();
        expect(chatTriggered, isTrue);

        // Quando o perfil pode editar tarefas, HeaderBar também expõe Configurações.
        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            home: Scaffold(
              body: HeaderBarLightAtividadesLayout(
                isMobile: false,
                startDate: DateTime(2026, 5, 1),
                endDate: DateTime(2026, 5, 31),
                onDateRangeChanged: (_, __) {},
                onCreate: () {},
                onChat: () {},
                onConfig: () => configTriggered = true,
                canEditTasks: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Configurações'), findsOneWidget);
        await tester.tap(find.byTooltip('Configurações'));
        await tester.pump();
        expect(configTriggered, isTrue);
      },
    );

    testWidgets(
      'desktop expandido e compacto: alternância sem overflow, nome acessível, foco, badge e callbacks por índice',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final selectedIndices = <int>[];
        var exportClicks = 0;
        bool? lastExpandedState;

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            home: _DesktopSidebarHarness(
              initialExpanded: true,
              initialSelectedIndex: 0,
              melhoriasBugsCount: 7,
              onItemSelected: selectedIndices.add,
              onExport: () => exportClicks++,
              onExpandedChanged: (value) => lastExpandedState = value,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(Sidebar)).width, equals(240.0));
        expect(find.text('Menu'), findsOneWidget);
        expect(find.text('Exportar'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);

        // Rótulos longos não usam corte em 1 linha com reticências no tema Claro.
        for (final longLabel in const [
          'Confirmação de Ordens',
          'Álbuns de Imagens',
          'Melhorias e Bugs',
        ]) {
          final textWidget = tester.widget<Text>(find.text(longLabel));
          expect(textWidget.softWrap, isTrue);
          expect(textWidget.maxLines, isNull);
          expect(textWidget.overflow, isNull);
        }

        // Verifica estado selecionado inicial na árvore semântica.
        final initialSelectedSemantics = tester
            .getSemantics(find.bySemanticsLabel('Atividades'))
            .getSemanticsData();
        expect(initialSelectedSemantics.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(
          initialSelectedSemantics.hasFlag(SemanticsFlag.isSelected),
          isTrue,
        );
        expect(
          initialSelectedSemantics.hasAction(SemanticsAction.tap),
          isTrue,
        );

        // Aciona todos os 11 destinos comuns no modo expandido e valida índice real.
        final expectedCommonItems = AppMenuConfig.getVisibleItems(
          isRoot: false,
          showGtd: false,
          showGtdAndSupressao: false,
        )
            .where((item) => !_kHeaderBarOnlyMenuIndices.contains(item.index))
            .toList();

        for (final item in expectedCommonItems) {
          final label = _sidebarLabelFor(item);
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(selectedIndices.last, equals(item.index));
        }

        // Aciona Exportar no modo expandido.
        await tester.tap(find.bySemanticsLabel('Exportar'));
        await tester.pumpAndSettle();
        expect(exportClicks, equals(1));

        // Alterna para o modo compacto e garante ausência de overflow durante a animação.
        await tester.tap(find.bySemanticsLabel('Recolher menu'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();

        expect(lastExpandedState, isFalse);
        expect(tester.getSize(find.byType(Sidebar)).width, equals(60.0));
        expect(find.text('Menu'), findsNothing);
        expect(find.text('7'), findsOneWidget);

        // Nome acessível preservado no modo compacto para ações e todos os destinos.
        expect(find.bySemanticsLabel('Expandir menu'), findsOneWidget);
        expect(find.bySemanticsLabel('Exportar'), findsOneWidget);
        for (final item in expectedCommonItems) {
          final label = _sidebarLabelFor(item);
          final pattern = item.index == 26
              ? RegExp(r'Melhorias e Bugs, 7 em aberto')
              : label;
          final finder = find.bySemanticsLabel(pattern);
          expect(
            finder,
            findsOneWidget,
            reason: 'Nome acessível ausente no modo compacto: $label',
          );
        }

        // Callback por índice via toque no modo compacto.
        for (final pair in const <(String, int)>[
          ('Atividades', 0),
          ('Notas SAP', 16),
          ('Ordens', 17),
          ('ATs', 18),
          ('SIs', 19),
          ('Álbuns de Imagens', 23),
        ]) {
          final finder = find.bySemanticsLabel(pair.$1);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
          expect(selectedIndices.last, equals(pair.$2));
        }

        // Foco e ativação por teclado no modo compacto (Exportar + Notas SAP + Expandir).
        final focusedExport = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Exportar'),
        );
        expect(focusedExport, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(exportClicks, equals(2));

        final focusedNotas = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Notas SAP'),
        );
        expect(focusedNotas, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selectedIndices.last, equals(16));

        final focusedExpand = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Expandir menu'),
        );
        expect(focusedExpand, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(lastExpandedState, isTrue);
        expect(tester.getSize(find.byType(Sidebar)).width, equals(240.0));

        // Foco e ativação por teclado no modo expandido (Confirmação de Ordens = 27).
        final focusedConfirmacao = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Confirmação de Ordens'),
        );
        expect(focusedConfirmacao, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(selectedIndices.last, equals(27));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Sidebar expandido em 200%: rolagem, rótulos longos, badge 99+, toque, teclado e alternância compacta sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final selectedIndices = <int>[];
        bool? lastExpandedState;

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 2.0,
            home: _DesktopSidebarHarness(
              initialExpanded: true,
              initialSelectedIndex: 0,
              melhoriasBugsCount: 120,
              onItemSelected: selectedIndices.add,
              onExport: () {},
              onExpandedChanged: (value) => lastExpandedState = value,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final sidebarRect = tester.getRect(find.byType(Sidebar));
        expect(sidebarRect.width, equals(240.0));
        expect(
          tester.getRect(find.text('Menu')).right,
          lessThanOrEqualTo(sidebarRect.right + 0.5),
        );
        expect(
          tester.getRect(find.text('Exportar')).right,
          lessThanOrEqualTo(sidebarRect.right + 0.5),
        );

        final scrollableFinder = find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(Scrollable),
        );
        expect(scrollableFinder, findsOneWidget);
        final scrollableState = tester.state<ScrollableState>(scrollableFinder);
        expect(scrollableState.position.maxScrollExtent, greaterThan(0));

        // Rótulos longos e contador 99+ acessíveis por toque com rolagem dentro da largura do Sidebar.
        for (final pair in const <(String, int)>[
          ('Confirmação de Ordens', 27),
          ('Álbuns de Imagens', 23),
          ('Melhorias e Bugs', 26),
        ]) {
          final target = find.text(pair.$1);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(target).right,
            lessThanOrEqualTo(sidebarRect.right + 0.5),
          );
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(selectedIndices.last, equals(pair.$2));
        }

        final badgeRect = tester.getRect(find.text('99+'));
        expect(badgeRect.right, lessThanOrEqualTo(sidebarRect.right + 0.5));

        // Navegação real por Tab até Melhorias e Bugs (26) com rolagem e ativação por Enter.
        scrollableState.position.jumpTo(0);
        await tester.pumpAndSettle();
        final focusedBugs = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 99\+ em aberto')),
        );
        expect(focusedBugs, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selectedIndices.last, equals(26));

        // Alterna para compacto e volta para expandido a 200% sem overflow durante a animação.
        await tester.tap(find.bySemanticsLabel('Recolher menu'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(lastExpandedState, isFalse);

        final compactRect = tester.getRect(find.byType(Sidebar));
        expect(compactRect.width, equals(60.0));
        await tester.ensureVisible(find.text('99+'));
        await tester.pumpAndSettle();
        final compactBadgeRect = tester.getRect(find.text('99+'));
        expect(compactBadgeRect.left, greaterThanOrEqualTo(compactRect.left - 0.5));
        expect(compactBadgeRect.right, lessThanOrEqualTo(compactRect.right + 0.5));
        expect(
          find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 99\+ em aberto')),
          findsOneWidget,
        );

        await tester.tap(find.bySemanticsLabel('Expandir menu'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(lastExpandedState, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Drawer móvel em 320x640 / 200%: rolagem, toque, teclado, rótulos longos e badge 99+',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final scaffoldKey = GlobalKey<ScaffoldState>();
        final selectedIndices = <int>[];
        var exportClicks = 0;

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 2.0,
            home: _MobileDrawerSidebarHarness(
              scaffoldKey: scaffoldKey,
              initialSelectedIndex: 0,
              melhoriasBugsCount: 120,
              closeOnSelect: false,
              onItemSelected: selectedIndices.add,
              onExport: () => exportClicks++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        scaffoldKey.currentState!.openDrawer();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final drawerRect = tester.getRect(find.byType(Drawer));
        final sidebarRect = tester.getRect(find.byType(Sidebar));
        expect(drawerRect.width, lessThanOrEqualTo(320.0));
        expect(sidebarRect.right, lessThanOrEqualTo(drawerRect.right + 0.5));

        // Cabeçalho e ação Exportar legíveis sem extrapolar largura do Drawer.
        expect(find.text('Menu'), findsOneWidget);
        expect(find.text('Exportar'), findsOneWidget);
        expect(
          tester.getRect(find.text('Menu')).right,
          lessThanOrEqualTo(drawerRect.right + 0.5),
        );
        expect(
          tester.getRect(find.text('Exportar')).right,
          lessThanOrEqualTo(drawerRect.right + 0.5),
        );

        // Comprova que a rolagem vertical está ativa em 320x640 / 200%.
        final scrollableFinder = find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(Scrollable),
        );
        expect(scrollableFinder, findsOneWidget);
        final scrollableState = tester.state<ScrollableState>(scrollableFinder);
        expect(scrollableState.position.maxScrollExtent, greaterThan(0));

        // Verifica item selecionado inicial (Atividades = 0) via semântica.
        final initialSelectedData = tester
            .getSemantics(find.bySemanticsLabel('Atividades'))
            .getSemanticsData();
        expect(initialSelectedData.hasFlag(SemanticsFlag.isSelected), isTrue);

        // Comprova toque com rolagem em todos os 11 destinos comuns e rótulos longos.
        final expectedCommonItems = AppMenuConfig.getVisibleItems(
          isRoot: false,
          showGtd: false,
          showGtdAndSupressao: false,
        )
            .where((item) => !_kHeaderBarOnlyMenuIndices.contains(item.index))
            .toList();

        for (final item in expectedCommonItems) {
          final label = _sidebarLabelFor(item);
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          final rect = tester.getRect(target);
          expect(rect.height, greaterThan(0));
          expect(rect.right, lessThanOrEqualTo(drawerRect.right + 0.5));
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(selectedIndices.last, equals(item.index));
        }

        // Badge 99+ de Melhorias e Bugs visível e dentro dos limites do Drawer.
        final badgeFinder = find.text('99+');
        expect(badgeFinder, findsOneWidget);
        final badgeRect = tester.getRect(badgeFinder);
        expect(badgeRect.right, lessThanOrEqualTo(drawerRect.right + 0.5));
        final selectedBugsSemantics = tester
            .getSemantics(
              find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 99\+ em aberto')),
            )
            .getSemanticsData();
        expect(selectedBugsSemantics.hasFlag(SemanticsFlag.isSelected), isTrue);

        // Acesso por teclado em 320x640 / 200% (navega via Tab e ativa com Enter).
        scrollableState.position.jumpTo(0);
        await tester.pumpAndSettle();
        final focusedExport = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Exportar'),
        );
        expect(focusedExport, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(exportClicks, equals(1));

        final focusedAlbuns = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel('Álbuns de Imagens'),
        );
        expect(focusedAlbuns, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selectedIndices.last, equals(23));

        // Entradas restritas continuam ausentes no Drawer comum.
        for (final restricted in const [
          'Dashboard',
          'Documentos',
          'GTD',
          'Linhas de Transmissão',
          'Supressão de Vegetação',
        ]) {
          expect(find.text(restricted), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Drawer móvel em 390x844 / 160%: rolagem, toque em todos os destinos comuns e teclado',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final scaffoldKey = GlobalKey<ScaffoldState>();
        final selectedIndices = <int>[];

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.6,
            home: _MobileDrawerSidebarHarness(
              scaffoldKey: scaffoldKey,
              initialSelectedIndex: 16,
              melhoriasBugsCount: 14,
              closeOnSelect: false,
              onItemSelected: selectedIndices.add,
              onExport: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        scaffoldKey.currentState!.openDrawer();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final drawerRect = tester.getRect(find.byType(Drawer));
        expect(
          tester.getRect(find.text('Menu')).right,
          lessThanOrEqualTo(drawerRect.right + 0.5),
        );
        expect(
          tester.getRect(find.text('Exportar')).right,
          lessThanOrEqualTo(drawerRect.right + 0.5),
        );
        final scrollableFinder = find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(Scrollable),
        );
        final scrollableState = tester.state<ScrollableState>(scrollableFinder);
        expect(scrollableState.position.maxScrollExtent, greaterThan(0));

        // Verifica item selecionado inicial (Notas SAP = 16) via semântica.
        final selectedData = tester
            .getSemantics(find.bySemanticsLabel('Notas SAP'))
            .getSemanticsData();
        expect(selectedData.hasFlag(SemanticsFlag.isSelected), isTrue);

        // Testa toque em todos os 11 destinos comuns do Sidebar.
        final expectedCommonItems = AppMenuConfig.getVisibleItems(
          isRoot: false,
          showGtd: false,
          showGtdAndSupressao: false,
        )
            .where((item) => !_kHeaderBarOnlyMenuIndices.contains(item.index))
            .toList();

        for (final item in expectedCommonItems) {
          final label = _sidebarLabelFor(item);
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(target).right,
            lessThanOrEqualTo(drawerRect.right + 0.5),
          );
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(selectedIndices.last, equals(item.index));
        }

        // Contador 14 legível no fim da lista.
        expect(find.text('14'), findsOneWidget);
        expect(
          tester.getRect(find.text('14')).right,
          lessThanOrEqualTo(drawerRect.right + 0.5),
        );

        // Navegação por teclado até Melhorias e Bugs (26) com rolagem automática.
        scrollableState.position.jumpTo(0);
        await tester.pumpAndSettle();
        final focusedBugs = await _tabUntilFocused(
          tester,
          find.bySemanticsLabel(RegExp(r'Melhorias e Bugs, 14 em aberto')),
        );
        expect(focusedBugs, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selectedIndices.last, equals(26));

        // Entradas restritas continuam ausentes no Drawer comum.
        for (final restricted in const [
          'Dashboard',
          'Documentos',
          'GTD',
          'Linhas de Transmissão',
          'Supressão de Vegetação',
        ]) {
          expect(find.text(restricted), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva layout legado nos temas Escuro e AXIA (alteração restrita ao Claro)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        bool? lightResult;
        bool? darkResult;
        bool? axiaResult;

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            theme: TaskFlowTheme.light(),
            home: Builder(
              builder: (context) {
                lightResult = Sidebar.shouldUseLightThemeLayout(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(lightResult, isTrue);

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            theme: TaskFlowTheme.dark(),
            home: Builder(
              builder: (context) {
                darkResult = Sidebar.shouldUseLightThemeLayout(context);
                return _DesktopSidebarHarness(
                  initialExpanded: true,
                  initialSelectedIndex: 0,
                  melhoriasBugsCount: 5,
                  onItemSelected: (_) {},
                  onExport: () {},
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(darkResult, isFalse);
        expect(find.text('Menu'), findsNothing);
        expect(find.text('Atividades'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _buildClaroTestApp(
            textScale: 1.0,
            theme: TaskFlowTheme.axia(),
            home: Builder(
              builder: (context) {
                axiaResult = Sidebar.shouldUseLightThemeLayout(context);
                return _DesktopSidebarHarness(
                  initialExpanded: true,
                  initialSelectedIndex: 0,
                  melhoriasBugsCount: 5,
                  onItemSelected: (_) {},
                  onExport: () {},
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(axiaResult, isFalse);
        expect(find.text('Menu'), findsNothing);
        expect(find.text('Atividades'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
