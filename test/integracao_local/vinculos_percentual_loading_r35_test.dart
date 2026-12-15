import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/notas_sap_vinculadas_dialog.dart';
import 'package:task2026/widgets/task_cards_view.dart';
import 'package:task2026/widgets/task_table.dart';

Task _buildTaskR35() => Task(
  id: 'task-r35-453',
  status: 'PROG',
  regional: 'REGIONAL NORDESTE',
  divisao: 'NEPTRFMT',
  segmento: 'LINHAS',
  locais: const ['SJIBEA W1'],
  tipo: 'PATRULHAMENTO',
  tarefa: 'Inspeção de Patrulhamento LT SJI BEA 05C6',
  equipes: const [],
  executores: const ['APOLINARIO', 'FRANKLIN'],
  coordenador: 'TALLES',
  dataInicio: DateTime(2026, 12, 10, 8, 0),
  dataFim: DateTime(2026, 12, 12, 17, 0),
);

List<Ordem> _gerarOrdensMistas({
  required int abertas,
  required int concluidas,
}) {
  final list = <Ordem>[];
  for (var i = 0; i < abertas; i++) {
    list.add(
      Ordem(
        id: 'ord-a-$i',
        ordem: '${43002399000 + i}',
        tipo: 'INSP',
        textoBreve: 'PSW1-PROG-PREV-$i',
        local: 'SJIBEA W1',
        sala: '001/1',
        localInstalacao: 'H-L-SSJIBEA-RB5C06',
        statusSistema: 'LIB',
        tolerancia: DateTime(2027, 3, 12),
      ),
    );
  }
  for (var i = 0; i < concluidas; i++) {
    list.add(
      Ordem(
        id: 'ord-c-$i',
        ordem: '${43002499000 + i}',
        tipo: 'INSP',
        textoBreve: 'PSW1-CONC-$i',
        local: 'SJIBEA W1',
        sala: '002/1',
        localInstalacao: 'H-L-SSJIBEA-RB5C06',
        statusSistema: 'ENCE',
        tolerancia: DateTime(2027, 3, 12),
      ),
    );
  }
  return list;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r35-fixture-key',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  group('R35 — Percentual em badges e feedback imediato de carregamento', () {
    test('VinculadasStatusBadges.formatPercentual cobre casos extremos e decimais', () {
      expect(VinculadasStatusBadges.formatPercentual(0, 0), '0%');
      expect(VinculadasStatusBadges.formatPercentual(0, 453), '0%');
      expect(VinculadasStatusBadges.formatPercentual(453, 453), '100%');
      expect(VinculadasStatusBadges.formatPercentual(3, 4), '75%');
      expect(VinculadasStatusBadges.formatPercentual(1, 4), '25%');
      expect(VinculadasStatusBadges.formatPercentual(1, 3), '33,3%');
      expect(VinculadasStatusBadges.formatPercentual(1, 453), '0,2%');
      expect(VinculadasStatusBadges.formatPercentual(452, 453), '99,8%');
      expect(VinculadasStatusBadges.formatPercentual(1, 2000), '0,1%');
      expect(VinculadasStatusBadges.formatPercentual(1, 2500), '<0,1%');
      expect(VinculadasStatusBadges.formatPercentual(1999, 2000), '99,9%');
      expect(VinculadasStatusBadges.formatPercentual(2499, 2500), '99,9%');
    });

    testWidgets(
      'ActivityGanttOrdensDialog e TaskFeedSapLinksDialog exibem total e percentuais nos temas Claro, Escuro e AXIA sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final task = _buildTaskR35();
        final ordens = _gerarOrdensMistas(abertas: 2, concluidas: 1);

        final temas = <String, ThemeData>{
          'Claro': TaskFlowTheme.light(),
          'Escuro': TaskFlowTheme.dark(),
          'AXIA': TaskFlowTheme.axia(),
        };

        for (final entry in temas.entries) {
          final errosInesperados = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (entry.key != 'Claro' &&
                msg.contains('ListTile background color or ink splashes')) {
              return;
            }
            errosInesperados.add(msg);
          };
          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: entry.value,
                home: Scaffold(
                  body: ActivityGanttOrdensDialog(
                    ordens: ordens,
                    task: task,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text('3'), findsOneWidget);
            expect(find.text('Em aberto: 2 (66,7%)'), findsOneWidget);
            expect(find.text('Concluídas: 1 (33,3%)'), findsOneWidget);

            await tester.pumpWidget(
              MaterialApp(
                theme: entry.value,
                home: Scaffold(
                  body: TaskFeedSapLinksDialog.ordens(
                    ordens: ordens,
                    task: task,
                    onCopy: (_, __) async {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text('3'), findsOneWidget);
            expect(find.text('Em aberto: 2 (66,7%)'), findsOneWidget);
            expect(find.text('Concluídas: 1 (33,3%)'), findsOneWidget);
          } finally {
            FlutterError.onError = originalOnError;
          }
          expect(
            errosInesperados,
            isEmpty,
            reason: 'Tema ${entry.key}: ${errosInesperados.join('\n')}',
          );
          expect(tester.takeException(), isNull, reason: 'Tema ${entry.key}');
        }
      },
    );

    testWidgets(
      'TaskTable exibe modal imediato de carregamento ao clicar nas 453 ordens e abre modal final com percentuais ao concluir',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vController = ScrollController();
        final hController = ScrollController();
        addTearDown(vController.dispose);
        addTearDown(hController.dispose);

        final completer = Completer<List<Ordem>>();
        final task = _buildTaskR35();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskTable(
                tasks: [task],
                scrollController: vController,
                horizontalController: hController,
                ordensCountLoader: (_) async => {'task-r35-453': 453},
                ordensByTaskLoader: (_) => completer.future,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final badge = find.text('453').first;
        await tester.ensureVisible(badge);
        await tester.tap(badge);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const ValueKey('sap-vinculos-loading-dialog')),
          findsOneWidget,
        );
        expect(find.text('Carregando 453 ordens vinculadas...'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        final errosInesperados = <String>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('ListTile background color or ink splashes')) {
            return;
          }
          errosInesperados.add(msg);
        };
        try {
          completer.complete(_gerarOrdensMistas(abertas: 452, concluidas: 1));
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = originalOnError;
        }
        expect(errosInesperados, isEmpty);

        expect(
          find.byKey(const ValueKey('sap-vinculos-loading-dialog')),
          findsNothing,
        );
        expect(find.text('Ordens Vinculadas'), findsOneWidget);
        expect(find.text('453'), findsWidgets);
        expect(find.text('Em aberto: 452 (99,8%)'), findsOneWidget);
        expect(find.text('Concluídas: 1 (0,2%)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TaskTable fecha carregamento imediato e exibe erro amigável quando loader de ordens falha',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vController = ScrollController();
        final hController = ScrollController();
        addTearDown(vController.dispose);
        addTearDown(hController.dispose);

        final completer = Completer<List<Ordem>>();
        final task = _buildTaskR35();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.dark(),
            home: Scaffold(
              body: TaskTable(
                tasks: [task],
                scrollController: vController,
                horizontalController: hController,
                ordensCountLoader: (_) async => {'task-r35-453': 12},
                ordensByTaskLoader: (_) => completer.future,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final badge = find.text('12').first;
        await tester.ensureVisible(badge);
        await tester.tap(badge);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.byKey(const ValueKey('sap-vinculos-loading-dialog')),
          findsOneWidget,
        );
        expect(find.text('Carregando 12 ordens vinculadas...'), findsOneWidget);

        completer.completeError(Exception('secret_db_connection_lost'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('sap-vinculos-loading-dialog')),
          findsNothing,
        );
        expect(find.text('Erro ao carregar ordens'), findsOneWidget);
        expect(
          find.text(
            'Não foi possível carregar as ordens vinculadas. Tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('secret_db_connection_lost'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
