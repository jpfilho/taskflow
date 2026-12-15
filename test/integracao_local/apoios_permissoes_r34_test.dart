import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/views/central_apoios_view.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_view_section.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/executor_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

Task _tarefaOutraDivisao() => Task(
  id: 'task-r34-solicitante',
  status: 'PROG',
  regional: 'REG',
  divisao: 'DIV_ORIGEM',
  segmento: 'LINHAS',
  locais: const ['SE ALFA'],
  tipo: 'MANUTENCAO',
  tarefa: 'Substituição de isolador LT 230kV',
  equipes: const [],
  executores: const ['JOAO'],
  coordenador: 'CARLOS',
  dataInicio: DateTime(2026, 12, 16),
  dataFim: DateTime(2026, 12, 18),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r34-apoios-fixture-key',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  group('R34 — Correções de permissão e escopo em Apoios Operacionais', () {
    test(
      'ExecutorService.avaliarFuncaoEditorEmRegistros reconhece coordenador/gerente mesmo com logins duplicados',
      () {
        expect(
          ExecutorService.avaliarFuncaoEditorEmRegistros([
            {
              'login': 'joao@axia.com',
              'funcoes': {'funcao': 'ELETRICISTA DE MANUTENCAO'},
            },
            {
              'login': 'joao@axia.com',
              'funcoes': {'funcao': 'COORDENADOR DE CAMPO'},
            },
          ]),
          isTrue,
        );

        expect(
          ExecutorService.avaliarFuncaoEditorEmRegistros([
            {
              'login': 'joao@axia.com',
              'funcoes': {'funcao': 'GERENTE REGIONAL'},
            },
          ]),
          isTrue,
        );

        expect(
          ExecutorService.avaliarFuncaoEditorEmRegistros([
            {
              'login': 'maria@axia.com',
              'funcoes': {'funcao': 'TECNICO'},
            },
            {
              'login': 'maria@axia.com',
              'funcoes': null,
            },
          ]),
          isFalse,
        );
      },
    );

    testWidgets(
      'TaskViewDialog desacopla ações de apoio de onEdit: com _canEdit=true habilita seção e callbacks mesmo com onEdit=null',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await ThemeService.saveTheme(AppTheme.light);
        final ctrl = TaskApoioUiController();
        final task = _tarefaOutraDivisao();

        // Caso 1: tarefa de outra divisão (onEdit == null), mas destinatário é Coordenador (_canEdit == true)
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskViewDialog(
                key: const ValueKey('task_view_apoio_com_perm'),
                task: task,
                onEdit: null,
                apoioController: ctrl,
                notasLoader: (_) async => const [],
                ordensLoader: (_) async => const [],
                atsLoader: (_) async => const [],
                sisLoader: (_) async => const [],
                chatGrupoLoader: (_) async => null,
                editPermissionChecker: (_) async => true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sectionComPermissao = tester.widget<TaskApoioViewSection>(
          find.byType(TaskApoioViewSection),
        );
        expect(sectionComPermissao.podeEditar, isTrue);
        expect(sectionComPermissao.onAbrirCriarAtividadeApoio, isNotNull);
        expect(sectionComPermissao.onVincularExistente, isNotNull);

        // Caso 2: sem permissão (_canEdit == false) mantém seção estritamente somente leitura
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskViewDialog(
                key: const ValueKey('task_view_apoio_sem_perm'),
                task: task,
                onEdit: null,
                apoioController: ctrl,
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

        final sectionSemPermissao = tester.widget<TaskApoioViewSection>(
          find.byType(TaskApoioViewSection),
        );
        expect(sectionSemPermissao.podeEditar, isFalse);
        expect(sectionSemPermissao.onAbrirCriarAtividadeApoio, isNull);
        expect(sectionSemPermissao.onVincularExistente, isNull);
      },
    );

    testWidgets(
      'CentralApoiosView informa modo somente leitura no detalhamento quando podeEditar=false e preserva ações quando podeEditar=true',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await ThemeService.saveTheme(AppTheme.light);
        final ctrl = TaskApoioUiController();
        await ctrl.ativarModoDemonstracaoDev();

        // 1. Somente leitura -> ao consultar um card, painel exibe aviso claro de permissão
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: CentralApoiosView(
                controller: ctrl,
                usuarioAtualId: 'demo-user-frota',
                usuarioAtualNome: 'Consulta',
                divisaoAtualId: 'demo-div-frota',
                podeEditar: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Consultar').first);
        await tester.pumpAndSettle();

        expect(find.text('Detalhamento do Apoio'), findsOneWidget);
        expect(
          find.textContaining('Modo somente leitura: ações de apoio disponíveis'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // 2. Com permissão (podeEditar: true) -> não exibe aviso de bloqueio e mostra ações
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: CentralApoiosView(
                controller: ctrl,
                usuarioAtualId: 'demo-user-frota',
                usuarioAtualNome: 'Gestor Frota',
                divisaoAtualId: 'demo-div-frota',
                podeEditar: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nova solicitação'), findsOneWidget);
        expect(
          find.textContaining('Modo somente leitura: ações de apoio disponíveis'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
