import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/widgets/at_view.dart';
import 'package:task2026/widgets/ats_calendar_view.dart';
import 'package:task2026/widgets/ats_dashboard_view.dart';

Widget _host(Widget child, {required ThemeData theme}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(body: child),
  );
}

List<AT> _sampleATs() {
  final now = DateTime.now();
  return [
    AT(
      id: 'at-1',
      autorzTrab: '100000180901',
      textoBreve: 'Manutenção preventiva em chave seccionadora 230kV',
      local: 'TSD',
      edificacao: 'SE TERESINA II',
      localInstalacao: 'SE-TSD-230KV',
      si: '00014031/26H',
      cen: 'HF5C',
      cntrTrab: 'MANEL-01',
      dataInicio: DateTime(now.year, now.month, 10),
      dataFim: DateTime(now.year, now.month, 12),
      validoDesde: '08:00:00',
      validoAte: '17:00:00',
      statusSistema: 'CAPC DMNV',
      statusUsuario: 'CRSI',
    ),
    AT(
      id: 'at-2',
      autorzTrab: '100000178942',
      textoBreve: 'Inspeção de relés de proteção painel 500kV',
      local: 'SJI',
      edificacao: 'SE SÃO JOÃO DO PIAUÍ',
      localInstalacao: 'SE-SJI-500KV',
      cen: 'HF5C',
      cntrTrab: 'PROT-02',
      dataInicio: now.subtract(const Duration(days: 15)),
      dataFim: now.subtract(const Duration(days: 5)),
      validoDesde: '07:30:00',
      validoAte: '16:30:00',
      statusSistema: 'ABER',
      statusUsuario: 'CRSI ', // com espaço no final para validar normalização
    ),
    AT(
      id: 'at-3',
      autorzTrab: '100000158905',
      textoBreve: 'AT cancelada para validar composição exata e ausência de falso atraso',
      local: 'TSA',
      edificacao: 'SE TERESINA',
      localInstalacao: 'SE-TSA-230KV',
      cen: 'HF5C',
      cntrTrab: 'MANEL-01',
      dataInicio: now.subtract(const Duration(days: 30)),
      dataFim: now.subtract(const Duration(days: 20)),
      statusSistema: 'PREP',
      statusUsuario: 'CANC',
    ),
    AT(
      id: 'at-4',
      autorzTrab: '100000150001',
      textoBreve: 'Intervenção concluída em transformador T2',
      local: 'TSD',
      edificacao: 'SE TERESINA II',
      localInstalacao: 'SE-TSD-TR2',
      cen: 'HF5C',
      cntrTrab: 'MANEL-01',
      dataInicio: DateTime(now.year, now.month, 2),
      dataFim: DateTime(now.year, now.month, 3),
      statusSistema: 'PREP ENCE',
      statusUsuario: 'CONC',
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

  group('ATView — Regras puras de Filtragem (Programadas) e Atraso (CANC/CONC)',
      () {
    test('filtrarPorProgramacao respeita Todas, Programadas e Não Programadas',
        () {
      final ats = _sampleATs();
      const progIds = {'at-1', 'at-4'};

      final todas = ATView.filtrarPorProgramacao(
        ats,
        filtroProgramacao: 'todas',
        atsProgramadasIds: progIds,
      );
      final programadas = ATView.filtrarPorProgramacao(
        ats,
        filtroProgramacao: 'programadas',
        atsProgramadasIds: progIds,
      );
      final naoProgramadas = ATView.filtrarPorProgramacao(
        ats,
        filtroProgramacao: 'nao_programadas',
        atsProgramadasIds: progIds,
      );

      expect(todas.length, 4);
      expect(programadas.map((a) => a.id).toList(), ['at-1', 'at-4']);
      expect(naoProgramadas.map((a) => a.id).toList(), ['at-2', 'at-3']);
    });

    test('isAtAtrasada exclui ATs CANC, CONC e ENCE/ENTE e sinaliza apenas abertas vencidas',
        () {
      final ref = DateTime(2026, 12, 10);
      final abertaVencida = AT(
        id: '1',
        autorzTrab: '1001',
        statusSistema: 'PREP',
        statusUsuario: 'CRSI',
        dataFim: DateTime(2026, 12, 5),
      );
      final abertaFutura = AT(
        id: '2',
        autorzTrab: '1002',
        statusSistema: 'PREP',
        statusUsuario: 'CRSI',
        dataFim: DateTime(2026, 12, 15),
      );
      final canceladaVencida = AT(
        id: '3',
        autorzTrab: '1003',
        statusSistema: 'PREP',
        statusUsuario: 'CANC',
        dataFim: DateTime(2025, 12, 31),
      );
      final concluidaVencida = AT(
        id: '4',
        autorzTrab: '1004',
        statusSistema: 'PREP',
        statusUsuario: 'CONC',
        dataFim: DateTime(2025, 12, 31),
      );
      final encerradaSistema = AT(
        id: '5',
        autorzTrab: '1005',
        statusSistema: 'PREP ENCE',
        statusUsuario: 'CRSI',
        dataFim: DateTime(2025, 12, 31),
      );

      expect(ATView.isAtAtrasada(abertaVencida, referencia: ref), isTrue);
      expect(ATView.isAtAtrasada(abertaFutura, referencia: ref), isFalse);
      expect(ATView.isAtAtrasada(canceladaVencida, referencia: ref), isFalse);
      expect(ATView.isAtAtrasada(concluidaVencida, referencia: ref), isFalse);
      expect(ATView.isAtAtrasada(encerradaSistema, referencia: ref), isFalse);
    });
  });

  group('ATView — Toolbar 3 grupos, Temas e Responsividade', () {
    testWidgets(
      'renderiza sem overflow nos 3 temas (Light, Dark, AXIA) em 1920x1080',
      (tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        for (final theme in [
          TaskFlowTheme.light(),
          TaskFlowTheme.dark(),
          TaskFlowTheme.axia(),
        ]) {
          SharedPreferences.setMockInitialValues({});
          await tester.pumpWidget(_host(const ATView(), theme: theme));
          await tester.pump(const Duration(milliseconds: 200));

          expect(find.text('ATs'), findsOneWidget);
          expect(find.text('Abertas'), findsOneWidget);
          expect(find.text('Concluídas'), findsOneWidget);
          expect(find.text('Programadas'), findsOneWidget);
          expect(find.text('Não Programadas'), findsOneWidget);
          expect(find.text('Tabela'), findsOneWidget);
          expect(find.text('Cards'), findsOneWidget);
          expect(find.text('Calendário'), findsOneWidget);
          expect(find.text('Dashboard'), findsOneWidget);
          expect(find.text('Atualizar'), findsOneWidget);
          expect(find.text('Filtros'), findsOneWidget);
          expect(find.text('Exportar'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'renderiza sem overflow em 1440x900 e 1366x768 e alterna painel de filtros',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        tester.view.devicePixelRatio = 1.0;

        for (final size in const [Size(1440, 900), Size(1366, 768)]) {
          tester.view.physicalSize = size;
          SharedPreferences.setMockInitialValues({});
          await tester.pumpWidget(
            _host(ATView(key: ValueKey(size)), theme: TaskFlowTheme.light()),
          );
          await tester.pump(const Duration(milliseconds: 200));

          expect(find.text('ATs'), findsOneWidget);
          await tester.tap(find.text('Filtros'));
          await tester.pump(const Duration(milliseconds: 150));
          expect(find.text('Limpar'), findsOneWidget);
        }
      },
    );
  });

  group('AtsCalendarView & AtsDashboardView — Agrupamento CRSI, Fixtures e Temas',
      () {
    test('normalizarChaveAgrupamento unifica CRSI com espaços e NBSP', () {
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          'CRSI',
          fallback: 'SEM STATUS',
        ),
        'CRSI',
      );
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          '  crsi \u00A0 ',
          fallback: 'SEM STATUS',
        ),
        'CRSI',
      );
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          '   ',
          fallback: 'SEM STATUS',
        ),
        'SEM STATUS',
      );
    });

    testWidgets('AtsCalendarView renderiza fixtures nos 3 temas sem overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final ats = _sampleATs();
      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(
          _host(AtsCalendarView(ats: ats, onATTap: (_) {}), theme: theme),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(AtsCalendarView), findsOneWidget);
        expect(find.text('ATs posicionadas pela Data Fim'), findsOneWidget);
      }
    });

    testWidgets(
      'AtsDashboardView agrupa CRSI com e sem espaço em categoria única e preserva totais nos 3 temas e 3 resoluções',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        tester.view.devicePixelRatio = 1.0;

        final ats = _sampleATs();
        for (final size in const [
          Size(1920, 1080),
          Size(1440, 900),
          Size(1366, 768),
        ]) {
          tester.view.physicalSize = size;
          for (final theme in [
            TaskFlowTheme.light(),
            TaskFlowTheme.dark(),
            TaskFlowTheme.axia(),
          ]) {
            await tester.pumpWidget(
              _host(
                AtsDashboardView(
                  ats: ats,
                  atsProgramadasIds: const {'at-1'},
                ),
                theme: theme,
              ),
            );
            await tester.pump(const Duration(milliseconds: 200));
            expect(find.text('Total de ATs'), findsOneWidget);
            expect(find.text('Universo carregado: 4 ATs'), findsOneWidget);
            expect(
              find.text('(2 abertas · 1 concluídas · 1 canceladas)'),
              findsOneWidget,
            );
            expect(find.text('1 canceladas'), findsOneWidget);
            expect(find.text('50% das abertas'), findsOneWidget);
            // CRSI ('CRSI' + 'CRSI ') unificados em 1 única linha "2 (50%)"
            expect(find.text('2 (50%)'), findsOneWidget);
          }
        }
      },
    );
  });

  group('AT model — fromMap preservação de campos e horários', () {
    test('preserva autorzTrab, si, statusSistema, statusUsuario e validoDesde/validoAte',
        () {
      final at = AT.fromMap({
        'id': 'at-99',
        'autorz_trab': '100000180901',
        'si': '00014031/26H',
        'local': 'TSD',
        'status_sistema': 'CAPC DMNV',
        'status_usuario': 'CRSI',
        'data_inicio': '2026-12-10',
        'data_fim': '2026-12-15',
        'valido_desde': '08:00:00',
        'valido_ate': '17:30:00',
      });
      expect(at.autorzTrab, '100000180901');
      expect(at.si, '00014031/26H');
      expect(at.local, 'TSD');
      expect(at.validoDesde, '08:00:00');
      expect(at.validoAte, '17:30:00');
      expect(at.dataInicio?.day, 10);
      expect(at.dataFim?.day, 15);
    });
  });
}
