import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/confirmacao_ordens_view.dart';
import 'package:task2026/widgets/horas_metas_view.dart';

Widget _buildHost(Widget child, {required ThemeData theme}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(body: child),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('HorasMetasView — Refinamento Visual, Responsividade e Preferências', () {
    testWidgets('renderiza sem overflow nos 3 temas (Light, Dark, AXIA) em 1920x1080', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(_buildHost(const HorasMetasView(), theme: theme));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('RESUMO DE ALOCAÇÃO'), findsNWidgets(2));
        expect(find.text('ANO'), findsOneWidget);
        expect(find.text('MÊS'), findsOneWidget);
        expect(find.text('STATUS'), findsOneWidget);
        expect(find.text('EMPREGADOS'), findsOneWidget);
        expect(find.text('Sem base alocada'), findsNWidgets(2));
        expect(find.text('Horas acumuladas no mês'), findsAtLeastNWidgets(1));
        expect(find.text('Horas Extras'), findsOneWidget);
        expect(find.text('Recolher gráficos'), findsOneWidget);
      }
    });

    testWidgets('renderiza bloco superior responsivo sem overflow em 1440x900 e 1366x768', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1.0;

      for (final size in const [Size(1440, 900), Size(1366, 768)]) {
        tester.view.physicalSize = size;
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(_buildHost(const HorasMetasView(), theme: TaskFlowTheme.light()));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('RESUMO DE ALOCAÇÃO'), findsNWidgets(2));
        expect(find.text('Recolher gráficos'), findsOneWidget);
      }
    });

    testWidgets('permite recolher e expandir gráficos persistindo preferência no SharedPreferences', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(_buildHost(const HorasMetasView(), theme: TaskFlowTheme.light()));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Recolher gráficos'), findsOneWidget);
      await tester.tap(find.text('Recolher gráficos'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Expandir gráficos'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('horas_metas_hide_charts'), isTrue);

      await tester.tap(find.text('Expandir gráficos'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Recolher gráficos'), findsOneWidget);
      expect(prefs.getBool('horas_metas_hide_charts'), isFalse);
    });
  });

  group('ConfirmacaoOrdensView (IW41) — Renderização e Temas', () {
    testWidgets('renderiza cabeçalho, busca, abas e botão Nova Confirmação nos 3 temas sem overflow', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(_buildHost(const ConfirmacaoOrdensView(), theme: theme));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Confirmação de Ordens (IW41)'), findsOneWidget);
        expect(find.text('Confirmações'), findsOneWidget);
        expect(find.text('SAP (Tabela)'), findsOneWidget);
        expect(find.text('Nova Confirmação'), findsOneWidget);
      }
    });
  });
}
