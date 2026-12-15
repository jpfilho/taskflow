import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/providers/theme_provider.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/configuracao_view.dart';

import 'captura_r3.dart';

Widget _buildHost({
  required ThemeProvider themeProvider,
  double textScale = 1.0,
}) {
  return ListenableBuilder(
    listenable: themeProvider,
    builder: (context, _) {
      final base = themeProvider.themeData;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto')),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: ConfiguracaoView(themeProvider: themeProvider),
      );
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'tema-r24-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() async {
    ThemeService.themeWriterOverride = null;
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() {
    ThemeService.themeWriterOverride = null;
  });

  testWidgets(
    'gravação recusada em Tema Claro mantém tema anterior, exibe erro e salva ao tentar novamente',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      final provider = ThemeProvider();
      await tester.pumpWidget(_buildHost(themeProvider: provider));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tema do Aplicativo'));
      await tester.pumpAndSettle();

      var permitirGravacao = false;
      ThemeService.themeWriterOverride = (theme) async => permitirGravacao;

      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      // Diálogo permanece aberto com erro explícito e tema confirmado mantido
      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsOneWidget);
      expect(
        find.text('Não foi possível salvar o tema. Tente novamente.'),
        findsOneWidget,
      );
      expect(provider.currentTheme, AppTheme.light);
      expect(ThemeService.getCurrentTheme(), AppTheme.light);

      await capturarR3(tester, 'tema-erro-persistencia', pasta: 'r24');

      // Libera gravação e tenta novamente
      permitirGravacao = true;
      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsNothing);
      expect(provider.currentTheme, AppTheme.dark);
      expect(ThemeService.getCurrentTheme(), AppTheme.dark);
    },
  );

  testWidgets(
    'exceção na gravação mantém tema confirmado e sinaliza falha sem exceção não tratada',
    (tester) async {
      final provider = ThemeProvider();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));

      ThemeService.themeWriterOverride = (_) async {
        throw Exception('Falha simulada de armazenamento de tema');
      };

      final saved = await provider.setTheme(AppTheme.axia);
      expect(saved, isFalse);
      expect(provider.currentTheme, AppTheme.light);
      expect(
        provider.themeError,
        'Não foi possível salvar o tema. Tente novamente.',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gravação tardia não sobrescreve a última escolha e recarga preserva o último tema',
    (tester) async {
      final provider = ThemeProvider();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));

      final lenta = Completer<bool>();
      final ordensGravadas = <AppTheme>[];
      ThemeService.themeWriterOverride = (theme) async {
        ordensGravadas.add(theme);
        if (theme == AppTheme.dark) {
          return lenta.future;
        }
        final prefs = await SharedPreferences.getInstance();
        return prefs.setInt('app_theme', theme.index);
      };

      final futureLenta = provider.setTheme(AppTheme.dark);
      await tester.pump();
      final futureRapida = provider.setTheme(AppTheme.axia);

      // Só libera a gravação tardia depois de registrar a escolha mais recente ('axia')
      lenta.complete(true);
      final resultados = await Future.wait([futureLenta, futureRapida]);

      expect(resultados[0], isFalse);
      expect(resultados[1], isTrue);
      expect(ordensGravadas, [AppTheme.dark, AppTheme.axia]);
      expect(provider.currentTheme, AppTheme.axia);
      expect(provider.themeError, isNull);

      // Após recarga completa do ThemeService, a última escolha permanece
      final recarregado = await ThemeService.loadTheme();
      expect(recarregado, AppTheme.axia);
    },
  );

  testWidgets(
    'celular 390x844 a 1,6x exibe erro de persistência legível sem overflow e fecha ao salvar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      final provider = ThemeProvider();
      await tester.pumpWidget(_buildHost(themeProvider: provider, textScale: 1.6));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tema do Aplicativo'));
      await tester.pumpAndSettle();

      var permitir = false;
      ThemeService.themeWriterOverride = (_) async => permitir;

      await tester.tap(find.text('Axia'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível salvar o tema. Tente novamente.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capturarR3(tester, 'tema-erro-celular', pasta: 'r24');

      permitir = true;
      await tester.tap(find.text('Axia'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsNothing);
      expect(provider.currentTheme, AppTheme.axia);
      expect(find.text('Tema atual: Axia'), findsOneWidget);
    },
  );

  testWidgets(
    'índice fora dos limites em SharedPreferences retorna AppTheme.light sem RangeError',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_theme': 99});
      final loaded = await ThemeService.loadTheme();
      expect(loaded, AppTheme.light);
      expect(ThemeService.getCurrentTheme(), AppTheme.light);
    },
  );
}
