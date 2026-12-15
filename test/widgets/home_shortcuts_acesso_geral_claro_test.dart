import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/home_shortcuts_screen.dart';

class _PerfilComumFicticio {
  final String displayName;
  final bool isRoot;
  final bool showGtd;
  final bool showGtdAndSupressao;

  const _PerfilComumFicticio({
    required this.displayName,
    this.isRoot = false,
    this.showGtd = false,
    this.showGtdAndSupressao = false,
  });

  List<AppMenuItem> visibleItems() => AppMenuConfig.getVisibleItems(
    isRoot: isRoot,
    showGtd: showGtd,
    showGtdAndSupressao: showGtdAndSupressao,
  );
}

const _kPerfilComumFixture = _PerfilComumFicticio(
  displayName: 'Marina',
  isRoot: false,
  showGtd: false,
  showGtdAndSupressao: false,
);

const List<int> _kExpectedCommonIndices = <int>[
  0, // Programação
  1, // Equipe
  2, // Frota
  20, // Horas
  27, // Confirmação de Ordens
  16, // Notas SAP
  17, // Ordens
  18, // ATs
  19, // SIs
  23, // Álbuns de Imagens
  26, // Melhorias e Bugs
  15, // Chat
  14, // Configurações
];

const List<String> _kRestrictedLabelsForCommonProfile = <String>[
  'Dashboard',
  'Documento',
  'Lista',
  'Gráfico',
  'Avançar',
  'Alertas',
  'Histórico',
  'Checklist',
  'Custos',
  'Linhas de Transmissão',
  'Supressão de Vegetação',
  'Documentos',
  'GTD',
];

List<AppMenuItem> _gerarAtalhosComTitulosLongos() {
  final comuns = _kPerfilComumFixture.visibleItems();
  const overrides = <int, String>{
    0: 'Programação Operacional Integrada de Manutenção',
    27: 'Confirmação de Ordens Prioritárias de Campo',
    23: 'Álbuns de Imagens e Evidências Fotográficas',
    26: 'Melhorias e Bugs Reportados pela Operação',
    14: 'Configurações Regionais de Acesso Operacional',
  };
  return comuns
      .map(
        (item) => AppMenuItem(
          index: item.index,
          label: overrides[item.index] ?? item.label,
          icon: item.icon,
        ),
      )
      .toList(growable: false);
}

ThemeData _buildClaroTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: TFPrimitiveColors.blue600,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: TFPrimitiveColors.slate50,
    extensions: <ThemeExtension<dynamic>>[
      TaskFlowThemeExtension.light(),
    ],
  );
}

ThemeData _buildDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: TFPrimitiveColors.blue500,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: TFPrimitiveColors.slate950,
    extensions: <ThemeExtension<dynamic>>[
      TaskFlowThemeExtension.dark(),
    ],
  );
}

ThemeData _buildAxiaTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: TFPrimitiveColors.axiaBlue,
      secondary: TFPrimitiveColors.axiaNavy,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: TFPrimitiveColors.axiaOffWhite,
    appBarTheme: const AppBarTheme(
      backgroundColor: TFPrimitiveColors.axiaNavy,
    ),
    extensions: <ThemeExtension<dynamic>>[
      TaskFlowThemeExtension.axia(),
    ],
  );
}

class _ShortcutCall {
  final int index;
  final String? viewMode;
  final int? selectedTab;

  const _ShortcutCall(
    this.index, {
    this.viewMode,
    this.selectedTab,
  });
}

class _HomeShortcutsTestHost extends StatefulWidget {
  final List<AppMenuItem> items;
  final String displayName;
  final bool isRoot;
  final int? criticalAlertsCount;
  final List<_ShortcutCall> calls;

  const _HomeShortcutsTestHost({
    required this.items,
    required this.displayName,
    required this.isRoot,
    required this.calls,
    this.criticalAlertsCount,
  });

  @override
  State<_HomeShortcutsTestHost> createState() => _HomeShortcutsTestHostState();
}

class _HomeShortcutsTestHostState extends State<_HomeShortcutsTestHost> {
  _ShortcutCall? _activeDestination;

  String _describeDestination(_ShortcutCall call) {
    if (call.index == 0 && call.viewMode == 'feed' && call.selectedTab == 4) {
      return 'Destino: Feed';
    }
    if (call.index == 9) {
      return 'Destino: Pendências';
    }
    for (final item in widget.items) {
      if (item.index == call.index) {
        return 'Destino: ${item.label} (${call.index})';
      }
    }
    return 'Destino: ${call.index}';
  }

  @override
  Widget build(BuildContext context) {
    if (_activeDestination != null) {
      final label = _describeDestination(_activeDestination!);
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => setState(() => _activeDestination = null),
                    child: const Text('Voltar aos Atalhos'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final screen = HomeShortcutsScreen(
      criticalAlertsCount: widget.criticalAlertsCount,
      onShortcutTap: (index, {viewMode, selectedTab}) {
        final call = _ShortcutCall(
          index,
          viewMode: viewMode,
          selectedTab: selectedTab,
        );
        widget.calls.add(call);
        setState(() => _activeDestination = call);
      },
    );

    return screen.buildPresentation(
      context,
      allItems: widget.items,
      displayName: widget.displayName,
      isRoot: widget.isRoot,
    );
  }
}

Finder _bottomNavBar() => find.byWidgetPredicate(
  (widget) => widget is SafeArea && widget.top == false,
);

Finder _bottomNavItem(String label) => find.descendant(
  of: _bottomNavBar(),
  matching: find.text(label),
);

Finder _cardText(String label) => find.descendant(
  of: find.byType(ListView),
  matching: find.text(label),
);

Finder _cardTitleText(String label) => _cardText(label).first;

Finder _cardFor(String label) => find.ancestor(
  of: _cardText(label),
  matching: find.byType(TFCard),
);

Future<void> _pumpAtalhos(
  WidgetTester tester, {
  required Size viewport,
  required double textScale,
  required ThemeData theme,
  required List<AppMenuItem> items,
  required List<_ShortcutCall> calls,
  String displayName = 'Marina',
  bool isRoot = false,
  int? criticalAlertsCount,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: _HomeShortcutsTestHost(
        items: items,
        displayName: displayName,
        isRoot: isRoot,
        criticalAlertsCount: criticalAlertsCount,
        calls: calls,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectBottomNavWithinViewport(WidgetTester tester, Size viewport) {
  const labels = <String>['Início', 'Programação', 'Feed', 'Chat', 'Config'];
  final navRect = tester.getRect(_bottomNavBar());
  expect(navRect.left, greaterThanOrEqualTo(-0.5));
  expect(navRect.right, lessThanOrEqualTo(viewport.width + 0.5));
  expect(navRect.bottom, lessThanOrEqualTo(viewport.height + 0.5));

  final buttonRects = <Rect>[];
  for (final label in labels) {
    final textFinder = _bottomNavItem(label);
    expect(textFinder, findsOneWidget);
    final buttonFinder = find.ancestor(
      of: textFinder,
      matching: find.byType(InkWell),
    );
    expect(buttonFinder, findsOneWidget);
    final rect = tester.getRect(buttonFinder);
    expect(rect.left, greaterThanOrEqualTo(-0.5));
    expect(rect.right, lessThanOrEqualTo(viewport.width + 0.5));
    expect(rect.bottom, lessThanOrEqualTo(viewport.height + 0.5));
    buttonRects.add(rect);
  }

  for (int i = 0; i < buttonRects.length - 1; i++) {
    expect(
      buttonRects[i].right,
      lessThanOrEqualTo(buttonRects[i + 1].left + 0.5),
      reason: 'Botões adjacentes da navegação inferior não devem se sobrepor',
    );
  }
}

Finder _shortcutsScrollable() => find
    .descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _materializeInShortcutsList(
  WidgetTester tester,
  Finder target, {
  double delta = 120.0,
  int maxScrolls = 100,
}) async {
  final scrollable = _shortcutsScrollable();
  for (var attempt = 0;
      target.evaluate().isEmpty && attempt < maxScrolls;
      attempt++) {
    await tester.drag(scrollable, Offset(0, -delta));
    await tester.pumpAndSettle();
  }
  expect(target, findsAtLeastNWidgets(1));
}

Future<Rect> _scrollTargetIntoShortcutsViewport(
  WidgetTester tester,
  Finder target, {
  double alignment = 0.0,
}) async {
  await _materializeInShortcutsList(tester, target);
  await Scrollable.ensureVisible(
    tester.element(target.first),
    alignment: alignment,
    duration: Duration.zero,
  );
  await tester.pumpAndSettle();
  return tester.getRect(target.first);
}

Rect _expectVisibleInShortcutsViewport(
  WidgetTester tester,
  Finder target,
  Size viewport, {
  required String reason,
}) {
  final listRect = tester.getRect(find.byType(ListView));
  final navRect = tester.getRect(_bottomNavBar());
  final targetRect = tester.getRect(target.first);
  final visibleRect = targetRect.intersect(listRect);

  expect(listRect.bottom, lessThanOrEqualTo(navRect.top + 0.5));
  expect(targetRect.left, greaterThanOrEqualTo(-0.5), reason: reason);
  expect(
    targetRect.right,
    lessThanOrEqualTo(viewport.width + 0.5),
    reason: reason,
  );
  expect(visibleRect.height, greaterThan(0), reason: reason);
  expect(
    visibleRect.top,
    greaterThanOrEqualTo(listRect.top - 0.5),
    reason: reason,
  );
  expect(
    visibleRect.bottom,
    lessThanOrEqualTo(navRect.top + 0.5),
    reason: reason,
  );
  return visibleRect;
}

bool _isControlFocused(WidgetTester tester, Finder control) {
  final primaryFocus = FocusManager.instance.primaryFocus;
  final focusContext = primaryFocus?.context;
  if (primaryFocus == null || focusContext == null) {
    return false;
  }
  if (control.evaluate().isEmpty) {
    return false;
  }
  final controlElement = tester.element(control.first);
  if (focusContext == controlElement) {
    return true;
  }
  var focusInsideControl = false;
  focusContext.visitAncestorElements((ancestor) {
    if (ancestor == controlElement) {
      focusInsideControl = true;
      return false;
    }
    return true;
  });
  if (focusInsideControl) {
    return true;
  }
  if (primaryFocus is FocusScopeNode) {
    return false;
  }
  var controlInsideFocus = false;
  controlElement.visitAncestorElements((ancestor) {
    if (ancestor == focusContext) {
      controlInsideFocus = true;
      return false;
    }
    return true;
  });
  return controlInsideFocus;
}

Future<void> _focusControlViaTab(
  WidgetTester tester,
  Finder control, {
  int maxTabs = 60,
}) async {
  for (int i = 0; i < maxTabs && !_isControlFocused(tester, control); i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(
    _isControlFocused(tester, control),
    isTrue,
    reason: 'Esperava alcançar o controle interativo real pela tecla Tab',
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AppMenuConfig — lista comum para perfil fictício sem flags elevadas', () {
    test('preserva 13 destinos comuns e omite Root, Documentos, GTD e flags condicionais', () {
      final items = _kPerfilComumFixture.visibleItems();

      expect(
        items.map((item) => item.index).toList(),
        equals(_kExpectedCommonIndices),
      );
      expect(items.length, equals(13));
      expect(items.any((item) => item.forRootOnly), isFalse);
      expect(items.any((item) => item.forGtdOnly), isFalse);
      expect(items.any((item) => item.forGtdAndSupressaoOnly), isFalse);

      final labels = items.map((item) => item.label).toSet();
      for (final restricted in _kRestrictedLabelsForCommonProfile) {
        expect(
          labels.contains(restricted),
          isFalse,
          reason: 'Perfil comum não deve receber o destino restrito "$restricted"',
        );
      }

      // Garante que os itens restritos existem em AppMenuConfig.allItems (não foram removidos da fonte)
      final allLabels = AppMenuConfig.allItems.map((item) => item.label).toSet();
      expect(allLabels.contains('Documentos'), isTrue);
      expect(allLabels.contains('GTD'), isTrue);
      expect(allLabels.contains('Supressão de Vegetação'), isTrue);
      expect(allLabels.contains('Dashboard'), isTrue);
    });
  });

  group('HomeShortcutsScreen — Claro telefone 320x640/200% e 390x844/160%', () {
    testWidgets('320x640/200%: duas colunas adaptáveis, navegação inferior, volta de Feed/Pendências e retorno dos 13 atalhos comuns', (tester) async {
      final items = _kPerfilComumFixture.visibleItems();
      final calls = <_ShortcutCall>[];
      const viewport = Size(320, 640);

      await _pumpAtalhos(
        tester,
        viewport: viewport,
        textScale: 2.0,
        theme: _buildClaroTheme(),
        items: items,
        calls: calls,
        displayName: _kPerfilComumFixture.displayName,
        isRoot: _kPerfilComumFixture.isRoot,
        criticalAlertsCount: 3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Olá, Marina!'), findsOneWidget);
      expect(find.text('OPERADOR'), findsOneWidget);
      expect(find.text('ADMINISTRADOR ROOT'), findsNothing);
      expect(find.text('13 disponíveis'), findsOneWidget);

      // Ausência de destinos restritos na árvore renderizada
      for (final restricted in _kRestrictedLabelsForCommonProfile) {
        expect(find.text(restricted), findsNothing);
      }

      _expectBottomNavWithinViewport(tester, viewport);

      // Volta de Pendências Críticas quando existentes (no topo da lista)
      expect(find.text('PENDÊNCIAS CRÍTICAS'), findsOneWidget);
      expect(
        find.text('3 atividades requerem atenção imediata.'),
        findsOneWidget,
      );
      final visibleAlertsRect = _expectVisibleInShortcutsViewport(
        tester,
        _cardFor('PENDÊNCIAS CRÍTICAS'),
        viewport,
        reason: 'Card de Pendências Críticas deve estar visível no viewport',
      );
      await tester.tapAt(visibleAlertsRect.center);
      await tester.pumpAndSettle();
      expect(find.text('Destino: Pendências'), findsOneWidget);
      expect(calls.last.index, equals(9));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();
      expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);

      // Navegação inferior: Início permanece na tela
      final callsBeforeInicio = calls.length;
      await tester.tap(_bottomNavItem('Início'));
      await tester.pumpAndSettle();
      expect(calls.length, equals(callsBeforeInicio));
      expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);

      // Navegação inferior: Feed -> volta aos Atalhos
      await tester.tap(_bottomNavItem('Feed'));
      await tester.pumpAndSettle();
      expect(find.text('Destino: Feed'), findsOneWidget);
      expect(calls.last.index, equals(0));
      expect(calls.last.viewMode, equals('feed'));
      expect(calls.last.selectedTab, equals(4));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();
      expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);

      // Navegação inferior: Programação, Chat e Config
      for (final entry in <(String, int)>[
        ('Programação', 0),
        ('Chat', 15),
        ('Config', 14),
      ]) {
        await tester.tap(_bottomNavItem(entry.$1));
        await tester.pumpAndSettle();
        expect(calls.last.index, equals(entry.$2));
        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();
        expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);
      }

      // Prova duas colunas pelos retângulos dos cartões reais após materializar pela rolagem
      expect(find.byType(GridView), findsNothing);
      await _scrollTargetIntoShortcutsViewport(
        tester,
        _cardFor('Programação'),
        alignment: 0.0,
      );
      final firstRect = tester.getRect(_cardFor('Programação'));
      final secondRect = tester.getRect(_cardFor('Equipe'));
      expect(firstRect.left, greaterThanOrEqualTo(-0.5));
      expect(secondRect.right, lessThanOrEqualTo(viewport.width + 0.5));
      expect(firstRect.top, closeTo(secondRect.top, 0.5));
      expect(firstRect.height, closeTo(secondRect.height, 0.5));
      expect(secondRect.left, greaterThan(firstRect.right));
      expect(firstRect.width, closeTo(secondRect.width, 1.0));
      if (_cardFor('Frota').evaluate().isNotEmpty) {
        final thirdRect = tester.getRect(_cardFor('Frota'));
        expect(thirdRect.left, closeTo(firstRect.left, 1.0));
        expect(thirdRect.top, greaterThan(firstRect.bottom));
      }
      for (final restricted in _kRestrictedLabelsForCommonProfile) {
        expect(find.text(restricted), findsNothing);
      }

      // Todos os 13 atalhos comuns atingíveis por rolagem (inclusive último item "Configurações") com retorno
      for (final item in items) {
        final isLast = item.index == items.last.index;
        final card = _cardFor(item.label);
        final cardRect = await _scrollTargetIntoShortcutsViewport(
          tester,
          card,
          alignment: isLast ? 1.0 : 0.0,
        );
        final visibleRect = _expectVisibleInShortcutsViewport(
          tester,
          card,
          viewport,
          reason: 'Card "${item.label}" deve ser atingível no viewport',
        );
        if (isLast) {
          final navRect = tester.getRect(_bottomNavBar());
          expect(
            cardRect.bottom,
            lessThanOrEqualTo(navRect.top + 0.5),
            reason: 'Último card "${item.label}" não pode ficar oculto sob a barra inferior',
          );
        }

        await tester.tapAt(visibleRect.center);
        await tester.pumpAndSettle();
        expect(find.text('Destino: ${item.label} (${item.index})'), findsOneWidget);
        expect(calls.last.index, equals(item.index));

        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();
        expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);
      }

      expect(tester.takeException(), isNull);
    });

    testWidgets('390x844/160%: ausência de Pendências quando count é zero, cliques e retorno no último item', (tester) async {
      final items = _kPerfilComumFixture.visibleItems();
      final calls = <_ShortcutCall>[];
      const viewport = Size(390, 844);

      await _pumpAtalhos(
        tester,
        viewport: viewport,
        textScale: 1.6,
        theme: _buildClaroTheme(),
        items: items,
        calls: calls,
        displayName: _kPerfilComumFixture.displayName,
        isRoot: _kPerfilComumFixture.isRoot,
        criticalAlertsCount: 0,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('PENDÊNCIAS CRÍTICAS'), findsNothing);
      expect(find.text('OPERADOR'), findsOneWidget);
      expect(find.text('13 disponíveis'), findsOneWidget);
      expect(find.byType(GridView), findsNothing);
      expect(find.byType(IntrinsicHeight), findsNWidgets(7));

      _expectBottomNavWithinViewport(tester, viewport);

      // Card com título real longo sem elipse
      final confirmCard = _cardFor('Confirmação de Ordens');
      await tester.ensureVisible(confirmCard);
      await tester.pumpAndSettle();
      final confirmTitle = tester.widget<Text>(_cardTitleText('Confirmação de Ordens'));
      expect(confirmTitle.overflow, isNull);
      expect(confirmTitle.maxLines, isNull);

      await tester.tap(confirmCard);
      await tester.pumpAndSettle();
      expect(calls.last.index, equals(27));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();

      // Último item ("Configurações", índice 14) atingível e sem oclusão
      final lastCard = _cardFor('Configurações');
      await tester.ensureVisible(lastCard);
      await tester.pumpAndSettle();
      final lastRect = tester.getRect(lastCard);
      final navRect = tester.getRect(_bottomNavBar());
      expect(lastRect.bottom, lessThanOrEqualTo(navRect.top + 0.5));

      await tester.tap(lastCard);
      await tester.pumpAndSettle();
      expect(find.text('Destino: Configurações (14)'), findsOneWidget);
      expect(calls.last.index, equals(14));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();

      // Volta de Feed em 390x844/160%
      await tester.tap(_bottomNavItem('Feed'));
      await tester.pumpAndSettle();
      expect(find.text('Destino: Feed'), findsOneWidget);
      expect(calls.last.index, equals(0));
      expect(calls.last.viewMode, equals('feed'));
      expect(calls.last.selectedTab, equals(4));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();
      expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('títulos longos fictícios em 320x640/200% e 390x844/160% sem overflow nem elipse, inclusive no último item', (tester) async {
      final longItems = _gerarAtalhosComTitulosLongos();

      for (final scenario in <(Size, double)>[
        (const Size(320, 640), 2.0),
        (const Size(390, 844), 1.6),
      ]) {
        final calls = <_ShortcutCall>[];
        await _pumpAtalhos(
          tester,
          viewport: scenario.$1,
          textScale: scenario.$2,
          theme: _buildClaroTheme(),
          items: longItems,
          calls: calls,
          displayName: _kPerfilComumFixture.displayName,
          isRoot: false,
          criticalAlertsCount: 2,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(GridView), findsNothing);
        _expectBottomNavWithinViewport(tester, scenario.$1);

        const firstLongLabel = 'Programação Operacional Integrada de Manutenção';
        await _scrollTargetIntoShortcutsViewport(
          tester,
          _cardText(firstLongLabel),
          alignment: 0.0,
        );
        final firstLongTitle = tester.widget<Text>(_cardTitleText(firstLongLabel));
        expect(firstLongTitle.overflow, isNull);
        expect(firstLongTitle.maxLines, isNull);
        _expectVisibleInShortcutsViewport(
          tester,
          _cardTitleText(firstLongLabel),
          scenario.$1,
          reason: 'Legenda longa "$firstLongLabel" deve aparecer no viewport',
        );

        const lastLongLabel = 'Configurações Regionais de Acesso Operacional';
        final lastCard = _cardFor(lastLongLabel);
        final lastRect = await _scrollTargetIntoShortcutsViewport(
          tester,
          lastCard,
          alignment: 1.0,
        );

        final lastTitle = tester.widget<Text>(_cardTitleText(lastLongLabel));
        expect(lastTitle.overflow, isNull);
        expect(lastTitle.maxLines, isNull);
        final visibleLastRect = _expectVisibleInShortcutsViewport(
          tester,
          lastCard,
          scenario.$1,
          reason: 'Último card longo "$lastLongLabel" deve aparecer no viewport',
        );

        final navRect = tester.getRect(_bottomNavBar());
        expect(lastRect.right, lessThanOrEqualTo(scenario.$1.width + 0.5));
        expect(lastRect.bottom, lessThanOrEqualTo(navRect.top + 0.5));

        await tester.tapAt(visibleLastRect.center);
        await tester.pumpAndSettle();
        expect(find.text('Destino: $lastLongLabel (14)'), findsOneWidget);
        expect(calls.last.index, equals(14));
        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('teclado (Tab + Enter/Space) alcança e ativa Pendências, último item e Feed em 320x640/200%', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        final items = _kPerfilComumFixture.visibleItems();
        final calls = <_ShortcutCall>[];

        await _pumpAtalhos(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          theme: _buildClaroTheme(),
          items: items,
          calls: calls,
          displayName: _kPerfilComumFixture.displayName,
          isRoot: false,
          criticalAlertsCount: 4,
        );

        // 1) Pendências Críticas localizado por semântica, percorrido com Tab e ativado por Enter
        final alertsControl = find.descendant(
          of: find.byType(ListView),
          matching: find.bySemanticsLabel(RegExp('PENDÊNCIAS CRÍTICAS')),
        );
        expect(alertsControl, findsOneWidget);
        await _focusControlViaTab(tester, alertsControl);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Destino: Pendências'), findsOneWidget);
        expect(calls.last.index, equals(9));
        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();

        // 2) Último item ("Configurações", índice 14) materializado, localizado por semântica, Tab + Enter
        await _scrollTargetIntoShortcutsViewport(
          tester,
          _cardFor('Configurações'),
          alignment: 1.0,
        );
        final lastCardControl = find.descendant(
          of: find.byType(ListView),
          matching: find.bySemanticsLabel(RegExp('Configurações')),
        );
        expect(lastCardControl, findsOneWidget);
        await _focusControlViaTab(tester, lastCardControl);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Destino: Configurações (14)'), findsOneWidget);
        expect(calls.last.index, equals(14));
        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();

        // 3) Barra inferior ("Feed") localizado por semântica, percorrido com Tab e ativado por Space
        final feedControl = find.descendant(
          of: _bottomNavBar(),
          matching: find.bySemanticsLabel('Feed'),
        );
        expect(feedControl, findsOneWidget);
        await _focusControlViaTab(tester, feedControl);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(find.text('Destino: Feed'), findsOneWidget);
        expect(calls.last.index, equals(0));
        expect(calls.last.viewMode, equals('feed'));
        expect(calls.last.selectedTab, equals(4));
        await tester.tap(find.text('Voltar aos Atalhos'));
        await tester.pumpAndSettle();
        expect(find.text('MÓDULOS OPERACIONAIS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semanticsHandle.dispose();
      }
    });
  });

  group('HomeShortcutsScreen — 768x900/160%, 1440x900/100% e preservação de outros temas', () {
    testWidgets('768x900/160% no Claro mantém layout padrão sem overflow e permite navegação completa', (tester) async {
      final items = _kPerfilComumFixture.visibleItems();
      final calls = <_ShortcutCall>[];
      const viewport = Size(768, 900);

      await _pumpAtalhos(
        tester,
        viewport: viewport,
        textScale: 1.6,
        theme: _buildClaroTheme(),
        items: items,
        calls: calls,
        displayName: _kPerfilComumFixture.displayName,
        isRoot: false,
        criticalAlertsCount: 2,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(GridView), findsOneWidget);
      expect(find.text('OPERADOR'), findsOneWidget);
      expect(find.text('13 disponíveis'), findsOneWidget);
      for (final restricted in _kRestrictedLabelsForCommonProfile) {
        expect(find.text(restricted), findsNothing);
      }
      _expectBottomNavWithinViewport(tester, viewport);

      final lastCard = _cardFor('Configurações');
      await tester.ensureVisible(lastCard);
      await tester.pumpAndSettle();
      await tester.tap(lastCard);
      await tester.pumpAndSettle();
      expect(calls.last.index, equals(14));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();

      await tester.tap(_bottomNavItem('Feed'));
      await tester.pumpAndSettle();
      expect(calls.last.index, equals(0));
      expect(calls.last.viewMode, equals('feed'));
      expect(calls.last.selectedTab, equals(4));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('1440x900/100% no Claro preserva desktop sem alterações indevidas', (tester) async {
      final items = _kPerfilComumFixture.visibleItems();
      final calls = <_ShortcutCall>[];
      const viewport = Size(1440, 900);

      await _pumpAtalhos(
        tester,
        viewport: viewport,
        textScale: 1.0,
        theme: _buildClaroTheme(),
        items: items,
        calls: calls,
        displayName: _kPerfilComumFixture.displayName,
        isRoot: false,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(GridView), findsOneWidget);
      expect(find.text('PENDÊNCIAS CRÍTICAS'), findsNothing);
      expect(find.text('13 disponíveis'), findsOneWidget);
      _expectBottomNavWithinViewport(tester, viewport);

      final lastCard = _cardFor('Configurações');
      await tester.ensureVisible(lastCard);
      await tester.pumpAndSettle();
      await tester.tap(lastCard);
      await tester.pumpAndSettle();
      expect(calls.last.index, equals(14));
      await tester.tap(find.text('Voltar aos Atalhos'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('preserva temas Escuro e AXIA sem ativar recorte exclusivo do Claro', (tester) async {
      final items = _kPerfilComumFixture.visibleItems();

      final themes = <(String, ThemeData, Color)>[
        ('Escuro', _buildDarkTheme(), TFSemanticColors.dark().background),
        ('AXIA', _buildAxiaTheme(), TFSemanticColors.axia().background),
      ];

      for (final entry in themes) {
        // Largura estreita de telefone: garante que o branch exclusivo do Claro não vaza para Escuro/AXIA
        await _pumpAtalhos(
          tester,
          viewport: const Size(390, 844),
          textScale: 0.7,
          theme: entry.$2,
          items: items,
          calls: <_ShortcutCall>[],
          displayName: _kPerfilComumFixture.displayName,
          isRoot: false,
        );
        expect(tester.takeException(), isNull, reason: 'Tema ${entry.$1} em 390x844');
        expect(
          find.byType(GridView),
          findsOneWidget,
          reason: 'Tema ${entry.$1} deve preservar o GridView padrão',
        );
        expect(
          find.byType(IntrinsicHeight),
          findsNothing,
          reason: 'Tema ${entry.$1} não deve usar o grid exclusivo do Claro estreito',
        );
        final scaffoldNarrow = tester.widget<Scaffold>(find.byType(Scaffold).last);
        expect(scaffoldNarrow.backgroundColor, equals(entry.$3));

        // Desktop 1440x900/100%: preservação íntegra
        await _pumpAtalhos(
          tester,
          viewport: const Size(1440, 900),
          textScale: 1.0,
          theme: entry.$2,
          items: items,
          calls: <_ShortcutCall>[],
          displayName: _kPerfilComumFixture.displayName,
          isRoot: false,
        );
        expect(tester.takeException(), isNull, reason: 'Tema ${entry.$1} em 1440x900');
        expect(find.byType(GridView), findsOneWidget);
        final scaffoldDesktop = tester.widget<Scaffold>(find.byType(Scaffold).last);
        expect(scaffoldDesktop.backgroundColor, equals(entry.$3));
      }
    });
  });
}
