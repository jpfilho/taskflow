import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/advanced_list_view.dart';

/// Escopo fictício em memória para representar o acesso isolado em teste,
/// sem login, credenciais, sessão real ou alteração de privilégios.
class _FictionalRoleScope extends InheritedWidget {
  final String role;

  const _FictionalRoleScope({
    required this.role,
    required super.child,
  });

  @override
  bool updateShouldNotify(_FictionalRoleScope oldWidget) =>
      role != oldWidget.role;
}

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const List<_ViewportCase> _viewportMatrix = [
  _ViewportCase(
    label: '320x640 @ 200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    label: '390x844 @ 160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '768x900 @ 160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '1440x900 @ 100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

List<Task> _buildFictionalTasks() {
  return [
    Task(
      id: 'task-01',
      status: 'ANDA',
      statusNome: 'Em Andamento',
      regional: 'Regional Norte Fictícia',
      divisao: 'Manutenção AT',
      locais: const ['Subestação Norte', 'Pátio 230kV'],
      tipo: 'MAN',
      tarefa: 'Inspeção de Transformador Subestação Norte',
      executor: 'Ana Beatriz Costa',
      executores: const ['Ana Beatriz Costa'],
      frota: 'VTR-104',
      coordenador: 'Coordenação Teste A',
      dataInicio: DateTime(2026, 3, 10),
      dataFim: DateTime(2026, 3, 12),
      prioridade: 'ALTA',
    ),
    Task(
      id: 'task-02',
      status: 'PROG',
      statusNome: 'Programada',
      regional: 'Regional Sul Fictícia',
      divisao: 'Proteção',
      locais: const ['Usina Sul'],
      tipo: 'PRO',
      tarefa: 'Calibração de Relés de Proteção Linha Sul',
      executor: 'Carlos Eduardo Lima',
      executores: const ['Carlos Eduardo Lima'],
      frota: 'VTR-208',
      coordenador: 'Coordenação Teste B',
      dataInicio: DateTime(2026, 3, 13),
      dataFim: DateTime(2026, 3, 15),
      prioridade: 'MEDIA',
    ),
    Task(
      id: 'task-03',
      status: 'CONC',
      statusNome: 'Concluída',
      regional: 'Regional Centro Fictícia',
      divisao: 'Serviços Auxiliares',
      locais: const ['Centro de Operação Regional'],
      tipo: 'MAN',
      tarefa: 'Manutenção Preventiva Banco de Baterias',
      executor: 'Fernanda Souza Rocha',
      executores: const ['Fernanda Souza Rocha'],
      frota: 'VTR-312',
      coordenador: 'Coordenação Teste C',
      dataInicio: DateTime(2026, 3, 16),
      dataFim: DateTime(2026, 3, 18),
      prioridade: 'BAIXA',
    ),
    Task(
      id: 'task-04',
      status: 'ANDA',
      statusNome: 'Em Andamento',
      regional: 'Regional Leste Fictícia',
      divisao: 'Inspeção Térmica',
      locais: const ['Subestação Leste', 'Setor Alta Tensão'],
      tipo: 'INS',
      tarefa: 'Análise Termográfica Barramento Principal',
      executor: 'Bruno Henrique Alves',
      executores: const ['Bruno Henrique Alves'],
      frota: 'VTR-419',
      coordenador: 'Coordenação Teste D',
      dataInicio: DateTime(2026, 3, 19),
      dataFim: DateTime(2026, 3, 20),
      prioridade: 'ALTA',
    ),
    Task(
      id: 'task-05',
      status: 'PROG',
      statusNome: 'Programada',
      regional: 'Regional Oeste Fictícia',
      divisao: 'Infraestrutura',
      locais: const ['Estação Conversora Oeste'],
      tipo: 'INF',
      tarefa: 'Zeladoria e Revisão de Aterramento Perimetral',
      executor: 'Patrícia Mendes Oliveira',
      executores: const ['Patrícia Mendes Oliveira'],
      frota: 'VTR-520',
      coordenador: 'Coordenação Teste E',
      dataInicio: DateTime(2026, 3, 22),
      dataFim: DateTime(2026, 3, 24),
      prioridade: 'MEDIA',
    ),
  ];
}

Future<List<FlutterErrorDetails>> _pumpAdvancedList(
  WidgetTester tester, {
  required ThemeData theme,
  required Size size,
  required double textScale,
  required List<Task> tasks,
  ValueChanged<Task>? onTaskSelected,
}) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  FlutterError.onError = (FlutterErrorDetails details) {
    capturedErrors.add(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
  });

  await tester.pumpWidget(
    _FictionalRoleScope(
      role: 'ROOT_FICTICIO_TESTE',
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(
          body: AdvancedListView(
            filteredTasks: tasks,
            onTaskSelected: onTaskSelected,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return capturedErrors;
}

void _expectNoFlutterErrors(
  List<FlutterErrorDetails> errors,
  String contextLabel,
) {
  expect(
    errors,
    isEmpty,
    reason:
        'Nenhum erro de layout/overflow era esperado em $contextLabel, mas ocorreram: '
        '${errors.map((e) => e.exceptionAsString()).join(' | ')}',
  );
}

void main() {
  group('AdvancedListView — Evolução exclusiva do tema Claro (TFDS + Navy)', () {
    for (final viewport in _viewportMatrix) {
      testWidgets(
        'renderiza sem overflow, com cabeçalho adaptável, controles alcançáveis e rolagem em ${viewport.label}',
        (tester) async {
          final tasks = _buildFictionalTasks();
          final errors = await _pumpAdvancedList(
            tester,
            theme: TaskFlowTheme.light(),
            size: viewport.size,
            textScale: viewport.textScale,
            tasks: tasks,
          );

          _expectNoFlutterErrors(errors, 'Claro ${viewport.label}');

          // Identidade TFDS + Navy aplicada exclusivamente no Claro
          final rootContainer = tester.widget<Container>(
            find.byKey(const Key('advanced_list_root')),
          );
          expect(rootContainer.color, TFSemanticColors.light().background);

          final titleFinder = find.text('Lista Avançada de Atividades');
          expect(titleFinder, findsOneWidget);
          final titleWidget = tester.widget<Text>(titleFinder);
          expect(titleWidget.style?.color, TFPrimitiveColors.navy800);

          final countFinder = find.text('5 atividades');
          expect(countFinder, findsOneWidget);

          // Limites horizontais do cabeçalho e contador dentro da viewport
          final titleRect = tester.getRect(titleFinder);
          final countRect = tester.getRect(countFinder);
          expect(titleRect.left, greaterThanOrEqualTo(0));
          expect(titleRect.right, lessThanOrEqualTo(viewport.size.width + 0.5));
          expect(countRect.left, greaterThanOrEqualTo(0));
          expect(countRect.right, lessThanOrEqualTo(viewport.size.width + 0.5));

          // Rótulos e alcance dos controles de ordenação e filtro
          expect(find.text('Ordenar por'), findsOneWidget);
          expect(find.text('Status'), findsOneWidget);

          final sortFinder = find.byKey(
            const Key('advanced_list_sort_dropdown'),
          );
          final statusFinder = find.byKey(
            const Key('advanced_list_status_dropdown'),
          );
          final directionFinder = find.byKey(
            const Key('advanced_list_sort_direction_button'),
          );

          expect(sortFinder, findsOneWidget);
          expect(statusFinder, findsOneWidget);
          expect(directionFinder, findsOneWidget);

          for (final control in [sortFinder, statusFinder, directionFinder]) {
            final rect = tester.getRect(control);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(viewport.size.width + 0.5));
            expect(rect.height, greaterThanOrEqualTo(44.0));
          }

          // Rolagem até a última tarefa fictícia sem gerar overflow
          final lastTaskFinder = find.text(tasks.last.tarefa);
          await tester.scrollUntilVisible(
            lastTaskFinder,
            140,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(lastTaskFinder, findsOneWidget);

          _expectNoFlutterErrors(errors, 'Claro pós-rolagem ${viewport.label}');
        },
      );
    }

    testWidgets(
      'preserva ordenação, filtro, limpeza de filtro e seleção em tela estreita 320x640 @ 200%',
      (tester) async {
        final tasks = _buildFictionalTasks();
        Task? selectedTask;

        final errors = await _pumpAdvancedList(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          tasks: tasks,
          onTaskSelected: (task) => selectedTask = task,
        );

        _expectNoFlutterErrors(errors, 'Claro 320x640 inicial');

        // Ordem padrão: Data crescente -> task-01 primeiro
        expect(
          tester.widgetList<Card>(find.byType(Card)).first.key,
          const ValueKey<String>('advanced_list_task_card_task-01'),
        );

        // Alternar direção para decrescente -> task-05 primeiro
        final directionFinder = find.byKey(
          const Key('advanced_list_sort_direction_button'),
        );
        await tester.ensureVisible(directionFinder);
        await tester.pumpAndSettle();
        expect(find.text('Crescente'), findsOneWidget);
        await tester.tap(directionFinder);
        await tester.pumpAndSettle();

        expect(find.text('Decrescente'), findsOneWidget);
        expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
        expect(
          tester.widgetList<Card>(find.byType(Card)).first.key,
          const ValueKey<String>('advanced_list_task_card_task-05'),
        );

        // Voltar para crescente e ordenar por Tarefa -> task-04 ('Análise...') primeiro
        await tester.tap(directionFinder);
        await tester.pumpAndSettle();

        final sortDropdown = find.byKey(
          const Key('advanced_list_sort_dropdown'),
        );
        await tester.ensureVisible(sortDropdown);
        await tester.pumpAndSettle();
        await tester.tap(sortDropdown);
        await tester.pumpAndSettle();

        final sortByTarefaOption = find
            .byKey(const ValueKey<String>('advanced_list_sort_option_Tarefa'))
            .last;
        await tester.ensureVisible(sortByTarefaOption);
        await tester.pumpAndSettle();
        await tester.tap(sortByTarefaOption);
        await tester.pumpAndSettle();

        expect(
          tester.widgetList<Card>(find.byType(Card)).first.key,
          const ValueKey<String>('advanced_list_task_card_task-04'),
        );

        // Filtrar por status ANDA -> 2 atividades + botão Limpar filtro
        final statusDropdown = find.byKey(
          const Key('advanced_list_status_dropdown'),
        );
        await tester.ensureVisible(statusDropdown);
        await tester.pumpAndSettle();
        await tester.tap(statusDropdown);
        await tester.pumpAndSettle();

        final statusAndaOption = find
            .byKey(const ValueKey<String>('advanced_list_status_option_ANDA'))
            .last;
        await tester.ensureVisible(statusAndaOption);
        await tester.pumpAndSettle();
        await tester.tap(statusAndaOption);
        await tester.pumpAndSettle();

        expect(find.text('2 atividades'), findsOneWidget);
        expect(
          find.byKey(const Key('advanced_list_clear_filter_button')),
          findsOneWidget,
        );

        // Selecionar card e verificar preservação da seleção após alternar ordenação
        final task04Card = find.byKey(
          const ValueKey<String>('advanced_list_task_card_task-04'),
        );
        await tester.ensureVisible(task04Card);
        await tester.pumpAndSettle();
        await tester.tap(task04Card);
        await tester.pumpAndSettle();

        expect(selectedTask?.id, 'task-04');
        final selectedCardWidget = tester.widget<Card>(task04Card);
        final selectedShape =
            selectedCardWidget.shape as RoundedRectangleBorder;
        expect(selectedShape.side.color, TFPrimitiveColors.navy800);

        // Alternar direção mantém a tarefa selecionada destacada
        await tester.scrollUntilVisible(
          directionFinder,
          -140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(directionFinder);
        await tester.pumpAndSettle();
        await tester.tap(directionFinder);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          task04Card,
          140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(task04Card);
        await tester.pumpAndSettle();
        final stillSelectedShape =
            tester.widget<Card>(task04Card).shape as RoundedRectangleBorder;
        expect(stillSelectedShape.side.color, TFPrimitiveColors.navy800);

        // Limpar filtro restaura as 5 atividades
        final clearFilterFinder = find.byKey(
          const Key('advanced_list_clear_filter_button'),
        );
        await tester.scrollUntilVisible(
          clearFilterFinder,
          -140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(clearFilterFinder);
        await tester.pumpAndSettle();
        await tester.tap(clearFilterFinder);
        await tester.pumpAndSettle();

        expect(find.text('5 atividades'), findsOneWidget);
        expect(clearFilterFinder, findsNothing);

        _expectNoFlutterErrors(errors, 'Claro 320x640 interações');
      },
    );

    testWidgets(
      'preserva todos os campos, ordem visual do card e estado vazio no Claro (1440x900 @ 100%)',
      (tester) async {
        final tasks = _buildFictionalTasks();
        final errors = await _pumpAdvancedList(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          tasks: [tasks.first],
        );

        _expectNoFlutterErrors(errors, 'Claro 1440x900 campos do card');

        final statusPos = tester.getTopLeft(find.text('ANDA'));
        final priorityPos = tester.getTopLeft(find.text('ALTA'));
        final titlePos = tester.getTopLeft(find.text(tasks.first.tarefa));
        final locationPos = tester.getTopLeft(
          find.text('Subestação Norte, Pátio 230kV'),
        );
        final executorPos = tester.getTopLeft(find.text('Ana Beatriz Costa'));
        final fleetPos = tester.getTopLeft(find.text('VTR-104'));
        final datePos = tester.getTopLeft(find.text('10/3 - 12/3'));

        expect(statusPos.dy, lessThan(titlePos.dy));
        expect(priorityPos.dy, lessThan(titlePos.dy));
        expect(titlePos.dy, lessThan(locationPos.dy));
        expect(titlePos.dy, lessThan(executorPos.dy));
        expect(titlePos.dy, lessThan(fleetPos.dy));
        expect(titlePos.dy, lessThan(datePos.dy));
      },
    );

    testWidgets(
      'renderiza estado vazio sem overflow no Claro em tela estreita 320x640 @ 200%',
      (tester) async {
        final emptyErrors = await _pumpAdvancedList(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          tasks: const [],
        );
        _expectNoFlutterErrors(emptyErrors, 'Claro estado vazio 320x640');
        expect(find.text('0 atividades'), findsOneWidget);
        expect(find.text('Nenhuma atividade encontrada'), findsOneWidget);
      },
    );
  });

  group('AdvancedListView — Equivalência e paridade nos temas Escuro e AXIA', () {
    for (final themeEntry in <String, ThemeData Function()>{
      'Escuro': TaskFlowTheme.dark,
      'AXIA': TaskFlowTheme.axia,
    }.entries) {
      testWidgets(
        'mantém paridade visual do checkpoint 9d5af11 e interações em ${themeEntry.key} (1440x900 @ 100%)',
        (tester) async {
          final tasks = _buildFictionalTasks();
          Task? selectedTask;

          final errors = await _pumpAdvancedList(
            tester,
            theme: themeEntry.value(),
            size: const Size(1440, 900),
            textScale: 1.0,
            tasks: tasks,
            onTaskSelected: (task) => selectedTask = task,
          );

          _expectNoFlutterErrors(errors, '${themeEntry.key} 1440x900');

          // Não aplica fundo exclusivo do Claro
          final rootContainer = tester.widget<Container>(
            find.byKey(const Key('advanced_list_root')),
          );
          expect(rootContainer.color, isNull);

          // Mantém botão de direção legado (IconButton) e cabeçalho branco do checkpoint 9d5af11
          expect(
            find.descendant(
              of: find.byKey(const Key('advanced_list_filters')),
              matching: find.byType(IconButton),
            ),
            findsOneWidget,
          );
          expect(find.text('Crescente'), findsNothing);

          final headerContainer = tester.widget<Container>(
            find.byKey(const Key('advanced_list_header')),
          );
          final headerDecoration = headerContainer.decoration as BoxDecoration;
          expect(headerDecoration.color, Colors.white);

          // Ordenação, filtro e seleção funcionam de forma equivalente
          final directionButton = find.byKey(
            const Key('advanced_list_sort_direction_button'),
          );
          await tester.tap(directionButton);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
          expect(
            tester.widgetList<Card>(find.byType(Card)).first.key,
            const ValueKey<String>('advanced_list_task_card_task-05'),
          );

          await tester.tap(
            find.byKey(const Key('advanced_list_status_dropdown')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find
                .byKey(
                  const ValueKey<String>('advanced_list_status_option_CONC'),
                )
                .last,
          );
          await tester.pumpAndSettle();
          expect(find.text('1 atividades'), findsOneWidget);

          await tester.tap(
            find.byKey(
              const ValueKey<String>('advanced_list_task_card_task-03'),
            ),
          );
          await tester.pumpAndSettle();
          expect(selectedTask?.id, 'task-03');

          _expectNoFlutterErrors(
            errors,
            '${themeEntry.key} 1440x900 pós-interações',
          );
        },
      );

      testWidgets(
        'mantém ausência de overflow em tela estreita 320x640 @ 200% no tema ${themeEntry.key}',
        (tester) async {
          final tasks = _buildFictionalTasks();
          final errors = await _pumpAdvancedList(
            tester,
            theme: themeEntry.value(),
            size: const Size(320, 640),
            textScale: 2.0,
            tasks: tasks,
          );

          _expectNoFlutterErrors(errors, '${themeEntry.key} 320x640 @ 200%');
          expect(find.text('Lista Avançada de Atividades'), findsOneWidget);
          expect(find.text('5 atividades'), findsOneWidget);
        },
      );
    }
  });
}
