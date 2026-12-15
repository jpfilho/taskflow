import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/grupo_chat.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

import 'captura_r3.dart';

Task _buildFixtureTask() {
  return Task(
    id: 'task-r25-fixture',
    status: 'PROG',
    regional: 'REGIONAL NORDESTE',
    divisao: 'NEPTRFMT',
    segmento: 'SUBESTAÇÕES',
    locais: const ['SUBESTAÇÃO TERESINA NORTE 230KV'],
    tipo: 'Manutenção Preventiva',
    tarefa: 'Manutenção preventiva no transformador 05T2 230/69kV',
    ordem: 'ORD-2026-001',
    si: 'SI-2026-001',
    precisaSi: true,
    prioridade: 'Alta',
    equipes: const ['EQUIPE SE-01'],
    executores: const ['JOÃO SILVA'],
    coordenador: 'ENG. LEONARDO',
    dataInicio: DateTime(2026, 12, 10),
    dataFim: DateTime(2026, 12, 14),
  );
}

Ordem _buildFixtureOrdem() {
  return Ordem(
    id: 'ordem-r25-1',
    ordem: 'ORD-2026-001',
    tipo: 'PREV',
    statusSistema: 'ABER',
    textoBreve: 'PREV TRAFO 05T2',
    local: 'SUBESTAÇÃO TERESINA NORTE',
  );
}

SI _buildFixtureSI() {
  return SI(
    id: 'si-r25-1',
    solicitacao: '00001299/26H',
    tipo: 'T5',
    textoBreve: 'DESLIGAMENTO PROGRAMADO 05T2',
    local: 'SUBESTAÇÃO TERESINA NORTE',
    statusUsuario: 'CRSI',
  );
}

Widget _buildDialogHost({
  required ThemeData theme,
  required Widget dialog,
  double textScale = 1.0,
}) {
  final base = theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto'));
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: base,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => dialog,
              );
            },
            child: const Text('Abrir Detalhes'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'task-view-r25-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'falha total em SAP e Chat exibe erros explícitos em 1440x900 e recupera ao tentar novamente',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);

      var falharSap = true;
      var falharChat = true;
      final task = _buildFixtureTask();
      final controller = TaskApoioUiController();

      await tester.pumpWidget(
        _buildDialogHost(
          theme: TaskFlowTheme.light(),
          dialog: TaskViewDialog(
            task: task,
            apoioController: controller,
            notasLoader: (_) async {
              if (falharSap) throw Exception('Falha Notas');
              return const <NotaSAP>[];
            },
            ordensLoader: (_) async {
              if (falharSap) throw Exception('Falha Ordens');
              return [_buildFixtureOrdem()];
            },
            atsLoader: (_) async {
              if (falharSap) throw Exception('Falha ATs');
              return const <AT>[];
            },
            sisLoader: (_) async {
              if (falharSap) throw Exception('Falha SIs');
              return const <SI>[];
            },
            chatGrupoLoader: (_) async {
              if (falharChat) throw Exception('Falha Chat');
              return null;
            },
          ),
        ),
      );

      await tester.tap(find.text('Abrir Detalhes'));
      await tester.pumpAndSettle();

      // KPI e blocos exibem erro explícito em vez de estado vazio enganoso
      expect(find.text('Erro ao carregar'), findsOneWidget);
      expect(
        find.text('Nenhuma Nota SAP, Ordem, AT ou SI vinculada a esta atividade.'),
        findsNothing,
      );
      expect(
        find.text('Não foi possível carregar os vínculos SAP (Notas SAP, Ordens, ATs, SIs).'),
        findsOneWidget,
      );
      expect(
        find.text('Não foi possível carregar o chat da atividade.'),
        findsOneWidget,
      );
      expect(
        find.text('Nenhum chat iniciado para esta atividade.'),
        findsNothing,
      );

      await capturarR3(tester, 'task-view-erro-sap-chat', pasta: 'r25');

      // Recupera SAP e Chat pelos botões "Tentar novamente"
      falharSap = false;
      falharChat = false;

      final retryButtons = find.text('Tentar novamente');
      expect(retryButtons, findsNWidgets(2));

      await tester.ensureVisible(retryButtons.first);
      await tester.tap(retryButtons.first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Tentar novamente'));
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(find.text('Tentar novamente'), findsNothing);
      expect(find.text('Ordens'), findsOneWidget);
      expect(
        find.text('Nenhum chat iniciado para esta atividade.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'falha parcial em SAP preserva itens carregados e permite tentar novamente',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var falharSIs = true;
      final controller = TaskApoioUiController();

      await tester.pumpWidget(
        _buildDialogHost(
          theme: TaskFlowTheme.light(),
          dialog: TaskViewDialog(
            task: _buildFixtureTask(),
            apoioController: controller,
            notasLoader: (_) async => const <NotaSAP>[],
            ordensLoader: (_) async => [_buildFixtureOrdem()],
            atsLoader: (_) async => const <AT>[],
            sisLoader: (_) async {
              if (falharSIs) throw Exception('Erro transitório SIs');
              return [_buildFixtureSI()];
            },
            chatGrupoLoader: (_) async => null,
          ),
        ),
      );

      await tester.tap(find.text('Abrir Detalhes'));
      await tester.pumpAndSettle();

      expect(
        find.text('0 Nota(s) · 1 Ord. · 0 AT · 0 SI (parcial)'),
        findsOneWidget,
      );
      expect(
        find.text('Alguns vínculos SAP não puderam ser carregados (SIs).'),
        findsOneWidget,
      );
      expect(find.text('Ordens'), findsOneWidget);
      expect(find.text('SIs'), findsNothing);

      falharSIs = false;
      final sapRetry = find.text('Tentar novamente');
      await tester.ensureVisible(sapRetry);
      await tester.tap(sapRetry);
      await tester.pumpAndSettle();

      expect(find.text('Tentar novamente'), findsNothing);
      expect(find.text('Ordens'), findsOneWidget);
      expect(find.text('SIs'), findsOneWidget);
      expect(
        find.text('0 Nota(s) · 1 Ord. · 0 AT · 1 SI'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fechar o modal durante cargas assíncronas pendentes não lança setState após dispose',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final notasCompleter = Completer<List<NotaSAP>>();
      final chatCompleter = Completer<GrupoChat?>();
      final permissionCompleter = Completer<bool>();
      final controller = TaskApoioUiController();

      await tester.pumpWidget(
        _buildDialogHost(
          theme: TaskFlowTheme.light(),
          dialog: TaskViewDialog(
            task: _buildFixtureTask(),
            apoioController: controller,
            notasLoader: (_) => notasCompleter.future,
            ordensLoader: (_) async => const <Ordem>[],
            atsLoader: (_) async => const <AT>[],
            sisLoader: (_) async => const <SI>[],
            chatGrupoLoader: (_) => chatCompleter.future,
            editPermissionChecker: (_) => permissionCompleter.future,
          ),
        ),
      );

      await tester.tap(find.text('Abrir Detalhes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Fecha antes dos Completers resolverem
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskViewDialog), findsNothing);

      notasCompleter.complete(const <NotaSAP>[]);
      chatCompleter.complete(null);
      permissionCompleter.complete(true);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'celular 390x844 a 1,6x exibe erro SAP sem overflow e recupera ao tentar novamente',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);

      var falharSap = true;
      final controller = TaskApoioUiController();

      await tester.pumpWidget(
        _buildDialogHost(
          theme: TaskFlowTheme.light(),
          textScale: 1.6,
          dialog: TaskViewDialog(
            task: _buildFixtureTask(),
            apoioController: controller,
            notasLoader: (_) async {
              if (falharSap) throw Exception('Falha mobile Notas');
              return const <NotaSAP>[];
            },
            ordensLoader: (_) async {
              if (falharSap) throw Exception('Falha mobile Ordens');
              return [_buildFixtureOrdem()];
            },
            atsLoader: (_) async => const <AT>[],
            sisLoader: (_) async => const <SI>[],
            chatGrupoLoader: (_) async => null,
          ),
        ),
      );

      await tester.tap(find.text('Abrir Detalhes'));
      await tester.pumpAndSettle();

      expect(
        find.text('Alguns vínculos SAP não puderam ser carregados (Notas SAP, Ordens).'),
        findsNothing,
      );
      expect(
        find.text('Não foi possível carregar os vínculos SAP (Notas SAP, Ordens).'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      final retryFinder = find.text('Tentar novamente');
      await tester.ensureVisible(retryFinder);
      await tester.pumpAndSettle();
      await capturarR3(tester, 'task-view-erro-celular', pasta: 'r25');

      falharSap = false;
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      expect(find.text('Tentar novamente'), findsNothing);
      expect(find.text('Ordens'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tema Escuro 1440x900 exibe erro de chat e falha parcial SAP sem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = TaskApoioUiController();

      await tester.pumpWidget(
        _buildDialogHost(
          theme: TaskFlowTheme.dark(),
          dialog: TaskViewDialog(
            task: _buildFixtureTask(),
            apoioController: controller,
            notasLoader: (_) async => throw Exception('Erro Notas Dark'),
            ordensLoader: (_) async => [_buildFixtureOrdem()],
            atsLoader: (_) async => const <AT>[],
            sisLoader: (_) async => const <SI>[],
            chatGrupoLoader: (_) async => throw Exception('Erro Chat Dark'),
          ),
        ),
      );

      await tester.tap(find.text('Abrir Detalhes'));
      await tester.pumpAndSettle();

      expect(
        find.text('Alguns vínculos SAP não puderam ser carregados (Notas SAP).'),
        findsOneWidget,
      );
      expect(
        find.text('Não foi possível carregar o chat da atividade.'),
        findsOneWidget,
      );
      expect(find.text('Ordens'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
