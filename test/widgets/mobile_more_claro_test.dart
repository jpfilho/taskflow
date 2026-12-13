import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/mobile/core/navigation/tf_mobile_navigator.dart';
import 'package:task2026/mobile/modules/more/mobile_more_screen.dart';

Future<bool> _tryLoadRobotoFromFlutterSdk() async {
  final candidates = <File>[];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add(
      File(
        Directory(flutterRoot).uri
            .resolve('bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
            .toFilePath(),
      ),
    );
  }
  var dir = File(Platform.resolvedExecutable).parent;
  for (var depth = 0; depth < 6; depth++) {
    candidates.add(
      File(dir.uri.resolve('material_fonts/Roboto-Regular.ttf').toFilePath()),
    );
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }

  for (final file in candidates) {
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      final loader = FontLoader('Roboto')
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
      return true;
    }
  }
  return false;
}

ThemeData _applyRobotoIfLoaded(ThemeData theme, bool hasRoboto) {
  if (!hasRoboto) return theme;
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
  );
}

void main() {
  var hasRoboto = false;

  setUpAll(() async {
    hasRoboto = await _tryLoadRobotoFromFlutterSdk();
  });

  Future<({List<int> destinations, int Function() logoutCount})> pumpMoreScreen(
    WidgetTester tester, {
    required ThemeData theme,
    required Size size,
    required double textScale,
  }) async {
    final destinations = <int>[];
    var loggedOut = 0;

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: _applyRobotoIfLoaded(theme, hasRoboto),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => MobileMoreScreen(
            navigator: TFMobileNavigator(
              context: context,
              onNavigateToSidebarIndex: destinations.add,
            ),
            onLogout: () => loggedOut++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    return (destinations: destinations, logoutCount: () => loggedOut);
  }

  Future<void> reveal(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.scrollUntilVisible(finder, 150);
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.35);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
  }

  testWidgets(
    'Claro 320x640 com fonte 160% quebra subtítulos e mantém destinos e modal Sair',
    (tester) async {
      final result = await pumpMoreScreen(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(320, 640),
        textScale: 1.6,
      );

      expect(find.text('OPERAÇÃO & RECURSOS'), findsOneWidget);

      final demandasSubtitleFinder = find.text(
        'Abertura e acompanhamento de chamados',
      );
      expect(demandasSubtitleFinder, findsOneWidget);
      final demandasSubtitleText = tester.widget<Text>(demandasSubtitleFinder);
      expect(demandasSubtitleText.maxLines, isNull);
      expect(demandasSubtitleText.overflow, isNull);
      final demandasParagraph = tester.renderObject<RenderParagraph>(
        demandasSubtitleFinder,
      );
      expect(demandasParagraph.didExceedMaxLines, isFalse);

      await reveal(tester, 'Demandas Operacionais');
      await tester.tap(find.text('Demandas Operacionais').hitTestable());
      await tester.pumpAndSettle();
      expect(result.destinations, [3]);

      await reveal(tester, 'SISTEMA SAP');
      await reveal(tester, 'Notas SAP');
      final notasSubtitleFinder = find.text(
        'Consulta e associação de notas de avaria',
      );
      expect(notasSubtitleFinder, findsOneWidget);
      final notasSubtitleText = tester.widget<Text>(notasSubtitleFinder);
      expect(notasSubtitleText.maxLines, isNull);
      expect(notasSubtitleText.overflow, isNull);
      expect(
        tester.renderObject<RenderParagraph>(notasSubtitleFinder).didExceedMaxLines,
        isFalse,
      );

      await tester.tap(find.text('Notas SAP').hitTestable());
      await tester.pumpAndSettle();
      expect(result.destinations, [3, 16]);

      await reveal(tester, 'ENGENHARIA & ESPECIALIDADES');
      await reveal(tester, 'PRODUTIVIDADE & SUPORTE');
      await reveal(tester, 'SISTEMA & PREFERÊNCIAS');

      await reveal(tester, 'Sair da Conta');
      await tester.tap(find.text('Sair da Conta').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Encerrar Sessão'), findsOneWidget);

      await tester.tap(find.text('Cancelar').hitTestable());
      await tester.pumpAndSettle();
      expect(result.logoutCount(), 0);
      expect(find.text('Encerrar Sessão'), findsNothing);

      await tester.tap(find.text('Sair da Conta').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Encerrar Sessão'), findsOneWidget);

      await tester.tap(find.text('Sim, Sair').hitTestable());
      await tester.pumpAndSettle();
      expect(result.logoutCount(), 1);
      expect(find.text('Encerrar Sessão'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Claro 390x844 com fonte 100% preserva densidade em linha única, destinos e modal Sair',
    (tester) async {
      final result = await pumpMoreScreen(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(390, 844),
        textScale: 1.0,
      );

      expect(find.text('OPERAÇÃO & RECURSOS'), findsOneWidget);

      final demandasSubtitleFinder = find.text(
        'Abertura e acompanhamento de chamados',
      );
      expect(demandasSubtitleFinder, findsOneWidget);
      final demandasSubtitleText = tester.widget<Text>(demandasSubtitleFinder);
      expect(demandasSubtitleText.maxLines, 1);
      expect(demandasSubtitleText.overflow, TextOverflow.ellipsis);
      if (hasRoboto) {
        expect(
          tester
              .renderObject<RenderParagraph>(demandasSubtitleFinder)
              .didExceedMaxLines,
          isFalse,
        );
      }

      await reveal(tester, 'Demandas Operacionais');
      await tester.tap(find.text('Demandas Operacionais').hitTestable());
      await tester.pumpAndSettle();
      expect(result.destinations, [3]);

      await reveal(tester, 'Notas SAP');
      await tester.tap(find.text('Notas SAP').hitTestable());
      await tester.pumpAndSettle();
      expect(result.destinations, [3, 16]);

      await reveal(tester, 'Sair da Conta');
      await tester.tap(find.text('Sair da Conta').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Encerrar Sessão'), findsOneWidget);

      await tester.tap(find.text('Cancelar').hitTestable());
      await tester.pumpAndSettle();
      expect(result.logoutCount(), 0);
      expect(find.text('Encerrar Sessão'), findsNothing);

      await tester.tap(find.text('Sair da Conta').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sim, Sair').hitTestable());
      await tester.pumpAndSettle();
      expect(result.logoutCount(), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Claro em largura curta 320x640 com fonte 100% permite quebra de subtítulo',
    (tester) async {
      await pumpMoreScreen(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(320, 640),
        textScale: 1.0,
      );

      final demandasSubtitleFinder = find.text(
        'Abertura e acompanhamento de chamados',
      );
      expect(demandasSubtitleFinder, findsOneWidget);
      final demandasSubtitleText = tester.widget<Text>(demandasSubtitleFinder);
      expect(demandasSubtitleText.maxLines, isNull);
      expect(demandasSubtitleText.overflow, isNull);
      expect(
        tester
            .renderObject<RenderParagraph>(demandasSubtitleFinder)
            .didExceedMaxLines,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Escuro preserva comportamento original dos subtítulos mesmo em 320x640 a 160%',
    (tester) async {
      await pumpMoreScreen(
        tester,
        theme: TaskFlowTheme.dark(),
        size: const Size(320, 640),
        textScale: 1.6,
      );

      final demandasSubtitleFinder = find.text(
        'Abertura e acompanhamento de chamados',
      );
      expect(demandasSubtitleFinder, findsOneWidget);
      final demandasSubtitleText = tester.widget<Text>(demandasSubtitleFinder);
      expect(demandasSubtitleText.maxLines, 1);
      expect(demandasSubtitleText.overflow, TextOverflow.ellipsis);
      expect(
        tester
            .renderObject<RenderParagraph>(demandasSubtitleFinder)
            .didExceedMaxLines,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AXIA preserva comportamento original dos subtítulos mesmo em 320x640 a 160%',
    (tester) async {
      final axiaTheme = TaskFlowTheme.axia();
      expect(axiaTheme.colorScheme.primary, TFPrimitiveColors.axiaBlue);

      await pumpMoreScreen(
        tester,
        theme: axiaTheme,
        size: const Size(320, 640),
        textScale: 1.6,
      );

      final demandasSubtitleFinder = find.text(
        'Abertura e acompanhamento de chamados',
      );
      expect(demandasSubtitleFinder, findsOneWidget);
      final demandasSubtitleText = tester.widget<Text>(demandasSubtitleFinder);
      expect(demandasSubtitleText.maxLines, 1);
      expect(demandasSubtitleText.overflow, TextOverflow.ellipsis);
      expect(
        tester
            .renderObject<RenderParagraph>(demandasSubtitleFinder)
            .didExceedMaxLines,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
