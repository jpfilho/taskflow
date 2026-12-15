import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/in_memory_task_apoio_repository.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/domain/enums/task_apoio_enums.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_situacao.dart';
import 'package:task2026/features/apoios_operacionais/domain/models/task_apoio_solicitacao.dart';
import 'package:task2026/features/apoios_operacionais/domain/repositories/task_apoio_repository.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/apoios_gerencial_dashboard_view.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/gantt_integrado_apoios_widget.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/tipo_atividade.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/tipo_atividade_service.dart';
import 'package:task2026/utils/export_result.dart';
import 'package:task2026/widgets/dashboard.dart';
import 'package:task2026/widgets/notas_sap_dashboard_view.dart';
import 'package:task2026/widgets/ordem_dashboard_view.dart';

class _SpyStatusService implements StatusService {
  int getAllStatusCalls = 0;

  @override
  Future<List<Status>> getAllStatus() async {
    getAllStatusCalls++;
    return [
      Status(id: 'st-1', codigo: 'PROG', status: 'Programada', cor: '#2563EB'),
      Status(
        id: 'st-2',
        codigo: 'CONC',
        status: 'Concluída',
        cor: '#16A34A',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyTipoAtividadeService implements TipoAtividadeService {
  int getTiposAtivosCalls = 0;

  @override
  Future<List<TipoAtividade>> getTiposAtividadeAtivos() async {
    getTiposAtivosCalls++;
    return [
      TipoAtividade(
        id: 'tp-1',
        codigo: 'PATR',
        descricao: 'Patrulhamento de Linha',
      ),
      TipoAtividade(
        id: 'tp-2',
        codigo: 'POD',
        descricao: 'Poda Preventiva',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopTaskService implements TaskService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControlledApoioRepository extends InMemoryTaskApoioRepository {
  Future<List<TaskApoioSolicitacao>> Function(int attempt)? onBuscar;
  int buscarAttempts = 0;

  @override
  Future<List<TaskApoioSolicitacao>> buscarSolicitacoes({
    TaskApoioFiltro filtro = const TaskApoioFiltro(),
  }) async {
    buscarAttempts++;
    final handler = onBuscar;
    if (handler != null) {
      return handler(buscarAttempts);
    }
    return super.buscarSolicitacoes(filtro: filtro);
  }

  Future<List<TaskApoioSolicitacao>> superBuscar({
    TaskApoioFiltro filtro = const TaskApoioFiltro(),
  }) =>
      super.buscarSolicitacoes(filtro: filtro);
}

Task _buildTask({
  required String id,
  required String titulo,
  String status = 'PROG',
  String tipo = 'PATR',
}) {
  final agora = DateTime.now();
  return Task(
    id: id,
    status: status,
    regional: 'Teresina',
    divisao: 'NEPTRFMT',
    locais: const ['SJIBEA W1'],
    tipo: tipo,
    tarefa: titulo,
    coordenador: 'TALLES',
    executor: 'JOÃO',
    dataInicio: agora,
    dataFim: agora.add(const Duration(days: 2)),
  );
}

TaskApoioSolicitacao _buildSolicitacao({
  required String id,
  required String taskId,
  required String descricao,
}) {
  final inicio = DateTime(2026, 12, 10, 8);
  return TaskApoioSolicitacao(
    id: id,
    taskSolicitanteId: taskId,
    taskSolicitanteTituloSnapshot: 'Atividade $taskId',
    regionalSolicitanteId: 'reg-sol',
    divisaoSolicitanteId: 'div-sol',
    regionalDestinoId: 'reg-dest',
    divisaoDestinoId: 'div-dest',
    tipoApoioId: 'tipo-frota',
    criticidade: TaskApoioCriticidade.essencial,
    status: TaskApoioStatus.pendente,
    descricao: descricao,
    dataInicioSolicitada: inicio,
    dataFimSolicitada: inicio.add(const Duration(days: 1)),
    solicitanteUsuarioId: 'user-1',
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('R42 — Dashboards Operacionais P2 (UI-ATIV-007, UI-SAP-005, UI-SAP-011, UI-APOIO-002)', () {
    testWidgets(
      'UI-ATIV-007: Dashboard carrega status e tipos uma única vez sem FutureBuilder em build e sem reconsulta no diálogo',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final statusSpy = _SpyStatusService();
        final tipoSpy = _SpyTipoAtividadeService();
        final task1 = _buildTask(id: 't-1', titulo: 'Inspeção Inicial');
        final task2 = _buildTask(
          id: 't-2',
          titulo: 'Poda Programada',
          status: 'CONC',
          tipo: 'POD',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Dashboard(
                taskService: _NoopTaskService(),
                filteredTasks: [task1],
                activeTheme: AppTheme.light,
                statusService: statusSpy,
                tipoAtividadeService: tipoSpy,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(statusSpy.getAllStatusCalls, 1);
        expect(tipoSpy.getTiposAtivosCalls, 1);
        expect(find.text('Patrulhamento de Linha'), findsOneWidget);

        // Rebuild alterando filteredTasks não pode disparar novas consultas
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Dashboard(
                taskService: _NoopTaskService(),
                filteredTasks: [task1, task2],
                activeTheme: AppTheme.light,
                statusService: statusSpy,
                tipoAtividadeService: tipoSpy,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(statusSpy.getAllStatusCalls, 1);
        expect(tipoSpy.getTiposAtivosCalls, 1);
        expect(find.text('Poda Preventiva'), findsOneWidget);

        // Abrir o diálogo detalhado de um KPI também reutiliza _statusColors em cache
        await tester.tap(find.text('Total'));
        await tester.pumpAndSettle();
        expect(find.text('Inspeção Inicial'), findsOneWidget);
        expect(statusSpy.getAllStatusCalls, 1);
      },
    );

    testWidgets(
      'UI-SAP-005: NotasSAPDashboardView exclui notas concluídas (MSEN ou CONC) das vencidas e renderiza nos 3 temas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final notas = [
          NotaSAP(
            id: 'n-aberta-vencida',
            nota: '11510001',
            tipo: 'NM',
            descricao: 'Nota aberta vencida',
            local: 'SJIBEA W1',
            statusSistema: 'MSPN',
            statusUsuario: 'EMAN',
            diasRestantes: -4,
            dataVencimento: DateTime(DateTime.now().year, 1, 15),
          ),
          NotaSAP(
            id: 'n-msen',
            nota: '11510002',
            tipo: 'NM',
            descricao: 'Nota MSEN com prazo antigo',
            local: 'SJIBEA W1',
            statusSistema: 'MSEN',
            statusUsuario: 'CONC',
            diasRestantes: -12,
            dataVencimento: DateTime(DateTime.now().year, 2, 10),
          ),
          NotaSAP(
            id: 'n-conc',
            nota: '11510003',
            tipo: 'NM',
            descricao: 'Nota encerrada via ENCE',
            local: 'SJIBEA W1',
            statusSistema: 'ENCE',
            diasRestantes: -8,
            dataVencimento: DateTime(DateTime.now().year, 3, 20),
          ),
        ];

        for (final entry in {
          AppTheme.light: TaskFlowTheme.light(),
          AppTheme.dark: TaskFlowTheme.dark(),
          AppTheme.axia: TaskFlowTheme.axia(),
        }.entries) {
          await ThemeService.saveTheme(entry.key);
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: NotasSAPDashboardView(
                  notas: notas,
                  appTheme: entry.key,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final totalCard = find.ancestor(
            of: find.text('Total'),
            matching: find.byType(TFCard),
          ).first;
          expect(
            find.descendant(of: totalCard, matching: find.text('3')),
            findsOneWidget,
          );
          final vencidasCard = find.ancestor(
            of: find.text('Vencidas'),
            matching: find.byType(TFCard),
          ).first;
          expect(
            find.descendant(of: vencidasCard, matching: find.text('1')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'UI-SAP-011: OrdemDashboardView contabiliza vencimento por dia civil e renderiza nos 3 temas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final agora = DateTime.now();
        final hojeCivil = DateTime(agora.year, agora.month, agora.day);
        final ontemNoite = hojeCivil.subtract(const Duration(hours: 2));
        final dentroDeDezDias = hojeCivil.add(const Duration(days: 10));

        final ordens = [
          Ordem(
            id: 'ord-ontem',
            ordem: '430099001',
            tipo: 'INSP',
            textoBreve: 'Ordem vencida ontem',
            local: 'SJIBEA W1',
            statusSistema: 'LIB CAPC',
            tolerancia: ontemNoite,
          ),
          Ordem(
            id: 'ord-risco',
            ordem: '430099002',
            tipo: 'INSP',
            textoBreve: 'Ordem em risco futuro',
            local: 'SJIBEA W1',
            statusSistema: 'LIB CAPC',
            tolerancia: dentroDeDezDias,
          ),
          Ordem(
            id: 'ord-ence',
            ordem: '430099003',
            tipo: 'INSP',
            textoBreve: 'Ordem encerrada ontem',
            local: 'SJIBEA W1',
            statusSistema: 'ENCE LIB',
            tolerancia: ontemNoite,
          ),
        ];

        for (final entry in {
          AppTheme.light: TaskFlowTheme.light(),
          AppTheme.dark: TaskFlowTheme.dark(),
          AppTheme.axia: TaskFlowTheme.axia(),
        }.entries) {
          await ThemeService.saveTheme(entry.key);
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: OrdemDashboardView(
                  ordens: ordens,
                  appTheme: entry.key,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final atrasadasCard = find.ancestor(
            of: find.text('Atrasadas'),
            matching: find.byType(Tooltip),
          ).first;
          expect(
            find.descendant(of: atrasadasCard, matching: find.text('1')),
            findsOneWidget,
          );

          final emRiscoCard = find.ancestor(
            of: find.text('Em Risco'),
            matching: find.byType(Tooltip),
          ).first;
          expect(
            find.descendant(of: emRiscoCard, matching: find.text('1')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'UI-APOIO-002: ApoiosGerencialDashboardView exporta bytes .xlsx e trata falha sem expor exceção bruta',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = InMemoryTaskApoioRepository();
        final controller = TaskApoioUiController(
          repository: repo,
          offlineStore: TaskApoioOfflineStore(
            persistence: InMemoryApoioPersistence(),
          ),
          disponibilidadeInicial: TaskApoioDisponibilidadeEstado.disponivel,
        );
        addTearDown(controller.dispose);

        final solicitacoes = [
          _buildSolicitacao(
            id: 'sol-exp-1',
            taskId: 't-exp-1',
            descricao: 'Apoio caminhão cesto',
          ),
        ];

        Future<ExportResult> Function({
          required Uint8List bytes,
          required String filename,
          required String mimeType,
        }) exporter = ({
          required bytes,
          required filename,
          required mimeType,
        }) async =>
            ExportResult(
              success: true,
              filename: filename,
              pathOrLocation: 'browser',
              browserDownloadRequested: true,
            );

        final chamadas = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ApoiosGerencialDashboardView(
                controller: controller,
                solicitacoes: solicitacoes,
                situacoes: const <String, TaskApoioSituacao>{},
                usuarioAtualId: 'user-1',
                onExportBytes: ({
                  required bytes,
                  required filename,
                  required mimeType,
                }) {
                  chamadas.add('$filename:${bytes.length}');
                  return exporter(
                    bytes: bytes,
                    filename: filename,
                    mimeType: mimeType,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Exportar Excel (.xlsx)'));
        await tester.pumpAndSettle();
        expect(chamadas, hasLength(1));
        expect(
          chamadas.first,
          startsWith('relatorio_apoios_gerencial_consolidada.xlsx:'),
        );
        expect(
          find.textContaining('Download iniciado no navegador.'),
          findsOneWidget,
        );

        ScaffoldMessenger.of(
          tester.element(find.byType(ApoiosGerencialDashboardView)),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        exporter = ({
          required bytes,
          required filename,
          required mimeType,
        }) async =>
            throw StateError('DETALHE_INTERNO_DO_SERVIDOR');

        await tester.tap(find.text('Exportar Excel (.xlsx)'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Não foi possível exportar o relatório Excel (.xlsx). Tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('DETALHE_INTERNO'), findsNothing);
      },
    );

    testWidgets(
      'UI-APOIO-002: GanttIntegradoApoiosWidget exibe erro com Tentar novamente, recupera, evita corrida e recarrega em didUpdateWidget',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _ControlledApoioRepository();
        final taskA = _buildTask(id: 'task-a', titulo: 'Atividade Principal A');
        final taskB = _buildTask(id: 'task-b', titulo: 'Atividade Principal B');
        await repo.criarSolicitacao(
          _buildSolicitacao(
            id: 'sol-a',
            taskId: 'task-a',
            descricao: 'Apoio Atual A',
          ),
        );
        await repo.criarSolicitacao(
          _buildSolicitacao(
            id: 'sol-b',
            taskId: 'task-b',
            descricao: 'Apoio Atual B',
          ),
        );

        final staleCompleter = Completer<List<TaskApoioSolicitacao>>();
        repo.onBuscar = (attempt) async {
          if (attempt == 1) {
            throw Exception('Falha transitória simulada');
          }
          if (attempt == 2) {
            return staleCompleter.future;
          }
          return repo.superBuscar();
        };

        final controller = TaskApoioUiController(
          repository: repo,
          offlineStore: TaskApoioOfflineStore(
            persistence: InMemoryApoioPersistence(),
          ),
          disponibilidadeInicial: TaskApoioDisponibilidadeEstado.disponivel,
        );
        addTearDown(controller.dispose);

        // 1. Primeira carga falha e exibe estado de erro explícito com retry
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: GanttIntegradoApoiosWidget(
                controller: controller,
                atividadesPrincipais: [taskA],
                usuarioAtualId: 'user-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Não foi possível carregar o cronograma integrado'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('gantt_apoios_retry_btn')),
          findsOneWidget,
        );

        // 2. Tentar novamente dispara attempt=2 (pendente); antes dele responder,
        // didUpdateWidget para [taskB] dispara attempt=3 mais rápido.
        await tester.tap(find.byKey(const ValueKey('gantt_apoios_retry_btn')));
        await tester.pump();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: GanttIntegradoApoiosWidget(
                controller: controller,
                atividadesPrincipais: [taskB],
                usuarioAtualId: 'user-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Apoio Atual B'), findsOneWidget);
        expect(find.textContaining('Apoio Atual A'), findsNothing);

        // Completa a resposta atrasada do attempt=2 depois do attempt=3:
        // _loadSeq deve descartar o resultado antigo e preservar taskB.
        staleCompleter.complete([
          _buildSolicitacao(
            id: 'sol-stale',
            taskId: 'task-a',
            descricao: 'Apoio Atrasado Obsoleto',
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.textContaining('Apoio Atual B'), findsOneWidget);
        expect(find.textContaining('Apoio Atrasado Obsoleto'), findsNothing);
      },
    );
  });
}
