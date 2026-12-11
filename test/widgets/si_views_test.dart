import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/widgets/si_calendar_view.dart';
import 'package:task2026/widgets/si_dashboard_view.dart';
import 'package:task2026/widgets/si_view.dart';

Widget _host(Widget child, {required ThemeData theme}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(body: child),
  );
}

List<SI> _sampleSIs() {
  final now = DateTime.now();
  return [
    SI(
      id: 'si-1',
      solicitacao: '00014031/26H',
      tipo: 'T7',
      textoBreve: 'Manutenção preventiva em disjuntor 230kV',
      local: 'TSD',
      localInstalacao: 'SE TERESINA II',
      dataInicio: DateTime(now.year, now.month, 10),
      dataFim: DateTime(now.year, now.month, 12),
      horaInicio: '08:00:00',
      horaFim: '17:00:00',
      statusSistema: 'CRI.',
      statusUsuario: 'CRSI',
      cen: 'HF5C',
      atribAT: 'AT-001',
    ),
    SI(
      id: 'si-2',
      solicitacao: '00005835/26H',
      tipo: 'T1',
      textoBreve: 'Inspeção termográfica barramento 500kV',
      local: 'SJI',
      localInstalacao: 'SE SÃO JOÃO DO PIAUÍ',
      dataInicio: DateTime(now.year, now.month, 15),
      dataFim: DateTime(now.year, now.month, 15),
      horaInicio: '09:30:00',
      horaFim: '16:00:00',
      statusSistema: 'PREP',
      statusUsuario: 'CRSI ANEX',
      cen: 'HF5C',
    ),
    SI(
      id: 'si-3',
      solicitacao: '00001299/25H',
      tipo: 'T5',
      textoBreve: 'Intervenção encerrada em transformador T1',
      local: 'TSA',
      localInstalacao: 'SE TERESINA',
      dataInicio: DateTime(now.year, now.month, 2),
      dataFim: DateTime(now.year, now.month, 3),
      statusSistema: 'CONC',
      statusUsuario: 'CONC',
      cen: 'HF5C',
    ),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('SIView — Toolbar 3 grupos, Temas e Responsividade', () {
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
        await tester.pumpWidget(_host(const SIView(), theme: theme));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('SIs'), findsOneWidget);
        expect(find.text('Abertas'), findsOneWidget);
        expect(find.text('Concluídas'), findsOneWidget);
        expect(find.text('Todas'), findsOneWidget);
        expect(find.text('Tabela'), findsOneWidget);
        expect(find.text('Cards'), findsOneWidget);
        expect(find.text('Calendário'), findsOneWidget);
        expect(find.text('Dashboard'), findsOneWidget);
        expect(find.text('Importar CSV'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.text('Filtros'), findsOneWidget);
        expect(find.text('Exportar'), findsOneWidget);
      }
    });

    testWidgets('renderiza sem overflow em 1440x900 e 1366x768 e alterna painel de filtros', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1.0;

      for (final size in const [Size(1440, 900), Size(1366, 768)]) {
        tester.view.physicalSize = size;
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(_host(SIView(key: ValueKey(size)), theme: TaskFlowTheme.light()));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('SIs'), findsOneWidget);
        await tester.tap(find.text('Filtros'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Limpar filtros'), findsOneWidget);
      }
    });
  });

  group('SiCalendarView & SiDashboardView — Fixtures Representativas e Temas', () {
    testWidgets('SiCalendarView renderiza fixtures nos 3 temas sem overflow', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final sis = _sampleSIs();
      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(
          _host(SiCalendarView(sis: sis, onSITap: (_) {}), theme: theme),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(SiCalendarView), findsOneWidget);
        expect(
          find.textContaining('SIs posicionadas pela Data Fim'),
          findsOneWidget,
        );
      }
    });

    testWidgets('SiDashboardView renderiza KPIs, composição com canceladas e gráficos nos 3 temas sem overflow', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1.0;

      final sis = [
        ..._sampleSIs(),
        SI(
          id: 'si-4',
          solicitacao: '00009999/26H',
          tipo: 'T7',
          textoBreve: 'SI cancelada para validar composição exata',
          local: 'TSD',
          statusSistema: 'CANC',
          statusUsuario: 'CANC',
        ),
      ];
      for (final size in const [Size(1920, 1080), Size(1440, 900), Size(1366, 768)]) {
        tester.view.physicalSize = size;
        for (final theme in [
          TaskFlowTheme.light(),
          TaskFlowTheme.dark(),
          TaskFlowTheme.axia(),
        ]) {
          await tester.pumpWidget(
            _host(
              SiDashboardView(sis: sis, sisProgramadasIds: const {'si-1'}),
              theme: theme,
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.byType(SiDashboardView), findsOneWidget);
          expect(find.textContaining('1 canceladas'), findsAtLeastNWidgets(1));
        }
      }
    });

    test('SI.fromCSVParts preserva datas, horários e status originais', () {
      final si = SI.fromCSVParts([
        '',
        '00001299/25H',
        'T5',
        'Manutenção preventiva',
        '01.04.2026',
        'SE TERESINA',
        'USER1',
        '10.04.2026',
        '12.04.2026',
        'CRSI',
        'CRI.',
        'MNSE.TSA',
        'HF5C',
        'X',
        '08:00:00',
        '17:30:00',
        'AT-009',
      ]);
      expect(si.solicitacao, '00001299/25H');
      expect(si.tipo, 'T5');
      expect(si.dataInicio, DateTime(2026, 4, 10));
      expect(si.dataFim, DateTime(2026, 4, 12));
      expect(si.horaInicio, '08:00:00');
      expect(si.horaFim, '17:30:00');
      expect(si.statusSistema, 'CRI.');
      expect(si.statusUsuario, 'CRSI');
      expect(si.atribAT, 'AT-009');
    });
  });
}
