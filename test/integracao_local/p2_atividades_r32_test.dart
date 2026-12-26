import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/conflict_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/anexos_section.dart';
import 'package:task2026/widgets/conflict_acceptance_dialog.dart';
import 'package:task2026/widgets/planner_view.dart';
import 'package:task2026/widgets/task/task_sap_notes_section.dart';

import 'captura_r3.dart';

class _RaceAnexoServiceR32 extends Fake implements AnexoService {
  final Map<String, Future<List<Anexo>> Function()> handlers = {};

  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) {
    final handler = handlers[taskId];
    if (handler != null) {
      return handler();
    }
    return Future.value(const []);
  }
}

class _RaceAnaliseServiceR32 extends Fake implements NotaSapAnaliseService {
  final Future<Map<String, NotaSapResumoAnalise>> Function(List<String> ids)
      onResumos;
  bool failDetalhes = false;

  _RaceAnaliseServiceR32({required this.onResumos});

  @override
  Future<Map<String, NotaSapResumoAnalise>> buscarResumoAnalises(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) =>
      onResumos(notaSapIds);

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaSapId) async {
    if (failDetalhes) {
      throw Exception('secret_nota_detail_stack_88');
    }
    return null;
  }

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaSapId) async =>
      const [];

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async => const [];

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaSapId) async =>
      const [];
}

class _FakePlannerTaskServiceR32 implements TaskService {
  Completer<Task?>? pendingUpdate;
  int updateCalls = 0;

  @override
  Future<Task?> updateTask(String id, Task updatedTask) async {
    updateCalls++;
    if (pendingUpdate != null) {
      return pendingUpdate!.future;
    }
    throw Exception('secret_planner_update_error_77');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.dark);
  });

  group('UI-ATIV-012 — AnexosSection corrida e erro amigável', () {
    testWidgets(
      'didUpdateWidget descarta resposta atrasada da tarefa anterior e erro não expõe exceção bruta',
      (tester) async {
        final completerTask1 = Completer<List<Anexo>>();
        var failTask2 = false;
        final service = _RaceAnexoServiceR32();
        service.handlers['t-1'] = () => completerTask1.future;
        service.handlers['t-2'] = () async {
          if (failTask2) {
            throw Exception('secret_anexo_db_failure_99');
          }
          return [
            Anexo(
              id: 'ax-2',
              taskId: 't-2',
              nomeArquivo: 'Relatorio_T2.pdf',
              tipoArquivo: 'documento',
              caminhoArquivo: 't-2/Relatorio_T2.pdf',
              tamanhoBytes: 1024,
            ),
          ];
        };

        Widget buildSection(String taskId) {
          return MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.dark),
            home: Scaffold(
              body: AnexosSection(
                taskId: taskId,
                isEditing: true,
                anexoService: service,
              ),
            ),
          );
        }

        // Monta com t-1 pendente e troca imediatamente para t-2
        await tester.pumpWidget(buildSection('t-1'));
        await tester.pump();
        await tester.pumpWidget(buildSection('t-2'));
        await tester.pumpAndSettle();

        expect(find.text('Relatorio_T2.pdf'), findsOneWidget);

        // Resposta atrasada de t-1 não pode sobrescrever os anexos de t-2
        completerTask1.complete([
          Anexo(
            id: 'ax-1',
            taskId: 't-1',
            nomeArquivo: 'Antigo_T1.pdf',
            tipoArquivo: 'documento',
            caminhoArquivo: 't-1/Antigo_T1.pdf',
            tamanhoBytes: 512,
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('Relatorio_T2.pdf'), findsOneWidget);
        expect(find.text('Antigo_T1.pdf'), findsNothing);

        // Troca para erro em t-2 via nova recarga em t-3 -> t-2 falhando
        failTask2 = true;
        await tester.pumpWidget(buildSection('t-3'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(buildSection('t-2'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Erro ao carregar anexos:'), findsOneWidget);
        expect(find.textContaining('secret_anexo_db_failure'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UI-ATIV-013 — TaskSapNotesSection corrida e detalhes', () {
    testWidgets(
      'didUpdateWidget descarta resposta atrasada e erro de detalhe técnico oculta exceção bruta',
      (tester) async {
        final completerLista1 = Completer<Map<String, NotaSapResumoAnalise>>();
        final service = _RaceAnaliseServiceR32(
          onResumos: (ids) {
            if (ids.contains('n-1')) {
              return completerLista1.future;
            }
            return Future.value({
              'n-2': NotaSapResumoAnalise(
                notaSapId: 'n-2',
                status: NotaAnaliseStatus.concluida,
              ),
            });
          },
        )..failDetalhes = true;

        final task = Task(
          id: 'task-notes-r32',
          tarefa: 'Manutenção SE Norte',
          status: 'PROG',
          regional: 'REG',
          divisao: 'DIV',
          locais: const ['SE Norte'],
          tipo: 'MAN',
          coordenador: 'Coord',
          dataInicio: DateTime(2026, 12, 10),
          dataFim: DateTime(2026, 12, 11),
        );

        final nota1 = NotaSAP(
          id: 'n-1',
          nota: '11111111',
          descricao: 'Nota Um',
        );
        final nota2 = NotaSAP(
          id: 'n-2',
          nota: '22222222',
          descricao: 'Nota Dois',
        );

        Widget buildNotes(List<NotaSAP> notas) {
          return MaterialApp(
            theme: ThemeService.getThemeData(AppTheme.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                child: TaskSapNotesSection(
                  task: task,
                  notasSAP: notas,
                  analiseService: service,
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildNotes([nota1]));
        await tester.pump();
        await tester.pumpWidget(buildNotes([nota2]));
        await tester.pumpAndSettle();

        expect(find.text('Nota SAP 22222222'), findsOneWidget);

        // Resposta atrasada da lista anterior chega com erro e deve ser ignorada
        completerLista1.completeError(Exception('late_resumos_error'));
        await tester.pumpAndSettle();
        expect(find.text('Não foi possível carregar os indicadores técnicos.'), findsNothing);

        // Expande nota-2 e valida erro amigável ao buscar detalhes
        await tester.tap(find.text('Nota SAP 22222222'));
        await tester.pumpAndSettle();

        expect(
          find.text('Erro ao carregar detalhes técnicos da nota. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('secret_nota_detail_stack'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UI-ATIV-014 — ConflictAcceptancesListDialog erro de revogação e Dark', () {
    testWidgets(
      'erro ao revogar exibe banner inline sem remover item, bloqueia duplo clique e usa contraste Dark para FROTA',
      (tester) async {
        await prepararCapturaR3(tester);
        await ThemeService.saveTheme(AppTheme.dark);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final completer = Completer<void>();
        var revokes = 0;

        final acceptances = [
          ConflictAcceptance(
            id: 'acc-frota-1',
            resourceType: 'FROTA',
            resourceId: 'f-1',
            resourceNome: 'Caminhão Munck 01',
            taskIdA: 't-a',
            taskIdB: 't-b',
            reason: 'Urgência operacional autorizada',
            acceptedBy: 'u-1',
            acceptedByName: 'Coordenador',
            acceptedAt: DateTime(2026, 12, 10),
          ),
        ];

        final darkTheme = ThemeService.getThemeData(AppTheme.dark);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: darkTheme.copyWith(
              textTheme: darkTheme.textTheme.apply(fontFamily: 'Roboto'),
            ),
            home: Scaffold(
              body: ConflictAcceptancesListDialog(
                acceptances: acceptances,
                allTasks: const [],
                onRevoke: (acc) {
                  revokes++;
                  return completer.future;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verifica que badge FROTA no tema Escuro não usa Colors.black87
        final frotaText = tester.widget<Text>(find.text('FROTA'));
        final badgeContainer = tester.widget<Container>(
          find.ancestor(
            of: find.byWidget(frotaText),
            matching: find.byType(Container),
          ).first,
        );
        final decoration = badgeContainer.decoration as BoxDecoration;
        expect(decoration.color, isNot(Colors.black87));

        // Clica Revogar duas vezes antes de completar -> apenas 1 chamada
        await tester.tap(find.text('Revogar'));
        await tester.pump();
        expect(revokes, 1);

        // Falha na revogação -> mostra banner e preserva o item
        completer.completeError(Exception('secret_revoke_db_error_55'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('conflict_revoke_error_banner')), findsOneWidget);
        expect(
          find.text('Não foi possível revogar o aceite. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.text('Caminhão Munck 01'), findsOneWidget);
        expect(find.textContaining('secret_revoke_db_error'), findsNothing);
        expect(tester.takeException(), isNull);

        await capturarR3(tester, 'conflitos-revogacao-erro-escuro', pasta: 'r32');
      },
    );
  });

  group('UI-ATIV-006 — PlannerView retry de status e erro amigável ao mover', () {
    testWidgets(
      'falha ao carregar status exibe Tentar novamente e recupera quadro; falha ao mover oculta exceção e evita corrida',
      (tester) async {
        await prepararCapturaR3(tester);
        await ThemeService.saveTheme(AppTheme.dark);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var falharStatus = true;
        final fakeTaskService = _FakePlannerTaskServiceR32();
        final task = Task(
          id: 't-plan-1',
          statusId: 'st-prog',
          status: 'PROG',
          statusNome: 'Programado',
          regional: 'REG',
          divisao: 'DIV',
          locais: const ['SE Alfa'],
          tipo: 'MAN',
          tarefa: 'Inspeção de Transformador T1',
          coordenador: 'Coord',
          dataInicio: DateTime(2026, 12, 12),
          dataFim: DateTime(2026, 12, 14),
        );

        final darkTheme = ThemeService.getThemeData(AppTheme.dark);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: darkTheme.copyWith(
              textTheme: darkTheme.textTheme.apply(fontFamily: 'Roboto'),
            ),
            home: Scaffold(
              body: PlannerView(
                tasks: [task],
                taskService: fakeTaskService,
                onTasksUpdated: () {},
                onTaskSelected: (_) {},
                onEdit: (_) {},
                onDelete: (_) {},
                onDuplicate: (_) {},
                onCreateSubtask: (_) {},
                loadStatuses: () async {
                  if (falharStatus) {
                    throw Exception('secret_status_rpc_error');
                  }
                  return [
                    Status(
                      id: 'st-prog',
                      codigo: 'PROG',
                      status: 'Programado',
                      cor: '#2563EB',
                    ),
                    Status(
                      id: 'st-anda',
                      codigo: 'ANDA',
                      status: 'Em Andamento',
                      cor: '#F59E0B',
                    ),
                  ];
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final retryBtn = find.byKey(const Key('planner_retry_status_btn'));
        expect(retryBtn, findsOneWidget);
        expect(find.text('Não foi possível carregar as colunas de status.'), findsOneWidget);
        await capturarR3(tester, 'planner-erro-status-escuro', pasta: 'r32');

        // Recupera colunas com Tentar novamente
        falharStatus = false;
        await tester.tap(retryBtn);
        await tester.pumpAndSettle();

        expect(retryBtn, findsNothing);
        expect(find.text('Programado'), findsOneWidget);
        expect(find.text('Inspeção de Transformador T1'), findsOneWidget);

        // Verifica que segunda movimentação concorrente é bloqueada enquanto updateTask está pendente
        final pending = Completer<Task?>();
        fakeTaskService.pendingUpdate = pending;

        final startCenter = tester.getCenter(find.byKey(const ValueKey('t-plan-1_PROG')));
        final targetCenter = tester.getCenter(find.byKey(const ValueKey('planner_column_ANDA')));

        Future<void> arrastarParaANDA() async {
          final g = await tester.startGesture(startCenter);
          await tester.pump();
          await g.moveTo(Offset(startCenter.dx + 40, startCenter.dy));
          await tester.pump();
          await g.moveTo(targetCenter);
          await tester.pump();
          await g.up();
        }

        await arrastarParaANDA();
        await tester.pump();
        expect(fakeTaskService.updateCalls, 1);

        // Novo drag enquanto ainda pendente deve ser ignorado
        await arrastarParaANDA();
        await tester.pump();
        expect(fakeTaskService.updateCalls, 1);

        pending.completeError(Exception('secret_planner_update_error_77'));
        await tester.pumpAndSettle();

        expect(find.text('Erro ao mover tarefa. Tente novamente.'), findsOneWidget);
        expect(find.textContaining('secret_planner_update_error'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
