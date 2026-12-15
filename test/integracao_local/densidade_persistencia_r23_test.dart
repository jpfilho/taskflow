import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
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
        anonKey: 'densidade-r23-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() async {
    ThemeService.densityWriterOverride = null;
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
    await ThemeService.saveDensity(TFDensityMode.comfortable);
  });

  tearDown(() {
    ThemeService.densityWriterOverride = null;
  });

  testWidgets(
    'gravação recusada em Tema Claro mantém densidade anterior, exibe erro e salva ao tentar novamente',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);
      final provider = ThemeProvider();
      await tester.pumpWidget(_buildHost(themeProvider: provider));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Densidade da Interface'));
      await tester.pumpAndSettle();

      var permitirGravacao = false;
      ThemeService.densityWriterOverride = (mode) async => permitirGravacao;

      await tester.tap(find.text('Compacta'));
      await tester.pumpAndSettle();

      // Diálogo permanece aberto com erro explícito e densidade confirmada mantida
      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsOneWidget);
      expect(
        find.text('Não foi possível salvar a densidade. Tente novamente.'),
        findsOneWidget,
      );
      expect(provider.currentDensity, TFDensityMode.comfortable);
      expect(ThemeService.getCurrentDensity(), TFDensityMode.comfortable);

      await capturarR3(tester, 'densidade-erro-persistencia', pasta: 'r23');

      // Libera gravação e tenta novamente
      permitirGravacao = true;
      await tester.tap(find.text('Compacta'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsNothing);
      expect(provider.currentDensity, TFDensityMode.compact);
      expect(ThemeService.getCurrentDensity(), TFDensityMode.compact);
    },
  );

  testWidgets(
    'exceção na gravação mantém densidade confirmada e sinaliza falha sem exceção não tratada',
    (tester) async {
      final provider = ThemeProvider();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));

      ThemeService.densityWriterOverride = (_) async {
        throw Exception('Falha simulada de armazenamento');
      };

      final saved = await provider.setDensity(TFDensityMode.dense);
      expect(saved, isFalse);
      expect(provider.currentDensity, TFDensityMode.comfortable);
      expect(
        provider.densityError,
        'Não foi possível salvar a densidade. Tente novamente.',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gravação tardia não sobrescreve a última escolha e recarga preserva a última densidade',
    (tester) async {
      final provider = ThemeProvider();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));

      final lenta = Completer<bool>();
      final ordensGravadas = <TFDensityMode>[];
      ThemeService.densityWriterOverride = (mode) async {
        ordensGravadas.add(mode);
        if (mode == TFDensityMode.compact) {
          return lenta.future;
        }
        final prefs = await SharedPreferences.getInstance();
        return prefs.setString('ui_density', mode.name);
      };

      final futureLenta = provider.setDensity(TFDensityMode.compact);
      await tester.pump();
      final futureRapida = provider.setDensity(TFDensityMode.dense);

      // Só libera a gravação tardia depois de registrar a escolha mais recente ('dense')
      lenta.complete(true);
      final resultados = await Future.wait([futureLenta, futureRapida]);

      expect(resultados[0], isFalse);
      expect(resultados[1], isTrue);
      expect(ordensGravadas, [TFDensityMode.compact, TFDensityMode.dense]);
      expect(provider.currentDensity, TFDensityMode.dense);
      expect(provider.densityError, isNull);

      // Após recarga completa do ThemeService, a última escolha permanece
      final recarregado = await ThemeService.loadDensity();
      expect(recarregado, TFDensityMode.dense);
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

      await tester.tap(find.text('Densidade da Interface'));
      await tester.pumpAndSettle();

      var permitir = false;
      ThemeService.densityWriterOverride = (_) async => permitir;

      await tester.tap(find.text('Compacta'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível salvar a densidade. Tente novamente.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capturarR3(tester, 'densidade-erro-celular', pasta: 'r23');

      permitir = true;
      await tester.tap(find.text('Compacta'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('claro_selection_dialog_surface')), findsNothing);
      expect(provider.currentDensity, TFDensityMode.compact);
      expect(
        find.text('Densidade atual: Compacta (Ideal para notebooks (14" a 15.6").)'),
        findsOneWidget,
      );
    },
  );
}
