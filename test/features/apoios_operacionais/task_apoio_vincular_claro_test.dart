import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/domain/enums/task_apoio_enums.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_vincular_dialog.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/theme_service.dart';

Task _buildTask({
  required String id,
  required String tarefa,
  String divisaoId = 'div-1',
  String status = 'PROGRAMADA',
  String regional = 'Regional Norte',
  String divisao = 'Divisão de Manutenção Elétrica',
  List<String> locais = const ['SE Norte 230kV', 'Pátio Principal'],
  String frota = 'Munck 12t',
}) {
  return Task(
    id: id,
    divisaoId: divisaoId,
    status: status,
    regional: regional,
    divisao: divisao,
    locais: locais,
    tipo: 'MANUTENCAO',
    tarefa: tarefa,
    frota: frota,
    coordenador: 'Coord. Teste',
    dataInicio: DateTime(2026, 12, 14, 8, 0),
    dataFim: DateTime(2026, 12, 14, 17, 30),
  );
}

Future<void> _openDialogHost(
  WidgetTester tester, {
  required Size size,
  required Widget Function() dialogBuilder,
  required void Function(TaskApoioVincularResultado? result) onResult,
  AppTheme theme = AppTheme.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) async {
  await ThemeService.saveTheme(theme);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final res = await showDialog<TaskApoioVincularResultado>(
                  context: context,
                  builder: (_) => dialogBuilder(),
                );
                onResult(res);
              },
              child: const Text('Abrir diálogo'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir diálogo'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  testWidgets(
    'Claro 360px a 1.6x: busca, paginação, exclusão da tarefa atual, texto longo, finalidade, observação e retorno direto',
    (tester) async {
      final calls = <Map<String, Object?>>[];
      TaskApoioVincularResultado? resultado;

      final tarefaAtual = _buildTask(
        id: 'task-atual',
        tarefa: 'Atividade principal que não deve aparecer na lista',
        divisaoId: 'div-1',
      );
      final tarefaMesmaDiv = _buildTask(
        id: 'task-mesma-div',
        divisaoId: 'div-1',
        status: 'EM ANDAMENTO PRIORITÁRIO',
        tarefa:
            'Manutenção preventiva de transformador principal de potência com apoio de guindaste articulado na subestação',
        locais: const [
          'Subestação Norte 230/69kV',
          'Setor de Transformadores de Potência',
          'Baia 04',
        ],
        frota: 'Caminhão Munck Pesado 15t com Cesto Aéreo Isolado',
      );
      final tarefaOutraDiv = _buildTask(
        id: 'task-outra-div',
        divisaoId: 'div-2',
        divisao: 'Divisão de Linhas de Transmissão',
        tarefa: 'Apoio logístico complementar em linha de transmissão',
      );

      await _openDialogHost(
        tester,
        size: const Size(360, 800),
        textScale: 1.6,
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async {
            calls.add({
              'termo': termo,
              'limit': limit,
              'offset': offset,
            });
            return [tarefaAtual, tarefaMesmaDiv, tarefaOutraDiv];
          },
        ),
      );

      expect(tester.takeException(), isNull);
      expect(calls, hasLength(1));
      expect(calls.first, {'termo': '', 'limit': 20, 'offset': 0});

      // Exclui a tarefa atual da lista exibida
      expect(
        find.textContaining('Atividade principal que não deve aparecer'),
        findsNothing,
      );
      expect(
        find.textContaining('Manutenção preventiva de transformador'),
        findsOneWidget,
      );

      // Executa nova busca preservando termo e paginação (limit=20, offset=0)
      await tester.enterText(find.byType(TextField).first, 'transformador');
      await tester.ensureVisible(find.text('Buscar'));
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(calls, hasLength(2));
      expect(calls.last, {'termo': 'transformador', 'limit': 20, 'offset': 0});

      // Altera finalidade do relacionamento a 360px e 1.6x sem overflow
      final finalidadeDropdown = find.byType(
        DropdownButtonFormField<TaskApoioFinalidadeVinculo>,
      );
      await tester.ensureVisible(finalidadeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(finalidadeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Programação conjunta').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Seleciona atividade da mesma divisão -> vínculo direto
      final cardFinder = find.textContaining(
        'Manutenção preventiva de transformador',
      );
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();
      await tester.tap(cardFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Selecionada'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(
        find.text('Vínculo direto autorizado entre atividades sob sua gestão'),
        findsOneWidget,
      );
      expect(find.text('Vincular atividade'), findsOneWidget);

      // Preenche observação e confirma retorno direto
      final obsField = find.byType(TextField).last;
      await tester.ensureVisible(obsField);
      await tester.pumpAndSettle();
      await tester.enterText(obsField, '  Alinhado no DDS da manhã  ');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Vincular atividade'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(resultado, isNotNull);
      expect(resultado!.taskSelecionada.id, 'task-mesma-div');
      expect(
        resultado!.finalidade,
        TaskApoioFinalidadeVinculo.programacaoConjunta,
      );
      expect(resultado!.autorizadoDireto, isTrue);
      expect(resultado!.observacao, 'Alinhado no DDS da manhã');
    },
  );

  testWidgets(
    'Claro 390px a 1.6x: autorização via callback retorna aprovação com ação longa sem overflow',
    (tester) async {
      TaskApoioVincularResultado? resultado;
      final verificadas = <String>[];

      final tarefaRemota = _buildTask(
        id: 'task-remota',
        divisaoId: 'div-remota',
        divisao: 'Divisão Regional Sul de Proteção e Automação',
        tarefa: 'Ensaios de proteção diferencial em painel de controle',
      );

      await _openDialogHost(
        tester,
        size: const Size(390, 844),
        textScale: 1.6,
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          verificarAutorizacaoDireta: (task) {
            verificadas.add(task.id);
            return false;
          },
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async =>
              [tarefaRemota],
        ),
      );

      expect(tester.takeException(), isNull);

      // Botão primário inicia desabilitado antes da seleção
      final primaryBefore = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      expect(primaryBefore.onPressed, isNull);
      expect(find.text('Solicitar confirmação de vínculo'), findsOneWidget);

      // Altera finalidade para Apoio direto
      final finalidadeDropdown = find.byType(
        DropdownButtonFormField<TaskApoioFinalidadeVinculo>,
      );
      await tester.tap(finalidadeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apoio direto').last);
      await tester.pumpAndSettle();

      // Seleciona tarefa remota -> autorização via callback retorna false (aprovação)
      final cardFinder = find.textContaining('Ensaios de proteção diferencial');
      await tester.ensureVisible(cardFinder);
      await tester.tap(cardFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(verificadas, contains('task-remota'));
      expect(
        find.text(
          'Outra unidade: vínculo ficará aguardando confirmação da unidade responsável',
        ),
        findsOneWidget,
      );

      final primaryAfter = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      expect(primaryAfter.onPressed, isNotNull);

      // Observação apenas com espaços deve retornar null
      final obsField = find.byType(TextField).last;
      await tester.ensureVisible(obsField);
      await tester.enterText(obsField, '   ');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Solicitar confirmação de vínculo'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(resultado, isNotNull);
      expect(resultado!.taskSelecionada.id, 'task-remota');
      expect(resultado!.finalidade, TaskApoioFinalidadeVinculo.vinculoDireto);
      expect(resultado!.autorizadoDireto, isFalse);
      expect(resultado!.observacao, isNull);
    },
  );

  testWidgets(
    'Claro 360px a 1.6x: erro longo no callback fake não gera overflow e permite tentar novamente',
    (tester) async {
      var tentativa = 0;
      final tarefaRecuperada = _buildTask(
        id: 'task-ok',
        tarefa: 'Inspeção termográfica recuperada após nova tentativa',
      );

      await _openDialogHost(
        tester,
        size: const Size(360, 800),
        textScale: 1.6,
        onResult: (_) {},
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async {
            tentativa++;
            if (tentativa == 1) {
              throw Exception(
                'Tempo limite excedido ao consultar atividades operacionais da unidade remota',
              );
            }
            return [tarefaRecuperada];
          },
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Falha na busca:'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);

      await tester.ensureVisible(find.text('Tentar novamente'));
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tentativa, 2);
      expect(find.textContaining('Falha na busca:'), findsNothing);
      expect(
        find.textContaining('Inspeção termográfica recuperada'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Claro 360px com teclado aberto e altura reduzida a 1.6x: sem overflow e Cancelar fecha sem resultado',
    (tester) async {
      TaskApoioVincularResultado? resultado = TaskApoioVincularResultado(
        taskSelecionada: _buildTask(id: 'sentinel', tarefa: 'sentinel'),
        finalidade: TaskApoioFinalidadeVinculo.apoioOperacional,
        autorizadoDireto: false,
      );

      final tarefas = List.generate(
        6,
        (i) => _buildTask(
          id: 'task-$i',
          divisaoId: 'div-1',
          tarefa: 'Atividade operacional de campo número ${i + 1}',
        ),
      );

      await _openDialogHost(
        tester,
        size: const Size(360, 800),
        textScale: 1.6,
        viewInsets: const EdgeInsets.only(bottom: 300),
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async =>
              tarefas,
        ),
      );

      expect(tester.takeException(), isNull);

      // Seleciona uma atividade com teclado aberto e alcança o campo de observação
      await tester.ensureVisible(find.textContaining('Atividade operacional de campo número 1'));
      await tester.tap(find.textContaining('Atividade operacional de campo número 1'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final obsField = find.byType(TextField).last;
      await tester.ensureVisible(obsField);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Fecha com Cancelar
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(resultado, isNull);

      // Reabre em altura reduzida (360x480 a 1.6x) e valida ausência de overflow
      await _openDialogHost(
        tester,
        size: const Size(360, 480),
        textScale: 1.6,
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async =>
              tarefas,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Vincular atividade existente'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
    },
  );

  testWidgets(
    'Claro desktop (1280x800): conserva fluxo desktop com TFButton e retorno direto',
    (tester) async {
      TaskApoioVincularResultado? resultado;
      final tarefaDesktop = _buildTask(
        id: 'task-desktop',
        divisaoId: 'div-1',
        tarefa: 'Manutenção de disjuntor 230kV',
      );

      await _openDialogHost(
        tester,
        size: const Size(1280, 800),
        textScale: 1.0,
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async =>
              [tarefaDesktop],
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        find.text('Buscar por descrição, local, Nota/Ordem SAP ou unidade'),
        findsOneWidget,
      );
      expect(find.byType(TFButton), findsNWidgets(3));

      await tester.tap(find.text('Manutenção de disjuntor 230kV'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Vincular atividade'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(resultado, isNotNull);
      expect(resultado!.taskSelecionada.id, 'task-desktop');
      expect(resultado!.autorizadoDireto, isTrue);
    },
  );

  testWidgets(
    'Claro desktop (1280x800) a 1.6x: rodapé com ação longa renderiza sem overflow',
    (tester) async {
      TaskApoioVincularResultado? resultado;
      final tarefaOutraUnidade = _buildTask(
        id: 'task-desktop-remota',
        divisaoId: 'div-2',
        divisao: 'Divisão Externa',
        tarefa: 'Apoio técnico de outra unidade em subestação',
      );

      await _openDialogHost(
        tester,
        size: const Size(1280, 800),
        textScale: 1.6,
        onResult: (res) => resultado = res,
        dialogBuilder: () => TaskApoioVincularDialog(
          taskPrincipalId: 'task-atual',
          divisaoPrincipalId: 'div-1',
          onBuscarAtividades: ({
            String? termo,
            String? regional,
            String? divisao,
            String? status,
            int limit = 20,
            int offset = 0,
          }) async =>
              [tarefaOutraUnidade],
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Cancelar'), findsOneWidget);
      expect(find.text('Solicitar confirmação de vínculo'), findsOneWidget);

      await tester.ensureVisible(
        find.textContaining('Apoio técnico de outra unidade'),
      );
      await tester.tap(find.textContaining('Apoio técnico de outra unidade'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Solicitar confirmação de vínculo'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(resultado, isNotNull);
      expect(resultado!.taskSelecionada.id, 'task-desktop-remota');
      expect(resultado!.autorizadoDireto, isFalse);
    },
  );

  testWidgets(
    'Escuro e AXIA preservam o AlertDialog original sem alterações do Claro',
    (tester) async {
      final tarefa = _buildTask(
        id: 'task-1',
        divisaoId: 'div-1',
        tarefa: 'Atividade padrão',
      );

      for (final theme in [AppTheme.dark, AppTheme.axia]) {
        await _openDialogHost(
          tester,
          size: const Size(1280, 800),
          theme: theme,
          onResult: (_) {},
          dialogBuilder: () => TaskApoioVincularDialog(
            taskPrincipalId: 'task-atual',
            divisaoPrincipalId: 'div-1',
            onBuscarAtividades: ({
              String? termo,
              String? regional,
              String? divisao,
              String? status,
              int limit = 20,
              int offset = 0,
            }) async =>
                [tarefa],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.byType(TFStatusBadge), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
      }
    },
  );
}
