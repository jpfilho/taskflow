import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/presentation/pages/status_album_form_dialog.dart';
import 'package:task2026/models/equipe.dart';
import 'package:task2026/models/executor.dart';
import 'package:task2026/models/frota.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/tipo_atividade.dart';
import 'package:task2026/services/executor_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/app_download_qr_dialog.dart';
import 'package:task2026/widgets/equipe_form_dialog.dart';
import 'package:task2026/widgets/fleet_schedule_view.dart';
import 'package:task2026/widgets/segmento_form_dialog.dart';
import 'package:task2026/widgets/status_form_dialog.dart';
import 'package:task2026/widgets/team_schedule_view.dart';
import 'package:task2026/widgets/tipo_atividade_form_dialog.dart';

class _R49FakeTaskService implements TaskService {
  @override
  final List<Task> tasks;
  final List<Map<String, dynamic>> execucoesDia;

  _R49FakeTaskService({required this.tasks, required this.execucoesDia});

  @override
  RealtimeChannel subscribeToTasks({
    required void Function(Task task) onUpsert,
    required void Function(String taskId) onDelete,
  }) {
    throw UnsupportedError('Realtime desativado em teste offline.');
  }

  @override
  Future<List<Task>> getTasksForRange({
    required DateTime startDate,
    required DateTime endDate,
    bool aplicarPerfil = true,
  }) async =>
      tasks;

  @override
  Future<List<Map<String, dynamic>>> getExecucoesDia({
    required List<String> executorIds,
    required DateTime startDate,
    required DateTime endDate,
  }) async =>
      execucoesDia;

  @override
  Future<void> refreshMvExecucoesDia() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _R49FakeExecutorService implements ExecutorService {
  final List<Executor> executores;
  _R49FakeExecutorService(this.executores);

  @override
  Future<List<Executor>> getAllExecutores() async => executores;

  @override
  Future<List<Executor>> getCoordenadores() async => const [];

  @override
  Future<List<Executor>> getCoordenadoresPorPerfilUsuario({
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingDownloadQrService implements AppDownloadQrServiceAdapter {
  final bool throwOnLoad;
  final bool throwOnAction;

  _FailingDownloadQrService({
    this.throwOnLoad = true,
    this.throwOnAction = true,
  });

  @override
  String get defaultAndroidUrl => 'https://example.com/default.apk';

  @override
  String get defaultIosUrl => 'https://example.com/default-ios';

  @override
  Future<String> getAndroidUrl() async {
    if (throwOnLoad) throw Exception('Falha ao ler link Android');
    return 'https://example.com/app.apk';
  }

  @override
  Future<String> getIosUrl() async {
    if (throwOnLoad) throw Exception('Falha ao ler link iOS');
    return 'https://example.com/app-ios';
  }

  @override
  Future<String> getIpaUrl() async => 'https://example.com/app.ipa';

  @override
  Future<bool> downloadAndroid() async {
    if (throwOnAction) throw Exception('Erro nativo');
    return false;
  }

  @override
  Future<bool> openIosInstall() async {
    if (throwOnAction) throw Exception('Erro nativo');
    return false;
  }

  @override
  Future<void> setUrls({
    String? androidUrl,
    String? ipaUrl,
    String? iosUrl,
  }) async {}
}

Task _buildTask(String id, String title, {String executor = 'Exec 77'}) {
  return Task(
    id: id,
    status: 'PROG',
    regional: 'R1',
    divisao: 'D1',
    locais: const ['SE-01'],
    tipo: 'MNT',
    tarefa: title,
    coordenador: 'Coord',
    executor: executor,
    executorIds: const ['exec-77'],
    dataInicio: DateTime(2026, 8, 10),
    dataFim: DateTime(2026, 8, 12),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => initializeDateFormatting('pt_BR', null));

  testWidgets(
    'R49 TeamScheduleView propaga executorIdToEdit mesmo quando o executor tem apenas 1 tarefa',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? capturedExecutorId;
      final exec = Executor(id: 'exec-77', nome: 'Exec 77', ativo: true);
      final singleTask = _buildTask('t-1', 'Atividade Única');

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: TeamScheduleView(
              taskService: _R49FakeTaskService(
                tasks: [singleTask],
                execucoesDia: [
                  {
                    'executor_id': 'exec-77',
                    'dia': '2026-08-10',
                    'task_id': 't-1',
                    'tem_conflito': false,
                  },
                ],
              ),
              executorService: _R49FakeExecutorService([exec]),
              filteredTasks: [singleTask],
              startDate: DateTime(2026, 8, 9),
              endDate: DateTime(2026, 8, 14),
              onEdit: (task, {executorIdToEdit}) {
                capturedExecutorId = executorIdToEdit;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ver atividades').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byIcon(Icons.more_vert).first);
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();

      expect(capturedExecutorId, 'exec-77');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R49 FleetScheduleView modal legado de tarefas pagina 20 tarefas sem overflow no Escuro',
    (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final frota = Frota(
        id: 'frota-1',
        nome: 'Caminhão Munck 01',
        placa: 'ABC1D23',
        tipoVeiculo: 'MUNCK',
      );
      final manyTasks = List.generate(
        20,
        (i) => _buildTask('ft-$i', 'Frota Task $i'),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: buildFleetTasksModalForTesting(
              frota: frota,
              tasks: manyTasks,
              startDate: DateTime(2026, 8, 10),
              endDate: DateTime(2026, 8, 12),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Atividades de Caminhão Munck 01'), findsOneWidget);
    },
  );

  testWidgets(
    'R49 Cadastros Equipe, Segmento, Status, TipoAtividade e StatusAlbum renderizam e validam sem falha de Supabase ou hex',
    (tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Segmento? segResult;
      Status? statusResult;
      TipoAtividade? tipoResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: EquipeFormDialog(
              equipe: Equipe(id: 'eq-1', nome: 'Equipe Alpha', tipo: 'FIXA'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                segResult = await showDialog<Segmento>(
                  context: context,
                  builder: (_) => const SegmentoFormDialog(),
                );
              },
              child: const Text('Abrir Seg'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir Seg'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'SEG-R49');
      await tester.tap(find.text('Criar Segmento'));
      await tester.pumpAndSettle();
      expect(segResult?.segmento, 'SEG-R49');

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                statusResult = await showDialog<Status>(
                  context: context,
                  builder: (_) => const StatusFormDialog(),
                );
              },
              child: const Text('Abrir Status'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir Status'));
      await tester.pumpAndSettle();
      final statusFields = find.byType(TextFormField);
      await tester.enterText(statusFields.at(0), 'R49S');
      await tester.enterText(statusFields.at(1), 'Status Teste');
      await tester.tap(find.text('Criar Status'));
      await tester.pumpAndSettle();
      expect(statusResult?.codigo, 'R49S');

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                tipoResult = await showDialog<TipoAtividade>(
                  context: context,
                  builder: (_) => const TipoAtividadeFormDialog(),
                );
              },
              child: const Text('Abrir Tipo'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir Tipo'));
      await tester.pumpAndSettle();
      expect(
        find.text('Não foi possível carregar os segmentos.'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsOneWidget);
      final tipoFields = find.byType(TextFormField);
      await tester.enterText(tipoFields.at(0), 'TR49');
      await tester.enterText(tipoFields.at(1), 'Descrição R49');
      await tester.tap(find.text('Criar Tipo de Atividade'));
      await tester.pumpAndSettle();
      expect(tipoResult?.codigo, 'TR49');

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: const Scaffold(body: StatusAlbumFormDialog()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R49 AppDownloadQrDialog trata falha de carregamento em 360px legado sem crash ou overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final failingSvc = _FailingDownloadQrService(throwOnLoad: true);
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: AppDownloadQrDialog(service: failingSvc),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Não foi possível carregar os links de download.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R49 AppDownloadQrDialog trata falha ao baixar Android sem crash nem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(640, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final actionFailSvc = _FailingDownloadQrService(
        throwOnLoad: false,
        throwOnAction: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: AppDownloadQrDialog(service: actionFailSvc),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baixar APK'));
      await tester.pumpAndSettle();
      expect(
        find.text('Não foi possível iniciar o download do aplicativo Android.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
