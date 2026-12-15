import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/ordem_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_view.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

Task _tarefaDummy() => Task(
  id: 'task-r33-453',
  status: 'PROG',
  regional: 'REG',
  divisao: 'NEPTRFMT',
  segmento: 'LINHAS',
  locais: const ['SJIBEA W1'],
  tipo: 'PATRULHAMENTO',
  tarefa: 'Inspeção de Patrulhamento LT SJI BEA 05C6',
  equipes: const [],
  executores: const ['APOLINARIO', 'FRANKLIN'],
  coordenador: 'TALLES',
  dataInicio: DateTime(2026, 12, 10, 8, 30),
  dataFim: DateTime(2026, 12, 12, 17, 45),
  ganttSegments: [
    GanttSegment(
      dataInicio: DateTime(2026, 12, 10, 8, 30),
      dataFim: DateTime(2026, 12, 11, 17, 0),
      label: 'Execução',
      tipo: 'EXECUCAO',
    ),
  ],
);

List<Ordem> _gerarOrdens(int total) {
  return List.generate(total, (i) {
    final numOrd = (43002399000 + i).toString();
    return Ordem(
      id: 'ord-$i',
      ordem: numOrd,
      tipo: 'INSP',
      textoBreve: 'PSW1-PROG-PREV-$i',
      local: 'SJIBEA W1',
      sala: '001/${(i % 9) + 1}',
      localInstalacao: 'H-L-SSJIBEA-RB5C06',
      statusSistema: i.isEven ? 'LIB' : 'ENCE',
      tolerancia: DateTime(2027, 3, 12),
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r33-fixture-key',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  group('R33 — Leitura em lotes de Ordens e Notas SAP vinculadas (453+)', () {
    test(
      'OrdemService.carregarOrdensPorIdsEmLotes fatia 453 IDs em 5 lotes <= 100 e deduplica',
      () async {
        final idsComDuplicados = <String>[
          for (var i = 0; i < 453; i++) 'ord-$i',
          'ord-0',
          '   ',
          '',
          'ord-452',
        ];
        final tamanhosLotes = <int>[];

        final ordens = await OrdemService.carregarOrdensPorIdsEmLotes(
          ordemIds: idsComDuplicados,
          buscarNaView: (chunk) async {
            tamanhosLotes.add(chunk.length);
            return chunk
                .map(
                  (id) => <String, dynamic>{
                    'id': id,
                    'ordem': '4300${id.replaceFirst('ord-', '').padLeft(7, '0')}',
                    'texto_breve': 'Ordem $id',
                    'status_sistema': 'LIB',
                  },
                )
                .toList();
          },
          buscarNaTabelaBase: (_) async {
            fail('Tabela base não deveria ser chamada quando a view responde.');
          },
        );

        expect(tamanhosLotes, equals([100, 100, 100, 100, 53]));
        expect(tamanhosLotes.every((len) => len <= 100), isTrue);
        expect(ordens.length, 453);
        expect(ordens.first.id, 'ord-0');
        expect(ordens.last.id, 'ord-452');
      },
    );

    test(
      'OrdemService.carregarOrdensPorIdsEmLotes usa fallback ordens após 1a falha da view',
      () async {
        final ids = List.generate(250, (i) => 'ord-fb-$i');
        var tentativasView = 0;
        final lotesTabelaBase = <int>[];

        final ordens = await OrdemService.carregarOrdensPorIdsEmLotes(
          ordemIds: ids,
          buscarNaView: (chunk) async {
            tentativasView++;
            throw StateError('View ordens_com_local indisponível');
          },
          buscarNaTabelaBase: (chunk) async {
            lotesTabelaBase.add(chunk.length);
            return chunk
                .map(
                  (id) => <String, dynamic>{
                    'id': id,
                    'ordem': '4400${id.replaceFirst('ord-fb-', '').padLeft(7, '0')}',
                    'status_sistema': 'ABER',
                  },
                )
                .toList();
          },
        );

        expect(tentativasView, 1);
        expect(lotesTabelaBase, equals([100, 100, 50]));
        expect(ordens.length, 250);
      },
    );

    test(
      'OrdemService.carregarOrdensPorIdsEmLotes propaga erro quando view e tabela falham',
      () async {
        await expectLater(
          OrdemService.carregarOrdensPorIdsEmLotes(
            ordemIds: const ['ord-1', 'ord-2'],
            buscarNaView: (_) async => throw StateError('Erro view'),
            buscarNaTabelaBase: (_) async => throw StateError('Erro base'),
          ),
          throwsA(isA<StateError>()),
        );
      },
    );

    test(
      'NotaSAPService.carregarNotasPorIdsEmLotes fatia 453 IDs em 5 lotes <= 100 e deduplica',
      () async {
        final idsComDuplicados = <String>[
          for (var i = 0; i < 453; i++) 'nota-$i',
          'nota-10',
          '',
          '  ',
        ];
        final tamanhosLotes = <int>[];

        final notas = await NotaSAPService.carregarNotasPorIdsEmLotes(
          notaIds: idsComDuplicados,
          buscarNaTabelaBase: (chunk) async {
            tamanhosLotes.add(chunk.length);
            return chunk
                .map(
                  (id) => <String, dynamic>{
                    'id': id,
                    'nota': '1000${id.replaceFirst('nota-', '').padLeft(5, '0')}',
                    'descricao': 'Nota $id',
                    'status_sistema': 'MSPR',
                  },
                )
                .toList();
          },
        );

        expect(tamanhosLotes, equals([100, 100, 100, 100, 53]));
        expect(tamanhosLotes.every((len) => len <= 100), isTrue);
        expect(notas.length, 453);
        expect(notas.first.id, 'nota-0');
        expect(notas.last.id, 'nota-452');
      },
    );

    testWidgets(
      'ActivityGanttOrdensDialog exibe 453 ordens sem overflow em Claro, Escuro e AXIA',
      (tester) async {
        final ordens = _gerarOrdens(453);
        final task = _tarefaDummy();
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final cenarios = <(String, AppTheme, ThemeData)>[
          ('Claro', AppTheme.light, TaskFlowTheme.light()),
          ('Escuro', AppTheme.dark, TaskFlowTheme.dark()),
          ('AXIA', AppTheme.axia, TaskFlowTheme.axia()),
        ];

        for (final cenario in cenarios) {
          await ThemeService.saveTheme(cenario.$2);
          final errosInesperados = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (cenario.$2 != AppTheme.light &&
                msg.contains('ListTile background color or ink splashes')) {
              return;
            }
            errosInesperados.add(msg);
          };
          try {
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: cenario.$3.copyWith(
                  textTheme: cenario.$3.textTheme.apply(fontFamily: 'Roboto'),
                ),
                home: Scaffold(
                  body: Center(
                    child: ActivityGanttOrdensDialog(
                      ordens: ordens,
                      task: task,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(
            errosInesperados,
            isEmpty,
            reason:
                'Sem overflow/exceção no tema ${cenario.$1}: ${errosInesperados.join('\n')}',
          );
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Ordens Vinculadas'), findsOneWidget);
          expect(find.textContaining('453'), findsWidgets);
          expect(find.textContaining('43002399000'), findsOneWidget);
        }
      },
    );
  });

  group('R33 — Prazo atrasado em preto em Ordens e Notas SAP', () {
    testWidgets(
      'OrdemView aplica cor preta ao badge atrasado no Claro/AXIA e cinza claro no Escuro',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final agora = DateTime.now();
        final ordens = [
          Ordem(
            id: 'ord-atrasada-5d',
            ordem: '41009901',
            tipo: 'PREV',
            textoBreve: 'Ordem atrasada',
            local: 'SE ALFA',
            statusSistema: 'LIB',
            tolerancia: agora.subtract(const Duration(days: 5)),
          ),
          Ordem(
            id: 'ord-critica-10d',
            ordem: '41009902',
            tipo: 'PREV',
            textoBreve: 'Ordem vence em 10d',
            local: 'SE ALFA',
            statusSistema: 'LIB',
            tolerancia: agora.add(const Duration(days: 10)),
          ),
        ];

        for (final entry in <(AppTheme, ThemeData, Color)>[
          (AppTheme.light, TaskFlowTheme.light(), Colors.black),
          (AppTheme.axia, TaskFlowTheme.axia(), Colors.black),
          (AppTheme.dark, TaskFlowTheme.dark(), Colors.grey.shade200),
        ]) {
          await ThemeService.saveTheme(entry.$1);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: entry.$2.copyWith(
                textTheme: entry.$2.textTheme.apply(fontFamily: 'Roboto'),
              ),
              home: Scaffold(
                body: OrdemView(
                  modoVisualizacao: 'tabela',
                  ordensIniciais: ordens,
                  ordensProgramadasIniciais: const {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final atrasoBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.textContaining('5d atraso'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(atrasoBadge.customColor, equals(entry.$3));

          final dezDiasBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.textContaining('(10 dias)'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(dezDiasBadge.severity, TFStatusSeverity.danger);
          expect(dezDiasBadge.customColor, isNull);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'NotasSAPView aplica cor preta ao badge atrasado no Claro/AXIA e cinza claro no Escuro',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final notas = [
          NotaSAP(
            id: 'nota-atrasada-5d',
            nota: '20009901',
            tipo: 'NM',
            descricao: 'Nota atrasada',
            local: 'SE ALFA',
            statusSistema: 'MSPR',
            dataVencimento: DateTime(2026, 12, 5),
            diasRestantes: -5,
          ),
          NotaSAP(
            id: 'nota-critica-10d',
            nota: '20009902',
            tipo: 'NM',
            descricao: 'Nota vence em 10d',
            local: 'SE ALFA',
            statusSistema: 'MSPR',
            dataVencimento: DateTime(2026, 12, 20),
            diasRestantes: 10,
          ),
        ];

        for (final entry in <(AppTheme, ThemeData, Color)>[
          (AppTheme.light, TaskFlowTheme.light(), Colors.black),
          (AppTheme.axia, TaskFlowTheme.axia(), Colors.black),
          (AppTheme.dark, TaskFlowTheme.dark(), Colors.grey.shade200),
        ]) {
          await ThemeService.saveTheme(entry.$1);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: entry.$2.copyWith(
                textTheme: entry.$2.textTheme.apply(fontFamily: 'Roboto'),
              ),
              home: Scaffold(
                body: NotasSAPView(
                  modoVisualizacao: 'tabela',
                  notasIniciais: notas,
                  notasProgramadasIniciais: const {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final atrasoBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.textContaining('5d atraso'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(atrasoBadge.customColor, equals(entry.$3));

          final dezDiasBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.textContaining('(10 d)'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(dezDiasBadge.severity, TFStatusSeverity.danger);
          expect(dezDiasBadge.customColor, isNull);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'R37 — OrdemView e NotasSAPView exibem badge (Encerrada) em verde (success) nos três temas',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final ordensEnc = [
          Ordem(
            id: 'ord-enc-1',
            ordem: '41009999',
            tipo: 'PREV',
            textoBreve: 'Ordem encerrada R37',
            local: 'SE ALFA',
            statusSistema: 'ENCE',
            tolerancia: DateTime(2023, 7, 8),
          ),
        ];
        final notasEnc = [
          NotaSAP(
            id: 'nota-enc-1',
            nota: '20009999',
            tipo: 'NM',
            descricao: 'Nota encerrada R37',
            local: 'SE ALFA',
            statusSistema: 'MSEN',
            dataVencimento: DateTime(2023, 7, 8),
            diasRestantes: -1200,
          ),
        ];

        for (final entry in <(AppTheme, ThemeData)>[
          (AppTheme.light, TaskFlowTheme.light()),
          (AppTheme.axia, TaskFlowTheme.axia()),
          (AppTheme.dark, TaskFlowTheme.dark()),
        ]) {
          await ThemeService.saveTheme(entry.$1);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: entry.$2.copyWith(
                textTheme: entry.$2.textTheme.apply(fontFamily: 'Roboto'),
              ),
              home: Scaffold(
                body: OrdemView(
                  modoVisualizacao: 'tabela',
                  ordensIniciais: ordensEnc,
                  ordensProgramadasIniciais: const {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Concluídas').first);
          await tester.pumpAndSettle();

          final ordBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.text('08/07/2023 (Encerrada)'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(ordBadge.severity, TFStatusSeverity.success);
          expect(ordBadge.customColor, isNull);

          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: entry.$2.copyWith(
                textTheme: entry.$2.textTheme.apply(fontFamily: 'Roboto'),
              ),
              home: Scaffold(
                body: NotasSAPView(
                  modoVisualizacao: 'tabela',
                  notasIniciais: notasEnc,
                  notasProgramadasIniciais: const {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Concluídas').first);
          await tester.pumpAndSettle();

          final notaBadge = tester.widget<TFStatusBadge>(
            find.ancestor(
              of: find.text('08/07/2023 (Encerrada)'),
              matching: find.byType(TFStatusBadge),
            ),
          );
          expect(notaBadge.severity, TFStatusSeverity.success);
          expect(notaBadge.customColor, isNull);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('R33 — Duplicar no TaskViewDialog', () {
    test('prepararTarefaDuplicada normaliza datas da tarefa e segmentos gerando novo ID', () {
      final original = _tarefaDummy();
      final duplicada = TaskViewDialog.prepararTarefaDuplicada(original);

      expect(duplicada.id, isNot(original.id));
      expect(duplicada.tarefa, original.tarefa);
      expect(duplicada.dataInicio, DateTime(2026, 12, 10));
      expect(duplicada.dataFim, DateTime(2026, 12, 12));
      expect(duplicada.ganttSegments.single.dataInicio, DateTime(2026, 12, 10));
      expect(duplicada.ganttSegments.single.dataFim, DateTime(2026, 12, 11));
    });

    testWidgets(
      'oculta Duplicar e Editar Tarefa sem permissão, e aciona onDuplicate quando fornecido',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await ThemeService.saveTheme(AppTheme.light);
        final task = _tarefaDummy();
        final apoioCtrl = TaskApoioUiController();

        // Sem permissão: nenhum botão de mutação aparece
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskViewDialog(
                task: task,
                apoioController: apoioCtrl,
                notasLoader: (_) async => const [],
                ordensLoader: (_) async => const [],
                atsLoader: (_) async => const [],
                sisLoader: (_) async => const [],
                chatGrupoLoader: (_) async => null,
                editPermissionChecker: (_) async => false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Duplicar'), findsNothing);
        expect(find.text('Editar Tarefa'), findsNothing);

        // Com permissão + onDuplicate: aciona callback e fecha
        Task? duplicadaPorCallback;
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: ctx,
                      builder: (_) => TaskViewDialog(
                        task: task,
                        apoioController: apoioCtrl,
                        notasLoader: (_) async => const [],
                        ordensLoader: (_) async => const [],
                        atsLoader: (_) async => const [],
                        sisLoader: (_) async => const [],
                        chatGrupoLoader: (_) async => null,
                        editPermissionChecker: (_) async => true,
                        onDuplicate: (t) => duplicadaPorCallback = t,
                      ),
                    );
                  },
                  child: const Text('Abrir modal'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Abrir modal'));
        await tester.pumpAndSettle();

        expect(find.text('Duplicar'), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsOneWidget);

        await tester.tap(find.text('Duplicar'));
        await tester.pumpAndSettle();
        expect(duplicadaPorCallback?.id, task.id);
        expect(find.byType(TaskViewDialog), findsNothing);
      },
    );

    testWidgets(
      'duplica via taskDuplicator + onUpdated quando onDuplicate é null e trata falha sem expor \$e',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await ThemeService.saveTheme(AppTheme.light);
        final task = _tarefaDummy();
        final apoioCtrl = TaskApoioUiController();
        Task? criada;
        Task? notificada;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: ctx,
                      builder: (_) => TaskViewDialog(
                        task: task,
                        apoioController: apoioCtrl,
                        notasLoader: (_) async => const [],
                        ordensLoader: (_) async => const [],
                        atsLoader: (_) async => const [],
                        sisLoader: (_) async => const [],
                        chatGrupoLoader: (_) async => null,
                        editPermissionChecker: (_) async => true,
                        taskFetcher: (_) async => task,
                        taskDuplicator: (t) async {
                          criada = t;
                          return t;
                        },
                        onUpdated: (t) => notificada = t,
                      ),
                    );
                  },
                  child: const Text('Abrir Ordens->Tarefa'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Ordens->Tarefa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicar'));
        await tester.pumpAndSettle();

        expect(criada, isNotNull);
        expect(criada!.id, isNot(task.id));
        expect(notificada?.id, criada!.id);
        expect(find.byType(TaskViewDialog), findsNothing);
        expect(find.text('Tarefa duplicada com sucesso!'), findsOneWidget);

        // Aguarda encerramento do SnackBar anterior antes do cenário de falha
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Falha em taskDuplicator não fecha com sucesso e não expõe exceção bruta
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskViewDialog(
                task: task,
                apoioController: apoioCtrl,
                notasLoader: (_) async => const [],
                ordensLoader: (_) async => const [],
                atsLoader: (_) async => const [],
                sisLoader: (_) async => const [],
                chatGrupoLoader: (_) async => null,
                editPermissionChecker: (_) async => true,
                taskFetcher: (_) async => task,
                taskDuplicator: (_) async => throw StateError('secret_pg_err'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicar'));
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível duplicar a tarefa. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('secret_pg_err'), findsNothing);
      },
    );
  });
}
