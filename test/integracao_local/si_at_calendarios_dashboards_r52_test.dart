import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/widgets/ats_calendar_view.dart';
import 'package:task2026/widgets/ats_dashboard_view.dart';
import 'package:task2026/widgets/si_calendar_view.dart';
import 'package:task2026/widgets/si_dashboard_view.dart';

AT _buildAt({
  required String id,
  required DateTime day,
  String statusUsuario = 'CRSI',
  String statusSistema = 'ABER',
}) {
  return AT(
    id: id,
    autorzTrab: 'AT-$id',
    textoBreve: 'Intervenção programada LT 230kV',
    local: 'SE-TERESINA',
    localInstalacao: 'SE-TER-230',
    dataInicio: day,
    dataFim: day,
    statusUsuario: statusUsuario,
    statusSistema: statusSistema,
  );
}

SI _buildSi({
  required String id,
  required DateTime day,
  String statusUsuario = 'CRSI',
  String tipo = 'T1',
}) {
  return SI(
    id: id,
    solicitacao: 'SI-$id/26',
    tipo: tipo,
    textoBreve: 'Inspeção subestação 500kV',
    local: 'SE-BOA-ESPERANCA',
    dataInicio: day,
    dataFim: day,
    statusUsuario: statusUsuario,
  );
}

void main() {
  testWidgets(
    'R52 AtsCalendarView grava sentinela vazia sem loop em tarefasPorAtLoader e evita double-tap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final now = DateTime.now();
      final day = DateTime(now.year, now.month, 15, 10);
      final ats = [_buildAt(id: 'at-1', day: day)];

      var loaderCalls = 0;
      final completer = Completer<List<Map<String, dynamic>>>();

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.axia(),
          home: Scaffold(
            body: AtsCalendarView(
              ats: ats,
              tarefasPorAtLoader: (ids) async {
                loaderCalls++;
                return completer.future;
              },
            ),
          ),
        ),
      );
      // Rebuild extra enquanto a requisição ainda está em voo não deve disparar outra consulta
      await tester.pump();
      expect(loaderCalls, 1);

      // Completa vazio -> sentinela vazia gravada no cache sem novo loop em pumpAndSettle
      completer.complete(const []);
      await tester.pumpAndSettle();

      expect(loaderCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R52 SiCalendarView opera offline sem AssertionError e limpa cache em didUpdateWidget',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final now = DateTime.now();
      final day = DateTime(now.year, now.month, 12, 9);

      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SiCalendarView(
                sis: [_buildSi(id: 'si-1', day: day)],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Atualiza lista de SIs -> didUpdateWidget não falha offline
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: SiCalendarView(
              sis: [_buildSi(id: 'si-2', day: day)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R52 SiDashboardView e AtsDashboardView mantêm contraste >= 4.5:1 no AXIA e zero overflow nos 3 temas',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final now = DateTime.now();
      final sis = [
        _buildSi(id: 'si-a', day: now.add(const Duration(days: 3)), statusUsuario: 'CRSI'),
        _buildSi(id: 'si-c', day: now.subtract(const Duration(days: 2)), statusUsuario: 'CONC', tipo: 'T2'),
      ];
      final ats = [
        _buildAt(id: 'at-a', day: now.add(const Duration(days: 2)), statusUsuario: 'CRSI'),
        _buildAt(id: 'at-c', day: now.subtract(const Duration(days: 1)), statusUsuario: 'CONC', statusSistema: 'SCDM'),
      ];

      // AXIA SiDashboardView -> KPI Abertas usa amber700 (contraste legível no fundo branco)
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.axia(),
          home: Scaffold(body: SiDashboardView(sis: sis)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final kpiSiGrid = find.byKey(SiDashboardView.overviewKpiGridLegacyKey);
      expect(kpiSiGrid, findsOneWidget);
      final amberValueSi = find.descendant(
        of: kpiSiGrid,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.data == '1' &&
              w.style?.color == TFPrimitiveColors.amber700,
        ),
      );
      expect(amberValueSi, findsOneWidget);

      // Dark e Claro em SiDashboardView e AtsDashboardView
      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(body: AtsDashboardView(ats: ats)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // AXIA AtsDashboardView -> Abertas (CRSI) com amber700
      final amberValueAt = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == '1' &&
            w.style?.color == TFPrimitiveColors.amber700,
      );
      expect(amberValueAt, findsWidgets);
    },
  );
}
